import Foundation

extension ReaderLibraryService {
func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
    do { return try JSONDecoder().decode(type, from: data) }
    catch { throw ReaderLibraryError.invalidResponse(String(describing: type)) }
}

func responseData(_ reply: Result<ReaderCoreEvent, ReaderCoreClientError>, method: String,
                          requestID: UInt64) throws -> Data {
    let event = try reply.get()
    guard event.requestId == requestID else { throw ReaderLibraryError.invalidResponse("reply request identity") }
    if event.type == "error" {
        let error = event.coreError
        // Older binding projections expose code/message/retryability but
        // may omit structured details from the typed error dictionary.
        // The raw event is the authoritative wire record for stable
        // categories such as CACHE_MISSING.
        let details = Self.coreErrorDetails(from: event)
        if details?["originalPending"] as? Bool == true { throw ReaderCoreOriginalOperationPending() }
        // Core uses `category` for stable product-level outcomes such as
        // CACHE_MISSING and NETWORK_ENVIRONMENT. Preserve it when a
        // lower-level reason is absent so Host/UI can distinguish a
        // missing offline body from a retryable network failure without
        // parsing localized error messages.
        let reason = details?["reason"] as? String ?? details?["category"] as? String
        let failure = ReaderLibraryError.core(code: error?.code ?? "INTERNAL", message: error?.message ?? "",
            retryable: error?.retryable ?? false, reason: reason)
        if ["authority", "persist", "publish", "finalize", "rollback", "query", "settle"].contains(where: { method == "import.local.\($0).v2" }),
           let disposition = details?["localImportDisposition"] as? String, ["nonAdmitted", "unknown"].contains(disposition) {
            throw LocalImportV2WireFailure(method: method, requestID: requestID, disposition: disposition,
                event: event.rawData, underlying: failure)
        }
        throw failure
    }
    guard event.type == "result", let data = event.data else { throw ReaderLibraryError.invalidResponse(method) }
    return try JSONSerialization.data(withJSONObject: data)
}

private static func coreErrorDetails(from event: ReaderCoreEvent) -> [String: Any]? {
    if let details = event.error?["details"] as? [String: Any] { return details }
    guard let object = try? JSONSerialization.jsonObject(with: event.rawData) as? [String: Any] else { return nil }
    if let details = object["details"] as? [String: Any] { return details }
    return (object["error"] as? [String: Any])?["details"] as? [String: Any]
}

func progressReceipt(_ data: Data, for book: ReaderBook) throws -> ReaderProgressSnapshot {
    struct Receipt: Decodable { let stored: Bool; let progressRevision: String? }
    let receipt = try decode(Receipt.self, data)
    let progress = try decode(ReaderProgress.self, data)
    guard receipt.stored, let revision = receipt.progressRevision, !revision.isEmpty,
          progress.sourceId == book.sourceId, progress.bookId == book.bookId else {
        throw ReaderLibraryError.invalidResponse("progress receipt identity")
    }
    return ReaderProgressSnapshot(found: true, progressRevision: revision, progress: progress)
}

/// Shared by the immediate and late persist paths. This is the original
/// persist response, never reconstructed from bookshelf/progress reads.
private func applyPersistedReceipt(_ data: Data, record: inout HostImportRecord) throws -> [String: Any] {
    let persisted = try object(data)
    guard let token = persisted["rollbackToken"] as? [String: Any], token["kind"] as? String == "localBook",
          let tokenBody = token["token"] as? [String: Any], tokenBody["transactionId"] as? String == record.id,
          let value = persisted["persisted"] as? [String: Any], value["kind"] as? String == "localBook",
          let local = value["data"] as? [String: Any], let metadata = local["book"] as? [String: Any] else {
        throw ReaderLibraryError.invalidResponse("original import.persist receipt")
    }
    var shelf: [String: Any] = ["sourceId": "local", "bookId": "local:" + record.hash,
                              "title": metadata["title"] as? String ?? "",
                              "author": metadata["author"] as? String ?? "", "requireReadable": true]
    for key in ["coverUrl", "intro", "kind"] { if let value = metadata[key] { shelf[key] = value } }
    record.rollbackToken = try JSONSerialization.data(withJSONObject: token)
    if record.reprocessOperationID != nil {
        record.shelfParameters = nil
        record.phase = .finalize
        try writeRecord(record)
        return local
    }
    record.shelfParameters = try JSONSerialization.data(withJSONObject: shelf)
    record.phase = .persisted
    try writeRecord(record)
    return local
}

