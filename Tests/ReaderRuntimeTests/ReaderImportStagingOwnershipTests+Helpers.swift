import Foundation
import CryptoKit
import Darwin
import XCTest
import SQLite3
#if canImport(ReaderCoreClient)
import ReaderCoreClient
#endif
#if canImport(ReaderRuntime)
@testable import ReaderRuntime
#else
@testable import Reader
#endif

/// Private, unapplied candidate. Requires the unmodified Downloads original to
/// be provisioned into test-host Documents, as existing real-original methods do.
/// Mutations below touch only newly created test-owned copies, never that input.
@MainActor

enum StagingTestFailure: Error { case missingOriginalTerminal }

func stagingObject(_ bytes: Data) throws -> [String: Any] {
    try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
}
func stagingJSON(_ object: [String: Any]) throws -> Data {
    try JSONSerialization.data(withJSONObject: object, options: .sortedKeys)
}
func stagingBinding(_ journal: [String: Any]) throws -> [String: Any] {
    let state = try XCTUnwrap(journal["localV2"] as? [String: Any])
    return try XCTUnwrap(state["binding"] as? [String: Any])
}
func stagingStoredReceipt(_ journal: [String: Any], stage: String) throws -> Data {
    let state = try XCTUnwrap(journal["localV2"] as? [String: Any])
    let receipts = try XCTUnwrap(state["receipts"] as? [String: String])
    return try XCTUnwrap(Data(base64Encoded: try XCTUnwrap(receipts[stage])))
}
func stagingReceipt(_ event: ReaderCoreEvent, stage: String) throws -> [String: Any] {
    XCTAssertEqual(event.type, "result")
    let receipts = try XCTUnwrap(event.data?["receipts"] as? [[String: Any]])
    return try XCTUnwrap(receipts.first { $0["stage"] as? String == stage })
}
func stagingErrorDetails(_ event: ReaderCoreEvent) throws -> [String: Any] {
    let wire = try stagingObject(event.rawData)
    return try XCTUnwrap((wire["error"] as? [String: Any])?["details"] as? [String: Any])
}
func stagingCorruptOwnedPayload(_ capture: StagingHandoffCapture, sources: URL) throws {
    let owner = try JSONDecoder().decode(ReaderImportStagingOwner.self, from: try XCTUnwrap(capture.bytes))
    let writer = try FileHandle(forUpdating: sources.appendingPathComponent(".staging/" + owner.stagedName))
    defer { try? writer.close() }
    let first = try XCTUnwrap(try writer.read(upToCount: 1)?.first)
    try writer.seek(toOffset: 0); try writer.write(contentsOf: Data([first ^ 0xff])); try writer.synchronize()
}

@MainActor
final class StagingFixture {
    enum Original {
        case xianzi
        case gutenberg
    }

