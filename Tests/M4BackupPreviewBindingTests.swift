import Foundation
import ReaderCoreBridge
@testable import ReaderApp
@testable import ReaderHost
import XCTest

@MainActor
final class M4BackupPreviewBindingTests: XCTestCase {
    func testRestoreRejectsPackageChangedAfterPreviewAndInvalidFingerprintsWithoutSideEffects() async throws {
        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("library", isDirectory: true)
        )
        let targetRoot = try isolatedRoot()
        let target = try await LibraryHost.open(
            directory: targetRoot.appendingPathComponent("library", isDirectory: true)
        )
        let service = M4BackupService(dataDirectory: target.dataDirectory, runtime: target.runtime)
        var capturedError: Error?
        do {
            let source = try fixture("local-reading", "txt")
            _ = try await importFixture(source, runtime: donor.runtime, root: donorRoot)
            let donorService = M4BackupService(dataDirectory: donor.dataDirectory, runtime: donor.runtime)
            let password = "ios-s04-preview-binding-password"
            let packageA = try await donorService.export(password: password)

            _ = try await donor.runtime.request(
                ReaderM1.bookmarkCreate,
                .init(bookName: "added-after-A", content: "second-package")
            ).value
            let packageB = try await donorService.export(password: password)
            XCTAssertNotEqual(packageA.packageSha256, packageB.packageSha256)

            let selectedURL = targetRoot.appendingPathComponent("selected.readerbackup")
            try Data(contentsOf: packageA.file).write(to: selectedURL, options: .atomic)

            let previewA = try await service.inspectPackage(package: selectedURL, password: password)
            XCTAssertEqual(previewA.inspection.packageSha256, packageA.packageSha256)
            XCTAssertEqual(previewA.originals.count, 1)

            // Replace selected file with another valid package sealed under the same password.
            try Data(contentsOf: packageB.file).write(to: selectedURL, options: .atomic)
            let dbBefore = try await service.observeLiveDatabase()

            do {
                _ = try await service.restore(
                    package: selectedURL,
                    password: password,
                    expectedPackageSha256: previewA.inspection.packageSha256
                )
                XCTFail("Expected M4BackupFailure.previewMismatch")
            } catch let failure as M4BackupFailure {
                XCTAssertEqual(failure, .previewMismatch)
                XCTAssertFalse((failure.errorDescription ?? "").isEmpty)
            }
            try await assertZeroSideEffects(
                service: service, dataDirectory: target.dataDirectory,
                unexpectedCachedSha: packageB.packageSha256, expectedDb: dbBefore
            )

            // Invalid expected fingerprints must also be rejected before any cache, backup, or journal write.
            for invalid in ["", "not-a-sha256", String(repeating: "A", count: 64), String(repeating: "a", count: 63)] {
                do {
                    _ = try await service.restore(
                        package: selectedURL,
                        password: password,
                        expectedPackageSha256: invalid
                    )
                    XCTFail("Expected M4BackupFailure.previewMismatch for invalid fingerprint '\(invalid)'")
                } catch let failure as M4BackupFailure {
                    XCTAssertEqual(failure, .previewMismatch)
                }
                try await assertZeroSideEffects(
                    service: service, dataDirectory: target.dataDirectory,
                    unexpectedCachedSha: packageB.packageSha256, expectedDb: dbBefore
                )
            }

            // Re-previewing B binds B's SHA-256 and restores cleanly.
            let previewB = try await service.inspectPackage(package: selectedURL, password: password)
            XCTAssertEqual(previewB.inspection.packageSha256, packageB.packageSha256)
            let receipt = try await service.restore(
                package: selectedURL,
                password: password,
                expectedPackageSha256: previewB.inspection.packageSha256
            )
            XCTAssertEqual(receipt.status, .committedCurrent)
            XCTAssertEqual(receipt.packageSha256, packageB.packageSha256)
            let dbAfter = try await service.observeLiveDatabase()
            XCTAssertNotEqual(dbAfter, dbBefore)
        } catch {
            capturedError = error
        }
        await donor.runtime.close()
        await target.runtime.close()
        if let capturedError {
            throw capturedError
        }
    }

    private func assertZeroSideEffects(
        service: M4BackupService,
        dataDirectory: URL,
        unexpectedCachedSha: String,
        expectedDb: M4LiveDatabaseProof
    ) async throws {
        let pending = try await service.pendingJournal()
        XCTAssertNil(pending)
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: dataDirectory.appendingPathComponent("m4-restore-journal.json").path
        ))
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: dataDirectory
                .appendingPathComponent("m4-backups", isDirectory: true)
                .appendingPathComponent(unexpectedCachedSha + ".readerbackup")
                .path
        ))
        let backupsDir = dataDirectory.appendingPathComponent("backups", isDirectory: true)
        let backups = FileManager.default.fileExists(atPath: backupsDir.path)
            ? try FileManager.default.contentsOfDirectory(atPath: backupsDir.path)
            : []
        XCTAssertTrue(backups.isEmpty, "Unexpected physical backup files: \(backups)")
        let observedDb = try await service.observeLiveDatabase()
        XCTAssertEqual(observedDb, expectedDb)
    }

    func testPackageBindingStateTransitionsAndErrorPreservation() {
        let packageA = URL(fileURLWithPath: "/tmp/package-a.readerbackup")
        let packageB = URL(fileURLWithPath: "/tmp/package-b.readerbackup")
        let originalFile = URL(fileURLWithPath: "/tmp/book-1.txt")
        let shaA = String(repeating: "a", count: 64)
        let shaB = String(repeating: "b", count: 64)

        var state = M4BackupPackageBindingState()
        XCTAssertFalse(state.canRestore)

        // Selecting a package enables inspect only; restore stays disabled until previewed.
        state.selectPackage(packageA)
        XCTAssertEqual(state.selectedPackage, packageA)
        XCTAssertNil(state.preview)
        XCTAssertFalse(state.canRestore)

        let previewA = makePackagePreview(packageSha256: shaA, bookId: "book-1")
        state.applyInspection(previewA)
        XCTAssertTrue(state.canRestore)
        XCTAssertEqual(state.preview?.packageSha256, shaA)
        XCTAssertEqual(state.originals.count, 1)

        state.selection.select(originalFile, for: "book-1")
        XCTAssertEqual(state.selection.file(for: "book-1"), originalFile)

        let receiptA = LibraryRestoreReceipt(
            operationId: "op-1",
            packageSha256: shaA,
            status: .committedCurrent,
            rollbackBackupId: "0123456789abcdef0123456789abcdef",
            resources: []
        )
        state.applyRestore(receiptA)
        XCTAssertEqual(state.restoreReceipt, receiptA)

        // Beginning a new inspection clears any stale restoreReceipt immediately.
        state.beginInspect()
        XCTAssertNil(state.restoreReceipt)
        XCTAssertTrue(state.canRestore)

        // Failing inspect clears the stale preview, originals, and original selections.
        state.failInspect()
        XCTAssertNil(state.preview)
        XCTAssertTrue(state.originals.isEmpty)
        XCTAssertTrue(state.selection.files.isEmpty)
        XCTAssertFalse(state.canRestore)

        // Re-inspecting and selecting an original again, then failing restore with a non-mismatch error:
        // restoreReceipt clears, while preview, originals, and selected original stay intact.
        state.applyInspection(previewA)
        state.selection.select(originalFile, for: "book-1")
        state.applyRestore(receiptA)
        state.failRestore(M4BackupFailure.journalConflict)
        XCTAssertNil(state.restoreReceipt)
        XCTAssertTrue(state.canRestore)
        XCTAssertEqual(state.preview?.packageSha256, shaA)
        XCTAssertEqual(state.originals.count, 1)
        XCTAssertEqual(state.selection.file(for: "book-1"), originalFile)

        // Failing restore with previewMismatch withdraws preview, originals, selection, and receipt.
        state.failRestore(M4BackupFailure.previewMismatch)
        XCTAssertFalse(state.canRestore)
        XCTAssertNil(state.preview)
        XCTAssertTrue(state.originals.isEmpty)
        XCTAssertTrue(state.selection.files.isEmpty)
        XCTAssertNil(state.restoreReceipt)

        // Failing restore with packageHashMismatch also withdraws preview, originals, selection, and receipt.
        state.applyInspection(previewA)
        state.selection.select(originalFile, for: "book-1")
        state.applyRestore(receiptA)
        state.failRestore(M4BackupFailure.packageHashMismatch)
        XCTAssertFalse(state.canRestore)
        XCTAssertNil(state.preview)
        XCTAssertTrue(state.originals.isEmpty)
        XCTAssertTrue(state.selection.files.isEmpty)
        XCTAssertNil(state.restoreReceipt)

        // Picking a new package resets preview, originals, selection, and receipt.
        state.applyInspection(makePackagePreview(packageSha256: shaB, bookId: "book-2"))
        state.selection.select(originalFile, for: "book-2")
        state.applyRestore(receiptA)
        state.selectPackage(packageB)
        XCTAssertEqual(state.selectedPackage, packageB)
        XCTAssertFalse(state.canRestore)
        XCTAssertNil(state.preview)
        XCTAssertTrue(state.originals.isEmpty)
        XCTAssertTrue(state.selection.files.isEmpty)
        XCTAssertNil(state.restoreReceipt)

        // Direct clearPreview() clears preview, originals, and selection.
        state.applyInspection(previewA)
        state.selection.select(originalFile, for: "book-1")
        state.clearPreview()
        XCTAssertFalse(state.canRestore)
        XCTAssertNil(state.preview)
        XCTAssertTrue(state.originals.isEmpty)
        XCTAssertTrue(state.selection.files.isEmpty)
    }

    func testRollbackPendingDecisionStateMachineDualExitsAndConfirmationGuards() {
        var state = M4BackupPackageBindingState()
        XCTAssertNil(state.beginExplicitRollbackConfirmation())
        XCTAssertFalse(state.consumeExplicitRollbackConfirmation(generation: 1))

        // 1) .rollbackBlocked has pendingJournal() == nil, yet reconcilePendingRollback() surfaces .missingLegacyAuthorization.
        let legacyBlocked = M4RollbackRecoveryPending(
            operationId: "op-blocked",
            rollbackOperationId: nil,
            reason: .missingLegacyAuthorization,
            currentLiveDatabase: nil,
            message: "缺少自动回滚授权信息",
            canExplicitRollback: true,
            canKeepCurrentLibrary: true
        )
        state.applyReconciliation(.pendingDecision(legacyBlocked), pendingOperation: nil)
        XCTAssertFalse(state.hasPendingOperation)
        XCTAssertEqual(state.pendingDecision, legacyBlocked)

        let pageBlocked = state.pageState(exported: nil, message: legacyBlocked.message, isBusy: false)
        XCTAssertFalse(pageBlocked.hasPendingOperation)
        XCTAssertEqual(pageBlocked.pendingDecision?.reason, .missingLegacyAuthorization)
        XCTAssertEqual(pageBlocked.pendingDecision?.canExplicitRollback, true)
        XCTAssertEqual(pageBlocked.pendingDecision?.canKeepCurrentLibrary, true)

        // Secondary confirmation is generation-guarded and one-shot; cancellation blocks execution.
        let gen1 = state.beginExplicitRollbackConfirmation()
        XCTAssertEqual(gen1, 1)
        state.cancelExplicitRollbackConfirmation()
        XCTAssertNil(state.pendingConfirmationGeneration)
        XCTAssertFalse(state.consumeExplicitRollbackConfirmation(generation: 1))

        let gen2 = state.beginExplicitRollbackConfirmation()
        XCTAssertEqual(gen2, 2)
        XCTAssertFalse(state.consumeExplicitRollbackConfirmation(generation: 1))
        XCTAssertTrue(state.consumeExplicitRollbackConfirmation(generation: 2))
        XCTAssertFalse(state.consumeExplicitRollbackConfirmation(generation: 2))

        // 2) Stale live proof transitions to .liveDatabaseChanged without auto-retrying or opening confirmation.
        let stalePending = M4RollbackRecoveryPending(
            operationId: "op-blocked",
            rollbackOperationId: "rb-1",
            reason: .liveDatabaseChanged,
            currentLiveDatabase: nil,
            message: "备份之后的更改将被丢弃",
            canExplicitRollback: true,
            canKeepCurrentLibrary: true
        )
        state.applyExplicitRollback(.staleLiveDatabase(stalePending), pendingOperation: nil)
        XCTAssertEqual(state.pendingDecision?.reason, .liveDatabaseChanged)
        XCTAssertNil(state.pendingConfirmationGeneration)
        let pageStale = state.pageState(exported: nil, message: stalePending.message, isBusy: false)
        XCTAssertEqual(pageStale.pendingDecision?.reason, .liveDatabaseChanged)
        XCTAssertEqual(pageStale.pendingDecision?.canExplicitRollback, true)
        XCTAssertEqual(pageStale.pendingDecision?.canKeepCurrentLibrary, true)

        // Transient reconciliation failure or .none reconciliation preserves active liveDatabaseChanged decision until resolved.
        state.failReconciliation(pendingOperation: nil)
        XCTAssertEqual(state.pendingDecision?.reason, .liveDatabaseChanged)
        state.applyReconciliation(.none, pendingOperation: nil)
        XCTAssertEqual(state.pendingDecision?.reason, .liveDatabaseChanged)

        // 3) User confirms again after re-observing -> explicit rollback succeeds and clears pending decision.
        let gen3 = state.beginExplicitRollbackConfirmation()
        XCTAssertEqual(gen3, 3)
        XCTAssertTrue(state.consumeExplicitRollbackConfirmation(generation: 3))
        let receipt = M4PhysicalRollbackReceipt(
            backupId: String(repeating: "a", count: 32),
            sha256: String(repeating: "b", count: 64),
            revokedResourceGrants: 0,
            resourceEvidenceRequiringValidation: 0
        )
        state.applyExplicitRollback(.rolledBack(receipt), pendingOperation: nil)
        XCTAssertNil(state.pendingDecision)
        XCTAssertNil(state.pendingConfirmationGeneration)
        XCTAssertFalse(state.hasPendingOperation)

        // 4) dispatchedNotCommitted and dispatchedUnknown map cleanly and clear on "保留当前书库" (abandon).
        for (reason, uiReason) in [
            (M4PendingRollbackDecisionReason.dispatchedNotCommitted, M4BackupPendingDecisionReasonUiState.dispatchedNotCommitted),
            (.dispatchedUnknown, .dispatchedUnknown),
        ] {
            let pending = M4RollbackRecoveryPending(
                operationId: "op-\(reason.rawValue)",
                rollbackOperationId: "rb-\(reason.rawValue)",
                reason: reason,
                currentLiveDatabase: nil,
                message: "pending \(reason.rawValue)",
                canExplicitRollback: true,
                canKeepCurrentLibrary: true
            )
            state.applyReconciliation(.pendingDecision(pending), pendingOperation: pending.operationId)
            XCTAssertTrue(state.hasPendingOperation)
            let ui = state.pageState(exported: nil, message: pending.message, isBusy: false)
            XCTAssertEqual(ui.pendingDecision?.reason, uiReason)
            _ = state.beginExplicitRollbackConfirmation()
            state.applyAbandonPendingRollback(.none, pendingOperation: nil)
            XCTAssertNil(state.pendingDecision)
            XCTAssertNil(state.pendingConfirmationGeneration)
            XCTAssertFalse(state.hasPendingOperation)
        }

        // 5) Reconciling a finished rollback clears pending decision and stale restoreReceipt.
        state.applyRestore(LibraryRestoreReceipt(
            operationId: "op-old",
            packageSha256: String(repeating: "c", count: 64),
            status: .committedCurrent,
            rollbackBackupId: nil,
            resources: []
        ))
        state.applyReconciliation(.rolledBack(receipt), pendingOperation: nil)
        XCTAssertNil(state.pendingDecision)
        XCTAssertNil(state.restoreReceipt)
        XCTAssertFalse(state.hasPendingOperation)
    }

    func testRollbackBlockedServiceReconciliationDrivesBindingStateDualExits() async throws {
        let root = try isolatedRoot()
        let library = try await LibraryHost.open(
            directory: root.appendingPathComponent("library", isDirectory: true)
        )
        let first = try fixture("local-reading", "txt")
        _ = try await importFixture(first, runtime: library.runtime, root: root)
        let backup = try await library.runtime.request(
            ReaderM4.runtimeStorageBackupCreate, M4RuntimeStorageBackupCreateParams()
        ).value
        let second = try fixture("m1-window", "epub")
        _ = try await importFixture(second, runtime: library.runtime, root: root)
        let service = M4BackupService(dataDirectory: library.dataDirectory, runtime: library.runtime)
        let blocked = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: "ui-blocked-\(UUID().uuidString.lowercased())",
            packageSha256: String(repeating: "5", count: 64),
            bundleSha256: String(repeating: "5", count: 64),
            rollbackBackupId: backup.backupId,
            rollbackSha256: backup.sha256,
            quarantineRestoredRules: false,
            parentPhase: .rollbackBlocked,
            failure: M4RestoreFailureRecord(original: "legacy failed", recovery: "需要确认"),
            resources: []
        )
        try await service.writeJournal(blocked)

        // Page load uses reconcilePendingRollback() because pendingJournal() is nil for .rollbackBlocked.
        let pendingOp = try await service.pendingJournal()
        XCTAssertNil(pendingOp)
        let outcome = try await service.reconcilePendingRollback()
        var state = M4BackupPackageBindingState()
        state.applyReconciliation(outcome, pendingOperation: pendingOp)
        XCTAssertEqual(state.pendingDecision?.reason, .missingLegacyAuthorization)

        // Exit 1: keep current library via abandonPendingRollback().
        let abandonOutcome = try await service.abandonPendingRollback()
        state.applyAbandonPendingRollback(abandonOutcome, pendingOperation: try await service.pendingJournal())
        XCTAssertNil(state.pendingDecision)
        XCTAssertFalse(state.hasPendingOperation)

        // Exit 2: re-write blocked journal, confirm, re-observe, and attemptExplicitRollback().
        try await service.writeJournal(blocked)
        state.applyReconciliation(
            try await service.reconcilePendingRollback(),
            pendingOperation: try await service.pendingJournal()
        )
        let gen = try XCTUnwrap(state.beginExplicitRollbackConfirmation())
        XCTAssertTrue(state.consumeExplicitRollbackConfirmation(generation: gen))
        let freshProof = try await service.observeLiveDatabase()
        let result = try await service.attemptExplicitRollback(expectedLiveDatabase: freshProof)
        state.applyExplicitRollback(result, pendingOperation: try await service.pendingJournal())
        guard case .rolledBack = result else {
            return XCTFail("Expected .rolledBack, got \(result)")
        }
        XCTAssertNil(state.pendingDecision)
        await library.runtime.close()
    }

    private func makePackagePreview(packageSha256: String, bookId: String) -> M4BackupPackagePreview {
        let inspection = M4LibraryPackageInspectData(
            format: "reader.library.package",
            version: 2,
            packageSha256: packageSha256,
            byteLength: 1024,
            createdAtUnixMillis: 1_700_000_000_000,
            scope: "coreLibraryMetadata",
            resourcesIncluded: false,
            counts: M4LibraryPackageInspectCounts(
                books: 1,
                shelfEntries: 1,
                progressEntries: 0,
                historyEntries: 0,
                bookmarks: 0,
                highlights: 0,
                groups: 0,
                readRecords: 0,
                sources: 0,
                configurationEntries: 0
            )
        )
        return M4BackupPackagePreview(
            inspection: inspection,
            originals: [LibraryBackupLocalOriginal(bookId: bookId, original: nil)]
        )
    }
}
