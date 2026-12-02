import Foundation
import Combine
import UIKit

enum ReaderPageLoadState: Equatable {
    case loading
    case ready
    case empty
    case failed(String)
}

struct ReaderImportPresentation: Identifiable, Equatable {
    enum Phase: Equatable { case importing, completed, failed, unresolved }
    let id: UUID
    let filename: String
    var phase: Phase
    var message: String
    var items: [ReaderImportItemPresentation] = []
}

struct ReaderImportItemPresentation: Identifiable, Equatable {
    enum Phase: Equatable { case waiting, importing, completed, failed, unresolved, skipped }
    let id: UUID
    let filename: String
    /// The Core operation identity which owns an unresolved result. The UI
    /// item UUID remains presentation-only and is never used to settle a
    /// mutation after a restart.
    var originalOperationID: String?
    var phase: Phase = .waiting
    var message = "等待导入"
}

struct ReaderTextSelection: Equatable {
    let sourceId: String
    let bookId: String
    let chapterIndex: UInt32
    let bodyVersion: String?
    let processingVersion: String?
    let start: UInt64
    let end: UInt64
    let text: String
}

struct ReaderActiveSession {
    let id: UUID
    let book: ReaderBook
    var chapters: [ReaderChapter]
    var catalogGeneration = UUID()
    var content: ReaderChapterContent
    var scalarOffset: UInt64
    var progressRevision: String?
    var restorationID: UUID
}

/// The model owns lease identity; this boundary only invokes UIApplication.
/// Keeping it injectable lets lifecycle tests deliver an obsolete expiration
/// after a later lease has begun without relying on a real OS timeout.
@MainActor
protocol ReaderBackgroundTaskManaging {
    func begin(name: String, expiration: @escaping @MainActor () -> Void) -> UIBackgroundTaskIdentifier
    func end(_ identifier: UIBackgroundTaskIdentifier)
}

@MainActor
private final class ReaderSystemBackgroundTasks: ReaderBackgroundTaskManaging {
    func begin(name: String, expiration: @escaping @MainActor () -> Void) -> UIBackgroundTaskIdentifier {
        UIApplication.shared.beginBackgroundTask(withName: name) {
            Task { @MainActor in expiration() }
        }
    }
    func end(_ identifier: UIBackgroundTaskIdentifier) { UIApplication.shared.endBackgroundTask(identifier) }
}

/// App-owned navigation and task projections. Core remains the only book/progress store.
@MainActor
final class ReaderApplicationModel: ObservableObject {
    let actions = ReaderLibraryActionOwner()
    let readingTime: ReaderReadingTimeOwner
    let featureRecovery: ReaderFeatureRecoveryOwner
    @Published private(set) var books: [ReaderBook] = []
    @Published private var shelfFormatLabels: [String: String] = [:]
    @Published private(set) var libraryState: ReaderPageLoadState = .loading
    @Published var reader: ReaderActiveSession?
    @Published var openingBookID: String?
    @Published var chapterLoading = false
    @Published var onlineChapterRefreshBusy = false
    @Published var closingReader = false
    @Published var importOperation: ReaderImportPresentation?
    @Published var importResultVisible = false
    @Published var recoveryMessage: String?
    @Published private(set) var feedback: String?
    @Published private(set) var foreground = true
    @Published var reconcilingImports = false
    @Published var selection: ReaderTextSelection?
    @Published var highlights: [ReaderHighlight] = []