    let input: URL
    let original: Data
    let root: URL
    let sources: URL
    let client: StagingCoreGate
    let service: ReaderLibraryService
    init(original fixture: Original = .xianzi,
         observer: @escaping ReaderImportStagingObserver = { _, _ in },
         directorySync: @escaping @Sendable (URL) throws -> Void = { try ReaderImportStagingLease.synchronizeDirectory($0) }) throws {
        let documents = try XCTUnwrap(FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first)
        if fixture == .gutenberg {
            input = try ReaderLocalFormatsTests.originalURL(format: "txt", byteCount: 99_898,
                digest: "997442c1d041cc731d57bd164078a1dd6e98a5fe0eb9b6ec8b202edc3d0a5a38")
        } else {
            input = documents.appendingPathComponent("仙子请听我解释.txt")
        }
        original = try Data(contentsOf: input) // Absence fails; never XCTSkip or invented prose.
        guard fixture == .gutenberg || (original.count == 8_871_723 && Self.sha(original) == "aac01dbeb5e10710ee802466f077889f5b83d27db70a69e68a33af9ac51658a5") else {
            throw ReaderLibraryError.invalidResponse("real original fixture identity")
        }
        root = FileManager.default.temporaryDirectory.appendingPathComponent("ReaderImportOwner-" + UUID().uuidString)
        sources = root.appendingPathComponent("Sources")
        client = try StagingCoreGate(storage: root.appendingPathComponent("Core"))
        service = try ReaderLibraryService(storageURL: root.appendingPathComponent("Core"), sourceURL: sources,
            client: client, timing: client.timing, importStagingObserver: observer, importSourceDirectorySync: directorySync)
    }
    func copyInput(_ name: String) throws -> URL {
        let url = root.appendingPathComponent(name)
        try FileManager.default.copyItem(at: input, to: url)
        XCTAssertEqual(try Data(contentsOf: url), original)
        return url
    }
    func assertOriginalPreserved() throws { XCTAssertEqual(try Data(contentsOf: input), original) }
    var stableSource: URL { sources.appendingPathComponent(Self.sha(original) + ".source") }
    func reopen(observer: @escaping ReaderImportStagingObserver = { _, _ in }) throws -> (StagingCoreGate, ReaderLibraryService) {
        let core = root.appendingPathComponent("Core")
        let gate = try StagingCoreGate(storage: core)
        let reopened = try ReaderLibraryService(storageURL: core, sourceURL: sources, client: gate,
            timing: gate.timing, importStagingObserver: observer)
        return (gate, reopened)
    }
    /// Explicit compatibility producer, not a normal import route or an old-App
    /// migration claim. Every v1 business value comes from this real Core.
    func produceLegacyShelfAwaiting() async throws {
        let stage = sources.appendingPathComponent(".staging")
        let lease = try ReaderImportStagingLease(stagingURL: stage)
        defer { lease.release() }
        var owner = try lease.copy(input, selection: UUID().uuidString.lowercased(), cancellation: ReaderImportCopyCancellation())
        let payload = lease.payloadURL(owner), hash = try XCTUnwrap(owner.sha256), id = owner.transactionID
        let parsedData = try await service.request("import.parse", ["kind": "localBook", "input": [
            "bookId": "local:" + hash, "fileName": input.lastPathComponent, "filePath": payload.path,
            "title": input.deletingPathExtension().lastPathComponent]], timeout: 120)
        let parsed = try XCTUnwrap(JSONSerialization.jsonObject(with: parsedData) as? [String: Any])
        try lease.parsed(owner)
        var journal: [String: Any] = ["id": id, "fileName": input.lastPathComponent,
            "stagedName": owner.stagedName, "hash": hash, "phase": "persistAwaiting"]
        let journalURL = sources.appendingPathComponent(".operations/" + id + ".json")
        try ReaderImportStagingLease.writeDurably(JSONSerialization.data(withJSONObject: journal), to: journalURL)
        owner = try lease.handoff(owner)
        let persistedData = try await service.request("import.persist", ["transactionId": id, "parsed": parsed],
            mutation: true, timeout: 120, owner: .importOperation(id: id, stage: .persist))
        let persisted = try XCTUnwrap(JSONSerialization.jsonObject(with: persistedData) as? [String: Any])
        let token = try XCTUnwrap(persisted["rollbackToken"] as? [String: Any])
        let result = try XCTUnwrap(persisted["persisted"] as? [String: Any])
        let local = try XCTUnwrap(result["data"] as? [String: Any])
        let metadata = try XCTUnwrap(local["book"] as? [String: Any])
        XCTAssertEqual((token["token"] as? [String: Any])?["transactionId"] as? String, id)
        var shelf: [String: Any] = ["sourceId": "local", "bookId": "local:" + hash,
            "title": metadata["title"] as? String ?? "", "author": metadata["author"] as? String ?? "", "requireReadable": true]
        for key in ["coverUrl", "intro", "kind"] { if let value = metadata[key] { shelf[key] = value } }
        journal["rollbackToken"] = try JSONSerialization.data(withJSONObject: token).base64EncodedString()
        journal["shelfParameters"] = try JSONSerialization.data(withJSONObject: shelf).base64EncodedString()
        journal["phase"] = "persisted"
        try ReaderImportStagingLease.writeDurably(JSONSerialization.data(withJSONObject: journal), to: journalURL)
        await service.finishMutation(.importOperation(id: id, stage: .persist))
        let stable = sources.appendingPathComponent(hash + ".source")
        XCTAssertFalse(FileManager.default.fileExists(atPath: stable.path))
        let identity = try stagingFileIdentity(payload)
        try ReaderImportStagingLease.moveExclusively(payload, to: stable)
        owner.createdSource = .init(name: stable.lastPathComponent, identity: identity)
        try lease.recordCreatedSource(owner)
        try ReaderImportStagingLease.synchronizeDirectory(sources)
        try ReaderImportStagingLease.synchronizeDirectory(stage)
        journal["phase"] = "shelfAwaiting"
        try ReaderImportStagingLease.writeDurably(JSONSerialization.data(withJSONObject: journal), to: journalURL)
        _ = try await service.request("bookshelf.add", shelf, mutation: true, owner: .importOperation(id: id, stage: .shelf))
        XCTFail("This compatibility seam must hold the real original shelf ACK")
    }
    // Explicit test-only metadata fault, confined to this fixture's private DB.
    // No receipt/head/journal/body or shared production database is edited.
    nonisolated func bookMetadata(_ bookID: String) throws -> Data {
        try withMetadataDB { db in
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, "SELECT book_json FROM books WHERE book_id = ?1", -1, &statement, nil) == SQLITE_OK else { throw CocoaError(.fileReadUnknown) }
            defer { sqlite3_finalize(statement) }
            try bindText(Data(bookID.utf8), to: 1, statement: statement)
            guard sqlite3_step(statement) == SQLITE_ROW, let bytes = sqlite3_column_blob(statement, 0) else { throw CocoaError(.fileReadUnknown) }
            let value = Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, 0)))
            guard sqlite3_step(statement) == SQLITE_DONE else { throw CocoaError(.fileReadUnknown) }
            return value
        }
    }
    nonisolated func replaceBookMetadata(_ bookID: String, expected: Data, replacement: Data) throws {
        try withMetadataDB { db in
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, "UPDATE books SET book_json = ?1 WHERE book_id = ?2 AND book_json = ?3", -1, &statement, nil) == SQLITE_OK else { throw CocoaError(.fileWriteUnknown) }
            defer { sqlite3_finalize(statement) }
            try bindText(replacement, to: 1, statement: statement)
            try bindText(Data(bookID.utf8), to: 2, statement: statement)
            try bindText(expected, to: 3, statement: statement)
            guard sqlite3_step(statement) == SQLITE_DONE, sqlite3_changes(db) == 1 else { throw CocoaError(.fileWriteUnknown) }
        }
        XCTAssertEqual(try bookMetadata(bookID), replacement)
    }
    nonisolated func tocPayload(_ bookID: String) throws -> Data {
        try withMetadataDB { db in
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, "SELECT payload FROM cache WHERE key = ?1", -1, &statement, nil) == SQLITE_OK else { throw CocoaError(.fileReadUnknown) }
            defer { sqlite3_finalize(statement) }
            try bindText(Data(("local_book.v1.toc:" + bookID).utf8), to: 1, statement: statement)
            guard sqlite3_step(statement) == SQLITE_ROW, sqlite3_column_type(statement, 0) == SQLITE_TEXT else { throw CocoaError(.fileReadUnknown) }
            let count = Int(sqlite3_column_bytes(statement, 0))
            let value = count == 0 ? Data() : Data(bytes: try XCTUnwrap(sqlite3_column_blob(statement, 0)), count: count)
            guard sqlite3_step(statement) == SQLITE_DONE else { throw CocoaError(.fileReadUnknown) }
            return value
        }
    }
    nonisolated func replaceTOCPayload(_ bookID: String, expected: Data, replacement: Data) throws {
        try withMetadataDB { db in
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, "UPDATE cache SET payload = ?1 WHERE key = ?2 AND payload = ?3", -1, &statement, nil) == SQLITE_OK else { throw CocoaError(.fileWriteUnknown) }
            defer { sqlite3_finalize(statement) }
            try bindText(replacement, to: 1, statement: statement)
            try bindText(Data(("local_book.v1.toc:" + bookID).utf8), to: 2, statement: statement)
            try bindText(expected, to: 3, statement: statement)
            guard sqlite3_step(statement) == SQLITE_DONE, sqlite3_changes(db) == 1 else { throw CocoaError(.fileWriteUnknown) }
        }
        XCTAssertEqual(try tocPayload(bookID), replacement)
    }
    nonisolated private func withMetadataDB<T>(_ action: (OpaquePointer) throws -> T) throws -> T {
        let ownedRoot = root.resolvingSymlinksInPath().standardizedFileURL
        let directory = root.appendingPathComponent("Core").resolvingSymlinksInPath().standardizedFileURL
        let url = directory.appendingPathComponent("reader-core.sqlite3").standardizedFileURL
        guard root.lastPathComponent.hasPrefix("ReaderImportOwner-"), url.deletingLastPathComponent() == directory,
              ownedRoot.deletingLastPathComponent() == FileManager.default.temporaryDirectory.resolvingSymlinksInPath().standardizedFileURL,
              directory.deletingLastPathComponent() == ownedRoot,
              url.resolvingSymlinksInPath() == url else { throw CocoaError(.fileReadNoPermission) }
        var db: OpaquePointer?
        guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK, let db else {
            if let db { sqlite3_close(db) }; throw CocoaError(.fileReadUnknown)
        }
        defer { sqlite3_close(db) }
        sqlite3_busy_timeout(db, 1_000)
        return try action(db)
    }
    nonisolated private func bindText(_ value: Data, to index: Int32, statement: OpaquePointer?) throws {
        guard value.count <= Int(Int32.max), let text = String(data: value, encoding: .utf8) else { throw CocoaError(.fileReadInapplicableStringEncoding) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        let status = text.withCString { bytes in
            sqlite3_bind_text(statement, index, bytes, Int32(value.count), transient)
        }
        guard status == SQLITE_OK else { throw CocoaError(.fileWriteUnknown) }
    }
    func stagePayloads() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: sources.appendingPathComponent(".staging").path).filter { $0.hasSuffix(".source") }.sorted()
    }
    func ownerReceipts() throws -> [String] {
        let directory = sources.appendingPathComponent(".staging/.owners")
        guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
        return try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.hasSuffix(".json") }.sorted()
    }
    func businessJournals() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: sources.appendingPathComponent(".operations"), includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
    }
    func onlyBusinessJournal() throws -> URL {
        let files = try businessJournals()
        XCTAssertEqual(files.count, 1)
        return try XCTUnwrap(files.first)
    }
    func cleanUp() { client.release(); client.destroy(); try? FileManager.default.removeItem(at: root) }
    nonisolated static func sha(_ bytes: Data) -> String { SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() }
}

