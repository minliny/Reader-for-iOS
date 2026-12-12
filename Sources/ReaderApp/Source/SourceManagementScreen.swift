import ReaderCoreBridge
import ReaderDesign
import SwiftUI

struct SourceManagementScreen: View {
    let coordinator: SourceManagementCoordinator
    @Environment(\.scenePhase) private var scene
    @State private var sources: [M2SourceListEntry]?
    @State private var groups: M2SourceGroupCatalogData?
    @State private var query = ""
    @State private var groupID: String?
    @State private var selection: Set<String> = []
    @State private var selecting = false
    @State private var pendingPage: Surface?
    @State private var confirmation: Confirmation?
    @State private var confirmationGeneration = 0
    @State private var busy = false
    @State private var loadFailed = false
    @State private var recoveryGeneration = 0
    @State private var reloadGeneration = 0
    @State private var recovering = false
    @State private var toast = ReaderToastPresenter()

    private enum Surface: Identifiable {
        case add, subscriptions, reports
        case createGroup, renameGroup(M2SourceGroupRecord)
        case edit(M2SourceListEntry), diagnostic(SourceReportRow), login(String), check(Set<String>)

        var id: String {
            switch self {
            case .add: "import"
            case .subscriptions: "subscriptions"
            case .reports: "reports"
            case .createGroup: "group-create"
            case .renameGroup(let group): "group-rename-\(group.groupId)"
            case .edit(let entry): "edit-\(entry.sourceId)"
            case .diagnostic(let row): "report-\(row.sourceId)"
            case .login(let id): "login-\(id)"
            case .check(let ids): "check-\(ids.sorted().joined(separator: ","))"
            }
        }
    }

    private enum Confirmation: Identifiable {
        case delete(Set<String>)
        case deleteGroup(M2SourceGroupRecord)
        case clearLogin(M2SourceListEntry)

        var id: String {
            switch self {
            case .delete(let ids): "delete-\(ids.sorted().joined(separator: ","))"
            case .deleteGroup(let group): "delete-group-\(group.groupId)"
            case .clearLogin(let entry): "clear-\(entry.sourceId)"
            }
        }

        var title: String {
            switch self {
            case .delete: "删除书源？"
            case .deleteGroup: "删除分组？"
            case .clearLogin: "清除登录态？"
            }
        }

        var message: String {
            switch self {
            case .delete(let ids): "将删除 \(ids.count) 个书源。书架条目、缓存和阅读进度会保留。"
            case .deleteGroup(let group): "将删除“\(group.name)”。组内书源会移到未分组，书源本身不会删除。"
            case .clearLogin: "将清除该书源的 Cookie 和检测报告，其他书源不受影响。"
            }
        }
    }

    var body: some View {
        SourceManagementPage(state: pageState, send: handle)
            .refreshable { await load() }
            .task { await load() }
            .onChange(of: coordinator.checkBatch.revision) { _, _ in Task { await load() } }
            .onChange(of: coordinator.importBatch.running) { _, running in
                if !running { Task { await load() } }
            }
            .sheet(item: $pendingPage, onDismiss: { Task { await load() } }) { page in
                NavigationStack { content(page) }
            }
            .readerConfirmation(readerConfirmation) { _ in
                guard let confirmation else { return }
                commit(confirmation)
            }
    }

    private var pageState: SourceManagementPageUiState {
        SourceManagementPageUiState(
            catalog: sources.map(catalogState),
            loadFailed: loadFailed,
            reloadGeneration: reloadGeneration,
            recovery: catalogRecovery,
            task: taskProgressState
        )
    }

