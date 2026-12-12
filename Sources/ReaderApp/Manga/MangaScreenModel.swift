import CoreGraphics
import Foundation
import Observation
import ReaderCoreBridge
import ReaderHost

@MainActor @Observable
final class MangaScreenModel {
    private enum SwitchRecovery {
        case none
        case pending
        case committed(OnlineBookReference)
        case notCommitted
    }

    let session: M2AppSession
    private(set) var book: OnlineBookReference
    private(set) var coordinator: MangaReadingCoordinator?
    private(set) var viewport: MangaReadingViewport?
    private(set) var chapter: M3MangaChapterWindow?
    private(set) var loadFailed = false
    private(set) var busy = false
    private(set) var anchor = CGPoint(x: 0.5, y: 0)
    private(set) var anchorRequest = 0
    private(set) var pendingSwitch: M3MangaSourceSwitchOperationParams?
    private let switchJournal: M3MangaSourceSwitchJournal
    private let afterSwitchCommit: (@MainActor (M3MangaSourceSwitchOperationParams) async throws -> Void)?
    private var pendingSwitchEntry: M3MangaSourceSwitchJournalEntry?
    private var dirty = false
    private var closing = false
    private var saveTask: Task<Void, Never>?
    private var generation = 0

    var currentOrdinal: Int64? { viewport?.page.ordinal }

    init(book: OnlineBookReference, session: M2AppSession,
         switchJournal: M3MangaSourceSwitchJournal = .init(),
         afterSwitchCommit: (@MainActor (M3MangaSourceSwitchOperationParams) async throws -> Void)? = nil) {
        self.book = book
        self.session = session
        self.switchJournal = switchJournal
        self.afterSwitchCommit = afterSwitchCommit
        if let network = session.sources.network {
            coordinator = .init(runtime: session.sources.runtime, host: network)
        }
    }

    func open(chapterIndex: Int64? = nil, width: Int, keepingLocation: Bool = false) async {
        guard coordinator != nil, !busy, !closing, pendingSwitch == nil else {
            if self.coordinator == nil { loadFailed = true }
            return
        }
        busy = true
        defer { busy = false }
        await openOwned(chapterIndex: chapterIndex, width: width, keepingLocation: keepingLocation)
    }

    private func openOwned(chapterIndex: Int64? = nil, width: Int, keepingLocation: Bool = false) async {
        guard coordinator != nil, !closing else {
            if self.coordinator == nil { loadFailed = true }
            return
        }
        let expected = generation
        let previous = chapter?.chapterIndex
        do {
            try await flush()
            switch try await recoverPersistedSwitch() {
            case .none, .notCommitted:
                break
            case .committed(let target):
                applyCommitted(target)
            case .pending:
                return
            }
            let reference = book
            try await loadOpen(reference, chapterIndex: chapterIndex, width: width, keepingLocation: keepingLocation,
                               previous: previous, expected: expected)
        } catch is CancellationError {
            return
        } catch {
            loadFailed = true
        }
    }

    func move(by offset: Int, width: Int) async {
        guard let currentOrdinal, let chapter, !busy, !closing, pendingSwitch == nil else { return }
        let ordinal = currentOrdinal + Int64(offset)
        guard (0..<chapter.totalPages).contains(ordinal) else { return }
        busy = true
        defer { busy = false }
        let expected = generation
        do {
            try await flush()
            try await show(ordinal: ordinal, anchor: Self.start, width: width, expected: expected, markForSave: true)
        } catch is CancellationError {
            return
        } catch {
            loadFailed = true
        }
    }

    func retry(width: Int) async {
        guard let viewport, let coordinator, !busy, !closing else { return }
        busy = true
        defer { busy = false }
        let expected = generation
        do {
            let frame = try await coordinator.page(viewport.page, in: viewport.window, width: width)
            try check(expected)
            self.viewport = .init(window: viewport.window, frame: frame)
            anchorRequest += 1
        } catch is CancellationError {
            return
        } catch {
            loadFailed = true
        }
    }

