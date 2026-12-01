import ReaderDesign
import ReaderHost
import SwiftUI

struct OnlineBookDetailContent: View {
    let book: OnlineBookReference
    var onAdd: () -> Void = {}
    var onRead: () -> Void = {}
    var onSwitch: () -> Void = {}
    var onDownloads: () -> Void = {}
    var onDirectory: () -> Void = {}
    var onRefresh: () -> Void = {}
    var onRemove: (() -> Void)?
    var isShelved = false
    var busy = false
    var network: NetworkAndWebHost? = nil

    var body: some View {
        OnlineBookDetailPage(
            state: uiState,
            send: handle,
            cover: cover
        )
    }

    private var uiState: OnlineBookDetailPageUiState {
        OnlineBookDetailPageUiState(
            book: Self.uiBook(book),
            isShelved: isShelved,
            busy: busy,
            canRemove: onRemove != nil
        )
    }

    private func handle(_ intent: OnlineBookDetailPageIntent) {
        switch intent {
        case .add:
            onAdd()
        case .read:
            onRead()
        case .switchSource:
            onSwitch()
        case .downloads:
            onDownloads()
        case .directory:
            onDirectory()
        case .refresh:
            onRefresh()
        case .remove:
            onRemove?()
        }
    }

    private func cover(
        _ book: ReaderBookUiState,
        width: CGFloat,
        height: CGFloat,
        radius: CGFloat
    ) -> some View {
        OnlineBookCover(
            book: self.book,
            width: width,
            height: height,
            radius: radius,
            network: network
        )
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
