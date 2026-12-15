import Foundation
import os
@testable import ReaderCoreBridge
import XCTest

struct HostErrorCommandEnvelope: Decodable {
    let protocolVersion: Int
    let requestId: Int64
    let method: ReaderCommandMethod
    let params: M2HostErrorParams
}

struct HostCompleteHttpCommandEnvelope: Decodable {
    let protocolVersion: Int
    let requestId: Int64
    let method: ReaderCommandMethod
    let params: M2HttpExecuteCompleteParams
}

final class RejectionHookRecorder: Sendable {
    private struct State: Sendable {
        var completeBytesCalls: Int = 0
        var sentCommands: [Data] = []
        var cancelledRequestIds: [Int64] = []
        var ackedDeliveryIds: Set<Int64> = []
        var ackWaiters: [Int64: [CheckedContinuation<Void, Never>]] = [:]
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    func recordCompleteBytesCall() {
        state.withLock { $0.completeBytesCalls += 1 }
    }

    func recordSentCommand(_ data: Data) {
        state.withLock { $0.sentCommands.append(data) }
    }

    func recordCancelledRequest(_ requestId: Int64) {
        state.withLock { $0.cancelledRequestIds.append(requestId) }
    }

    func recordAcknowledge(_ deliveryId: Int64) {
        let waiters = state.withLock { state -> [CheckedContinuation<Void, Never>] in
            state.ackedDeliveryIds.insert(deliveryId)
            return state.ackWaiters.removeValue(forKey: deliveryId) ?? []
        }
        waiters.forEach { $0.resume() }
    }

    func waitForAcknowledge(_ deliveryId: Int64) async {
        let alreadyAcked = state.withLock { $0.ackedDeliveryIds.contains(deliveryId) }
        if alreadyAcked {
            return
        }
        await withCheckedContinuation { continuation in
            let shouldResume = state.withLock { state -> Bool in
                if state.ackedDeliveryIds.contains(deliveryId) {
                    return true
                }
                state.ackWaiters[deliveryId, default: []].append(continuation)
                return false
            }
            if shouldResume {
                continuation.resume()
            }
        }
    }

    func completeBytesCalls() -> Int {
        state.withLock { $0.completeBytesCalls }
    }

    func sentCommands() -> [Data] {
        state.withLock { $0.sentCommands }
    }

    func cancelledRequestIds() -> [Int64] {
        state.withLock { $0.cancelledRequestIds }
    }

    func cancelHook() -> @Sendable (Int64, (Int64) throws -> Void) throws -> Void {
        { requestId, forward in
            self.recordCancelledRequest(requestId)
            try forward(requestId)
        }
    }

    func acknowledgeHook() -> @Sendable (Int64) -> Void {
        { deliveryId in
            self.recordAcknowledge(deliveryId)
        }
    }
}

final class InterceptingCoreTransport: CoreRuntimeTransport {
    struct Hooks: Sendable {
        var onCompleteBytes: (@Sendable (Int64, Int64, Data, Data, (Int64, Int64, Data, Data) throws -> Void) throws -> Void)?
        var onSend: (@Sendable (Data, (Data) throws -> Void) throws -> Void)?
        var onCancel: (@Sendable (Int64, (Int64) throws -> Void) throws -> Void)?
        var onEvent: (@Sendable (Data, @escaping @Sendable (Data) -> Void) -> Void)?
        var onAcknowledge: (@Sendable (Int64) -> Void)?
    }

    private let inner: CoreTransport
    private let outerSink: CallbackSink
    private let hooks: Hooks
    private let forwardTask: Task<Void, Never>?

    init(config: ReaderRuntimeConfig, sink: CallbackSink, hooks: Hooks) throws {
        self.outerSink = sink
        self.hooks = hooks
        if let onEvent = hooks.onEvent {
            let (stream, continuation) = AsyncStream<Data>.makeStream(bufferingPolicy: .unbounded)
            self.inner = try CoreTransport(config: config, sink: CallbackSink(continuation))
            self.forwardTask = Task.detached {
                for await bytes in stream {
                    onEvent(bytes) { forwarded in
                        Self.forwardToSink(forwarded, sink: sink)
                    }
                }
                sink.finish()
            }
        } else {
            self.inner = try CoreTransport(config: config, sink: sink)
            self.forwardTask = nil
        }
    }

