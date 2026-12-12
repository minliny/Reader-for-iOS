import ReaderDesign
import SwiftUI

struct ReadingPageUiState {
    let title: String
    let subtitle: String
    let chapterTitle: String?
    let chapterNumber: Int?
    let chapterCount: Int?
    let preferences: ReadingPreferences
    let controls: ReadingControls
    let speechAvailable: Bool
    let sourceEnabled: Bool
    let hasChapter: Bool
    let onlineToolsSourceName: String?
    let page: ReaderPageState?
    let toast: String?
    let recovery: ReadingRecoveryUiState?
    let unavailable: ReadingUnavailableUiState?
    var foregroundOccupied = false

    var overlay: ReaderOverlayState {
        ReaderOverlayState(
            passiveVisible: recovery != nil,
            foregroundOccupied: foregroundOccupied || controls != .hidden
        )
    }
}

struct ReadingRecoveryUiState {
    let title: String
    let message: String
    let generation: Int
    let action: ReaderRecoveryAction?
    let available: Bool
}

struct ReadingUnavailableUiState {
    let index: Int64
    let title: String
}

enum ReadingPageIntent {
    case back
    case source
    case more
    case control(ReadingControlAction)
    case retry(actionGeneration: Int)
    case recover(generation: Int, action: Int)
    case retryUnavailableChapter
    case retainCurrentChapter
}

struct ReadingPage<Content: View, ReadingOverlay: View>: View {
    let state: ReadingPageUiState
    let send: (ReadingPageIntent) -> Void
    private let content: Content
    private let readingOverlay: ReadingOverlay

    init(
        state: ReadingPageUiState,
        send: @escaping (ReadingPageIntent) -> Void,
        @ViewBuilder content: () -> Content,
        @ViewBuilder readingOverlay: () -> ReadingOverlay
    ) {
        self.state = state
        self.send = send
        self.content = content()
        self.readingOverlay = readingOverlay()
    }

    var body: some View {
        ReaderPageScaffold("", overlayState: state.overlay) {
            ReadingPresentation(
                title: state.title,
                subtitle: state.subtitle,
                chapterTitle: state.chapterTitle,
                chapterNumber: state.chapterNumber,
                chapterCount: state.chapterCount,
                preferences: state.preferences,
                controls: state.controls,
                onAction: { send(.control($0)) },
                speechAvailable: state.speechAvailable,
                sourceEnabled: state.sourceEnabled,
                moreAccessibilityIdentifier: state.onlineToolsSourceName == nil
                    ? "reader-more"
                    : "m2-reader-tools",
                moreAccessibilityValue: state.onlineToolsSourceName ?? "",
                onBack: { send(.back) },
                onSource: { send(.source) },
                onControls: {
                    send(.control(state.controls == .hidden ? .quick : .dismiss))
                },
                onMore: { send(.more) }
            ) {
                pageContent
            }
        } boundedOverlay: {
            if let recovery = state.recovery {
                RecoveryNotice(
                    title: recovery.title,
                    message: recovery.message,
                    generation: recovery.generation,
                    action: recovery.action,
                    availability: recovery.available && state.controls == .hidden,
                    onAction: { generation, action in
                        send(.recover(generation: generation, action: action))
                    }
                )
                .padding(.horizontal, CGFloat(ReaderDesignMetrics.screenInset))
                .padding(.top, 32)
            }
        }
        .safeAreaInset(edge: .bottom, alignment: .trailing, spacing: 0) {
            readingOverlay
        }
        .overlay(alignment: .bottom) {
            if let toast = state.toast {
                TransientToast(message: toast).padding(16)
            }
        }
    }

    @ViewBuilder
    private var pageContent: some View {
        if let unavailable = state.unavailable {
            unavailableContent(unavailable)
        } else if state.hasChapter {
            content
        } else {
            PageState(state: state.page ?? .loading) { generation in
                send(.retry(actionGeneration: generation))
            }
        }
    }

    private func unavailableContent(_ unavailable: ReadingUnavailableUiState) -> some View {
        VStack {
            PageState(
                state: .failed(
                    "《\(unavailable.title)》尚未缓存，暂时无法读取。",
                    actionGeneration: 0
                )
            ) { _ in
                send(.retryUnavailableChapter)
            }
            ReaderButton("返回当前章节", kind: .quiet) {
                send(.retainCurrentChapter)
            }
            .accessibilityIdentifier("m2-reader-retain-current")
            .padding(CGFloat(ReaderDesignMetrics.spaceMedium))
            .padding(.bottom, CGFloat(ReaderDesignMetrics.floatingBottomBarClearance))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("m2-reader-uncached")
    }
}

extension ReadingPage where ReadingOverlay == EmptyView {
    init(
        state: ReadingPageUiState,
        send: @escaping (ReadingPageIntent) -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.init(state: state, send: send, content: content, readingOverlay: { EmptyView() })
    }
}