    private func catalogState(_ sources: [M2SourceListEntry]) -> SourceCatalogPageUiState {
        let groupRows = (groups?.groups ?? []).map { group in
            SourceGroupUiState(
                groupId: group.groupId,
                name: group.name,
                memberIDs: Set(
                    groups?.memberships
                        .filter { $0.groupId == group.groupId }
                        .map(\.sourceId) ?? []
                )
            )
        }
        return SourceCatalogPageUiState(
            sources: sources.map { source in
                SourceRowUiState(
                    sourceId: source.sourceId,
                    name: source.name,
                    baseURL: source.baseUrl,
                    enabled: source.enabled,
                    groupName: groupName(for: source),
                    hasLogin: source.hasLogin
                )
            },
            groups: groupRows,
            supportsStandaloneGroups: coordinator.supportsStandaloneGroups,
            query: query,
            groupID: groupID,
            selection: selection,
            selecting: selecting,
            recovery: catalogRecovery,
            toast: catalogToast,
            foregroundOccupied: pendingPage != nil || confirmation != nil
        )
    }

    private func groupName(for source: M2SourceListEntry) -> String? {
        guard let membership = groups?.memberships.first(where: {
            $0.sourceId == source.sourceId
        }) else {
            return nil
        }
        return groups?.groups.first { $0.groupId == membership.groupId }?.name
    }

    private func handle(_ intent: SourceManagementPageIntent) {
        switch intent {
        case .catalog(let catalogIntent):
            handleCatalog(catalogIntent)
        case .retry(let generation):
            guard generation == reloadGeneration else { return }
            Task { await load() }
        }
    }

    private func handleCatalog(_ intent: SourceCatalogPageIntent) {
        switch intent {
        case .add:
            route(.add)
        case .reports:
            route(.reports)
        case .subscriptions:
            route(.subscriptions)
        case .createGroup:
            route(.createGroup)
        case .renameGroup(let groupId):
            if let group = groups?.groups.first(where: { $0.groupId == groupId }) {
                route(.renameGroup(group))
            }
        case .deleteGroup(let groupId):
            if let group = groups?.groups.first(where: { $0.groupId == groupId }) {
                route(.deleteGroup(group))
            }
        case .edit(let sourceId):
            if let source = sources?.first(where: { $0.sourceId == sourceId }) {
                route(.edit(source))
            }
        case .login(let sourceId):
            route(.login(sourceId))
        case .report(let sourceId):
            if let source = sources?.first(where: { $0.sourceId == sourceId }) {
                route(.report(source))
            }
        case .setSelecting:
            route(.select)
        case .setQuery(let value):
            query = value
        case .setGroup(let value):
            groupID = value
            selection = []
        case .toggleSelection(let sourceId):
            if selection.contains(sourceId) {
                selection.remove(sourceId)
            } else {
                selection.insert(sourceId)
            }
        case .selectVisible(let ids):
            route(.selectVisible(ids))
        case .check(let ids):
            route(.check(ids))
        case .delete(let ids):
            route(.delete(ids))
        case .clearLogin(let sourceId):
            if let source = sources?.first(where: { $0.sourceId == sourceId }) {
                route(.clearLogin(source))
            }
        case .setEnabled(let id, let enabled):
            route(.enabled(id, enabled))
        case .batchEnabled(let ids, let enabled):
            route(.batchEnabled(ids, enabled))
        case .move(let ids, let groupId):
            route(.move(ids, groupId))
        case .recover(let generation, let action):
            recover(generation: generation, action: action)
        }
    }

    private var catalogRecovery: SourceCatalogRecoveryUiState? {
        guard recovering else { return nil }
        return SourceCatalogRecoveryUiState(
            generation: recoveryGeneration,
            available: pendingPage == nil && confirmation == nil
        )
    }

    private var catalogToast: String? {
        guard scene == .active, pendingPage == nil else { return nil }
        return toast.message
    }

    private func recover(generation: Int, action: Int) {
        guard generation == recoveryGeneration, action == generation else { return }
        verify()
    }

    private var taskProgressState: SourceManagementTaskUiState? {
        if coordinator.checkBatch.running {
            return .init(
                title: "正在检测书源",
                completed: coordinator.checkBatch.completed,
                failed: coordinator.checkBatch.failed,
                total: coordinator.checkBatch.rows.count
            )
        } else if coordinator.importBatch.running {
            return .init(
                title: "正在导入书源",
                completed: coordinator.importBatch.completed,
                failed: coordinator.importBatch.failed,
                total: coordinator.importBatch.total
            )
        }
        return nil
    }