func stagingFileIdentity(_ url: URL) throws -> ReaderImportStagingOwner.FileIdentity {
    var value = stat()
    guard lstat(url.path, &value) == 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
    guard (value.st_mode & S_IFMT) == S_IFREG else { throw ReaderLibraryError.invalidResponse("expected owned regular file") }
    return .init(value)
}

final class StagingDirectorySyncFault: @unchecked Sendable {
    let lock = NSLock()
    var target: URL?
    var failures = 0
    var registrations = 0
    var failureCount: Int { lock.lock(); defer { lock.unlock() }; return failures }
    var registeredCount: Int { lock.lock(); defer { lock.unlock() }; return registrations }
    func failOnce(in url: URL) { lock.lock(); target = url.standardizedFileURL; lock.unlock() }
    func observe(_ point: ReaderImportStagingCheckpoint, url: URL) throws {
        if point == .retainedSourceRegistered { lock.lock(); registrations += 1; lock.unlock() }
    }
    func synchronize(_ url: URL) throws {
        lock.lock()
        let fail = target == url.standardizedFileURL && failures == 0
        if fail { failures += 1 }
        lock.unlock()
        if fail { throw NSError(domain: NSPOSIXErrorDomain, code: Int(EIO)) }
        try ReaderImportStagingLease.synchronizeDirectory(url)
    }
}

