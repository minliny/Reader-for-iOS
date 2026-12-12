import ReaderDesign
import SwiftUI

struct SourceSubscriptionPageRowUiState: Identifiable, Sendable, Equatable {
    let id: String
    let name: String
    let url: String
}

struct SourceSubscriptionRecoveryPageUiState: Sendable, Equatable {
    let generation: Int
    let available: Bool
}

struct SourceSubscriptionsPageUiState: Sendable, Equatable {
    let subscriptions: [SourceSubscriptionPageRowUiState]?
    let loaded: Bool
    let loadFailed: Bool
    let busy: Bool
    let recovery: SourceSubscriptionRecoveryPageUiState?
    let toast: String?
    let foregroundOccupied: Bool

    var overlay: ReaderOverlayState {
        ReaderOverlayState(
            passiveVisible: recovery != nil || toast != nil,
            foregroundOccupied: foregroundOccupied
        )
    }
}

enum SourceSubscriptionsPageIntent: Sendable, Equatable {
    case close
    case add
    case edit(String)
    case preview(String)
    case delete(String)
    case retry
    case recover(generation: Int, action: Int)
}

struct SourceSubscriptionsPage: View {
    let state: SourceSubscriptionsPageUiState
    let send: (SourceSubscriptionsPageIntent) -> Void
    @Environment(\.readerTheme) private var theme

    private var actionBlocked: Bool { state.busy || state.recovery != nil }

    var body: some View {
        ReaderPageScaffold("", overlayState: state.overlay) {
            Group {
                if let subscriptions = state.subscriptions {
                    if subscriptions.isEmpty {
                        PageState(state: .empty("还没有规则订阅"))
                    } else {
                        ScrollView {
                            LazyVStack(spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
                                ForEach(subscriptions) { subscription in
                                    row(subscription)
                                }
                            }
                            .padding(CGFloat(ReaderDesignMetrics.screenInset))
                        }
                    }
                } else {
                    PageState(
                        state: state.loadFailed
                            ? .failed("无法读取规则订阅", actionGeneration: 0)
                            : .loading
                    ) { _ in
                        send(.retry)
                    }
                }
            }
            .background(theme.background)
        } boundedOverlay: {
            SourceSubscriptionOverlay(
                recovery: state.recovery,
                toast: state.toast,
                onRecover: { generation, action in
                    send(.recover(generation: generation, action: action))
                }
            )
        }
        .navigationTitle("规则订阅")
        .navigationBarTitleDisplayMode(.inline)
        .readerNavigationBar()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("关闭") { send(.close) }
                    .frame(
                        minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                        minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                    )
                    .accessibilityIdentifier("source.subscription.close")
            }
            ToolbarItem(placement: .primaryAction) {
                Button { send(.add) } label: {
                    ReaderIcon(ReaderIconRegistry.add)
                        .frame(
                            width: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                            height: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                        )
                }
                .accessibilityLabel("新增订阅")
                .accessibilityIdentifier("source.subscription.add")
                .disabled(actionBlocked || state.subscriptions == nil)
            }
        }
    }

    private func row(_ subscription: SourceSubscriptionPageRowUiState) -> some View {
        ReaderCard {
            VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceExtraSmall)) {
                HStack {
                    ReaderIcon(ReaderIconRegistry.sourceSubscription)
                    Text(subscription.name)
                        .readerTypography(ReaderDesignMetrics.sourceRowTitle)
                    Spacer()
                    Menu {
                        Button("编辑订阅") { send(.edit(subscription.id)) }
                            .accessibilityIdentifier("source.subscription.edit.\(subscription.id)")
                        Button("删除订阅", role: .destructive) {
                            send(.delete(subscription.id))
                        }
                    } label: {
                        ReaderIcon(ReaderIconRegistry.more)
                            .frame(
                                width: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                                height: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                            )
                    }
                    .accessibilityLabel("\(subscription.name)的更多操作")
                    .accessibilityIdentifier("source.subscription.more.\(subscription.id)")
                    .disabled(actionBlocked)
                }
                Text(subscription.url)
                    .readerTypography(ReaderDesignMetrics.sourceStatusText)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(2)
                ReaderButton("预览版本差异", systemImage: "arrow.triangle.2.circlepath", kind: .quiet) {
                    send(.preview(subscription.id))
                }
                .disabled(actionBlocked)
                .accessibilityIdentifier("source.subscription.preview.\(subscription.id)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("source.subscription.row.\(subscription.id)")
    }
}

