import Foundation
import ReaderCoreBridge

struct M4RollbackPoint: Sendable {
    let kind: M4RollbackKind
    let backupId: String
    let sha256: String
    let liveDatabase: M4LiveDatabaseProof?
}

extension M4BackupService {
    /// Observes the current live database and reconciles any interrupted physical rollback dispatch.
    public func reconcilePendingRollback() async throws -> M4RollbackRecoveryOutcome {
        guard !operationInFlight else {
            throw M4BackupFailure.journalConflict
        }
        operationInFlight = true
        defer { operationInFlight = false }
        guard let journal = try readJournal() else {
            return .none
        }
        if journal.rollbackDispatched == true {
            return try await reconcileDispatchedRollback(journal)
        }
        if journal.parentPhase == .rollbackBlocked {
            let current = try? await observeLiveDatabase()
            return .pendingDecision(M4RollbackRecoveryPending(
                operationId: journal.operationId,
                rollbackOperationId: journal.rollbackOperationId,
                reason: .missingLegacyAuthorization,
                currentLiveDatabase: current,
                message: journal.failure?.recovery
                    ?? "缺少自动回滚授权信息，请确认后重新回滚（备份之后的更改将被丢弃）或保留当前书库。",
                canExplicitRollback: true,
                canKeepCurrentLibrary: true
            ))
        }
        return .none
    }