    @ViewBuilder
    private func content(_ page: Surface) -> some View {
        switch page {
        case .add:
            SourceImportScreen(coordinator: coordinator) { Task { await load() } }
        case .subscriptions:
            SourceSubscriptionsScreen(coordinator: coordinator)
        case .reports:
            SourceReportsScreen(storedSources: sources ?? [], batch: coordinator.checkBatch)
        case .createGroup:
            SourceGroupNameEditor(group: nil, coordinator: coordinator) { Task { await load() } }
        case .renameGroup(let group):
            SourceGroupNameEditor(group: group, coordinator: coordinator) { Task { await load() } }
        case .edit(let source):
            SourceEditScreen(source: source, coordinator: coordinator)
        case .diagnostic(let row):
            SourceDiagnosticScreen(row: row, batch: coordinator.checkBatch)
        case .login(let id):
            SourceLoginScreen(sourceID: id, title: sources?.first { $0.sourceId == id }?.name ?? "书源登录",
                              coordinator: coordinator)
        case .check(let ids):
            SourceCheckOptions(count: ids.count) { levels, keyword in
                let entries = (sources ?? []).filter { ids.contains($0.sourceId) }
                coordinator.checkBatch.start(sources: entries, levels: levels, keyword: keyword, coordinator: coordinator)
            }
        }
    }

    private func route(_ action: SourceListAction) {
        switch action {
        case .add: pendingPage = .add
        case .subscriptions: pendingPage = .subscriptions
        case .reports: pendingPage = .reports
        case .createGroup:
            if coordinator.supportsStandaloneGroups {
                pendingPage = .createGroup
            } else {
                notify("当前存储的分组随书源字段创建。请导入到新分组，或先把书源移到新名称。",
                       key: "source-group-create")
            }
        case .renameGroup(let group): pendingPage = .renameGroup(group)
        case .deleteGroup(let group): requestConfirmation(.deleteGroup(group))
        case .move(let ids, let targetGroupId):
            if !ids.isEmpty { move(ids, toGroup: targetGroupId) }
        case .edit(let source): pendingPage = .edit(source)
        case .login(let id): pendingPage = .login(id)
        case .report(let source):
            let report = coordinator.checkBatch.rows.first { $0.id == source.sourceId }
                ?? source.latestSourceReport
                ?? .init(sourceId: source.sourceId, name: source.name, report: nil)
            pendingPage = .diagnostic(report)
        case .select:
            selecting.toggle()
            if !selecting { selection = [] }
        case .selectVisible(let ids):
            if ids.isSubset(of: selection) { selection.subtract(ids) } else { selection.formUnion(ids) }
        case .check(let ids):
            if coordinator.checkBatch.running { notify("正在检测，请查看批量报告", key: "check-running") }
            else if !ids.isEmpty { pendingPage = .check(ids) }
        case .delete(let ids): if !ids.isEmpty { requestConfirmation(.delete(ids)) }
        case .clearLogin(let source): requestConfirmation(.clearLogin(source))
        case .enabled(let id, let enabled): setEnabled([id], enabled: enabled)
        case .batchEnabled(let ids, let enabled): setEnabled(ids, enabled: enabled)
        }
    }

