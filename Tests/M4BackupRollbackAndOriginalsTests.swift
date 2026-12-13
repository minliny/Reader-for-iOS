import CryptoKit
import Foundation
import ReaderCoreBridge
@testable import ReaderHost
import XCTest
@testable import ReaderApp

@MainActor
final class M4BackupRollbackAndOriginalsTests: XCTestCase {
    func test01MissingApplyFailureNeverAutoRollsBackAndPreservesPostBackupWrites() async throws {
        let donorRoot = try isolatedRoot()
        let donorDirectory = donorRoot.appendingPathComponent("dedicated-library", isDirectory: true)
        try FileManager.default.createDirectory(at: donorDirectory, withIntermediateDirectories: true)
        let donor = try await M4BackupTests().openLegacyRuntime(donorDirectory)
        let password = "M4 missing apply password"
        let group = try await createStandaloneGroup(donor, name: "EmptyGroup")
        XCTAssertFalse(group.isEmpty)
        let exported = try await M4BackupService(
            dataDirectory: donorDirectory, runtime: donor
        ).export(password: password)

        let targetRoot = try isolatedRoot()
        let target = try await LibraryHost.open(
            directory: targetRoot.appendingPathComponent("Library", isDirectory: true)
        )
        let source = try fixture("local-reading", "txt")
        let imported = try await importFixture(source, runtime: target.runtime, root: targetRoot)
        _ = try await seedProgress(target.runtime, bookId: imported.bookId, chapterOffset: 19)
        let expectedState = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )

        var failure: M4RestoreFailedWithoutRollback?
        do {
            _ = try await service.restore(package: exported.file, password: password)
            XCTFail("Expected restore to fail without rolling back")
        } catch let error as M4RestoreFailedWithoutRollback {
            failure = error
        }
        XCTAssertNotNil(failure)
        let journalValue = try await service.readJournal()
        let journal = try XCTUnwrap(journalValue)
        XCTAssertEqual(journal.parentPhase, .failed)
        XCTAssertFalse(journal.requiresResume)
        XCTAssertNotNil(journal.rollbackLiveDatabase)
        let pendingAfterFailure = try await service.pendingJournal()
        XCTAssertNil(pendingAfterFailure)
        let snapshotAfterFailure = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        XCTAssertEqual(snapshotAfterFailure, expectedState)

        // Post-backup write after failure must block explicit rollback cleanly.
        let second = try fixture("m1-window", "epub")
        let secondBook = try await importFixture(second, runtime: target.runtime, root: targetRoot)
        let boundProof = try XCTUnwrap(journal.rollbackLiveDatabase)
        var changed: M4BackupFailure?
        do {
            _ = try await service.rollbackExplicit(expectedLiveDatabase: boundProof)
            XCTFail("Expected explicit rollback to reject post-backup write")
        } catch let error as M4BackupFailure {
            changed = error
        }
        XCTAssertEqual(changed, .rollbackLiveDatabaseChanged)
        let shelfAfter = try await shelfIDs(target)
        XCTAssertEqual(
            Set(shelfAfter),
            Set(["local:\(imported.bookId)", "local:\(secondBook.bookId)"])
        )