final class StagingCopyCancellationGate: @unchecked Sendable {
    let condition = NSCondition()
    let reached: @Sendable () -> Void
    var arrived = false
    var released = false
    var chunks = 0
    var sourceCloses: [Bool] = []
    var payloadCloses: [Bool] = []
    init(reached: @escaping @Sendable () -> Void) { self.reached = reached }
    var didReach: Bool { condition.lock(); defer { condition.unlock() }; return arrived }
    var firstChunkCount: Int { condition.lock(); defer { condition.unlock() }; return chunks }
    var closedSourceResults: [Bool] { condition.lock(); defer { condition.unlock() }; return sourceCloses }
    var closedPayloadResults: [Bool] { condition.lock(); defer { condition.unlock() }; return payloadCloses }
    func observe(_ point: ReaderImportStagingCheckpoint, url: URL) throws {
        condition.lock(); defer { condition.unlock() }
        switch point {
        case .payloadBound:
            arrived = true
            reached()
            while !released { condition.wait() }
        case .firstChunkWritten: chunks += 1
        case .sourceDescriptorClosed(let succeeded): sourceCloses.append(succeeded)
        case .payloadDescriptorClosed(let succeeded): payloadCloses.append(succeeded)
        default: break
        }
    }
    func release() { condition.lock(); released = true; condition.broadcast(); condition.unlock() }
}

