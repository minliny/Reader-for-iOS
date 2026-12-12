import Foundation
import ReaderCoreBridge
import ReaderHost

@MainActor
final class SourceManagementCoordinator {
    enum Failure: Error {
        case invalidDraft
        case invalidSubscription
        case importPreviewChanged
        case operationInFlight
        case conditionalEditUnavailable
        case standaloneGroupUnavailable
        case loginUnavailable
        case loginHostUnavailable
        case originalUnresolved(M2RulesMutationApplyParams, any Error)
        case loginCleanup(host: (any Error)?, report: (any Error)?)
    }

    let runtime: CoreRuntimeActor
    let network: NetworkAndWebHost?
    let grouping: SourceGroupingBackend
    let checkBatch = SourceCheckBatch()
    let importBatch = SourceImportBatch()
    private var mutating = false
    private(set) var pendingMutation: M2RulesMutationApplyParams?
#if DEBUG
    var mutationApplyForTesting: ((M2RulesMutationApplyParams) async throws -> M2RulesMutationReceipt)?
    var mutationQueryForTesting: ((M2RulesMutationQueryParams) async throws -> M2RulesMutationQueryData)?
    var sequentialGroupEditForTesting: ((M2SourceImportParams, String) async throws -> M2RulesMutationReceipt)?
#endif

    init(runtime: CoreRuntimeActor, network: NetworkAndWebHost? = nil,
         grouping: SourceGroupingBackend = .derivedBookSource) {
        self.runtime = runtime
        self.network = network
        self.grouping = grouping
    }

    var supportsStandaloneGroups: Bool { grouping == .catalogMutation }

    func list(_ params: M2SourceListParams = .init()) async throws -> M2SourceListData {
        try await runtime.request(ReaderM2.sourceList, params).value
    }

    func groups() async throws -> M2SourceGroupCatalogData {
        try await runtime.request(ReaderM2.sourceGroupCatalog, .init()).value
    }

    func filter(groupId: String, enabledOnly: Bool = false) async throws -> [M2SourceListEntry] {
        let memberships = try await groups().memberships
        let ids = Set(memberships.filter { $0.groupId == groupId }.map(\.sourceId))
        return try await list(.init(enabledOnly: enabledOnly)).sources.filter { ids.contains($0.sourceId) }
    }

    func previewImport(_ params: M2SourceImportParams) async throws -> SourceImportPreview {
        let admitted = try importCandidate(params)
        return .init(params: admitted, existing: try await list(.init(sourceId: admitted.sourceId)).sources.first)
    }

    func confirmImport(_ preview: SourceImportPreview) async throws -> M2RulesMutationReceipt {
        guard preview.existing == nil, preview.params.expectedVersion == nil else {
            throw Failure.importPreviewChanged
        }
        return try await apply(.sourceImport(.init(params: preview.params))) {
            guard try await self.list(.init(sourceId: preview.params.sourceId)).sources.isEmpty
            else { throw Failure.importPreviewChanged }
        }
    }

    /// Step one admits every document item and snapshots Core's group/version fences.
    func previewGroupedImport(_ document: Data) async throws -> GroupedSourceImportPreview {
        let candidates = try decodeImportCandidates(document)
        var seen: Set<String> = []
        for candidate in candidates {
            guard let id = candidate.sourceId, seen.insert(id).inserted else { throw Failure.invalidDraft }
        }
        let catalog = try await groups()
        let existing = try await list().sources
        let versions = Dictionary(uniqueKeysWithValues: existing.compactMap { source in
            source.sourceVersion.map { (source.sourceId, $0) }
        })
        return .init(
            revision: catalog.revision,
            candidates: candidates,
            existingVersions: versions,
            existingWithoutVersion: Set(existing.filter { $0.sourceVersion == nil }.map(\.sourceId)),
            groups: catalog.groups,
            memberships: catalog.memberships
        )
    }

