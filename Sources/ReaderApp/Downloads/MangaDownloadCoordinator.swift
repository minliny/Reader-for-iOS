import Foundation
import ReaderCoreBridge
import ReaderHost

@MainActor
final class MangaDownloadCoordinator {
    private struct Scope: Hashable {
        let book: OnlineBookReference.Identity
        let index: Int64
    }

    private let runtime: CoreRuntimeActor
    private let network: NetworkAndWebHost?
    private let recoveryJournal: M3MangaDownloadRecoveryJournal
    private var tasks: [Scope: Task<Void, any Error>] = [:]
    private var controls = Set<Scope>()

    init(runtime: CoreRuntimeActor, network: NetworkAndWebHost?,
         recoveryJournal: M3MangaDownloadRecoveryJournal = .init()) {
        self.runtime = runtime
        self.network = network
        self.recoveryJournal = recoveryJournal
    }

    func status(_ book: OnlineBookReference) async throws -> M3CacheBookStatusData {
        let result = try await runtime.request(ReaderM3.cacheBookStatus, .init(
            sourceId: book.sourceId, bookId: book.bookId, includeGlobalStats: false, includeChapterStates: true
        )).value
        guard result.sourceId == book.sourceId, result.bookId == book.bookId else {
            throw CoreBridgeFailure.endpointMismatch
        }
        return result
    }

    func prepareDirectory(_ book: OnlineBookReference) async throws {
        let reading = OnlineReadingCoordinator(runtime: runtime)
        let detail = try await reading.detail(book.detailParams)
        guard detail.contentKind == .manga else { throw CoreBridgeFailure.endpointMismatch }
        _ = try await reading.refreshDirectory(.init(sourceId: book.sourceId, bookId: book.bookId,
                                                     tocUrl: detail.tocUrl, variables: detail.variables))
    }

    func isWorking(_ book: OnlineBookReference, index: Int64) -> Bool {
        tasks[.init(book: book.id, index: index)] != nil
    }

    func pendingRecovery(_ book: OnlineBookReference) throws -> [Int64] {
        try recoveryJournal.entries(for: book).map(\.chapterIndex)
    }

    /// The app session owns the physical operation when its panel disappears.
    func start(_ book: OnlineBookReference, index: Int64) throws -> Task<Void, any Error> {
        guard let network, book.isManga else { throw CoreBridgeFailure.endpointMismatch }
        let scope = Scope(book: book.id, index: index)
        guard tasks[scope] == nil else { throw DownloadCoordinator.Failure.operationInFlight }
        let pending = try recoveryJournal.entry(for: book, chapterIndex: index)
        if let pending {
            if pending.recoveryIntent != .materialize {
                let task = Task { [self] in
                    defer { tasks.removeValue(forKey: scope) }
                    try await recoverControl(pending, book: book, network: network)
                }
                tasks[scope] = task
                return task
            }
        }
        let entry = pending ?? M3MangaDownloadRecoveryEntry(
            sourceId: book.sourceId, bookId: book.bookId, chapterIndex: index,
            startedAt: Int64(Date().timeIntervalSince1970 * 1_000)
        )
        try recoveryJournal.remember(entry)
        let task = Task { [self] in
            defer { tasks.removeValue(forKey: scope) }
            try await materialize(book, index: index, network: network)
            try? recoveryJournal.forget(entry)
        }
        tasks[scope] = task
        return task
    }

    func control(_ action: MangaReadingCoordinator.DownloadAction, book: OnlineBookReference, index: Int64) async throws {
        let scope = Scope(book: book.id, index: index)
        guard controls.insert(scope).inserted else { throw DownloadCoordinator.Failure.operationInFlight }
        defer { controls.remove(scope) }
        let prior = tasks[scope]
        let intent: M3MangaDownloadRecoveryIntent
        switch action {
        case .pause:
            intent = .pause
        case .cancel:
            intent = .cancel
        case .resume:
            intent = .resume
        }
        // The durable intent precedes the RPC. A failed request or process
        // death leaves enough information for the next owner to reconcile.
        let entry = try recoveryJournal.markControl(
            book: book, chapterIndex: index, intent: intent
        )
        let receipt = try await runtime.request(action.rpc, .init(
            sourceId: book.sourceId, bookId: book.bookId, chapterIndex: index
        )).value
        guard receipt.sourceId == book.sourceId, receipt.bookId == book.bookId,
              receipt.chapterIndex == index else { throw CoreBridgeFailure.endpointMismatch }
        switch (action, receipt.status) {
        case (.pause, .paused), (.cancel, .cancelled):
             prior?.cancel()
             _ = await prior?.result
             try recoveryJournal.forget(entry)
        case (.pause, .completed), (.pause, .cancelled), (.pause, .failed),
             (.cancel, .completed), (.cancel, .failed):
             prior?.cancel()
             _ = await prior?.result
             try recoveryJournal.forget(entry)
        case (.resume, .pending):
             _ = await prior?.result
             _ = try recoveryJournal.replaceWithMaterialize(entry)
             _ = try start(book, index: index)
        case (.resume, .completed), (.resume, .cancelled), (.resume, .failed):
             _ = await prior?.result
             try recoveryJournal.forget(entry)
        default:
             throw CoreBridgeFailure.endpointMismatch
        }
    }

