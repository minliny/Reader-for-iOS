import CryptoKit
import Foundation
import ReaderCoreBridge
import XCTest
@testable import ReaderApp
@testable import ReaderHost

@MainActor
final class M4BackupTests: XCTestCase {
    func test00RestoreReceiptStatusMapsCoreValuesToHostValues() {
        for status in M4LibraryPackageRestoreApplyDataStatus.allCases {
            XCTAssertEqual(
                LibraryRestoreReceiptStatus(status).rawValue,
                status.rawValue
            )
        }
    }

    func test01RealCoreExportVerifiesAuthenticatedEnvelopeAndRetainedOriginal() async throws {
        let root = try isolatedRoot()
        let library = try await LibraryHost.open(
            directory: root.appendingPathComponent("library", isDirectory: true)
        )
        let source = try fixture("local-reading", "txt")
        let imported = try await importFixture(source, runtime: library.runtime, root: root)
        let service = M4BackupService(
            dataDirectory: library.dataDirectory, runtime: library.runtime
        )
        let password = "M4 export password"
        let receipt = try await service.export(password: password)

        let data = try Data(contentsOf: receipt.file)
        let content = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertFalse(content.isEmpty)
        XCTAssertEqual(receipt.packageSha256, try hash(receipt.file))
        XCTAssertEqual(receipt.byteLength, Int64(data.count))
        let header = try XCTUnwrap(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        XCTAssertEqual(header["format"] as? String, "reader.library.package")
        XCTAssertEqual(header["formatVersion"] as? Int, 2)

        let original = try XCTUnwrap(receipt.localOriginals.first)
        XCTAssertEqual(receipt.localOriginals.count, 1)
        XCTAssertEqual(original.bookId, imported.bookId)
        XCTAssertEqual(original.state, .verified)
        XCTAssertEqual(original.original?.sha256, try hash(source))
        XCTAssertEqual(
            original.original?.byteLength,
            Int64(try Data(contentsOf: source).count)
        )
        XCTAssertEqual(original.original?.sourceFormat, "txt")
        XCTAssertEqual(original.verifiedBytes?.sha256, try hash(source))
        XCTAssertEqual(
            original.verifiedBytes?.byteLength,
            Int64(try Data(contentsOf: source).count)
        )
        XCTAssertEqual(receipt.verifiedOriginalCount, 1)
        XCTAssertEqual(
            receipt.verifiedOriginalByteLength,
            Int64(try Data(contentsOf: source).count)
        )
        XCTAssertEqual(receipt.unincludedOriginalCount, 0)
        XCTAssertEqual(receipt.missingDescriptorCount, 0)
        await library.runtime.close()
    }

    func test02WrongPasswordAndCorruptPackageRejectWithoutLibraryMutation() async throws {
        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("library", isDirectory: true)
        )
        let source = try fixture("local-reading", "txt")
        _ = try await importFixture(source, runtime: donor.runtime, root: donorRoot)
        let donorService = M4BackupService(
            dataDirectory: donor.dataDirectory, runtime: donor.runtime
        )
        let password = "M4 rejection password"
        let exported = try await donorService.export(password: password)

        let targetRoot = try isolatedRoot()
        let target = try await LibraryHost.open(
            directory: targetRoot.appendingPathComponent("library", isDirectory: true)
        )
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )
        let before = try await shelfIDs(target)

