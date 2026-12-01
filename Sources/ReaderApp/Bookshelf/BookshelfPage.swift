import ReaderDesign
import SwiftUI

struct BookshelfUiState: Sendable, Equatable {
    let books: [ReaderBookUiState]?
    let page: ReaderPageState?
    let recovery: ReaderRecoveryUiState?
    var recoveryAvailable = true
    var initialPresentation: ShelfPresentationMode = .list
    var initiallyShowingMore = false

    var overlay: ReaderOverlayState {
        ReaderOverlayState(passiveVisible: recovery != nil)
    }
}

enum BookshelfUiIntent: Sendable, Equatable {
    case open(ReaderBookUiState.Identity)
    case remove(ReaderBookUiState.Identity)
    case retry
    case retryGeneration(Int)
    case recover(generation: Int, action: Int)
    case selectWide(ReaderBookUiState.Identity)
    case search
    case more
    case importBooks
    case settings
    case downloads
    case sources
}

struct BookshelfPage: View {
    let state: BookshelfUiState
    let send: (BookshelfUiIntent) -> Void

    @Environment(\.readerTheme) private var theme
    @State private var presentation: ShelfPresentationMode = .list
    @State private var showingMore = false

    var body: some View {
        ReaderPageScaffold("", overlayState: overlayState) {
            GeometryReader { geometry in
                let wide = geometry.size.width >= CGFloat(ReaderDesignMetrics.wideBreakpoint)
                VStack(spacing: 0) {
                    shelfHeader
                    shelfBody(width: geometry.size.width, wide: wide)
                }
                .background(theme.background)
                .sheet(isPresented: $showingMore) {
                    BookshelfMoreSheet(
                        onImport: { showingMore = false; send(.importBooks) },
                        onDownloads: { showingMore = false; send(.downloads) },
                        onSettings: { showingMore = false; send(.settings) },
                        onSources: { showingMore = false; send(.sources) }
                    )
                    .presentationDetents([.height(330), .medium])
                    .presentationDragIndicator(.visible)
                }
            }
        } boundedOverlay: {
            if let recovery = state.recovery {
                RecoveryNotice(
                    title: recovery.title,
                    message: recovery.message,
                    generation: recovery.generation,
                    action: recovery.action,
                    availability: state.recoveryAvailable,
                    onAction: { generation, action in
                        send(.recover(generation: generation, action: action))
                    }
                )
                .padding(.horizontal, CGFloat(ReaderDesignMetrics.screenInset))
                .padding(.top, 4)
            }
        }
        .task {
            presentation = state.initialPresentation
            if state.initiallyShowingMore { showingMore = true }
        }
    }

    private var overlayState: ReaderOverlayState {
        ReaderOverlayState(
            passiveVisible: state.recovery != nil,
            foregroundOccupied: showingMore
        )
    }

    private var shelfHeader: some View {
        HStack(alignment: .center, spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
            Text("书架")
                .readerTypography(ReaderDesignMetrics.appTitle, relativeTo: .largeTitle)
                .foregroundStyle(theme.primaryText)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("bookshelf-content")
            Spacer(minLength: 4)
            Button(action: { send(.search) }) {
                ReaderIcon(ReaderIconRegistry.search, squareSize: 22)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("搜索书籍")
            .accessibilityIdentifier("reader-online-search")
            Button {
                showingMore = true
                send(.more)
            } label: {
                ReaderIcon(ReaderIconRegistry.more, squareSize: 22)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("书架操作")
            .accessibilityIdentifier("reader-online-menu")
        }
        .padding(.horizontal, CGFloat(ReaderDesignMetrics.screenInset))
        .padding(.top, 10)
        .padding(.bottom, 2)
    }

    @ViewBuilder
    private func shelfBody(width: CGFloat, wide: Bool) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceMedium)) {
                if let books = state.books, !books.isEmpty {
                    if let current = books.first(where: { $0.hasReadingPosition || $0.readProgress ?? 0 > 0 }) {
                        ShelfContinueCard(entry: current, onOpen: { send(.open(current.id)) })
                    }
                    ShelfSectionHeader(
                        bookCount: books.count,
                        presentation: $presentation,
                        enabled: true,
                        narrow: width < CGFloat(ReaderDesignMetrics.narrowBreakpoint),
                        onFilter: {}
                    )
                    if presentation == .list {
                        shelfList(
                            books,
                            narrow: width < CGFloat(ReaderDesignMetrics.narrowBreakpoint),
                            wide: wide
                        )
                    } else {
                        shelfGrid(books, wide: wide)
                    }
                } else if let page = state.page {
                    switch page {
                    case .empty:
                        ShelfSectionHeader(
                            bookCount: 0,
                            presentation: $presentation,
                            enabled: false,
                            narrow: width < CGFloat(ReaderDesignMetrics.narrowBreakpoint),
                            onFilter: {}
                        )
                        ShelfEmptyCard(
                            onImport: { send(.importBooks) },
                            onSearch: { send(.search) }
                        )
                    case .loading:
                        PageState(state: page) { _ in send(.retry) }
                            .frame(minHeight: 420)
                    case .failed:
                        PageState(state: page, onRetry: { generation in
                            send(.retryGeneration(generation))
                        })
                        .frame(minHeight: 420)
                    }
                } else if let books = state.books, books.isEmpty {
                    ShelfSectionHeader(
                        bookCount: 0,
                        presentation: $presentation,
                        enabled: false,
                        narrow: width < CGFloat(ReaderDesignMetrics.narrowBreakpoint),
                        onFilter: {}
                    )
                    ShelfEmptyCard(
                        onImport: { send(.importBooks) },
                        onSearch: { send(.search) }
                    )
                }
                Color.clear.frame(height: 92)
            }
            .padding(.horizontal, CGFloat(ReaderDesignMetrics.screenInset))
            .padding(.top, CGFloat(ReaderDesignMetrics.spaceSmall))
            .frame(maxWidth: wide ? 980 : .infinity, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .accessibilityIdentifier("shelf-scroll")
    }