    private func materialize(_ book: OnlineBookReference, index: Int64, network: NetworkAndWebHost) async throws {
        try await recoverInterruptedTask(book, index: index)
        let chapter = try await runtime.request(ReaderM3.mangaChapterGet, .init(
            sourceId: book.sourceId, bookId: book.bookId, chapterIndex: index
        )).value
        let queue = try await runtime.request(ReaderM3.cacheBookPrefetch, .init(
            sourceId: book.sourceId, bookId: book.bookId, chapterRange: [index, index + 1], contentKind: .manga
        )).value
        guard queue.sourceId == book.sourceId, queue.bookId == book.bookId else {
            throw CoreBridgeFailure.endpointMismatch
        }
        if let grant = queue.materializations.first(where: { $0.chapterIndex == index }) {
            guard let manga = grant.manga, manga.manifest.manifestVersion == chapter.manifest.manifestVersion else {
                throw CoreBridgeFailure.endpointMismatch
            }
            try await download(manga, grant: grant, network: network)
        } else if !queue.skippedCachedIndexes.contains(index) {
            throw DownloadCoordinator.Failure.operationInFlight
        }
    }

    /// Core can leave an interrupted manga row in progress, or reconcile it to
    /// pending while opening storage. A fresh prefetch cannot recover either
    /// state without risking a duplicate attempt. Refund the unfinished claim
    /// before claiming again under this foreground task.
    private func recoverInterruptedTask(_ book: OnlineBookReference, index: Int64) async throws {
        let status = try await status(book)
        guard let current = status.chapters.first(where: { $0.chapterIndex == index }),
              current.state == .inProgress || current.state == .paused
                || (current.state == .queued && current.attempts > 0) else { return }
        let scope = Scope(book: book.id, index: index)
        guard controls.insert(scope).inserted else { throw DownloadCoordinator.Failure.operationInFlight }
        defer { controls.remove(scope) }
        switch current.state {
        case .inProgress:
            let paused = try await taskControl(.pause, book: book, index: index)
            switch paused.status {
            case .paused:
                break
            case .completed, .cancelled:
                return
            case .pending, .inProgress, .failed:
                throw CoreBridgeFailure.endpointMismatch
            }
        case .paused:
            break
        case .queued:
            // Core startup reconciles an orphan in-progress row to pending
            // before this process can pause it. Cancellation plus prefetch is
            // the one admitted path that re-creates the row with a refunded
            // attempt budget; fetched page resources remain reusable.
            let cancelled = try await taskControl(.cancel, book: book, index: index)
            switch cancelled.status {
            case .cancelled, .completed:
                return
            case .pending, .paused, .inProgress, .failed:
                throw CoreBridgeFailure.endpointMismatch
            }
        default:
            return
        }
        let resumed = try await taskControl(.resume, book: book, index: index)
        guard resumed.status == .pending || resumed.status == .failed else {
            if resumed.status == .completed || resumed.status == .cancelled { return }
            throw CoreBridgeFailure.endpointMismatch
        }
    }