    private func load() async {
        reloadGeneration += 1
        let generation = reloadGeneration
        defer {
            if generation == reloadGeneration { updateRecovery() }
        }
        do {
            let updated = try await coordinator.list(.init(includeCheckReports: true, checkReportVersion: .v2)).sources
            guard generation == reloadGeneration else { return }
            sources = updated
            loadFailed = false
            selection.formIntersection(updated.map(\.sourceId))
            do {
                let catalog = try await coordinator.groups()
                guard generation == reloadGeneration else { return }
                groups = catalog
                if let groupID, !catalog.groups.contains(where: { $0.groupId == groupID }) { self.groupID = nil }
            } catch {
                guard generation == reloadGeneration else { return }
                notify("暂时无法刷新分组", key: "source-groups")
            }
        } catch {
            guard generation == reloadGeneration else { return }
            if sources == nil { loadFailed = true }
            else { notify("书源暂时无法刷新，已保留原列表", key: "source-list-refresh") }
        }
    }

    private func setEnabled(_ ids: Set<String>, enabled: Bool) {
        execute(key: "source-enabled") {
            let receipts = try await coordinator.updateEnabled(sourceIds: ids.sorted(), enabled: enabled)
            let applied = receipts.filter {
                if case .sourceUpdate = $0 { return true }
                return false
            }.count
            return "已更新 \(applied) 个书源 · 未更新 \(ids.count - applied) 个"
        }
    }

    private func move(_ ids: Set<String>, toGroup targetGroupId: String?) {
        execute(key: "source-group-move") {
            let result = try await coordinator.assignSources(ids.sorted(), toGroup: targetGroupId)
            let affected = Set(result.affectedSourceIds)
            if result.isComplete, affected == ids {
                return "已将 \(affected.count) 个书源移动到目标分组"
            }
            var message = "已移动 \(affected.count) 个书源"
            if !result.unappliedSourceIds.isEmpty {
                message += " · 未更新 \(result.unappliedSourceIds.count) 个"
            }
            if !result.unresolvedSourceIds.isEmpty {
                message += " · 待核对 \(result.unresolvedSourceIds.count) 个"
            }
            if !result.compensatedSourceIds.isEmpty {
                message += " · 已恢复 \(result.compensatedSourceIds.count) 个原分组"
            }
            if !result.compensationFailedSourceIds.isEmpty {
                message += " · 未恢复 \(result.compensationFailedSourceIds.count) 个原分组"
            }
            return message
        }
    }

    private func commit(_ value: Confirmation) {
        switch value {
        case .delete(let ids):
            execute(key: "source-delete") {
                let receipt = try await coordinator.delete(.init(sourceIds: ids.sorted()))
                guard case .sourceDelete(let result) = receipt else { throw SourceManagementCoordinator.Failure.invalidDraft }
                return "已删除 \(result.data.deleted) 个书源"
            }
        case .deleteGroup(let group):
            execute(key: "source-group-delete") {
                let result = try await coordinator.deleteGroup(groupId: group.groupId)
                guard result.action == .delete, result.groupId == group.groupId else {
                    throw SourceManagementCoordinator.Failure.invalidDraft
                }
                guard result.isComplete else {
                    var message = "分组未完整删除 · \(result.affectedSourceIds.count) 个书源移入未分组"
                    if !result.unresolvedSourceIds.isEmpty {
                        message += " · 待核对 \(result.unresolvedSourceIds.count) 个"
                    }
                    if !result.compensatedSourceIds.isEmpty {
                        message += " · 已恢复 \(result.compensatedSourceIds.count) 个原分组"
                    }
                    if !result.compensationFailedSourceIds.isEmpty {
                        message += " · 未恢复 \(result.compensationFailedSourceIds.count) 个原分组"
                    }
                    return message
                }
                return "已删除分组，\(result.affectedSourceIds.count) 个书源移入未分组"
            }
        case .clearLogin(let source):
            execute(key: "source-clear-login") {
                guard let base = source.baseUrl.sourceDocumentURL else { throw SourceManagementCoordinator.Failure.loginUnavailable }
                _ = try await coordinator.clearLogin(sourceId: source.sourceId, url: base)
                return "已清除该书源的登录态和检测报告"
            }
        }
    }