    private func shelfList(_ entries: [ReaderBookUiState], narrow: Bool, wide: Bool) -> some View {
        let columns = wide ? [
            GridItem(.flexible(), spacing: CGFloat(ReaderDesignMetrics.spaceSmall)),
            GridItem(.flexible(), spacing: CGFloat(ReaderDesignMetrics.spaceSmall)),
        ] : [
            GridItem(.flexible()),
        ]
        return LazyVGrid(columns: columns, spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
            ForEach(entries) { entry in
                ShelfBookRow(
                    entry: entry,
                    narrow: narrow,
                    selected: false,
                    onOpen: { send(.open(entry.id)) },
                    onRemove: { send(.remove(entry.id)) }
                )
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityIdentifier("shelf-list")
    }

    private func shelfGrid(_ entries: [ReaderBookUiState], wide: Bool) -> some View {
        let count = wide ? 4 : 3
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: CGFloat(ReaderDesignMetrics.spaceSmall)),
            count: count
        )
        return LazyVGrid(columns: columns, spacing: CGFloat(ReaderDesignMetrics.spaceMedium)) {
            ForEach(entries) { entry in
                ShelfBookGridCard(entry: entry, onOpen: { send(.open(entry.id)) })
            }
        }
        .accessibilityIdentifier("shelf-cover-grid")
    }
}

private struct ShelfSectionHeader: View {
    let bookCount: Int
    @Binding var presentation: ShelfPresentationMode
    let enabled: Bool
    let narrow: Bool
    let onFilter: () -> Void
    @Environment(\.readerTheme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var viewModeRail

    var body: some View {
        Group {
            if narrow && typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        titleCount
                        Spacer(minLength: 4)
                    }
                    HStack(spacing: 8) {
                        Spacer(minLength: 0)
                        modeCapsule
                        filterButton
                    }
                }
            } else {
                HStack(spacing: 8) {
                    titleCount
                    Spacer(minLength: 4)
                    modeCapsule
                    filterButton
                }
            }
        }
        .frame(minHeight: 40)
    }

    @ViewBuilder
    private var titleCount: some View {
        Text("我的书架")
            .readerTypography(ReaderDesignMetrics.pageTitle, relativeTo: .headline)
            .foregroundStyle(theme.primaryText)
            .lineLimit(1)
        Text("\(bookCount) 本")
            .readerTypography(ReaderDesignMetrics.rowDetail, relativeTo: .caption)
            .foregroundStyle(theme.secondaryText)
            .monospacedDigit()
            .lineLimit(1)
    }

    private var modeCapsule: some View {
        HStack(spacing: 0) {
            segment("list", icon: ReaderIconRegistry.directory, selected: presentation == .list) {
                presentation = .list
            }
            segment("cover", icon: ReaderIconRegistry.shelf, selected: presentation == .cover) {
                presentation = .cover
            }
        }
        .padding(3)
        .frame(height: CGFloat(ReaderDesignMetrics.minimumActionTarget))
        .background {
            ZStack {
                Capsule()
                    .fill(theme.segmentTrackBevel)
                    .offset(y: 0.75)
                Capsule()
                    .fill(theme.segmentTrack.shadow(
                        .inner(color: theme.segmentTrackTopShadow, radius: 2.2, x: 0, y: 1.5)
                    ))
                Capsule()
                    .strokeBorder(theme.segmentTrackBorder, lineWidth: 0.75)
            }
        }
        .opacity(enabled ? 1 : 0.42)
    }

    private var filterButton: some View {
        Button(action: onFilter) {
            ZStack(alignment: .topTrailing) {
                ReaderIcon(ReaderIconRegistry.filter, squareSize: 20)
                    .frame(
                        width: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                        height: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                    )
                if enabled && bookCount > 0 {
                    Circle().fill(theme.accentFill).frame(width: 6, height: 6)
                }
            }
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.42)
        .disabled(!enabled)
        .accessibilityLabel("筛选书架")
    }

    private func segment(
        _ id: String,
        icon: ReaderIconMapping,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            withAnimation(
                reduceMotion
                    ? .easeInOut(duration: ReaderMotion.overlayDuration(reduceMotion: true))
                    : .spring(response: 0.26, dampingFraction: 0.82)
            ) {
                action()
            }
        } label: {
            ReaderIcon(icon, squareSize: 18)
                .frame(
                    width: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                    height: CGFloat(ReaderDesignMetrics.minimumActionTarget) - 8
                )
                .foregroundStyle(selected ? theme.accent : theme.secondaryText)
                .background {
                    if selected {
                        Capsule()
                            .fill(theme.segmentThumb)
                            .overlay(Capsule().strokeBorder(theme.segmentThumbHighlight, lineWidth: 0.5))
                            .shadow(color: theme.segmentThumbShadow, radius: 2.5, x: 0, y: 1.5)
                            .matchedGeometryEffect(id: "shelf-view-thumb", in: viewModeRail)
                    }
                }
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityIdentifier("shelf-view-\(id)")
    }
}