    private static func forwardToSink(_ data: Data, sink: CallbackSink) {
        data.withUnsafeBytes { raw in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress, !data.isEmpty else { return }
            sink.receive(base, count: data.count)
        }
    }

    func send(_ bytes: Data) throws {
        if let onSend = hooks.onSend {
            try onSend(bytes) { try inner.send($0) }
        } else {
            try inner.send(bytes)
        }
    }

    func completeHostRequestBytes(requestId: Int64, operationId: Int64, metadata: Data, body: Data) throws {
        if let onCompleteBytes = hooks.onCompleteBytes {
            try onCompleteBytes(requestId, operationId, metadata, body) { reqId, opId, meta, data in
                try inner.completeHostRequestBytes(requestId: reqId, operationId: opId, metadata: meta, body: data)
            }
        } else {
            try inner.completeHostRequestBytes(requestId: requestId, operationId: operationId, metadata: metadata, body: body)
        }
    }

    func cancel(_ id: Int64) throws {
        if let onCancel = hooks.onCancel {
            try onCancel(id) { try inner.cancel($0) }
        } else {
            try inner.cancel(id)
        }
    }

    func acknowledge(_ id: Int64) throws {
        try inner.acknowledge(id)
        hooks.onAcknowledge?(id)
    }

    func performMangaAsset(
        _ action: CoreMangaAssets.Action,
        for request: M3MangaResourceTransferHostRequest
    ) throws -> CoreMangaAssets.Result {
        try inner.performMangaAsset(action, for: request)
    }

    func destroy() {
        inner.destroy()
        if forwardTask != nil {
            outerSink.finish()
        }
    }
}

actor StubRejectionHttpHost: CoreHost {
    nonisolated let capabilities: [ReaderHostCapability] = [.httpExecute]

    private let gated: Bool
    private let replyProvider: (@Sendable (CoreNetworkHostRequest, Int64) -> CoreHostReply)?
    private var entryContinuations: [CheckedContinuation<Int64, Never>] = []
    private var arrivedOperations: [Int64] = []
    private var releaseContinuations: [Int64: CheckedContinuation<Void, Never>] = [:]
    private var discardWaiters: [(target: Int, continuation: CheckedContinuation<Void, Never>)] = []
    private(set) var discardUnsentCount = 0

    init(
        gated: Bool = false,
        replyProvider: (@Sendable (CoreNetworkHostRequest, Int64) -> CoreHostReply)? = nil
    ) {
        self.gated = gated
        self.replyProvider = replyProvider
    }

    func execute(_ request: ReaderHostRequestEvent) async -> CoreHostReply {
        .failure(.init(
            operationId: request.operationId,
            error: .init(code: .unknownMethod, message: "Unsupported", retryable: false)
        ))
    }

    func executeNetwork(_ request: CoreNetworkHostRequest, operationId: Int64) async -> CoreHostReply {
        if gated {
            if let waiter = entryContinuations.first {
                entryContinuations.removeFirst()
                waiter.resume(returning: operationId)
            } else {
                arrivedOperations.append(operationId)
            }
            await withCheckedContinuation { continuation in
                releaseContinuations[operationId] = continuation
            }
        }
        if let replyProvider {
            return replyProvider(request, operationId)
        }
        return .httpBytes(CoreRawHttpResponse(
            metadata: CoreRawHttpMetadata(status: 200),
            body: Data("ok".utf8)
        ))
    }

    func discardUnsent(_ reply: CoreHostReply) async {
        discardUnsentCount += 1
        var remaining: [(target: Int, continuation: CheckedContinuation<Void, Never>)] = []
        for waiter in discardWaiters {
            if waiter.target <= discardUnsentCount {
                waiter.continuation.resume()
            } else {
                remaining.append(waiter)
            }
        }
        discardWaiters = remaining
    }

    func waitForDiscard(count: Int) async {
        if discardUnsentCount >= count {
            return
        }
        await withCheckedContinuation { continuation in
            discardWaiters.append((count, continuation))
        }
    }

    func waitForEntry() async -> Int64 {
        if !arrivedOperations.isEmpty {
            return arrivedOperations.removeFirst()
        }
        return await withCheckedContinuation { continuation in
            entryContinuations.append(continuation)
        }
    }

    func release(operationId: Int64) {
        releaseContinuations.removeValue(forKey: operationId)?.resume()
    }
}

@MainActor
final class CoreRuntimeActorRejectionTests: XCTestCase {
    private let stubRequestURL = "http://127.0.0.1/host/document"