    private var readerConfirmation: Binding<ReaderConfirmation?> {
        Binding(
            get: {
                confirmation.map {
                    ReaderConfirmation(
                        title: $0.title,
                        message: $0.message,
                        confirmTitle: "确认",
                        generation: confirmationGeneration,
                        confirmAccessibilityIdentifier: "source.management.confirm"
                    )
                }
            },
            set: { if $0 == nil { confirmation = nil } }
        )
    }

    private func requestConfirmation(_ value: Confirmation) {
        confirmationGeneration += 1
        confirmation = value
    }

    private func execute(key: String, _ operation: @escaping @MainActor () async throws -> String) {
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                let message = try await operation()
                await load()
                notify(message, key: key)
            } catch {
                await load()
                if !recovering {
                    notify("操作未完整完成，列表已按当前状态刷新", key: key)
                }
            }
        }
    }

    private func verify() {
        execute(key: "source-recovery") {
            guard let result = try await coordinator.verifyPending() else { return "暂未收到可核对的结果" }
            if case .rejected = result { return "该变更未生效" }
            return "已核对原操作"
        }
    }

    private func updateRecovery() {
        let unresolved = coordinator.pendingMutation != nil
        if recovering != unresolved {
            recoveryGeneration += 1
            recovering = unresolved
        }
    }

    private func notify(_ message: String, key: String) {
        _ = toast.show(message: message, key: key, feedbackEnabled: pendingPage == nil, sceneActive: scene == .active)
    }
}

struct SourceGroupNameEditor: View {
    let group: M2SourceGroupRecord?
    let coordinator: SourceManagementCoordinator
    let onCommitted: () -> Void
    @State private var name: String
    @State private var saving = false
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss

    init(group: M2SourceGroupRecord?, coordinator: SourceManagementCoordinator, onCommitted: @escaping () -> Void) {
        self.group = group
        self.coordinator = coordinator
        self.onCommitted = onCommitted
        _name = State(initialValue: group?.name ?? "")
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var canSave: Bool {
        !saving && !trimmedName.isEmpty && trimmedName.count <= 32
            && !["全部分组", "未分组"].contains(trimmedName)
    }

    var body: some View {
        SourceGroupNameEditorPage(state: pageState, send: handle)
    }

    private var pageState: SourceGroupNameEditorPageUiState {
        SourceGroupNameEditorPageUiState(
            isNew: group == nil,
            name: name,
            saving: saving,
            error: error,
            canSave: canSave
        )
    }

    private func handle(_ intent: SourceGroupNameEditorPageIntent) {
        switch intent {
        case .changeName(let value):
            name = value
        case .cancel:
            dismiss()
        case .save:
            save()
        }
    }

    private func save() {
        guard canSave else { return }
        saving = true
        error = nil
        Task {
            defer { saving = false }
            do {
                let result: SourceGroupMutationOutcome
                if let group {
                    result = try await coordinator.renameGroup(groupId: group.groupId, name: trimmedName)
                } else {
                    result = try await coordinator.createGroup(name: trimmedName)
                }
                guard result.action == (group == nil ? .create : .rename) else {
                    throw SourceManagementCoordinator.Failure.invalidDraft
                }
                guard result.isComplete else {
                    onCommitted()
                    var message = "分组仅部分保存：\(result.affectedSourceIds.count) 个书源已更新"
                    if !result.unappliedSourceIds.isEmpty {
                        message += "，\(result.unappliedSourceIds.count) 个未更新"
                    }
                    if !result.unresolvedSourceIds.isEmpty {
                        message += "，\(result.unresolvedSourceIds.count) 个待核对"
                    }
                    if !result.compensatedSourceIds.isEmpty {
                        message += "，已恢复 \(result.compensatedSourceIds.count) 个原分组"
                    }
                    if !result.compensationFailedSourceIds.isEmpty {
                        message += "，\(result.compensationFailedSourceIds.count) 个原分组未恢复"
                    }
                    self.error = message
                    return
                }
                onCommitted()
                dismiss()
            } catch {
                self.error = "分组未保存。请核对名称是否为空、重复或已变化。"
            }
        }
    }
}