struct SourceSubscriptionEditorPageUiState: Sendable, Equatable {
    let isNew: Bool
    let name: String
    let url: String
    let saving: Bool
    let recovery: SourceSubscriptionRecoveryPageUiState?
    let message: String?
    let toast: String?
    let canSave: Bool

    var overlay: ReaderOverlayState {
        ReaderOverlayState(passiveVisible: recovery != nil || toast != nil)
    }
}

enum SourceSubscriptionEditorPageIntent: Sendable, Equatable {
    case changeName(String)
    case changeURL(String)
    case cancel
    case save
    case recover(generation: Int, action: Int)
}

struct SourceSubscriptionEditorPage: View {
    let state: SourceSubscriptionEditorPageUiState
    let send: (SourceSubscriptionEditorPageIntent) -> Void
    @Environment(\.readerTheme) private var theme

    var body: some View {
        ReaderPageScaffold("", overlayState: state.overlay) {
            Form {
                Section("订阅信息") {
                    ReaderTextField(
                        text: Binding(
                            get: { state.name },
                            set: { send(.changeName($0)) }
                        ),
                        prompt: "订阅名称",
                        accessibilityIdentifier: "source.subscription.name"
                    )
                    ReaderTextField(
                        text: Binding(
                            get: { state.url },
                            set: { send(.changeURL($0)) }
                        ),
                        prompt: "规则包网址",
                        keyboardType: .URL,
                        textContentType: .URL,
                        accessibilityIdentifier: "source.subscription.url"
                    )
                }
                if let message = state.message {
                    Section {
                        Text(message)
                            .foregroundStyle(theme.danger)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(theme.background)
            .disabled(state.saving || state.recovery != nil)
        } boundedOverlay: {
            SourceSubscriptionOverlay(
                recovery: state.recovery,
                toast: state.toast,
                onRecover: { generation, action in
                    send(.recover(generation: generation, action: action))
                }
            )
        }
        .navigationTitle(state.isNew ? "新增规则订阅" : "编辑规则订阅")
        .navigationBarTitleDisplayMode(.inline)
        .readerNavigationBar()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { send(.cancel) }
                    .disabled(state.saving || state.recovery != nil)
                    .frame(
                        minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                        minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                    )
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(state.saving ? "保存中" : "保存") { send(.save) }
                    .disabled(!state.canSave)
                    .frame(
                        minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                        minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                    )
                    .accessibilityIdentifier("source.subscription.save")
            }
        }
    }
}

enum SourceSubscriptionChangeKindPageUiState: String, Sendable, Equatable {
    case added, update, unchanged, localOnly, conflict, removedRemote

    var title: String {
        switch self {
        case .added: "新增"
        case .update: "更新"
        case .unchanged: "不变"
        case .localOnly: "本机独有"
        case .conflict: "冲突"
        case .removedRemote: "远端移除"
        }
    }

    var canApply: Bool { self == .added || self == .update }
}

struct SourceSubscriptionChangePageUiState: Identifiable, Sendable, Equatable {
    let sourceId: String
    let name: String
    let kind: SourceSubscriptionChangeKindPageUiState

    var id: String { sourceId }
}

struct SourceSubscriptionPreviewPageUiState: Sendable, Equatable {
    let changes: [SourceSubscriptionChangePageUiState]
    let selected: Set<String>
    let committing: Bool
    let recovery: SourceSubscriptionRecoveryPageUiState?
    let toast: String?
    let foregroundOccupied: Bool