final class StagingFault: @unchecked Sendable {
    let lock = NSLock()
    var value = 0
    var count: Int { lock.lock(); defer { lock.unlock() }; return value }
    func didRun() { lock.lock(); value += 1; lock.unlock() }
}

final class StagingJournalCapture: @unchecked Sendable {
    enum Captured: Error { case stop }
    let lock = NSLock()
    let point: ReaderImportStagingCheckpoint
    var shouldStop: Bool
    var captured: Data?
    init(point: ReaderImportStagingCheckpoint, stopOnce: Bool = false) { self.point = point; shouldStop = stopOnce }
    var bytes: Data? { lock.lock(); defer { lock.unlock() }; return captured }
    func observe(_ point: ReaderImportStagingCheckpoint, url: URL) throws {
        guard point == self.point else { return }
        let originalJournal = try Data(contentsOf: url)
        lock.lock(); captured = originalJournal; let stop = shouldStop; shouldStop = false; lock.unlock()
        if stop { throw Captured.stop }
    }
}

final class StagingMetadataCapture: @unchecked Sendable {
    var bookID: String?
    var original: Data?
    var changed: Data?
    func change(_ fixture: StagingFixture) throws {
        let id = "local:" + StagingFixture.sha(fixture.original)
        let bytes = try fixture.bookMetadata(id)
        var value = try stagingObject(bytes)
        value["title"] = (try XCTUnwrap(value["title"] as? String)) + " [owned metadata conflict]"
        let replacement = try stagingJSON(value)
        try fixture.replaceBookMetadata(id, expected: bytes, replacement: replacement)
        bookID = id; original = bytes; changed = replacement
    }
    func restore(_ fixture: StagingFixture) throws {
        try fixture.replaceBookMetadata(XCTUnwrap(bookID), expected: XCTUnwrap(changed), replacement: XCTUnwrap(original))
    }
}

final class StagingTOCCapture: @unchecked Sendable {
    var bookID: String?
    var original: Data?
    func change(_ fixture: StagingFixture) throws {
        let id = "local:" + StagingFixture.sha(fixture.original)
        let bytes = try fixture.tocPayload(id)
        XCTAssertFalse(bytes.isEmpty)
        guard !bytes.isEmpty else { throw CocoaError(.fileReadUnknown) }
        try fixture.replaceTOCPayload(id, expected: bytes, replacement: Data())
        bookID = id; original = bytes
    }
    func restore(_ fixture: StagingFixture) throws {
        try fixture.replaceTOCPayload(XCTUnwrap(bookID), expected: Data(), replacement: XCTUnwrap(original))
        try assertRestored(fixture)
    }
    func assertRestored(_ fixture: StagingFixture) throws {
        XCTAssertEqual(try fixture.tocPayload(XCTUnwrap(bookID)), try XCTUnwrap(original))
    }
}

