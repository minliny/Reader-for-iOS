import Foundation
import CryptoKit
#if canImport(ReaderCoreClient)
import ReaderCoreClient
#endif

/// The pinned Core owns all parsing, shelf rows and reading positions. This actor
/// owns one runtime and serializes FFI send/cancel/destroy. Polling suspends the
/// actor instead of blocking MainActor or a cooperative executor in request().
public actor ReaderLibraryService: ReaderLibraryServing {
    public static let requiredCoreABIVersion: UInt32 = 1
    public static let coreBaseline = "58a0d4597f7f2dfba3773f34c753c1cc82de7961"
    let client: any ReaderCoreEventClient
    let hostTransport: ReaderIOSHostTransport?
    let timing: ReaderRequestTiming
    let sourceExecutionPause: @Sendable (TimeInterval) async throws -> Void
    let importStagingObserver: ReaderImportStagingObserver
    let importSourceDirectorySync: @Sendable (URL) throws -> Void
    var liveImportResources: [String: ReaderImportStagingOwner] = [:]
    let sourceURL: URL
    let stagingURL: URL
    let operationsURL: URL
    var requestID: UInt64 = 100
    var activeRequests: Set<UInt64> = []
    var unresolvedWrites: [UInt64: PendingMutation] = [:]
    var pendingHostPumps: [UInt64: Task<Void, Never>] = [:]
    struct SourceExecutionObservation {
        let id: UUID
        let task: Task<Void, Never>
    }
    var sourceExecutionObservations: [UInt64: SourceExecutionObservation] = [:]
    // Every concurrent close keeps admission shut until its own attempt ends.
    var sourceExecutionCloseOwners: Set<UUID> = []
    var downloadStatusObservers: [UUID: (sourceID: String, bookID: String,
        continuation: AsyncStream<ReaderDownloadStatusInvalidation>.Continuation)] = [:]
    var isClosed = false
    var importInFlight = false
    var assetMutationInFlight = false
    var sourceSwitchInFlight = false
    var readingCacheWindowInFlight: Set<String> = []
    var onlineAdmissionContinuationsInFlight: Set<String> = []
    var unfencedOnlineContentRefreshes: Set<ReaderOnlineContentRefreshIdentity> = []
    var onlineContentRefreshesInFlight: Set<ReaderOnlineContentRefreshIdentity> = []
    var recovering = false

    public init(storageURL: URL, sourceURL: URL) throws {
        guard ReaderCoreRuntime.abiVersion == Self.requiredCoreABIVersion else {
            throw ReaderLibraryError.invalidResponse("incompatible Core C ABI")
        }
        let manager = FileManager.default
        try manager.createDirectory(at: storageURL, withIntermediateDirectories: true)
        try manager.createDirectory(at: sourceURL, withIntermediateDirectories: true)
        self.sourceURL = sourceURL
        self.stagingURL = sourceURL.appendingPathComponent(".staging", isDirectory: true)
        self.operationsURL = sourceURL.appendingPathComponent(".operations", isDirectory: true)
        try manager.createDirectory(at: stagingURL, withIntermediateDirectories: true)
        try manager.createDirectory(at: operationsURL, withIntermediateDirectories: true)
        let config = try JSONSerialization.data(withJSONObject: ["dataDirectory": storageURL.path])
        let transport = ReaderIOSHostTransport(namespace: try ReaderHostLibraryIdentity.loadOrCreate(in: operationsURL))
        let native = try ReaderCoreClient(configJSON: config, hostTransport: transport)
        transport.configure(native)
        self.client = native
        self.hostTransport = transport
        self.timing = .live
        self.sourceExecutionPause = { try await Task.sleep(nanoseconds: UInt64($0 * 1_000_000_000)) }
        self.importStagingObserver = { _, _ in }
        self.importSourceDirectorySync = { try ReaderImportStagingLease.synchronizeDirectory($0) }
    }

    init(storageURL: URL, sourceURL: URL, client: any ReaderCoreEventClient, timing: ReaderRequestTiming,
         importStagingObserver: @escaping ReaderImportStagingObserver = { _, _ in },
         importSourceDirectorySync: @escaping @Sendable (URL) throws -> Void = { try ReaderImportStagingLease.synchronizeDirectory($0) },
         sourceExecutionPause: @escaping @Sendable (TimeInterval) async throws -> Void = {
             try await Task.sleep(nanoseconds: UInt64($0 * 1_000_000_000))
         }) throws {
        let manager = FileManager.default
        try manager.createDirectory(at: storageURL, withIntermediateDirectories: true)
        try manager.createDirectory(at: sourceURL, withIntermediateDirectories: true)
        self.sourceURL = sourceURL
        self.stagingURL = sourceURL.appendingPathComponent(".staging", isDirectory: true)
        self.operationsURL = sourceURL.appendingPathComponent(".operations", isDirectory: true)
        try manager.createDirectory(at: stagingURL, withIntermediateDirectories: true)
        try manager.createDirectory(at: operationsURL, withIntermediateDirectories: true)
        self.client = client
        self.hostTransport = nil
        self.timing = timing
        self.sourceExecutionPause = sourceExecutionPause
        self.importStagingObserver = importStagingObserver
        self.importSourceDirectorySync = importSourceDirectorySync
    }

    public func listBooks() async throws -> [ReaderBook] {
        struct Page: Decodable { let books: [ReaderBook]; let total: Int }
        var books: [ReaderBook] = []
        repeat {
            let data = try await request("bookshelf.list", [
                "contentKind": "text", "sortBy": "lastReadAt",
                "sortDirection": "descending", "offset": books.count, "limit": 128
            ])
            let page = try decode(Page.self, data)
            books.append(contentsOf: page.books)
            if page.books.isEmpty || books.count >= page.total { return books }
        } while true
    }

    public func chapters(for book: ReaderBook) async throws -> [ReaderChapter] {
        if book.sourceId != "local" { return try await onlineChapters(for: book) }
        struct Toc: Decodable { let toc: [ReaderChapter] }
        return try decode(Toc.self, await request("local_book.toc", ["bookId": book.bookId])).toc
    }

    public func content(for book: ReaderBook, chapterIndex: UInt32) async throws -> ReaderChapterContent {
        if book.sourceId != "local" { return try await onlineContent(for: book, chapterIndex: chapterIndex) }
        return try decode(ReaderChapterContent.self, await request("local_book.chapter.content", [
            "bookId": book.bookId, "chapterIndex": chapterIndex
        ]))
    }

    public func progress(for book: ReaderBook) async throws -> ReaderProgressSnapshot {
        return try decode(ReaderProgressSnapshot.self, await request("reading.progress.get", [
            "sourceId": book.sourceId, "bookId": book.bookId
        ]))
    }

    public func saveProgress(for book: ReaderBook, content: ReaderChapterContent, scalarOffset: UInt64,
                             expectedRevision: String?) async throws -> ReaderProgressSnapshot {
        guard content.sourceId == book.sourceId, content.bookId == book.bookId,
              scalarOffset <= content.scalarCount,
              let bodyVersion = content.bodyVersion, let processingVersion = content.processingVersion else {
            throw ReaderLibraryError.invalidPosition
        }
        var params: [String: Any] = [
            "sourceId": book.sourceId, "bookId": book.bookId,
            "chapterIndex": content.chapterIndex, "chapterOffset": scalarOffset,
            "chapterProgress": content.scalarCount == 0 ? 0 : Double(scalarOffset) / Double(content.scalarCount),
            "expectedBodyVersion": bodyVersion, "expectedProcessingVersion": processingVersion
        ]
        // First reads return an observation revision even when no progress row exists.
        // Require that observation so delayed old sessions cannot overwrite a new one.
        guard let expectedRevision, !expectedRevision.isEmpty else { throw ReaderLibraryError.invalidPosition }
        params["expectedProgressRevision"] = expectedRevision
        let data = try await request("reading.progress.update", params, mutation: true,
                                     owner: .progress(sourceId: book.sourceId, bookId: book.bookId))
        let receipt = try progressReceipt(data, for: book)
        finishMutation(.progress(sourceId: book.sourceId, bookId: book.bookId))
        return receipt
    }

    /// Returns only the terminal receipt of the original timed-out update.
    /// A fresh progress.get is never used to acknowledge that mutation.
    public func reconcilePendingProgress(for book: ReaderBook) async throws -> ReaderProgressSnapshot? {
        guard !isClosed else { throw ReaderLibraryError.closed }
        let owner = PendingMutationOwner.progress(sourceId: book.sourceId, bookId: book.bookId)
        try drainUnresolvedReplies(owner: owner)
        guard let (id, pending) = unresolvedWrites.first(where: { $0.value.owner == owner }) else { return nil }
        guard let terminal = pending.terminal else { throw ReaderLibraryError.operationPending(pending.method) }
        let data: Data
        do { data = try responseData(terminal, method: pending.method, requestID: id) }
        catch {
            // The original terminal rejection is delivered to its owner, once.
            if Self.isDefiniteMutationRejection(error) { unresolvedWrites.removeValue(forKey: id) }
            throw error
        }
        let receipt = try progressReceipt(data, for: book)
        unresolvedWrites.removeValue(forKey: id)
        return receipt
    }

    public func flush() async throws {
        try drainUnresolvedReplies(owner: .flush)
        if let (id, pending) = unresolvedWrites.first(where: { $0.value.owner == .flush }) {
            guard let terminal = pending.terminal else { throw ReaderLibraryError.operationPending(pending.method) }
            do {
                _ = try responseData(terminal, method: pending.method, requestID: id)
                unresolvedWrites.removeValue(forKey: id)
            } catch {
                unresolvedWrites.removeValue(forKey: id)
                throw error
            }
        }
        _ = try await request("runtime.storage.flush", [:], mutation: true, owner: .flush)
        finishMutation(.flush)
    }

    public func close() async throws {
        if isClosed { return }
        let closing = UUID()
        sourceExecutionCloseOwners.insert(closing)
        defer { sourceExecutionCloseOwners.remove(closing) }
        let observations = sourceExecutionObservations.values.map(\.task)
        for task in observations { task.cancel() }
        for task in observations { await task.value }
        if isClosed { return }
        try drainUnresolvedReplies(importsOnly: true)
        // Do not destroy the runtime underneath an in-flight durable import/write.
        guard activeRequests.isEmpty, unresolvedWrites.values.allSatisfy({ $0.owner == .flush || $0.localV2Proof != nil }),
              !importInFlight, !recovering, !assetMutationInFlight else { throw ReaderLibraryError.busy }
        try await flush()
        guard activeRequests.isEmpty, unresolvedWrites.values.allSatisfy({ $0.localV2Proof != nil }), !importInFlight, !recovering, !assetMutationInFlight else { throw ReaderLibraryError.busy }
        isClosed = true
        for observer in downloadStatusObservers.values { observer.continuation.finish() }
        downloadStatusObservers.removeAll()
        client.destroy()
        unresolvedWrites.removeAll() // Remaining entries have durable v2 ACK proof; wrapper destruction retires their transports.
    }

    public func downloadStatusInvalidations(for book: ReaderBook) async -> AsyncStream<ReaderDownloadStatusInvalidation> {
        guard !isClosed else { return AsyncStream { $0.finish() } }
        let observerID = UUID()
        // These are coalescible wakeups, never a second queue of task facts.
        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            downloadStatusObservers[observerID] = (book.sourceId, book.bookId, continuation)
            continuation.onTermination = { [weak self] _ in
                Task { await self?.removeDownloadStatusObserver(observerID) }
            }
        }
    }

    func removeDownloadStatusObserver(_ observerID: UUID) {
        downloadStatusObservers.removeValue(forKey: observerID)
    }

    func downloadStatusIdentity(method: String, parameters: [String: Any],
                                        owner: PendingMutationOwner?, requestID: UInt64) -> ReaderDownloadStatusInvalidation? {
        guard method == "cache.book.prefetch", case .command(let operationID)? = owner,
              let sourceID = parameters["sourceId"] as? String, !sourceID.isEmpty,
              let bookID = parameters["bookId"] as? String, !bookID.isEmpty,
              let coreOperationID = parameters["operationId"] as? String, !coreOperationID.isEmpty,
              let sequence = parameters["sequence"] as? NSNumber,
              let range = parameters["chapterRange"] as? [UInt32], range.count == 2 else { return nil }
        return .init(sourceID: sourceID, bookID: bookID, operationID: operationID,
                     coreOperationID: coreOperationID, sequence: sequence.uint64Value, requestID: requestID,
                     method: method, chapterRange: range, phase: .submitted)
    }

    func invalidateDownloadStatus(_ identity: ReaderDownloadStatusInvalidation?,
                                          phase: ReaderDownloadStatusInvalidation.Phase) {
        guard let identity else { return }
        let event = identity.at(phase)
        for observer in downloadStatusObservers.values
        where observer.sourceID == event.sourceID && observer.bookID == event.bookID {
            observer.continuation.yield(event)
        }
    }

}


