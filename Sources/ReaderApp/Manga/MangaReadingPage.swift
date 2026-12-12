import ReaderDesign
import SwiftUI

struct MangaReadingPageUiState {
    let title: String
    let chapterTitle: String
    let controlsExpanded: Bool
    let page: Int64?
    let totalPages: Int64
    let direction: MangaDirection
    let paper: MangaReadingPaper
    let busy: Bool
    let hasViewport: Bool
    let loadFailed: Bool
    let recovery: MangaReadingRecoveryUiState?
    let hasPreviousChapter: Bool
    let hasNextChapter: Bool
    var foregroundOccupied = false

    var overlay: ReaderOverlayState {
        ReaderOverlayState(
            passiveVisible: recovery != nil,
            foregroundOccupied: foregroundOccupied || controlsExpanded
        )
    }
}

struct MangaReadingRecoveryUiState {
    let title: String
    let message: String
    let actionTitle: String?
    let action: MangaReadingRecoveryAction?
}

enum MangaReadingRecoveryAction: Equatable {
    case reconcileSwitch
    case directory
}

enum MangaReadingPageIntent {
    case back
    case toggleControls
    case directory
    case previousPage
    case nextPage
    case locate
    case switchSource
    case downloads
    case retry
    case recover(MangaReadingRecoveryAction)
    case setDirection(MangaDirection)
    case setPaper(MangaReadingPaper)
    case previousChapter
    case nextChapter
}

struct MangaReadingPage<Viewport: View>: View {
    let state: MangaReadingPageUiState
    let send: (MangaReadingPageIntent) -> Void
    private let viewport: Viewport

    init(
        state: MangaReadingPageUiState,
        send: @escaping (MangaReadingPageIntent) -> Void,
        @ViewBuilder viewport: () -> Viewport
    ) {
        self.state = state
        self.send = send
        self.viewport = viewport()
    }

    var body: some View {
        ReaderPageScaffold("", overlayState: state.overlay) {
            VStack(spacing: 0) {
                MangaReadingToolbar(
                    title: state.title,
                    chapter: state.chapterTitle,
                    controls: state.controlsExpanded,
                    onBack: { send(.back) },
                    onControls: { send(.toggleControls) },
                    onDirectory: { send(.directory) }
                )
                viewportContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                if state.controlsExpanded, let page = state.page {
                    MangaReadingDock(
                        page: page,
                        total: state.totalPages,
                        direction: state.direction,
                        paper: state.paper,
                        onDirection: { send(.setDirection($0)) },
                        onPaper: { send(.setPaper($0)) },
                        onPage: { offset in
                            send(offset < 0 ? .previousPage : .nextPage)
                        },
                        onLocate: { send(.locate) },
                        onSwitch: { send(.switchSource) },
                        onDownload: { send(.downloads) },
                        previousChapter: state.hasPreviousChapter
                            ? { send(.previousChapter) }
                            : nil,
                        nextChapter: state.hasNextChapter
                            ? { send(.nextChapter) }
                            : nil
                    )
                    .disabled(state.busy || state.recovery?.action == .reconcileSwitch)
                    .padding(.vertical, 6)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } boundedOverlay: {
            if let recovery = state.recovery {
                RecoveryNotice(
                    title: recovery.title,
                    message: recovery.message,
                    generation: 0,
                    action: recovery.actionTitle.map {
                        ReaderRecoveryAction(title: $0, generation: 0)
                    },
                    onAction: { _, _ in
                        if let action = recovery.action { send(.recover(action)) }
                    }
                )
                .padding(.horizontal, 12)
            }
        }
        .background(state.paper.colors.background.ignoresSafeArea())
        .readerDesign()
        .environment(\.readerTheme, state.paper.colors)
        .preferredColorScheme(state.paper == .ink ? .dark : .light)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("m3-manga-reader")
    }

    @ViewBuilder
    private var viewportContent: some View {
        if state.hasViewport {
            viewport
        } else {
            PageState(
                state: state.loadFailed
                    ? .failed("暂时无法打开漫画。", actionGeneration: 0)
                    : .loading
            ) { _ in
                send(.retry)
            }
        }
    }
}