    private func decodeImportCandidates(_ document: Data) throws -> [M2SourceImportParams] {
        let parsed = try JSONDecoder().decode(ReaderM1JSONValue.self, from: document)
        let items: [ReaderM1JSONValue]
        switch parsed {
        case .array(let entries): items = entries
        case .object: items = [parsed]
        default: throw Failure.invalidDraft
        }
        guard (1...10_000).contains(items.count) else { throw Failure.invalidDraft }
        return try items.map { value in
            guard case .object(let source) = value else { throw Failure.invalidDraft }
            return try importCandidate(.init(bookSource: source))
        }
    }

    func confirmGroupedImport(_ preview: GroupedSourceImportPreview, selected: Set<String>,
                              strategy: M2SourceGroupedImportParamsStrategy,
                              targetGroupId: String? = nil, targetGroupName: String? = nil) async throws
        -> SourceGroupedImportReport {
        if targetGroupId != nil, targetGroupName != nil { throw Failure.invalidDraft }
        let targetName = try validatedTargetGroupName(
            preview, strategy: strategy, targetGroupId: targetGroupId, targetGroupName: targetGroupName
        )
        let items = try selectedGroupedItems(preview, selected: selected)
        switch grouping {
        case .catalogMutation:
            return try await confirmCatalogGroupedImport(
                preview, items: items, selected: selected, strategy: strategy,
                targetGroupId: targetGroupId, targetGroupName: targetGroupName
            )
        case .derivedBookSource:
            return try await confirmDerivedGroupedImport(
                preview, items: items, strategy: strategy, targetGroupId: targetGroupId,
                targetName: targetName
            )
        }
    }

    private func selectedGroupedItems(
        _ preview: GroupedSourceImportPreview, selected: Set<String>
    ) throws -> [M2SourceImportParams] {
        var items: [M2SourceImportParams] = []
        for candidate in preview.candidates {
            guard let id = candidate.sourceId, selected.contains(id) else { continue }
            if preview.existingWithoutVersion.contains(id) { throw Failure.conditionalEditUnavailable }
            items.append(.init(
                sourceId: candidate.sourceId, name: candidate.name, baseUrl: candidate.baseUrl,
                rules: candidate.rules, bookSource: candidate.bookSource,
                useSourceReplacement: candidate.useSourceReplacement,
                expectedVersion: preview.existingVersions[id]
            ))
        }
        guard !items.isEmpty, items.count == selected.count else { throw Failure.invalidDraft }
        return items
    }

    private func validatedTargetGroupName(
        _ preview: GroupedSourceImportPreview, strategy: M2SourceGroupedImportParamsStrategy,
        targetGroupId: String?, targetGroupName: String?
    ) throws -> String? {
        if strategy == .preserve {
            guard targetGroupId == nil, targetGroupName == nil else { throw Failure.invalidDraft }
            return nil
        }
        if let targetGroupId {
            if targetGroupId.isEmpty { return "" }
            guard let group = preview.groups.first(where: { $0.groupId == targetGroupId }) else {
                throw Failure.importPreviewChanged
            }
            return group.name
        }
        guard let targetGroupName else { throw Failure.invalidDraft }
        let name = try validatedGroupName(targetGroupName)
        guard !preview.groups.contains(where: { $0.name == name }) else { throw Failure.invalidDraft }
        return name
    }