struct ReaderSourceExecutionStatus: Decodable {
    struct Snapshot: Decodable {
        let trackedMethods: [String]
        let requests: [ReaderSearchTraceEvent.CoreExecutionSummary]
        let evictedRetiredGenerationCount: UInt64
        let untrackedGenerationCount: UInt64
    }
    let sourceExecution: Snapshot
}

struct HostImportRecord: Codable {
    enum Phase: String, Codable {
        case preparing, persistAwaiting, persisted, shelfAwaiting, finalize, rollback, completed, rejected
        // An older Host must fail decoding these phases, never recover them as v1.
        case v2Preparing, v2AuthorityAwaiting, v2PersistAwaiting, v2Persisted, v2PublishAwaiting
        case v2FinalizeAwaiting, v2RollbackAwaiting, v2Terminal, v2NotAdmitted, v2Undispatched
    }
    let id: String
    let fileName: String
    let stagedName: String
    let hash: String
    var phase: Phase
    var rollbackToken: Data?
    var shelfParameters: Data?
    var rejection: StoredImportRejection? = nil
    var originalFailure: String? = nil
    var reprocessOperationID: String? = nil
    var reprocessInput: Data? = nil
    var reprocessResult: ReaderImportResult? = nil
    var reprocessFinalizationDispatched: Bool? = nil
    var protocolGeneration: UInt32? = nil
    var requiredCapability: String? = nil
    var localV2: HostLocalImportV2? = nil