    let service: any ReaderLibraryServing
    private let backgroundTasks: any ReaderBackgroundTaskManaging
    var navigationGeneration = UUID()
    private var libraryGeneration = UUID()
    private var shelfFormatLoad: Task<Void, Never>?
    private var shelfFormatLoadGeneration: UUID?
    private var shelfFormatPending: [String: ReaderBook] = [:]
    private var shelfFormatAttempted = Set<String>()
    var chapterGeneration = UUID()
    var catalogGeneration = UUID()
    private(set) var feedbackGeneration = UUID()
    var flushGeneration = UUID()
    var saveDebounce: Task<Void, Never>?
    var saveDrain: Task<Void, Never>?
    var pendingLocation: (session: UUID, content: ReaderChapterContent, offset: UInt64)?
    var lastConfirmedLocation: String?
    // A real visible body records one visit even when its restored position
    // has not moved. The canonical progress ACK also owns Core's lastReadAt.
    var observedReadingVisit: UUID?
    var pendingReadingVisit: UUID?
    var dispatchedReadingVisit: UUID?
    private var backgroundTask = UIBackgroundTaskIdentifier.invalid
    private var backgroundLeaseGeneration: UUID?
    private var backgroundFlush: Task<Void, Never>?
    private var backgroundFlushGeneration: UUID?
    private var backgroundExpired = false
    private var started = false
    var locationSaveFailed = false
    var needsImportCleanup = false
    var stopImportAfterCurrent = false
    private var actionSubscription: AnyCancellable?
    private var readingTimeSubscription: AnyCancellable?
    private var featureRecoverySubscription: AnyCancellable?
    private var visibleReadingTimeSession: UUID?
    struct SourceSwitchIntent {
        let id: String
        let original: ReaderActiveSession
        let candidate: ReaderOnlineCandidate
        var oldPositionConfirmed = false
        var prepared: ReaderOnlineSwitchResult?
        var rollbackBook: ReaderBook?
        var rollbackSnapshot: ReaderProgressSnapshot?
        var rollbackFailure: String?
        var rollbackNeedsTerminal = false
    }
    @Published var sourceSwitchIntent: SourceSwitchIntent?
    struct LocalReprocessIntent {
        let id: String
        let original: ReaderActiveSession
        var oldPositionConfirmed = false
        var prepared: ReaderImportResult?
    }
    @Published var localReprocessIntent: LocalReprocessIntent?
    var localReprocessInFlight = false
    var sourceSwitchInFlight = false
    var sourceSwitchFlushing = false
    var cacheWindowTask: Task<Void, Never>?
    var cacheWindowGeneration = UUID()
    var cacheWindowFailureReportedSessionID: UUID?
    var cacheWindowFeedbackGeneration: UUID?
    struct OnlineChapterRefreshIntent {
        let original: ReaderActiveSession
    }
    @Published var onlineChapterRefreshIntent: OnlineChapterRefreshIntent?
    var onlineChapterRefreshPending: Bool { onlineChapterRefreshIntent != nil }
    var sourceSwitchFrozen: Bool {
        sourceSwitchIntent != nil || localReprocessIntent != nil || onlineChapterRefreshIntent != nil
    }

    /// Read-only feature boundary shared by local tools and online adapters.
    var libraryService: any ReaderLibraryServing { service }