    private func confirmCatalogGroupedImport(
        _ preview: GroupedSourceImportPreview, items: [M2SourceImportParams], selected: Set<String>,
        strategy: M2SourceGroupedImportParamsStrategy, targetGroupId: String?, targetGroupName: String?
    ) async throws -> SourceGroupedImportReport {
        let receipt = try await apply(.sourceImportGrouped(.init(params: .init(
            expectedRevision: preview.revision, strategy: strategy, targetGroupId: targetGroupId,
            targetGroupName: targetGroupName, items: items
        )))) {
            let catalog = try await self.groups()
            guard catalog.revision == preview.revision else { throw Failure.importPreviewChanged }
            let current = try await self.list()
            let versions = Dictionary(uniqueKeysWithValues: current.sources.compactMap { source in
                source.sourceVersion.map { (source.sourceId, $0) }
            })
            for id in selected where preview.existingVersions[id] != nil {
                guard versions[id] == preview.existingVersions[id] else {
                    throw Failure.importPreviewChanged
                }
            }
        }
        guard case .sourceImportGrouped(let terminal) = receipt else {
            throw Failure.invalidDraft
        }
        let names = Dictionary(uniqueKeysWithValues: preview.groups.map { ($0.groupId, $0.name) })
        let rows = terminal.data.results.map { result in
            SourceGroupedImportRow(
                id: result.sourceId,
                name: result.name ?? result.sourceId,
                status: result.status == .imported ? .imported : .failed,
                groupName: result.groupId.flatMap { names[$0] } ?? targetGroupName,
                error: result.error
            )
        }
        return .init(backend: .catalogMutation, rows: rows, atomicReceipt: terminal)
    }

    private func confirmDerivedGroupedImport(
        _ preview: GroupedSourceImportPreview, items: [M2SourceImportParams],
        strategy: M2SourceGroupedImportParamsStrategy, targetGroupId: String?, targetName: String?
    ) async throws -> SourceGroupedImportReport {
        let current = try await list().sources
        let currentByID = Dictionary(uniqueKeysWithValues: current.map { ($0.sourceId, $0) })
        let previewIDs = Set(preview.existingVersions.keys).union(preview.existingWithoutVersion)
        guard Set(currentByID.keys) == previewIDs else {
            throw Failure.importPreviewChanged
        }
        for (id, expected) in preview.existingVersions {
            guard currentByID[id]?.sourceVersion == expected else {
                throw Failure.importPreviewChanged
            }
        }
        if let targetGroupId, !targetGroupId.isEmpty {
            let catalog = try await groups()
            guard catalog.groups.contains(where: { $0.groupId == targetGroupId }) else {
                throw Failure.importPreviewChanged
            }
        }

        let names = Dictionary(uniqueKeysWithValues: preview.groups.map { ($0.groupId, $0.name) })
        let memberships = Dictionary(uniqueKeysWithValues: preview.memberships.map {
            ($0.sourceId, $0.groupId.isEmpty ? "" : names[$0.groupId] ?? "")
        })
        var rows: [SourceGroupedImportRow] = []
        for (index, item) in items.enumerated() {
            guard let id = item.sourceId else { throw Failure.invalidDraft }
            let label = item.name ?? string(item.bookSource?["bookSourceName"]) ?? id
            let fileGroup = (string(item.bookSource?["bookSourceGroup"]) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let groupName: String
            switch strategy {
            case .preserve:
                groupName = memberships[id] ?? fileGroup
            case .fill:
                groupName = memberships[id] ?? (fileGroup.isEmpty ? targetName ?? "" : fileGroup)
            case .all:
                groupName = targetName ?? ""
            }
            do {
                if !groupName.isEmpty { _ = try validatedGroupName(groupName) }
                guard var bookSource = item.bookSource else { throw Failure.invalidDraft }
                bookSource["bookSourceGroup"] = .string(groupName)
                let params = M2SourceImportParams(
                    sourceId: item.sourceId, name: item.name, baseUrl: item.baseUrl,
                    rules: item.rules, bookSource: bookSource,
                    useSourceReplacement: item.useSourceReplacement,
                    expectedVersion: preview.existingVersions[id]
                )
                let receipt: M2RulesMutationReceipt
                if let version = preview.existingVersions[id] {
                    receipt = try await saveEdit(params, expectedVersion: version)
                } else {
                    receipt = try await confirmImport(.init(params: params, existing: nil))
                }
                if case .sourceImport(let terminal) = receipt, terminal.data.imported {
                    rows.append(.init(
                        id: id, name: label, status: .imported,
                        groupName: groupName, error: nil
                    ))
                } else if case .rejected(let rejected) = receipt {
                    rows.append(.init(
                        id: id, name: label, status: .failed,
                        groupName: groupName, error: rejected.data.error.message
                    ))
                } else {
                    throw Failure.invalidDraft
                }
            } catch let failure as Failure {
                if case .importPreviewChanged = failure { throw failure }
                rows.append(.init(
                    id: id, name: label, status: .failed,
                    groupName: groupName, error: "第 \(index + 1) 条未写入"
                ))
            } catch {
                if pendingMutation != nil { throw error }
                rows.append(.init(
                    id: id, name: label, status: .failed,
                    groupName: groupName, error: "第 \(index + 1) 条未写入"
                ))
            }
        }
        return .init(backend: .derivedBookSource, rows: rows, atomicReceipt: nil)
    }

    private func importCandidate(_ params: M2SourceImportParams) throws -> M2SourceImportParams {
        let name = params.name ?? string(params.bookSource?["bookSourceName"])
        let rawURL = params.baseUrl ?? string(params.bookSource?["bookSourceUrl"])
        let id = params.sourceId ?? rawURL
        guard let name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let id, !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw Failure.invalidDraft
        }
        return .init(sourceId: id, name: params.name, baseUrl: params.baseUrl, rules: params.rules,
                     bookSource: params.bookSource, useSourceReplacement: params.useSourceReplacement,
                     expectedVersion: params.expectedVersion)
    }

