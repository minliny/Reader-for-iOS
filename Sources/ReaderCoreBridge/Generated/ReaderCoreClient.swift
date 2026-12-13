import Foundation
import CoreFoundation
import ReaderCore

public struct ReaderCoreCoreError: Error, Equatable {
    public let code: String
    public let message: String
    public let retryable: Bool
    public let rawData: Data

    public init(code: String, message: String, retryable: Bool, rawData: Data) {
        self.code = code
        self.message = message
        self.retryable = retryable
        self.rawData = rawData
    }
}

public enum ReaderCoreClientError: Error, Equatable {
    case createFailed(Int32)
    case sendFailed(Int32)
    case busy
    case resourceExhausted
    case cancelFailed(Int32)
    case runtimeDestroyed
    case invalidCommandJSON
    case invalidEventJSON
    case requestTimedOut(UInt64)
    case missingHostTransport
    case hostTransportFailed(String)
    case invalidHostErrorCode(String)
    case coreError(ReaderCoreCoreError)
}

/// Machine-readable error codes accepted by Core's `host.error` command.
///
/// Core deserializes `host.error`'s `error.code` as the `ErrorCode` enum
/// (`crates/reader-contract/src/error.rs`, `SCREAMING_SNAKE_CASE`). Passing an
/// unknown code makes `host.error` parsing fail on the Core side: the error is
/// routed to the `host.error` command's own request id (adapter-internal) and
/// the original pending request never resumes — surfacing as a caller timeout.
/// Validate against this set on the adapter side to fail fast instead.
public enum ReaderCoreHostErrorCode: String, CaseIterable {
    case unknownMethod = "UNKNOWN_METHOD"
    case invalidParams = "INVALID_PARAMS"
    case invalidProtocolVersion = "INVALID_PROTOCOL_VERSION"
    case cancelled = "CANCELLED"
    case timeout = "TIMEOUT"
    case invalidMessage = "INVALID_MESSAGE"
    case internal_ = "INTERNAL"
    case transactionPending = "TRANSACTION_PENDING"
    case busy = "BUSY"
    case resourceExhausted = "RESOURCE_EXHAUSTED"

    public static func isValid(_ rawValue: String) -> Bool {
        ReaderCoreHostErrorCode(rawValue: rawValue) != nil
    }
}

/// Value-type mirror of Core's thread-local `rc_last_error` slot.
///
/// `code` follows the C ABI error code enum
/// (`RC_OK=0, RC_ERR_UNKNOWN_METHOD=1, RC_ERR_INVALID_PARAMS=2,
///   RC_ERR_INVALID_PROTOCOL_VERSION=3, RC_ERR_CANCELLED=4,
///   RC_ERR_INVALID_MESSAGE=5, RC_ERR_INTERNAL=6,
///   RC_ERR_TRANSACTION_PENDING=7, RC_ERR_TIMEOUT=8,
///   RC_ERR_BUSY=9, RC_ERR_RESOURCE_EXHAUSTED=10`).
/// `isPresent` is `true` when `code != 0`.
public struct ReaderCoreLastError: Error, Equatable, Sendable {
    public let code: Int32
    public let message: String

    public init(code: Int32, message: String) {
        self.code = code
        self.message = message
    }

    public var isPresent: Bool { code != 0 }

    /// Machine-readable error domain mirroring `rc_error_code_t`. These are the
    /// same SCREAMING_SNAKE_CASE codes that `reader-event.schema.json` carries
    /// in `error.code`, so a Swift Host can branch on one vocabulary.
    public var domain: String {
        switch code {
        case 0: return "OK"
        case 1: return "UNKNOWN_METHOD"
        case 2: return "INVALID_PARAMS"
        case 3: return "INVALID_PROTOCOL_VERSION"
        case 4: return "CANCELLED"
        case 5: return "INVALID_MESSAGE"
        case 6: return "INTERNAL"
        case 7: return "TRANSACTION_PENDING"
        case 8: return "TIMEOUT"
        case 9: return "BUSY"
        case 10: return "RESOURCE_EXHAUSTED"
        case 11: return "BOOK_ALREADY_ON_SHELF"
        default: return "UNKNOWN(\(code))"
        }
    }
}

/// Failure raised by a direct C ABI entry point (binary assets, prepared
/// entries, text encoding, storage admission).
///
/// `status` is the per-function status code documented in `reader_core.h`.
/// `lastError` is the same-thread `rc_last_error` snapshot taken immediately
/// after the failing call; `code`/`domain`/`message` are its structured view.
/// Some entry points (for example `rc_runtime_ack_event`) deliberately do not
/// write the thread-local slot, so their failures carry `code == 0` and a
/// synthetic message instead of a stale diagnostic.
public struct ReaderCoreBindingError: Error, Equatable, Sendable {
    public let operation: String
    public let status: Int32
    public let lastError: ReaderCoreLastError

    public init(operation: String, status: Int32, lastError: ReaderCoreLastError) {
        self.operation = operation
        self.status = status
        self.lastError = lastError
    }

    public var code: Int32 { lastError.code }
    public var domain: String { lastError.domain }

    public var message: String {
        lastError.message.isEmpty
            ? "\(operation) failed with status \(status)"
            : lastError.message
    }
}

public struct ReaderCoreEvent {
    public let rawData: Data
    public let object: [String: Any]

    public init(data: Data) throws {
        let value = try? JSONSerialization.jsonObject(with: data)
        guard let object = value as? [String: Any] else {
            throw ReaderCoreClientError.invalidEventJSON
        }

        self.rawData = data
        self.object = object
    }

    public var type: String {
        object["type"] as? String ?? ""
    }

    public var requestId: UInt64? {
        Self.uint64Value(object["requestId"])
    }

    public var data: [String: Any]? {
        object["data"] as? [String: Any]
    }

    public var error: [String: Any]? {
        object["error"] as? [String: Any]
    }

    public var isHostRequest: Bool {
        type == "host.request"
    }

    public var updateKind: String? {
        guard type == "update", let kind = object["kind"] as? String, !kind.isEmpty else {
            return nil
        }
        return kind
    }

    public var operationId: UInt64? {
        Self.uint64Value(object["operationId"])
    }

    /// Present only after explicit event-consumption acknowledgement negotiation
    /// (`rc_runtime_enable_event_ack`). Pass it to `acknowledgeEvent` once the
    /// bytes have actually been consumed.
    public var deliveryId: UInt64? {
        Self.uint64Value(object["deliveryId"])
    }

    public var capability: String? {
        object["capability"] as? String
    }