    var hasReadableImportReceipt: Bool {
        if protocolGeneration == nil { return phase == .finalize }
        guard protocolGeneration == 2, requiredCapability == HostLocalImportV2.requiredCapability,
              rollbackToken == nil, shelfParameters == nil, let state = localV2, let binding = state.binding,
              binding.transactionId == id, binding.sourceId == "local", binding.bookId == "local:" + hash,
              binding.sourceSha256 == hash, binding.sourceBytes == state.sourceBytes, binding.format == state.format,
              phase == .v2FinalizeAwaiting || (phase == .v2Terminal && state.terminalStage == "finalize") else { return false }
        for stage in ["finalize", "rollback"] {
            if let raw = state.receipts[stage], let receipt = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
               receipt["outcome"] as? String == "rejected" { return false }
        }
        guard let receipt = state.receipts["publish"],
              let value = try? JSONSerialization.jsonObject(with: receipt) as? [String: Any] else { return false }
        return value["stage"] as? String == "publish" && value["outcome"] as? String == "applied"
            && !(value["semanticFingerprint"] as? String ?? "").isEmpty && !(value["ackFingerprint"] as? String ?? "").isEmpty
            && value["error"] is NSNull && (value["data"] as? [String: Any])?["created"] is Bool
    }
}

struct HostLocalImportV2: Codable {
    static let requiredCapability = "import.local.receipts.v2"
    let preview: Data
    let sourceBytes: UInt64
    let format: String
    var binding: LocalImportV2Binding? = nil
    var receipts: [String: Data] = [:]
    var terminalStage: String? = nil
    var settled = false
    var resourceOwner: ReaderImportStagingOwner? = nil
    var persistAttempts = 0
    var persistOutcomeWasUnknown = false
    var nonAdmission: LocalImportV2NonAdmission? = nil
}