        var wrongPasswordRejected = false
        do {
            _ = try await service.restore(
                package: exported.file, password: "wrong password"
            )
        } catch {
            wrongPasswordRejected = true
        }
        XCTAssertTrue(wrongPasswordRejected)
        let pendingAfterPassword = try await service.pendingJournal()
        XCTAssertNil(pendingAfterPassword)
        let shelfAfterPassword = try await shelfIDs(target)
        XCTAssertEqual(shelfAfterPassword, before)
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: target.dataDirectory.appendingPathComponent(
                "m4-restore-journal.json"
            ).path
        ))
        XCTAssertEqual(try backupFiles(target.dataDirectory), [])

        let corrupt = try corruptPackage(exported.file, in: targetRoot)
        var corruptRejected = false
        do {
            _ = try await service.restore(package: corrupt, password: password)
        } catch {
            corruptRejected = true
        }
        XCTAssertTrue(corruptRejected)
        let pendingAfterCorruption = try await service.pendingJournal()
        XCTAssertNil(pendingAfterCorruption)
        let shelfAfterCorruption = try await shelfIDs(target)
        XCTAssertEqual(shelfAfterCorruption, before)
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: target.dataDirectory.appendingPathComponent(
                "m4-restore-journal.json"
            ).path
        ))
        XCTAssertEqual(try backupFiles(target.dataDirectory), [])
        await donor.runtime.close()
        await target.runtime.close()
    }

    /// Simulates a Core parent apply that committed while the Host lost the
    /// apply receipt, then closes and reopens the runtime. This proves cold
    /// runtime re-entry, not OS process-kill recovery. Metadata restore archives
    /// the saved position until reading the restored body can prove its scope.
    func test03LostAckColdResumeReconcilesCommittedParentAndFinalizesOriginal() async throws {
        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("library", isDirectory: true)
        )
        let source = try fixture("local-reading", "txt")
        let imported = try await importFixture(
            source, runtime: donor.runtime, root: donorRoot
        )
        _ = try await seedProgress(
            donor.runtime, bookId: imported.bookId, chapterOffset: 7
        )
        let password = "M4 lost ACK password"
        let exported = try await M4BackupService(
            dataDirectory: donor.dataDirectory, runtime: donor.runtime
        ).export(password: password)
        let descriptor = try XCTUnwrap(exported.localOriginals.first?.original)

        let targetDirectory = try isolatedRoot()
            .appendingPathComponent("legacy-library", isDirectory: true)
        try FileManager.default.createDirectory(
            at: targetDirectory, withIntermediateDirectories: true
        )
        let targetRuntime = try await openLegacyRuntime(targetDirectory)
        let operationId = UUID().uuidString.lowercased()
        let applied = try await directApply(
            package: exported.file,
            password: password,
            packageSha256: exported.packageSha256,
            operationId: operationId,
            runtime: targetRuntime
        )
        XCTAssertEqual(applied.status, .committedCurrent)
        try cachePackage(
            exported.file, sha256: exported.packageSha256, in: targetDirectory
        )

        let service = M4BackupService(
            dataDirectory: targetDirectory, runtime: targetRuntime
        )
        let content = try String(contentsOf: exported.file, encoding: .utf8)
        let inspection = try await service.inspectContent(
            content, password: password, includeLocalOriginals: true
        )
        let resources = try await service.prepareResources(
            inspection: inspection,
            supplied: [.init(bookId: imported.bookId, file: source)]
        )
        XCTAssertEqual(resources.count, 1)
        XCTAssertEqual(resources[0].phase, .pending)
        let journal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: operationId,
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            rollbackBackupId: String(repeating: "a", count: 32),
            rollbackSha256: String(repeating: "b", count: 64),
            quarantineRestoredRules: false,
            parentPhase: .prepared,
            failure: nil,
            resources: resources
        )
        try await service.writeJournal(journal)
        await targetRuntime.close()

        let coldRuntime = try await openLegacyRuntime(targetDirectory)
        let coldService = M4BackupService(
            dataDirectory: targetDirectory, runtime: coldRuntime
        )
        let resumed = try await coldService.resumePending(password: password)
        let receipt = try XCTUnwrap(resumed)
        XCTAssertEqual(receipt.status, .committedCurrent)
        XCTAssertEqual(receipt.finalizedResourceCount, 1)
        XCTAssertEqual(receipt.unavailableResourceCount, 0)
        let resource = try XCTUnwrap(receipt.resources.first)
        XCTAssertEqual(resource.status, .finalized)
        let childOperationId = try XCTUnwrap(resource.childOperationId)
        XCTAssertEqual(
            childOperationId,
            try M4ResourceRestoreWire.childOperationId(
                parentOperationId: operationId,
                bookId: imported.bookId,
                originalSha256: descriptor.sha256
            )
        )
        let pendingAfterResume = try await coldService.pendingJournal()
        XCTAssertNil(pendingAfterResume)
        let shelfAfterResume = try await shelfIDs(coldRuntime)
        XCTAssertEqual(shelfAfterResume, ["local:\(imported.bookId)"])
        let resumedState = try await librarySnapshot(
            coldRuntime, dataDirectory: targetDirectory
        )
        let bookProgressKey = progressKey(bookId: imported.bookId)
        XCTAssertNil(resumedState.progress[bookProgressKey])
        let pendingRestore = try XCTUnwrap(
            resumedState.pendingRestores[bookProgressKey]
        )
        XCTAssertTrue(pendingRestore.currentProgressUnverified)
        XCTAssertEqual(pendingRestore.progressEntries, 1)
        XCTAssertEqual(pendingRestore.archiveIds.count, 1)
        XCTAssertEqual(resumedState.originals.first?.descriptorSHA256, descriptor.sha256)
        XCTAssertEqual(resumedState.originals.first?.physicalSHA256, descriptor.sha256)
        XCTAssertEqual(
            resumedState.originals.first?.physicalByteLength,
            descriptor.byteLength
        )
        let resumedJournal = try await coldService.readJournal()
        let journalAfterResume = try XCTUnwrap(resumedJournal)
        XCTAssertEqual(journalAfterResume.parentPhase, .committedCurrent)
        XCTAssertFalse(journalAfterResume.requiresResume)
        XCTAssertEqual(journalAfterResume.resources.map(\.phase), [.finalized])
        await coldRuntime.close()

        let finalRuntime = try await openLegacyRuntime(targetDirectory)
        let finalState = try await librarySnapshot(
            finalRuntime, dataDirectory: targetDirectory
        )
        XCTAssertEqual(finalState, resumedState)
        let original = M4LocalBookOriginalData(
            schemaVersion: descriptor.schemaVersion,
            provenance: descriptor.provenance,
            bookId: descriptor.bookId,
            sha256: descriptor.sha256,
            byteLength: descriptor.byteLength,
            sourceFormat: descriptor.sourceFormat,
            fileName: descriptor.fileName
        )
        let binding = try M4ResourceRestoreWire.binding(
            parentOperationId: operationId,
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            bookId: imported.bookId,
            original: original
        )
        let status = try await finalRuntime.request(
            ReaderM4.libraryResourceRestoreStatus, .init(binding: binding)
        ).value
        XCTAssertEqual(status.status, .finalized)
        XCTAssertEqual(status.parentStatus, "current")
        XCTAssertEqual(status.binding.childOperationId, childOperationId)
        await donor.runtime.close()
        await finalRuntime.close()
    }

    func test06RealPhysicalBackupRestoreReturnsRestoredTrueAndExactShelf() async throws {
        let root = try isolatedRoot()
        let library = try await LibraryHost.open(
            directory: root.appendingPathComponent("library", isDirectory: true)
        )
        let first = try fixture("local-reading", "txt")
        let firstReceipt = try await importFixture(
            first, runtime: library.runtime, root: root
        )
        let expectedProgress = try await seedProgress(
            library.runtime, bookId: firstReceipt.bookId, chapterOffset: 11
        )
        let expectedState = try await librarySnapshot(
            library.runtime, dataDirectory: library.dataDirectory
        )
        let backup = try await library.runtime.request(
            ReaderM4.runtimeStorageBackupCreate,
            M4RuntimeStorageBackupCreateParams()
        ).value
        XCTAssertEqual(backup.format, .library50)
        XCTAssertEqual(backup.schemaUserVersion, .v50)
        XCTAssertTrue(M4BackupService.isSHA256(backup.sha256))

        let second = try fixture("m1-window", "epub")
        _ = try await importFixture(second, runtime: library.runtime, root: root)
        let shelfCountBeforeRestore = try await shelfIDs(library).count
        XCTAssertEqual(shelfCountBeforeRestore, 2)
        let currentProof = try M4LiveDatabaseObserver.observe(dataDirectory: library.dataDirectory)
        let opId = "test06-rollback-\(UUID().uuidString.lowercased())"
        let restored = try await library.runtime.request(
            ReaderM4.runtimeStorageBackupRestore,
            .init(
                operationId: opId,
                backupId: backup.backupId,
                expectedSha256: backup.sha256,
                expectedLiveProof: currentProof.runtimeProof
            )
        ).value
        try M4PhysicalRollbackValidation.requireSuccess(
            restored, operationId: opId, backupId: backup.backupId,
            expectedSha256: backup.sha256
        )
        XCTAssertTrue(restored.restored)
        await library.runtime.close()

        let reopened = try await LibraryHost.open(
            directory: root.appendingPathComponent("library", isDirectory: true)
        )
        let restoredState = try await librarySnapshot(
            reopened.runtime, dataDirectory: reopened.dataDirectory
        )
        XCTAssertEqual(restoredState, expectedState)
        XCTAssertEqual(
            restoredState.progress[progressKey(bookId: firstReceipt.bookId)],
            expectedProgress
        )
        await reopened.runtime.close()
    }

    func test07RollbackFailurePreservesOriginalErrorAndNeverJournalsRolledBack() async throws {
        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("library", isDirectory: true)
        )
        let source = try fixture("local-reading", "txt")
        _ = try await importFixture(source, runtime: donor.runtime, root: donorRoot)
        let password = "M4 rollback failure password"
        let exported = try await M4BackupService(
            dataDirectory: donor.dataDirectory, runtime: donor.runtime
        ).export(password: password)

        let targetRoot = try isolatedRoot()
        let target = try await LibraryHost.open(
            directory: targetRoot.appendingPathComponent("library", isDirectory: true)
        )
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )
        try cachePackage(
            exported.file, sha256: exported.packageSha256,
            in: target.dataDirectory
        )
        let failedJournal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "failed-terminal-\(UUID().uuidString.lowercased())",
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            rollbackBackupId: String(repeating: "f", count: 32),
            rollbackSha256: String(repeating: "e", count: 64),
            quarantineRestoredRules: false,
            parentPhase: .failed,
            failure: M4RestoreFailureRecord(
                original: "simulated lost ACK", recovery: nil
            ),
            resources: []
        )
        try await service.writeJournal(failedJournal)
        let pendingFailed = try await service.pendingJournal()
        XCTAssertNil(pendingFailed)
        let resumedFailed = try await service.resumePending(password: password)
        XCTAssertNil(resumedFailed)
        let journalFailed = try await service.readJournal()
        XCTAssertEqual(journalFailed?.parentPhase, .failed)

        let legacyRollbackJournal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "rollback-failure-\(UUID().uuidString.lowercased())",
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            rollbackBackupId: String(repeating: "f", count: 32),
            rollbackSha256: String(repeating: "e", count: 64),
            quarantineRestoredRules: false,
            parentPhase: .rollbackRequired,
            failure: M4RestoreFailureRecord(
                original: "simulated lost ACK", recovery: nil
            ),
            resources: []
        )
        try await service.writeJournal(legacyRollbackJournal)

        var blockedFailure: M4BackupFailure?
        do {
            _ = try await service.resumePending(password: password)
            XCTFail("Legacy rollbackRequired journal without live DB proof should block automatic rollback")
        } catch let failure as M4BackupFailure {
            blockedFailure = failure
        }
        XCTAssertEqual(blockedFailure, .rollbackAuthorizationRequired)
        let afterValue = try await service.readJournal()
        let after = try XCTUnwrap(afterValue)
        XCTAssertEqual(after.parentPhase, .rollbackBlocked)
        XCTAssertFalse(after.requiresResume)
        XCTAssertEqual(after.failure?.original, "simulated lost ACK")
        XCTAssertNotNil(after.failure?.recovery)
        let pendingBlocked = try await service.pendingJournal()
        XCTAssertNil(pendingBlocked)
        await donor.runtime.close()
        await target.runtime.close()
    }

    func test08ColdResumeRollsBackToVerifiedPhysicalBackupAndJournalsRolledBack() async throws {
        let targetRoot = try isolatedRoot()
        let targetDirectory = targetRoot.appendingPathComponent(
            "library", isDirectory: true
        )
        let target = try await LibraryHost.open(directory: targetDirectory)
        let first = try fixture("local-reading", "txt")
        let firstReceipt = try await importFixture(
            first, runtime: target.runtime, root: targetRoot
        )
        _ = try await seedProgress(
            target.runtime, bookId: firstReceipt.bookId, chapterOffset: 13
        )
        let backup = try await target.runtime.request(
            ReaderM4.runtimeStorageBackupCreate,
            M4RuntimeStorageBackupCreateParams()
        ).value
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )
        let proofAtBackup = try await service.observeLiveDatabase()
        let second = try fixture("m1-window", "epub")
        let secondReceipt = try await importFixture(
            second, runtime: target.runtime, root: targetRoot
        )
        XCTAssertNotEqual(firstReceipt.bookId, secondReceipt.bookId)
        let targetShelfCount = try await shelfIDs(target).count
        XCTAssertEqual(targetShelfCount, 2)
        let stateWithSecondBook = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )

        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("library", isDirectory: true)
        )
        _ = try await importFixture(
            try fixture("local-reading", "txt"), runtime: donor.runtime, root: donorRoot
        )
        let password = "M4 verified rollback password"
        let exported = try await M4BackupService(
            dataDirectory: donor.dataDirectory, runtime: donor.runtime
        ).export(password: password)
        try cachePackage(
            exported.file, sha256: exported.packageSha256,
            in: target.dataDirectory
        )
        let legacyJournal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "verified-rollback-\(UUID().uuidString.lowercased())",
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            rollbackBackupId: backup.backupId,
            rollbackSha256: backup.sha256,
            quarantineRestoredRules: false,
            parentPhase: .rollbackRequired,
            failure: M4RestoreFailureRecord(
                original: "simulated lost ACK", recovery: nil
            ),
            resources: []
        )
        try await service.writeJournal(legacyJournal)
        await target.runtime.close()

        let cold = try await LibraryHost.open(directory: targetDirectory)
        let coldService = M4BackupService(
            dataDirectory: cold.dataDirectory, runtime: cold.runtime
        )
        var legacyBlocked: M4BackupFailure?
        do {
            _ = try await coldService.resumePending(password: password)
        } catch let error as M4BackupFailure {
            legacyBlocked = error
        }
        XCTAssertEqual(legacyBlocked, .rollbackAuthorizationRequired)
        let afterBlockedValue = try await coldService.readJournal()
        let afterBlocked = try XCTUnwrap(afterBlockedValue)
        XCTAssertEqual(afterBlocked.parentPhase, .rollbackBlocked)
        XCTAssertFalse(afterBlocked.requiresResume)
        let coldStateAfterBlocked = try await librarySnapshot(
            cold.runtime, dataDirectory: cold.dataDirectory
        )
        XCTAssertEqual(coldStateAfterBlocked, stateWithSecondBook)

        let boundChangedJournal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "bound-changed-\(UUID().uuidString.lowercased())",
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            rollbackBackupId: backup.backupId,
            rollbackSha256: backup.sha256,
            quarantineRestoredRules: false,
            parentPhase: .failed,
            failure: M4RestoreFailureRecord(original: "apply failed", recovery: nil),
            resources: [],
            rollbackLiveDatabase: proofAtBackup
        )
        try await coldService.writeJournal(boundChangedJournal)
        var changedError: M4BackupFailure?
        do {
            _ = try await coldService.rollbackExplicit(expectedLiveDatabase: proofAtBackup)
        } catch let error as M4BackupFailure {
            changedError = error
        }
        XCTAssertEqual(changedError, .rollbackLiveDatabaseChanged)
        let coldStateAfterChanged = try await librarySnapshot(
            cold.runtime, dataDirectory: cold.dataDirectory
        )
        XCTAssertEqual(coldStateAfterChanged, stateWithSecondBook)
        await cold.runtime.close()

        let cleanRoot = try isolatedRoot()
        let cleanDir = cleanRoot.appendingPathComponent("library", isDirectory: true)
        let clean = try await LibraryHost.open(directory: cleanDir)
        let cleanFirst = try await importFixture(first, runtime: clean.runtime, root: cleanRoot)
        let cleanProgress = try await seedProgress(
            clean.runtime, bookId: cleanFirst.bookId, chapterOffset: 13
        )
        let cleanState = try await librarySnapshot(
            clean.runtime, dataDirectory: clean.dataDirectory
        )
        let cleanBackup = try await clean.runtime.request(
            ReaderM4.runtimeStorageBackupCreate, M4RuntimeStorageBackupCreateParams()
        ).value
        let cleanService = M4BackupService(
            dataDirectory: clean.dataDirectory, runtime: clean.runtime
        )
        let cleanProof = try await cleanService.observeLiveDatabase()
        let cleanJournal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "clean-explicit-\(UUID().uuidString.lowercased())",
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            rollbackBackupId: cleanBackup.backupId,
            rollbackSha256: cleanBackup.sha256,
            quarantineRestoredRules: false,
            parentPhase: .failed,
            failure: M4RestoreFailureRecord(original: "simulated lost ACK", recovery: nil),
            resources: [],
            rollbackLiveDatabase: cleanProof
        )
        try await cleanService.writeJournal(cleanJournal)
        await clean.runtime.close()

        let cleanCold = try await LibraryHost.open(directory: cleanDir)
        let cleanColdService = M4BackupService(
            dataDirectory: cleanCold.dataDirectory, runtime: cleanCold.runtime
        )
        let receipt = try await cleanColdService.rollbackExplicit(expectedLiveDatabase: cleanProof)
        XCTAssertEqual(receipt.backupId, cleanBackup.backupId)
        XCTAssertEqual(receipt.sha256, cleanBackup.sha256)
        let afterValue = try await cleanColdService.readJournal()
        let after = try XCTUnwrap(afterValue)
        XCTAssertEqual(after.parentPhase, .rolledBack)
        XCTAssertNil(after.failure?.recovery)
        await cleanCold.runtime.close()

        let reopened = try await LibraryHost.open(directory: cleanDir)
        let rolledBackState = try await librarySnapshot(
            reopened.runtime, dataDirectory: reopened.dataDirectory
        )
        XCTAssertEqual(rolledBackState, cleanState)
        XCTAssertEqual(
            rolledBackState.progress[progressKey(bookId: cleanFirst.bookId)],
            cleanProgress
        )
        await donor.runtime.close()
        await reopened.runtime.close()
    }

    func test09OriginalInventoryAndHonestUnavailableStates() async throws {
        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("library", isDirectory: true)
        )
        let source = try fixture("local-reading", "txt")
        let imported = try await importFixture(
            source, runtime: donor.runtime, root: donorRoot
        )
        let password = "M4 original inventory password"
        let donorService = M4BackupService(
            dataDirectory: donor.dataDirectory, runtime: donor.runtime
        )
        let exported = try await donorService.export(password: password)
        XCTAssertEqual(exported.localOriginals.first?.state, .verified)
        XCTAssertEqual(exported.localOriginals.first?.verifiedBytes?.sha256, try hash(source))

        let inventory = try await donorService.inspectOriginals(
            package: exported.file, password: password
        )
        XCTAssertEqual(inventory.packageSha256, exported.packageSha256)
        let row = try XCTUnwrap(inventory.originals.first)
        XCTAssertEqual(row.bookId, imported.bookId)
        XCTAssertEqual(row.state, .unincluded)
        XCTAssertEqual(row.original?.sha256, try hash(source))

        let targetRoot = try isolatedRoot()
        let target = try await LibraryHost.open(
            directory: targetRoot.appendingPathComponent("library", isDirectory: true)
        )
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )
        let content = try String(contentsOf: exported.file, encoding: .utf8)
        let inspection = try await service.inspectContent(
            content, password: password, includeLocalOriginals: true
        )
        let withoutSelection = try await service.prepareResources(
            inspection: inspection, supplied: []
        )
        XCTAssertEqual(withoutSelection.first?.phase, .unavailable)
        XCTAssertEqual(withoutSelection.first?.unavailableReason, .unincluded)

        let descriptorless = try rewriteInspection(
            inspection,
            localOriginals: [["bookId": "missing-book", "original": NSNull()]]
        )
        let missing = try await service.prepareResources(
            inspection: descriptorless, supplied: []
        )
        XCTAssertEqual(missing.first?.phase, .unavailable)
        XCTAssertEqual(missing.first?.unavailableReason, .missingDescriptor)
        var unexpectedRejected = false
        do {
            _ = try await service.prepareResources(
                inspection: descriptorless,
                supplied: [.init(bookId: "missing-book", file: source)]
            )
        } catch let failure as M4BackupFailure {
            XCTAssertEqual(failure, .unexpectedOriginal(bookId: "missing-book"))
            unexpectedRejected = true
        }
        XCTAssertTrue(unexpectedRejected)

        let wrong = try fixture("m1-window", "epub")
        var wrongFileRejected = false
        do {
            _ = try await service.prepareResources(
                inspection: inspection,
                supplied: [.init(bookId: imported.bookId, file: wrong)]
            )
        } catch let failure as M4BackupFailure {
            switch failure {
            case .originalLengthMismatch, .originalHashMismatch:
                wrongFileRejected = true
            default:
                XCTFail("unexpected wrong-file failure: \(failure)")
            }
        }
        XCTAssertTrue(wrongFileRejected)
        let pendingAfterRejectedOriginals = try await service.pendingJournal()
        XCTAssertNil(pendingAfterRejectedOriginals)
        XCTAssertEqual(try backupFiles(target.dataDirectory), [])
        XCTAssertEqual(
            LibraryBackupLocalOriginal(
                bookId: "descriptorless", original: nil
            ).state,
            .missingDescriptor
        )

        let first = URL(fileURLWithPath: "/tmp/first.epub")
        let second = URL(fileURLWithPath: "/tmp/second.txt")
        var selection = M4BackupOriginalSelection()
        selection.select(second, for: "book-b")
        selection.select(first, for: "book-a")
        XCTAssertEqual(selection.file(for: "book-a"), first)
        XCTAssertEqual(
            selection.originals().map(\.bookId), ["book-a", "book-b"]
        )
        selection.remove(bookId: "book-a")
        XCTAssertEqual(selection.originals().map(\.bookId), ["book-b"])
        await donor.runtime.close()
        await target.runtime.close()
    }

    func openLegacyRuntime(_ directory: URL) async throws -> CoreRuntimeActor {
        try await CoreRuntimeActor.open(
            config: ReaderRuntimeConfig(dataDirectory: directory.path),
            host: SystemSurfaceHost()
        )
    }

    func directApply(
        package: URL, password: String, packageSha256: String,
        operationId: String, runtime: CoreRuntimeActor,
        quarantineRestoredRules: Bool = false
    ) async throws -> M4LibraryPackageRestoreApplyData {
        let content = try String(contentsOf: package, encoding: .utf8)
        return try await runtime.request(
            ReaderM4.libraryPackageRestoreApply,
            .init(
                operationId: operationId,
                packageSha256: packageSha256,
                password: password,
                content: content,
                quarantineRestoredRules: quarantineRestoredRules
            )
        ).value
    }

    func cachePackage(
        _ source: URL, sha256: String, in dataDirectory: URL
    ) throws {
        let cacheDirectory = dataDirectory.appendingPathComponent("m4-backups", isDirectory: true)
        try FileManager.default.createDirectory(
            at: cacheDirectory, withIntermediateDirectories: true
        )
        let target = cacheDirectory.appendingPathComponent(sha256 + ".readerbackup")
        if !FileManager.default.fileExists(atPath: target.path) {
            try FileManager.default.copyItem(at: source, to: target)
        }
    }

    private func rewriteInspection(
        _ inspection: M4LibraryPackageInspectData,
        localOriginals: [[String: Any]]
    ) throws -> M4LibraryPackageInspectData {
        var object = try XCTUnwrap(
            JSONSerialization.jsonObject(
                with: JSONEncoder().encode(inspection)
            ) as? [String: Any]
        )
        object["localOriginals"] = localOriginals
        return try JSONDecoder().decode(
            M4LibraryPackageInspectData.self,
            from: JSONSerialization.data(withJSONObject: object)
        )
    }

    func shelfIDs(_ library: LibraryHost) async throws -> [String] {
        try await shelfIDs(library.runtime)
    }

    func shelfIDs(_ runtime: CoreRuntimeActor) async throws -> [String] {
        let data = try await runtime.request(ReaderM1.bookshelfList, .init(
            sourceKind: .all,
            contentKind: .text,
            sortBy: .title,
            sortDirection: .ascending,
            offset: 0,
            limit: 100
        )).value
        return data.books.map { "\($0.sourceId):\($0.bookId)" }
    }

    func backupFiles(_ dataDirectory: URL) throws -> [String] {
        let directory = dataDirectory.appendingPathComponent(
            "backups", isDirectory: true
        )
        guard FileManager.default.fileExists(atPath: directory.path) else {
            return []
        }
        return try FileManager.default.contentsOfDirectory(atPath: directory.path)
    }

    func corruptPackage(_ source: URL, in directory: URL) throws -> URL {
        var object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(contentsOf: source))
                as? [String: Any]
        )
        var sealed = try XCTUnwrap(object["sealed"] as? [String: Any])
        var ciphertext = try XCTUnwrap(sealed["ciphertextBase64"] as? String)
        ciphertext = (ciphertext.first == "A" ? "B" : "A")
            + String(ciphertext.dropFirst())
        sealed["ciphertextBase64"] = ciphertext
        object["sealed"] = sealed
        let target = directory.appendingPathComponent("corrupt.readerbackup")
        try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
            .write(to: target, options: .atomic)
        return target
    }

    private func jsonObject<T: Encodable>(_ value: T) throws -> [String: Any] {
        try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(value))
                as? [String: Any]
        )
    }
}