final class StagingCrashSnapshot: @unchecked Sendable {
    enum Captured: Error { case stop }
    let point: ReaderImportStagingCheckpoint
    private(set) var sources: URL?
    private(set) var payload: URL?
    private(set) var receipt: URL?
    init(point: ReaderImportStagingCheckpoint) { self.point = point }
    func capture(_ point: ReaderImportStagingCheckpoint, payload original: URL) throws {
        guard point == self.point else { return }
        let snapshot = original.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("CrashSources-" + UUID().uuidString)
        let stage = snapshot.appendingPathComponent(".staging", isDirectory: true)
        let owners = stage.appendingPathComponent(".owners", isDirectory: true)
        try FileManager.default.createDirectory(at: owners, withIntermediateDirectories: true)
        let ownerName = original.deletingPathExtension().lastPathComponent + ".json"
        let sourceReceipt = original.deletingLastPathComponent().appendingPathComponent(".owners/" + ownerName)
        let capturedReceipt = owners.appendingPathComponent(ownerName)
        let capturedPayload = stage.appendingPathComponent(original.lastPathComponent)
        try Data(contentsOf: sourceReceipt).write(to: capturedReceipt, options: .atomic)
        try FileManager.default.linkItem(at: original, to: capturedPayload)
        sources = snapshot; payload = capturedPayload; receipt = capturedReceipt
        throw Captured.stop
    }
    func cleanUp() { if let sources { try? FileManager.default.removeItem(at: sources) } }
}

final class StagingHandoffCapture: @unchecked Sendable {
    private(set) var url: URL?
    private(set) var bytes: Data?
    func capture(_ point: ReaderImportStagingCheckpoint, payload: URL) throws {
        guard point == .handedOff else { return }
        let name = payload.deletingPathExtension().lastPathComponent + ".json"
        let receipt = payload.deletingLastPathComponent().appendingPathComponent(".owners/" + name)
        url = receipt; bytes = try Data(contentsOf: receipt)
    }
}

