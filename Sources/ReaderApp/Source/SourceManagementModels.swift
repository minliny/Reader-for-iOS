import ReaderCoreBridge

struct SourceImportPreview: Sendable {
    let params: M2SourceImportParams
    let existing: M2SourceListEntry?
}

struct GroupedSourceImportPreview: Sendable {
    let revision: Int64
    let candidates: [M2SourceImportParams]
    let existingVersions: [String: String]
    let existingWithoutVersion: Set<String>
    let groups: [M2SourceGroupRecord]
    let memberships: [M2SourceGroupMembership]
}

enum SourceGroupingBackend: Sendable, Equatable {
    case catalogMutation
    case derivedBookSource
}

struct SourceGroupedImportRow: Identifiable, Sendable {
    enum Status: Sendable, Equatable {
        case imported, failed
    }

    let id: String
    let name: String
    let status: Status
    let groupName: String?
    let error: String?
}

struct SourceGroupedImportReport: Sendable {
    let backend: SourceGroupingBackend
    let rows: [SourceGroupedImportRow]
    let atomicReceipt: M2RulesMutationReceiptSourceImportGrouped?

    var importedCount: Int { rows.filter { $0.status == .imported }.count }
    var failedCount: Int { rows.filter { $0.status == .failed }.count }
}

struct SourceGroupMutationOutcome: Sendable {
    let action: M2SourceGroupMutateDataAction
    let groupId: String
    let affectedSourceIds: [String]
    let receipts: [M2RulesMutationReceipt]
    let attemptedSourceIds: [String]
    let failures: [SourceGroupMutationFailure]
    let compensatedSourceIds: [String]

    init(action: M2SourceGroupMutateDataAction, groupId: String, affectedSourceIds: [String],
         receipts: [M2RulesMutationReceipt], attemptedSourceIds: [String] = [],
         failures: [SourceGroupMutationFailure] = [], compensatedSourceIds: [String] = []) {
        self.action = action
        self.groupId = groupId
        self.affectedSourceIds = affectedSourceIds
        self.receipts = receipts
        self.attemptedSourceIds = attemptedSourceIds
        self.failures = failures
        self.compensatedSourceIds = compensatedSourceIds
    }

    var isComplete: Bool { failures.isEmpty }
    var failedSourceIds: [String] { Array(Set(failures.map(\.sourceId))).sorted() }
    var unresolvedSourceIds: [String] {
        Array(Set(failures.filter { $0.phase == .unresolved }.map(\.sourceId))).sorted()
    }
    var unappliedSourceIds: [String] {
        Array(Set(failures.filter {
            $0.phase == .edit || $0.phase == .notAttempted
        }.map(\.sourceId))).sorted()
    }
    var compensationFailedSourceIds: [String] {
        Array(Set(failures.filter { $0.phase == .compensation }.map(\.sourceId))).sorted()
    }
}

struct SourceGroupMutationFailure: Sendable, Equatable {
    enum Phase: Sendable, Equatable {
        case edit
        case compensation
        case notAttempted
        case unresolved
    }

    let sourceId: String
    let phase: Phase
    let message: String
}
