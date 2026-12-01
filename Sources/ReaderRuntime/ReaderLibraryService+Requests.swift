import Foundation
import CryptoKit
#if canImport(ReaderCoreClient)
import ReaderCoreClient
#endif

extension ReaderLibraryService {
func request(_ method: String, _ params: [String: Any], mutation: Bool = false,
                     timeout: TimeInterval = 30, owner: PendingMutationOwner? = nil,
                     onSendAttempt: (() -> Void)? = nil,
                     onReadPublicationFence: ((Bool) -> Void)? = nil,
                     localImportV2Replay: Bool = false,
                     searchTraceAttempt: ReaderSearchTraceAttempt? = nil,
                     sourceExecutionObservationID: UUID? = nil) async throws -> Data {
    guard !isClosed else { throw ReaderLibraryError.closed }
    if let observationID = sourceExecutionObservationID {
        guard sourceExecutionCloseOwners.isEmpty,
              sourceExecutionObservations.values.contains(where: { $0.id == observationID }) else { throw CancellationError() }
    }
    if !mutation { try Task.checkCancellation() }
    if mutation {
        guard let owner else { throw ReaderLibraryError.invalidResponse("missing mutation owner") }
        if unresolvedWrites.values.contains(where: { $0.owner == owner && $0.localV2Proof == nil }) {
            var permitted = false
            if localImportV2Replay { permitted = try permitsLocalV2Replay(method, parameters: params, owner: owner) }
            guard permitted else { throw ReaderLibraryError.operationPending(method) }
        }
    }
    requestID += 1
    let id = requestID
    let downloadIdentity = mutation
        ? downloadStatusIdentity(method: method, parameters: params, owner: owner, requestID: id) : nil
    let searchTrace = !mutation && method == "book.search"
        ? searchTraceAttempt?.bind(requestID: id, sourceID: params["sourceId"] as? String) : nil
    hostTransport?.bind(requestID: id, sourceID: params["sourceId"] as? String, searchTrace: searchTrace)
    if mutation, let owner {
        // Reserve the owner before the first suspension, not only after a
        // deadline: actor reentrancy cannot dispatch a competing write.
        var pending = PendingMutation(method: method, owner: owner, terminal: nil, downloadStatusIdentity: downloadIdentity)
        if method.hasPrefix("import.local."), method.hasSuffix(".v2"), let raw = params["binding"] as? [String: Any] {
            pending.localV2RequestBinding = try decode(LocalImportV2Binding.self, JSONSerialization.data(withJSONObject: raw))
        }
        unresolvedWrites[id] = pending
    }
    do {
        onSendAttempt?() // Infallible: after reservation, immediately before the actual send attempt.
        searchTrace?.emit(.coreSendAttempt)
        try client.send(method: method, requestId: id, params: params)
        searchTrace?.emit(.coreSent)
        invalidateDownloadStatus(downloadIdentity, phase: .submitted)
    }
    catch {
        searchTrace?.emit(.coreSendFailed, outcome: .failure(error))
        unresolvedWrites.removeValue(forKey: id)
        hostTransport?.finish(requestID: id)
        throw error
    }
    activeRequests.insert(id)
    var terminalSeen = false
    var cancellationConfirmed = false
    defer {
        searchTrace?.emit(.coreObservationEnded, outcome: Task.isCancelled ? .cancelled : nil)
        activeRequests.remove(id)
        if !mutation {
            if !terminalSeen {
                client.retireReadRequest(requestId: id)
                searchTrace?.emit(.coreReadRetired)
            }
            // The transport retains cancellation until any queued/running
            // Host work has actually exited, then releases this read ID.
            hostTransport?.retireRead(requestID: id)
        } else if terminalSeen { hostTransport?.finish(requestID: id) }
        else { startPendingHostPump(requestID: id) }
        if !mutation { onReadPublicationFence?(terminalSeen || cancellationConfirmed) }
        if let searchTrace { startSourceExecutionObservation(searchTrace) }
    }
    let deadline = timing.now() + timeout
    var cancellationSent = false
    while true {
        // A write deadline ends this observer, not the already dispatched
        // Core job. Check before polling so even timeout:0 has one owner.
        if mutation && timing.now() >= deadline { throw ReaderLibraryError.operationPending(method) }
        if !mutation && Task.isCancelled && !cancellationSent {
            try cancelObservedRead(client: client, requestID: id, searchTrace: searchTrace)
            cancellationConfirmed = true
            hostTransport?.cancel(requestID: id)
            cancellationSent = true
        }
        if let result = client.pollEvent(requestId: id) {
            if case .success(let event) = result, event.requestId == id,
               ["result", "error"].contains(event.type) {
                let outcome: ReaderSearchTraceEvent.Outcome = event.type == "result" ? .succeeded
                    : event.coreError?.code == "CANCELLED" ? .cancelled : .failed
                searchTrace?.emit(.coreTerminal, outcome: outcome)
                invalidateDownloadStatus(downloadIdentity, phase: .terminal)
            }
            if case .success(let event) = result, event.requestId == id,
               ["result", "error"].contains(event.type) { terminalSeen = true }
            if cancellationSent { throw CancellationError() }
            if case .success(let event) = result, event.type == "host.request" {
                if mutation {
                    queuePendingHostRequest(event, requestID: id)
                    _ = try await handleQueuedMutationHostRequest(requestID: id, late: false)
                } else {
                    guard let transport = hostTransport, let native = client as? ReaderCoreClient else {
                        throw ReaderLibraryError.invalidResponse("Host capability is not configured")
                    }
                    do {
                        // Host work is an awaited continuation. A structured
                        // task group would wait for an uncooperative Host
                        // child while leaving its scope, so the expired
                        // read must be released through an unstructured
                        // continuation and cancel the child independently.
                        try await awaitReadHostRequest(event: event, requestID: id,
                                                       deadline: deadline, transport: transport,
                                                       client: native, timing: timing, searchTrace: searchTrace)
                    } catch is ReaderRequestDeadlineExceeded {
                        // Reads are cancellable observations. Stop the
                        // in-flight Host request and Core read together;
                        // unlike a mutation this cannot discard an
                        // unknown durable write.
                        do {
                            try cancelObservedRead(client: client, requestID: id, searchTrace: searchTrace)
                            cancellationConfirmed = true
                        } catch { }
                        hostTransport?.cancel(requestID: id)
                        throw ReaderLibraryError.invalidResponse("timeout: " + method)
                    }
                }
                continue
            }
            if case .success(let event) = result, !["result", "error"].contains(event.type) { continue }
            if mutation, let owner, case .success(let event) = result,
               event.requestId == id, ["result", "error"].contains(event.type) {
                // Retain successful ACKs until their business owner has
                // persisted/applied them, including Host journal I/O errors.
                var pending = unresolvedWrites[id] ?? PendingMutation(method: method, owner: owner, terminal: nil,
                                                                      downloadStatusIdentity: downloadIdentity)
                pending.terminal = result
                unresolvedWrites[id] = pending
            }
            let data: Data
            do { data = try responseData(result, method: method, requestID: id) }
            catch {
                if Self.isDefiniteMutationRejection(error) { unresolvedWrites.removeValue(forKey: id) }
                throw error
            }
            return data
        }
        if !mutation && Task.isCancelled && !cancellationSent {
            try cancelObservedRead(client: client, requestID: id, searchTrace: searchTrace)
            cancellationConfirmed = true
            hostTransport?.cancel(requestID: id)
            cancellationSent = true
        }
        if timing.now() >= deadline {
            // A timeout after dispatch is not a write rejection. Do not cancel,
            // delete assets, or report rollback without an authoritative receipt.
            if mutation { throw ReaderLibraryError.operationPending(method) }
            do {
                try cancelObservedRead(client: client, requestID: id, searchTrace: searchTrace)
                cancellationConfirmed = true
            } catch { }
            hostTransport?.cancel(requestID: id)
            throw ReaderLibraryError.invalidResponse("timeout: " + method)
        }
        await timing.suspend()
    }
}

/// The original read's observer can end before Core's accepted execution
/// scopes do. This optional observer owns only fresh runtime.status replies.
func startSourceExecutionObservation(_ trace: ReaderSearchTraceBinding) {
    guard sourceExecutionObservations[trace.requestID] == nil else { return }
    trace.emit(.coreExecutionObservationStarted)
    guard !isClosed, sourceExecutionCloseOwners.isEmpty else {
        trace.emit(.coreExecutionObservationEnded, coreExecutionObservationOutcome: .runtimeClosing)
        return
    }
    guard sourceExecutionObservations.count < 4, trace.recording.admitSourceExecutionObservation() else {
        trace.emit(.coreExecutionObservationEnded, coreExecutionObservationOutcome: .limited)
        return
    }
    let id = UUID(), deadline = timing.now() + 2
    let task = Task(priority: .utility) { [weak self] in
        guard let self else {
            trace.recording.endSourceExecutionObservation()
            trace.emit(.coreExecutionObservationEnded, coreExecutionObservationOutcome: .runtimeClosing)
            return
        }
        await self.observeSourceExecution(trace, id: id, deadline: deadline)
    }
    sourceExecutionObservations[trace.requestID] = .init(id: id, task: task)
}

func observeSourceExecution(_ trace: ReaderSearchTraceBinding, id: UUID, deadline: TimeInterval) async {
    var outcome: ReaderSearchTraceEvent.CoreExecutionObservationOutcome = .limited
    var last: ReaderSearchTraceEvent.CoreExecutionSummary?
    defer {
        if sourceExecutionObservations[trace.requestID]?.id == id { sourceExecutionObservations[trace.requestID] = nil }
        trace.recording.endSourceExecutionObservation()
        trace.emit(.coreExecutionObservationEnded, coreExecutionSummary: last, coreExecutionObservationOutcome: outcome)
    }
    for sample in 0..<20 {
        guard !isClosed, sourceExecutionCloseOwners.isEmpty, !Task.isCancelled else { outcome = .runtimeClosing; return }
        let remaining = deadline - timing.now()
        guard remaining > 0 else { outcome = .timedOut; return }
        guard trace.recording.reserveSourceExecutionSample() else { outcome = .limited; return }
        let data: Data
        do {
            // Neither this request nor its cancellation inherits a search
            // attempt. Only its own request ID is polled by the normal router.
            data = try await ReaderSearchTraceContext.$attempt.withValue(nil) {
                try await request("runtime.status", ["includeSourceExecution": true],
                                  timeout: min(0.25, remaining), searchTraceAttempt: nil,
                                  sourceExecutionObservationID: id)
            }
        } catch {
            if isClosed || !sourceExecutionCloseOwners.isEmpty || Task.isCancelled { outcome = .runtimeClosing }
            else if timing.now() >= deadline { outcome = .timedOut }
            else { outcome = .failed }
            return
        }
        guard !isClosed, sourceExecutionCloseOwners.isEmpty, !Task.isCancelled else { outcome = .runtimeClosing; return }
        guard timing.now() < deadline else { outcome = .timedOut; return }
        let snapshot: ReaderSourceExecutionStatus
        do { snapshot = try JSONDecoder().decode(ReaderSourceExecutionStatus.self, from: data) }
        catch { outcome = .invalidSnapshot; return }
        guard snapshot.sourceExecution.trackedMethods == ["book.search"] else { outcome = .invalidSnapshot; return }
        let matches = snapshot.sourceExecution.requests.filter { $0.requestId == trace.requestID }
        guard matches.count == 1, let current = matches.first else { outcome = .unknown; return }
        guard current.isCoherent, !current.retired || current.isStrictlyRetired else { outcome = .invalidSnapshot; return }
        trace.emit(.coreExecutionSnapshotObserved, coreExecutionSummary: current)
        if let previous = last, previous.generation != current.generation { outcome = .generationChanged; return }
        last = current
        if current.isStrictlyRetired { outcome = .retired; return }
        if sample == 19 { return }
        let pause = min(0.1, max(0, deadline - timing.now()))
        do { try await sourceExecutionPause(pause) }
        catch { outcome = .runtimeClosing; return }
    }
}

/// Queues a consumed original Host envelope before any suspension. The
/// operation ID is deduplicated within this exact request/owner lifetime.
func queuePendingHostRequest(_ event: ReaderCoreEvent, requestID: UInt64) {
    guard var pending = unresolvedWrites[requestID], pending.terminal == nil else { return }
    guard event.requestId == requestID else {
        pending.uncertainHostRequests.append(event)
        unresolvedWrites[requestID] = pending
        return
    }
    if let operationID = event.operationId,
       !pending.seenHostOperations.insert(operationID).inserted { return }
    pending.queuedHostRequests.append(event)
    unresolvedWrites[requestID] = pending
    invalidateDownloadStatus(pending.downloadStatusIdentity, phase: .hostRequest)
}

func handleQueuedMutationHostRequest(requestID: UInt64, late: Bool) async throws -> Bool {
    guard var pending = unresolvedWrites[requestID], !pending.queuedHostRequests.isEmpty else { return false }
    // A test client or missing capability does not authorize consuming and
    // losing the envelope. Keep it available to its original owner.
    guard let transport = hostTransport, let native = client as? ReaderCoreClient else {
        throw ReaderLibraryError.invalidResponse("Host capability is not configured")
    }
    let event = pending.queuedHostRequests.removeFirst()
    pending.executingHostRequest = event
    unresolvedWrites[requestID] = pending
    do { try await transport.handle(event, client: native, cancellableRead: false) }
    catch {
        if var current = unresolvedWrites[requestID] {
            current.executingHostRequest = nil
            // handle may already have performed HTTP before a control ACK
            // failed. Retain that uncertainty; never rerun its I/O blindly.
            current.uncertainHostRequests.append(event)
            unresolvedWrites[requestID] = current
        }
        throw error
    }
    if var current = unresolvedWrites[requestID] {
        current.executingHostRequest = nil
        if late { current.lateHostHandledCount += 1 }
        unresolvedWrites[requestID] = current
    }
    return true
}

func startPendingHostPump(requestID: UInt64) {
    guard !isClosed, !activeRequests.contains(requestID), pendingHostPumps[requestID] == nil,
          unresolvedWrites[requestID]?.terminal == nil, unresolvedWrites[requestID] != nil,
          hostTransport != nil, client is ReaderCoreClient else { return }
    // Reserve synchronously, before Task can run: the sync drain and every
    // owner reconciliation must see exactly one poller for this request.
    activeRequests.insert(requestID)
    pendingHostPumps[requestID] = Task { [weak self] in
        guard let self else { return }
        await self.pumpPendingHostRequests(requestID: requestID)
    }
}

func pumpPendingHostRequests(requestID: UInt64) async {
    defer {
        activeRequests.remove(requestID)
        pendingHostPumps[requestID] = nil
    }
    var idleDeadline = timing.now() + 30
    while !isClosed, let pending = unresolvedWrites[requestID], pending.terminal == nil {
        if !pending.queuedHostRequests.isEmpty {
            do { _ = try await handleQueuedMutationHostRequest(requestID: requestID, late: true) }
            catch { return }
            idleDeadline = timing.now() + 30
            continue
        }
        if let reply = client.pollEvent(requestId: requestID) {
            if case .success(let event) = reply {
                if event.type == "host.request" {
                    queuePendingHostRequest(event, requestID: requestID)
                } else if event.requestId == requestID, ["result", "error"].contains(event.type) {
                    if var current = unresolvedWrites[requestID] {
                        current.terminal = reply
                        unresolvedWrites[requestID] = current
                        invalidateDownloadStatus(current.downloadStatusIdentity, phase: .terminal)
                    }
                    hostTransport?.finish(requestID: requestID)
                    return
                }
            }
            continue
        }
        // Idle retirement neither cancels Core nor acknowledges the job.
        // Its original journal and any queued envelopes survive; a later
        // original-owner drain can resume this same request ID.
        if timing.now() >= idleDeadline { return }
        await timing.suspend()
    }
}

}