    func saveEdit(_ params: M2SourceImportParams, expectedVersion: String) async throws -> M2RulesMutationReceipt {
        guard let sourceId = params.sourceId, !sourceId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              expectedVersion.wholeMatch(of: /[a-f0-9]{64}/) != nil,
              params.expectedVersion == nil || params.expectedVersion == expectedVersion else {
            throw Failure.invalidDraft
        }
        let info = try await runtime.request(ReaderM1.coreInfo, .init()).value
        guard info.capabilities.contains("source.import.conditional.v1") else { throw Failure.conditionalEditUnavailable }
        let original = M2SourceImportParams(sourceId: sourceId, name: params.name,
            baseUrl: params.baseUrl, rules: params.rules, bookSource: params.bookSource,
            useSourceReplacement: params.useSourceReplacement, expectedVersion: expectedVersion)
        return try await apply(.sourceImport(.init(params: original)))
    }

    func updateEnabled(_ params: M2SourceUpdateParams) async throws -> M2RulesMutationReceipt {
        let receipt = try await apply(.sourceUpdate(.init(params: params)))
        if case .sourceUpdate(let result) = receipt, !result.data.source.enabled {
            let id = result.data.source.sourceId
            network?.revokeLogin(sourceId: id)
            if let loginURL = string(result.data.source.bookSource?["loginUrl"]), !loginURL.isEmpty,
               let base = URL(string: result.data.source.baseUrl) {
                _ = try await clearLogin(sourceId: id, url: base)
            }
        }
        return receipt
    }

    func updateEnabled(sourceIds: [String], enabled: Bool) async throws -> [M2RulesMutationReceipt] {
        var receipts: [M2RulesMutationReceipt] = []
        for id in sourceIds {
            receipts.append(try await updateEnabled(.init(sourceId: id, enabled: enabled)))
        }
        return receipts
    }

    func mutateGroup(_ params: M2SourceGroupMutateParams) async throws -> M2RulesMutationReceipt {
        try await apply(.sourceGroupMutate(.init(params: params)))
    }

    func createGroup(name: String) async throws -> SourceGroupMutationOutcome {
        guard supportsStandaloneGroups else { throw Failure.standaloneGroupUnavailable }
        let name = try validatedGroupName(name)
        let catalog = try await groups()
        guard !catalog.groups.contains(where: { $0.name == name }) else { throw Failure.invalidDraft }
        let receipt = try await mutateGroup(.init(
            expectedRevision: catalog.revision, action: .create, name: name
        ))
        return try catalogOutcome(receipt)
    }