/// The actual pinned Core executes every command. Only one original terminal is
/// retained, then released; no response body, book text or ACK is synthesized.
final class StagingCoreGate: ReaderCoreEventClient, @unchecked Sendable {
    let native: ReaderCoreClient
    let lock = NSLock()
    struct SentRequest { let requestID: UInt64; let parameters: Data }
    var counts: [String: Int] = [:]
    var methods: [UInt64: String] = [:]
    var requests: [String: SentRequest] = [:]
    var latestRequests: [String: SentRequest] = [:]
    var terminals: [String: Data] = [:]
    var terminalsByRequest: [UInt64: Data] = [:]
    var heldMethod: String?
    var heldID: UInt64?
    var observedCancelIDs: [UInt64] = []
    var held: Result<ReaderCoreEvent, ReaderCoreClientError>?
    var ready = false
    var advancesDeadline = false
    var clock: TimeInterval = 0
    var deferredMethod: String?
    var deferredSend: (method: String, id: UInt64, params: [String: Any])?
    var deferredDeadlineAdvanced = false
    var beforeSend: [String: () throws -> Void] = [:]
    var nativeCounts: [String: Int] = [:]
    var directID: UInt64 = 8_000_000
    var onHeld: (@Sendable () -> Void)?
    init(storage: URL) throws {
        try FileManager.default.createDirectory(at: storage, withIntermediateDirectories: true)
        native = try ReaderCoreClient(configJSON: JSONSerialization.data(withJSONObject: ["dataDirectory": storage.path]))
    }
    var timing: ReaderRequestTiming { .init(now: { self.now }, suspend: { await Task.yield() }) }
    var now: TimeInterval { lock.lock(); defer { lock.unlock() }; return ProcessInfo.processInfo.systemUptime + clock }
    var hasHeldTerminal: Bool { lock.lock(); defer { lock.unlock() }; return held != nil }
    var heldRequestID: UInt64? { lock.lock(); defer { lock.unlock() }; return heldID }
    var cancelRequestIDs: [UInt64] { lock.lock(); defer { lock.unlock() }; return observedCancelIDs }
    func count(_ name: String) -> Int { lock.lock(); defer { lock.unlock() }; return counts[name, default: 0] }
    func nativeCount(_ name: String) -> Int { lock.lock(); defer { lock.unlock() }; return nativeCounts[name, default: 0] }
    func beforeFirstSend(_ method: String, action: @escaping () throws -> Void) { lock.lock(); beforeSend[method] = action; lock.unlock() }
    func deferFirstNativeSend(_ method: String) { lock.lock(); deferredMethod = method; lock.unlock() }
    func deliverDeferredOriginal() throws {
        lock.lock(); defer { lock.unlock() }
        guard let original = deferredSend else { throw ReaderLibraryError.invalidResponse("no deferred original") }
        _ = try native.send(method: original.method, requestId: original.id, params: original.params)
        nativeCounts[original.method, default: 0] += 1
        deferredSend = nil
    }
    func directRequest(_ method: String, params: [String: Any]) throws -> ReaderCoreEvent {
        lock.lock(); directID += 1; let id = directID; lock.unlock()
        return try native.request(method: method, requestId: id, params: params, timeout: 10)
    }
    func originalRequest(_ method: String) -> SentRequest? { lock.lock(); defer { lock.unlock() }; return requests[method] }
    func lastRequest(_ method: String) -> SentRequest? { lock.lock(); defer { lock.unlock() }; return latestRequests[method] }
    func originalTerminal(_ method: String) throws -> ReaderCoreEvent? {
        lock.lock(); let bytes = terminals[method]; lock.unlock()
        return try bytes.map { try ReaderCoreEvent(data: $0) }
    }
    func terminal(requestID: UInt64) throws -> ReaderCoreEvent? {
        lock.lock(); let bytes = terminalsByRequest[requestID]; lock.unlock()
        return try bytes.map { try ReaderCoreEvent(data: $0) }
    }
    func hold(_ method: String, advanceObserverDeadline: Bool) {
        lock.lock(); defer { lock.unlock() }
        heldMethod = method; advancesDeadline = advanceObserverDeadline
    }
    func release() { lock.lock(); ready = true; lock.unlock() }
    @discardableResult
    func send(method: String, requestId: UInt64, params: [String: Any]) throws -> UInt64 {
        lock.lock(); let hook = beforeSend.removeValue(forKey: method); lock.unlock()
        try hook?()
        lock.lock(); defer { lock.unlock() }
        if method == deferredMethod, deferredSend == nil {
            deferredMethod = nil; deferredSend = (method, requestId, params)
            counts[method, default: 0] += 1; methods[requestId] = method
            requests[method] = .init(requestID: requestId, parameters: try JSONSerialization.data(withJSONObject: params, options: .sortedKeys))
            latestRequests[method] = requests[method]
            return requestId // Transport delivery is deferred; no Core result is invented.
        }
        let id = try native.send(method: method, requestId: requestId, params: params)
        nativeCounts[method, default: 0] += 1
        counts[method, default: 0] += 1
        methods[requestId] = method
        latestRequests[method] = .init(requestID: requestId, parameters: try JSONSerialization.data(withJSONObject: params, options: .sortedKeys))
        if requests[method] == nil {
            requests[method] = .init(requestID: requestId, parameters: try JSONSerialization.data(withJSONObject: params, options: [.sortedKeys]))
        }
        if method == heldMethod && heldID == nil { heldID = requestId }
        return id
    }
    func pollEvent(requestId: UInt64) -> Result<ReaderCoreEvent, ReaderCoreClientError>? {
        lock.lock(); defer { lock.unlock() }
        if deferredSend?.id == requestId {
            if !deferredDeadlineAdvanced { clock += 200; deferredDeadlineAdvanced = true }
            return nil
        }
        guard requestId == heldID else {
            let result = native.pollEvent(requestId: requestId)
            if case .success(let event)? = result, ["result", "error"].contains(event.type), let method = methods[requestId] {
                terminals[method] = event.rawData
                if let terminalID = event.requestId { terminalsByRequest[terminalID] = event.rawData }
            }
            return result
        }
        if held == nil, let event = native.pollEvent(requestId: requestId) {
            if case .success(let value) = event, ["result", "error"].contains(value.type) {
                held = event
                if let terminalID = value.requestId { terminalsByRequest[terminalID] = value.rawData }
                if let method = methods[requestId] { terminals[method] = value.rawData }
                if advancesDeadline { clock += 200 }
                onHeld?()
            } else { return event }
        }
        guard ready, let terminal = held else { return nil }
        held = nil; heldID = nil; heldMethod = nil; ready = false
        return terminal
    }
    func retireReadRequest(requestId: UInt64) { lock.lock(); defer { lock.unlock() }; native.retireReadRequest(requestId: requestId) }
    func cancel(requestId: UInt64) throws {
        lock.lock(); defer { lock.unlock() }
        try native.cancel(requestId: requestId)
        observedCancelIDs.append(requestId)
    }
    func destroy() { lock.lock(); defer { lock.unlock() }; native.destroy() }
}
