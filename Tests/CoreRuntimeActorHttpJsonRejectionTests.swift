import Foundation
import os
@testable import ReaderCoreBridge
import XCTest

private final class AsyncControlErrorCoordinator: Sendable {
    private struct EventRecord: Sendable {
        let requestId: Int64
        let type: String
        let code: String?
        let deliveryId: Int64?
    }

    private struct HeldEvent: Sendable {
        let deliveryId: Int64
        let data: Data
        let forward: @Sendable (Data) -> Void
    }

    private struct State: Sendable {
        var controlRequestId: Int64?
        var events: [EventRecord] = []
        var heldEvent: HeldEvent?
        var heldWaiters: [CheckedContinuation<Int64, Never>] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    func setControlRequestId(_ requestId: Int64) {
        state.withLock { $0.controlRequestId = requestId }
    }

    func controlRequestId() -> Int64? {
        state.withLock { $0.controlRequestId }
    }

    func handleEvent(
        _ data: Data,
        holdControlError: Bool,
        forward: @escaping @Sendable (Data) -> Void
    ) {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let requestId = (object["requestId"] as? NSNumber)?.int64Value,
              let type = object["type"] as? String else {
            forward(data)
            return
        }
        let deliveryId = (object["deliveryId"] as? NSNumber)?.int64Value
        let errorObject = object["error"] as? [String: Any]
        let code = errorObject?["code"] as? String
        let record = EventRecord(requestId: requestId, type: type, code: code, deliveryId: deliveryId)

        let heldToResume: [CheckedContinuation<Int64, Never>]? = state.withLock { state in
            state.events.append(record)
            if holdControlError,
               let controlId = state.controlRequestId,
               requestId == controlId,
               type == "error",
               let deliveryId {
                state.heldEvent = HeldEvent(deliveryId: deliveryId, data: data, forward: forward)
                let waiters = state.heldWaiters
                state.heldWaiters.removeAll()
                return waiters
            }
            return nil
        }

        if let waiters = heldToResume {
            if let deliveryId {
                waiters.forEach { $0.resume(returning: deliveryId) }
            }
            return
        }
        forward(data)
    }

    func waitForHeldControlError() async -> Int64 {
        let existing = state.withLock { $0.heldEvent?.deliveryId }
        if let existing {
            return existing
        }
        return await withCheckedContinuation { continuation in
            let existing = state.withLock { state -> Int64? in
                if let held = state.heldEvent {
                    return held.deliveryId
                }
                state.heldWaiters.append(continuation)
                return nil
            }
            if let existing {
                continuation.resume(returning: existing)
            }
        }
    }

    func releaseHeldControlError() {
        let held = state.withLock { state -> HeldEvent? in
            let event = state.heldEvent
            state.heldEvent = nil
            return event
        }
        if let held {
            held.forward(held.data)
        }
    }

