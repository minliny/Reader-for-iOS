import ReaderDesign
import SwiftUI

struct MangaDownloadLibraryPageUiState: Sendable, Equatable {
    let books: [ReaderBookUiState]
    let page: ReaderPageState
}

enum MangaDownloadLibraryPageIntent: Sendable, Equatable {
    case retry(Int)
    case refresh
}

struct MangaDownloadLibraryPage<Destination: View>: View {
    let state: MangaDownloadLibraryPageUiState
    let send: (MangaDownloadLibraryPageIntent) -> Void
    private let destination: (ReaderBookUiState.Identity) -> Destination
    @Environment(\.readerTheme) private var theme

    init(
        state: MangaDownloadLibraryPageUiState,
        send: @escaping (MangaDownloadLibraryPageIntent) -> Void,
        @ViewBuilder destination: @escaping (ReaderBookUiState.Identity) -> Destination
    ) {
        self.state = state
        self.send = send
        self.destination = destination
    }

    var body: some View {
        ReaderPageScaffold("") {
            Group {
                if state.books.isEmpty {
                    PageState(state: state.page) { send(.retry($0)) }
                } else {
                    List(state.books) { book in
                        NavigationLink {
                            destination(book.id)
                        } label: {
                            ReaderBookRow(title: book.title, author: book.displaySource) {
                                ReaderNoCover(title: book.title)
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .background(theme.background)
        }
        .refreshable {
            send(.refresh)
        }
    }
}
