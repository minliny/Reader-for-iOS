import ReaderCoreBridge
import ReaderDesign
import SwiftUI

struct BookDetailContent: View {
    let book: BookshelfEntryData
    let chapters: [BookTocEntryData]
    let onRead: () -> Void
    let onDirectory: () -> Void
    let onRemove: () -> Void
    var onShelfAction: () -> Void = {}
    var onSelectChapter: ((Int64) -> Void)? = nil

    var body: some View {
        BookDetailPage(state: uiState, send: handle)
    }

    private var uiState: BookDetailPageUiState {
        BookDetailPageUiState(
            book: BookshelfContent.uiBook(book),
            chapters: chapters.map {
                ReaderChapterUiState(
                    index: $0.index,
                    title: $0.title,
                    displayTitle: $0.displayTitle,
                    level: $0.level
                )
            }
        )
    }

    private func handle(_ intent: BookDetailPageIntent) {
        switch intent {
        case .read:
            onRead()
        case .readChapter(let index):
            if let onSelectChapter {
                onSelectChapter(index)
            } else {
                onRead()
            }
        case .directory:
            onDirectory()
        case .shelfAction:
            onShelfAction()
        }
    }
}
