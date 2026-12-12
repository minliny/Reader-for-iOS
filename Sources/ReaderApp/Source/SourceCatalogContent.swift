import ReaderCoreBridge
import ReaderDesign
import SwiftUI

enum SourceListAction {
    case add, subscriptions, reports, select, selectVisible(Set<String>)
    case edit(M2SourceListEntry), enabled(String, Bool), batchEnabled(Set<String>, Bool)
    case login(String), clearLogin(M2SourceListEntry)
    case check(Set<String>), delete(Set<String>)
    case report(M2SourceListEntry)
    case createGroup, renameGroup(M2SourceGroupRecord), deleteGroup(M2SourceGroupRecord)
    case move(Set<String>, String?)
}

struct SourceCatalogContent: View {
    let sources: [M2SourceListEntry]
    let groups: M2SourceGroupCatalogData?
    @Binding var query: String
    @Binding var groupID: String?
    @Binding var selection: Set<String>
    let selecting: Bool
    let supportsStandaloneGroups: Bool
    let onAction: (SourceListAction) -> Void
    var recovery: SourceCatalogRecoveryUiState?
    var toast: String?
    var foregroundOccupied = false
    var onRecovery: (Int, Int) -> Void = { _, _ in }

    var body: some View {
        SourceCatalogPage(state: uiState, send: handle)
    }

    private var uiState: SourceCatalogPageUiState {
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
            supportsStandaloneGroups: supportsStandaloneGroups,
            query: query,
            groupID: groupID,
            selection: selection,
            selecting: selecting,
            recovery: recovery,
            toast: toast,
            foregroundOccupied: foregroundOccupied
        )
    }

    private func handle(_ intent: SourceCatalogPageIntent) {
        switch intent {
        case .add:
            onAction(.add)
        case .reports:
            onAction(.reports)
        case .subscriptions:
            onAction(.subscriptions)
        case .createGroup:
            onAction(.createGroup)
        case .renameGroup(let groupId):
            if let group = groups?.groups.first(where: { $0.groupId == groupId }) {
                onAction(.renameGroup(group))
            }
        case .deleteGroup(let groupId):
            if let group = groups?.groups.first(where: { $0.groupId == groupId }) {
                onAction(.deleteGroup(group))
            }
        case .edit(let sourceId):
            if let source = source(sourceId) { onAction(.edit(source)) }
        case .login(let sourceId):
            onAction(.login(sourceId))
        case .report(let sourceId):
            if let source = source(sourceId) { onAction(.report(source)) }
        case .setSelecting:
            onAction(.select)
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
            onAction(.selectVisible(ids))
        case .check(let ids):
            onAction(.check(ids))
        case .delete(let ids):
            onAction(.delete(ids))
        case .clearLogin(let sourceId):
            if let source = source(sourceId) { onAction(.clearLogin(source)) }
        case .setEnabled(let id, let enabled):
            onAction(.enabled(id, enabled))
        case .batchEnabled(let ids, let enabled):
            onAction(.batchEnabled(ids, enabled))
        case .move(let ids, let groupId):
            onAction(.move(ids, groupId))
        case .recover(let generation, let action):
            onRecovery(generation, action)
        }
    }

    private func source(_ sourceId: String) -> M2SourceListEntry? {
        sources.first { $0.sourceId == sourceId }
    }

    private func groupName(for source: M2SourceListEntry) -> String? {
        guard let membership = groups?.memberships.first(where: {
            $0.sourceId == source.sourceId
        }) else { return nil }
        return groups?.groups.first { $0.groupId == membership.groupId }?.name
    }
}

extension M2SourceListEntry {
    var hasLogin: Bool {
        if case .string(let value) = bookSource?["loginUrl"] {
            return !value.isEmpty
        }
        return false
    }
}

struct SourceStatusBadge: View {
    enum Tone { case neutral, success, warning, failure }
    let label: String
    let tone: Tone
    @Environment(\.readerTheme) private var theme

    var body: some View {
        Text(label)
            .readerTypography(ReaderDesignMetrics.sourceTransferBadgeText)
            .foregroundStyle(ink)
            .padding(
                .horizontal,
                CGFloat(ReaderDesignMetrics.sourceTransferBadgeInlinePadding)
            )
            .padding(
                .vertical,
                CGFloat(ReaderDesignMetrics.sourceTransferBadgeBlockPadding)
            )
            .background(
                fill,
                in: RoundedRectangle(
                    cornerRadius: CGFloat(ReaderDesignMetrics.sourceTransferBadgeRadius)
                )
            )
    }

    private var ink: Color {
        switch tone {
        case .neutral: theme.secondaryText
        case .success: theme.success
        case .warning: theme.primaryText
        case .failure: theme.danger
        }
    }

    private var fill: Color {
        switch tone {
        case .neutral: theme.mutedFill
        case .success: theme.accentTint
        case .warning: theme.field
        case .failure: theme.dangerTint
        }
    }
}