    public var hostRequestParams: [String: Any]? {
        object["params"] as? [String: Any]
    }

    public var coreError: ReaderCoreCoreError? {
        guard type == "error" else { return nil }
        let err = error ?? [:]
        return ReaderCoreCoreError(
            code: err["code"] as? String ?? "INTERNAL",
            message: err["message"] as? String ?? "",
            retryable: err["retryable"] as? Bool ?? false,
            rawData: rawData
        )
    }

    private static func uint64Value(_ value: Any?) -> UInt64? {
        if let value = value as? UInt64 {
            return value
        }
        if let value = value as? NSNumber {
            return value.uint64Value
        }
        if let value = value as? String {
            return UInt64(value)
        }
        return nil
    }
}

public struct ReaderCoreHostRequest {
    public let operationId: UInt64
    public let capability: String
    public let rawParams: [String: Any]

    public init(operationId: UInt64, capability: String, rawParams: [String: Any]) {
        self.operationId = operationId
        self.capability = capability
        self.rawParams = rawParams
    }

    public var url: String? {
        rawParams["url"] as? String
    }

    public var method: String? {
        rawParams["method"] as? String
    }

    public var headers: [String: String] {
        guard let object = rawParams["headers"] as? [String: Any] else {
            return [:]
        }
        var headers: [String: String] = [:]
        for (key, value) in object {
            headers[key] = value as? String ?? "\(value)"
        }
        return headers
    }

    public var body: String? {
        rawParams["body"] as? String
    }
}

public struct ReaderCoreHostResponse {
    public let status: Int
    public let headers: [String: String]
    public let body: String
    /// Final URL after redirects. Core's `HostHttpResponse.final_url` reads
    /// the JSON key `finalUrl` and backs the Legado idiom
    /// `resp.raw().request().url()`. `nil` means "no redirect observed" and
    /// Core falls back to the request URL.
    public let finalUrl: String?

    public init(status: Int = 200, headers: [String: String] = [:], body: String, finalUrl: String? = nil) {
        self.status = status
        self.headers = headers
        self.body = body
        self.finalUrl = (finalUrl?.isEmpty ?? true) ? nil : finalUrl
    }

    public var resultObject: [String: Any] {
        var object: [String: Any] = ["status": status, "body": body]
        if !headers.isEmpty {
            object["headers"] = headers
        }
        if let finalUrl = finalUrl {
            object["finalUrl"] = finalUrl
        }
        return object
    }
}

public protocol ReaderCoreHostTransport {
    func perform(_ request: ReaderCoreHostRequest) throws -> ReaderCoreHostResponse
}

/// Socket-independent policy used by iOS Host transports and the shared
/// cross-platform HTTP conformance vectors. URLSession still owns sockets/TLS.
public enum ReaderCoreHttpPolicy {
    public struct RedirectDecision: Equatable {
        public let method: String
        public let keepBody: Bool
    }

    public struct MultipartFile {
        public let fieldName: String
        public let filename: String
        public let contentType: String
        public let bytes: Data

        public init(fieldName: String, filename: String, contentType: String, bytes: Data) {
            self.fieldName = fieldName
            self.filename = filename
            self.contentType = contentType
            self.bytes = bytes
        }
    }

    public static func redirectMethod(status: Int, method: String, hasBody: Bool) -> RedirectDecision {
        let upper = method.uppercased()
        let becomesGet = (status == 303 && upper != "HEAD")
            || ((status == 301 || status == 302) && upper == "POST")
        return becomesGet
            ? RedirectDecision(method: "GET", keepBody: false)
            : RedirectDecision(method: method, keepBody: hasBody)
    }

    public static func resolveLocation(currentUrl: String, location: String) throws -> String {
        guard let base = URL(string: currentUrl),
              let resolved = URL(string: location, relativeTo: base)?.absoluteURL else {
            throw ReaderCoreClientError.hostTransportFailed("invalid redirect Location")
        }
        return resolved.absoluteString
    }

    public static func allowNextRedirect(
        followRedirects: Bool,
        maxRedirects: Int,
        observedHops: Int
    ) -> Bool {
        followRedirects && observedHops < maxRedirects
    }

    public static func redirectHeaders(
        _ headers: [String: String],
        sameOrigin: Bool
    ) -> [String: String] {
        guard !sameOrigin else { return headers }
        let sensitive: Set<String> = ["authorization", "proxy-authorization", "cookie", "origin"]
        return headers.filter { !sensitive.contains($0.key.trimmingCharacters(in: .whitespaces).lowercased()) }
    }

    public static func mergeCookieHeader(explicitCookie: String, jarCookie: String) -> String {
        [explicitCookie, jarCookie]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "; ")
    }

    public static func observedCookieNames(_ setCookies: [String]) -> [String] {
        setCookies.compactMap { cookie in
            guard let separator = cookie.firstIndex(of: "=") else { return nil }
            let name = cookie[..<separator].trimmingCharacters(in: .whitespacesAndNewlines)
            return name.isEmpty ? nil : name
        }
    }

    public static func encode(text: String, charset: String) throws -> Data {
        guard let encoding = stringEncoding(charset), let data = text.data(using: encoding) else {
            throw ReaderCoreClientError.hostTransportFailed("cannot encode request charset \(charset)")
        }
        return data
    }

    public static func decode(bytes: Data, charset: String) throws -> String {
        guard let encoding = stringEncoding(charset), let text = String(data: bytes, encoding: encoding) else {
            throw ReaderCoreClientError.hostTransportFailed("cannot decode response charset \(charset)")
        }
        return text
    }

    public static func responseCharset(contentType: String?) -> String {
        guard let contentType else { return "utf-8" }
        for component in contentType.split(separator: ";").dropFirst() {
            let pair = component.split(separator: "=", maxSplits: 1)
            if pair.count == 2 && pair[0].trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased() == "charset" {
                let value = pair[1].trimmingCharacters(in: .whitespacesAndNewlines)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                if !value.isEmpty { return value }
            }
        }
        return "utf-8"
    }

    public static func retryBackoffMillis(
        baseMillis: Int,
        attempt: Int,
        maxMillis: Int,
        remainingMillis: Int
    ) -> Int {
        min(baseMillis * attempt, maxMillis, remainingMillis)
    }

    public static func deadlineState(
        cancelled: Bool,
        nowMillis: Int,
        deadlineAtMillis: Int
    ) -> String {
        if cancelled { return "cancelled" }
        return nowMillis >= deadlineAtMillis ? "expired" : "active"
    }

    public static func multipart(
        boundary: String,
        fields: [String: String],
        files: [MultipartFile]
    ) -> Data {
        var output = Data()
        for (name, value) in fields {
            output.append(Data("--\(boundary)\r\n".utf8))
            output.append(Data("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".utf8))
            output.append(Data(value.utf8))
            output.append(Data("\r\n".utf8))
        }
        for file in files {
            output.append(Data("--\(boundary)\r\n".utf8))
            output.append(Data(
                "Content-Disposition: form-data; name=\"\(file.fieldName)\"; filename=\"\(file.filename)\"\r\n".utf8
            ))
            output.append(Data("Content-Type: \(file.contentType)\r\n\r\n".utf8))
            output.append(file.bytes)
            output.append(Data("\r\n".utf8))
        }
        output.append(Data("--\(boundary)--\r\n".utf8))
        return output
    }

    private static func stringEncoding(_ charset: String) -> String.Encoding? {
        let cfEncoding: CFStringEncoding
        switch charset.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "utf-8", "utf8":
            return .utf8
        case "gbk", "gb2312", "gb18030":
            // CFStringEncodingExt.h: kCFStringEncodingGB_18030_2000.
            cfEncoding = CFStringEncoding(0x0632)
        case "big5", "big-5":
            // CFStringEncodingExt.h: kCFStringEncodingBig5.
            cfEncoding = CFStringEncoding(0x0A03)
        default:
            return nil
        }
        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cfEncoding))
    }
}

