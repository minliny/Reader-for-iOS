import ReaderDesign
import SwiftUI

struct OnlineBookDetailPageUiState: Sendable, Equatable {
    let book: ReaderBookUiState
    var isShelved = false
    var busy = false
    var canRemove = false
}

enum OnlineBookDetailPageIntent: Sendable, Equatable {
    case add
    case read
    case switchSource
    case downloads
    case directory
    case refresh
    case remove
}

struct OnlineBookDetailPage<Cover: View>: View {
    let state: OnlineBookDetailPageUiState
    let send: (OnlineBookDetailPageIntent) -> Void
    private let cover: (ReaderBookUiState, CGFloat, CGFloat, CGFloat) -> Cover
    @Environment(\.readerTheme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    init(
        state: OnlineBookDetailPageUiState,
        send: @escaping (OnlineBookDetailPageIntent) -> Void,
        @ViewBuilder cover: @escaping (ReaderBookUiState, CGFloat, CGFloat, CGFloat) -> Cover
    ) {
        self.state = state
        self.send = send
        self.cover = cover
    }

    var body: some View {
        ReaderPageScaffold("") {
            GeometryReader { proxy in
                let wide = proxy.size.width >= CGFloat(ReaderDesignMetrics.wideBreakpoint)
                ScrollView {
                    if wide {
                        HStack(alignment: .top, spacing: CGFloat(ReaderDesignMetrics.spaceLarge)) {
                            VStack(spacing: CGFloat(ReaderDesignMetrics.spaceMedium)) {
                                hero(wide: true)
                                actions
                            }
                            summary
                        }
                        .padding(CGFloat(ReaderDesignMetrics.screenInset))
                    } else {
                        VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceMedium)) {
                            hero(wide: false)
                            actions
                            summary
                        }
                        .padding(CGFloat(ReaderDesignMetrics.screenInset))
                    }
                }
            }
            .background(theme.background)
        }
    }

    private var book: ReaderBookUiState { state.book }

    private func hero(wide: Bool) -> some View {
        ReaderCard {
            HStack(alignment: .top, spacing: CGFloat(ReaderDesignMetrics.spaceMedium)) {
                cover(
                    book,
                    CGFloat(ReaderDesignMetrics.onlineDetailCoverWidth),
                    CGFloat(ReaderDesignMetrics.onlineDetailCoverHeight),
                    CGFloat(ReaderDesignMetrics.onlineDetailCoverRadius)
                )
                VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceExtraSmall)) {
                    Text(book.title)
                        .readerTypography(
                            wide
                                ? ReaderDesignMetrics.onlineDetailWideTitle
                                : ReaderDesignMetrics.onlineDetailTitle
                        )
                        .accessibilityAddTraits(.isHeader)
                        .lineLimit(3)
                        .accessibilityIdentifier("m2-detail-page")
                    if !book.author.isEmpty {
                        Text(book.author)
                            .readerTypography(ReaderDesignMetrics.onlineReadingMetadata)
                            .foregroundStyle(theme.secondaryText)
                    }
                    Label {
                        Text(book.displaySource).lineLimit(2)
                    } icon: {
                        ReaderIcon(
                            ReaderIconRegistry.sourceSwitch,
                            squareSize: CGFloat(ReaderDesignMetrics.onlineReadingMetadata.fontSize)
                        )
                    }
                    .readerTypography(ReaderDesignMetrics.onlineReadingMetadata)
                    .foregroundStyle(theme.secondaryText)
                    if let chapter = book.lastChapter, !chapter.isEmpty {
                        Text(chapter)
                            .readerTypography(ReaderDesignMetrics.onlineReadingMetadata)
                            .foregroundStyle(theme.accent)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var actions: some View {
        VStack(spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
            HStack(spacing: CGFloat(ReaderDesignMetrics.controlInlineSpacing)) {
                button(
                    "开始阅读",
                    icon: ReaderIconRegistry.shelf,
                    prominent: true,
                    id: "m2-detail-read"
                ) {
                    send(.read)
                }
                if state.isShelved {
                    button(
                        "已加入书架",
                        icon: ReaderIconRegistry.checkCircle,
                        id: "m2-detail-add"
                    ) {}
                    .disabled(true)
                } else {
                    button(
                        "加入书架",
                        icon: ReaderIconRegistry.add,
                        id: "m2-detail-add"
                    ) {
                        send(.add)
                    }
                }
            }
            let minimum: CGFloat = typeSize.isAccessibilitySize
                ? 140
                : (state.canRemove ? 106 : 84)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: minimum))],
                spacing: CGFloat(ReaderDesignMetrics.spaceExtraSmall)
            ) {
                button("目录", icon: ReaderIconRegistry.directory, id: "m2-detail-directory") {
                    send(.directory)
                }
                button("换源", icon: ReaderIconRegistry.sourceSwitch, id: "m2-detail-switch") {
                    send(.switchSource)
                }
                button("下载", icon: ReaderIconRegistry.download, id: "m2-detail-downloads") {
                    send(.downloads)
                }
                button("刷新", icon: ReaderIconRegistry.refresh, id: "m2-detail-refresh") {
                    send(.refresh)
                }
                if state.canRemove {
                    button("移出书架", icon: ReaderIconRegistry.delete, id: "m2-detail-remove") {
                        send(.remove)
                    }
                }
            }
        }
        .disabled(state.busy)
    }

    @ViewBuilder
    private var summary: some View {
        if let intro = book.intro, !intro.isEmpty {
            ReaderCard {
                VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceExtraSmall)) {
                    Text("简介")
                        .readerTypography(ReaderDesignMetrics.pageTitle)
                        .accessibilityAddTraits(.isHeader)
                    Text(intro)
                        .readerTypography(ReaderDesignMetrics.onlineDetailSummary)
                        .foregroundStyle(theme.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func button(
        _ title: String,
        icon: ReaderIconMapping,
        prominent: Bool = false,
        id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label {
                Text(title)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                ReaderIcon(
                    icon,
                    squareSize: CGFloat(ReaderDesignMetrics.onlineDetailAction.fontSize)
                )
            }
            .readerTypography(ReaderDesignMetrics.onlineDetailAction)
            .foregroundStyle(prominent ? theme.onAccent : theme.accent)
            .frame(
                maxWidth: .infinity,
                minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
            )
            .padding(.horizontal, CGFloat(ReaderDesignMetrics.spaceExtraSmall))
            .background(prominent ? theme.accentFill : theme.elevated, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}
