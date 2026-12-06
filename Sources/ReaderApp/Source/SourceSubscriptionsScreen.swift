import Foundation
import Observation
import ReaderCoreBridge
import ReaderDesign
import SwiftUI

struct SourceSubscriptionsScreen: View {
    let coordinator: SourceManagementCoordinator
    @State private var stored: [M2RuleSubData]?
    @State private var loadFailed = false
    @State private var busy = false
    @State private var active: Surface?
    @State private var pendingDelete: M2RuleSubData?
    @State private var confirmation: ReaderConfirmation?
    @State private var confirmationGeneration = 0
    @State private var feedback = SourceSubscriptionFeedback()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase

    private var frontmost: Bool { active == nil && pendingDelete == nil && confirmation == nil }
    private var actionBlocked: Bool { busy || feedback.recovery != nil }

    private enum Surface: Identifiable {
        case add, edit(M2RuleSubData), preview(M2RuleSubUpdatePreviewData)

        var id: String {
            switch self {
            case .add: "add"
            case .edit(let sub): "edit-\(sub.id)"
            case .preview(let preview): preview.planId
            }
        }
    }

    var body: some View {
        SourceSubscriptionsPage(state: pageState, send: handle)
        .refreshable { await reload() }
        .onChange(of: frontmost) { _, visible in
            if !visible { feedback.toast.dismiss() }
        }
        .onDisappear { feedback.toast.dismiss() }
        .task { await reload() }
        .sheet(item: $active, onDismiss: { Task { await reload() } }) { value in
            NavigationStack {
                switch value {
                case .add: SourceSubscriptionEditor(sub: nil, coordinator: coordinator)
                case .edit(let sub): SourceSubscriptionEditor(sub: sub, coordinator: coordinator)
                case .preview(let preview): SourceSubscriptionPreviewScreen(preview: preview, coordinator: coordinator)
                }
            }
        }
        .readerConfirmation(deleteConfirmation) { _ in
            guard let pendingDelete else { return }
            delete(pendingDelete)
        }
    }

    private var pageState: SourceSubscriptionsPageUiState {
        let subscriptions = stored.map { values in
            values.filter(\.isBookSourceSubscription).map {
                SourceSubscriptionPageRowUiState(
                    id: String($0.id), name: $0.name, url: $0.url
                )
            }
        }
        return SourceSubscriptionsPageUiState(
            subscriptions: subscriptions,
            loaded: stored != nil,
            loadFailed: loadFailed,
            busy: busy,
            recovery: feedback.recovery.map {
                SourceSubscriptionRecoveryPageUiState(
                    generation: $0.generation,
                    available: frontmost && !feedback.verifying
                )
            },
            toast: frontmost && phase == .active ? feedback.toast.message : nil,
            foregroundOccupied: active != nil || pendingDelete != nil || confirmation != nil
        )
    }

    private func handle(_ intent: SourceSubscriptionsPageIntent) {
        switch intent {
        case .close:
            dismiss()
        case .add:
            active = .add
        case .edit(let id):
            guard let numericID = Int64(id),
                  let sub = stored?.first(where: { $0.id == numericID }) else { return }
            active = .edit(sub)
        case .preview(let id):
            guard let numericID = Int64(id),
                  let sub = stored?.first(where: { $0.id == numericID }) else { return }
            preview(sub)
        case .delete(let id):
            guard let numericID = Int64(id),
                  let sub = stored?.first(where: { $0.id == numericID }) else { return }
            requestDelete(sub)
        case .retry:
            Task { await reload() }
        case .recover(let generation, let action):
            recover(generation: generation, action: action)
        }
    }

    private func recover(generation: Int, action: Int) {
        guard frontmost, let recovery = feedback.recovery,
              recovery.generation == generation, action == generation else { return }
        feedback.verifying = true
        Task {
            defer { feedback.verifying = false }
            do {
                let receipt = try await coordinator.verifyPending(expectedOperationId: recovery.operationId)
                guard feedback.recovery == recovery else { return }
                if let receipt {
                    feedback.track(nil)
                    await reload()
                    if case .rejected = receipt {
                        notify("上一次订阅操作未生效。", key: "verify.rejected")
                    }
                } else if coordinator.pendingMutation?.operationId != recovery.operationId {
                    feedback.track(nil)
                } else {
                    notify("暂未收到可核对的结果。", key: "verify.pending")
                }
            } catch {
                if feedback.recovery == recovery {
                    notify("暂未收到可核对的结果。", key: "verify.pending")
                }
            }
        }
    }