    func renameGroup(groupId: String, name: String) async throws -> SourceGroupMutationOutcome {
        let name = try validatedGroupName(name)
        let catalog = try await groups()
        guard catalog.groups.contains(where: { $0.groupId == groupId }),
              !catalog.groups.contains(where: { $0.groupId != groupId && $0.name == name }) else {
            throw Failure.importPreviewChanged
        }
        switch grouping {
        case .catalogMutation:
            let receipt = try await mutateGroup(.init(
                expectedRevision: catalog.revision, action: .rename, groupId: groupId, name: name
            ))
            return try catalogOutcome(receipt)
        case .derivedBookSource:
            let ids = catalog.memberships.filter { $0.groupId == groupId }.map(\.sourceId).sorted()
            guard !ids.isEmpty else { throw Failure.standaloneGroupUnavailable }
            return try await writeGroupMembership(
                ids, groupName: name, action: .rename, groupId: groupId
            )
        }
    }

    func deleteGroup(groupId: String, moveMembersTo targetGroupId: String? = nil) async throws
        -> SourceGroupMutationOutcome {
        let catalog = try await groups()
        guard catalog.groups.contains(where: { $0.groupId == groupId }) else {
            throw Failure.importPreviewChanged
        }
        switch grouping {
        case .catalogMutation:
            let receipt = try await mutateGroup(.init(
                expectedRevision: catalog.revision, action: .delete, groupId: groupId,
                targetGroupId: targetGroupId ?? ""
            ))
            return try catalogOutcome(receipt)
        case .derivedBookSource:
            let ids = catalog.memberships.filter { $0.groupId == groupId }.map(\.sourceId).sorted()
            guard !ids.isEmpty else { throw Failure.standaloneGroupUnavailable }
            let targetName: String
            if let targetGroupId, !targetGroupId.isEmpty {
                guard targetGroupId != groupId,
                      let group = catalog.groups.first(where: { $0.groupId == targetGroupId }) else {
                    throw Failure.importPreviewChanged
                }
                targetName = group.name
            } else {
                targetName = ""
            }
            return try await writeGroupMembership(
                ids, groupName: targetName, action: .delete, groupId: groupId
            )
        }
    }

    func assignSources(_ sourceIds: [String], toGroup targetGroupId: String?) async throws
        -> SourceGroupMutationOutcome {
        let catalog = try await groups()
        let ids = Array(Set(sourceIds)).sorted()
        guard !ids.isEmpty else { throw Failure.invalidDraft }
        switch grouping {
        case .catalogMutation:
            if let targetGroupId, targetGroupId != "",
               !catalog.groups.contains(where: { $0.groupId == targetGroupId }) {
                throw Failure.importPreviewChanged
            }
            let receipt = try await mutateGroup(.init(
                expectedRevision: catalog.revision, action: .assign,
                targetGroupId: targetGroupId ?? "", sourceIds: ids
            ))
            return try catalogOutcome(receipt)
        case .derivedBookSource:
            let targetName: String
            if let targetGroupId, !targetGroupId.isEmpty {
                guard let group = catalog.groups.first(where: { $0.groupId == targetGroupId }) else {
                    throw Failure.importPreviewChanged
                }
                targetName = group.name
            } else {
                targetName = ""
            }
            return try await writeGroupMembership(
                ids, groupName: targetName, action: .assign, groupId: targetGroupId ?? ""
            )
        }
    }

    private func catalogOutcome(_ receipt: M2RulesMutationReceipt) throws
        -> SourceGroupMutationOutcome {
        guard case .sourceGroupMutate(let terminal) = receipt else { throw Failure.invalidDraft }
        return .init(
            action: terminal.data.action, groupId: terminal.data.groupId,
            affectedSourceIds: terminal.data.affectedSourceIds, receipts: [receipt]
        )
    }