    func testBusyRejectionEmitsRetryableBusyAndPreservesRuntime() async throws {
        let host = StubRejectionHttpHost()
        let recorder = RejectionHookRecorder()
        let hooks = InterceptingCoreTransport.Hooks(
            onCompleteBytes: { _, _, _, _, _ in
                throw CoreBridgeFailure.native(
                    operation: "rc_runtime_complete_host_request_bytes",
                    status: CoreSendRejectionStatus.busy.rawStatus,
                    diagnostic: "runtime command queue busy"
                )
            },
            onSend: { data, forward in
                if RejectionTestSupport.isHostErrorCommand(data) {
                    recorder.recordSentCommand(data)
                }
                try forward(data)
            }
        )

        try await RejectionTestSupport.withInterceptedRuntime(directory: try isolatedRoot(), host: host, hooks: hooks) { runtime in
            do {
                _ = try await runtime.request(
                    ReaderM2.runtimeHostSmokeHttpExecute,
                    .init(params: .init(url: stubRequestURL))
                )
                XCTFail("RC_SEND_BUSY must settle the failing HTTP request with error")
            } catch let error as CoreRequestFailure {
                XCTAssertEqual(error.m2Value.code, .busy)
                XCTAssertTrue(error.m2Value.retryable)
                XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.code, .internal)
                XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.phase, .runtime)
                XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.message, "runtime command queue busy")
                XCTAssertEqual(
                    error.m2Value.details?.host?.diagnostics?.details?["category"],
                    .string("HOST_HTTP_RESPONSE_BUSY")
                )
            }

            let commands = recorder.sentCommands()
            XCTAssertEqual(commands.count, 1)
            let envelope = try JSONDecoder().decode(HostErrorCommandEnvelope.self, from: try XCTUnwrap(commands.first))
            XCTAssertEqual(envelope.method, .hostError)
            XCTAssertEqual(envelope.params.error.code, .busy)
            XCTAssertTrue(envelope.params.error.retryable)
            XCTAssertEqual(envelope.params.error.message, "runtime command queue busy")
            XCTAssertEqual(envelope.params.error.details?["category"], .string("HOST_HTTP_RESPONSE_BUSY"))
            XCTAssertEqual(envelope.params.diagnostics?.code, .internal)
            XCTAssertEqual(envelope.params.diagnostics?.phase, .runtime)
            XCTAssertEqual(envelope.params.diagnostics?.message, "runtime command queue busy")
            XCTAssertEqual(envelope.params.diagnostics?.details?["category"], .string("HOST_HTTP_RESPONSE_BUSY"))