    func recordedEventSummary() -> [(requestId: Int64, type: String, code: String?)] {
        state.withLock { $0.events.map { ($0.requestId, $0.type, $0.code) } }
    }
}

@MainActor
final class CoreRuntimeActorHttpJsonRejectionTests: XCTestCase {
    private nonisolated static let pngBytes = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])

    func testConcurrentHttpJsonBinaryPayloadBusyPreservesRuntimeAndSiblingRequest() async throws {
        let recorder = RejectionHookRecorder()
        let host = StubRejectionHttpHost(gated: true) { request, _ in
            Self.binaryJsonOrOkReply(for: request)
        }
        let targetOperation = OSAllocatedUnfairLock<Int64?>(initialState: nil)
        let hooks = InterceptingCoreTransport.Hooks(
            onSend: { data, forward in
                if RejectionTestSupport.isHostErrorCommand(data) {
                    recorder.recordSentCommand(data)
                } else if Self.matchesHostComplete(data, targetOperation: targetOperation.withLock { $0 }) {
                    throw CoreBridgeFailure.native(
                        operation: "rc_runtime_send",
                        status: CoreSendRejectionStatus.busy.rawStatus,
                        diagnostic: "json http queue busy"
                    )
                }
                try forward(data)
            }
        )

        try await RejectionTestSupport.withInterceptedRuntime(
            directory: try isolatedRoot(),
            host: host,
            hooks: hooks
        ) { runtime in
            try await runConcurrentPair(
                runtime: runtime,
                host: host,
                prepareA: { opIdA in targetOperation.withLock { $0 = opIdA } },
                verifyA: { _, taskA, _ in
                    do {
                        _ = try await taskA.value
                        XCTFail("RC_SEND_BUSY on JSON .http must settle A with BUSY error")
                    } catch let error as CoreRequestFailure {
                        XCTAssertEqual(error.m2Value.code, .busy)
                        XCTAssertTrue(error.m2Value.retryable)
                        XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.code, .internal)
                        XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.phase, .runtime)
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
                    XCTAssertEqual(envelope.params.diagnostics?.code, .internal)
                    XCTAssertEqual(envelope.params.diagnostics?.phase, .runtime)
                    XCTAssertEqual(envelope.params.error.details?["category"], .string("HOST_HTTP_RESPONSE_BUSY"))
                }
            )

            let discarded = await host.discardUnsentCount
            XCTAssertEqual(discarded, 0)
            try await RejectionTestSupport.assertRuntimeHealthy(runtime)
        }
    }

    func testConcurrentHttpJsonBinaryPayloadInvalidAndExhaustedPreservesRuntimeAndSiblingRequest() async throws {
        let recorder = RejectionHookRecorder()
        let host = StubRejectionHttpHost(gated: true) { request, _ in
            Self.binaryJsonOrOkReply(for: request)
        }
        let targetRejection = OSAllocatedUnfairLock<(operationId: Int64, status: CoreSendRejectionStatus)?>(initialState: nil)
        let hooks = InterceptingCoreTransport.Hooks(
            onSend: { data, forward in
                if RejectionTestSupport.isHostErrorCommand(data) {
                    recorder.recordSentCommand(data)
                } else if let target = targetRejection.withLock({ $0 }),
                          Self.matchesHostComplete(data, targetOperation: target.operationId) {
                    let label = target.status == .invalidCommand ? "json invalid command" : "json resource exhausted"
                    throw CoreBridgeFailure.native(
                        operation: "rc_runtime_send",
                        status: target.status.rawStatus,
                        diagnostic: label
                    )
                }
                try forward(data)
            }
        )

        XCTAssertEqual(CoreSendRejectionStatus.invalidCommand.rawStatus, 3)
        XCTAssertEqual(CoreSendRejectionStatus.resourceExhausted.rawStatus, 6)

        try await RejectionTestSupport.withInterceptedRuntime(
            directory: try isolatedRoot(),
            host: host,
            hooks: hooks
        ) { runtime in
            let cases: [(CoreSendRejectionStatus, String)] = [
                (.invalidCommand, "json invalid command"),
                (.resourceExhausted, "json resource exhausted"),
            ]
            for (index, item) in cases.enumerated() {
                try await runConcurrentPair(
                    runtime: runtime,
                    host: host,
                    caseSuffix: "&case=\(index)",
                    prepareA: { opIdA in targetRejection.withLock { $0 = (opIdA, item.0) } },
                    verifyA: { _, taskA, _ in
                        do {
                            _ = try await taskA.value
                            XCTFail("\(item.0) rejection on JSON .http must settle A with INTERNAL error")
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
                        XCTAssertEqual(envelope.params.error.code, .internal)
                        XCTAssertFalse(envelope.params.error.retryable)
                        XCTAssertEqual(envelope.params.diagnostics?.code, .invalidResponse)
                        XCTAssertEqual(envelope.params.diagnostics?.phase, .response)
                        XCTAssertEqual(envelope.params.error.details?["category"], .string("HOST_HTTP_RESPONSE_INVALID"))
                        targetRejection.withLock { $0 = nil }
                    }
                )
            }

            let discarded = await host.discardUnsentCount
            XCTAssertEqual(discarded, 0)
            try await RejectionTestSupport.assertRuntimeHealthy(runtime)
        }
    }

    func testConcurrentHttpJsonBusyWithSecondaryHostErrorBusyCancelsOperationAndPreservesSiblingRequest() async throws {
        let recorder = RejectionHookRecorder()
        let host = StubRejectionHttpHost(gated: true) { request, _ in
            Self.binaryJsonOrOkReply(for: request)
        }
        let targetOperation = OSAllocatedUnfairLock<Int64?>(initialState: nil)
        let hooks = InterceptingCoreTransport.Hooks(
            onSend: { data, forward in
                if let opId = targetOperation.withLock({ $0 }) {
                    if Self.matchesHostComplete(data, targetOperation: opId) {
                        throw CoreBridgeFailure.native(
                            operation: "rc_runtime_send",
                            status: CoreSendRejectionStatus.busy.rawStatus,
                            diagnostic: "primary json busy"
                        )
                    }
                    if Self.matchesHostError(data, targetOperation: opId) {
                        recorder.recordSentCommand(data)
                        throw CoreBridgeFailure.native(
                            operation: "rc_runtime_send",
                            status: CoreSendRejectionStatus.busy.rawStatus,
                            diagnostic: "secondary host.error busy"
                        )
                    }
                }
                try forward(data)
            },
            onCancel: recorder.cancelHook()
        )

        try await RejectionTestSupport.withInterceptedRuntime(
            directory: try isolatedRoot(),
            host: host,
            hooks: hooks
        ) { runtime in
            try await runConcurrentPair(
                runtime: runtime,
                host: host,
                prepareA: { opIdA in targetOperation.withLock { $0 = opIdA } },
                verifyA: { ownerA, taskA, _ in
                    do {
                        _ = try await taskA.value
                        XCTFail("Secondary host.error send failure must cancel A")
                    } catch let error as CoreRequestFailure {
                        XCTAssertEqual(error.m2Value.code, .cancelled)
                    }

                    await host.waitForDiscard(count: 1)
                    let discarded = await host.discardUnsentCount
                    XCTAssertEqual(discarded, 1)
                    XCTAssertEqual(recorder.sentCommands().count, 1)
                    XCTAssertEqual(recorder.cancelledRequestIds(), [ownerA.requestId])
                }
            )

            try await RejectionTestSupport.assertRuntimeHealthy(runtime)
        }
    }

    func testConcurrentNetworkFailureSendBusyAvoidsRecursionCancelsAndPreservesSiblingRequest() async throws {
        let recorder = RejectionHookRecorder()
        let host = StubRejectionHttpHost(gated: true) { request, operationId in
            Self.networkFailureOrOkReply(for: request, operationId: operationId)
        }
        let targetOperation = OSAllocatedUnfairLock<Int64?>(initialState: nil)
        let hooks = InterceptingCoreTransport.Hooks(
            onSend: { data, forward in
                if RejectionTestSupport.isHostErrorCommand(data) {
                    recorder.recordSentCommand(data)
                    if Self.matchesHostError(data, targetOperation: targetOperation.withLock { $0 }) {
                        throw CoreBridgeFailure.native(
                            operation: "rc_runtime_send",
                            status: CoreSendRejectionStatus.busy.rawStatus,
                            diagnostic: "host.error busy"
                        )
                    }
                }
                try forward(data)
            },
            onCancel: recorder.cancelHook()
        )

        try await RejectionTestSupport.withInterceptedRuntime(
            directory: try isolatedRoot(),
            host: host,
            hooks: hooks
        ) { runtime in
            try await runConcurrentPair(
                runtime: runtime,
                host: host,
                prepareA: { opIdA in targetOperation.withLock { $0 = opIdA } },
                verifyA: { ownerA, taskA, _ in
                    do {
                        _ = try await taskA.value
                        XCTFail("RC_SEND_BUSY on .networkFailure must cancel A without recursion")
                    } catch let error as CoreRequestFailure {
                        XCTAssertEqual(error.m2Value.code, .cancelled)
                    }

                    await host.waitForDiscard(count: 1)
                    let discarded = await host.discardUnsentCount
                    XCTAssertEqual(discarded, 1)
                    XCTAssertEqual(recorder.sentCommands().count, 1)
                    XCTAssertEqual(recorder.cancelledRequestIds(), [ownerA.requestId])
                }
            )

            try await RejectionTestSupport.assertRuntimeHealthy(runtime)
        }
    }

    func testConcurrentAsyncControlErrorBeforeCancelTerminalPreservesRuntimeAndSiblingRequest() async throws {
        let recorder = RejectionHookRecorder()
        let coordinator = AsyncControlErrorCoordinator()
        let host = StubRejectionHttpHost(gated: true) { request, operationId in
            Self.networkFailureOrOkReply(for: request, operationId: operationId)
        }
        let targetOperation = OSAllocatedUnfairLock<Int64?>(initialState: nil)
        let hooks = InterceptingCoreTransport.Hooks(
            onSend: { data, forward in
                if Self.matchesHostError(data, targetOperation: targetOperation.withLock { $0 }) {
                    let (controlRequestId, malformed) = try Self.stripHostErrorField(from: data)
                    coordinator.setControlRequestId(controlRequestId)
                    recorder.recordSentCommand(malformed)
                    try forward(malformed)
                    return
                }
                try forward(data)
            },
            onCancel: recorder.cancelHook(),
            onEvent: { data, forward in
                coordinator.handleEvent(data, holdControlError: false, forward: forward)
            }
        )

        try await RejectionTestSupport.withInterceptedRuntime(
            directory: try isolatedRoot(),
            host: host,
            hooks: hooks
        ) { runtime in
            try await runConcurrentPair(
                runtime: runtime,
                host: host,
                prepareA: { opIdA in targetOperation.withLock { $0 = opIdA } },
                verifyA: { ownerA, taskA, _ in
                    do {
                        _ = try await taskA.value
                        XCTFail("Async control error must cancel A while keeping runtime alive")
                    } catch let error as CoreRequestFailure {
                        XCTAssertEqual(error.m2Value.code, .cancelled)
                    }

                    let controlId = try XCTUnwrap(coordinator.controlRequestId())
                    let events = coordinator.recordedEventSummary()
                    let controlErrorIndex = try XCTUnwrap(events.firstIndex {
                        $0.requestId == controlId && $0.type == "error" && $0.code == "INVALID_PARAMS"
                    })
                    let cancelTerminalIndex = try XCTUnwrap(events.firstIndex {
                        $0.requestId == ownerA.requestId && $0.type == "error" && $0.code == "CANCELLED"
                    })
                    XCTAssertLessThan(controlErrorIndex, cancelTerminalIndex)
                    XCTAssertEqual(recorder.cancelledRequestIds(), [ownerA.requestId])
                    XCTAssertEqual(recorder.sentCommands().count, 1)
                    let discarded = await host.discardUnsentCount
                    XCTAssertEqual(discarded, 0)
                }
            )

            try await RejectionTestSupport.assertRuntimeHealthy(runtime)
        }
    }

    func testConcurrentCancelTerminalBeforeLateAsyncControlErrorPreservesRuntimeAndSiblingRequest() async throws {
        let recorder = RejectionHookRecorder()
        let coordinator = AsyncControlErrorCoordinator()
        let host = StubRejectionHttpHost(gated: true) { request, operationId in
            Self.networkFailureOrOkReply(for: request, operationId: operationId)
        }
        let targetOperation = OSAllocatedUnfairLock<Int64?>(initialState: nil)
        let hooks = InterceptingCoreTransport.Hooks(
            onSend: { data, forward in
                if Self.matchesHostError(data, targetOperation: targetOperation.withLock { $0 }) {
                    let (controlRequestId, malformed) = try Self.stripHostErrorField(from: data)
                    coordinator.setControlRequestId(controlRequestId)
                    recorder.recordSentCommand(malformed)
                    try forward(malformed)
                    return
                }
                try forward(data)
            },
            onCancel: recorder.cancelHook(),
            onEvent: { data, forward in
                coordinator.handleEvent(data, holdControlError: true, forward: forward)
            },
            onAcknowledge: recorder.acknowledgeHook()
        )

        try await RejectionTestSupport.withInterceptedRuntime(
            directory: try isolatedRoot(),
            host: host,
            hooks: hooks
        ) { runtime in
            try await runConcurrentPair(
                runtime: runtime,
                host: host,
                prepareA: { opIdA in targetOperation.withLock { $0 = opIdA } },
                verifyA: { ownerA, taskA, _ in
                    let heldDeliveryId = await coordinator.waitForHeldControlError()

                    try await runtime.cancel(ownerA)
                    do {
                        _ = try await taskA.value
                        XCTFail("Explicit cancel before late async control error must settle A as CANCELLED")
                    } catch let error as CoreRequestFailure {
                        XCTAssertEqual(error.m2Value.code, .cancelled)
                    }

                    coordinator.releaseHeldControlError()
                    await recorder.waitForAcknowledge(heldDeliveryId)

                    XCTAssertEqual(recorder.cancelledRequestIds(), [ownerA.requestId])
                    XCTAssertEqual(recorder.sentCommands().count, 1)
                    let discarded = await host.discardUnsentCount
                    XCTAssertEqual(discarded, 0)
                }
            )

            try await RejectionTestSupport.assertRuntimeHealthy(runtime)
        }
    }

    private func runConcurrentPair(
        runtime: CoreRuntimeActor,
        host: StubRejectionHttpHost,
        caseSuffix: String = "",
        prepareA: (Int64) -> Void,
        verifyA: (CoreOperationID, Task<CoreOperation<M2HostHttpResponse>, any Error>, Int64) async throws -> Void
    ) async throws {
        let reqA = try await RejectionTestSupport.launchDispatchedRequest(
            runtime: runtime,
            url: RejectionTestSupport.stubRequestURL + "?req=a" + caseSuffix
        )
        let opIdA = await host.waitForEntry()
        prepareA(opIdA)

        let reqB = try await RejectionTestSupport.launchDispatchedRequest(
            runtime: runtime,
            url: RejectionTestSupport.stubRequestURL + "?req=b" + caseSuffix
        )
        let opIdB = await host.waitForEntry()

        await host.release(operationId: opIdA)
        try await verifyA(reqA.owner, reqA.task, opIdA)

        await host.release(operationId: opIdB)
        let responseB = try await reqB.task.value
        XCTAssertEqual(responseB.value.status, 200)
        XCTAssertEqual(responseB.value.body, "ok")
    }

    private nonisolated static func binaryJsonOrOkReply(for request: CoreNetworkHostRequest) -> CoreHostReply {
        if case .http(let httpRequest) = request, httpRequest.url.contains("req=a") {
            return .http(M2HostHttpResponse(
                status: 200,
                headers: ["Content-Type": .string("image/png")],
                bodyBase64: pngBytes.base64EncodedString()
            ))
        }
        return .httpBytes(CoreRawHttpResponse(
            metadata: CoreRawHttpMetadata(status: 200),
            body: Data("ok".utf8)
        ))
    }

    private nonisolated static func networkFailureOrOkReply(
        for request: CoreNetworkHostRequest,
        operationId: Int64
    ) -> CoreHostReply {
        if case .http(let httpRequest) = request, httpRequest.url.contains("req=a") {
            return .networkFailure(.init(
                operationId: operationId,
                error: .init(code: .internal, message: "stub network failure", retryable: false),
                diagnostics: .init(code: .networkError, phase: .transport, message: "stub network failure")
            ))
        }
        return .httpBytes(CoreRawHttpResponse(
            metadata: CoreRawHttpMetadata(status: 200),
            body: Data("ok".utf8)
        ))
    }

    private nonisolated static func matchesHostComplete(_ data: Data, targetOperation: Int64?) -> Bool {
        matchesHostCommand(HostCompleteHttpCommandEnvelope.self, method: .hostComplete, data: data, targetOperation: targetOperation) {
            $0.params.operationId
        }
    }

    private nonisolated static func matchesHostError(_ data: Data, targetOperation: Int64?) -> Bool {
        matchesHostCommand(HostErrorCommandEnvelope.self, method: .hostError, data: data, targetOperation: targetOperation) {
            $0.params.operationId
        }
    }

    private nonisolated static func matchesHostCommand<Envelope: Decodable>(
        _ type: Envelope.Type,
        method: ReaderCommandMethod,
        data: Data,
        targetOperation: Int64?,
        operationId: (Envelope) -> Int64
    ) -> Bool {
        guard let targetOperation,
              let header = try? JSONDecoder().decode(CommandMethodHeader.self, from: data),
              header.method == method,
              let envelope = try? JSONDecoder().decode(type, from: data) else {
            return false
        }
        return operationId(envelope) == targetOperation
    }

    private struct CommandMethodHeader: Decodable {
        let method: ReaderCommandMethod
    }

    private nonisolated static func stripHostErrorField(from data: Data) throws -> (requestId: Int64, payload: Data) {
        guard var object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let requestId = (object["requestId"] as? NSNumber)?.int64Value,
              var params = object["params"] as? [String: Any] else {
            throw CoreBridgeFailure.invalidEvent
        }
        params.removeValue(forKey: "error")
        object["params"] = params
        let mutated = try JSONSerialization.data(withJSONObject: object)
        return (requestId, mutated)
    }
}