struct LocalImportV2NonAdmission: Codable {
    let method: String
    let requestID: UInt64
    let parameters: Data
    let event: Data
}

struct LocalImportV2WireFailure: Error, LocalizedError {
    let method: String
    let requestID: UInt64
    let disposition: String
    let event: Data
    let underlying: ReaderLibraryError
    var errorDescription: String? { underlying.localizedDescription }
}

struct LocalImportV2Authority: Codable {
    let protocolGeneration: UInt32
    let baseSchemaVersion: UInt32
    let extensionSchema: UInt32
    let authorityEpoch: String
    let headSequence: UInt64
    let activeCount: UInt32
    let activeLimit: UInt32
}

struct LocalImportV2Binding: Codable, Equatable {
    let authorityEpoch: String
    let sequence: UInt64
    let transactionId: String
    let sourceId: String
    let bookId: String
    let sourceSha256: String
    let sourceBytes: UInt64
    let format: String
}

/// The original import has an authoritative compensation ACK. This is a
/// confirmed import failure, not a claim that the earlier mutation never ran.
public struct ReaderImportRollbackCompletion: Error, Sendable, LocalizedError {
    public let operationId: String
    public let originalFailure: String?
    public var errorDescription: String? { originalFailure }
}

/// Recovery may settle more than one original import while cleanup-only
/// records remain. Keep every Core operation identity so the Host can settle
/// each presentation item independently after a restart.
public struct ReaderImportRollbackCompletions: Error, Sendable, LocalizedError {
    public let completions: [ReaderImportRollbackCompletion]
    public init(completions: [ReaderImportRollbackCompletion]) { self.completions = completions }
    public var errorDescription: String? {
        completions.compactMap(\.errorDescription).joined(separator: "；")
    }
}

