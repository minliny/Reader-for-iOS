import ReaderDesign
import SwiftUI

struct GlobalSearchPageUiState: Sendable, Equatable {
    let history: [String]
    let rows: [ReaderBookUiState]
    var busy = false
    var stopped = false
    var hasSearched = true
    var failed = false
    var toast: String?

    var overlay: ReaderOverlayState {
        ReaderOverlayState(passiveVisible: toast != nil)
    }
}

enum GlobalSearchPageIntent: Sendable, Equatable {
    case search(String)
    case stop
    case retry
    case open(ReaderBookUiState.Identity)
}

struct GlobalSearchPage<Cover: View>: View {
    let state: GlobalSearchPageUiState
    let send: (GlobalSearchPageIntent) -> Void
    private let cover: (ReaderBookUiState, CGFloat, CGFloat, CGFloat) -> Cover
    @Environment(\.readerTheme) private var theme
    @State private var query: String

    init(
        state: GlobalSearchPageUiState,
        initialQuery: String,
        send: @escaping (GlobalSearchPageIntent) -> Void,
        @ViewBuilder cover: @escaping (ReaderBookUiState, CGFloat, CGFloat, CGFloat) -> Cover
    ) {
        self.state = state
        _query = State(initialValue: initialQuery)
        self.send = send
        self.cover = cover
    }

    var body: some View {
        ReaderPageScaffold("", overlayState: state.overlay) {
            VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceMedium)) {
                searchBar
                    .padding(.horizontal, CGFloat(ReaderDesignMetrics.searchResultOuterInset))
                if state.busy || state.stopped || state.hasSearched {
                    status
                        .padding(.horizontal, CGFloat(ReaderDesignMetrics.searchResultOuterInset))
                }
                if state.rows.isEmpty {
                    if state.busy && !state.stopped {
                        PageState(state: .loading)
                    } else if !state.hasSearched && !state.stopped && !state.failed && !state.history.isEmpty {
                        historyList
                    } else {
                        PageState(state: emptyState) { _ in send(.retry) }
                    }
                } else {
                    results
                }
            }
            .padding(.top, CGFloat(ReaderDesignMetrics.spaceSmall))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(theme.background)
        } boundedOverlay: {
            if let toast = state.toast {
                TransientToast(message: toast)
                    .padding(CGFloat(ReaderDesignMetrics.spaceMedium))
            }
        }
    }

    private var emptyState: ReaderPageState {
        if state.failed { return .failed("暂时无法搜索在线书籍。", actionGeneration: 0) }
        if state.stopped { return .empty("停止前暂无可展示的结果") }
        return .empty(state.hasSearched ? "没有找到相关在线书籍" : "输入书名或作者搜索在线书籍")
    }

    private var searchBar: some View {
        HStack(spacing: CGFloat(ReaderDesignMetrics.controlInlineSpacing)) {
            ReaderSearchField(
                text: $query,
                prompt: "书名或作者",
                onSubmit: submit,
                accessibilityIdentifier: "m2-search-field"
            )
            ReaderButton("搜索", action: submit)
                .disabled(
                    state.busy ||
                    query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                )
                .accessibilityIdentifier("m2-search-submit")
        }
    }

    private var status: some View {
        HStack {
            Text(
                state.stopped
                    ? (state.busy ? "已停止展示，正在核对原请求" : "搜索已停止")
                    : (state.busy ? "正在搜索在线书籍" : "搜索结果 · \(state.rows.count)")
            )
            .readerTypography(ReaderDesignMetrics.sectionHeading)
            .foregroundStyle(theme.secondaryText)
            Spacer()
            if state.busy && !state.stopped {
                ReaderButton("停止展示", kind: .quiet) {
                    send(.stop)
                }
                .accessibilityIdentifier("m2-search-stop")
            } else if state.hasSearched || state.stopped {
                ReaderButton("重新搜索", kind: .quiet) { send(.retry) }
                .disabled(state.busy)
                .accessibilityIdentifier("m2-search-retry")
            }
        }
        .readerTypography(ReaderDesignMetrics.searchFieldText)
        .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
    }

    private var historyList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)) {
                Label {
                    Text("搜索历史")
                } icon: {
                    ReaderIcon(ReaderIconRegistry.history)
                }
                .readerTypography(ReaderDesignMetrics.sectionHeading)
                .foregroundStyle(theme.secondaryText)
                ForEach(state.history, id: \.self) { keyword in
                    Button {
                        query = keyword
                        send(.search(keyword))
                    } label: {
                        HStack {
                            Text(keyword)
                                .readerTypography(ReaderDesignMetrics.rowLabel)
                            Spacer()
                            ReaderIcon(ReaderIconRegistry.search)
                                .foregroundStyle(theme.mutedText)
                        }
                        .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Divider()
                }
            }
            .padding(.horizontal, CGFloat(ReaderDesignMetrics.searchResultOuterInset))
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var results: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= CGFloat(ReaderDesignMetrics.wideBreakpoint)
            ScrollView {
                LazyVGrid(
                    columns: .init(repeating: GridItem(.flexible()), count: wide ? 2 : 1),
                    spacing: CGFloat(ReaderDesignMetrics.spaceSmall)
                ) {
                    ForEach(Array(state.rows.enumerated()), id: \.element.id) { index, book in
                        Button {
                            send(.open(book.id))
                        } label: {
                            result(book, wide: wide)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("m2-search-result-\(index)")
                    }
                }
                .padding(.horizontal, CGFloat(ReaderDesignMetrics.searchResultOuterInset))
                .padding(.bottom, CGFloat(ReaderDesignMetrics.spaceMedium))
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func result(_ book: ReaderBookUiState, wide: Bool) -> some View {
        let width = CGFloat(
            wide
                ? ReaderDesignMetrics.searchResultCoverExpandedMaxWidth
                : ReaderDesignMetrics.searchResultCoverCompactMaxWidth
        )
        return ReaderCard {
            HStack(alignment: .top, spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
                cover(
                    book,
                    width,
                    width * ReaderDesignMetrics.searchResultCoverAspect,
                    CGFloat(ReaderDesignMetrics.badgeRadius)
                )
                VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)) {
                    Text(book.title)
                        .readerTypography(ReaderDesignMetrics.onlineBookResultTitle)
                        .foregroundStyle(theme.primaryText)
                        .lineLimit(2)
                    Text(
                        [book.author, book.displaySource]
                            .filter { !$0.isEmpty }
                            .joined(separator: " · ")
                    )
                    .readerTypography(ReaderDesignMetrics.searchResultAuthor)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
                    if let lastChapter = book.lastChapter, !lastChapter.isEmpty {
                        Text(lastChapter)
                            .readerTypography(ReaderDesignMetrics.searchResultChapter)
                            .foregroundStyle(theme.accent)
                            .lineLimit(1)
                    }
                    if let intro = book.intro, !intro.isEmpty {
                        Text(intro)
                            .readerTypography(ReaderDesignMetrics.searchResultIntro)
                            .foregroundStyle(theme.secondaryText)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ReaderIcon(ReaderIconRegistry.drillIn)
                    .foregroundStyle(theme.mutedText)
                    .padding(.top, CGFloat(ReaderDesignMetrics.spaceExtraSmall))
            }
        }
        .multilineTextAlignment(.leading)
        .contentShape(Rectangle())
    }

    private func submit() {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return }
        send(.search(keyword))
    }
}