    private func reload() async {
        defer { feedback.track(coordinator.pendingMutation) }
        do {
            stored = try await coordinator.subscriptions().subs
            loadFailed = false
        } catch {
            if stored == nil { loadFailed = true }
            else { notify("暂时无法刷新订阅，已保留原列表。", key: "list.refresh") }
        }
    }

    private func preview(_ sub: M2RuleSubData) {
        guard !actionBlocked else { return }
        busy = true
        Task {
            defer { busy = false }
            do { active = .preview(try await coordinator.fetchSubscriptionPreview(sub)) }
            catch { notify("暂时无法预览订阅版本。请核对链接后重试。", key: "list.preview") }
        }
    }

    private func delete(_ sub: M2RuleSubData) {
        guard !actionBlocked else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                let receipt = try await coordinator.deleteSubscription(.init(id: sub.id))
                guard case .ruleSubDelete = receipt else { throw SourceManagementCoordinator.Failure.invalidSubscription }
                await reload()
            } catch SourceManagementCoordinator.Failure.originalUnresolved(let original, _) {
                feedback.track(original)
            } catch {
                notify("订阅删除未完成，已保留原列表。", key: "list.delete")
            }
        }
    }

    private var deleteConfirmation: Binding<ReaderConfirmation?> {
        Binding(
            get: { confirmation },
            set: { updated in
                confirmation = updated
                if updated == nil { pendingDelete = nil }
            }
        )
    }

    private func requestDelete(_ sub: M2RuleSubData) {
        confirmationGeneration += 1
        pendingDelete = sub
        confirmation = ReaderConfirmation(
            title: "删除规则订阅？",
            message: "只删除此订阅。此前已经导入的书源会保留。",
            confirmTitle: "删除订阅",
            generation: confirmationGeneration,
            confirmAccessibilityIdentifier: "source.subscription.delete.confirm"
        )
    }

    private func notify(_ message: String, key: String) {
        feedback.toast.show(message: message, key: key, feedbackEnabled: frontmost, sceneActive: phase == .active)
    }
}

struct SourceSubscriptionEditor: View {
    let sub: M2RuleSubData?
    let coordinator: SourceManagementCoordinator
    @State private var name: String
    @State private var url: String
    @State private var feedback = SourceSubscriptionFeedback()
    @State private var saving = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase

    init(sub: M2RuleSubData?, coordinator: SourceManagementCoordinator) {
        self.sub = sub
        self.coordinator = coordinator
        _name = State(initialValue: sub?.name ?? "")
        _url = State(initialValue: sub?.url ?? "")
    }

    var body: some View {
        SourceSubscriptionEditorPage(state: pageState, send: handle)
    }

    private var pageState: SourceSubscriptionEditorPageUiState {
        SourceSubscriptionEditorPageUiState(
            isNew: sub == nil,
            name: name,
            url: url,
            saving: saving,
            recovery: feedback.recovery.map {
                SourceSubscriptionRecoveryPageUiState(
                    generation: $0.generation,
                    available: phase == .active && !feedback.verifying
                )
            },
            message: nil,
            toast: phase == .active ? feedback.toast.message : nil,
            canSave: !saving && feedback.recovery == nil
                && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && url.sourceDocumentURL != nil
        )
    }

    private func handle(_ intent: SourceSubscriptionEditorPageIntent) {
        switch intent {
        case .changeName(let value):
            name = value
        case .changeURL(let value):
            url = value
        case .cancel:
            dismiss()
        case .save:
            save()
        case .recover(let generation, let action):
            recover(generation: generation, action: action)
        }
    }

    private func recover(generation: Int, action: Int) {
        guard phase == .active, let recovery = feedback.recovery,
              recovery.generation == generation, action == generation else { return }
        feedback.verifying = true
        Task {
            defer { feedback.verifying = false }
            do {
                let receipt = try await coordinator.verifyPending(expectedOperationId: recovery.operationId)
                guard feedback.recovery == recovery else { return }
                if let receipt {
                    feedback.track(nil)
                    if case .ruleSubPut = receipt { dismiss() } else { showSaveFailure() }
                } else if coordinator.pendingMutation?.operationId != recovery.operationId {
                    feedback.track(nil)
                } else {
                    notifyUnresolved()
                }
            } catch {
                if feedback.recovery == recovery { notifyUnresolved() }
            }
        }
    }

    private func save() {
        guard !saving, feedback.recovery == nil, let address = url.sourceDocumentURL else { return }
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        saving = true
        Task {
            defer { saving = false }
            do {
                let receipt = try await coordinator.saveSourceSubscription(name: title, url: address, existing: sub)
                guard case .ruleSubPut = receipt else { throw SourceManagementCoordinator.Failure.invalidSubscription }
                dismiss()
            } catch SourceManagementCoordinator.Failure.originalUnresolved(let original, _) {
                feedback.track(original)
            } catch {
                showSaveFailure()
            }
        }
    }