enum ImportMutationStage: Hashable { case persist, shelf, finalize, rollback, localV2Authority, localV2Settle }
struct LocalImportV2TransportProof {
    let binding: LocalImportV2Binding
    let stage: ImportMutationStage
    let receipt: Data?
}
enum PendingMutationOwner: Hashable {
    case importOperation(id: String, stage: ImportMutationStage)
    case progress(sourceId: String, bookId: String)
    case flush
    case command(String)
}
struct PendingMutation {
    let method: String
    let owner: PendingMutationOwner
    var terminal: Result<ReaderCoreEvent, ReaderCoreClientError>?
    let downloadStatusIdentity: ReaderDownloadStatusInvalidation?
    var queuedHostRequests: [ReaderCoreEvent] = []
    var seenHostOperations: Set<UInt64> = []
    var executingHostRequest: ReaderCoreEvent?
    var uncertainHostRequests: [ReaderCoreEvent] = []
    var lateHostHandledCount: Int = 0
    fileprivate var localV2RequestBinding: LocalImportV2Binding? = nil
    fileprivate var localV2Proof: LocalImportV2TransportProof? = nil
}
struct ReaderRequestDeadlineExceeded: Error {}

/// Observes the actual Core cancellation call. Returning from this call is
/// deliberately separate from its terminal event and from worker termination.
func cancelObservedRead(client: any ReaderCoreEventClient, requestID: UInt64,
                                searchTrace: ReaderSearchTraceBinding?) throws {
    searchTrace?.emit(.coreCancelAttempted)
    do {
        try client.cancel(requestId: requestID)
        searchTrace?.emit(.coreCancelReturned, outcome: .succeeded)
    } catch {
        searchTrace?.emit(.coreCancelReturned, outcome: .failure(error))
        throw error
    }
}