public final class URLSessionHostTransport: ReaderCoreHostTransport {
    public let session: URLSession
    public let timeout: TimeInterval

    public init(session: URLSession = .shared, timeout: TimeInterval = 30) {
        self.session = session
        self.timeout = timeout
    }

    public func perform(_ request: ReaderCoreHostRequest) throws -> ReaderCoreHostResponse {
        guard let urlString = request.url, !urlString.isEmpty else {
            throw ReaderCoreClientError.hostTransportFailed("http.execute request missing url")
        }
        guard let url = URL(string: urlString) else {
            throw ReaderCoreClientError.hostTransportFailed("http.execute request url is invalid")
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = request.method ?? "GET"
        for (field, value) in request.headers {
            urlRequest.setValue(value, forHTTPHeaderField: field)
        }
        if let body = request.body, !body.isEmpty {
            let charset = request.rawParams["charset"] as? String ?? "utf-8"
            urlRequest.httpBody = try ReaderCoreHttpPolicy.encode(text: body, charset: charset)
        }

        let semaphore = DispatchSemaphore(value: 0)
        var captured: Result<ReaderCoreHostResponse, Error>?

        let task = session.dataTask(with: urlRequest) { data, response, error in
            if let error {
                captured = .failure(error)
            } else if let httpResponse = response as? HTTPURLResponse {
                var headers: [String: String] = [:]
                for (key, value) in httpResponse.allHeaderFields {
                    if let key = key as? String {
                        headers[key] = value as? String ?? "\(value)"
                    }
                }
                let charset = ReaderCoreHttpPolicy.responseCharset(
                    contentType: httpResponse.value(forHTTPHeaderField: "Content-Type")
                )
                let bodyString: String
                do {
                    bodyString = try ReaderCoreHttpPolicy.decode(
                        bytes: data ?? Data(), charset: charset
                    )
                } catch {
                    captured = .failure(error)
                    semaphore.signal()
                    return
                }
                // Capture the resolved URL after redirects so Core can back
                // `resp.raw().request().url()`. `httpResponse.url` reflects the
                // final destination of the redirect chain when the underlying
                // URLSession follows redirects automatically.
                let finalUrl = httpResponse.url?.absoluteString
                captured = .success(ReaderCoreHostResponse(
                    status: httpResponse.statusCode,
                    headers: headers,
                    body: bodyString,
                    finalUrl: finalUrl
                ))
            } else {
                captured = .failure(ReaderCoreClientError.hostTransportFailed("non-http response"))
            }
            semaphore.signal()
        }

        task.resume()
        if semaphore.wait(timeout: .now() + timeout) == .timedOut {
            task.cancel()
            throw URLError(.timedOut)
        }

        guard let result = captured else {
            throw ReaderCoreClientError.hostTransportFailed("urlsession produced no result")
        }
        return try result.get()
    }
}

/// Handler invoked when Core issues a `host.request` for a given capability.
///
/// The handler is responsible for performing the host-side work (HTTP fetch,
/// cache lookup, persistence, etc.) and returning the `result` object that will
/// be forwarded to Core via `host.complete`. Throwing surfaces as a
/// `host.error` with code `INTERNAL`.
public typealias HostCapabilityHandler = (ReaderCoreHostRequest) throws -> [String: Any]

/// Routes `host.request` events to capability-specific handlers.
///
/// The default transport (when provided) is automatically registered for
/// `http.execute`. Additional capabilities can be registered via `register`.
/// Unknown capabilities throw `missingHostTransport` so callers fail fast
/// instead of being forced through the HTTP transport.
public final class CapabilityRouter {
    public static let httpExecuteCapability = "http.execute"

    private var handlers: [String: HostCapabilityHandler] = [:]
    private let defaultTransport: ReaderCoreHostTransport?

    public init(defaultTransport: ReaderCoreHostTransport? = nil) {
        self.defaultTransport = defaultTransport
        if let transport = defaultTransport {
            register(Self.httpExecuteCapability) { request in
                let response = try transport.perform(request)
                return response.resultObject
            }
        }
    }

    public func register(_ capability: String, handler: @escaping HostCapabilityHandler) {
        handlers[capability] = handler
    }

    public func handler(for capability: String) -> HostCapabilityHandler? {
        handlers[capability]
    }

    public func route(_ request: ReaderCoreHostRequest) throws -> [String: Any] {
        if let handler = handlers[request.capability] {
            return try handler(request)
        }
        throw ReaderCoreClientError.missingHostTransport
    }
}

private final class ReaderCoreEventSink {
    let onEvent: (Data) -> Void

    init(onEvent: @escaping (Data) -> Void) {
        self.onEvent = onEvent
    }
}

private let readerCoreEventCallback: rc_event_callback = { context, bytes, length in
    guard let context, let bytes else {
        return
    }

    let sink = Unmanaged<ReaderCoreEventSink>.fromOpaque(context).takeUnretainedValue()
    sink.onEvent(Data(bytes: bytes, count: length))
}

final class ReaderCoreEventBuffer {
    private let condition = NSCondition()
    private var events: [Result<ReaderCoreEvent, ReaderCoreClientError>] = []
    private var responseOwners: [UInt64: UUID] = [:]