func finishMutation(_ owner: PendingMutationOwner) {
    for id in unresolvedWrites.keys.filter({ unresolvedWrites[$0]?.owner == owner }) {
        unresolvedWrites.removeValue(forKey: id)
    }
}

private func hasPendingImport(_ recordID: String) -> Bool {
    unresolvedWrites.values.contains { pending in
        if pending.localV2Proof != nil { return false }
        if case .importOperation(let id, _) = pending.owner { return id == recordID }
        return false
    }
}

/// pollEvent consumes an event. Retain it first, then retire it only after
/// its original owner has durably applied the corresponding phase.
func drainUnresolvedReplies(owner: PendingMutationOwner? = nil, importsOnly: Bool = false,
                           resourceLease: ReaderImportStagingLease? = nil) throws {
    for id in unresolvedWrites.keys.sorted() {
        guard !activeRequests.contains(id), var pending = unresolvedWrites[id] else { continue }
        if let owner, pending.owner != owner { continue }
        if importsOnly {
            guard case .importOperation = pending.owner else { continue }
        }
        if pending.terminal == nil, let reply = client.pollEvent(requestId: id), case .success(let event) = reply {
            if event.type == "host.request" {
                queuePendingHostRequest(event, requestID: id)
                pending = unresolvedWrites[id] ?? pending
            } else if event.requestId == id, ["result", "error"].contains(event.type) {
                pending.terminal = reply
                unresolvedWrites[id] = pending
                invalidateDownloadStatus(pending.downloadStatusIdentity, phase: .terminal)
                hostTransport?.finish(requestID: id)
            }
        }
        if pending.terminal == nil { startPendingHostPump(requestID: id) }
        if pending.localV2Proof != nil {
            if let terminal = pending.terminal {
                try validateLocalV2Transport(terminal, pending: pending, requestID: id)
                unresolvedWrites.removeValue(forKey: id)
            }
            continue
        }
        guard case .importOperation(let recordID, let stage) = pending.owner,
              let terminal = pending.terminal,
              var record = try records().first(where: { $0.id == recordID }) else { continue }
        if record.protocolGeneration != nil {
            guard record.protocolGeneration == 2 else { continue }
            do {
                let data = try responseData(terminal, method: pending.method, requestID: id)
                switch stage {
                case .localV2Authority: try applyLocalV2Authority(data, record: &record)
                case .localV2Settle: try applyLocalV2Settlement(data, record: &record)
                case .persist, .shelf, .finalize, .rollback:
                    let name = stage == .shelf ? "publish" : stage == .persist ? "persist" : stage == .finalize ? "finalize" : "rollback"
                    try applyLocalV2Snapshot(data, record: &record, expectedStage: name)
                }
                try confirmLocalV2Transports(record, stage: stage)
            } catch {
                if case .success(let event) = terminal, event.requestId == id, event.type == "error" {
                    // This envelope ended, but it is not a stored business
                    // rejection. Keep the journal and query its old binding.
                    unresolvedWrites.removeValue(forKey: id)
                } else { throw error }
            }
            continue
        }
        let data: Data
        do { data = try responseData(terminal, method: pending.method, requestID: id) }
        catch {
            // Unknown post-dispatch failures remain unresolved. An explicit
            // rejection is applied to the original import, never to a read.
            guard !isUnknownOutcome(error) else { continue }
            if stage == .persist {
                if record.reprocessOperationID != nil {
                    record.phase = .rejected
                    record.rejection = StoredImportRejection(error)
                    record.originalFailure = error.localizedDescription
                    try writeRecord(record)
                    unresolvedWrites.removeValue(forKey: id)
                    throw error
                }
                try retireImportResources(record, authority: .persistRejected, using: resourceLease)
                try removeRecord(recordID)
                liveImportResources.removeValue(forKey: recordID)
                unresolvedWrites.removeValue(forKey: id)
                throw error
            }
            if stage == .shelf {
                record.phase = .rollback
                record.rejection = StoredImportRejection(error)
                try writeRecord(record)
            }
            unresolvedWrites.removeValue(forKey: id)
            continue
        }
        switch stage {
        case .persist:
            _ = try applyPersistedReceipt(data, record: &record)
        case .shelf:
            struct ShelfReceipt: Decodable { let created: Bool }
            _ = try decode(ShelfReceipt.self, data)
            record.phase = .finalize
            try writeRecord(record)
        case .finalize, .rollback:
            try validateImportTerminal(data, record: record, stage: stage)
            if record.reprocessOperationID != nil {
                guard stage == .finalize, record.reprocessResult != nil else {
                    throw ReaderLibraryError.invalidResponse("reprocess completion receipt")
                }
                record.phase = .completed
                try writeRecord(record)
            } else {
                try retireImportResources(record, authority: stage == .rollback ? .rolledBack : .finalized, using: resourceLease)
                try removeRecord(recordID)
                liveImportResources.removeValue(forKey: recordID)
            }
        case .localV2Authority, .localV2Settle:
            throw ReaderLibraryError.invalidResponse("v2 transport cannot enter legacy recovery")
        }
        unresolvedWrites.removeValue(forKey: id)
        if stage == .rollback { throw rollbackCompletion(record) }
    }
}