            let discarded = await host.discardUnsentCount
            XCTAssertEqual(discarded, 0)
            try await RejectionTestSupport.assertRuntimeHealthy(runtime)
        }
    }

    func testInvalidCommandAndResourceExhaustedSettleViaHostErrorAndPreserveRuntime() async throws {
        let host = StubRejectionHttpHost()
        let recorder = RejectionHookRecorder()
        let injectedStatus = OSAllocatedUnfairLock<CoreSendRejectionStatus?>(initialState: nil)
        let hooks = InterceptingCoreTransport.Hooks(
            onCompleteBytes: { requestId, operationId, metadata, body, forward in
                if let status = injectedStatus.withLock({ $0 }) {
                    throw CoreBridgeFailure.native(
                        operation: "rc_runtime_complete_host_request_bytes",
                        status: status.rawStatus,
                        diagnostic: status == .invalidCommand ? "invalid command" : "resource exhausted"
                    )
                }
                try forward(requestId, operationId, metadata, body)
            },
            onSend: { data, forward in
                if RejectionTestSupport.isHostErrorCommand(data) {
                    recorder.recordSentCommand(data)
                }
                try forward(data)
            }
        )

        try await RejectionTestSupport.withInterceptedRuntime(directory: try isolatedRoot(), host: host, hooks: hooks) { runtime in
            let cases: [(CoreSendRejectionStatus, String)] = [
                (.invalidCommand, "invalid command"),
                (.resourceExhausted, "resource exhausted"),
            ]
            for (index, item) in cases.enumerated() {
                injectedStatus.withLock { $0 = item.0 }
                do {
                    _ = try await runtime.request(
                        ReaderM2.runtimeHostSmokeHttpExecute,
                        .init(params: .init(url: stubRequestURL))
                    )
                    XCTFail("\(item.0) rejection must settle the HTTP request with error")
                } catch let error as CoreRequestFailure {
                    XCTAssertEqual(error.m2Value.code, .internal)
                    XCTAssertFalse(error.m2Value.retryable)
                    XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.code, .invalidResponse)
                    XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.phase, .response)
                    XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.message, item.1)
                    XCTAssertEqual(
                        error.m2Value.details?.host?.diagnostics?.details?["category"],
                        .string("HOST_HTTP_RESPONSE_INVALID")
                    )
                }
                let commands = recorder.sentCommands()
                XCTAssertEqual(commands.count, index + 1)
                let envelope = try JSONDecoder().decode(
                    HostErrorCommandEnvelope.self,
                    from: try XCTUnwrap(commands.last)
                )
                XCTAssertEqual(envelope.method, .hostError)
                XCTAssertEqual(envelope.params.error.code, .internal)
                XCTAssertFalse(envelope.params.error.retryable)
                XCTAssertEqual(envelope.params.error.message, item.1)
                XCTAssertEqual(envelope.params.error.details?["category"], .string("HOST_HTTP_RESPONSE_INVALID"))
                XCTAssertEqual(envelope.params.diagnostics?.code, .invalidResponse)
                XCTAssertEqual(envelope.params.diagnostics?.phase, .response)
                XCTAssertEqual(envelope.params.diagnostics?.message, item.1)
                XCTAssertEqual(envelope.params.diagnostics?.details?["category"], .string("HOST_HTTP_RESPONSE_INVALID"))
            }

            injectedStatus.withLock { $0 = nil }
            let healthyResponse = try await runtime.request(
                ReaderM2.runtimeHostSmokeHttpExecute,
                .init(params: .init(url: stubRequestURL))
            )
            XCTAssertEqual(healthyResponse.value.status, 200)
            let discarded = await host.discardUnsentCount
            XCTAssertEqual(discarded, 0)
            try await RejectionTestSupport.assertRuntimeHealthy(runtime)
        }
    }

    func testSecondaryHostErrorSendFailureCancelsOperationAndPreservesRuntime() async throws {
        let host = StubRejectionHttpHost()
        let recorder = RejectionHookRecorder()
        let hooks = InterceptingCoreTransport.Hooks(
            onCompleteBytes: { _, _, _, _, _ in
                throw CoreBridgeFailure.native(
                    operation: "rc_runtime_complete_host_request_bytes",
                    status: CoreSendRejectionStatus.busy.rawStatus,
                    diagnostic: "primary busy"
                )
            },
            onSend: { data, forward in
                if RejectionTestSupport.isHostErrorCommand(data) {
                    throw CoreBridgeFailure.native(
                        operation: "rc_runtime_send",
                        status: CoreSendRejectionStatus.busy.rawStatus,
                        diagnostic: "secondary host.error busy"
                    )
                }
                try forward(data)
            },
            onCancel: recorder.cancelHook()
        )

        try await RejectionTestSupport.withInterceptedRuntime(directory: try isolatedRoot(), host: host, hooks: hooks) { runtime in
            let dispatched = try await RejectionTestSupport.launchDispatchedRequest(runtime: runtime, url: stubRequestURL)
            do {
                _ = try await dispatched.task.value
                XCTFail("Secondary host.error send failure must cancel the operation")
            } catch let error as CoreRequestFailure {
                XCTAssertEqual(error.m2Value.code, .cancelled)
                XCTAssertEqual(recorder.cancelledRequestIds(), [dispatched.owner.requestId])
            }

            await host.waitForDiscard(count: 1)
            let discarded = await host.discardUnsentCount
            XCTAssertEqual(discarded, 1)
            try await RejectionTestSupport.assertRuntimeHealthy(runtime)
        }
    }

    func testAlreadyCancelledRequestDropsLateHttpReplyWithoutCallingCompleteBytes() async throws {
        // Cancelling before host completion causes `respond(operationId:reply:)` to drop `.httpBytes`
        // before `completeHostRequestBytes`, keeping Core clean and the runtime alive.
        let host = StubRejectionHttpHost(gated: true)
        let recorder = RejectionHookRecorder()
        let hooks = InterceptingCoreTransport.Hooks(
            onCompleteBytes: { _, _, _, _, _ in
                recorder.recordCompleteBytesCall()
            },
            onCancel: recorder.cancelHook()
        )

        try await RejectionTestSupport.withInterceptedRuntime(directory: try isolatedRoot(), host: host, hooks: hooks) { runtime in
            let dispatched = try await RejectionTestSupport.launchDispatchedRequest(runtime: runtime, url: stubRequestURL)
            let operationId = await host.waitForEntry()
            try await runtime.cancel(dispatched.owner)
            await host.release(operationId: operationId)

            do {
                _ = try await dispatched.task.value
                XCTFail("Cancelled pending request must fail with cancelled")
            } catch let error as CoreRequestFailure {
                XCTAssertEqual(error.m2Value.code, .cancelled)
            }

            await host.waitForDiscard(count: 1)
            XCTAssertEqual(recorder.completeBytesCalls(), 0)
            let discarded = await host.discardUnsentCount
            XCTAssertEqual(discarded, 1)
            XCTAssertEqual(recorder.cancelledRequestIds(), [dispatched.owner.requestId])
            try await RejectionTestSupport.assertRuntimeHealthy(runtime)
        }
    }

    func testProtocolErrorWhenUncancelledCancelsOperationWithoutTearingDownOtherRequests() async throws {
        let host = StubRejectionHttpHost(gated: true)
        let recorder = RejectionHookRecorder()
        let rejectedOperation = OSAllocatedUnfairLock<Int64?>(initialState: nil)
        let hooks = InterceptingCoreTransport.Hooks(
            onCompleteBytes: { requestId, operationId, metadata, body, forward in
                if rejectedOperation.withLock({ $0 == operationId }) {
                    throw CoreBridgeFailure.native(
                        operation: "rc_runtime_complete_host_request_bytes",
                        status: CoreSendRejectionStatus.protocolError.rawStatus,
                        diagnostic: "protocol error"
                    )
                }
                try forward(requestId, operationId, metadata, body)
            },
            onCancel: recorder.cancelHook()
        )

        try await RejectionTestSupport.withInterceptedRuntime(directory: try isolatedRoot(), host: host, hooks: hooks) { runtime in
            let reqA = try await RejectionTestSupport.launchDispatchedRequest(runtime: runtime, url: stubRequestURL + "?req=a")
            let opIdA = await host.waitForEntry()
            rejectedOperation.withLock { $0 = opIdA }

            let reqB = try await RejectionTestSupport.launchDispatchedRequest(runtime: runtime, url: stubRequestURL + "?req=b")
            let opIdB = await host.waitForEntry()

            await host.release(operationId: opIdA)
            do {
                _ = try await reqA.task.value
                XCTFail("Uncancelled RC_SEND_PROTOCOL_ERROR must cancel the failing operation")
            } catch let error as CoreRequestFailure {
                XCTAssertEqual(error.m2Value.code, .cancelled)
            }
            await host.waitForDiscard(count: 1)
            XCTAssertEqual(recorder.cancelledRequestIds(), [reqA.owner.requestId])
            let discarded = await host.discardUnsentCount
            XCTAssertEqual(discarded, 1)

            await host.release(operationId: opIdB)
            let responseB = try await reqB.task.value
            XCTAssertEqual(responseB.value.status, 200)
            XCTAssertEqual(responseB.value.body, "ok")

            try await RejectionTestSupport.assertRuntimeHealthy(runtime)
        }
    }
}

