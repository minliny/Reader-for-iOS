import Foundation
import ReaderCoreBridge
import ReaderDesign
import ReaderHost
import SwiftUI

struct DownloadChapterPresentation: Identifiable, Sendable {
    let index: Int64
    let title: String
    let state: M2CacheChapterState
    var navigable: Bool = true

    var id: Int64 { index }
}

struct DownloadBookPresentation: Identifiable, Sendable {
    let book: OnlineBookReference
    let total: Int
    let chapters: [DownloadChapterPresentation]
    var active = false
    var recovering = false

    var id: OnlineBookReference.Identity { book.id }
    var completed: Int { chapters.count { $0.state == .completed } }
    var failed: Int { chapters.count { $0.state == .failed } }
    var unexecuted: Int {
        chapters.count { $0.state == .missing || $0.state == .queued }
    }
    var canStart: Bool {
        !active && !recovering && chapters.contains {
            $0.navigable && [.missing, .cached, .failed, .cancelled].contains($0.state)
        }
    }
    var nextDownloadRange: [Int64]? {
        guard !book.isManga, !active, !recovering else { return nil }
        let eligible = chapters
            .filter { $0.navigable && [.missing, .cached, .failed, .cancelled].contains($0.state) }
            .sorted { $0.index < $1.index }
        let preferred = eligible.filter { $0.state != .failed }
        let candidates = preferred.isEmpty ? eligible : preferred
        guard let first = candidates.first else { return nil }
        var upper = first.index + 1
        for chapter in candidates.dropFirst() {
            guard chapter.index == upper else { break }
            upper += 1
        }
        return [first.index, upper]
    }
}

struct DownloadManagementContent: View {
    let books: [DownloadBookPresentation]
    var storage: M2CacheStorageData? = nil
    var stage: ReaderPageState = .empty("书架暂无在线下载")
    var expandedByDefault = true
    var onStart: (DownloadBookPresentation) -> Void = { _ in }
    var onControl: (
        DownloadBookPresentation,
        DownloadChapterPresentation,
        DownloadChapterControl
    ) -> Void = { _, _, _ in }
    var onStorageCleanup: () -> Void = {}
    var onPrepare: ((OnlineBookReference) -> Void)? = nil
    var onRetry: (Int) -> Void = { _ in }
    var network: NetworkAndWebHost? = nil
    var recovery: DownloadPageRecoveryUiState?
    var toast: String?
    var onRecovery: (Int, Int) -> Void = { _, _ in }
    var foregroundOccupied = false

    var body: some View {
        DownloadManagementPage(
            state: uiState,
            send: handle,
            cover: cover
        )
    }

    private var uiState: DownloadManagementPageUiState {
        DownloadManagementPageUiState(
            books: books.map(Self.uiBook),
            storage: storage.map {
                DownloadStorageUiState(
                    totalBytes: $0.totalBytes,
                    cleanableBytes: $0.cleanableBytes
                )
            },
            stage: stage,
            expandedByDefault: expandedByDefault,
            canPrepare: onPrepare != nil,
            recovery: recovery,
            toast: toast,
            foregroundOccupied: foregroundOccupied
        )
    }

    private func handle(_ intent: DownloadManagementPageIntent) {
        switch intent {
        case .start(let id):
            if let item = presentation(id) { onStart(item) }
        case .control(let id, let chapterIndex, let action):
            guard let item = presentation(id),
                  let chapter = item.chapters.first(where: { $0.index == chapterIndex })
            else { return }
            onControl(item, chapter, action)
        case .cleanup:
            onStorageCleanup()
        case .prepare(let id):
            guard let item = presentation(id) else { return }
            onPrepare?(item.book)
        case .retry(let generation):
            onRetry(generation)
        case .recover(let generation, let action):
            onRecovery(generation, action)
        }
    }

    private func presentation(_ id: ReaderBookUiState.Identity) -> DownloadBookPresentation? {
        books.first {
            $0.book.sourceId == id.sourceId && $0.book.bookId == id.bookId
        }
    }

    @ViewBuilder
    private func cover(
        _ book: ReaderBookUiState,
        width: CGFloat,
        height: CGFloat,
        radius: CGFloat
    ) -> some View {
        if let item = presentation(book.id) {
            OnlineBookCover(
                book: item.book,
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

    private static func uiBook(_ item: DownloadBookPresentation) -> DownloadPageBookUiState {
        DownloadPageBookUiState(
            book: uiBook(item.book),
            total: item.total,
            chapters: item.chapters.map {
                DownloadPageChapterUiState(
                    index: $0.index,
                    title: $0.title,
                    state: uiState($0.state),
                    navigable: $0.navigable
                )
            },
            active: item.active,
            recovering: item.recovering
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

    private static func uiState(_ state: M2CacheChapterState) -> DownloadPageChapterState {
        switch state {
        case .missing: .missing
        case .queued: .queued
        case .paused: .paused
        case .inProgress: .inProgress
        case .cached: .cached
        case .completed: .completed
        case .failed: .failed
        case .cancelled: .cancelled
        }
    }
}
