import Foundation

public struct CoreRawHttpMetadata: Encodable, Sendable {
    public let status: Int64
    public let headers: [String: ReaderM1JSONValue]?
    public let finalUrl: String?
    public let charsetHint: String?
    public let session: M2HostHttpSession?
    public let redirects: [M2HostHttpRedirect]?
    public let cookies: [M2HostHttpCookie]?

    public init(
        status: Int64,
        headers: [String: ReaderM1JSONValue]? = nil,
        finalUrl: String? = nil,
        charsetHint: String? = nil,
        session: M2HostHttpSession? = nil,
        redirects: [M2HostHttpRedirect]? = nil,
        cookies: [M2HostHttpCookie]? = nil
    ) {
        self.status = status
        self.headers = headers
        self.finalUrl = finalUrl
        self.charsetHint = charsetHint
        self.session = session
        self.redirects = redirects
        self.cookies = cookies
    }
}

public struct CoreRawHttpResponse: Sendable {
    public let metadata: CoreRawHttpMetadata
    public let body: Data

    public init(metadata: CoreRawHttpMetadata, body: Data) {
        self.metadata = metadata
        self.body = body
    }
}

public enum CoreNetworkHostRequest: Sendable {
    case http(M2HostHttpRequest)
    case cookieGet(M2HostCookieGetRequest)
    case cookieSet(M2HostCookieSetRequest)
    case webView(M2HostWebViewEvaluateJavaScriptRequest)
    case media(M2HostMediaDownloadRequest)

    init?(capability: ReaderHostCapability, bytes: Data) throws {
        let decoder = JSONDecoder()
        switch capability {
        case .httpExecute:
            self = .http(try decoder.decode(M2HttpExecuteHostRequest.self, from: bytes).params)
        case .cookieGet:
            self = .cookieGet(try decoder.decode(M2CookieGetHostRequest.self, from: bytes).params)
        case .cookieSet:
            self = .cookieSet(try decoder.decode(M2CookieSetHostRequest.self, from: bytes).params)
        case .webviewEvaluateJavaScript:
            self = .webView(try decoder.decode(M2WebViewEvaluateJavaScriptHostRequest.self, from: bytes).params)
        case .mediaDownload:
            self = .media(try decoder.decode(M2MediaDownloadHostRequest.self, from: bytes).params)
        default:
            return nil
        }
    }
}

extension CoreHostReply {
    func encode(requestId: Int64, operationId: Int64) throws -> Data {
        switch self {
        case .echo(let value):
            try ReaderM1.hostComplete.encode(requestId: requestId, params: .init(operationId: operationId, result: value))
        case .time(let value):
            try ReaderM1.hostCompleteTimeNow.encode(requestId: requestId, params: .init(operationId: operationId, result: value))
        case .failure(let response):
            try Self.encodeFailure(ReaderM1.hostError, requestId: requestId, operationId: operationId,
                                   responseOperationId: response.operationId, response: response)
        case .networkFailure(let response):
            try Self.encodeFailure(ReaderM2.hostError, requestId: requestId, operationId: operationId,
                                   responseOperationId: response.operationId, response: response)
        case .http(let value):
            try ReaderM2.hostCompleteHttpExecute.encode(requestId: requestId,
                                                       params: .init(operationId: operationId, result: value))
        case .httpBytes:
            throw CoreBridgeFailure.endpointMismatch
        case .cookieGet(let value):
            try ReaderM2.hostCompleteCookieGet.encode(requestId: requestId,
                                                     params: .init(operationId: operationId, result: value))
        case .cookieSet(let value):
            try ReaderM2.hostCompleteCookieSet.encode(requestId: requestId,
                                                     params: .init(operationId: operationId, result: value))
        case .webView(let value):
            try ReaderM2.hostCompleteWebViewEvaluateJavaScript.encode(requestId: requestId,
                                                                    params: .init(operationId: operationId, result: value))
        case .media(let value):
            try ReaderM2.hostCompleteMediaDownload.encode(requestId: requestId,
                                                          params: .init(operationId: operationId, result: value))
        case .mangaInput(let value):
            try ReaderM3.hostCompleteMangaTransferInput.encode(requestId: requestId,
                                                              params: .init(operationId: operationId, result: value))
        case .mangaOutput(let value):
            try ReaderM3.hostCompleteMangaTransferOutput.encode(requestId: requestId,
                                                               params: .init(operationId: operationId, result: value))
        }
    }

    private static func encodeFailure<P, V>(
        _ rpc: ReaderRPC<P, V>, requestId: Int64, operationId: Int64,
        responseOperationId: Int64, response: P
    ) throws -> Data {
        guard responseOperationId == operationId else { throw CoreBridgeFailure.endpointMismatch }
        return try rpc.encode(requestId: requestId, params: response)
    }
}
