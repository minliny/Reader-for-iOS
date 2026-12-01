import ReaderDesign
import SwiftUI

struct SourceSwitchRowUiState: Identifiable, Sendable, Equatable {
    struct Identity: Hashable, Sendable {
        let sourceId: String
        let bookId: String
    }

    let sourceId: String
    let bookId: String
    let title: String
    let author: String?
    let sourceName: String
    let responseMillis: Int64?

    var id: Identity { .init(sourceId: sourceId, bookId: bookId) }
}

struct OnlineSourceSwitchPageUiState: Sendable, Equatable {
    let title: String
    let currentSource: String
    let rows: [SourceSwitchRowUiState]
    var busy = false
    var hasLoaded = true
    var failed = false
    var toast: String?

    var overlay: ReaderOverlayState {
        ReaderOverlayState(passiveVisible: toast != nil)
    }
}

enum OnlineSourceSwitchPageIntent: Sendable, Equatable {
    case refresh
    case choose(SourceSwitchRowUiState.Identity)
    case close
}

struct OnlineSourceSwitchPage: View {
    let state: OnlineSourceSwitchPageUiState
    let send: (OnlineSourceSwitchPageIntent) -> Void
    @Environment(\.readerTheme) private var theme

    var body: some View {
        NavigationStack {
            ReaderPageScaffold("", overlayState: state.overlay) {
                GeometryReader { geometry in
                    VStack(
                        alignment: .leading,
                        spacing: CGFloat(ReaderDesignMetrics.spaceMedium)
                    ) {
                        heading
                        if state.rows.isEmpty {
                            if state.busy || !state.hasLoaded {
                                PageState(state: .loading)
                            } else if state.failed {
                                PageState(
                                    state: .failed(
                                        "暂时无法查找候选书源。",
                                        actionGeneration: 0
                                    )
                                ) { _ in
                                    send(.refresh)
                                }
                            } else {
                                PageState(state: .empty("暂无可切换的书源"))
                            }
                        } else {
                            candidates(
                                narrow: geometry.size.width <
                                    CGFloat(ReaderDesignMetrics.narrowBreakpoint)
                            )
                        }
                    }
                    .padding(CGFloat(ReaderDesignMetrics.screenInset))
                    .frame(
                        maxWidth: CGFloat(ReaderDesignMetrics.sourceSwitchDrawerMaxWidth)
                    )
                    .frame(
                        maxWidth: .infinity,
                        maxHeight: .infinity,
                        alignment: .top
                    )
                }
                .background(theme.background)
            } boundedOverlay: {
                if let toast = state.toast {
                    TransientToast(message: toast)
                        .padding(CGFloat(ReaderDesignMetrics.spaceMedium))
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { send(.close) }
                        .disabled(state.busy)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .readerNavigationBar()
        }
        .presentationCornerRadius(
            CGFloat(ReaderDesignMetrics.sourceSwitchDrawerRadius)
        )
    }

    private var heading: some View {
        HStack(alignment: .top) {
            VStack(
                alignment: .leading,
                spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)
            ) {
                Text("切换书源")
                    .readerTypography(ReaderDesignMetrics.sourceSwitchHeading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("m2-switch-sheet")
                Text(state.title)
                    .readerTypography(ReaderDesignMetrics.sourceSwitchBookTitle)
                    .lineLimit(2)
                Text("当前书源 · \(state.currentSource)")
                    .readerTypography(ReaderDesignMetrics.rowDetail)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(2)
            }
            Spacer()
            Button {
                send(.refresh)
            } label: {
                ReaderIcon(ReaderIconRegistry.refresh)
                    .frame(
                        width: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                        height: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                    )
                    .background(theme.elevated, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("重新查找书源")
            .accessibilityIdentifier("m2-switch-refresh")
            .disabled(state.busy)
        }
    }

    private func candidates(narrow: Bool) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array(state.rows.enumerated()), id: \.element.id) { offset, row in
                    Button {
                        send(.choose(row.id))
                    } label: {
                        HStack(spacing: CGFloat(ReaderDesignMetrics.controlInlineSpacing)) {
                            VStack(
                                alignment: .leading,
                                spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)
                            ) {
                                Text(row.sourceName)
                                    .readerTypography(
                                        ReaderDesignMetrics.sourceSwitchCandidateName
                                    )
                                    .lineLimit(2)
                                if let author = row.author, !author.isEmpty {
                                    Text(author)
                                        .readerTypography(ReaderDesignMetrics.rowDetail)
                                        .foregroundStyle(theme.secondaryText)
                                        .lineLimit(1)
                                }
                            }
                            Spacer(minLength: 0)
                            if let millis = row.responseMillis {
                                Text("\(millis) ms")
                                    .readerTypography(ReaderDesignMetrics.rowDetail)
                                    .foregroundStyle(theme.secondaryText)
                                    .frame(
                                        width: CGFloat(
                                            narrow
                                                ? ReaderDesignMetrics.sourceSwitchNarrowTimingColumnWidth
                                                : ReaderDesignMetrics.sourceSwitchTimingColumnWidth
                                        ),
                                        alignment: .trailing
                                    )
                            }
                            ReaderIcon(ReaderIconRegistry.drillIn)
                                .foregroundStyle(theme.accent)
                        }
                        .padding(.horizontal, CGFloat(ReaderDesignMetrics.cardPadding))
                        .frame(
                            minHeight: CGFloat(ReaderDesignMetrics.sourceSwitchRowHeight)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(state.busy)
                    .accessibilityIdentifier("m2-switch-candidate-\(offset)")
                    if offset != state.rows.count - 1 {
                        Divider()
                            .padding(
                                .horizontal,
                                CGFloat(ReaderDesignMetrics.cardPadding)
                            )
                    }
                }
            }
            .background(
                theme.surface,
                in: .rect(cornerRadius: CGFloat(ReaderDesignMetrics.cardRadius))
            )
        }
    }
}
