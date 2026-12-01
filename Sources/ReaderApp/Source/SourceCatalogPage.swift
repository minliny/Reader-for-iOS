import ReaderDesign
import SwiftUI

struct SourceRowUiState: Identifiable, Sendable, Equatable {
    let sourceId: String
    let name: String
    let baseURL: String
    let enabled: Bool
    let groupName: String?
    let hasLogin: Bool

    var id: String { sourceId }
}

struct SourceGroupUiState: Identifiable, Sendable, Equatable {
    let groupId: String
    let name: String
    let memberIDs: Set<String>

    var id: String { groupId }
}

struct SourceCatalogPageUiState: Sendable, Equatable {
    let sources: [SourceRowUiState]
    let groups: [SourceGroupUiState]
    let supportsStandaloneGroups: Bool
    let query: String
    let groupID: String?
    let selection: Set<String>
    let selecting: Bool
    let recovery: SourceCatalogRecoveryUiState?
    let toast: String?
    let foregroundOccupied: Bool

    var overlay: ReaderOverlayState {
        ReaderOverlayState(
            passiveVisible: recovery != nil || toast != nil,
            foregroundOccupied: foregroundOccupied
        )
    }
}

struct SourceCatalogRecoveryUiState: Sendable, Equatable {
    let generation: Int
    let available: Bool
}

enum SourceCatalogPageIntent: Sendable, Equatable {
    case add
    case reports
    case subscriptions
    case createGroup
    case renameGroup(String)
    case deleteGroup(String)
    case edit(String)
    case login(String)
    case report(String)
    case setSelecting(Bool)
    case setQuery(String)
    case setGroup(String?)
    case toggleSelection(String)
    case selectVisible(Set<String>)
    case check(Set<String>)
    case delete(Set<String>)
    case clearLogin(String)
    case setEnabled(id: String, enabled: Bool)
    case batchEnabled(ids: Set<String>, enabled: Bool)
    case move(ids: Set<String>, groupId: String?)
    case recover(generation: Int, action: Int)
}

struct SourceCatalogPage: View {
    let state: SourceCatalogPageUiState
    let send: (SourceCatalogPageIntent) -> Void
    @Environment(\.readerTheme) private var theme
    @FocusState private var editingSearch: Bool

