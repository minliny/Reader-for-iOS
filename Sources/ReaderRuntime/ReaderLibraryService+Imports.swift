import Foundation

extension ReaderLibraryService {
public func importBook(at url: URL) async throws -> ReaderImportResult {
    guard !isClosed else { throw ReaderLibraryError.closed }
    guard !importInFlight, !recovering, !assetMutationInFlight else { throw ReaderLibraryError.busy }
    guard try !hasPendingAssetRemoval() else { throw ReaderLibraryError.operationPending("source cleanup") }
    guard ["txt", "epub", "mobi", "azw", "azw3", "kf8"].contains(url.pathExtension.lowercased()) else { throw ReaderLibraryError.unsupportedFile }
    try Task.checkCancellation()
    let stagingLease = try ReaderImportStagingLease(stagingURL: stagingURL, observe: importStagingObserver)
    defer { stagingLease.release() }
    importInFlight = true
    defer { importInFlight = false }
    let selection = UUID().uuidString.lowercased()
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    let copyCancellation = ReaderImportCopyCancellation()
    let stagingOwner = try await withTaskCancellationHandler(operation: {
        try stagingLease.copy(url, selection: selection, cancellation: copyCancellation)
    }, onCancel: { copyCancellation.cancel() })
    let staged = stagingLease.payloadURL(stagingOwner)
    defer {
        // A malformed or unreadable business journal makes cleanup unsafe.
        // Existing original mutations, including unknown outcomes, win.
        if let protections = try? stagingProtections() {
            try? stagingLease.retirePrecommit(stagingOwner, protections: protections)
        }
    }
    var record: HostImportRecord?
    var authoritySendAttempted = false
    do {
        guard let hash = stagingOwner.sha256 else { throw ReaderLibraryError.invalidResponse("unsealed import source") }
        let bookID = "local:" + hash
        if let original = try records().first(where: { $0.hash == hash && !$0.hasReadableImportReceipt }) {
            throw ReaderLibraryError.operationPending(original.id)
        }
        if let existing = try await shelfBook(bookID) {
            _ = try commitSource(staged, hash: hash)
            return ReaderImportResult(book: existing, created: false)
        }
        struct Capabilities: Decodable { let capabilities: [String] }
        let capabilities = try decode(Capabilities.self, await request("core.info", [:]))
        guard capabilities.capabilities.contains(HostLocalImportV2.requiredCapability) else {
            throw ReaderLibraryError.invalidResponse("local import v2 capability is required")
        }
        let input: [String: Any] = [
            "bookId": bookID, "fileName": url.lastPathComponent,
            "filePath": staged.path, "title": url.deletingPathExtension().lastPathComponent
        ]
        let parsed = try await request("import.parse", ["kind": "localBook", "input": input], timeout: 120)
        let parsedObject = try object(parsed)
        guard let preview = parsedObject["preview"] as? [String: Any],
              let summary = preview["summary"] as? [String: Any],
              let format = summary["format"] as? String, !format.isEmpty,
              let integrity = summary["integrity"] as? [String: Any],
              (integrity["schemaVersion"] as? Int) == 1,
              ["complete", "recoverable"].contains(integrity["readability"] as? String ?? "") else {
            throw ReaderLibraryError.invalidResponse("unreadable local import")
        }
        try stagingLease.parsed(stagingOwner)
        try Task.checkCancellation()
        let transactionID = "ios-import-" + selection
        record = HostImportRecord(id: transactionID, fileName: url.lastPathComponent,
                                  stagedName: staged.lastPathComponent, hash: hash,
                                  phase: .v2Preparing, rollbackToken: nil, shelfParameters: nil)
        record?.protocolGeneration = 2
        record?.requiredCapability = HostLocalImportV2.requiredCapability
        record?.localV2 = HostLocalImportV2(preview: try JSONSerialization.data(withJSONObject: preview, options: .sortedKeys),
            sourceBytes: UInt64(stagingOwner.expectedBytes), format: format)
        try writeRecord(record!)
        liveImportResources[transactionID] = stagingOwner
        liveImportResources[transactionID] = try stagingLease.handoff(stagingOwner)
        record?.localV2?.resourceOwner = liveImportResources[transactionID]
        try writeRecord(record!)
        var prepared = record!
        try await bootstrapLocalImportV2(&prepared, onSend: { authoritySendAttempted = true })
        record = prepared
        return try await continueLocalImportV2(prepared, using: stagingLease, firstPersist: true)
    } catch let completed as ReaderImportRollbackCompletion {
        throw completed
    } catch {
        if let current = record, !authoritySendAttempted {
            // No v2 authority request was attempted by this invocation.
            liveImportResources[current.id] = liveImportResources[current.id] ?? stagingOwner
            try retireImportResources(current, authority: .notDispatched, using: stagingLease)
            do { try removeRecord(current.id) }
            catch let failure as CocoaError where failure.code == .fileNoSuchFile {}
            liveImportResources.removeValue(forKey: current.id)
            throw error
        }
        if let record { throw ReaderLibraryError.operationPending(record.id) }
        // The private owner defer retires only a proved precommit inode.
        throw error
    }
}

/// Host records contain only opaque Core receipts and file-operation intent.
/// They are not a second shelf/progress database. Unknown persist outcomes
/// remain visible until the matching protocol's original receipt is known.
public func pendingImports() async throws -> [ReaderPendingImport] {
    guard !isClosed else { throw ReaderLibraryError.closed }
    return try records().map { ReaderPendingImport(id: $0.reprocessOperationID ?? $0.id, fileName: $0.fileName,
                                           requiresReconciliation: !$0.hasReadableImportReceipt) }
}

private func localV2(_ record: HostImportRecord) throws -> HostLocalImportV2 {
    guard record.protocolGeneration == 2, record.requiredCapability == HostLocalImportV2.requiredCapability,
          record.rollbackToken == nil, record.shelfParameters == nil, record.reprocessOperationID == nil,
          record.phase.rawValue.hasPrefix("v2"), let value = record.localV2,
          value.sourceBytes > 0, value.sourceBytes <= UInt64(ReaderImportStagingLease.maximumInputBytes) else {
        throw ReaderLibraryError.invalidResponse("local import v2 journal")
    }
    guard !value.format.isEmpty,
          value.binding != nil || record.phase == .v2Preparing || record.phase == .v2AuthorityAwaiting,
          !value.settled || record.phase == .v2Terminal,
          value.terminalStage == nil || (record.phase == .v2Terminal && value.receipts[value.terminalStage!] != nil) else {
        throw ReaderLibraryError.invalidResponse("local import v2 journal phase proof")
    }
    if let binding = value.binding {
        guard binding.transactionId == record.id, binding.sourceId == "local", binding.bookId == "local:" + record.hash,
              binding.sourceSha256 == record.hash, binding.sourceBytes == value.sourceBytes,
              binding.format == value.format, !binding.authorityEpoch.isEmpty, binding.sequence > 0 else {
            throw ReaderLibraryError.invalidResponse("local import v2 original binding")
        }
    }
    return value
}

private func finishLocalV2NonAdmission(_ record: HostImportRecord, using lease: ReaderImportStagingLease) throws -> Never {
    let state = try localV2(record)
    guard record.phase == .v2NotAdmitted, state.persistAttempts == 1, !state.persistOutcomeWasUnknown,
          state.receipts.isEmpty, let proof = state.nonAdmission,
          proof.method == "import.local.persist.v2", let rawBinding = try object(proof.parameters)["binding"] as? [String: Any],
          try decode(LocalImportV2Binding.self, JSONSerialization.data(withJSONObject: rawBinding)) == state.binding else {
        throw ReaderLibraryError.invalidResponse("fresh non-admission proof")
    }
    let event = try ReaderCoreEvent(data: proof.event)
    guard event.requestId == proof.requestID, event.type == "error",
          Self.coreErrorDetails(from: event)?["localImportDisposition"] as? String == "nonAdmitted" else {
        throw ReaderLibraryError.invalidResponse("original non-admission envelope")
    }
    if let pending = unresolvedWrites[proof.requestID] {
        guard pending.owner == .importOperation(id: record.id, stage: .persist),
              case .success(let original)? = pending.terminal, original.rawData == proof.event else {
            throw ReaderLibraryError.invalidResponse("non-admission original transport")
        }
        unresolvedWrites.removeValue(forKey: proof.requestID)
    }
    try retireImportResources(record, authority: .persistRejected, using: lease)
    try removeRecord(record.id); liveImportResources.removeValue(forKey: record.id)
    throw ReaderImportRollbackCompletion(operationId: record.id, originalFailure: record.rejection?.message)
}

private func finishLocalV2Undispatched(_ record: HostImportRecord, using lease: ReaderImportStagingLease) throws -> Never {
    let state = try localV2(record)
    guard record.phase == .v2Undispatched, state.receipts.isEmpty, !state.persistOutcomeWasUnknown,
          state.persistAttempts <= 1, !hasPendingImport(record.id) else {
        throw ReaderLibraryError.invalidResponse("original undispatched v2 intent")
    }
    try retireImportResources(record, authority: .notDispatched, using: lease)
    try removeRecord(record.id); liveImportResources.removeValue(forKey: record.id)
    throw ReaderImportRollbackCompletion(operationId: record.id, originalFailure: record.originalFailure)
}

private func validateLocalV2Authority(_ authority: LocalImportV2Authority, binding: LocalImportV2Binding? = nil) throws {
    guard authority.protocolGeneration == 2, authority.baseSchemaVersion == 38, authority.extensionSchema == 2,
          !authority.authorityEpoch.isEmpty, authority.activeLimit == 8, authority.activeCount <= authority.activeLimit,
          binding == nil || authority.authorityEpoch == binding?.authorityEpoch else {
        throw ReaderLibraryError.invalidResponse("local import v2 authority")
    }
}

private func applyLocalV2Authority(_ data: Data, record: inout HostImportRecord) throws {
    var state = try localV2(record)
    let authority = try decode(LocalImportV2Authority.self, data)
    try validateLocalV2Authority(authority)
    if let binding = state.binding {
        // A late metadata ACK can never re-freeze an admitted sequence.
        try validateLocalV2Authority(authority, binding: binding)
        return
    }
    guard authority.headSequence < UInt64.max, authority.activeCount < authority.activeLimit else {
        throw ReaderLibraryError.operationPending(record.id)
    }
    let binding = LocalImportV2Binding(authorityEpoch: authority.authorityEpoch, sequence: authority.headSequence + 1,
        transactionId: record.id, sourceId: "local", bookId: "local:" + record.hash,
        sourceSha256: record.hash, sourceBytes: state.sourceBytes, format: state.format)
    guard state.binding == nil || state.binding == binding else { throw ReaderLibraryError.invalidResponse("changed original authority") }
    state.binding = binding; record.localV2 = state
    if record.phase == .v2Preparing || record.phase == .v2AuthorityAwaiting { record.phase = .v2PersistAwaiting }
    try writeRecord(record)
}

private func bootstrapLocalImportV2(_ record: inout HostImportRecord, onSend: (() -> Void)? = nil) async throws {
    _ = try localV2(record)
    record.phase = .v2AuthorityAwaiting; try writeRecord(record)
    let reply = try await request("import.local.authority.v2", [:], mutation: true,
        owner: .importOperation(id: record.id, stage: .localV2Authority), onSendAttempt: onSend,
        localImportV2Replay: true)
    try applyLocalV2Authority(reply, record: &record)
    try confirmLocalV2Transports(record, stage: .localV2Authority)
}

private func localV2Receipt(_ record: HostImportRecord, stage: String) throws -> [String: Any]? {
    guard let data = try localV2(record).receipts[stage] else { return nil }
    return try object(data)
}

private func localV2ReceiptError(_ receipt: [String: Any]) throws -> ReaderLibraryError {
    guard receipt["outcome"] as? String == "rejected", let error = receipt["error"] as? [String: Any],
          let code = error["code"] as? String, let message = error["message"] as? String,
          let retryable = error["retryable"] as? Bool else {
        throw ReaderLibraryError.invalidResponse("original local import rejection")
    }
    let details = error["details"] as? [String: Any]
    return .core(code: code, message: message, retryable: retryable, reason: details?["reason"] as? String)
}

/// A transport replay/query contains the original business receipts, not
/// the original wire envelope. Persist every accepted receipt before release.
private func applyLocalV2Snapshot(_ data: Data, record: inout HostImportRecord, expectedStage: String? = nil) throws {
    var state = try localV2(record)
    let hadTerminal = state.terminalStage != nil
    let snapshot = try object(data)
    guard let rawBinding = snapshot["binding"] as? [String: Any],
          try decode(LocalImportV2Binding.self, JSONSerialization.data(withJSONObject: rawBinding)) == state.binding,
          let phase = snapshot["phase"] as? String, let terminal = snapshot["terminal"] as? Bool,
          let receipts = snapshot["receipts"] as? [[String: Any]] else {
        throw ReaderLibraryError.invalidResponse("original local import snapshot")
    }
    var observed = Set<String>()
    for receipt in receipts {
        guard let stage = receipt["stage"] as? String, ["persist", "publish", "finalize", "rollback"].contains(stage),
              observed.insert(stage).inserted, let outcome = receipt["outcome"] as? String,
              let semantic = receipt["semanticFingerprint"] as? String, !semantic.isEmpty,
              let ack = receipt["ackFingerprint"] as? String, !ack.isEmpty else {
            throw ReaderLibraryError.invalidResponse("original local import receipt")
        }
        if outcome == "rejected" { _ = try localV2ReceiptError(receipt); guard receipt["data"] is NSNull else { throw ReaderLibraryError.invalidResponse("rejected receipt data") } }
        else if outcome != "applied" || !(receipt["error"] is NSNull) || receipt["data"] is NSNull || receipt["data"] == nil {
            throw ReaderLibraryError.invalidResponse("applied local import receipt")
        }
        let raw = try JSONSerialization.data(withJSONObject: receipt, options: .sortedKeys)
        if let original = state.receipts[stage], original != raw { throw ReaderLibraryError.invalidResponse("changed original local import receipt") }
        state.receipts[stage] = raw
    }
    guard expectedStage == nil || observed.contains(expectedStage!) else { throw ReaderLibraryError.invalidResponse("missing requested local import receipt") }
    func outcome(_ stage: String) -> String? {
        guard let raw = state.receipts[stage], let value = try? object(raw) else { return nil }
        return value["outcome"] as? String
    }
    switch phase {
    case "rejected":
        guard terminal, outcome("persist") == "rejected" else { throw ReaderLibraryError.invalidResponse("persist rejection terminal") }
        state.terminalStage = "persist"; record.phase = .v2Terminal
    case "finalized", "rolledBack":
        let stage = phase == "finalized" ? "finalize" : "rollback"
        guard terminal, outcome(stage) == "applied", let raw = state.receipts[stage],
              let receipt = try object(raw)["data"] as? [String: Any],
              receipt["transactionId"] as? String == record.id,
              receipt["bookId"] as? String == "local:" + record.hash, receipt["stage"] as? String == stage else {
            throw ReaderLibraryError.invalidResponse("local import terminal identity")
        }
        state.terminalStage = stage; record.phase = .v2Terminal
    case "published":
        guard !terminal, outcome("persist") == "applied", outcome("publish") == "applied" else { throw ReaderLibraryError.invalidResponse("published local import") }
        record.phase = .v2FinalizeAwaiting
    case "persisted":
        guard !terminal, outcome("persist") == "applied" else { throw ReaderLibraryError.invalidResponse("persisted local import") }
        if outcome("publish") == "rejected" || record.phase == .v2RollbackAwaiting { record.phase = .v2RollbackAwaiting }
        else if record.phase == .v2PublishAwaiting { record.phase = .v2PublishAwaiting }
        else { record.phase = .v2Persisted }
    default: throw ReaderLibraryError.invalidResponse("local import v2 phase")
    }
    // A late, earlier-stage snapshot can add its immutable receipt, never
    // regress a later durable ACK or completed settlement.
    if state.terminalStage != nil { record.phase = .v2Terminal }
    else if outcome("publish") == "applied" { record.phase = .v2FinalizeAwaiting }
    else if outcome("publish") == "rejected" { record.phase = .v2RollbackAwaiting }
    record.localV2 = state
    if let rejected = try localV2Receipt(record, stage: state.terminalStage == "persist" ? "persist" : "publish"), rejected["outcome"] as? String == "rejected" {
        record.rejection = StoredImportRejection(try localV2ReceiptError(rejected))
    }
    try writeRecord(record)
    if !hadTerminal, state.terminalStage != nil {
        try importStagingObserver(.localV2TerminalDurable, operationsURL.appendingPathComponent(record.id + ".json"))
    }
}

private func localV2Stage(_ record: HostImportRecord) throws -> (String, ImportMutationStage) {
    switch record.phase {
    case .v2PersistAwaiting: return ("persist", .persist)
    case .v2PublishAwaiting: return ("publish", .shelf)
    case .v2FinalizeAwaiting: return ("finalize", .finalize)
    case .v2RollbackAwaiting: return ("rollback", .rollback)
    default: throw ReaderLibraryError.invalidResponse("local import stage intent")
    }
}

private func localV2OwnerStage(_ stage: String) throws -> ImportMutationStage {
    switch stage {
    case "persist": return .persist
    case "publish": return .shelf
    case "finalize": return .finalize
    case "rollback": return .rollback
    default: throw ReaderLibraryError.invalidResponse("local import original stage")
    }
}

private func permitsLocalV2Replay(_ method: String, parameters: [String: Any], owner: PendingMutationOwner) throws -> Bool {
    guard case .importOperation(let id, let stage) = owner,
          let record = try records().first(where: { $0.id == id }), record.protocolGeneration == 2 else { return false }
    let state = try localV2(record)
    if stage == .localV2Authority {
        return method == "import.local.authority.v2" && parameters.isEmpty && state.binding == nil
            && (record.phase == .v2Preparing || record.phase == .v2AuthorityAwaiting)
    }
    guard let raw = parameters["binding"] as? [String: Any],
          try decode(LocalImportV2Binding.self, JSONSerialization.data(withJSONObject: raw)) == state.binding else { return false }
    if stage == .localV2Settle {
        guard method == "import.local.settle.v2", record.phase == .v2Terminal,
              let terminal = state.terminalStage, parameters["terminalStage"] as? String == terminal,
              let receipt = try localV2Receipt(record, stage: terminal) else { return false }
        return parameters["terminalReceiptFingerprint"] as? String == receipt["ackFingerprint"] as? String
    }
    let (name, expectedOwner) = try localV2Stage(record)
    guard stage == expectedOwner, method == "import.local.\(name).v2" else { return false }
    if name == "persist" {
        guard let preview = parameters["parsed"] as? [String: Any] else { return false }
        return try JSONSerialization.data(withJSONObject: preview, options: .sortedKeys) == state.preview
    }
    return parameters.count == 1
}

private func confirmLocalV2Transports(_ record: HostImportRecord, stage: ImportMutationStage) throws {
    let state = try localV2(record)
    guard let binding = state.binding else { throw ReaderLibraryError.invalidResponse("unbound original reply proof") }
    let receipt: Data?
    switch stage {
    case .localV2Authority: receipt = nil
    case .localV2Settle:
        guard state.settled, let terminal = state.terminalStage else { throw ReaderLibraryError.invalidResponse("settlement not durable") }
        receipt = state.receipts[terminal]
    default:
        let name = stage == .shelf ? "publish" : stage == .persist ? "persist" : stage == .finalize ? "finalize" : "rollback"
        guard let original = state.receipts[name] else { throw ReaderLibraryError.invalidResponse("stage ACK not durable") }
        receipt = original
    }
    let proof = LocalImportV2TransportProof(binding: binding, stage: stage, receipt: receipt)
    for id in unresolvedWrites.keys.sorted() {
        guard var pending = unresolvedWrites[id], pending.owner == .importOperation(id: record.id, stage: stage) else { continue }
        guard stage == .localV2Authority || pending.localV2RequestBinding == binding else { throw ReaderLibraryError.invalidResponse("original transport binding") }
        pending.localV2Proof = proof
        if let terminal = pending.terminal {
            try validateLocalV2Transport(terminal, pending: pending, requestID: id)
            unresolvedWrites.removeValue(forKey: id)
        } else { unresolvedWrites[id] = pending }
    }
}

private func validateLocalV2Transport(_ reply: Result<ReaderCoreEvent, ReaderCoreClientError>, pending: PendingMutation, requestID: UInt64) throws {
    guard let proof = pending.localV2Proof else { throw ReaderLibraryError.invalidResponse("unconfirmed local import transport") }
    let event = try reply.get()
    guard event.requestId == requestID else { throw ReaderLibraryError.invalidResponse("original local import wire request") }
    if proof.stage != .localV2Authority, pending.localV2RequestBinding != proof.binding { throw ReaderLibraryError.invalidResponse("late original binding") }
    // A transport error is not a business rejection. Its original business
    // outcome was separately obtained and durably stored before this proof.
    if event.type == "error" { return }
    let data = try responseData(reply, method: pending.method, requestID: requestID)
    if proof.stage == .localV2Authority {
        try validateLocalV2Authority(decode(LocalImportV2Authority.self, data), binding: proof.binding)
        return
    }
    let value = try object(data)
    if proof.stage == .localV2Settle {
        guard let authority = value["authority"] as? [String: Any], ["settled", "retired"].contains(value["state"] as? String ?? "") else { throw ReaderLibraryError.invalidResponse("late original settlement") }
        try validateLocalV2Authority(decode(LocalImportV2Authority.self, JSONSerialization.data(withJSONObject: authority)), binding: proof.binding)
        return
    }
    guard let binding = value["binding"] as? [String: Any],
          try decode(LocalImportV2Binding.self, JSONSerialization.data(withJSONObject: binding)) == proof.binding,
          let expected = proof.receipt, let original = try object(expected)["stage"] as? String,
          let receipts = value["receipts"] as? [[String: Any]],
          let receipt = receipts.first(where: { $0["stage"] as? String == original }),
          try JSONSerialization.data(withJSONObject: receipt, options: .sortedKeys) == expected else {
        throw ReaderLibraryError.invalidResponse("late original local import ACK")
    }
}

private func localV2Parameters(_ record: HostImportRecord, stage: String) throws -> [String: Any] {
    let state = try localV2(record)
    guard let binding = state.binding else { throw ReaderLibraryError.invalidResponse("missing original local import binding") }
    var params: [String: Any] = ["binding": try object(JSONEncoder().encode(binding))]
    if stage == "persist" {
        params["parsed"] = try object(state.preview)
        // Only the transport locator changes after container relocation.
        let staged = stagingURL.appendingPathComponent(record.stagedName)
        let source = FileManager.default.fileExists(atPath: staged.path) ? staged : stableSource(record.hash)
        let verified = try ReaderImportStagingLease.verifiedFile(at: source)
        guard verified.sha256 == record.hash,
              try source.resourceValues(forKeys: [.fileSizeKey]).fileSize == Int(state.sourceBytes) else {
            throw ReaderLibraryError.invalidResponse("original local import source locator")
        }
        params["sourcePath"] = source.path
    }
    return params
}

private func queryLocalV2Stage(_ record: inout HostImportRecord, stage: String) async throws -> Bool {
    let state = try localV2(record)
    guard let binding = state.binding else { throw ReaderLibraryError.invalidResponse("unbound local import query") }
    var params: [String: Any] = ["binding": try object(JSONEncoder().encode(binding)), "stage": stage]
    if let receipt = try localV2Receipt(record, stage: stage), let fingerprint = receipt["semanticFingerprint"] as? String { params["fingerprint"] = fingerprint }
    else if stage == "persist" { params["parsed"] = try object(state.preview) }
    let response = try object(await request("import.local.query.v2", params))
    guard let rawAuthority = response["authority"] as? [String: Any] else { throw ReaderLibraryError.operationPending(record.id) }
    let authority = try decode(LocalImportV2Authority.self, JSONSerialization.data(withJSONObject: rawAuthority))
    try validateLocalV2Authority(authority, binding: binding)
    guard let queryState = response["state"] as? String else { throw ReaderLibraryError.invalidResponse("local import query state") }
    if queryState == "active", let operation = response["operation"] as? [String: Any] {
        try applyLocalV2Snapshot(JSONSerialization.data(withJSONObject: operation), record: &record)
        if let receipt = response["receipt"] as? [String: Any] {
            guard receipt["stage"] as? String == stage, let original = record.localV2?.receipts[stage],
                  try JSONSerialization.data(withJSONObject: receipt, options: .sortedKeys) == original else {
                throw ReaderLibraryError.invalidResponse("query original stage receipt")
            }
        }
        if record.localV2?.receipts[stage] != nil {
            try confirmLocalV2Transports(record, stage: localV2OwnerStage(stage))
        }
        return true
    }
    // Absence is not an ACK or proof an old worker exited. Reissuing only
    // this exact binding lets Core atomically arbitrate a pending original.
    return queryState == "absent" && stage == "persist" && authority.headSequence < UInt64.max
        && binding.sequence == authority.headSequence + 1
}

private func localV2Result(_ record: HostImportRecord, pending: Bool) throws -> ReaderImportResult {
    guard let persist = try localV2Receipt(record, stage: "persist"), persist["outcome"] as? String == "applied",
          let persisted = persist["data"] as? [String: Any], persisted["kind"] as? String == "localBook",
          let local = persisted["data"] as? [String: Any], let metadata = local["book"] as? [String: Any],
          let published = try localV2Receipt(record, stage: "publish"), published["outcome"] as? String == "applied",
          let add = published["data"] as? [String: Any], let created = add["created"] as? Bool else {
        throw ReaderLibraryError.invalidResponse("original readable local import receipts")
    }
    let book = ReaderBook(bookId: "local:" + record.hash, title: metadata["title"] as? String ?? "",
        author: metadata["author"] as? String ?? "", chapterCount: (local["chapterCount"] as? NSNumber)?.uint32Value ?? 0)
    return ReaderImportResult(book: book, created: created, finalizationPending: pending)
}

private func applyLocalV2Settlement(_ data: Data, record: inout HostImportRecord) throws {
    var state = try localV2(record)
    guard record.phase == .v2Terminal, let binding = state.binding, let stage = state.terminalStage,
          let receipt = try localV2Receipt(record, stage: stage), !(receipt["ackFingerprint"] as? String ?? "").isEmpty else {
        throw ReaderLibraryError.invalidResponse("durable local import terminal required")
    }
    let response = try object(data)
    guard let rawAuthority = response["authority"] as? [String: Any],
          ["settled", "retired"].contains(response["state"] as? String ?? "") else { throw ReaderLibraryError.invalidResponse("local import settlement") }
    try validateLocalV2Authority(decode(LocalImportV2Authority.self, JSONSerialization.data(withJSONObject: rawAuthority)), binding: binding)
    state.settled = true; record.localV2 = state; try writeRecord(record)
}

private func continueLocalImportV2(_ original: HostImportRecord, using lease: ReaderImportStagingLease, firstPersist: Bool = false) async throws -> ReaderImportResult {
    var record = original
    var directPersist = firstPersist
    var dispatched = Set<String>()
    var persistSendAttemptedThisPass = false
    do {
        for _ in 0..<8 {
            var state = try localV2(record)
            if record.phase == .v2NotAdmitted { try finishLocalV2NonAdmission(record, using: lease) }
            if record.phase == .v2Undispatched { try finishLocalV2Undispatched(record, using: lease) }
            if state.binding == nil {
                guard dispatched.insert("authority").inserted else { throw ReaderLibraryError.operationPending(record.id) }
                try await bootstrapLocalImportV2(&record); continue
            }
            if record.phase == .v2Terminal {
                guard let binding = state.binding, let stage = state.terminalStage,
                      let receipt = try localV2Receipt(record, stage: stage), let fingerprint = receipt["ackFingerprint"] as? String else {
                    throw ReaderLibraryError.invalidResponse("original terminal receipt")
                }
                if !state.settled {
                    guard dispatched.insert("settle").inserted else { throw ReaderLibraryError.operationPending(record.id) }
                    // terminalStage + full original receipt are already durable.
                    let reply = try await request("import.local.settle.v2", ["binding": try object(JSONEncoder().encode(binding)),
                        "terminalStage": stage, "terminalReceiptFingerprint": fingerprint], mutation: true,
                        owner: .importOperation(id: record.id, stage: .localV2Settle), localImportV2Replay: true)
                    try applyLocalV2Settlement(reply, record: &record)
                    try confirmLocalV2Transports(record, stage: .localV2Settle)
                    state = try localV2(record)
                }
                let authority: ReaderImportStagingLease.RetirementAuthority = stage == "finalize" ? .finalized : stage == "rollback" ? .rolledBack : .persistRejected
                try retireImportResources(record, authority: authority, using: lease)
                try removeRecord(record.id); liveImportResources.removeValue(forKey: record.id)
                if stage != "finalize" { throw ReaderImportRollbackCompletion(operationId: record.id, originalFailure: record.rejection?.message ?? record.originalFailure) }
                return try localV2Result(record, pending: false)
            }
            if record.phase == .v2Persisted {
                do {
                    let proof = try importResourceProof(for: record, using: lease)
                    _ = try commitSource(stagingURL.appendingPathComponent(record.stagedName), hash: record.hash) { created in
                        guard let proof else { throw ReaderLibraryError.invalidResponse("missing v2 source ownership") }
                        try registerSourceCreation(created, owner: proof, using: lease)
                    }
                    record.phase = .v2PublishAwaiting
                } catch {
                    record.originalFailure = String(describing: error); record.phase = .v2RollbackAwaiting
                }
                try writeRecord(record); continue
            }
            let (stage, ownerStage) = try localV2Stage(record)
            let queried = !(directPersist && stage == "persist")
            if queried {
                guard try await queryLocalV2Stage(&record, stage: stage) else { throw ReaderLibraryError.operationPending(record.id) }
                if record.phase == .v2Terminal || record.phase == .v2Persisted { continue }
                if try localV2Stage(record).0 != stage { continue }
            }
            directPersist = false
            if let receipt = try localV2Receipt(record, stage: stage) {
                if receipt["outcome"] as? String == "rejected" { throw ReaderLibraryError.operationPending(record.id) }
                continue
            }
            guard dispatched.insert(stage).inserted else { throw ReaderLibraryError.operationPending(record.id) }
            let parameters = try localV2Parameters(record, stage: stage)
            if stage == "persist" { record.localV2?.persistAttempts += 1; try writeRecord(record) }
            let reply: Data
            do {
                reply = try await request("import.local.\(stage).v2", parameters, mutation: true,
                    timeout: stage == "persist" ? 120 : 30, owner: .importOperation(id: record.id, stage: ownerStage),
                    onSendAttempt: { if stage == "persist" { persistSendAttemptedThisPass = true } }, localImportV2Replay: queried)
            } catch let failure as LocalImportV2WireFailure {
                if firstPersist, !queried, stage == "persist", record.localV2?.persistAttempts == 1,
                   record.localV2?.persistOutcomeWasUnknown == false, failure.disposition == "nonAdmitted" {
                    record.localV2?.nonAdmission = .init(method: failure.method, requestID: failure.requestID,
                        parameters: try JSONSerialization.data(withJSONObject: parameters, options: .sortedKeys), event: failure.event)
                    record.phase = .v2NotAdmitted; record.rejection = StoredImportRejection(failure.underlying)
                    try writeRecord(record)
                    try importStagingObserver(.localV2NonAdmissionDurable, operationsURL.appendingPathComponent(record.id + ".json"))
                    try finishLocalV2NonAdmission(record, using: lease)
                }
                if stage == "persist" { record.localV2?.persistOutcomeWasUnknown = true; try writeRecord(record) }
                throw failure
            } catch {
                if stage == "persist" { record.localV2?.persistOutcomeWasUnknown = true; try writeRecord(record) }
                throw error
            }
            try applyLocalV2Snapshot(reply, record: &record, expectedStage: stage)
            try confirmLocalV2Transports(record, stage: ownerStage)
        }
        throw ReaderLibraryError.operationPending(record.id)
    } catch let completed as ReaderImportRollbackCompletion { throw completed }
    catch {
        if firstPersist, !persistSendAttemptedThisPass, record.localV2?.receipts["persist"] == nil {
            record.phase = .v2Undispatched; record.originalFailure = error.localizedDescription
            try writeRecord(record)
            try finishLocalV2Undispatched(record, using: lease)
        }
        if record.hasReadableImportReceipt { return try localV2Result(record, pending: true) }
        throw ReaderLibraryError.operationPending(record.id)
    }
}

/// Reuses the original raw source and Core's atomic position migration.
/// Rule saving is a separate operation; duplicate-import fast paths and
/// bookshelf.add are deliberately absent from this explicit operation.
public func reprocessLocalBook(_ book: ReaderBook, operationID: String) async throws -> ReaderImportResult {
    guard !isClosed else { throw ReaderLibraryError.closed }
    guard book.sourceId == "local", !operationID.isEmpty else { throw ReaderLibraryError.unsupportedFile }
    guard !importInFlight, !recovering, !assetMutationInFlight else { throw ReaderLibraryError.busy }
    guard try !hasPendingAssetRemoval() else { throw ReaderLibraryError.operationPending("source cleanup") }
    let stagingLease = try ReaderImportStagingLease(stagingURL: stagingURL)
    defer { stagingLease.release() }
    importInFlight = true
    defer { importInFlight = false }
    let transactionID = "ios-reprocess-" + SHA256.hash(data: Data(operationID.utf8)).map { String(format: "%02x", $0) }.joined()
    try drainUnresolvedReplies(importsOnly: true, resourceLease: stagingLease)
    var record: HostImportRecord
    if let original = try records(includeCompleted: true).first(where: { $0.id == transactionID }) {
        guard original.reprocessOperationID == operationID, "local:" + original.hash == book.bookId else {
            throw ReaderLibraryError.invalidResponse("reprocess operation identity")
        }
        record = original
    } else {
        guard try !records().contains(where: { "local:" + $0.hash == book.bookId }) else {
            throw ReaderLibraryError.operationPending(operationID)
        }
        let source = try retainedSourceURL(for: book)
        guard let current = try await shelfBook(book.bookId) else { throw ReaderLibraryError.invalidResponse("reprocess shelf identity") }
        // Raw-byte detection stays Core-owned. A .source sandbox suffix is
        // not converted into a fabricated file format or original name.
        let input: [String: Any] = ["bookId": book.bookId, "filePath": source.path,
            "title": current.title, "author": current.author]
        record = HostImportRecord(id: transactionID, fileName: current.title, stagedName: source.lastPathComponent,
            hash: String(book.bookId.dropFirst("local:".count)), phase: .preparing, rollbackToken: nil, shelfParameters: nil)
        record.reprocessOperationID = operationID
        record.reprocessInput = try JSONSerialization.data(withJSONObject: input, options: [.sortedKeys])
        try writeRecord(record)
    }
    if record.phase == .completed {
        guard let result = record.reprocessResult else { throw ReaderLibraryError.invalidResponse("completed reprocess receipt") }
        return result
    }
    if record.phase == .rejected { throw reprocessRejection(record) }
    guard !hasPendingImport(record.id) else { throw ReaderLibraryError.operationPending(operationID) }
    if record.phase == .preparing {
        do {
            guard let frozen = record.reprocessInput else { throw ReaderLibraryError.invalidResponse("reprocess input") }
            var input = try object(frozen)
            let authorized = try retainedSourceURL(for: book)
            guard input["bookId"] as? String == book.bookId else { throw ReaderLibraryError.invalidResponse("reprocess input identity") }
            // A pure preparing intent may survive a data-container move.
            // Reauthorize only the same SHA source; no dispatched mutation
            // payload is ever rewritten or replayed during this rebinding.
            input["filePath"] = authorized.path
            record.reprocessInput = try JSONSerialization.data(withJSONObject: input, options: [.sortedKeys])
            try writeRecord(record)
            let parsed = try object(await request("import.parse", ["kind": "localBook", "input": input], timeout: 120))
            guard let preview = parsed["preview"] as? [String: Any], let summary = preview["summary"] as? [String: Any],
                  let integrity = summary["integrity"] as? [String: Any],
                  (integrity["schemaVersion"] as? NSNumber)?.intValue == 1,
                  ["complete", "recoverable"].contains(integrity["readability"] as? String ?? "") else {
                throw ReaderLibraryError.invalidResponse("unreadable reprocess preview")
            }
            try Task.checkCancellation()
            record.phase = .persistAwaiting
            try writeRecord(record)
            let persisted = try await request("import.persist", ["transactionId": record.id, "parsed": parsed],
                mutation: true, timeout: 120, owner: .importOperation(id: record.id, stage: .persist))
            _ = try applyPersistedReceipt(persisted, record: &record)
            finishMutation(.importOperation(id: record.id, stage: .persist))
        } catch {
            if record.phase == .preparing || (Self.isDefiniteMutationRejection(error) && !hasPendingImport(record.id)) {
                record.phase = .rejected
                record.rejection = StoredImportRejection(error)
                record.originalFailure = error.localizedDescription
                try writeRecord(record)
                throw error
            }
            throw ReaderLibraryError.operationPending(operationID)
        }
    }
    guard record.phase == .finalize else { throw ReaderLibraryError.operationPending(operationID) }
    return try await finishLocalReprocess(record)
}

func pendingLocalReprocessOperations() throws -> [ReaderPendingCoreCommand] {
    try records().compactMap { record in
        guard let id = record.reprocessOperationID else { return nil }
        return ReaderPendingCoreCommand(id: id, method: "local_book.reprocess", scope: "local-reprocess:local:" + record.hash,
            acknowledged: record.rollbackToken != nil)
    }
}

func resumeLocalReprocessOperation(_ operationID: String) async throws -> ReaderFeatureRecoveryResult? {
    guard let original = try records(includeCompleted: true).first(where: { $0.reprocessOperationID == operationID }) else { return nil }
    let book = ReaderBook(bookId: "local:" + original.hash, title: original.fileName)
    do {
        _ = try await reprocessLocalBook(book, operationID: operationID)
        return .init(operationID: operationID, status: .completed)
    } catch {
        let current = try records(includeCompleted: true).first(where: { $0.id == original.id })
        if current?.phase == .rejected {
            return .init(operationID: operationID, status: .rejected, message: error.localizedDescription)
        }
        return .init(operationID: operationID, status: .pending, message: error.localizedDescription)
    }
}

private func finishLocalReprocess(_ original: HostImportRecord) async throws -> ReaderImportResult {
    var record = original
    guard let id = record.reprocessOperationID, record.phase == .finalize,
          !hasPendingImport(record.id), let token = record.rollbackToken else {
        throw ReaderLibraryError.operationPending(record.reprocessOperationID ?? record.id)
    }
    // A sent finalization with no retained terminal cannot be replayed
    // after process death: Core 2a has no exact finalization receipt query.
    guard record.reprocessFinalizationDispatched != true else { throw ReaderLibraryError.operationPending(id) }
    if record.reprocessResult == nil {
        guard let book = try await shelfBook("local:" + record.hash) else { throw ReaderLibraryError.operationPending(id) }
        record.reprocessResult = ReaderImportResult(book: book, created: false)
    }
    record.reprocessFinalizationDispatched = true
    try writeRecord(record)
    do {
        let receipt = try await request("import.finalize", ["rollbackToken": try object(token)], mutation: true,
            owner: .importOperation(id: record.id, stage: .finalize))
        try validateImportTerminal(receipt, record: record, stage: .finalize)
        record.phase = .completed
        try writeRecord(record)
        finishMutation(.importOperation(id: record.id, stage: .finalize))
        return record.reprocessResult!
    } catch { throw ReaderLibraryError.operationPending(id) }
}

private func reprocessRejection(_ record: HostImportRecord) -> Error {
    if let rejection = record.rejection { return rejection.error }
    return ReaderLibraryError.invalidResponse(record.originalFailure ?? "reprocess was rejected before dispatch")
}

public func recoverPendingImports() async throws -> [ReaderPendingImport] {
    guard !isClosed else { throw ReaderLibraryError.closed }
    guard !importInFlight, !recovering, !assetMutationInFlight else { throw ReaderLibraryError.busy }
    let stagingLease = try ReaderImportStagingLease(stagingURL: stagingURL)
    defer { stagingLease.release() }
    recovering = true
    defer { recovering = false }
    // Read every original journal before resource recovery. An unknown or
    // malformed old journal is never interpreted as an absent Core owner.
    try stagingLease.recoverPrecommit(protections: stagingProtections())
    try drainUnresolvedReplies(importsOnly: true, resourceLease: stagingLease)
    var completedRejections: [ReaderImportRollbackCompletion] = []
    for var record in try records() {
        if record.protocolGeneration != nil {
            guard record.protocolGeneration == 2 else { continue }
            do { _ = try await continueLocalImportV2(record, using: stagingLease) }
            catch let completed as ReaderImportRollbackCompletion { completedRejections.append(completed) }
            catch { /* Preserve the original v2 record and source. */ }
            continue
        }
        // A live original request owns this phase until its terminal reply
        // is applied. Never race it with a replacement mutation.
        guard !hasPendingImport(record.id) else { continue }
        if record.reprocessOperationID != nil {
            // Explicit reprocessing never republishes a shelf row. Pure
            // preparing intents wait for their original explicit owner.
            if record.phase == .finalize { _ = try? await finishLocalReprocess(record) }
            continue
        }
        guard let tokenData = record.rollbackToken else { continue }
        let token = try object(tokenData)
        do {
            if record.phase == .rollback {
                let rolledBack = try await request("import.rollback", ["rollbackToken": token], mutation: true,
                                      owner: .importOperation(id: record.id, stage: .rollback))
                try validateImportTerminal(rolledBack, record: record, stage: .rollback)
                try retireImportResources(record, authority: .rolledBack, using: stagingLease)
                try removeRecord(record.id)
                liveImportResources.removeValue(forKey: record.id)
                finishMutation(.importOperation(id: record.id, stage: .rollback))
                completedRejections.append(rollbackCompletion(record))
                continue
            }
            if record.phase != .finalize {
                // Only persisted proves the shelf request was not dispatched.
                // A cold shelfAwaiting journal has no original reply owner;
                // another add is a new write, never confirmation of that ACK.
                guard record.phase == .persisted, let shelf = record.shelfParameters else { continue }
                let ownership = try importResourceProof(for: record, using: stagingLease)
                _ = try commitSource(stagingURL.appendingPathComponent(record.stagedName), hash: record.hash) { created in
                    if let ownership { try registerSourceCreation(created, owner: ownership, using: stagingLease) }
                }
                record.phase = .shelfAwaiting
                try writeRecord(record)
                _ = try await request("bookshelf.add", try object(shelf), mutation: true,
                                      owner: .importOperation(id: record.id, stage: .shelf))
                record.phase = .finalize
                try writeRecord(record)
                finishMutation(.importOperation(id: record.id, stage: .shelf))
            }
            let finalized = try await request("import.finalize", ["rollbackToken": token], mutation: true,
                                  owner: .importOperation(id: record.id, stage: .finalize))
            try validateImportTerminal(finalized, record: record, stage: .finalize)
            try retireImportResources(record, authority: .finalized, using: stagingLease)
            try removeRecord(record.id)
            liveImportResources.removeValue(forKey: record.id)
            finishMutation(.importOperation(id: record.id, stage: .finalize))
        } catch { /* Retain receipt and source on every unresolved recovery. */ }
    }
    if completedRejections.count == 1, let completed = completedRejections.first { throw completed }
    if completedRejections.count > 1 { throw ReaderImportRollbackCompletions(completions: completedRejections) }
    return try await pendingImports()
}

func hasPendingImportAsset(_ bookIDs: Set<String>) throws -> Bool {
    try records().contains { bookIDs.contains("local:" + $0.hash) }
}

private func shelfBook(_ bookID: String) async throws -> ReaderBook? {
    struct Entry: Decodable { let book: ReaderBook? }
    return try decode(Entry.self, await request("bookshelf.get", ["sourceId": "local", "bookId": bookID])).book
}

private func requireLocal(_ book: ReaderBook) throws {
    guard book.sourceId == "local" else { throw ReaderLibraryError.unsupportedFile }
}

}