    /// Registration precedes send because the native callback can be synchronous.
    /// The token prevents a failed send from removing a later registration.
    func registerResponse(requestId: UInt64) throws -> UUID {
        condition.lock()
        defer { condition.unlock() }
        guard responseOwners[requestId] == nil else { throw ReaderCoreClientError.busy }
        let token = UUID()
        responseOwners[requestId] = token
        return token
    }

    func requireUnowned(requestId: UInt64) throws {
        condition.lock()
        defer { condition.unlock() }
        guard responseOwners[requestId] == nil else { throw ReaderCoreClientError.busy }
    }

    func removeRegistration(requestId: UInt64, token: UUID) {
        condition.lock()
        defer { condition.unlock() }
        guard responseOwners[requestId] == token else { return }
        retireLocked(requestId: requestId)
    }

    /// Only an abandoned read may give up its future terminal. No tombstone is
    /// retained: callbacks for IDs without a response owner are never enqueued.
    func retireReadRequest(requestId: UInt64) {
        condition.lock()
        defer { condition.unlock() }
        retireLocked(requestId: requestId)
    }

    private func retireLocked(requestId: UInt64) {
        responseOwners.removeValue(forKey: requestId)
        events.removeAll { if case .success(let event) = $0 { return event.requestId == requestId }; return false }
    }

    func removeAll() {
        condition.lock()
        defer { condition.unlock() }
        responseOwners.removeAll()
        events.removeAll()
    }

    func append(_ data: Data) {
        let event: Result<ReaderCoreEvent, ReaderCoreClientError>
        do {
            event = .success(try ReaderCoreEvent(data: data))
        } catch let error as ReaderCoreClientError {
            event = .failure(error)
        } catch {
            event = .failure(.invalidEventJSON)
        }

        condition.lock()
        switch event {
        case .success(let value):
            guard let requestId = value.requestId else {
                // Valid unsolicited notifications have no consumer in the
                // request demultiplexer. Preserve an uncorrelated error only
                // as a protocol diagnostic, never as another request's ACK.
                if value.type == "error" { appendDiagnosticLocked(.invalidEventJSON) }
                condition.unlock()
                return
            }
            guard responseOwners[requestId] != nil else { condition.unlock(); return }
        case .failure(let error):
            appendDiagnosticLocked(error)
            condition.unlock()
            return
        }
        events.append(event)
        condition.broadcast()
        condition.unlock()
    }

    private func appendDiagnosticLocked(_ error: ReaderCoreClientError) {
        // Keep the first malformed global event until a consumer observes it;
        // repeated malformed callbacks must not form another unbounded queue.
        guard !events.contains(where: { if case .failure = $0 { return true }; return false }) else { return }
        events.append(.failure(error))
        condition.broadcast()
    }

    private func consumedLocked(_ event: ReaderCoreEvent) {
        if ["result", "error"].contains(event.type), let requestId = event.requestId {
            responseOwners.removeValue(forKey: requestId)
        }
    }

    func wait(requestId: UInt64, timeout: TimeInterval) throws -> ReaderCoreEvent {
        let deadline = Date().addingTimeInterval(timeout)

        condition.lock()
        defer { condition.unlock() }

        while true {
            for (index, event) in events.enumerated() {
                switch event {
                case .success(let event) where event.requestId == requestId:
                    events.remove(at: index)
                    consumedLocked(event)
                    return event
                case .failure(let error):
                    events.remove(at: index)
                    throw error
                default:
                    continue
                }
            }

            let remaining = deadline.timeIntervalSinceNow
            guard remaining > 0 else {
                throw ReaderCoreClientError.requestTimedOut(requestId)
            }

            condition.wait(until: deadline)
        }
    }

    func poll(requestId: UInt64) -> Result<ReaderCoreEvent, ReaderCoreClientError>? {
        condition.lock()
        defer { condition.unlock() }

        for (index, event) in events.enumerated() {
            switch event {
            case .success(let event) where event.requestId == requestId:
                events.remove(at: index)
                consumedLocked(event)
                return .success(event)
            case .failure(let error):
                events.remove(at: index)
                return .failure(error)
            default:
                continue
            }
        }
        return nil
    }
}

/// Direct owner of one `rc_runtime_t` plus the full ABI v1 surface.
///
/// Threading: this class is intentionally **not** `Sendable`. The C ABI allows
/// send/cancel from any thread but requires them to be serialized with
/// `destroy`, and asset reads/writes must not race teardown. Callers own that
/// serialization (a dedicated serial queue per runtime is the simple option).
/// `rc_last_error` is thread-local, so failures are converted to
/// `ReaderCoreBindingError` on the same thread that made the call.
public final class ReaderCoreRuntime {
    public static let maximumAssetChunkBytes = 1024 * 1024
    public static let maximumAssetTotalBytes = 128 * 1024 * 1024
    public static let maximumPreparedEntryParamsBytes = 8192
    public static let maximumPreparedEntryBytes = 1024 * 1024
    public static let maximumStorageProbeDirectoryBytes = 4096
    public static let maximumStorageProbeBytes = 64 * 1024
    public static let maximumLibraryExportBytes = 28 * 1024 * 1024
    public static let maximumLibraryExportPasswordBytes = 1024
    public static let maximumLibraryBackupIdentityBytes = 64 * 1024
    public static let maximumLibraryLiveDatabaseProofBytes = 64 * 1024
    public static let maximumEpubEntryBytes = 32 * 1024 * 1024
    /// `rc_runtime_delivery_capabilities` bit 0: explicit JSON ACK receipts.
    public static let deliveryJSONAcknowledgement: UInt32 = 1

    public static var abiVersion: UInt32 {
        rc_abi_version()
    }

    /// Bit set advertised by Core's consumer contract.
    public static var deliveryCapabilities: UInt32 {
        rc_runtime_delivery_capabilities()
    }

    /// Reads Core's thread-local `rc_last_error` slot (errno-style).
    ///
    /// `rc_last_error` has NO runtime parameter — it is thread-local, so this
    /// is a static method. The caller must be on the same thread that issued
    /// the failing Core call. Allocates a 4096-byte `[CChar]` buffer, passes
    /// it together with its capacity to `rc_last_error`, then reads the
    /// NUL-terminated message via `String(cString:)`.
    public static func lastError() -> ReaderCoreLastError {
        var buffer = [CChar](repeating: 0, count: 4096)
        let code = buffer.withUnsafeMutableBufferPointer { ptr -> Int32 in
            // `rc_last_error(char *out_message, size_t message_capacity)`
            rc_last_error(ptr.baseAddress, numericCast(ptr.count))
        }
        let message = String(cString: buffer)
        return ReaderCoreLastError(code: code, message: message)
    }