    var body: some View {
        ReaderPageScaffold("", overlayState: state.overlay) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
                    shortcuts
                    filters
                    groupActions
                    if state.selecting { batchBar }
                    if displayed.isEmpty {
                        PageState(
                            state: .empty(
                                state.query.isEmpty && state.groupID == nil
                                    ? "还没有书源"
                                    : "没有符合筛选的书源"
                            )
                        )
                        .frame(minHeight: 190)
                    }
                    ForEach(displayed) { source in
                        row(source)
                    }
                }
                .padding(CGFloat(ReaderDesignMetrics.screenInset))
                .frame(maxWidth: 650)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(theme.background)
        } boundedOverlay: {
            VStack(spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
                if let recovery = state.recovery {
                    RecoveryNotice(
                        title: "需要核对书源操作",
                        message: "上一次变更尚未确认，核对前会保留已有书源。",
                        generation: recovery.generation,
                        action: .init(title: "核对原操作", generation: recovery.generation),
                        availability: recovery.available,
                        onAction: { generation, action in
                            send(.recover(generation: generation, action: action))
                        }
                    )
                }
                if let toast = state.toast {
                    TransientToast(message: toast)
                }
            }
            .padding(CGFloat(ReaderDesignMetrics.spaceSmall))
        }
    }

    private var displayed: [SourceRowUiState] {
        let members = state.groups.first(where: { $0.groupId == state.groupID })?.memberIDs ?? []
        let visible = state.groupID == nil
            ? state.sources
            : state.sources.filter { members.contains($0.sourceId) }
        let needle = state.query.trimmingCharacters(in: .whitespacesAndNewlines)
        return visible.filter {
            needle.isEmpty ||
                $0.name.localizedCaseInsensitiveContains(needle) ||
                $0.baseURL.localizedCaseInsensitiveContains(needle)
        }
    }

    private var groupTitle: String {
        if let groupID = state.groupID {
            if groupID.isEmpty { return "未分组" }
            return state.groups.first { $0.groupId == groupID }?.name ?? "全部分组"
        }
        return "全部分组"
    }

    private var groupMemberIDs: Set<String> {
        guard let groupID = state.groupID else { return [] }
        return state.groups.first { $0.groupId == groupID }?.memberIDs ?? []
    }

    private var currentGroup: SourceGroupUiState? {
        guard let groupID = state.groupID, !groupID.isEmpty else { return nil }
        return state.groups.first { $0.groupId == groupID }
    }

    private var shortcuts: some View {
        HStack(spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
            shortcut("导入书源", ReaderIconRegistry.add, id: "source.add") {
                send(.add)
            }
            shortcut("批量报告", ReaderIconRegistry.sourceHealthCheck, id: "source.reports") {
                send(.reports)
            }
            shortcut(
                "规则订阅",
                ReaderIconRegistry.sourceSubscription,
                id: "source.subscriptions"
            ) {
                send(.subscriptions)
            }
        }
    }

    private var filters: some View {
        HStack(spacing: CGFloat(ReaderDesignMetrics.controlInlineSpacing)) {
            ReaderSearchField(
                text: Binding(
                    get: { state.query },
                    set: { send(.setQuery($0)) }
                ),
                prompt: "搜索书源",
                onSubmit: { editingSearch = false },
                accessibilityIdentifier: "source.search"
            )
            Menu {
                Button("全部分组") {
                    send(.setGroup(nil))
                }
                ForEach(state.groups) { group in
                    Button(group.name) {
                        send(.setGroup(group.groupId))
                    }
                }
                Button("未分组") {
                    send(.setGroup(""))
                }
                Divider()
                if state.supportsStandaloneGroups {
                    Button("新建分组…") { send(.createGroup) }
                } else {
                    Text("分组随书源创建")
                }
            } label: {
                Label {
                    Text(groupTitle).lineLimit(1)
                } icon: {
                    ReaderIcon(ReaderIconRegistry.filter)
                }
                .readerTypography(ReaderDesignMetrics.sourceFilterFieldText)
                .foregroundStyle(theme.accent)
                .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
            }
            .accessibilityIdentifier("source.groups")
            ReaderButton(state.selecting ? "完成" : "批量", kind: .quiet) {
                send(.setSelecting(!state.selecting))
            }
            .accessibilityIdentifier("source.batch")
        }
    }

    @ViewBuilder
    private var groupActions: some View {
        if state.groupID != nil {
            HStack(spacing: CGFloat(ReaderDesignMetrics.controlInlineSpacing)) {
                Text("\(groupTitle) · \(groupMemberIDs.count) 项")
                    .readerTypography(ReaderDesignMetrics.sourceStatusText)
                    .foregroundStyle(theme.secondaryText)
                Spacer()
                Menu("整组操作") {
                    Button("全部启用") {
                        send(.batchEnabled(ids: groupMemberIDs, enabled: true))
                    }
                    .disabled(groupMemberIDs.isEmpty)
                    Button("全部停用") {
                        send(.batchEnabled(ids: groupMemberIDs, enabled: false))
                    }
                    .disabled(groupMemberIDs.isEmpty)
                    Button("整组分层检测") { send(.check(groupMemberIDs)) }
                        .disabled(groupMemberIDs.isEmpty)
                    if let currentGroup {
                        Divider()
                        Button("重命名分组…") {
                            send(.renameGroup(currentGroup.groupId))
                        }
                        Button("删除分组…", role: .destructive) {
                            send(.deleteGroup(currentGroup.groupId))
                        }
                    }
                }
                .disabled(groupMemberIDs.isEmpty && currentGroup == nil)
                .accessibilityIdentifier("source.group.actions")
            }
            .padding(.horizontal, CGFloat(ReaderDesignMetrics.cardPadding))
            .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
            .background(
                theme.mutedFill,
                in: RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.inputRadius))
            )
        }
    }

    private var batchBar: some View {
        HStack {
            Text("已选 \(state.selection.count) 项")
                .readerTypography(ReaderDesignMetrics.sourceStatusText)
                .foregroundStyle(theme.secondaryText)
            Spacer()
            Button("全选结果") {
                send(.selectVisible(Set(displayed.map(\.sourceId))))
            }
            .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
            .accessibilityIdentifier("source.select.visible")
            Menu("批量操作") {
                Button("启用所选") {
                    send(.batchEnabled(ids: state.selection, enabled: true))
                }
                Button("停用所选") {
                    send(.batchEnabled(ids: state.selection, enabled: false))
                }
                Button("检测所选") { send(.check(state.selection)) }
                    .accessibilityIdentifier("source.check.selected")
                Menu("移动到分组") {
                    Button("未分组") {
                        send(.move(ids: state.selection, groupId: nil))
                    }
                    ForEach(state.groups) { group in
                        Button(group.name) {
                            send(.move(ids: state.selection, groupId: group.groupId))
                        }
                    }
                }
                .accessibilityIdentifier("source.move")
                Button("删除所选", role: .destructive) {
                    send(.delete(state.selection))
                }
            }
            .disabled(state.selection.isEmpty)
            .accessibilityIdentifier("source.batch.actions")
        }
        .readerTypography(ReaderDesignMetrics.sourceFilterFieldText)
        .padding(.horizontal, CGFloat(ReaderDesignMetrics.cardPadding))
        .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
        .background(
            theme.accentTint,
            in: RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.inputRadius))
        )
    }

    private func row(_ source: SourceRowUiState) -> some View {
        HStack(spacing: CGFloat(ReaderDesignMetrics.controlInlineSpacing)) {
            if state.selecting {
                Button {
                    send(.toggleSelection(source.sourceId))
                } label: {
                    ReaderIcon(
                        state.selection.contains(source.sourceId)
                            ? ReaderIconRegistry.checkCircle
                            : ReaderIconRegistry.folder
                    )
                    .frame(
                        minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                        minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                    )
                }
                .buttonStyle(.plain)
                .foregroundStyle(theme.accent)
                .accessibilityLabel("选择\(source.name)")
                .accessibilityAddTraits(
                    state.selection.contains(source.sourceId) ? .isSelected : []
                )
                .accessibilityIdentifier("source.select.\(source.sourceId)")
            } else {
                ReaderIcon(ReaderIconRegistry.link)
                    .frame(
                        width: CGFloat(ReaderDesignMetrics.sourceRowIconSize),
                        height: CGFloat(ReaderDesignMetrics.sourceRowIconSize)
                    )
                    .foregroundStyle(theme.accent)
                    .background(
                        theme.accentTint,
                        in: RoundedRectangle(
                            cornerRadius: CGFloat(ReaderDesignMetrics.inputRadius)
                        )
                    )
            }
            Button {
                editingSearch = false
                send(.edit(source.sourceId))
            } label: {
                VStack(
                    alignment: .leading,
                    spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)
                ) {
                    Text(source.name)
                        .readerTypography(ReaderDesignMetrics.sourceRowTitle)
                        .lineLimit(2)
                    Text(source.baseURL)
                        .readerTypography(ReaderDesignMetrics.sourceStatusText)
                        .foregroundStyle(theme.secondaryText)
                        .lineLimit(1)
                    if let group = source.groupName {
                        SourcePageBadge(label: group)
                    }
                }
                .foregroundStyle(theme.primaryText)
                .frame(
                    maxWidth: .infinity,
                    minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                    alignment: .leading
                )
                .background(theme.surface)
                .contentShape(.interaction, Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("source.row.\(source.sourceId)")
            Toggle(
                "启用\(source.name)",
                isOn: Binding(
                    get: { source.enabled },
                    set: { send(.setEnabled(id: source.sourceId, enabled: $0)) }
                )
            )
            .labelsHidden()
            .tint(theme.accentFill)
            .frame(
                minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
            )
            .accessibilityIdentifier("source.toggle.\(source.sourceId)")
            Menu {
                Button("编辑书源") { send(.edit(source.sourceId)) }
                Button("分层检测") { send(.check([source.sourceId])) }
                Button("查看检测报告") { send(.report(source.sourceId)) }
                if source.hasLogin {
                    Button("打开登录页") { send(.login(source.sourceId)) }
                        .disabled(!source.enabled)
                        .accessibilityIdentifier("source.login.\(source.sourceId)")
                    Button("清除登录态") { send(.clearLogin(source.sourceId)) }
                }
                Button("删除书源", role: .destructive) {
                    send(.delete([source.sourceId]))
                }
            } label: {
                ReaderIcon(ReaderIconRegistry.more)
                    .foregroundStyle(theme.accent)
                    .frame(
                        width: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                        height: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                    )
            }
            .accessibilityLabel("\(source.name)的更多操作")
            .accessibilityIdentifier("source.more.\(source.sourceId)")
        }
        .padding(CGFloat(ReaderDesignMetrics.cardPadding))
        .background(
            theme.surface,
            in: RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.cardRadius))
        )
    }

    private func shortcut(
        _ title: String,
        _ icon: ReaderIconMapping,
        id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)) {
                ReaderIcon(icon)
                    .frame(height: CGFloat(ReaderDesignMetrics.sourceCheckActionSize))
                Text(title)
                    .readerTypography(ReaderDesignMetrics.sourceStatusText)
                    .lineLimit(1)
            }
            .frame(
                maxWidth: .infinity,
                minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
            )
            .padding(.vertical, CGFloat(ReaderDesignMetrics.spaceExtraSmall))
            .foregroundStyle(theme.accent)
            .background(
                theme.surface,
                in: RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.cardRadius))
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

private struct SourcePageBadge: View {
    let label: String
    @Environment(\.readerTheme) private var theme

    var body: some View {
        Text(label)
            .readerTypography(ReaderDesignMetrics.sourceTransferBadgeText)
            .foregroundStyle(theme.secondaryText)
            .padding(
                .horizontal,
                CGFloat(ReaderDesignMetrics.sourceTransferBadgeInlinePadding)
            )
            .padding(
                .vertical,
                CGFloat(ReaderDesignMetrics.sourceTransferBadgeBlockPadding)
            )
            .background(
                theme.mutedFill,
                in: RoundedRectangle(
                    cornerRadius: CGFloat(ReaderDesignMetrics.sourceTransferBadgeRadius)
                )
            )
    }
}