    func relocate(_ position: CGPoint) {
        guard !closing, !busy, viewport != nil, pendingSwitch == nil else { return }
        anchor = position
        dirty = true
        guard !saving else { return }
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(350))
                try await self?.savePosition()
            } catch is CancellationError {
                return
            } catch {
                self?.loadFailed = true
            }
        }
    }

    func resetPosition() {
        relocate(Self.start)
        anchorRequest += 1
    }

    func flush() async throws {
        if !dirty {
            await saveTask?.value
            return
        }
        // An admitted write runs to its terminal before another owner can open.
        if saving { await saveTask?.value }
        else { saveTask?.cancel() }
        saveTask = nil
        try await savePosition()
    }

    func retire() async {
        guard !closing else { return }
        closing = true
        do { try await flush() } catch { loadFailed = true }
        generation += 1
        viewport = nil
        chapter = nil
        await coordinator?.retire()
    }

    private var saving = false

    private func savePosition() async throws {
        guard dirty, !saving, let coordinator, let viewport, !coordinator.recoveryRequired,
              pendingSwitch == nil else { return }
        let point = anchor
        dirty = false
        saving = true
        defer { saving = false }
        do {
            _ = try await coordinator.save(page: viewport.page, in: viewport.window, originalPoint: point)
        } catch {
            dirty = true
            throw error
        }
    }

    private func show(ordinal: Int64, anchor: CGPoint, width: Int, expected: Int, markForSave: Bool) async throws {
        guard let coordinator else { throw CoreBridgeFailure.closed }
        let window = try await coordinator.readWindow(start: ordinal, limit: 1)
        guard let page = window.manifest.pages.first, page.ordinal == ordinal else {
            throw CoreBridgeFailure.endpointMismatch
        }
        let frame = try await coordinator.page(page, in: window, width: width)
        try check(expected)
        viewport = MangaReadingViewport(window: window, frame: frame)
        self.anchor = anchor
        anchorRequest += 1
        dirty = markForSave
        if markForSave { try await savePosition() }
    }

    func prepareDirectory(_ reference: OnlineBookReference, refresh: Bool = false) async throws {
        let online = OnlineReadingCoordinator(runtime: session.sources.runtime)
        if !refresh, try await online.cachedDirectory(sourceId: reference.sourceId, bookId: reference.bookId) != nil {
            return
        }
        let detail = try await online.detail(reference.detailParams)
        _ = try await online.refreshDirectory(.init(sourceId: reference.sourceId, bookId: reference.bookId,
                                                    tocUrl: detail.tocUrl, variables: detail.variables))
    }

    /// Returns the absolute Core target. The switch owner keeps the original
    /// payload until Core can resolve a lost acknowledgement.
    func switchSource(_ candidate: OnlineBookReference, width: Int) async throws -> OnlineBookReference {
        guard let coordinator, let chapter, !busy, !closing, pendingSwitch == nil else {
            throw CoreBridgeFailure.endpointMismatch
        }
        busy = true
        defer { busy = false }
        try await flush()
        if coordinator.progress?.location == nil, let viewport {
            _ = try await coordinator.save(page: viewport.page, in: viewport.window, originalPoint: anchor)
        }
        let online = OnlineReadingCoordinator(runtime: coordinator.runtime)
        let detail = try await online.detail(candidate.detailParams)
        guard detail.contentKind == .manga, let sourceVersion = detail.sourceVersion else {
            throw CoreBridgeFailure.endpointMismatch
        }
        let target = OnlineBookReference(detail: detail, sourceName: candidate.sourceName)
        try await prepareDirectory(target)
        let directory = try await online.openDirectory(.init(bookId: target.bookId, sourceId: target.sourceId))
        let cached = try await online.cachedDirectory(sourceId: target.sourceId, bookId: target.bookId)
        guard let entry = cached?.chapters.first(where: { $0.title == chapter.chapterTitle })
                ?? cached?.chapters.first(where: { $0.index == chapter.chapterIndex }) else {
            throw CoreBridgeFailure.endpointMismatch
        }
        let proof = try await MangaDirectoryProof.find(entry.index, directory: directory, online: online,
                                                      sourceId: target.sourceId, bookId: target.bookId)
        let head = try await coordinator.runtime.request(ReaderM3.mangaSourceSwitchOperationQueryV1, .init()).value.head
        let sequence = (head?.sequence ?? 0) + 1
        let intent = try await coordinator.prepareSourceSwitch(target: proof, expectedSourceVersion: sourceVersion,
            operationId: "\(UUID().uuidString.lowercased())/\(sequence)", sequence: sequence)
        let journalEntry = M3MangaSourceSwitchJournalEntry(
            original: intent, targetTitle: target.title, targetSourceName: target.sourceName,
            recordedAt: Int64(Date().timeIntervalSince1970 * 1_000)
        )
        // Core's switch receipt is the only ACK. The exact original bytes must
        // be durable before the commit request can reach Core.
        try switchJournal.remember(journalEntry)
        pendingSwitchEntry = journalEntry
        pendingSwitch = intent
        do {
            let receipt = try await coordinator.commitSourceSwitch(intent)
            try await afterSwitchCommit?(intent)
            try checkSwitch(receipt, intent: intent, target: target)
            await adopt(target, width: width)
            try? switchJournal.forget(operationId: intent.operationId)
            return target
        } catch {
            let query: M3MangaSourceSwitchOperationQueryData
            do {
                query = try await coordinator.querySourceSwitch(intent)
            } catch {
                throw error
            }
            if let receipt = query.receipt {
                try checkSwitch(receipt, intent: intent, target: target)
                await adopt(target, width: width)
                try? switchJournal.forget(operationId: intent.operationId)
                return target
            }
            if Self.provablyNotCommitted(query, intent: intent) {
                clearPendingSwitch()
                try? switchJournal.forget(operationId: intent.operationId)
            }
            throw error
        }
    }

    func reconcileSwitch(width: Int) async throws -> OnlineBookReference? {
        guard let coordinator, !busy, !closing, let entry = pendingSwitchEntry else { return nil }
        busy = true
        defer { busy = false }
        let result = try await coordinator.querySourceSwitch(entry.original)
        if let receipt = result.receipt {
            let target = targetReference(for: entry)
            try checkSwitch(receipt, intent: entry.original, target: target)
            await adopt(target, width: width)
            try? switchJournal.forget(operationId: entry.original.operationId)
            return target
        }
        if Self.provablyNotCommitted(result, intent: entry.original) {
            clearPendingSwitch()
            try? switchJournal.forget(operationId: entry.original.operationId)
            await openOwned(width: width, keepingLocation: true)
            return nil
        }
        throw CoreBridgeFailure.endpointMismatch
    }

    private func adopt(_ target: OnlineBookReference, width: Int) async {
        applyCommitted(target)
        await openOwned(width: width, keepingLocation: true)
    }

    private func loadOpen(_ reference: OnlineBookReference, chapterIndex: Int64?, width: Int,
                          keepingLocation: Bool, previous: Int64?, expected: Int) async throws {
        guard let coordinator else { throw CoreBridgeFailure.closed }
        try await prepareDirectory(reference)
        try check(expected)
        try await coordinator.open(sourceId: reference.sourceId, bookId: reference.bookId, chapterIndex: chapterIndex)
        try check(expected)
        guard let loaded = coordinator.chapter else { throw CoreBridgeFailure.endpointMismatch }
        let location = coordinator.progress?.location
        let isSameChapter = location?.chapter.chapterId == loaded.manifest.chapter.chapterId
        let target = isSameChapter ? coordinator.targetOrdinal ?? 0 : 0
        chapter = loaded
        loadFailed = false
        let point = isSameChapter ? location.map { CGPoint(x: $0.x, y: $0.y) } : nil
        try await show(ordinal: target, anchor: point ?? Self.start, width: width, expected: expected,
                       markForSave: !keepingLocation && previous != nil && previous != loaded.chapterIndex)
    }

    private func recoverPersistedSwitch() async throws -> SwitchRecovery {
        if pendingSwitch == nil {
            guard let entry = try switchJournal.entry(for: book) else { return .none }
            pendingSwitchEntry = entry
            pendingSwitch = entry.original
        }
        guard let entry = pendingSwitchEntry, let coordinator else { return .pending }
        let result = try await coordinator.querySourceSwitch(entry.original)
        if let receipt = result.receipt {
            let target = targetReference(for: entry)
            try checkSwitch(receipt, intent: entry.original, target: target)
            try? switchJournal.forget(operationId: entry.original.operationId)
            return .committed(target)
        }
        if Self.provablyNotCommitted(result, intent: entry.original) {
            clearPendingSwitch()
            try? switchJournal.forget(operationId: entry.original.operationId)
            return .notCommitted
        }
        return .pending
    }

    private func targetReference(for entry: M3MangaSourceSwitchJournalEntry) -> OnlineBookReference {
        let identity = entry.targetIdentity
        return OnlineBookReference(sourceId: identity.sourceId, bookId: identity.bookId,
                                   title: entry.targetTitle, sourceName: entry.targetSourceName, isManga: true)
    }

    private func applyCommitted(_ target: OnlineBookReference) {
        clearPendingSwitch()
        book = target
        chapter = nil
        viewport = nil
        dirty = false
    }

    private func clearPendingSwitch() {
        pendingSwitch = nil
        pendingSwitchEntry = nil
    }

    private static func provablyNotCommitted(_ result: M3MangaSourceSwitchOperationQueryData,
                                             intent: M3MangaSourceSwitchOperationParams) -> Bool {
        result.receipt == nil && (result.head?.sequence ?? 0) < intent.sequence
    }

    private func checkSwitch(_ receipt: M3MangaSourceSwitchOperationReceipt,
                             intent: M3MangaSourceSwitchOperationParams,
                             target: OnlineBookReference) throws {
        let expectedTargetRevision = intent.expectedTarget.revision.addingReportingOverflow(1)
        guard receipt.binding.operationId == intent.operationId,
              receipt.binding.sequence == intent.sequence,
              let location = receipt.progress.location, location.chapter.sourceId == target.sourceId,
              location.chapter.bookId == target.bookId,
              receipt.progress.token.epoch == intent.expectedTarget.epoch,
              !expectedTargetRevision.overflow,
              receipt.progress.token.revision == expectedTargetRevision.partialValue else {
            throw CoreBridgeFailure.endpointMismatch
        }
    }

    private func check(_ expected: Int) throws {
        try Task.checkCancellation()
        guard expected == generation else { throw CancellationError() }
    }

    private static let start = CGPoint(x: 0.5, y: 0)
}

