import ReaderDesign
import SwiftUI

enum OnlineDirectoryNodeKindUiState: Sendable, Equatable {
    case group, target, disabled
}

struct OnlineDirectoryNodeUiState: Identifiable, Sendable, Equatable {
    let nodeId: String
    let title: String
    let displayTitle: String?
    let depth: Int64
    let kind: OnlineDirectoryNodeKindUiState
    let expanded: Bool
    let chapterIndex: Int64?

    var id: String { nodeId }
}

struct OnlineDirectoryPageUiState: Sendable, Equatable {
    let nodes: [OnlineDirectoryNodeUiState]
    let selected: Int64?
    let page: ReaderPageState
    var busy = false
    var hasMore = false
    var toast: String?

    var overlay: ReaderOverlayState {
        ReaderOverlayState(passiveVisible: toast != nil)
    }
}

enum OnlineDirectoryPageIntent: Sendable, Equatable {
    case retry(Int)
    case refresh
    case loadMore
    case act(String)
    case close
}

struct OnlineDirectoryPage: View {
    let state: OnlineDirectoryPageUiState
    let send: (OnlineDirectoryPageIntent) -> Void
    @Environment(\.readerTheme) private var theme

    var body: some View {
        NavigationStack {
            ReaderPageScaffold("", overlayState: state.overlay) {
                Group {
                    if state.nodes.isEmpty {
                        PageState(state: state.page) { send(.retry($0)) }
                    } else {
                        nodeList
                    }
                }
                .background(theme.background)
            } boundedOverlay: {
                if let toast = state.toast {
                    TransientToast(message: toast)
                        .padding(CGFloat(ReaderDesignMetrics.spaceMedium))
                }
            }
            .navigationTitle("目录")
            .navigationBarTitleDisplayMode(.inline)
            .readerNavigationBar()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { send(.close) }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        send(.refresh)
                    } label: {
                        ReaderIcon(ReaderIconRegistry.refresh)
                            .frame(
                                minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                                minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                            )
                    }
                    .accessibilityLabel("刷新在线目录")
                    .accessibilityIdentifier("m2-directory-refresh")
                    .disabled(state.busy)
                }
            }
        }
    }

    private var nodeList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(state.nodes) { node in
                    Button {
                        send(.act(node.nodeId))
                    } label: {
                        HStack(spacing: CGFloat(ReaderDesignMetrics.controlInlineSpacing)) {
                            if node.kind == .group {
                                ReaderIcon(
                                    node.expanded
                                        ? ReaderIconRegistry.collapse
                                        : ReaderIconRegistry.expand
                                )
                            }
                            Text(node.displayTitle ?? node.title)
                                .readerTypography(ReaderDesignMetrics.rowLabel)
                                .lineLimit(2)
                            Spacer()
                            if let index = node.chapterIndex, index == state.selected {
                                ReaderIcon(ReaderIconRegistry.check)
                                    .foregroundStyle(theme.accent)
                            }
                        }
                        .foregroundStyle(
                            node.chapterIndex != nil && node.chapterIndex == state.selected
                                ? theme.accent
                                : theme.primaryText
                        )
                        .padding(
                            .leading,
                            CGFloat(min(4, max(0, node.depth))) *
                                CGFloat(ReaderDesignMetrics.controlInlineSpacing)
                        )
                        .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(node.kind == .disabled || state.busy)
                    .accessibilityIdentifier(
                        node.chapterIndex.map { "directory-chapter-\($0)" }
                            ?? "directory-group-\(node.nodeId)"
                    )
                    Divider()
                }
                if state.hasMore {
                    Button("继续加载目录") {
                        send(.loadMore)
                    }
                    .readerTypography(ReaderDesignMetrics.rowLabel)
                    .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
                    .padding(.vertical, CGFloat(ReaderDesignMetrics.spaceSmall))
                    .disabled(state.busy)
                }
            }
            .padding(.horizontal, CGFloat(ReaderDesignMetrics.screenInset))
        }
    }
}