    private func writeGroupMembership(
        _ sourceIds: [String], groupName: String, action: M2SourceGroupMutateDataAction, groupId: String
    ) async throws -> SourceGroupMutationOutcome {
        let sources = try await list().sources
        let byID = Dictionary(uniqueKeysWithValues: sources.map { ($0.sourceId, $0) })
        var receipts: [M2RulesMutationReceipt] = []
        var affected: [String] = []
        var attempted: [String] = []
        var failures: [SourceGroupMutationFailure] = []
        var compensated: [String] = []
        var originalGroups: [String: String] = [:]
        for (offset, id) in sourceIds.enumerated() {
            attempted.append(id)
            guard let source = byID[id], let version = source.sourceVersion,
                  var bookSource = source.bookSource else {
                failures.append(.init(sourceId: id, phase: .notAttempted,
                                      message: "书源或当前版本已变化"))
                continue
            }
            let originalGroup = source.bookSourceGroup
                ?? string(source.bookSource?["bookSourceGroup"]) ?? ""
            bookSource["bookSourceGroup"] = .string(groupName)
            let params = M2SourceImportParams(
                sourceId: id, name: source.name, baseUrl: source.baseUrl,
                bookSource: bookSource, expectedVersion: version
            )
            do {
                let receipt = try await sequentialGroupEdit(params, expectedVersion: version)
                receipts.append(receipt)
                switch receipt {
                case .sourceImport(let terminal) where terminal.data.imported
                    && terminal.data.sourceId == id:
                    affected.append(id)
                    originalGroups[id] = originalGroup
                case .rejected(let rejected):
                    failures.append(.init(sourceId: id, phase: .edit,
                                          message: rejected.data.error.message))
                default:
                    failures.append(.init(sourceId: id, phase: .edit,
                                          message: "Core 未返回该书源的写入回执"))
                }
            } catch {
                if pendingMutation != nil {
                    failures.append(.init(sourceId: id, phase: .unresolved,
                                          message: "写入回执尚未核对"))
                    for remaining in sourceIds.dropFirst(offset + 1) {
                        attempted.append(remaining)
                        failures.append(.init(sourceId: remaining, phase: .notAttempted,
                                              message: "前一书源操作尚未核对"))
                    }
                    break
                }
                failures.append(.init(sourceId: id, phase: .edit, message: String(describing: error)))
            }
        }
        if !failures.isEmpty, !affected.isEmpty, pendingMutation == nil {
            await compensateGroupMembership(
                affected: &affected, compensated: &compensated, originalGroups: originalGroups,
                groupName: groupName, receipts: &receipts, failures: &failures
            )
        }
        return .init(
            action: action, groupId: groupId, affectedSourceIds: affected, receipts: receipts,
            attemptedSourceIds: attempted, failures: failures,
            compensatedSourceIds: compensated
        )
    }

    /// A failed sequential batch may already have changed earlier sources.
    /// Roll back only when a fresh exact version still shows our intended
    /// group; any concurrent edit aborts that source's compensation.
    private func compensateGroupMembership(
        affected: inout [String], compensated: inout [String],
        originalGroups: [String: String], groupName: String,
        receipts: inout [M2RulesMutationReceipt],
        failures: inout [SourceGroupMutationFailure]
    ) async {
        let current: [M2SourceListEntry]
        do {
            current = try await list().sources
        } catch {
            for id in affected {
                failures.append(.init(sourceId: id, phase: .compensation,
                                      message: "无法读取当前版本，未执行补偿"))
            }
            return
        }
        let byID = Dictionary(uniqueKeysWithValues: current.map { ($0.sourceId, $0) })
        for id in Array(affected) where originalGroups[id] != groupName {
            guard let source = byID[id], let version = source.sourceVersion,
                  var bookSource = source.bookSource else {
                failures.append(.init(sourceId: id, phase: .compensation,
                                      message: "当前版本不可用，未执行补偿"))
                continue
            }
            guard (source.bookSourceGroup ?? string(source.bookSource?["bookSourceGroup"]) ?? "") == groupName else {
                failures.append(.init(sourceId: id, phase: .compensation,
                                      message: "分组已被其他操作更新，未覆盖"))
                continue
            }
            bookSource["bookSourceGroup"] = .string(originalGroups[id] ?? "")
            let params = M2SourceImportParams(
                sourceId: id, name: source.name, baseUrl: source.baseUrl,
                bookSource: bookSource, expectedVersion: version
            )
            do {
                let receipt = try await sequentialGroupEdit(params, expectedVersion: version)
                receipts.append(receipt)
                if case .sourceImport(let terminal) = receipt,
                   terminal.data.imported, terminal.data.sourceId == id {
                    affected.removeAll { $0 == id }
                    compensated.append(id)
                } else {
                    failures.append(.init(sourceId: id, phase: .compensation,
                                          message: "Core 未确认补偿写入"))
                }
            } catch {
                failures.append(.init(sourceId: id, phase: .compensation,
                                      message: String(describing: error)))
                if pendingMutation != nil { break }
            }
        }
    }