    private func showSaveFailure() {
        feedback.toast.show(message: "订阅保存未完成，已保留编辑内容。", key: "editor.save",
                            feedbackEnabled: true, sceneActive: phase == .active)
    }

    private func notifyUnresolved() {
        feedback.toast.show(message: "暂未收到可核对的结果。", key: "verify.pending",
                            feedbackEnabled: true, sceneActive: phase == .active)
    }
}

struct SourceSubscriptionPreviewContent: View {
    let preview: M2RuleSubUpdatePreviewData
    @Binding var selected: Set<String>
    let committing: Bool
    let confirm: () -> Void
    @Environment(\.readerTheme) private var theme

    var body: some View {
        ReaderPageScaffold("") {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
                    HStack {
                        Text("版本差异").readerTypography(ReaderDesignMetrics.pageTitle)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        Text("已选 \(selected.count) 项")
                            .readerTypography(ReaderDesignMetrics.sourceStatusText)
                            .foregroundStyle(theme.secondaryText)
                    }
                    if preview.changes.isEmpty {
                        PageState(state: .empty("没有发现版本差异")).frame(minHeight: 165)
                    }
                    ForEach(preview.changes, id: \.sourceId, content: change)
                }
                .padding(CGFloat(ReaderDesignMetrics.screenInset))
                .frame(maxWidth: 650)
                .frame(maxWidth: .infinity)
            }
            .background(theme.background)
            .safeAreaInset(edge: .bottom) {
                Button(action: confirm) {
                    Text(committing ? "正在应用" : "应用所选规则")
                        .foregroundStyle(theme.onAccent)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.accentFill)
                .disabled(selected.isEmpty || committing)
                .padding(CGFloat(ReaderDesignMetrics.screenInset))
                .background(theme.surface)
                .accessibilityIdentifier("source.subscription.apply")
            }
        }
    }

    private func change(_ item: M2RuleSubUpdateChange) -> some View {
        HStack(spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
            VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)) {
                Text(item.name)
                    .readerTypography(ReaderDesignMetrics.sourceRowTitle)
                    .lineLimit(2)
                Text(item.sourceId)
                    .readerTypography(ReaderDesignMetrics.sourceStatusText)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
            }
            Spacer()
            SourceStatusBadge(label: item.kind.label, tone: item.kind.tone)
            if item.kind.canApply {
                Toggle("选择\(item.name)", isOn: Binding(
                    get: { selected.contains(item.sourceId) },
                    set: { value in
                        if value { selected.insert(item.sourceId) } else { selected.remove(item.sourceId) }
                    }
                ))
                .labelsHidden()
                .tint(theme.accentFill)
            }
        }
        .padding(CGFloat(ReaderDesignMetrics.cardPadding))
        .background(theme.surface, in: RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.cardRadius)))
    }
}

struct SourceSubscriptionPreviewScreen: View {
    let preview: M2RuleSubUpdatePreviewData
    let coordinator: SourceManagementCoordinator
    @State private var selected: Set<String>
    @State private var committing = false
    @State private var confirmation: ReaderConfirmation?
    @State private var confirmationGeneration = 0
    @State private var feedback = SourceSubscriptionFeedback()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase

    init(preview: M2RuleSubUpdatePreviewData, coordinator: SourceManagementCoordinator) {
        self.preview = preview
        self.coordinator = coordinator
        _selected = State(initialValue: Set(preview.changes.filter { $0.kind.canApply }.map(\.sourceId)))
    }

    var body: some View {
        SourceSubscriptionPreviewPage(state: pageState, send: handle)
            .readerConfirmation($confirmation) { _ in commit() }
    }

    private var pageState: SourceSubscriptionPreviewPageUiState {
        let occupied = confirmation != nil
        return SourceSubscriptionPreviewPageUiState(
            changes: preview.changes.map {
                SourceSubscriptionChangePageUiState(
                    sourceId: $0.sourceId,
                    name: $0.name,
                    kind: $0.kind.pageState
                )
            },
            selected: selected,
            committing: committing,
            recovery: feedback.recovery.map {
                SourceSubscriptionRecoveryPageUiState(
                    generation: $0.generation,
                    available: !occupied && phase == .active && !feedback.verifying
                )
            },
            toast: !occupied && phase == .active ? feedback.toast.message : nil,
            foregroundOccupied: occupied
        )
    }