    private var handle: OpaquePointer?
    private var sinkContext: UnsafeMutableRawPointer?

    public init(configJSON: Data = Data(), onEvent: @escaping (Data) -> Void) throws {
        self.sinkContext = nil

        let sink = ReaderCoreEventSink(onEvent: onEvent)
        let sinkContext = Unmanaged.passRetained(sink).toOpaque()
        self.sinkContext = sinkContext

        var runtime: OpaquePointer?
        let status = configJSON.withUnsafeBytes { rawBuffer in
            rc_runtime_create(
                rawBuffer.bindMemory(to: UInt8.self).baseAddress,
                configJSON.count,
                readerCoreEventCallback,
                sinkContext,
                &runtime
            )
        }

        guard status == 0, let runtime else {
            self.sinkContext = nil
            Unmanaged<ReaderCoreEventSink>.fromOpaque(sinkContext).release()
            throw ReaderCoreClientError.createFailed(status)
        }

        self.handle = runtime
    }

    deinit {
        if let handle {
            rc_runtime_destroy(handle)
        }
        if let sinkContext {
            Unmanaged<ReaderCoreEventSink>.fromOpaque(sinkContext).release()
        }
    }

    public func send(json: Data) throws {
        guard let handle else {
            throw ReaderCoreClientError.runtimeDestroyed
        }

        let status = json.withUnsafeBytes { rawBuffer in
            rc_runtime_send(
                handle,
                rawBuffer.bindMemory(to: UInt8.self).baseAddress,
                json.count
            )
        }

        guard status == 0 else {
            if status == 5 { throw ReaderCoreClientError.busy }
            if status == 6 { throw ReaderCoreClientError.resourceExhausted }
            throw ReaderCoreClientError.sendFailed(status)
        }
    }

    public func send(jsonString: String) throws {
        guard let data = jsonString.data(using: .utf8) else {
            throw ReaderCoreClientError.sendFailed(-1)
        }
        try send(json: data)
    }

    public func cancel(requestId: UInt64) throws {
        guard let handle else {
            throw ReaderCoreClientError.runtimeDestroyed
        }

        let status = rc_runtime_cancel(handle, requestId)
        guard status == 0 else {
            throw ReaderCoreClientError.cancelFailed(status)
        }
    }

    public func destroy() {
        if let handle {
            rc_runtime_destroy(handle)
            self.handle = nil
        }
    }

    // MARK: - Explicit event acknowledgement

    /// Opt into ACK-bounded delivery. Must be called before the first `send`.
    public func enableEventAcknowledgements() throws {
        guard let handle else { throw ReaderCoreClientError.runtimeDestroyed }
        let status = rc_runtime_enable_event_ack(handle)
        guard status == 0 else {
            throw Self.bindingError("rc_runtime_enable_event_ack", status: status)
        }
    }

    /// Release the delivery credit for one receipt after the bytes have been
    /// consumed. Unknown or duplicate receipts fail deterministically.
    public func acknowledgeEvent(deliveryId: UInt64) throws {
        guard let handle else { throw ReaderCoreClientError.runtimeDestroyed }
        guard deliveryId > 0 else {
            throw ReaderCoreBindingError(
                operation: "rc_runtime_ack_event",
                status: 2,
                lastError: ReaderCoreLastError(code: 2, message: "deliveryId must be positive")
            )
        }
        let status = rc_runtime_ack_event(handle, deliveryId)
        guard status == 0 else {
            // The ACK path intentionally does not publish a thread-local
            // diagnostic; never attribute a prior error to it.
            throw ReaderCoreBindingError(
                operation: "rc_runtime_ack_event",
                status: status,
                lastError: ReaderCoreLastError(
                    code: 0,
                    message: "rc_runtime_ack_event rejected delivery \(deliveryId)"
                )
            )
        }
    }

    // MARK: - Bounded response assets

    /// Begin a Core-owned asset for one request/operation owner.
    public func assetBegin(requestId: UInt64, operationId: UInt64, declaredBytes: UInt64) throws -> UInt64 {
        guard let handle else { throw ReaderCoreClientError.runtimeDestroyed }
        guard declaredBytes <= UInt64(Self.maximumAssetTotalBytes) else {
            throw Self.argumentError("rc_runtime_asset_begin", "declaredBytes must be at most 128 MiB")
        }
        var assetId: UInt64 = 0
        let status = rc_runtime_asset_begin(handle, requestId, operationId, declaredBytes, &assetId)
        guard status == 0 else {
            throw Self.bindingError("rc_runtime_asset_begin", status: status)
        }
        guard assetId != 0 else {
            throw ReaderCoreBindingError(
                operation: "rc_runtime_asset_begin",
                status: status,
                lastError: ReaderCoreLastError(code: 6, message: "Core returned an empty asset id")
            )
        }
        return assetId
    }

    /// Append one chunk (at most 1 MiB); returns cumulative bytes written.
    public func assetWrite(
        requestId: UInt64,
        operationId: UInt64,
        assetId: UInt64,
        bytes: Data
    ) throws -> UInt64 {
        guard let handle else { throw ReaderCoreClientError.runtimeDestroyed }
        guard bytes.count <= Self.maximumAssetChunkBytes else {
            throw Self.argumentError("rc_runtime_asset_write", "asset chunk must be at most 1 MiB")
        }
        var written: UInt64 = 0
        let status = bytes.withUnsafeBytes { rawBuffer in
            rc_runtime_asset_write(
                handle, requestId, operationId, assetId,
                rawBuffer.bindMemory(to: UInt8.self).baseAddress,
                bytes.count,
                &written
            )
        }
        guard status == 0 else {
            throw Self.bindingError("rc_runtime_asset_write", status: status)
        }
        return written
    }

    /// Seal an asset and return its committed byte count.
    public func assetCommit(requestId: UInt64, operationId: UInt64, assetId: UInt64) throws -> UInt64 {
        guard let handle else { throw ReaderCoreClientError.runtimeDestroyed }
        var committed: UInt64 = 0
        let status = rc_runtime_asset_commit(handle, requestId, operationId, assetId, &committed)
        guard status == 0 else {
            throw Self.bindingError("rc_runtime_asset_commit", status: status)
        }
        return committed
    }