struct MangaReadingViewport {
    let window: M3MangaChapterWindow
    let frame: MangaPageFrame
    var page: M3MangaManifestPage { frame.page }
}

struct M3MangaSourceSwitchJournalEntry: Codable, Sendable {
    let original: M3MangaSourceSwitchOperationParams
    let targetTitle: String
    let targetSourceName: String?
    let recordedAt: Int64

    var targetIdentity: OnlineBookReference.Identity {
        .init(sourceId: original.firstImage.chapter.sourceId, bookId: original.firstImage.chapter.bookId)
    }

    func matches(_ book: OnlineBookReference) -> Bool {
        book.id == OnlineBookReference.Identity(
            sourceId: original.fromSourceId, bookId: original.fromBookId
        ) || book.id == targetIdentity
    }
}

struct M3MangaSourceSwitchJournal {
    enum Failure: Error {
        case conflictingIntent
        case invalidJournal
    }

    private struct Document: Codable {
        let version: Int
        let entries: [M3MangaSourceSwitchJournalEntry]
    }

    static let defaultURL = URL.applicationSupportDirectory
        .appending(path: "Reader/M3HostOperations/manga-source-switch.json")

    private static let currentVersion = 1
    private static let maximumEntries = 32
    let url: URL

    init(url: URL = Self.defaultURL) {
        self.url = url
    }