private func rollbackCompletion(_ record: HostImportRecord) -> ReaderImportRollbackCompletion {
    let failure = record.rejection?.error.localizedDescription ?? record.originalFailure
    return ReaderImportRollbackCompletion(operationId: record.id, originalFailure: failure)
}

private func validateImportTerminal(_ data: Data, record: HostImportRecord, stage: ImportMutationStage) throws {
    let receipt = try object(data)
    let body = receipt["data"] as? [String: Any]
    let flag = stage == .finalize ? "finalized" : "restored"
    let identityField = stage == .finalize ? "bookId" : "book_id"
    guard receipt["kind"] as? String == "localBook", body?[identityField] as? String == "local:" + record.hash,
          body?[flag] as? Bool == true else { throw ReaderLibraryError.invalidResponse("original import terminal receipt") }
}

func object(_ data: Data) throws -> [String: Any] {
    guard let value = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        throw ReaderLibraryError.invalidResponse("object")
    }
    return value
}

/// Only explicit Core admission/validation rejections prove no mutation was
/// accepted. INTERNAL, timeout, I/O and fresh read success prove neither side.
public static func isDefiniteMutationRejection(_ error: Error) -> Bool {
    if let failure = error as? ReaderLibraryError, case .core(let code, _, _, _) = failure {
        return ["INVALID_PARAMS", "INVALID_MESSAGE", "UNKNOWN_METHOD", "INVALID_PROTOCOL_VERSION",
                "BUSY", "RESOURCE_EXHAUSTED", "BOOK_ALREADY_ON_SHELF"].contains(code)
    }
    return false
}

private func isUnknownOutcome(_ error: Error) -> Bool {
    if error is CancellationError { return false }
    return !Self.isDefiniteMutationRejection(error)
}

static func sha256(at url: URL) throws -> String {
    let file = try FileHandle(forReadingFrom: url)
    defer { try? file.close() }
    var digest = SHA256()
    while let chunk = try file.read(upToCount: 1024 * 1024), !chunk.isEmpty { digest.update(data: chunk) }
    return digest.finalize().map { String(format: "%02x", $0) }.joined()
}

func stableSource(_ hash: String) -> URL { sourceURL.appendingPathComponent(hash + ".source") }