    /// Attempts an explicit physical rollback, returning either a committed receipt or a recoverable stale-proof exit.
    public func attemptExplicitRollback(
        expectedLiveDatabase: M4LiveDatabaseProof
    ) async throws -> M4ExplicitRollbackResult {
        guard !operationInFlight else {
            throw M4BackupFailure.journalConflict
        }
        operationInFlight = true
        defer { operationInFlight = false }
        guard var journal = try readJournal() else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        if journal.rollbackDispatched == true {
            switch try await reconcileDispatchedRollback(journal) {
            case .rolledBack(let receipt):
                return .rolledBack(receipt ?? M4PhysicalRollbackReceipt(
                    backupId: journal.rollbackBackupId,
                    sha256: journal.rollbackSha256,
                    revokedResourceGrants: 0,
                    resourceEvidenceRequiringValidation: 0
                ))
            case .pendingDecision:
                journal = try readJournal() ?? journal
            case .none:
                break
            }
        }
        guard journal.parentPhase == .prepared
            || journal.parentPhase == .failed
            || journal.parentPhase == .reconcileRequired
            || journal.parentPhase == .rollbackBlocked else {
            throw journal.rollbackLiveDatabase == nil
                ? M4BackupFailure.rollbackAuthorizationRequired
                : M4BackupFailure.parentHistorical
        }
        if journal.parentPhase != .rollbackBlocked, journal.rollbackLiveDatabase == nil {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        guard journal.effectiveRollbackKind == .physical,
              !journal.rollbackBackupId.isEmpty else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        let observedParent = try await parentStatus(journal)
        guard observedParent.status == .missing else {
            throw M4BackupFailure.parentHistorical
        }
        let rollbackOperationId = "physical-rollback-v1-\(UUID().uuidString.lowercased())"
        journal.rollbackDispatched = true
        journal.rollbackOperationId = rollbackOperationId
        journal.rollbackDispatchLiveDatabase = expectedLiveDatabase
        try writeJournal(journal)
        return try await dispatchPhysicalRollback(
            journal: journal,
            rollbackOperationId: rollbackOperationId,
            expectedLiveDatabase: expectedLiveDatabase
        )
    }

    /// Executes an explicit physical rollback, throwing `rollbackLiveDatabaseChanged` if Core reports stale proof.
    public func rollbackExplicit(
        expectedLiveDatabase: M4LiveDatabaseProof
    ) async throws -> M4PhysicalRollbackReceipt {
        switch try await attemptExplicitRollback(expectedLiveDatabase: expectedLiveDatabase) {
        case .rolledBack(let receipt):
            return receipt
        case .staleLiveDatabase:
            throw M4BackupFailure.rollbackLiveDatabaseChanged
        }
    }

    /// Clears a blocked or uncommitted rollback journal when the user chooses to keep the current library.
    @discardableResult
    public func abandonPendingRollback() async throws -> M4RollbackRecoveryOutcome {
        guard !operationInFlight else {
            throw M4BackupFailure.journalConflict
        }
        operationInFlight = true
        defer { operationInFlight = false }
        guard let journal = try readJournal() else {
            return .none
        }
        if journal.rollbackDispatched == true {
            let outcome = try await reconcileDispatchedRollback(journal)
            if case .rolledBack = outcome {
                return outcome
            }
        } else {
            guard journal.parentPhase == .rollbackBlocked
                || journal.parentPhase == .failed
                || journal.parentPhase == .prepared
                || journal.parentPhase == .reconcileRequired
                || journal.parentPhase == .rollbackRequired else {
                throw M4BackupFailure.journalConflict
            }
        }
        if FileManager.default.fileExists(atPath: journalURL.path) {
            try FileManager.default.removeItem(at: journalURL)
        }
        cleanupStagedOriginals(in: journal)
        return .none
    }

    func createRollbackPoint(password: String) async throws -> M4RollbackPoint {
        let info = try await runtime.request(ReaderM1.coreInfo, EmptyParams()).value
        let capabilities = info.storageFormat?.capabilities
        if capabilities?.physicalBackup == true, capabilities?.physicalRestore == true {
            let rollback = try await runtime.request(
                ReaderM4.runtimeStorageBackupCreate,
                M4RuntimeStorageBackupCreateParams()
            ).value
            guard Self.isBackupId(rollback.backupId),
                  Self.isSHA256(rollback.sha256),
                  Self.isSupportedBackupFormat(
                      rollback.format, version: rollback.schemaUserVersion
                  ) else {
                throw M4BackupFailure.invalidEnvelope
            }
            let liveDatabase = try M4LiveDatabaseObserver.validate(rollback.liveProof)
            return M4RollbackPoint(
                kind: .physical,
                backupId: rollback.backupId,
                sha256: rollback.sha256,
                liveDatabase: liveDatabase
            )
        }
        guard info.storageFormat?.portableSnapshotSupported == true,
              capabilities?.logicalExport == true,
              capabilities?.logicalRestore == true else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        let exported = try await exportVerifiedEnvelope(password: password)
        return M4RollbackPoint(
            kind: .portable,
            backupId: "",
            sha256: exported.packageSha256,
            liveDatabase: nil
        )
    }

    func reconcileDispatchedBeforeResume(_ journal: M4RestoreJournal) async throws {
        guard journal.rollbackDispatched == true else { return }
        switch try await reconcileDispatchedRollback(journal) {
        case .rolledBack:
            throw M4RestoreRolledBack(
                originalError: journal.failure?.original ?? "physical rollback completed"
            )
        case .pendingDecision(let pending):
            throw M4BackupFailure.rollbackDecisionRequired(pending.reason)
        case .none:
            break
        }
    }

    func reconcileDispatchedRollback(
        _ initial: M4RestoreJournal
    ) async throws -> M4RollbackRecoveryOutcome {
        var journal = initial
        guard let rollbackOperationId = journal.rollbackOperationId,
              !rollbackOperationId.isEmpty else {
            let current = try? await observeLiveDatabase()
            return .pendingDecision(M4RollbackRecoveryPending(
                operationId: journal.operationId,
                rollbackOperationId: nil,
                reason: .dispatchedUnknown,
                currentLiveDatabase: current,
                message: "无法确认上次回滚是否完成，请选择重新回滚（备份之后的更改将被丢弃）或保留当前书库。",
                canExplicitRollback: true,
                canKeepCurrentLibrary: true
            ))
        }
        let expectedProof = (journal.rollbackDispatchLiveDatabase ?? journal.rollbackLiveDatabase)?
            .runtimeProof
        let statusData = try await runtime.request(
            ReaderM4.runtimeStorageBackupRestoreStatus,
            .init(operationId: rollbackOperationId, expectedLiveProof: expectedProof)
        ).value
        guard statusData.operationId == rollbackOperationId else {
            throw M4BackupFailure.invalidEnvelope
        }
        switch statusData.status {
        case .current, .historical:
            let receipt = try statusData.receipt.map {
                try M4PhysicalRollbackValidation.receipt(
                    from: $0,
                    expectedBackupId: journal.rollbackBackupId,
                    expectedSha256: journal.rollbackSha256
                )
            }
            journal.parentPhase = .rolledBack
            journal.rollbackDispatched = false
            journal.failure?.recovery = statusData.status == .historical
                ? "书库已被之后的恢复操作替换。"
                : nil
            try writeJournal(journal)
            return .rolledBack(receipt)
        case .notCommitted, .unknown:
            let isNotCommitted = statusData.status == .notCommitted
            let reason: M4PendingRollbackDecisionReason = isNotCommitted
                ? .dispatchedNotCommitted
                : .dispatchedUnknown
            let message = isNotCommitted
                ? "上次回滚尚未提交，请选择重新回滚（备份之后的更改将被丢弃）或保留当前书库。"
                : "无法确认上次回滚是否完成，请选择重新回滚（备份之后的更改将被丢弃）或保留当前书库。"
            if journal.failure != nil {
                journal.failure?.recovery = message
            } else {
                journal.failure = M4RestoreFailureRecord(
                    original: "physical rollback pending decision",
                    recovery: message
                )
            }
            try writeJournal(journal)
            let currentLive = statusData.liveProof.flatMap {
                try? M4LiveDatabaseObserver.validate($0)
            }
            return .pendingDecision(M4RollbackRecoveryPending(
                operationId: journal.operationId,
                rollbackOperationId: rollbackOperationId,
                reason: reason,
                currentLiveDatabase: currentLive,
                message: message,
                canExplicitRollback: true,
                canKeepCurrentLibrary: true
            ))
        }
    }

    func resolveRollbackRequired(
        _ initial: M4RestoreJournal
    ) async throws -> M4RestoreJournal {
        var journal = initial
        let observed: M4LibraryPackageRestoreStatusData
        do {
            observed = try await parentStatus(journal)
        } catch {
            journal.failure?.recovery =
                "Core status could not be reconciled: \(Self.describe(error))"
            do {
                try writeJournal(journal)
            } catch {
                throw M4BackupReconciliationFailure(
                    originalError: journal.failure?.original ?? "restore failed",
                    reconciliationError: Self.describe(error)
                )
            }
            throw M4BackupReconciliationFailure(
                originalError: journal.failure?.original ?? "restore failed",
                reconciliationError: Self.describe(error)
            )
        }
        switch observed.status {
        case .committedCurrent:
            journal.parentPhase = .committedCurrent
            try writeJournal(journal)
            return journal
        case .committedHistorical:
            journal.parentPhase = .committedHistorical
            try writeJournal(journal)
            throw M4BackupFailure.parentHistorical
        case .missing:
            journal.parentPhase = .rollbackBlocked
            journal.failure?.recovery =
                "Blocked automatic rollback for legacy journal without live DB proof"
            try writeJournal(journal)
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
    }

    private func dispatchPhysicalRollback(
        journal initial: M4RestoreJournal,
        rollbackOperationId: String,
        expectedLiveDatabase: M4LiveDatabaseProof
    ) async throws -> M4ExplicitRollbackResult {
        var journal = initial
        do {
            let result = try await runtime.request(
                ReaderM4.runtimeStorageBackupRestore,
                .init(
                    operationId: rollbackOperationId,
                    backupId: journal.rollbackBackupId,
                    expectedSha256: journal.rollbackSha256,
                    expectedLiveProof: expectedLiveDatabase.runtimeProof
                )
            ).value
            try M4PhysicalRollbackValidation.requireSuccess(
                result,
                operationId: rollbackOperationId,
                backupId: journal.rollbackBackupId,
                expectedSha256: journal.rollbackSha256
            )
            journal.parentPhase = .rolledBack
            journal.rollbackDispatched = false
            journal.failure?.recovery = nil
            try writeJournal(journal)
            return .rolledBack(M4PhysicalRollbackReceipt(
                backupId: result.backupId,
                sha256: result.sha256,
                revokedResourceGrants: result.revokedResourceGrants,
                resourceEvidenceRequiringValidation: result.resourceEvidenceRequiringValidation
            ))
        } catch let failure as CoreRequestFailure
            where failure.m2Value.details?.reason == "physicalRestoreLiveProofStale"
                && failure.recoverable != false {
            journal.rollbackDispatched = false
            let message = "备份之后书库已发生新的写入，继续回滚将丢弃备份之后的更改。"
            if journal.failure != nil {
                journal.failure?.recovery = message
            }
            try? writeJournal(journal)
            let observed = try? await observeLiveDatabase()
            return .staleLiveDatabase(M4RollbackRecoveryPending(
                operationId: journal.operationId,
                rollbackOperationId: rollbackOperationId,
                reason: .liveDatabaseChanged,
                currentLiveDatabase: observed,
                message: message,
                canExplicitRollback: true,
                canKeepCurrentLibrary: true
            ))
        } catch let failure as CoreRequestFailure
            where failure.m2Value.details?.reason == "physicalStorageUnsupported" {
            journal.rollbackDispatched = false
            try? writeJournal(journal)
            throw failure
        }
    }
}