private struct ShelfContinueCard: View {
    let entry: ReaderBookUiState
    let onOpen: () -> Void
    @Environment(\.readerTheme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ReaderCard {
            Group {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            cover
                            metadata
                        }
                        continueButton.frame(maxWidth: .infinity)
                    }
                } else {
                    HStack(spacing: 12) {
                        cover
                        metadata
                        continueButton
                    }
                }
            }
        }
        .accessibilityIdentifier("shelf-continue-card")
    }

    private var cover: some View {
        BookCover(entry: entry).frame(width: 56, height: 78)
    }

    private var metadata: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("继续阅读")
                .readerTypography(ReaderDesignMetrics.sectionHeading, relativeTo: .caption)
                .foregroundStyle(theme.accent)
            Text(entry.title)
                .readerTypography(ReaderDesignMetrics.shelfTitle, relativeTo: .body)
                .foregroundStyle(theme.primaryText)
                .lineLimit(2)
            Text(entry.author.isEmpty ? "本地书籍" : entry.author)
                .readerTypography(ReaderDesignMetrics.shelfAuthor, relativeTo: .caption)
                .foregroundStyle(theme.secondaryText)
                .lineLimit(1)
            Text(entry.currentChapterTitle ?? "已保存阅读位置")
                .readerTypography(ReaderDesignMetrics.shelfChapter, relativeTo: .caption)
                .foregroundStyle(theme.secondaryText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var continueButton: some View {
        ReaderButton("继续", action: onOpen)
            .frame(minWidth: typeSize.isAccessibilitySize ? 80 : 60)
    }
}

private struct ShelfEmptyCard: View {
    let onImport: () -> Void
    let onSearch: () -> Void
    @Environment(\.readerTheme) private var theme

    var body: some View {
        ReaderCard(padding: 20) {
            VStack(spacing: 12) {
                Image(systemName: "books.vertical.fill")
                    .font(.system(size: 36, weight: .medium))
                    .foregroundStyle(theme.primaryText)
                    .accessibilityHidden(true)
                Text("书架还是空的")
                    .readerTypography(ReaderDesignMetrics.pageTitle, relativeTo: .headline)
                    .foregroundStyle(theme.primaryText)
                Text("导入本地书籍或通过搜索加入书架。")
                    .readerTypography(ReaderDesignMetrics.rowDetail, relativeTo: .body)
                    .foregroundStyle(theme.secondaryText)
                    .multilineTextAlignment(.center)
                ReaderButton("导入本地书籍", fillsWidth: true, action: onImport)
                    .accessibilityIdentifier("shelf-empty-import")
                ReaderButton("搜索书籍", kind: .quiet, fillsWidth: true, action: onSearch)
                    .accessibilityIdentifier("shelf-empty-search")
            }
        }
        .frame(maxWidth: 352)
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }
}

private struct BookshelfMoreSheet: View {
    let onImport: () -> Void
    let onDownloads: () -> Void
    let onSettings: () -> Void
    let onSources: () -> Void
    @Environment(\.readerTheme) private var theme

    var body: some View {
        ReaderSheetShell(title: "书架操作") {
            VStack(alignment: .leading, spacing: 0) {
                action("批量管理", icon: "checklist", enabled: false) {}
                action("本地导入", icon: "doc.badge.plus", enabled: true, onImport)
                action("检查更新", icon: "arrow.clockwise", enabled: false) {}
                action("下载管理", icon: "arrow.down.circle", enabled: true, onDownloads)
                action("书源管理", icon: "books.vertical", enabled: true, onSources)
                    .accessibilityIdentifier("reader-open-sources")
                action("书架设置", icon: "slider.horizontal.3", enabled: true, onSettings)
                action("书架数据管理", icon: "externaldrive", enabled: false) {}
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.background)
    }

    private func action(
        _ title: String,
        icon: String,
        enabled: Bool,
        _ handler: @escaping () -> Void
    ) -> some View {
        Button(action: handler) {
            Label(enabled ? title : "\(title)（暂未开放）", systemImage: icon)
                .readerTypography(ReaderDesignMetrics.rowLabel)
                .foregroundStyle(enabled ? theme.primaryText : theme.mutedText)
                .frame(
                    maxWidth: .infinity,
                    minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                    alignment: .leading
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}