    private func sequentialGroupEdit(
        _ params: M2SourceImportParams, expectedVersion: String
    ) async throws -> M2RulesMutationReceipt {
#if DEBUG
        if let sequentialGroupEditForTesting {
            return try await sequentialGroupEditForTesting(params, expectedVersion)
        }
#endif
        return try await saveEdit(params, expectedVersion: expectedVersion)
    }

    func setGroupEnabled(groupId: String, enabled: Bool) async throws -> [M2RulesMutationReceipt] {
        let catalog = try await groups()
        let ids = catalog.memberships.filter { $0.groupId == groupId }.map(\.sourceId)
        guard !ids.isEmpty else { return [] }
        return try await updateEnabled(sourceIds: ids.sorted(), enabled: enabled)
    }

    func delete(_ params: M2SourceDeleteParams) async throws -> M2RulesMutationReceipt {
        let receipt = try await apply(.sourceDelete(.init(params: params)))
        if case .sourceDelete = receipt {
            for id in params.sourceIds {
                network?.revokeLogin(sourceId: id)
                checkBatch.forget(id)
            }
        }
        return receipt
    }

    func check(_ params: M2SourceCheckRunParams) async throws -> M2SourceCheckResultData {
        try await runtime.request(ReaderM2.sourceCheckRun, params).value
    }

    func checkLegacy(_ params: M2SourceCheckParams) async throws -> M2SourceCheckResultData {
        try await runtime.request(ReaderM2.sourceCheck, params).value
    }

    func checkDraft(_ params: M2SourceCheckEphemeralRunParams) async throws -> M2SourceCheckResultData {
        try await runtime.request(ReaderM2.sourceCheckEphemeralRun, params).value
    }

    func reports(for sourceId: String) async throws -> [M2SourceCheckHistoryEntry] {
        try await list(.init(includeCheckReports: true, checkReportVersion: .v2, sourceId: sourceId))
            .sources.first?.checkReports ?? []
    }

