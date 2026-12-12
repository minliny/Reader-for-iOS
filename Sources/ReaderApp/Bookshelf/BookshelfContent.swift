import ReaderCoreBridge
import ReaderDesign
import SwiftUI

enum ShelfPresentationMode: String, Sendable, Equatable {
    case list
    case cover
}

struct BookshelfContent: View {
    let books: [BookshelfEntryData]?
    let state: ReaderPageState?
    let recovery: ShelfRecovery?
    let onOpen: (BookshelfEntryData) -> Void
    let onRemove: (BookshelfEntryData) -> Void
    let onRetry: () -> Void
    var onRetryGeneration: ((Int) -> Void)? = nil
    var onRecovery: (Int, Int) -> Void = { _, _ in }
    var onSelectWide: ((BookshelfEntryData) -> Void)? = nil
    var recoveryAvailable = true
    var onSearch: () -> Void = {}
    var onMore: () -> Void = {}
    var onImport: () -> Void = {}
    var onSettings: () -> Void = {}
    var onDownloads: () -> Void = {}
    var onSources: () -> Void = {}
    var initialPresentation: ShelfPresentationMode = .list
    var initiallyShowingMore = false

    var body: some View {
        BookshelfPage(state: uiState, send: handle)
    }

    private var uiState: BookshelfUiState {
        BookshelfUiState(
            books: books?.map(Self.uiBook),
            page: state,
            recovery: recovery.map {
                ReaderRecoveryUiState(
                    title: $0.title,
                    message: $0.message,
                    generation: $0.generation,
                    action: $0.action
                )
            },
            recoveryAvailable: recoveryAvailable,
            initialPresentation: initialPresentation,
            initiallyShowingMore: initiallyShowingMore
        )
    }

    private func handle(_ intent: BookshelfUiIntent) {
        switch intent {
        case .open(let id):
            entry(id).map(onOpen)
        case .remove(let id):
            entry(id).map(onRemove)
        case .retry:
            onRetry()
        case .retryGeneration(let generation):
            if let onRetryGeneration {
                onRetryGeneration(generation)
            } else {
                onRetry()
            }
        case .recover(let generation, let action):
            onRecovery(generation, action)
        case .selectWide(let id):
            entry(id).map { onSelectWide?($0) }
        case .search:
            onSearch()
        case .more:
            onMore()
        case .importBooks:
            onImport()
        case .settings:
            onSettings()
        case .downloads:
            onDownloads()
        case .sources:
            onSources()
        }
    }

    private func entry(_ id: ReaderBookUiState.Identity) -> BookshelfEntryData? {
        books?.first { $0.sourceId == id.sourceId && $0.bookId == id.bookId }
    }

    static func uiBook(_ entry: BookshelfEntryData) -> ReaderBookUiState {
        ReaderBookUiState(
            sourceId: entry.sourceId,
            bookId: entry.bookId,
            title: entry.title,
            author: entry.author,
            coverURL: entry.coverUrl,
            intro: entry.intro,
            kind: entry.kind,
            lastChapter: entry.lastChapter,
            sourceName: entry.sourceName,
            group: entry.group,
            currentChapterTitle: entry.currentChapterTitle,
            currentChapterIndex: entry.currentChapterIndex,
            chapterCount: entry.chapterCount,
            readProgress: entry.readProgress,
            contentKind: entry.contentKind.map {
                ReaderBookContentKind(rawValue: $0.rawValue) ?? .text
            },
            hasReadingPosition: entry.readingPosition != nil
        )
    }
}