    /// Read one committed chunk. Offset at EOF returns empty `Data`; beyond EOF
    /// fails. The Core allocation is released with `rc_owned_bytes_free` before
    /// this function returns.
    public func assetReadChunk(
        requestId: UInt64,
        operationId: UInt64,
        assetId: UInt64,
        offset: UInt64,
        limit: Int
    ) throws -> Data {
        guard let handle else { throw ReaderCoreClientError.runtimeDestroyed }
        guard limit >= 1, limit <= Self.maximumAssetChunkBytes else {
            throw Self.argumentError("rc_runtime_asset_read_chunk", "limit must be in 1..1 MiB")
        }
        return try Self.ownedBytes("rc_runtime_asset_read_chunk", maximum: limit) { buffer in
            rc_runtime_asset_read_chunk(handle, requestId, operationId, assetId, offset, limit, &buffer)
        }
    }

    /// Release an asset owned by the request/operation tuple.
    public func assetRelease(requestId: UInt64, operationId: UInt64, assetId: UInt64) throws {
        guard let handle else { throw ReaderCoreClientError.runtimeDestroyed }
        let status = rc_runtime_asset_release(handle, requestId, operationId, assetId)
        guard status == 0 else {
            throw Self.bindingError("rc_runtime_asset_release", status: status)
        }
    }

    // MARK: - Synchronous prepared entry

    /// Prepared-only entry read without worker/event dispatch. Params are
    /// mandatory and bounded to 8 KiB; the result is bounded to 1 MiB.
    public func readPreparedEntry(paramsJSON: Data) throws -> Data {
        guard let handle else { throw ReaderCoreClientError.runtimeDestroyed }
        guard !paramsJSON.isEmpty, paramsJSON.count <= Self.maximumPreparedEntryParamsBytes else {
            throw Self.argumentError(
                "rc_runtime_read_prepared_entry",
                "params must be 1..\(Self.maximumPreparedEntryParamsBytes) bytes"
            )
        }
        return try Self.ownedBytes(
            "rc_runtime_read_prepared_entry",
            maximum: Self.maximumPreparedEntryBytes
        ) { buffer in
            paramsJSON.withUnsafeBytes { rawBuffer in
                rc_runtime_read_prepared_entry(
                    handle,
                    rawBuffer.bindMemory(to: UInt8.self).baseAddress,
                    paramsJSON.count,
                    &buffer
                )
            }
        }
    }

    /// UTF-8 convenience wrapper over `readPreparedEntry(paramsJSON:)`.
    public func readPreparedEntry(paramsJSONString: String) throws -> Data {
        try readPreparedEntry(paramsJSON: Data(paramsJSONString.utf8))
    }

    // MARK: - Runtime-independent binary lane

    /// Strictly encode UTF-8 text into a source-declared charset. Returns the
    /// encoded bytes; the Core allocation is freed before returning.
    public static func encodeText(_ text: String, charset: String, maximumBytes: Int) throws -> Data {
        guard maximumBytes > 0 else {
            throw argumentError("rc_text_encode", "maximumBytes must be positive")
        }
        guard !charset.isEmpty, !charset.contains("\0") else {
            throw argumentError("rc_text_encode", "charset must be non-empty UTF-8 without NUL")
        }
        let textBytes = Array(text.utf8)
        let charsetBytes = Array(charset.utf8)
        return try ownedBytes("rc_text_encode", maximum: maximumBytes) { buffer in
            textBytes.withUnsafeBufferPointer { textPtr in
                charsetBytes.withUnsafeBufferPointer { charsetPtr in
                    rc_text_encode(
                        textPtr.baseAddress, textPtr.count,
                        charsetPtr.baseAddress, charsetPtr.count,
                        maximumBytes, &buffer
                    )
                }
            }
        }
    }

    /// Read-only storage layout probe. `dataDirectory` must be an absolute,
    /// NUL-free UTF-8 path. Returns Core's bounded JSON admission response.
    public static func probeStorage(dataDirectory: String) throws -> String {
        guard dataDirectory.hasPrefix("/"),
              !dataDirectory.contains("\0"),
              dataDirectory.utf8.count <= maximumStorageProbeDirectoryBytes else {
            throw argumentError(
                "rc_storage_probe_v1",
                "dataDirectory must be absolute, NUL-free and at most 4096 bytes"
            )
        }
        let directoryBytes = Array(dataDirectory.utf8)
        let data = try ownedBytes("rc_storage_probe_v1", maximum: maximumStorageProbeBytes) { buffer in
            directoryBytes.withUnsafeBufferPointer { pointer in
                rc_storage_probe_v1(pointer.baseAddress, pointer.count, &buffer)
            }
        }
        return String(decoding: data, as: UTF8.self)
    }

    /// Read-only encrypted metadata export for an existing Library47 directory.
    public static func exportLibraryReadOnly(dataDirectory: String, password: String) throws -> Data {
        guard dataDirectory.hasPrefix("/"), !dataDirectory.contains("\0"),
              dataDirectory.utf8.count <= maximumStorageProbeDirectoryBytes,
              !password.isEmpty, !password.contains("\0"),
              password.utf8.count <= maximumLibraryExportPasswordBytes else {
            throw argumentError("rc_library_export_read_only_v1", "directory/password is invalid")
        }
        let directoryBytes = Array(dataDirectory.utf8)
        let passwordBytes = Array(password.utf8)
        return try ownedBytes("rc_library_export_read_only_v1", maximum: maximumLibraryExportBytes) { buffer in
            directoryBytes.withUnsafeBufferPointer { directory in
                passwordBytes.withUnsafeBufferPointer { secret in
                    rc_library_export_read_only_v1(
                        directory.baseAddress, directory.count,
                        secret.baseAddress, secret.count,
                        &buffer
                    )
                }
            }
        }
    }

    /// Read-only public library identity and writer-generation fingerprint.
    public static func libraryBackupIdentity(dataDirectory: String) throws -> String {
        try readDirectoryJSON(
            "rc_library_backup_identity_v1",
            dataDirectory: dataDirectory,
            maximum: maximumLibraryBackupIdentityBytes
        ) { directory, count, buffer in
            rc_library_backup_identity_v1(directory, count, &buffer)
        }
    }

    /// Read-only live database identity and logical write-generation proof.
    public static func libraryLiveDatabaseProof(dataDirectory: String) throws -> String {
        try readDirectoryJSON(
            "rc_library_live_database_proof_v1",
            dataDirectory: dataDirectory,
            maximum: maximumLibraryLiveDatabaseProofBytes
        ) { directory, count, buffer in
            rc_library_live_database_proof_v1(directory, count, &buffer)
        }
    }