@discardableResult
private func commitSource(_ staged: URL, hash: String,
                          didCreate: (ReaderImportStagingOwner.CreatedSource) throws -> Void = { _ in }) throws -> Bool {
    let destination = stableSource(hash)
    if FileManager.default.fileExists(atPath: destination.path) {
        guard try ReaderImportStagingLease.verifiedSHA256(at: destination) == hash else {
            throw ReaderLibraryError.invalidResponse("source identity mismatch")
        }
        if staged != destination, FileManager.default.fileExists(atPath: staged.path) {
            guard try ReaderImportStagingLease.verifiedSHA256(at: staged) == hash else {
                throw ReaderLibraryError.invalidResponse("staged source identity mismatch")
            }
            try FileManager.default.removeItem(at: staged)
            try importSourceDirectorySync(staged.deletingLastPathComponent())
        }
        return false
    }
    let verified = try ReaderImportStagingLease.verifiedFile(at: staged)
    guard verified.sha256 == hash else {
        throw ReaderLibraryError.invalidResponse("staged source identity mismatch")
    }
    try ReaderImportStagingLease.moveExclusively(staged, to: destination)
    // The no-overwrite rename preserves the verified inode. Publish that
    // creation fact BEFORE the callback's durable write or either fsync.
    try didCreate(.init(name: destination.lastPathComponent, identity: verified.identity))
    try importSourceDirectorySync(sourceURL)
    try importSourceDirectorySync(staged.deletingLastPathComponent())
    return true
}

private func registerSourceCreation(_ created: ReaderImportStagingOwner.CreatedSource,
                                    owner original: ReaderImportStagingOwner,
                                    using lease: ReaderImportStagingLease) throws {
    var owner = original
    owner.phase = .handedOff
    owner.createdSource = created
    liveImportResources[owner.transactionID] = owner // Infallible before any following I/O.
    try lease.recordCreatedSource(owner)
}

private func importResourceProof(for record: HostImportRecord, using lease: ReaderImportStagingLease) throws -> ReaderImportStagingOwner? {
    let proof = try liveImportResources[record.id] ?? lease.owner(for: record.id) ?? record.localV2?.resourceOwner
    guard let proof else { return nil } // Legacy bare staging is never guessed to be ours.
    guard proof.transactionID == record.id, proof.stagedName == record.stagedName, proof.sha256 == record.hash else {
        throw ReaderLibraryError.invalidResponse("original import resource identity")
    }
    return proof
}

private func retireImportResources(_ record: HostImportRecord,
                                   authority: ReaderImportStagingLease.RetirementAuthority,
                                   using provided: ReaderImportStagingLease? = nil) throws {
    guard record.reprocessOperationID == nil else { return }
    let lease = try provided ?? ReaderImportStagingLease(stagingURL: stagingURL)
    defer { if provided == nil { lease.release() } }
    guard let proof = try importResourceProof(for: record, using: lease) else { return }
    // No other original business owner may claim the exact path being
    // retired. A shared SHA never establishes that we created its source.
    let others = try records(includeCompleted: true).filter { $0.id != record.id }
    guard !others.contains(where: { $0.stagedName == record.stagedName ||
        (authority == .rolledBack && proof.createdSource != nil && $0.hash == record.hash) }) else {
        throw ReaderLibraryError.operationPending(record.id)
    }
    try lease.retireOwned(proof, authority: authority)
}

private func writeRecord(_ record: HostImportRecord) throws {
    try ReaderImportStagingLease.writeDurably(try JSONEncoder().encode(record),
        to: operationsURL.appendingPathComponent(record.id + ".json"))
}

private func stagingProtections() throws -> [ReaderImportStagingLease.Protection] {
    try records(includeCompleted: true).map {
        .init(transactionID: $0.id, stagedName: $0.stagedName, hash: $0.hash)
    }
}

private func removeRecord(_ id: String) throws {
    try FileManager.default.removeItem(at: operationsURL.appendingPathComponent(id + ".json"))
}

private func records(includeCompleted: Bool = false) throws -> [HostImportRecord] {
    try FileManager.default.contentsOfDirectory(at: operationsURL, includingPropertiesForKeys: nil)
        .filter { $0.pathExtension == "json" }
        .map { try JSONDecoder().decode(HostImportRecord.self, from: Data(contentsOf: $0)) }
        .filter { includeCompleted || ($0.phase != .completed && $0.phase != .rejected) }
}
}