    private func recoverControl(
        _ entry: M3MangaDownloadRecoveryEntry, book: OnlineBookReference,
        network: NetworkAndWebHost
    ) async throws {
        guard let current = try await status(book).chapters.first(where: {
            $0.chapterIndex == entry.chapterIndex
        }) else {
            try recoveryJournal.forget(entry)
            return
        }
        switch entry.recoveryIntent {
        case .materialize:
            try await materialize(book, index: entry.chapterIndex, network: network)
            try? recoveryJournal.forget(entry)
        case .pause:
            switch current.state {
            case .paused, .completed, .cancelled, .failed, .cached, .missing:
                try recoveryJournal.forget(entry)
            case .queued, .inProgress:
                let receipt = try await taskControl(.pause, book: book, index: entry.chapterIndex)
                switch receipt.status {
                case .paused, .completed, .cancelled, .failed:
                    break
                case .pending, .inProgress:
                    throw CoreBridgeFailure.endpointMismatch
                }
                try recoveryJournal.forget(entry)
            }
        case .cancel:
            switch current.state {
            case .cancelled, .completed, .failed, .cached, .missing:
                try recoveryJournal.forget(entry)
            case .paused, .queued, .inProgress:
                let receipt = try await taskControl(.cancel, book: book, index: entry.chapterIndex)
                switch receipt.status {
                case .cancelled, .completed, .failed:
                    break
                case .pending, .paused, .inProgress:
                    throw CoreBridgeFailure.endpointMismatch
                }
                try recoveryJournal.forget(entry)
            }
        case .resume:
            switch current.state {
            case .queued, .inProgress:
                try await materializeAfterResume(entry, book: book, network: network)
            case .paused:
                let receipt = try await taskControl(.resume, book: book, index: entry.chapterIndex)
                guard receipt.status == .pending else {
                    throw CoreBridgeFailure.endpointMismatch
                }
                try await materializeAfterResume(entry, book: book, network: network)
            case .missing:
                try await materializeAfterResume(entry, book: book, network: network)
            case .completed, .cancelled, .failed, .cached:
                try recoveryJournal.forget(entry)
            }
        }
    }

    private func materializeAfterResume(
        _ entry: M3MangaDownloadRecoveryEntry, book: OnlineBookReference,
        network: NetworkAndWebHost
    ) async throws {
        let materializeEntry = try recoveryJournal.replaceWithMaterialize(entry)
        try await materialize(book, index: entry.chapterIndex, network: network)
        try? recoveryJournal.forget(materializeEntry)
    }

    private func taskControl(_ action: MangaReadingCoordinator.DownloadAction,
                             book: OnlineBookReference, index: Int64) async throws
    -> M3CacheDownloadTaskResult {
        let receipt = try await runtime.request(action.rpc, .init(
            sourceId: book.sourceId, bookId: book.bookId, chapterIndex: index
        )).value
        guard receipt.sourceId == book.sourceId, receipt.bookId == book.bookId,
              receipt.chapterIndex == index else { throw CoreBridgeFailure.endpointMismatch }
        return receipt
    }

    private func download(_ value: M3MangaChapterData, grant: M3CacheChapterMaterializationData,
                          network: NetworkAndWebHost) async throws {
        let manifest = value.manifest
        let chapter = manifest.chapter
        let portable = M3MangaWindowManifest(chapter: chapter, sourceRuleVersion: manifest.sourceRuleVersion,
            manifestVersion: manifest.manifestVersion, decodeRevision: manifest.decodeRevision, pages: manifest.pages)
        let assets = MangaPageAssets(runtime: runtime, transfers: network.mangaTransfers, retained: network.mangaCompressedCache)
        var outcome = M3CacheChapterMaterializationReportParamsOutcome.completed
        var failure: (any Error)?
        do {
            for page in portable.pages {
                try Task.checkCancellation()
                let decoded = try await assets.decode(page, manifest: portable, preferredWidth: 384)
                try await network.mangaCompressedCache.store(file: decoded.file, inspection: decoded.inspection,
                    chapter: chapter, manifest: manifest.manifestVersion, resource: page.resourceRef)
            }
        } catch {
            outcome = .failed
            failure = error
        }
        await assets.reset()
        // Pause/cancel already published the queue state. Its stale token must
        // not authorize a success/failure after the panel has released us.
        try Task.checkCancellation()
        let result = try await runtime.request(ReaderM3.cacheChapterMaterializationReport, .init(
            sourceId: chapter.sourceId, bookId: chapter.bookId, chapterIndex: grant.chapterIndex,
            token: grant.token, outcome: outcome, errorCode: failure == nil ? nil : "MANGA_OFFLINE_IMAGE_UNAVAILABLE",
            manga: .init(chapter: chapter, manifestVersion: manifest.manifestVersion,
                         resourceRefs: failure == nil ? portable.pages.map(\.resourceRef) : [])
        )).value
        guard result.state.rawValue == outcome.rawValue else { throw CoreBridgeFailure.endpointMismatch }
        if let failure { throw failure }
    }
}

enum M3MangaDownloadRecoveryIntent: String, Codable, Sendable, Equatable {
    case materialize
    case pause
    case cancel
    case resume
}

struct M3MangaDownloadRecoveryEntry: Codable, Sendable, Equatable {
    let sourceId: String
    let bookId: String
    let chapterIndex: Int64
    let startedAt: Int64
    let intent: M3MangaDownloadRecoveryIntent?