    private static func readDirectoryJSON(
        _ operation: String,
        dataDirectory: String,
        maximum: Int,
        _ body: (UnsafePointer<UInt8>?, Int, inout rc_owned_bytes_t) -> Int32
    ) throws -> String {
        guard dataDirectory.hasPrefix("/"), !dataDirectory.contains("\0"),
              dataDirectory.utf8.count <= maximumStorageProbeDirectoryBytes else {
            throw argumentError(
                operation,
                "dataDirectory must be absolute, NUL-free and at most 4096 bytes"
            )
        }
        let directoryBytes = Array(dataDirectory.utf8)
        let data = try ownedBytes(operation, maximum: maximum) { buffer in
            directoryBytes.withUnsafeBufferPointer { directory in
                body(directory.baseAddress, directory.count, &buffer)
            }
        }
        return String(decoding: data, as: UTF8.self)
    }

    /// Read one normalized entry from a Host-authorized EPUB archive path.
    public static func readEpubEntry(
        archivePath: String,
        entryPath: String,
        maximumBytes: Int
    ) throws -> Data {
        guard maximumBytes > 0, maximumBytes <= maximumEpubEntryBytes else {
            throw argumentError(
                "rc_epub_read_entry",
                "maximumBytes must be in 1..\(maximumEpubEntryBytes)"
            )
        }
        guard archivePath.hasPrefix("/"), !archivePath.contains("\0"),
              !entryPath.isEmpty, !entryPath.contains("\0") else {
            throw argumentError(
                "rc_epub_read_entry",
                "archivePath must be absolute and both paths must be NUL-free"
            )
        }
        let archiveBytes = Array(archivePath.utf8)
        let entryBytes = Array(entryPath.utf8)
        return try ownedBytes("rc_epub_read_entry", maximum: maximumBytes) { buffer in
            archiveBytes.withUnsafeBufferPointer { archive in
                entryBytes.withUnsafeBufferPointer { entry in
                    rc_epub_read_entry(
                        archive.baseAddress, archive.count,
                        entry.baseAddress, entry.count,
                        maximumBytes, &buffer
                    )
                }
            }
        }
    }

    // MARK: - Private helpers

    private static func bindingError(_ operation: String, status: Int32) -> ReaderCoreBindingError {
        ReaderCoreBindingError(operation: operation, status: status, lastError: lastError())
    }

    private static func argumentError(_ operation: String, _ message: String) -> ReaderCoreBindingError {
        // 2 == INVALID_PARAMS in the shared rc_error_code vocabulary.
        ReaderCoreBindingError(
            operation: operation,
            status: 2,
            lastError: ReaderCoreLastError(code: 2, message: message)
        )
    }

    /// Runs one C ABI call that returns `rc_owned_bytes_t`, copies the payload,
    /// and releases the Core allocation exactly once via `rc_owned_bytes_free`.
    private static func ownedBytes(
        _ operation: String,
        maximum: Int,
        _ body: (inout rc_owned_bytes_t) -> Int32
    ) throws -> Data {
        var buffer = rc_owned_bytes_t(data: nil, length: 0)
        defer { rc_owned_bytes_free(&buffer) }
        let status = body(&buffer)
        guard status == 0 else {
            throw bindingError(operation, status: status)
        }
        guard buffer.length <= maximum else {
            throw ReaderCoreBindingError(
                operation: operation,
                status: status,
                lastError: ReaderCoreLastError(
                    code: 6,
                    message: "\(operation) returned \(buffer.length) bytes, above the \(maximum)-byte contract"
                )
            )
        }
        guard buffer.length == 0 || buffer.data != nil else {
            throw ReaderCoreBindingError(
                operation: operation,
                status: status,
                lastError: ReaderCoreLastError(
                    code: 6,
                    message: "\(operation) returned a null pointer with \(buffer.length) bytes"
                )
            )
        }
        guard let data = buffer.data, buffer.length > 0 else { return Data() }
        return Data(bytes: data, count: buffer.length)
    }
}

public final class ReaderCoreClient {
    public static let protocolVersion: UInt32 = 1

    private let eventBuffer: ReaderCoreEventBuffer
    private let runtime: ReaderCoreRuntime
    private let hostTransport: ReaderCoreHostTransport?
    public let capabilityRouter: CapabilityRouter

    private let commandIdLock = NSLock()
    private var commandIdCounter: UInt64 = 9_000_000_000_000_000

    public init(configJSON: Data = Data(), hostTransport: ReaderCoreHostTransport? = nil) throws {
        let eventBuffer = ReaderCoreEventBuffer()
        self.eventBuffer = eventBuffer
        self.hostTransport = hostTransport
        self.capabilityRouter = CapabilityRouter(defaultTransport: hostTransport)
        self.runtime = try ReaderCoreRuntime(configJSON: configJSON) { data in
            eventBuffer.append(data)
        }
    }

    @discardableResult
    public func coreInfo(requestId: UInt64 = 1, timeout: TimeInterval = 2) throws -> ReaderCoreEvent {
        try request(method: "core.info", requestId: requestId, timeout: timeout)
    }

    @discardableResult
    public func ping(requestId: UInt64 = 2, timeout: TimeInterval = 2) throws -> ReaderCoreEvent {
        try request(method: "runtime.ping", requestId: requestId, timeout: timeout)
    }

    @discardableResult
    public func send(
        method: String,
        requestId: UInt64,
        params: [String: Any] = [:]
    ) throws -> UInt64 {
        try sendCommand(method: method, requestId: requestId, params: params)
        return requestId
    }

    @discardableResult
    public func request(
        method: String,
        requestId: UInt64,
        params: [String: Any] = [:],
        timeout: TimeInterval = 5
    ) throws -> ReaderCoreEvent {
        try request(method: method, requestId: requestId, params: params, timeout: timeout, onUpdate: nil)
    }

    /// Receive command updates on the calling thread while waiting for its terminal event.
    @discardableResult
    public func request(
        method: String,
        requestId: UInt64,
        params: [String: Any] = [:],
        timeout: TimeInterval = 5,
        onUpdate: ((ReaderCoreEvent) -> Void)?
    ) throws -> ReaderCoreEvent {
        try sendCommand(method: method, requestId: requestId, params: params)
        return try waitForResolved(requestId: requestId, timeout: timeout, onUpdate: onUpdate)
    }

    @discardableResult
    public func pollEvent(requestId: UInt64) -> Result<ReaderCoreEvent, ReaderCoreClientError>? {
        eventBuffer.poll(requestId: requestId)
    }

    public func cancel(requestId: UInt64) throws {
        try runtime.cancel(requestId: requestId)
    }