    /// An alternate library supplies its own Host ledger as well as Core data;
    /// the default retains the production App's preserved reading-time lineage.
    init(service: any ReaderLibraryServing, backgroundTasks: (any ReaderBackgroundTaskManaging)? = nil,
         readingTimeStorageURL: URL? = nil) {
        self.service = service
        self.readingTime = ReaderReadingTimeOwner(service: service, storageURL: readingTimeStorageURL)
        self.featureRecovery = ReaderFeatureRecoveryOwner(service: service)
        self.backgroundTasks = backgroundTasks ?? ReaderSystemBackgroundTasks()
        actionSubscription = actions.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        featureRecoverySubscription = featureRecovery.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        readingTimeSubscription = readingTime.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
            DispatchQueue.main.async { self?.updateBackgroundLease() }
        }
        actions.pendingChecker = { [weak self] id in
            if self?.sourceSwitchIntent?.id == id || self?.localReprocessIntent?.id == id { return true }
            guard let features = service as? any ReaderLibraryFeatures else { return false }
            do { return try await features.pendingFeatureOperations().contains { $0.id == id } }
            catch { return nil }
        }
    }

    deinit { shelfFormatLoad?.cancel() }

    var importBusy: Bool { reconcilingImports || importOperation?.phase == .importing || importOperation?.phase == .unresolved }

    func start() async {
        guard !started else { return }
        started = true
        await reconcileImports()
        await featureRecovery.reload()
        await reloadLibrary()
        if service is any ReaderReadingToolsServing { Task { await readingTime.flush() } }
    }

    func reloadLibrary() async {
        let generation = UUID()
        let navigation = navigationGeneration
        libraryGeneration = generation
        shelfFormatLoad?.cancel(); shelfFormatLoad = nil
        shelfFormatLoadGeneration = nil
        shelfFormatPending.removeAll(); shelfFormatAttempted.removeAll()
        if books.isEmpty { libraryState = .loading }
        do {
            let result: [ReaderBook]
            if let features = service as? any ReaderLibraryFeatures {
                result = try await features.listBooks(query: ReaderShelfQuery(sourceId: nil))
            } else { result = try await service.listBooks() }
            guard generation == libraryGeneration, navigation == navigationGeneration else { return }
            books = result
            libraryState = result.isEmpty ? .empty : .ready
            let retained = Set(result.filter { $0.sourceId == "local" }.map(\.id))
            shelfFormatLabels = shelfFormatLabels.filter { retained.contains($0.key) }
            ensureShelfFormats(for: result)
        } catch {
            guard generation == libraryGeneration, navigation == navigationGeneration else { return }
            if books.isEmpty { libraryState = .failed("书架加载失败，请重试") }
            else { showFeedback("书架刷新失败，已保留当前内容") }
        }
    }

    /// Display facts never enter ReaderBook's Codable/business identity.
    func shelfFormatLabel(for book: ReaderBook) -> String {
        book.sourceId == "local" ? (shelfFormatLabels[book.id] ?? "书籍") : "小说"
    }

    /// Full-library and filtered projections join one generation-owned read
    /// queue. Positive parser facts survive refresh; unknowns are attempted
    /// once per library generation, without a row/view-driven retry loop.
    func ensureShelfFormats(for candidates: [ReaderBook]) {
        guard !Task.isCancelled, let features = service as? any ReaderLibraryFeatures else { return }
        let retained = Set(books.filter { $0.sourceId == "local" }.map(\.id))
        for book in candidates where book.sourceId == "local" && retained.contains(book.id)
            && shelfFormatLabels[book.id] == nil && !shelfFormatAttempted.contains(book.id) {
            shelfFormatPending[book.id] = book
        }
        guard shelfFormatLoad == nil, !shelfFormatPending.isEmpty else { return }
        let generation = libraryGeneration
        shelfFormatLoadGeneration = generation
        shelfFormatLoad = Task { [weak self] in
            defer {
                if let self, shelfFormatLoadGeneration == generation {
                    shelfFormatLoad = nil; shelfFormatLoadGeneration = nil
                }
            }
            while self?.libraryGeneration == generation, !Task.isCancelled,
                  let next = self?.shelfFormatPending.first {
                let book = next.value
                self?.shelfFormatPending.removeValue(forKey: next.key)
                guard self?.books.contains(where: { $0.sourceId == "local" && $0.id == book.id }) == true,
                      self?.shelfFormatLabels[book.id] == nil,
                      self?.shelfFormatAttempted.insert(book.id).inserted == true else { continue }
                do {
                    let value = try await features.localPresentationKind(for: book)
                    guard let self, libraryGeneration == generation, !Task.isCancelled,
                          books.contains(where: { $0.sourceId == "local" && $0.id == book.id }),
                          Data(value.sourceId.utf8) == Data(book.sourceId.utf8),
                          Data(value.bookId.utf8) == Data(book.bookId.utf8) else { continue }
                    let label: String?
                    switch (value.kind, value.format) {
                    case (.text, "txt"): label = "TXT"
                    case (.ebook, "epub"): label = "EPUB"
                    case (.ebook, "mobi"): label = "MOBI"
                    case (.ebook, "kf8"): label = "KF8"
                    case (.ebook, "azw"): label = "AZW"
                    case (.ebook, "azw3"): label = "AZW3"
                    default: label = nil
                    }
                    if let label { shelfFormatLabels[book.id] = label }
                } catch {
                    // A failed/unproven read leaves the neutral display fact;
                    // it never changes a book, acknowledges a write or guesses TXT.
                }
            }
        }
    }

    func setForeground(_ active: Bool) {
        guard foreground != active else { return }
        foreground = active
        if active {
            Task { await featureRecovery.reload() }
            scheduleReadingCacheWindow()
            backgroundExpired = false
            // The old operation may still receive its original Core reply.
            // Revoke only its lifecycle ownership, not the underlying write.
            backgroundFlushGeneration = nil
            backgroundFlush = nil
            endBackgroundTask()
            if importOperation?.phase == .unresolved || needsImportCleanup {
                Task { await reconcileImports() }
            }
        }
        if !active {
            if let visible = visibleReadingTimeSession { setReadingBodyVisible(false, sessionID: visible) }
            cancelReadingCacheWindow()
            resetFeedback()
            actions.clearFeedback()
            if backgroundFlush == nil {
                let generation = UUID()
                backgroundFlushGeneration = generation
                backgroundFlush = Task {
                    guard backgroundFlushGeneration == generation, !foreground else { return }
                    _ = await flushReading()
                    guard backgroundFlushGeneration == generation else { return }
                    backgroundFlushGeneration = nil
                    backgroundFlush = nil
                    updateBackgroundLease()
                }
            }
        }
        updateBackgroundLease()
    }

    func updateBackgroundLease() {
        let activity = saveDrain != nil || backgroundFlush != nil || importOperation?.phase == .importing || importOperation?.phase == .unresolved || (service is any ReaderReadingToolsServing && (readingTime.flushing || readingTime.hasPending))
        guard !foreground, activity else { endBackgroundTask(); return }
        guard !backgroundExpired, backgroundTask == .invalid else { return }
        let generation = UUID()
        backgroundLeaseGeneration = generation
        backgroundTask = backgroundTasks.begin(name: "ReaderLocalOperations") { [weak self] in
            guard let self, self.backgroundLeaseGeneration == generation else { return }
            self.backgroundExpired = true
            self.endBackgroundTask()
        }
    }

    private func endBackgroundTask() {
        let task = backgroundTask
        backgroundTask = .invalid
        backgroundLeaseGeneration = nil
        if task != .invalid { backgroundTasks.end(task) }
    }

    /// Visibility is a session lease, so an old reader's disappearance cannot
    /// end a newly adopted book's interval. Native layout supplies readiness.
    func setReadingBodyVisible(_ visible: Bool, sessionID: UUID) {
        if visible {
            guard foreground, let current = reader, current.id == sessionID,
                  !chapterLoading, !closingReader, !sourceSwitchFrozen else { return }
            if observedReadingVisit != sessionID {
                observedReadingVisit = sessionID
                pendingReadingVisit = sessionID
                enqueueCurrentLocation()
            }
            guard service is any ReaderReadingToolsServing else { return }
            visibleReadingTimeSession = sessionID
            readingTime.setActive(true, book: current.book)
        } else if visibleReadingTimeSession == sessionID {
            visibleReadingTimeSession = nil
            readingTime.setActive(false, book: nil)
        }
    }

    func showFeedback(_ message: String) {
        presentFeedback(message, generation: UUID())
    }

    func presentFeedback(_ message: String, generation: UUID) {
        guard foreground else { return }
        feedbackGeneration = generation
        feedback = message
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard let self, self.feedbackGeneration == generation else { return }
            self.feedback = nil
        }
    }

    func resetFeedback() { feedbackGeneration = UUID(); feedback = nil }
}
