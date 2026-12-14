import Foundation
import ReaderCoreBridge
@testable import ReaderApp
@testable import ReaderHost
import XCTest

@MainActor
final class M4BackupRollbackStatusTests: XCTestCase {
    func testS01CreateBackupUsesCoreLiveProofWithoutSecondaryObserver() async throws {
        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("library", isDirectory: true)
        )
        let source = try fixture("local-reading", "txt")
        let imported = try await importFixture(source, runtime: donor.runtime, root: donorRoot)
        let password = "m4-s01-proof-password"
        let exported = try await M4BackupService(
            dataDirectory: donor.dataDirectory, runtime: donor.runtime
        ).export(password: password)

        let targetRoot = try isolatedRoot()
        let target = try await LibraryHost.open(
            directory: targetRoot.appendingPathComponent("library", isDirectory: true)
        )
        let epub = try fixture("m1-window", "epub")
        _ = try await importFixture(epub, runtime: target.runtime, root: targetRoot)

        // Inject a failing secondary observer to prove restoreVerified consumes create.liveProof directly.
        let service = M4BackupService(
            dataDirectory: target.dataDirectory,
            runtime: target.runtime,
            liveDatabaseObserver: { _ in
                XCTFail("Secondary observeLiveDatabase() must not be called during backup creation")
                throw M4BackupFailure.rollbackAuthorizationRequired
            }
        )
        let expectedProof = try M4LiveDatabaseObserver.observe(dataDirectory: target.dataDirectory)
        let receipt = try await service.restore(
            package: exported.file,
            password: password,
            originals: [.init(bookId: imported.bookId, file: source)]
        )
        XCTAssertEqual(receipt.status, .committedCurrent)
        let journal = try await unwrapJournal(service)
        XCTAssertEqual(journal.rollbackKind, .physical)
        XCTAssertEqual(journal.rollbackLiveDatabase, expectedProof)
        await donor.runtime.close()
        await target.runtime.close()
    }

    func testS01CapabilityGateFallsBackToLogicalExportAndRejectsUnsupportedPhysicalRestore() async throws {
        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("library", isDirectory: true)
        )
        let source = try fixture("local-reading", "txt")
        let imported = try await importFixture(source, runtime: donor.runtime, root: donorRoot)
        let password = "m4-s01-fallback-password"
        let exported = try await M4BackupService(
            dataDirectory: donor.dataDirectory, runtime: donor.runtime
        ).export(password: password)

        let legacyRoot = try isolatedRoot()
        let legacyDir = legacyRoot.appendingPathComponent("legacy-library", isDirectory: true)
        try FileManager.default.createDirectory(at: legacyDir, withIntermediateDirectories: true)
        let legacyRuntime = try await M4BackupTests().openLegacyRuntime(legacyDir)
        let info = try await legacyRuntime.request(ReaderM1.coreInfo, EmptyParams()).value
        XCTAssertEqual(info.storageFormat?.capabilities?.physicalBackup, false)
        XCTAssertEqual(info.storageFormat?.capabilities?.physicalRestore, false)

        let service = M4BackupService(dataDirectory: legacyDir, runtime: legacyRuntime)
        let receipt = try await service.restore(
            package: exported.file,
            password: password,
            originals: [.init(bookId: imported.bookId, file: source)]
        )
        XCTAssertEqual(receipt.status, .committedCurrent)
        XCTAssertNil(receipt.rollbackBackupId)
        let journal = try await unwrapJournal(service)
        XCTAssertEqual(journal.rollbackKind, .portable)
        XCTAssertEqual(journal.rollbackBackupId, "")
        XCTAssertNil(journal.rollbackLiveDatabase)
        XCTAssertEqual(try M4BackupTests().backupFiles(legacyDir), [])

        let dummyProof = M4RuntimeStorageLiveDatabaseProof(
            schemaVersion: 1,
            databaseIdentity: String(repeating: "a", count: 64),
            libraryId: String(repeating: "b", count: 32),
            writerInstanceId: String(repeating: "c", count: 64),
            writeGeneration: "1:" + String(repeating: "d", count: 64)
        )
        do {
            _ = try await legacyRuntime.request(
                ReaderM4.runtimeStorageBackupRestore,
                .init(
                    operationId: "unsupported-\(UUID().uuidString.lowercased())",
                    backupId: String(repeating: "e", count: 32),
                    expectedSha256: String(repeating: "f", count: 64),
                    expectedLiveProof: dummyProof
                )
            )
            XCTFail("Expected unsupported physical restore to reject")
        } catch let failure as CoreRequestFailure {
            XCTAssertEqual(failure.m2Value.details?.reason, "physicalStorageUnsupported")
        }
        await donor.runtime.close()
        await legacyRuntime.close()
    }

    func testS02StaleLiveProofIsRecoverableAfterReobserveAndUserConfirmation() async throws {
        let root = try isolatedRoot()
        let library = try await LibraryHost.open(
            directory: root.appendingPathComponent("library", isDirectory: true)
        )
        let first = try fixture("local-reading", "txt")
        let firstBook = try await importFixture(first, runtime: library.runtime, root: root)
        _ = try await M4BackupTests().seedProgress(
            library.runtime, bookId: firstBook.bookId, chapterOffset: 11
        )
        let snapshotAtBackup = try await M4BackupTests().librarySnapshot(
            library.runtime, dataDirectory: library.dataDirectory
        )
        let backup = try await library.runtime.request(
            ReaderM4.runtimeStorageBackupCreate, M4RuntimeStorageBackupCreateParams()
        ).value
        let proofAtBackup = try M4LiveDatabaseObserver.validate(backup.liveProof)

        // Post-backup mutation advances writeGeneration.
        let second = try fixture("m1-window", "epub")
        let secondBook = try await importFixture(second, runtime: library.runtime, root: root)
        XCTAssertNotEqual(firstBook.bookId, secondBook.bookId)

        let service = M4BackupService(
            dataDirectory: library.dataDirectory, runtime: library.runtime
        )
        let journal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "s02-op-\(UUID().uuidString.lowercased())",
            packageSha256: String(repeating: "1", count: 64),
            bundleSha256: String(repeating: "1", count: 64),
            rollbackBackupId: backup.backupId,
            rollbackSha256: backup.sha256,
            quarantineRestoredRules: false,
            parentPhase: .failed,
            failure: M4RestoreFailureRecord(original: "apply failed", recovery: nil),
            resources: [],
            rollbackLiveDatabase: proofAtBackup,
            rollbackKind: .physical
        )
        try await service.writeJournal(journal)

        // Stale proof fails recoverably via Core without deadlocking or mutating DB.
        let attempt = try await service.attemptExplicitRollback(expectedLiveDatabase: proofAtBackup)
        guard case .staleLiveDatabase(let pending) = attempt else {
            return XCTFail("Expected .staleLiveDatabase, got \(attempt)")
        }
        XCTAssertEqual(pending.reason, .liveDatabaseChanged)
        XCTAssertTrue(pending.canExplicitRollback)
        XCTAssertTrue(pending.canKeepCurrentLibrary)
        XCTAssertNotEqual(pending.currentLiveDatabase, proofAtBackup)
        let afterStale = try await unwrapJournal(service)
        XCTAssertEqual(afterStale.rollbackDispatched, false)
        XCTAssertEqual(afterStale.parentPhase, .failed)

        // Re-observing live DB and confirming discarding post-backup changes succeeds.
        let freshProof = try await service.observeLiveDatabase()
        XCTAssertNotEqual(freshProof, proofAtBackup)
        let receipt = try await service.rollbackExplicit(expectedLiveDatabase: freshProof)
        XCTAssertEqual(receipt.backupId, backup.backupId)
        XCTAssertEqual(receipt.sha256, backup.sha256)
        let afterRollback = try await unwrapJournal(service)
        XCTAssertEqual(afterRollback.parentPhase, .rolledBack)
        XCTAssertEqual(afterRollback.rollbackDispatched, false)
        let snapshotAfter = try await M4BackupTests().librarySnapshot(
            library.runtime, dataDirectory: library.dataDirectory
        )
        XCTAssertEqual(snapshotAfter, snapshotAtBackup)
        await library.runtime.close()
    }

    func testS03AndQ7_10ColdStartReconcilesCurrentStatusWithoutReplayingApply() async throws {
        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("library", isDirectory: true)
        )
        let txt = try fixture("local-reading", "txt")
        let donorBook = try await importFixture(txt, runtime: donor.runtime, root: donorRoot)
        let password = "q7-10-current-password"
        let exported = try await M4BackupService(
            dataDirectory: donor.dataDirectory, runtime: donor.runtime
        ).export(password: password)

        let targetRoot = try isolatedRoot()
        let targetDir = targetRoot.appendingPathComponent("library", isDirectory: true)
        let target = try await LibraryHost.open(directory: targetDir)
        let epub = try fixture("m1-window", "epub")
        let originalBook = try await importFixture(epub, runtime: target.runtime, root: targetRoot)
        let expectedState = try await M4BackupTests().librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )

        let backup = try await target.runtime.request(
            ReaderM4.runtimeStorageBackupCreate, M4RuntimeStorageBackupCreateParams()
        ).value
        let proofAtBackup = try M4LiveDatabaseObserver.validate(backup.liveProof)
        let rollbackOpId = "physical-rollback-v1-\(UUID().uuidString.lowercased())"
        let restored = try await target.runtime.request(
            ReaderM4.runtimeStorageBackupRestore,
            .init(
                operationId: rollbackOpId,
                backupId: backup.backupId,
                expectedSha256: backup.sha256,
                expectedLiveProof: backup.liveProof
            )
        ).value
        XCTAssertTrue(restored.restored)

        // Simulate process crash after rollback committed in Core, before Host wrote .rolledBack.
        let service = M4BackupService(dataDirectory: targetDir, runtime: target.runtime)
        try M4BackupTests().cachePackage(exported.file, sha256: exported.packageSha256, in: targetDir)
        let crashedJournal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "quarantined-v1-\(UUID().uuidString.lowercased())",
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            rollbackBackupId: backup.backupId,
            rollbackSha256: backup.sha256,
            quarantineRestoredRules: true,
            parentPhase: .prepared,
            failure: M4RestoreFailureRecord(original: "crash after rollback", recovery: nil),
            resources: [],
            rollbackLiveDatabase: proofAtBackup,
            rollbackKind: .physical,
            rollbackDispatched: true,
            rollbackOperationId: rollbackOpId,
            rollbackDispatchLiveDatabase: proofAtBackup
        )
        try await service.writeJournal(crashedJournal)
        XCTAssertTrue(crashedJournal.requiresResume)
        await target.runtime.close()

        let cold = try await LibraryHost.open(directory: targetDir)
        let coldService = M4BackupService(dataDirectory: targetDir, runtime: cold.runtime)
        let pendingBeforeResume = try await coldService.pendingJournal()
        XCTAssertEqual(pendingBeforeResume, crashedJournal.operationId)

        // resumePending must query status first and NEVER replay libraryPackageRestoreApply.
        var rolledBackError: M4RestoreRolledBack?
        do {
            _ = try await coldService.resumePending(password: password)
            XCTFail("Expected resumePending to report M4RestoreRolledBack after reconciling current rollback")
        } catch let error as M4RestoreRolledBack {
            rolledBackError = error
        }
        XCTAssertNotNil(rolledBackError)
        let reconciledJournal = try await unwrapJournal(coldService)
        XCTAssertEqual(reconciledJournal.parentPhase, .rolledBack)
        XCTAssertEqual(reconciledJournal.rollbackDispatched, false)
        XCTAssertFalse(reconciledJournal.requiresResume)
        let pendingAfterReconcile = try await coldService.pendingJournal()
        XCTAssertNil(pendingAfterReconcile)
        let coldShelf = try await M4BackupTests().shelfIDs(cold)
        XCTAssertEqual(coldShelf, ["local:\(originalBook.bookId)"])
        XCTAssertNotEqual(donorBook.bookId, originalBook.bookId)
        let coldState = try await M4BackupTests().librarySnapshot(
            cold.runtime, dataDirectory: cold.dataDirectory
        )
        XCTAssertEqual(coldState, expectedState)
        await donor.runtime.close()
        await cold.runtime.close()
    }

    func testS03AndQ7_10ColdStartReconcilesHistoricalStatusAndLegacyJSONCompatibility() async throws {
        // Legacy journal JSON without new optional fields still decodes cleanly.
        let legacyJSON = """
        {
          "bundleSha256": "\(String(repeating: "a", count: 64))",
          "operationId": "legacy-op",
          "packageSha256": "\(String(repeating: "a", count: 64))",
          "parentPhase": "failed",
          "quarantineRestoredRules": false,
          "resources": [],
          "rollbackBackupId": "\(String(repeating: "b", count: 32))",
          "rollbackSha256": "\(String(repeating: "c", count: 64))",
          "schemaVersion": 1
        }
        """
        let decodedLegacy = try JSONDecoder().decode(
            M4RestoreJournal.self, from: Data(legacyJSON.utf8)
        )
        XCTAssertNil(decodedLegacy.rollbackDispatched)
        XCTAssertNil(decodedLegacy.rollbackOperationId)
        XCTAssertNil(decodedLegacy.rollbackDispatchLiveDatabase)
        XCTAssertFalse(decodedLegacy.requiresResume)

        let targetRoot = try isolatedRoot()
        let targetDir = targetRoot.appendingPathComponent("library", isDirectory: true)
        let target = try await LibraryHost.open(directory: targetDir)
        let txt = try fixture("local-reading", "txt")
        let firstBook = try await importFixture(txt, runtime: target.runtime, root: targetRoot)
        let password = "q7-10-historical-password"
        let exportedFromTarget = try await M4BackupService(
            dataDirectory: targetDir, runtime: target.runtime
        ).export(password: password)

        _ = try await importFixture(try fixture("m1-window", "epub"), runtime: target.runtime, root: targetRoot)
        let backup = try await target.runtime.request(
            ReaderM4.runtimeStorageBackupCreate, M4RuntimeStorageBackupCreateParams()
        ).value
        let proofAtBackup = try M4LiveDatabaseObserver.validate(backup.liveProof)
        let rollbackOpId = "physical-rollback-v1-\(UUID().uuidString.lowercased())"
        _ = try await target.runtime.request(
            ReaderM4.runtimeStorageBackupRestore,
            .init(
                operationId: rollbackOpId,
                backupId: backup.backupId,
                expectedSha256: backup.sha256,
                expectedLiveProof: backup.liveProof
            )
        ).value

        // Subsequent logical restore of the same library rotates writer_instance_id, making rollbackOpId historical.
        let replaceOpId = "replace-after-rollback-\(UUID().uuidString.lowercased())"
        let applied = try await M4BackupTests().directApply(
            package: exportedFromTarget.file,
            password: password,
            packageSha256: exportedFromTarget.packageSha256,
            operationId: replaceOpId,
            runtime: target.runtime
        )
        XCTAssertEqual(applied.status, .committedCurrent)
        await target.runtime.close()

        let cold = try await LibraryHost.open(directory: targetDir)
        let coldService = M4BackupService(dataDirectory: targetDir, runtime: cold.runtime)
        let dispatchedJournal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "old-parent-\(UUID().uuidString.lowercased())",
            packageSha256: String(repeating: "d", count: 64),
            bundleSha256: String(repeating: "d", count: 64),
            rollbackBackupId: backup.backupId,
            rollbackSha256: backup.sha256,
            quarantineRestoredRules: false,
            parentPhase: .failed,
            failure: M4RestoreFailureRecord(original: "apply failed", recovery: nil),
            resources: [],
            rollbackLiveDatabase: proofAtBackup,
            rollbackKind: .physical,
            rollbackDispatched: true,
            rollbackOperationId: rollbackOpId,
            rollbackDispatchLiveDatabase: proofAtBackup
        )
        try await coldService.writeJournal(dispatchedJournal)
        XCTAssertTrue(dispatchedJournal.requiresResume)

        let outcome = try await coldService.reconcilePendingRollback()
        guard case .rolledBack(let receipt) = outcome else {
            return XCTFail("Expected .rolledBack for historical status, got \(outcome)")
        }
        XCTAssertEqual(receipt?.backupId, backup.backupId)
        XCTAssertEqual(receipt?.sha256, backup.sha256)
        let converged = try await unwrapJournal(coldService)
        XCTAssertEqual(converged.parentPhase, .rolledBack)
        XCTAssertEqual(converged.rollbackDispatched, false)
        XCTAssertFalse(converged.requiresResume)
        let historicalShelf = try await M4BackupTests().shelfIDs(cold)
        XCTAssertEqual(historicalShelf, ["local:\(firstBook.bookId)"])
        await cold.runtime.close()
    }

    func testS03AndQ7_10NotCommittedUnknownAndRpcFailurePreserveSafeExits() async throws {
        let root = try isolatedRoot()
        let libraryDir = root.appendingPathComponent("library", isDirectory: true)
        let library = try await LibraryHost.open(directory: libraryDir)
        let epub = try fixture("m1-window", "epub")
        let book = try await importFixture(epub, runtime: library.runtime, root: root)
        let backup = try await library.runtime.request(
            ReaderM4.runtimeStorageBackupCreate, M4RuntimeStorageBackupCreateParams()
        ).value
        let proofAtBackup = try M4LiveDatabaseObserver.validate(backup.liveProof)
        let service = M4BackupService(dataDirectory: libraryDir, runtime: library.runtime)

        // 1) notCommitted: stops in pendingDecision without auto-retry or apply replay; supports explicit rollback.
        let uncommittedOp = "physical-rollback-v1-\(UUID().uuidString.lowercased())"
        let notCommittedJournal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "parent-not-committed-\(UUID().uuidString.lowercased())",
            packageSha256: String(repeating: "2", count: 64),
            bundleSha256: String(repeating: "2", count: 64),
            rollbackBackupId: backup.backupId,
            rollbackSha256: backup.sha256,
            quarantineRestoredRules: false,
            parentPhase: .failed,
            failure: M4RestoreFailureRecord(original: "failed", recovery: nil),
            resources: [],
            rollbackLiveDatabase: proofAtBackup,
            rollbackKind: .physical,
            rollbackDispatched: true,
            rollbackOperationId: uncommittedOp,
            rollbackDispatchLiveDatabase: proofAtBackup
        )
        try await service.writeJournal(notCommittedJournal)
        let notCommittedOutcome = try await service.reconcilePendingRollback()
        guard case .pendingDecision(let pendingNotCommitted) = notCommittedOutcome else {
            return XCTFail("Expected .pendingDecision for notCommitted, got \(notCommittedOutcome)")
        }
        XCTAssertEqual(pendingNotCommitted.reason, .dispatchedNotCommitted)
        XCTAssertTrue(pendingNotCommitted.canExplicitRollback)
        XCTAssertTrue(pendingNotCommitted.canKeepCurrentLibrary)
        XCTAssertEqual(pendingNotCommitted.currentLiveDatabase, proofAtBackup)

        do {
            _ = try await service.resumePending(password: "unused")
            XCTFail("Expected rollbackDecisionRequired for notCommitted")
        } catch let failure as M4BackupFailure {
            XCTAssertEqual(failure, .rollbackDecisionRequired(.dispatchedNotCommitted))
        }
        let stillPending = try await unwrapJournal(service)
        XCTAssertEqual(stillPending.rollbackDispatched, true)
        XCTAssertTrue(stillPending.requiresResume)

        // 2) unknown (D8 missing expectedLiveProof) + "keep current library" exit.
        let unknownJournal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "parent-unknown-\(UUID().uuidString.lowercased())",
            packageSha256: String(repeating: "3", count: 64),
            bundleSha256: String(repeating: "3", count: 64),
            rollbackBackupId: backup.backupId,
            rollbackSha256: backup.sha256,
            quarantineRestoredRules: false,
            parentPhase: .prepared,
            failure: nil,
            resources: [],
            rollbackLiveDatabase: nil,
            rollbackKind: .physical,
            rollbackDispatched: true,
            rollbackOperationId: uncommittedOp,
            rollbackDispatchLiveDatabase: nil
        )
        try await service.writeJournal(unknownJournal)
        let unknownOutcome = try await service.reconcilePendingRollback()
        guard case .pendingDecision(let pendingUnknown) = unknownOutcome else {
            return XCTFail("Expected .pendingDecision for unknown, got \(unknownOutcome)")
        }
        XCTAssertEqual(pendingUnknown.reason, .dispatchedUnknown)
        XCTAssertTrue(pendingUnknown.canExplicitRollback)
        XCTAssertTrue(pendingUnknown.canKeepCurrentLibrary)

        // User chooses "保留当前书库" -> clears journal, keeps library and Core backup intact.
        _ = try await service.abandonPendingRollback()
        let readAfterAbandon = try await service.readJournal()
        XCTAssertNil(readAfterAbandon)
        let pendingAfterAbandon = try await service.pendingJournal()
        XCTAssertNil(pendingAfterAbandon)
        let shelfAfterAbandon = try await M4BackupTests().shelfIDs(library)
        XCTAssertEqual(shelfAfterAbandon, ["local:\(book.bookId)"])
        let backupsAfterAbandon = try M4BackupTests().backupFiles(libraryDir)
        XCTAssertFalse(backupsAfterAbandon.isEmpty)

        // 3) Status RPC failure preserves state without advancing apply or mutating terminal phase.
        try await service.writeJournal(notCommittedJournal)
        await library.runtime.close()
        do {
            _ = try await service.reconcilePendingRollback()
            XCTFail("Expected status RPC failure when runtime is closed")
        } catch {}
        let preserved = try await unwrapJournal(service)
        XCTAssertEqual(preserved.parentPhase, .failed)
        XCTAssertEqual(preserved.rollbackDispatched, true)
        XCTAssertEqual(preserved.rollbackOperationId, uncommittedOp)
        XCTAssertTrue(preserved.requiresResume)
    }

    func testS03RollbackBlockedProvidesExplicitRollbackAndKeepCurrentLibraryExits() async throws {
        let root = try isolatedRoot()
        let libraryDir = root.appendingPathComponent("library", isDirectory: true)
        let library = try await LibraryHost.open(directory: libraryDir)
        let first = try fixture("local-reading", "txt")
        let firstBook = try await importFixture(first, runtime: library.runtime, root: root)
        let backupState = try await M4BackupTests().librarySnapshot(
            library.runtime, dataDirectory: libraryDir
        )
        let backup = try await library.runtime.request(
            ReaderM4.runtimeStorageBackupCreate, M4RuntimeStorageBackupCreateParams()
        ).value
        let second = try fixture("m1-window", "epub")
        let secondBook = try await importFixture(second, runtime: library.runtime, root: root)
        let service = M4BackupService(dataDirectory: libraryDir, runtime: library.runtime)

        // Enter .rollbackBlocked via legacy .rollbackRequired without live proof.
        let blockedJournal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "legacy-blocked-\(UUID().uuidString.lowercased())",
            packageSha256: String(repeating: "4", count: 64),
            bundleSha256: String(repeating: "4", count: 64),
            rollbackBackupId: backup.backupId,
            rollbackSha256: backup.sha256,
            quarantineRestoredRules: false,
            parentPhase: .rollbackBlocked,
            failure: M4RestoreFailureRecord(
                original: "legacy apply failed",
                recovery: "Blocked automatic rollback for legacy journal without live DB proof"
            ),
            resources: []
        )
        try await service.writeJournal(blockedJournal)
        let outcome = try await service.reconcilePendingRollback()
        guard case .pendingDecision(let pending) = outcome else {
            return XCTFail("Expected .pendingDecision for .rollbackBlocked, got \(outcome)")
        }
        XCTAssertEqual(pending.reason, .missingLegacyAuthorization)
        XCTAssertTrue(pending.canExplicitRollback)
        XCTAssertTrue(pending.canKeepCurrentLibrary)

        // Exit A: "保留当前书库" clears blocking journal and preserves both books.
        _ = try await service.abandonPendingRollback()
        let journalAfterAbandon = try await service.readJournal()
        XCTAssertNil(journalAfterAbandon)
        let shelfAfterBlockedAbandon = try await M4BackupTests().shelfIDs(library)
        XCTAssertEqual(
            Set(shelfAfterBlockedAbandon),
            Set(["local:\(firstBook.bookId)", "local:\(secondBook.bookId)"])
        )

        // Exit B: From .rollbackBlocked, re-observe and confirm explicit rollback restores backup state.
        try await service.writeJournal(blockedJournal)
        let freshProof = try await service.observeLiveDatabase()
        let receipt = try await service.rollbackExplicit(expectedLiveDatabase: freshProof)
        XCTAssertEqual(receipt.backupId, backup.backupId)
        let settled = try await unwrapJournal(service)
        XCTAssertEqual(settled.parentPhase, .rolledBack)
        XCTAssertEqual(settled.rollbackDispatched, false)
        let restoredState = try await M4BackupTests().librarySnapshot(
            library.runtime, dataDirectory: libraryDir
        )
        XCTAssertEqual(restoredState, backupState)
        await library.runtime.close()
    }

    func testS03FailedPhaseWithDispatchedRollbackCurrentReconcilesOnResumePending() async throws {
        let setup = try await prepareFailedDispatchedRollbackFixture(
            password: "failed-dispatched-current-password",
            operationPrefix: "failed-dispatched",
            originalFailure: "apply failed before rollback",
            performCoreRollback: true
        )
        await setup.library.runtime.close()

        let cold = try await LibraryHost.open(directory: setup.libraryDir)
        let coldService = M4BackupService(dataDirectory: setup.libraryDir, runtime: cold.runtime)
        let pendingBefore = try await coldService.pendingJournal()
        XCTAssertEqual(pendingBefore, setup.journal.operationId)

        var rolledBackError: M4RestoreRolledBack?
        do {
            _ = try await coldService.resumePending(password: setup.password)
            XCTFail("Expected resumePending to reconcile .current rollback and throw M4RestoreRolledBack")
        } catch let error as M4RestoreRolledBack {
            rolledBackError = error
        }
        XCTAssertEqual(rolledBackError?.originalError, "apply failed before rollback")
        let reconciled = try await unwrapJournal(coldService)
        XCTAssertEqual(reconciled.parentPhase, .rolledBack)
        XCTAssertEqual(reconciled.rollbackDispatched, false)
        XCTAssertFalse(reconciled.requiresResume)
        let pendingAfter = try await coldService.pendingJournal()
        XCTAssertNil(pendingAfter)
        let coldShelf = try await M4BackupTests().shelfIDs(cold)
        XCTAssertEqual(coldShelf, ["local:\(setup.bookId)"])
        let coldState = try await M4BackupTests().librarySnapshot(
            cold.runtime, dataDirectory: setup.libraryDir
        )
        XCTAssertEqual(coldState, setup.expectedState)
        await cold.runtime.close()
    }

    func testS03StatusRpcFailureDuringResumePendingPreservesDispatchedJournal() async throws {
        let setup = try await prepareFailedDispatchedRollbackFixture(
            password: "status-rpc-failure-resume-password",
            operationPrefix: "rpc-fail-resume",
            originalFailure: "apply failed",
            performCoreRollback: false
        )
        let service = M4BackupService(dataDirectory: setup.libraryDir, runtime: setup.library.runtime)
        await setup.library.runtime.close()

        var resumeThrew = false
        do {
            _ = try await service.resumePending(password: setup.password)
            XCTFail("Expected resumePending to fail when status RPC fails")
        } catch {
            resumeThrew = true
        }
        XCTAssertTrue(resumeThrew)

        let preserved = try await unwrapJournal(service)
        XCTAssertEqual(preserved.parentPhase, .failed)
        XCTAssertEqual(preserved.rollbackDispatched, true)
        XCTAssertEqual(preserved.rollbackOperationId, setup.rollbackOpId)
        XCTAssertTrue(preserved.requiresResume)
        let pendingAfterFail = try await service.pendingJournal()
        XCTAssertEqual(pendingAfterFail, setup.journal.operationId)

        let reopened = try await LibraryHost.open(directory: setup.libraryDir)
        let shelfAfter = try await M4BackupTests().shelfIDs(reopened)
        XCTAssertEqual(shelfAfter, ["local:\(setup.bookId)"])
        let stateAfter = try await M4BackupTests().librarySnapshot(
            reopened.runtime, dataDirectory: setup.libraryDir
        )
        XCTAssertEqual(stateAfter, setup.expectedState)
        await reopened.runtime.close()
    }

    private func prepareFailedDispatchedRollbackFixture(
        password: String,
        operationPrefix: String,
        originalFailure: String,
        performCoreRollback: Bool
    ) async throws -> (
        libraryDir: URL,
        library: LibraryHost,
        bookId: String,
        expectedState: M4BackupTests.LibrarySnapshot,
        password: String,
        rollbackOpId: String,
        journal: M4RestoreJournal
    ) {
        let root = try isolatedRoot()
        let libraryDir = root.appendingPathComponent("library", isDirectory: true)
        let library = try await LibraryHost.open(directory: libraryDir)
        let book = try await importFixture(
            try fixture("local-reading", "txt"), runtime: library.runtime, root: root
        )
        let expectedState = try await M4BackupTests().librarySnapshot(
            library.runtime, dataDirectory: libraryDir
        )
        let exported = try await M4BackupService(
            dataDirectory: libraryDir, runtime: library.runtime
        ).export(password: password)
        let backup = try await library.runtime.request(
            ReaderM4.runtimeStorageBackupCreate, M4RuntimeStorageBackupCreateParams()
        ).value
        let proofAtBackup = try M4LiveDatabaseObserver.validate(backup.liveProof)
        let rollbackOpId = "physical-rollback-v1-\(UUID().uuidString.lowercased())"
        if performCoreRollback {
            let restored = try await library.runtime.request(
                ReaderM4.runtimeStorageBackupRestore,
                .init(
                    operationId: rollbackOpId,
                    backupId: backup.backupId,
                    expectedSha256: backup.sha256,
                    expectedLiveProof: backup.liveProof
                )
            ).value
            XCTAssertTrue(restored.restored)
        }
        let service = M4BackupService(dataDirectory: libraryDir, runtime: library.runtime)
        try M4BackupTests().cachePackage(exported.file, sha256: exported.packageSha256, in: libraryDir)
        let journal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "\(operationPrefix)-\(UUID().uuidString.lowercased())",
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            rollbackBackupId: backup.backupId,
            rollbackSha256: backup.sha256,
            quarantineRestoredRules: false,
            parentPhase: .failed,
            failure: M4RestoreFailureRecord(original: originalFailure, recovery: nil),
            resources: [],
            rollbackLiveDatabase: proofAtBackup,
            rollbackKind: .physical,
            rollbackDispatched: true,
            rollbackOperationId: rollbackOpId,
            rollbackDispatchLiveDatabase: proofAtBackup
        )
        try await service.writeJournal(journal)
        XCTAssertTrue(journal.requiresResume)
        return (libraryDir, library, book.bookId, expectedState, password, rollbackOpId, journal)
    }

    private func unwrapJournal(
        _ service: M4BackupService,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws -> M4RestoreJournal {
        let value = try await service.readJournal()
        return try XCTUnwrap(value, file: file, line: line)
    }
}