    var overlay: ReaderOverlayState {
        ReaderOverlayState(
            passiveVisible: recovery != nil || toast != nil,
            foregroundOccupied: foregroundOccupied
        )
    }
}

enum SourceSubscriptionPreviewPageIntent: Sendable, Equatable {
    case close
    case toggle(String)
    case apply
    case recover(generation: Int, action: Int)
}

struct SourceSubscriptionPreviewPage: View {
    let state: SourceSubscriptionPreviewPageUiState
    let send: (SourceSubscriptionPreviewPageIntent) -> Void
    @Environment(\.readerTheme) private var theme

    var body: some View {
        ReaderPageScaffold("", overlayState: state.overlay) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
                    HStack {
                        Text("版本差异")
                            .readerTypography(ReaderDesignMetrics.pageTitle)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        Text("已选 \(state.selected.count) 项")
                            .readerTypography(ReaderDesignMetrics.sourceStatusText)
                            .foregroundStyle(theme.secondaryText)
                    }
                    if state.changes.isEmpty {
                        PageState(state: .empty("没有发现版本差异"))
                            .frame(minHeight: 165)
                    }
                    ForEach(state.changes) { change in
                        row(change)
                    }
                }
                .padding(CGFloat(ReaderDesignMetrics.screenInset))
                .frame(maxWidth: 650)
                .frame(maxWidth: .infinity)
            }
            .background(theme.background)
            .safeAreaInset(edge: .bottom) {
                ReaderButton(
                    state.committing ? "正在应用" : "应用所选规则",
                    fillsWidth: true
                ) {
                    send(.apply)
                }
                .disabled(state.selected.isEmpty || state.committing || state.recovery != nil)
                .padding(CGFloat(ReaderDesignMetrics.screenInset))
                .background(theme.surface)
                .accessibilityIdentifier("source.subscription.apply")
            }
            .disabled(state.committing || state.recovery != nil)
        } boundedOverlay: {
            SourceSubscriptionOverlay(
                recovery: state.recovery,
                toast: state.toast,
                onRecover: { generation, action in
                    send(.recover(generation: generation, action: action))
                }
            )
        }
        .navigationTitle("订阅差异预览")
        .navigationBarTitleDisplayMode(.inline)
        .readerNavigationBar()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("关闭") { send(.close) }
                    .disabled(state.committing || state.recovery != nil)
                    .frame(
                        minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                        minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                    )
            }
        }
    }

    private func row(_ item: SourceSubscriptionChangePageUiState) -> some View {
        ReaderCard {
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
                SourceStatusBadge(label: item.kind.title, tone: item.kind.tone)
                if item.kind.canApply {
                    Toggle(
                        "选择\(item.name)",
                        isOn: Binding(
                            get: { state.selected.contains(item.sourceId) },
                            set: { _ in send(.toggle(item.sourceId)) }
                        )
                    )
                    .labelsHidden()
                    .tint(theme.accentFill)
                    .frame(
                        minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                        minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                    )
                    .disabled(state.committing || state.recovery != nil)
                }
            }
        }
    }
}

private struct SourceSubscriptionOverlay: View {
    let recovery: SourceSubscriptionRecoveryPageUiState?
    let toast: String?
    let onRecover: (Int, Int) -> Void

    var body: some View {
        VStack(spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
            if let recovery {
                RecoveryNotice(
                    title: "需要核对订阅操作",
                    message: "上一次变更尚未确认，可重新核对结果。",
                    generation: recovery.generation,
                    action: recovery.available
                        ? ReaderRecoveryAction(title: "核对原操作", generation: recovery.generation)
                        : nil,
                    availability: recovery.available,
                    onAction: onRecover
                )
            }
            if let toast {
                TransientToast(message: toast)
            }
        }
        .padding(CGFloat(ReaderDesignMetrics.spaceSmall))
    }
}

private extension SourceSubscriptionChangeKindPageUiState {
    var tone: SourceStatusBadge.Tone {
        switch self {
        case .added: .success
        case .update: .warning
        case .conflict, .removedRemote: .failure
        case .unchanged, .localOnly: .neutral
        }
    }
}