    func entry(for book: OnlineBookReference) throws -> M3MangaSourceSwitchJournalEntry? {
        try entries()
            .filter { $0.matches(book) }
            .max { $0.original.sequence < $1.original.sequence }
    }

    func remember(_ entry: M3MangaSourceSwitchJournalEntry) throws {
        var values = try entries()
        if values.contains(where: {
            $0.original.operationId != entry.original.operationId
                && ($0.original.fromSourceId == entry.original.fromSourceId
                    && $0.original.fromBookId == entry.original.fromBookId
                    || $0.targetIdentity == entry.targetIdentity)
        }) {
            throw Failure.conflictingIntent
        }
        values.removeAll { $0.original.operationId == entry.original.operationId }
        values.append(entry)
        guard values.count <= Self.maximumEntries else { throw Failure.invalidJournal }
        try write(values)
    }

    func forget(operationId: String) throws {
        let values = try entries()
        guard values.contains(where: { $0.original.operationId == operationId }) else { return }
        try write(values.filter { $0.original.operationId != operationId })
    }

    private func entries() throws -> [M3MangaSourceSwitchJournalEntry] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        do {
            let document = try JSONDecoder().decode(Document.self, from: Data(contentsOf: url))
            guard document.version == Self.currentVersion,
                  document.entries.count <= Self.maximumEntries,
                  document.entries.allSatisfy({
                      !$0.original.operationId.isEmpty
                          && !$0.original.fromSourceId.isEmpty
                          && !$0.original.fromBookId.isEmpty
                          && $0.original.sequence > 0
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

    private func write(_ values: [M3MangaSourceSwitchJournalEntry]) throws {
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
