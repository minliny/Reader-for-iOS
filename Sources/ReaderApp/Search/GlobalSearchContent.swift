import ReaderDesign
import ReaderHost
import SwiftUI

struct GlobalSearchContent: View {
    @Binding var query: String
    let history: [String]
    let rows: [OnlineBookReference]
    var busy = false
    var stopped = false
    var hasSearched = true
    var failed = false
    var onSearch: (String) -> Void = { _ in }
    var onStop: () -> Void = {}
    var onRetry: () -> Void = {}
    var onOpen: (OnlineBookReference) -> Void = { _ in }
    var network: NetworkAndWebHost? = nil
    var toast: String?

    var body: some View {
        GlobalSearchPage(
            state: uiState,
            initialQuery: query,
            send: handle,
            cover: cover
        )
    }

    private var uiState: GlobalSearchPageUiState {
        GlobalSearchPageUiState(
            history: history,
            rows: rows.map(Self.uiBook),
            busy: busy,
            stopped: stopped,
            hasSearched: hasSearched,
            failed: failed,
            toast: toast
        )
    }

    private func handle(_ intent: GlobalSearchPageIntent) {
        switch intent {
        case .search(let keyword):
            query = keyword
            onSearch(keyword)
        case .stop:
            onStop()
        case .retry:
            onRetry()
        case .open(let id):
            if let book = rows.first(where: {
                $0.sourceId == id.sourceId && $0.bookId == id.bookId
            }) {
                onOpen(book)
            }
        }
    }

    @ViewBuilder
    private func cover(
        _ book: ReaderBookUiState,
        width: CGFloat,
        height: CGFloat,
        radius: CGFloat
    ) -> some View {
        if let reference = rows.first(where: {
            $0.sourceId == book.sourceId && $0.bookId == book.bookId
        }) {
            OnlineBookCover(
                book: reference,
                width: width,
                height: height,
                radius: radius,
                network: network
            )
        } else {
            ReaderNoCover(title: book.title)
                .frame(width: width, height: height)
                .clipShape(.rect(cornerRadius: radius))
        }
    }

    private static func uiBook(_ book: OnlineBookReference) -> ReaderBookUiState {
        ReaderBookUiState(
            sourceId: book.sourceId,
            bookId: book.bookId,
            title: book.title,
            author: book.author ?? "",
            coverURL: book.coverURL,
            intro: book.intro,
            kind: book.kind,
            lastChapter: book.lastChapter,
            sourceName: book.sourceName,
            group: nil,
            currentChapterTitle: nil,
            currentChapterIndex: nil,
            chapterCount: nil,
            readProgress: nil,
            contentKind: book.isManga ? .manga : .text,
            hasReadingPosition: false
        )
    }
}