    func beginLogin(sourceId: String, timeout: Duration = .seconds(60)) async throws -> SourceLoginSession {
        guard let network else { throw Failure.loginHostUnavailable }
        let source = try await list(.init(sourceId: sourceId)).sources.first
        guard let source, source.sourceId == sourceId, source.enabled,
              let rawLogin = string(source.bookSource?["loginUrl"]), !rawLogin.isEmpty,
              let base = URL(string: source.baseUrl),
              let url = URL(string: rawLogin, relativeTo: base)?.absoluteURL,
              url.host != nil, ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
            throw Failure.loginUnavailable
        }
        return try await network.beginLogin(sourceId: sourceId, url: url, timeout: timeout)
    }

    func clearLogin(sourceId: String, url: URL) async throws -> M2SourceCheckReportClearData {
        var hostFailure: (any Error)?
        do {
            guard let network else { throw Failure.loginHostUnavailable }
            try await network.clearLogin(sourceId: sourceId, baseURL: url)
        } catch { hostFailure = error }

        let report: M2SourceCheckReportClearData
        do {
            report = try await runtime.request(ReaderM2.sourceCheckReportClear, .init(sourceIds: [sourceId])).value
            guard report.sourceIds == [sourceId] else { throw CoreBridgeFailure.endpointMismatch }
        } catch {
            throw Failure.loginCleanup(host: hostFailure, report: error)
        }
        checkBatch.forget(sourceId)
        if let hostFailure { throw Failure.loginCleanup(host: hostFailure, report: nil) }
        return report
    }

    func query(_ original: M2RulesMutationApplyParams) async throws -> M2RulesMutationQueryData {
        try await mutationQuery(.init(operationId: original.operationId, expected: original))
    }

    func verifyPending(expectedOperationId: String? = nil) async throws -> M2RulesMutationReceipt? {
        guard !mutating else { throw Failure.operationInFlight }
        guard let original = pendingMutation,
              expectedOperationId == nil || original.operationId == expectedOperationId else { return nil }
        mutating = true
        defer { mutating = false }
        guard let receipt = try await query(original).receipt else { return nil }
        let binding = receiptBinding(receipt)
        guard binding.operationId == original.operationId,
              binding.sequence == original.sequence else {
            throw CoreBridgeFailure.endpointMismatch
        }
        pendingMutation = nil
        return receipt
    }

    func apply(_ mutation: M2RulesMutation,
               admission: () async throws -> Void = {}) async throws -> M2RulesMutationReceipt {
        guard !mutating, pendingMutation == nil else { throw Failure.operationInFlight }
        mutating = true
        defer { mutating = false }
        let head = try await mutationQuery(.init()).head
        try await admission()
        let sequence = (head?.sequence ?? 0) + 1
        let original = M2RulesMutationApplyParams(operationId: "\(UUID().uuidString.lowercased())/\(sequence)",
                                                 sequence: sequence, mutation: mutation)
        pendingMutation = original
        do {
            let receipt = try await mutationApply(original)
            let binding = receiptBinding(receipt)
            guard binding.operationId == original.operationId,
                  binding.sequence == original.sequence else {
                throw CoreBridgeFailure.endpointMismatch
            }
            pendingMutation = nil
            return receipt
        } catch {
            if let observed = try? await mutationQuery(.init(
                operationId: original.operationId, expected: original
            )), let receipt = observed.receipt,
               receiptBinding(receipt).operationId == original.operationId,
               receiptBinding(receipt).sequence == original.sequence {
                pendingMutation = nil
                return receipt
            }
            // Exact receipt is the only proof of commit or rejection. Core's
            // internal/IO failure remains unknown, and an absent or superseded
            // receipt cannot prove that the original mutation did not run.
            throw Failure.originalUnresolved(original, error)
        }
    }

    private func mutationQuery(_ params: M2RulesMutationQueryParams) async throws
        -> M2RulesMutationQueryData {
#if DEBUG
        if let mutationQueryForTesting { return try await mutationQueryForTesting(params) }
#endif
        return try await runtime.request(ReaderM2.rulesMutationQuery, params).value
    }

    private func mutationApply(_ params: M2RulesMutationApplyParams) async throws
        -> M2RulesMutationReceipt {
#if DEBUG
        if let mutationApplyForTesting { return try await mutationApplyForTesting(params) }
#endif
        return try await runtime.request(ReaderM2.rulesMutationApply, params).value
    }

    private func receiptBinding(_ receipt: M2RulesMutationReceipt) -> M2RulesMutationBinding {
        switch receipt {
        case .sourceImport(let value): value.binding
        case .sourceUpdate(let value): value.binding
        case .sourceDelete(let value): value.binding
        case .sourceGroupMutate(let value): value.binding
        case .sourceImportGrouped(let value): value.binding
        case .ruleSubPut(let value): value.binding
        case .ruleSubDelete(let value): value.binding
        case .ruleSubUpdateApplyV1(let value): value.binding
        case .rejected(let value): value.binding
        }
    }

    private func validatedGroupName(_ raw: String) throws -> String {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 32, !["全部分组", "未分组"].contains(name) else {
            throw Failure.invalidDraft
        }
        return name
    }

    private func string(_ value: ReaderM1JSONValue?) -> String? {
        guard case .string(let string) = value else { return nil }
        return string
    }
}