enum RejectionTestSupport {
    static let stubRequestURL = "http://127.0.0.1/host/document"

    static func isHostErrorCommand(_ data: Data) -> Bool {
        (try? JSONDecoder().decode(HostErrorCommandEnvelope.self, from: data).method) == .hostError
    }

    static func isHostCompleteCommand(_ data: Data) -> Bool {
        (try? JSONDecoder().decode(HostCompleteHttpCommandEnvelope.self, from: data).method) == .hostComplete
    }

    @MainActor
    static func assertNoPendingHostOperations(
        _ runtime: CoreRuntimeActor,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        let status = try await runtime.request(ReaderM1.runtimeStatus, .init(includeCapacity: true)).value
        XCTAssertEqual(status.pendingHostOperationCount, 0, file: file, line: line)
        XCTAssertTrue(status.pendingHostOperations.isEmpty, file: file, line: line)
        XCTAssertEqual(status.activeRequestCount, 0, file: file, line: line)
        XCTAssertTrue(status.activeRequestIds.isEmpty, file: file, line: line)
    }

    @MainActor
    static func assertRuntimeHealthy(
        _ runtime: CoreRuntimeActor,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        let info = try await runtime.request(ReaderM1.coreInfo, .init()).value
        XCTAssertEqual(info.sqliteUserVersion, 50, file: file, line: line)
        try await assertNoPendingHostOperations(runtime, file: file, line: line)
    }