private final class ReaderReadHostDeadlineGate: @unchecked Sendable {
    private let lock = NSLock()
    private var finished = false
    private var continuation: CheckedContinuation<Void, Error>?
    private var hostTask: Task<Void, Never>?
    private var timerTask: Task<Void, Never>?
    private let cancelHostAction: @Sendable () -> Void

    init(cancelHost: @escaping @Sendable () -> Void) { self.cancelHostAction = cancelHost }

    func install(_ continuation: CheckedContinuation<Void, Error>) {
        let cancelled: Bool
        lock.lock()
        cancelled = finished
        if !cancelled { self.continuation = continuation }
        lock.unlock()
        if cancelled { continuation.resume(throwing: CancellationError()) }
    }

    func install(hostTask: Task<Void, Never>, timerTask: Task<Void, Never>) {
        let cancel: Bool
        lock.lock()
        cancel = finished
        if !cancel {
            self.hostTask = hostTask
            self.timerTask = timerTask
        }
        lock.unlock()
        if cancel {
            hostTask.cancel()
            timerTask.cancel()
        }
    }

    func hostFinished(_ result: Result<Void, Error>) { finish(result, cancelHost: false) }
    func timedOut() { finish(.failure(ReaderRequestDeadlineExceeded()), cancelHost: true) }
    func cancelled() { finish(.failure(CancellationError()), cancelHost: true) }

    func finish(_ result: Result<Void, Error>, cancelHost: Bool) {
        let continuation: CheckedContinuation<Void, Error>?
        let hostTask: Task<Void, Never>?
        let timerTask: Task<Void, Never>?
        lock.lock()
        guard !finished else { lock.unlock(); return }
        finished = true
        continuation = self.continuation
        hostTask = self.hostTask
        timerTask = self.timerTask
        self.continuation = nil
        self.hostTask = nil
        self.timerTask = nil
        lock.unlock()

        if cancelHost {
            cancelHostAction()
            hostTask?.cancel()
        }
        timerTask?.cancel()
        continuation?.resume(with: result)
    }
}

func awaitReadHostRequest(event: ReaderCoreEvent, requestID: UInt64,
                                 deadline: TimeInterval, transport: ReaderIOSHostTransport,
                                 client: ReaderCoreClient, timing: ReaderRequestTiming,
                                 searchTrace: ReaderSearchTraceBinding? = nil) async throws {
    let gate = ReaderReadHostDeadlineGate { transport.cancel(requestID: requestID) }
    do {
        try await withTaskCancellationHandler(operation: {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                gate.install(continuation)
                let hostTask = Task {
                    do {
                        try await transport.handle(event, client: client, cancellableRead: true, searchTrace: searchTrace)
                        gate.hostFinished(.success(()))
                    } catch {
                        gate.hostFinished(.failure(error))
                    }
                }
                let timerTask = Task {
                    while !Task.isCancelled && timing.now() < deadline { await timing.suspend() }
                    guard !Task.isCancelled else { return }
                    gate.timedOut()
                }
                gate.install(hostTask: hostTask, timerTask: timerTask)
            }
        }, onCancel: { gate.cancelled() })
    } catch is CancellationError {
        // The cancellation handler releases the Host worker, but the Core
        // read also needs its own cancellation receipt before this observer
        // leaves. Deadline handling already performs this in its caller.
        try? cancelObservedRead(client: client, requestID: requestID, searchTrace: searchTrace)
        throw CancellationError()
    }
}
struct StoredImportRejection: Codable {
    let code: String
    let message: String
    let retryable: Bool
    let reason: String?
    init?(_ error: Error) {
        guard let error = error as? ReaderLibraryError, case .core(let code, let message, let retryable, let reason) = error else { return nil }
        self.code = code; self.message = message; self.retryable = retryable; self.reason = reason
    }
    var error: ReaderLibraryError { .core(code: code, message: message, retryable: retryable, reason: reason) }
}