    /// Stop retaining replies for an abandoned read after cancelling its Core
    /// work. Never use this for a dispatched mutation whose ACK is still owned.
    /// Request IDs must not be reused while their original Core work is active.
    public func retireReadRequest(requestId: UInt64) {
        eventBuffer.retireReadRequest(requestId: requestId)
    }

    /// Automatic envelope IDs have no response owner: valid Host completion
    /// resumes the original request. To inspect an envelope's own rejection,
    /// provide an explicit requestId and consume it through pollEvent.
    @discardableResult
    public func sendHostComplete(
        operationId: UInt64,
        result: [String: Any],
        requestId: UInt64? = nil
    ) throws -> UInt64 {
        let commandId = requestId ?? nextCommandId()
        try sendCommand(
            method: "host.complete",
            requestId: commandId,
            params: [
                "operationId": NSNumber(value: operationId),
                "result": result,
            ],
            expectsResponse: requestId != nil
        )
        return commandId
    }

    /// As with sendHostComplete, only an explicit control requestId retains
    /// the envelope's own error; the original request keeps its normal owner.
    @discardableResult
    public func sendHostError(
        operationId: UInt64,
        code: String,
        message: String,
        retryable: Bool,
        requestId: UInt64? = nil
    ) throws -> UInt64 {
        // Fail fast: Core's host.error deserializes code as the ErrorCode enum.
        // An unknown code would make host.error parsing fail and the original
        // pending request would never resume (silent caller timeout).
        guard ReaderCoreHostErrorCode.isValid(code) else {
            throw ReaderCoreClientError.invalidHostErrorCode(code)
        }
        let commandId = requestId ?? nextCommandId()
        try sendCommand(
            method: "host.error",
            requestId: commandId,
            params: [
                "operationId": NSNumber(value: operationId),
                "error": [
                    "code": code,
                    "message": message,
                    "retryable": retryable,
                ],
            ],
            expectsResponse: requestId != nil
        )
        return commandId
    }

    public func destroy() {
        runtime.destroy()
        eventBuffer.removeAll()
    }

    private func sendCommand(method: String, requestId: UInt64, params: [String: Any], expectsResponse: Bool = true) throws {
        let command: [String: Any] = [
            "protocolVersion": NSNumber(value: Self.protocolVersion),
            "requestId": NSNumber(value: requestId),
            "method": method,
            "params": params,
        ]

        guard JSONSerialization.isValidJSONObject(command) else {
            throw ReaderCoreClientError.invalidCommandJSON
        }

        let json: Data
        do {
            json = try JSONSerialization.data(withJSONObject: command)
        } catch {
            throw ReaderCoreClientError.invalidCommandJSON
        }

        // Automatic host envelopes have no response consumer. Core routes a
        // valid completion to the original request and can reject a late
        // envelope under its own ID; neither creates an unowned buffered reply.
        // Supply an explicit control requestId to observe envelope diagnostics.
        let owner: UUID?
        if expectsResponse { owner = try eventBuffer.registerResponse(requestId: requestId) }
        else { try eventBuffer.requireUnowned(requestId: requestId); owner = nil }
        do { try runtime.send(json: json) }
        catch {
            if let owner { eventBuffer.removeRegistration(requestId: requestId, token: owner) }
            throw error
        }
    }

    private func waitForResolved(
        requestId: UInt64,
        timeout: TimeInterval,
        onUpdate: ((ReaderCoreEvent) -> Void)?
    ) throws -> ReaderCoreEvent {
        let deadline = Date().addingTimeInterval(timeout)

        while true {
            let remaining = max(0, deadline.timeIntervalSinceNow)
            let event = try eventBuffer.wait(requestId: requestId, timeout: remaining)

            switch event.type {
            case "update":
                guard event.updateKind != nil, event.data != nil,
                      event.object["protocolVersion"] as? UInt32 == Self.protocolVersion else {
                    throw ReaderCoreClientError.invalidEventJSON
                }
                onUpdate?(event)
            case "result":
                return event
            case "error":
                throw ReaderCoreClientError.coreError(event.coreError ?? ReaderCoreCoreError(
                    code: "INTERNAL",
                    message: "",
                    retryable: false,
                    rawData: event.rawData
                ))
            case "host.request":
                let hostRequest = try makeHostRequest(from: event)
                do {
                    let result = try capabilityRouter.route(hostRequest)
                    _ = try sendHostComplete(
                        operationId: hostRequest.operationId,
                        result: result
                    )
                } catch ReaderCoreClientError.missingHostTransport {
                    // No handler registered for this capability (and no default
                    // transport). Preserve the legacy synchronous throw so
                    // callers distinguish "not configured" from "configured but
                    // failed" — the latter surfaces as a core error via host.error.
                    throw ReaderCoreClientError.missingHostTransport
                } catch {
                    let policy = hostFailurePolicy(error)
                    _ = try sendHostError(
                        operationId: hostRequest.operationId,
                        code: policy.code,
                        message: "\(error)",
                        retryable: policy.retryable
                    )
                }
                continue
            default:
                throw ReaderCoreClientError.invalidEventJSON
            }
        }
    }

    /// Preserve standard platform failure kinds across host.error. Retryability
    /// describes whether a later caller request can recover; this adapter does
    /// not replay requests or guess that arbitrary Host failures are transient.
    private func hostFailurePolicy(_ error: Error) -> (code: String, retryable: Bool) {
        let platformError = error as NSError
        guard platformError.domain == NSURLErrorDomain else { return ("INTERNAL", false) }
        switch URLError.Code(rawValue: platformError.code) {
        case .cancelled:
            return ("CANCELLED", false)
        case .timedOut:
            return ("TIMEOUT", true)
        case .cannotFindHost, .dnsLookupFailed, .cannotConnectToHost,
             .networkConnectionLost, .notConnectedToInternet:
            return ("INTERNAL", true)
        default:
            // TLS, authentication, malformed URL, and unsupported protocol
            // require their own correction before a request is safe to retry.
            return ("INTERNAL", false)
        }
    }

    private func makeHostRequest(from event: ReaderCoreEvent) throws -> ReaderCoreHostRequest {
        guard event.isHostRequest else {
            throw ReaderCoreClientError.invalidEventJSON
        }
        return ReaderCoreHostRequest(
            operationId: event.operationId ?? 0,
            capability: event.capability ?? "",
            rawParams: event.hostRequestParams ?? [:]
        )
    }

    private func nextCommandId() -> UInt64 {
        commandIdLock.lock()
        defer { commandIdLock.unlock() }
        commandIdCounter += 1
        return commandIdCounter
    }
}