    @MainActor
    static func launchDispatchedRequest(
        runtime: CoreRuntimeActor,
        url: String
    ) async throws -> (owner: CoreOperationID, task: Task<CoreOperation<M2HostHttpResponse>, any Error>) {
        let dispatch = AsyncStream<CoreOperationID>.makeStream(bufferingPolicy: .unbounded)
        let task = Task {
            do {
                let operation = try await runtime.request(
                    ReaderM2.runtimeHostSmokeHttpExecute,
                    .init(params: .init(url: url))
                ) { id in
                    dispatch.continuation.yield(id)
                    dispatch.continuation.finish()
                }
                dispatch.continuation.finish()
                return operation
            } catch {
                dispatch.continuation.finish()
                throw error
            }
        }
        var iterator = dispatch.stream.makeAsyncIterator()
        guard let owner = await iterator.next() else {
            task.cancel()
            throw CoreBridgeFailure.closed
        }
        return (owner, task)
    }

    @MainActor
    static func withInterceptedRuntime(
        directory: URL,
        host: any CoreHost,
        hooks: InterceptingCoreTransport.Hooks,
        _ exercise: (CoreRuntimeActor) async throws -> Void
    ) async throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let runtime = try await CoreRuntimeActor.open(
            config: ReaderRuntimeConfig(dataDirectory: directory.path, freshStorageFormat: .library50),
            host: host
        ) { config, sink in
            try InterceptingCoreTransport(config: config, sink: sink, hooks: hooks)
        }
        do { try await exercise(runtime) }
        catch {
            await runtime.close()
            throw error
        }
        await runtime.close()
    }
}