    init(sourceId: String, bookId: String, chapterIndex: Int64, startedAt: Int64,
         intent: M3MangaDownloadRecoveryIntent? = .materialize) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.startedAt = startedAt
        self.intent = intent
    }

    var recoveryIntent: M3MangaDownloadRecoveryIntent { intent ?? .materialize }
}

struct M3MangaDownloadRecoveryJournal {
    enum Failure: Error {
        case invalidJournal
    }

    private struct Document: Codable {
        let version: Int
        let entries: [M3MangaDownloadRecoveryEntry]
    }

    static let defaultURL = URL.applicationSupportDirectory
        .appending(path: "Reader/M3HostOperations/manga-download-recovery.json")

    private static let currentVersion = 1
    private static let maximumEntries = 128
    let url: URL

    init(url: URL = Self.defaultURL) {
        self.url = url
    }

    func entries(for book: OnlineBookReference) throws -> [M3MangaDownloadRecoveryEntry] {
        try entries()
            .filter { $0.sourceId == book.sourceId && $0.bookId == book.bookId }
            .sorted { $0.chapterIndex < $1.chapterIndex }
    }

    func entry(for book: OnlineBookReference, chapterIndex: Int64) throws
        -> M3MangaDownloadRecoveryEntry? {
        try entries().first {
            $0.sourceId == book.sourceId && $0.bookId == book.bookId
                && $0.chapterIndex == chapterIndex
        }
    }

    func remember(_ entry: M3MangaDownloadRecoveryEntry) throws {
        var values = try entries()
        values.removeAll {
            $0.sourceId == entry.sourceId && $0.bookId == entry.bookId
                && $0.chapterIndex == entry.chapterIndex
        }
        values.append(entry)
        guard values.count <= Self.maximumEntries else { throw Failure.invalidJournal }
        try write(values)
    }

    func markControl(
        book: OnlineBookReference, chapterIndex: Int64,
        intent: M3MangaDownloadRecoveryIntent
    ) throws -> M3MangaDownloadRecoveryEntry {
        let current = try entry(for: book, chapterIndex: chapterIndex)
        let entry = M3MangaDownloadRecoveryEntry(
            sourceId: book.sourceId, bookId: book.bookId, chapterIndex: chapterIndex,
            startedAt: current?.startedAt ?? Int64(Date().timeIntervalSince1970 * 1_000),
            intent: intent
        )
        try remember(entry)
        return entry
    }

    func replaceWithMaterialize(
        _ expected: M3MangaDownloadRecoveryEntry
    ) throws -> M3MangaDownloadRecoveryEntry {
        var values = try entries()
        guard let index = values.firstIndex(of: expected) else {
            throw Failure.invalidJournal
        }
        let replacement = M3MangaDownloadRecoveryEntry(
            sourceId: expected.sourceId, bookId: expected.bookId,
            chapterIndex: expected.chapterIndex, startedAt: expected.startedAt,
            intent: .materialize
        )
        values[index] = replacement
        try write(values)
        return replacement
    }

    func forget(_ expected: M3MangaDownloadRecoveryEntry) throws {
        let values = try entries()
        let remaining = values.filter { $0 != expected }
        guard remaining.count != values.count else { return }
        try write(remaining)
    }

    func forget(book: OnlineBookReference, chapterIndex: Int64) throws {
        let values = try entries()
        let remaining = values.filter {
            $0.sourceId != book.sourceId || $0.bookId != book.bookId || $0.chapterIndex != chapterIndex
        }
        guard remaining.count != values.count else { return }
        try write(remaining)
    }

    private func entries() throws -> [M3MangaDownloadRecoveryEntry] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        do {
            let document = try JSONDecoder().decode(Document.self, from: Data(contentsOf: url))
            guard document.version == Self.currentVersion,
                  document.entries.count <= Self.maximumEntries,
                  document.entries.allSatisfy({
                      !$0.sourceId.isEmpty && !$0.bookId.isEmpty && $0.chapterIndex >= 0
                  }) else {
                throw Failure.invalidJournal
            }
            return document.entries
        } catch let error as Failure {
            throw error
        } catch {
            throw Failure.invalidJournal
        }
    }

    private func write(_ values: [M3MangaDownloadRecoveryEntry]) throws {
        if values.isEmpty {
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
            return
        }
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let data = try JSONEncoder().encode(Document(version: Self.currentVersion, entries: values))
        try data.write(
            to: url,
            options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        )
    }
}