        await donor.close()
        await target.runtime.close()
    }

    func test02ExplicitRollbackAuthorizationAndLegacyRollbackReconciliation() async throws {
        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("Library", isDirectory: true)
        )
        let source = try fixture("local-reading", "txt")
        let imported = try await importFixture(source, runtime: donor.runtime, root: donorRoot)
        let password = "M4 explicit rollback password"
        let exported = try await M4BackupService(
            dataDirectory: donor.dataDirectory, runtime: donor.runtime
        ).export(password: password)

        let targetRoot = try isolatedRoot()
        let target = try await LibraryHost.open(
            directory: targetRoot.appendingPathComponent("Library", isDirectory: true)
        )
        let targetSource = try fixture("m1-window", "epub")
        let targetBook = try await importFixture(
            targetSource, runtime: target.runtime, root: targetRoot
        )
        let initialState = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )
        let backup = try await target.runtime.request(
            ReaderM4.runtimeStorageBackupCreate, M4RuntimeStorageBackupCreateParams()
        ).value
        let proofAtBackup = try await service.observeLiveDatabase()
        try cachePackage(exported.file, sha256: exported.packageSha256, in: target.dataDirectory)

        // Legacy journal without live DB proof cannot run rollbackExplicit.
        let legacyMissingJournal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "legacy-missing-\(UUID().uuidString.lowercased())",
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            rollbackBackupId: backup.backupId,
            rollbackSha256: backup.sha256,
            quarantineRestoredRules: true,
            parentPhase: .rollbackRequired,
            failure: M4RestoreFailureRecord(original: "legacy", recovery: nil),
            resources: []
        )
        try await service.writeJournal(legacyMissingJournal)
        do {
            _ = try await service.rollbackExplicit(expectedLiveDatabase: proofAtBackup)
            XCTFail("Expected legacy journal without rollbackLiveDatabase to be rejected")
        } catch let error as M4BackupFailure {
            XCTAssertEqual(error, .rollbackAuthorizationRequired)
        }

        // Bound journal with matching live DB proof executes explicit rollback.
        let boundJournal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "bound-ok-\(UUID().uuidString.lowercased())",
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            rollbackBackupId: backup.backupId,
            rollbackSha256: backup.sha256,
            quarantineRestoredRules: true,
            parentPhase: .failed,
            failure: M4RestoreFailureRecord(original: "apply failed", recovery: nil),
            resources: [],
            rollbackLiveDatabase: proofAtBackup
        )
        try await service.writeJournal(boundJournal)
        let rollbackReceipt = try await service.rollbackExplicit(expectedLiveDatabase: proofAtBackup)
        XCTAssertEqual(rollbackReceipt.backupId, backup.backupId)
        let rolledBackJournal = try await service.readJournal()
        XCTAssertEqual(rolledBackJournal?.parentPhase, .rolledBack)
        let snapshotAfterRollback = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        XCTAssertEqual(snapshotAfterRollback, initialState)

        // Legacy .rollbackRequired journal whose parent IS already committedCurrent reconciles cleanly.
        let committedOp = "quarantined-v1-\(UUID().uuidString.lowercased())"
        let applied = try await directApply(
            package: exported.file,
            password: password,
            packageSha256: exported.packageSha256,
            operationId: committedOp,
            runtime: target.runtime,
            quarantineRestoredRules: true
        )
        XCTAssertEqual(applied.status, .committedCurrent)
        let content = try String(contentsOf: exported.file, encoding: .utf8)
        let inspection = try await service.inspectContent(
            content, password: password, includeLocalOriginals: true
        )
        let resources = try await service.prepareResources(
            inspection: inspection,
            supplied: [.init(bookId: imported.bookId, file: source)]
        )
        let legacyCommittedJournal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: committedOp,
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            rollbackBackupId: backup.backupId,
            rollbackSha256: backup.sha256,
            quarantineRestoredRules: true,
            parentPhase: .rollbackRequired,
            failure: M4RestoreFailureRecord(original: "lost ack", recovery: nil),
            resources: resources
        )
        try await service.writeJournal(legacyCommittedJournal)
        let resumedValue = try await service.resumePending(password: password)
        let resumed = try XCTUnwrap(resumedValue)
        XCTAssertEqual(resumed.status, .committedCurrent)
        XCTAssertEqual(resumed.finalizedResourceCount, 1)
        let restoredShelf = try await shelfIDs(target)
        XCTAssertEqual(restoredShelf, ["local:\(imported.bookId)"])
        XCTAssertNotEqual(imported.bookId, targetBook.bookId)

        await donor.runtime.close()
        await target.runtime.close()
    }

    func test03RestoredEpubPublishesToAssetsOriginalsOpensSharesAndReExports() async throws {
        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("Library", isDirectory: true)
        )
        let epub = try fixture("m1-window", "epub")
        let imported = try await importFixture(epub, runtime: donor.runtime, root: donorRoot)
        let password = "M4 epub publish password"
        let donorService = M4BackupService(
            dataDirectory: donor.dataDirectory, runtime: donor.runtime,
            retainedOriginalsDirectory: donorRoot.appendingPathComponent("Assets/originals", isDirectory: true)
        )
        let exported = try await donorService.export(password: password)
        XCTAssertEqual(exported.verifiedOriginalCount, 1)

        let targetRoot = try isolatedRoot()
        let target = try await LibraryHost.open(
            directory: targetRoot.appendingPathComponent("Library", isDirectory: true)
        )
        let targetAssets = targetRoot.appendingPathComponent("Assets", isDirectory: true)
        let targetOriginals = targetAssets.appendingPathComponent("originals", isDirectory: true)
        let targetService = M4BackupService(
            dataDirectory: target.dataDirectory,
            runtime: target.runtime,
            retainedOriginalsDirectory: targetOriginals
        )
        let receipt = try await targetService.restore(
            package: exported.file,
            password: password,
            originals: [.init(bookId: imported.bookId, file: epub)]
        )
        XCTAssertEqual(receipt.status, .committedCurrent)
        XCTAssertEqual(receipt.finalizedResourceCount, 1)

        let expectedPublished = targetOriginals.appendingPathComponent(imported.source.sha256 + ".source")
        XCTAssertTrue(FileManager.default.fileExists(atPath: expectedPublished.path))
        let stagedCopy = target.dataDirectory
            .appendingPathComponent("m4-backups/originals", isDirectory: true)
            .appendingPathComponent(imported.source.sha256 + ".source")
        XCTAssertFalse(FileManager.default.fileExists(atPath: stagedCopy.path))

        // Open via FileAndAssetHost + EbookDocument (proves Assets/originals works for reading).
        let files = FileAndAssetHost(root: targetAssets, sandboxRoots: [])
        let retained = try await files.retained(sha256: imported.source.sha256)
        XCTAssertEqual(retained.sha256, imported.source.sha256)
        let detail = try await target.runtime.request(
            ReaderM1.bookshelfGet, .init(sourceId: "local", bookId: imported.bookId)
        ).value
        let chapter = try await target.runtime.request(
            ReaderM1.localBookChapterContent, .init(bookId: imported.bookId, chapterIndex: 0)
        ).value
        let descriptor = try await target.runtime.request(
            ReaderM1.localBookChapterPresentationV1,
            .init(bookId: imported.bookId, chapterIndex: 0, localSourcePath: retained.path.path)
        ).value
        let document = try await EbookDocument.open(
            descriptor: descriptor, chapter: chapter, source: retained
        )
        XCTAssertFalse(document.xhtml.isEmpty)

        // Share original via ReaderShareCoordinator (proves Assets/originals works for sharing).
        let book = try XCTUnwrap(detail.book)
        let coordinator = ReaderShareCoordinator(
            book: book, original: detail.original, files: files
        )
        let presentation = await coordinator.prepare(.original)
        guard case .file(let sharedURL) = presentation else {
            return XCTFail("Expected .file share presentation, got \(presentation)")
        }
        XCTAssertEqual(sharedURL.pathExtension, "epub")

        // Re-export reports verified original from canonical Assets/originals.
        let reExport = try await targetService.export(password: password)
        XCTAssertEqual(reExport.verifiedOriginalCount, 1)
        XCTAssertEqual(reExport.localOriginals.first?.state, .verified)

        await donor.runtime.close()
        await target.runtime.close()
    }

    // Old-format writeGeneration proof vs new Core proof triggers rollbackLiveDatabaseChanged.
    func test04OldWriteGenerationProofTriggersRollbackLiveDatabaseChanged() async throws {
        let root = try isolatedRoot()
        let library = try await LibraryHost.open(
            directory: root.appendingPathComponent("Library", isDirectory: true)
        )
        let source = try fixture("local-reading", "txt")
        let imported = try await importFixture(source, runtime: library.runtime, root: root)
        let service = M4BackupService(
            dataDirectory: library.dataDirectory, runtime: library.runtime
        )
        let password = "M4 live proof mismatch"
        let exported = try await service.export(password: password)
        let backup = try await library.runtime.request(
            ReaderM4.runtimeStorageBackupCreate, M4RuntimeStorageBackupCreateParams()
        ).value
        let currentProof = try await service.observeLiveDatabase()
        let legacyProof = M4LiveDatabaseProof(
            databaseIdentity: currentProof.databaseIdentity,
            libraryId: currentProof.libraryId,
            writerInstanceId: currentProof.writerInstanceId,
            writeGeneration: "0:" + String(repeating: "a", count: 64)
        )
        XCTAssertNotEqual(legacyProof, currentProof)

        let journal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "legacy-proof-\(UUID().uuidString.lowercased())",
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            rollbackBackupId: backup.backupId,
            rollbackSha256: backup.sha256,
            quarantineRestoredRules: true,
            parentPhase: .failed,
            failure: M4RestoreFailureRecord(original: "apply failed", recovery: nil),
            resources: [],
            rollbackLiveDatabase: legacyProof
        )
        try await service.writeJournal(journal)

        var mismatch: M4BackupFailure?
        do {
            _ = try await service.rollbackExplicit(expectedLiveDatabase: legacyProof)
            XCTFail("Expected old-format live DB proof to reject explicit rollback")
        } catch let error as M4BackupFailure {
            mismatch = error
        }
        XCTAssertEqual(mismatch, .rollbackLiveDatabaseChanged)
        let shelf = try await shelfIDs(library)
        XCTAssertEqual(shelf, ["local:\(imported.bookId)"])

        let oversized = URL(fileURLWithPath: "/" + String(repeating: "a", count: 4_096))
        XCTAssertGreaterThan(oversized.path.utf8.count, 4_096)
        XCTAssertThrowsError(try CoreFileABI.libraryLiveDatabaseProof(oversized))

        let relative = try XCTUnwrap(URL(string: "relative/path"))
        XCTAssertFalse(relative.path.hasPrefix("/"))
        XCTAssertThrowsError(try CoreFileABI.libraryLiveDatabaseProof(relative))

        XCTAssertThrowsError(try ReaderCoreRuntime.libraryLiveDatabaseProof(dataDirectory: "/tmp/bad\0path"))

        await library.runtime.close()
    }

    // .reconcileRequired -> .failed transition and terminal .failed non-reentry semantics.
    func test05ReconcileRequiredTransitionsToFailedAndRejectsReentry() async throws {
        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("Library", isDirectory: true)
        )
        let source = try fixture("local-reading", "txt")
        let imported = try await importFixture(source, runtime: donor.runtime, root: donorRoot)
        let password = "M4 reconcile failed password"
        let exported = try await M4BackupService(
            dataDirectory: donor.dataDirectory, runtime: donor.runtime
        ).export(password: password)

        let targetRoot = try isolatedRoot()
        let target = try await LibraryHost.open(
            directory: targetRoot.appendingPathComponent("Library", isDirectory: true)
        )
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )
        try cachePackage(
            exported.file, sha256: exported.packageSha256, in: target.dataDirectory
        )
        let proofAtReconcile = try await service.observeLiveDatabase()
        let reconcileJournal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "reconcile-missing-\(UUID().uuidString.lowercased())",
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            rollbackBackupId: String(repeating: "f", count: 32),
            rollbackSha256: String(repeating: "e", count: 64),
            quarantineRestoredRules: false,
            parentPhase: .reconcileRequired,
            failure: M4RestoreFailureRecord(
                original: "simulated apply failure",
                recovery: "transient status check error"
            ),
            resources: [],
            rollbackLiveDatabase: proofAtReconcile
        )
        try await service.writeJournal(reconcileJournal)
        XCTAssertEqual(reconcileJournal.schemaVersion, 1)
        XCTAssertTrue(reconcileJournal.requiresResume)
        let pendingReconcile = try await service.pendingJournal()
        XCTAssertEqual(pendingReconcile, reconcileJournal.operationId)

        do {
            _ = try await service.restore(package: exported.file, password: password)
            XCTFail("restore must reject while .reconcileRequired is pending")
        } catch let failure as M4BackupFailure {
            XCTAssertEqual(failure, .journalConflict)
        }

        var failedFromReconcile: M4RestoreFailedWithoutRollback?
        do {
            _ = try await service.resumePending(password: password)
            XCTFail("Expected reconcileRequired with missing parent to transition to .failed")
        } catch let error as M4RestoreFailedWithoutRollback {
            failedFromReconcile = error
        }
        XCTAssertEqual(failedFromReconcile?.originalError, "simulated apply failure")

        let transitioned = try await service.readJournal()
        XCTAssertEqual(transitioned?.parentPhase, .failed)
        XCTAssertFalse(transitioned?.requiresResume ?? true)
        XCTAssertEqual(transitioned?.failure?.original, "simulated apply failure")
        XCTAssertNil(transitioned?.failure?.recovery)
        let pendingAfterTransition = try await service.pendingJournal()
        XCTAssertNil(pendingAfterTransition)
        let resumedAfterTransition = try await service.resumePending(password: password)
        XCTAssertNil(resumedAfterTransition)

        // Terminal .failed does not block a fresh restore from succeeding.
        let freshReceipt = try await service.restore(
            package: exported.file,
            password: password,
            originals: [.init(bookId: imported.bookId, file: source)]
        )
        XCTAssertEqual(freshReceipt.status, .committedCurrent)
        XCTAssertEqual(freshReceipt.finalizedResourceCount, 1)

        await donor.runtime.close()
        await target.runtime.close()
    }

    private func shelfIDs(_ library: LibraryHost) async throws -> [String] {
        let data = try await library.runtime.request(ReaderM1.bookshelfList, .init(
            sourceKind: .all, contentKind: .text, sortBy: .title,
            sortDirection: .ascending, offset: 0, limit: 100
        )).value
        return data.books.map { "\($0.sourceId):\($0.bookId)" }
    }

    private func librarySnapshot(
        _ runtime: CoreRuntimeActor, dataDirectory: URL
    ) async throws -> M4BackupTests.LibrarySnapshot {
        try await M4BackupTests().librarySnapshot(runtime, dataDirectory: dataDirectory)
    }

    private func seedProgress(
        _ runtime: CoreRuntimeActor, bookId: String, chapterOffset: Int64
    ) async throws -> Data {
        try await M4BackupTests().seedProgress(
            runtime, bookId: bookId, chapterOffset: chapterOffset
        )
    }

    private func createStandaloneGroup(_ runtime: CoreRuntimeActor, name: String) async throws -> String {
        try await M4BackupTests().createStandaloneGroup(runtime, name: name)
    }

    private func cachePackage(_ source: URL, sha256: String, in dataDirectory: URL) throws {
        try M4BackupTests().cachePackage(source, sha256: sha256, in: dataDirectory)
    }

    private func directApply(
        package: URL, password: String, packageSha256: String,
        operationId: String, runtime: CoreRuntimeActor, quarantineRestoredRules: Bool
    ) async throws -> M4LibraryPackageRestoreApplyData {
        try await M4BackupTests().directApply(
            package: package, password: password, packageSha256: packageSha256,
            operationId: operationId, runtime: runtime,
            quarantineRestoredRules: quarantineRestoredRules
        )
    }
}