    private func handle(_ intent: SourceSubscriptionPreviewPageIntent) {
        switch intent {
        case .close:
            dismiss()
        case .toggle(let sourceId):
            if selected.contains(sourceId) {
                selected.remove(sourceId)
            } else {
                selected.insert(sourceId)
            }
        case .apply:
            requestApplyConfirmation()
        case .recover(let generation, let action):
            recover(generation: generation, action: action)
        }
    }

    private func recover(generation: Int, action: Int) {
        guard confirmation == nil, phase == .active, let recovery = feedback.recovery,
              recovery.generation == generation, action == generation else { return }
        feedback.verifying = true
        Task {
            defer { feedback.verifying = false }
            do {
                let receipt = try await coordinator.verifyPending(expectedOperationId: recovery.operationId)
                guard feedback.recovery == recovery else { return }
                if let receipt {
                    feedback.track(nil)
                    if case .ruleSubUpdateApplyV1 = receipt { dismiss() } else { showApplyFailure() }
                } else if coordinator.pendingMutation?.operationId != recovery.operationId {
                    feedback.track(nil)
                } else {
                    notifyUnresolved()
                }
            } catch {
                if feedback.recovery == recovery { notifyUnresolved() }
            }
        }
    }

    private func commit() {
        guard !committing, feedback.recovery == nil, !selected.isEmpty else { return }
        committing = true
        let selection = selected.sorted()
        Task {
            defer { committing = false }
            do {
                let response = try await coordinator.confirmSubscription(preview, sourceIds: selection)
                guard case .ruleSubUpdateApplyV1 = response else { throw SourceManagementCoordinator.Failure.invalidSubscription }
                dismiss()
            } catch SourceManagementCoordinator.Failure.originalUnresolved(let original, _) {
                feedback.track(original)
            } catch {
                showApplyFailure()
            }
        }
    }

    private func requestApplyConfirmation() {
        confirmationGeneration += 1
        confirmation = ReaderConfirmation(
            title: "应用订阅规则？",
            message: "将按预览应用 \(selected.count) 条新增或更新的规则。",
            confirmTitle: "确认应用",
            generation: confirmationGeneration,
            isDestructive: false,
            confirmAccessibilityIdentifier: "source.subscription.confirm"
        )
    }

    private func showApplyFailure() {
        feedback.toast.show(message: "应用未完成。若版本已变化，请关闭后重新预览。", key: "preview.apply",
                            feedbackEnabled: confirmation == nil, sceneActive: phase == .active)
    }

    private func notifyUnresolved() {
        feedback.toast.show(message: "暂未收到可核对的结果。", key: "verify.pending",
                            feedbackEnabled: confirmation == nil, sceneActive: phase == .active)
    }
}

@MainActor
@Observable
private final class SourceSubscriptionFeedback {
    struct Recovery: Equatable {
        let operationId: String
        let generation: Int
    }

    let toast = ReaderToastPresenter()
    private(set) var recovery: Recovery?
    private var generation = 0
    var verifying = false

    func track(_ original: M2RulesMutationApplyParams?) {
        switch original?.mutation {
        case .ruleSubPut, .ruleSubDelete, .ruleSubUpdateApplyV1: setRecovery(for: original?.operationId)
        default: setRecovery(for: nil)
        }
    }

    private func setRecovery(for operationId: String?) {
        guard recovery?.operationId != operationId else { return }
        generation += 1
        recovery = operationId.map { .init(operationId: $0, generation: generation) }
    }
}

extension M2RuleSubUpdateChangeKind {
    var canApply: Bool { self == .added || self == .update }

    var pageState: SourceSubscriptionChangeKindPageUiState {
        switch self {
        case .added: .added
        case .update: .update
        case .unchanged: .unchanged
        case .localOnly: .localOnly
        case .conflict: .conflict
        case .removedRemote: .removedRemote
        }
    }

    var label: String {
        switch self {
        case .added: "新增"
        case .update: "更新"
        case .unchanged: "不变"
        case .localOnly: "本机独有"
        case .conflict: "冲突"
        case .removedRemote: "远端移除"
        }
    }

    var tone: SourceStatusBadge.Tone {
        switch self {
        case .added: .success
        case .update: .warning
        case .conflict, .removedRemote: .failure
        case .unchanged, .localOnly: .neutral
        }
    }
}

extension M2RuleSubData {
    static let bookSourceType: Int64 = 0
    static let legacyBookSourceType: Int64 = 3

    var isBookSourceSubscription: Bool {
        type == Self.bookSourceType || type == Self.legacyBookSourceType
    }
}
