import Foundation
import ReaderCoreBridge

enum M4RestoreParentPhase: String, Codable, Sendable {
    case prepared
    case failed
    case reconcileRequired
    case rollbackRequired
    case rollbackBlocked
    case committedCurrent
    case committedHistorical
    case rolledBack
}

enum M4RestoreResourcePhase: String, Codable, Sendable {
    case pending
    case persisted
    case finalized
    case rolledBack
    case unavailable
}

enum M4RestoreUnavailableReason: String, Codable, Sendable {
    case missingDescriptor
    case unincluded
    case unavailableTarget
}

struct M4RestoreFailureRecord: Codable, Sendable {
    let original: String
    var recovery: String?
}

struct M4RestoreResourceJournal: Codable, Sendable {
    let bookId: String
    let original: M4LocalBookOriginalData?
    var phase: M4RestoreResourcePhase
    var unavailableReason: M4RestoreUnavailableReason?
}

enum M4RollbackKind: String, Codable, Sendable {
    case physical
    case portable
}

struct M4RestoreJournal: Codable, Sendable {
    static let currentSchemaVersion = 1
    static let maximumOriginals = 10_000

    let schemaVersion: Int
    let operationId: String
    let packageSha256: String
    let bundleSha256: String
    let rollbackBackupId: String
    let rollbackSha256: String
    let quarantineRestoredRules: Bool
    var parentPhase: M4RestoreParentPhase
    var failure: M4RestoreFailureRecord?
    var resources: [M4RestoreResourceJournal]
    var rollbackLiveDatabase: M4LiveDatabaseProof?
    var rollbackKind: M4RollbackKind?
    var rollbackDispatched: Bool?
    var rollbackOperationId: String?
    var rollbackDispatchLiveDatabase: M4LiveDatabaseProof?

    init(
        schemaVersion: Int,
        operationId: String,
        packageSha256: String,
        bundleSha256: String,
        rollbackBackupId: String,
        rollbackSha256: String,
        quarantineRestoredRules: Bool,
        parentPhase: M4RestoreParentPhase,
        failure: M4RestoreFailureRecord?,
        resources: [M4RestoreResourceJournal],
        rollbackLiveDatabase: M4LiveDatabaseProof? = nil,
        rollbackKind: M4RollbackKind? = nil,
        rollbackDispatched: Bool? = nil,
        rollbackOperationId: String? = nil,
        rollbackDispatchLiveDatabase: M4LiveDatabaseProof? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.operationId = operationId
        self.packageSha256 = packageSha256
        self.bundleSha256 = bundleSha256
        self.rollbackBackupId = rollbackBackupId
        self.rollbackSha256 = rollbackSha256
        self.quarantineRestoredRules = quarantineRestoredRules
        self.parentPhase = parentPhase
        self.failure = failure
        self.resources = resources
        self.rollbackLiveDatabase = rollbackLiveDatabase
        self.rollbackKind = rollbackKind
        self.rollbackDispatched = rollbackDispatched
        self.rollbackOperationId = rollbackOperationId
        self.rollbackDispatchLiveDatabase = rollbackDispatchLiveDatabase
    }

    var effectiveRollbackKind: M4RollbackKind {
        rollbackKind ?? (rollbackBackupId.isEmpty ? .portable : .physical)
    }

    var requiresResume: Bool {
        if rollbackDispatched == true,
           parentPhase != .rolledBack,
           parentPhase != .committedHistorical {
            return true
        }
        switch parentPhase {
        case .prepared, .reconcileRequired, .rollbackRequired:
            return true
        case .committedCurrent:
            return resources.contains {
                $0.phase == .pending || $0.phase == .persisted
            }
        case .failed, .rollbackBlocked, .committedHistorical, .rolledBack:
            return false
        }
    }

    var isCurrent: Bool {
        parentPhase == .committedCurrent
    }
}
