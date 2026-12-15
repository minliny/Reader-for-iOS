// GENERATED FILE — DO NOT EDIT.
// Generator: scripts/generate-protocol-bindings.mjs
// Inputs and SHA-256 fingerprints:
//   protocol/reader-command.schema.json  f2a209b664bc3bba1c8888377648088a92c7af9ea4a54942a6b0122c07e0c4e9
//   protocol/reader-event.schema.json  71f92173f23d32147e7e8a7a3df5479dc1e81bfd223683d5cad6392e4861623f
//   protocol/reader-runtime-config.schema.json  25a1d92ed101ee6710c23577a4e560f3e2af07f0edf811600d95d7ef538c5239
//   protocol/reader-m2-bindings.schema.json  c0b186444af2c1e8facaa385f27393d66e6a573be1d1399ba86831be93b339aa
//   protocol/reader-m2-host.schema.json  f74615cd4fa59a1d5b284f36cc958fa05c55432e9d9d773a1540c2114de4ea98
//   protocol/reader-m2-sources.schema.json  9c18d4b3f6f9d69fa1bfbc2652afca6d247b1f4660dce8a9afc766d041786e60
//   protocol/reader-m2-source-receipts.schema.json  ec7eb3696e653992272bd7cbf8117fa525704a73ec384e2183dbec716aa786cc
//   protocol/reader-m2-search.schema.json  05504c32457fe81ce8f5ce9f387d5e83352b8be67451c44601cfe3545e5d9972
//   protocol/reader-m2-download.schema.json  ad1dcd655280eff33ad53c099fa5a8d4a670e76306f0472243465408cf108554
//   protocol/reader-m2-reading.schema.json  fbb56ca5ca79008b89175303053b185366a23aa0f25cd58b4c8f9374418b554d
//   protocol/reader-m3-bindings.schema.json  57bab07360efa8c8d4b8034ac250d50e3da30058256c7c83d6c926a270ee5bc0
//   protocol/reader-m3-manga.schema.json  6b4f2724126b1beddd69192908ee690aca37f2b9775d2297c98fcabb49d115a7
//   protocol/reader-m3-speech.schema.json  2b4f58a59c1329782fa90bd271217d2187a292171577cc9cb89cac1dbc54fed4
//   protocol/reader-m3-reading-entry.schema.json  cb9f04605baf3975d109703c32da3e955aed6957d0f481757645be7a1691641e
//   protocol/reader-m4-bindings.schema.json  bb78c962b91c0a02fae8ceef042595650c739f6fc96a0f57cffedfb3b8a5c60f
// Module: ReaderCoreClient / Generated. Types are Codable + Sendable so a
// host can hand them between its own queues without shared mutable state.

import Foundation

public enum ReaderM2 {
    public static let runtimeHostSmokeHttpExecute = ReaderRPC<M2HttpExecuteSmokeParams, M2HostHttpResponse>(method: .runtimeHostSmoke)
    public static let hostCompleteHttpExecute = ReaderRPC<M2HttpExecuteCompleteParams, M2EmptyParams>(method: .hostComplete)
    public static let runtimeHostSmokeCookieGet = ReaderRPC<M2CookieGetSmokeParams, M2HostCookieGetResponse>(method: .runtimeHostSmoke)
    public static let hostCompleteCookieGet = ReaderRPC<M2CookieGetCompleteParams, M2EmptyParams>(method: .hostComplete)
    public static let runtimeHostSmokeCookieSet = ReaderRPC<M2CookieSetSmokeParams, M2HostCookieSetResponse>(method: .runtimeHostSmoke)
    public static let hostCompleteCookieSet = ReaderRPC<M2CookieSetCompleteParams, M2EmptyParams>(method: .hostComplete)
    public static let runtimeHostSmokeWebViewEvaluateJavaScript = ReaderRPC<M2WebViewEvaluateJavaScriptSmokeParams, M2HostWebViewEvaluateJavaScriptResponse>(method: .runtimeHostSmoke)
    public static let hostCompleteWebViewEvaluateJavaScript = ReaderRPC<M2WebViewEvaluateJavaScriptCompleteParams, M2EmptyParams>(method: .hostComplete)
    public static let runtimeHostSmokeMediaDownload = ReaderRPC<M2MediaDownloadSmokeParams, M2HostMediaDownloadResponse>(method: .runtimeHostSmoke)
    public static let hostCompleteMediaDownload = ReaderRPC<M2MediaDownloadCompleteParams, M2EmptyParams>(method: .hostComplete)
    public static let hostError = ReaderRPC<M2HostErrorParams, M2EmptyParams>(method: .hostError)
    public static let runtimeCancel = ReaderRPC<M2RuntimeCancelParams, M2RuntimeCancelData>(method: .runtimeCancel)
    public static let runtimeSetHostCapabilities = ReaderRPC<M2RuntimeSetHostCapabilitiesParams, M2RuntimeSetHostCapabilitiesData>(method: .runtimeSetHostCapabilities)
    public static let sourceImport = ReaderRPC<M2SourceImportParams, M2SourceImportData>(method: .sourceImport)
    public static let bookToc = ReaderRPC<M2BookTocParams, M2BookTocData>(method: .bookToc)
    public static let cacheBookPrefetch = ReaderRPC<M2CacheBookPrefetchParams, M2CacheBookPrefetchData>(method: .cacheBookPrefetch)
    public static let cacheDownloadOperationQuery = ReaderRPC<M2CacheDownloadOperationQueryParams, M2DownloadOperationQueryData>(method: .cacheDownloadOperationQuery)
    public static let cacheDownloadOperationSettle = ReaderRPC<M2CacheDownloadOperationSettleParams, M2DownloadOperationReceipt>(method: .cacheDownloadOperationSettle)
    public static let sourceList = ReaderRPC<M2SourceListParams, M2SourceListData>(method: .sourceList)
    public static let sourceUpdate = ReaderRPC<M2SourceUpdateParams, M2SourceUpdateData>(method: .sourceUpdate)
    public static let sourceDelete = ReaderRPC<M2SourceDeleteParams, M2SourceDeleteData>(method: .sourceDelete)
    public static let sourceCheck = ReaderRPC<M2SourceCheckParams, M2SourceCheckResultData>(method: .sourceCheck)
    public static let sourceCheckRun = ReaderRPC<M2SourceCheckRunParams, M2SourceCheckResultData>(method: .sourceCheckRun)
    public static let sourceCheckEphemeralRun = ReaderRPC<M2SourceCheckEphemeralRunParams, M2SourceCheckResultData>(method: .sourceCheckEphemeralRun)
    public static let sourceCheckReportClear = ReaderRPC<M2SourceCheckReportClearParams, M2SourceCheckReportClearData>(method: .sourceCheckReportClear)
    public static let sourceGroupCatalog = ReaderRPC<M2SourceGroupCatalogParams, M2SourceGroupCatalogData>(method: .sourceGroupCatalog)
    public static let ruleSubUpdatePreviewV1 = ReaderRPC<M2RuleSubUpdatePreviewParams, M2RuleSubUpdatePreviewData>(method: .ruleSubUpdatePreviewV1)
    public static let bookDetail = ReaderRPC<M2BookDetailParams, M2BookDetailData>(method: .bookDetail)
    public static let chapterContent = ReaderRPC<M2ChapterContentParams, M2ChapterContentData>(method: .chapterContent)
    public static let changeBookSource = ReaderRPC<M2ChangeBookSourceParams, M2ChangeBookSourceData>(method: .changeBookSource)
    public static let sourceSwitchCommit = ReaderRPC<M2SourceSwitchCommitParams, M2SourceSwitchCommitData>(method: .sourceSwitchCommit)
    public static let sourceSwitchPendingList = ReaderRPC<M2EmptyParams, M2SourceSwitchPendingListData>(method: .sourceSwitchPendingList)
    public static let sourceSwitchTransactionQuery = ReaderRPC<M2SourceSwitchTransactionQueryParams, M2SourceSwitchTransactionQueryData>(method: .sourceSwitchTransactionQuery)
    public static let sourceSwitchFinalize = ReaderRPC<M2SourceSwitchTransactionParams, M2SourceSwitchFinalizeData>(method: .sourceSwitchFinalize)
    public static let sourceSwitchRecover = ReaderRPC<M2EmptyParams, M2SourceSwitchRecoverData>(method: .sourceSwitchRecover)
    public static let sourceSwitchRollback = ReaderRPC<M2SourceSwitchTransactionParams, M2SourceSwitchRollbackData>(method: .sourceSwitchRollback)
    public static let cacheBookStatus = ReaderRPC<M2CacheBookStatusParams, M2CacheBookStatusData>(method: .cacheBookStatus)
    public static let cacheDownloadPause = ReaderRPC<M2CacheDownloadTaskParams, M2CacheDownloadTaskResult>(method: .cacheDownloadPause)
    public static let cacheDownloadResume = ReaderRPC<M2CacheDownloadTaskParams, M2CacheDownloadTaskResult>(method: .cacheDownloadResume)
    public static let cacheDownloadCancel = ReaderRPC<M2CacheDownloadTaskParams, M2CacheDownloadTaskResult>(method: .cacheDownloadCancel)
    public static let cacheChapterMaterializationReport = ReaderRPC<M2CacheChapterMaterializationReportParams, M2CacheChapterMaterializationReportData>(method: .cacheChapterMaterializationReport)
    public static let cacheStorageSummary = ReaderRPC<M2CacheStorageParams, M2CacheStorageData>(method: .cacheStorageSummary)
    public static let cacheStorageCleanup = ReaderRPC<M2CacheStorageParams, M2CacheStorageData>(method: .cacheStorageCleanup)
    public static let cacheStorageCleanupOperationQuery = ReaderRPC<M2CacheStorageCleanupOperationQueryParams, M2CacheStorageCleanupOperationReceipt>(method: .cacheStorageCleanupOperationQuery)
    public static let cacheStorageCleanupOperationSettle = ReaderRPC<M2CacheStorageCleanupOperationSettleParams, M2CacheStorageCleanupOperationReceipt>(method: .cacheStorageCleanupOperationSettle)
    public static let readingDirectoryViewOpenV2 = ReaderRPC<M2DirectoryViewOpenParamsV2, M2DirectoryViewOpenDataV2>(method: .readingDirectoryViewOpenV2)
    public static let readingDirectoryViewPageV2 = ReaderRPC<M2DirectoryViewPageParamsV2, M2DirectoryViewPageDataV2>(method: .readingDirectoryViewPageV2)
    public static let readingDirectoryTargetResolveV2 = ReaderRPC<M2DirectoryTargetResolveParamsV2, M2DirectoryTargetResolveDataV2>(method: .readingDirectoryTargetResolveV2)
    public static let sourceExport = ReaderRPC<M2SourceExportParams, M2SourceExportData>(method: .sourceExport)
    public static let sourceDebug = ReaderRPC<M2SourceDebugParams, M2SourceDebugData>(method: .sourceDebug)
    public static let ruleSubList = ReaderRPC<M2EmptyParams, M2RuleSubListData>(method: .ruleSubList)
    public static let ruleSubPut = ReaderRPC<M2RuleSubPutParams, M2RuleSubPutData>(method: .ruleSubPut)
    public static let ruleSubGet = ReaderRPC<M2RuleSubKeyParams, M2RuleSubGetData>(method: .ruleSubGet)
    public static let ruleSubDelete = ReaderRPC<M2RuleSubKeyParams, M2RuleSubDeleteData>(method: .ruleSubDelete)
    public static let bookSearch = ReaderRPC<M2BookSearchParams, M2BookSearchData>(method: .bookSearch)
    public static let searchBookPut = ReaderRPC<M2SearchBookPutParams, M2SearchBookPutData>(method: .searchBookPut)
    public static let searchBookGet = ReaderRPC<M2SearchBookKeyParams, M2SearchBookGetData>(method: .searchBookGet)
    public static let searchBookBatchGet = ReaderRPC<M2SearchBookBatchGetParams, M2SearchBookBatchGetData>(method: .searchBookBatchGet)
    public static let searchBookRelated = ReaderRPC<M2SearchBookRelatedParams, M2SearchBookRelatedData>(method: .searchBookRelated)
    public static let searchBookDelete = ReaderRPC<M2SearchBookKeyParams, M2SearchBookDeleteData>(method: .searchBookDelete)
    public static let searchBookList = ReaderRPC<M2SearchBookListParams, M2SearchBookListData>(method: .searchBookList)
    public static let searchHistoryList = ReaderRPC<M2SearchHistoryListParams, M2SearchHistoryListData>(method: .searchHistoryList)
    public static let searchHistoryAdd = ReaderRPC<M2SearchHistoryAddParams, M2SearchHistoryAddData>(method: .searchHistoryAdd)
    public static let searchHistoryClear = ReaderRPC<M2SearchHistoryClearParams, M2SearchHistoryClearData>(method: .searchHistoryClear)
    public static let searchKeywordDelete = ReaderRPC<M2SearchKeywordKeyParams, M2SearchKeywordDeleteData>(method: .searchKeywordDelete)
    public static let readingPreparation = ReaderRPC<M2ReadingPreparationParams, M2ReadingPreparationData>(method: .readingPreparation)
    public static let readingEntryPrepare = ReaderRPC<M2ReadingEntryPrepareParams, M2ReadingEntryPrepareData>(method: .readingEntryPrepare)
    public static let rulesMutationApply = ReaderRPC<M2RulesMutationApplyParams, M2RulesMutationReceipt>(method: .rulesMutationApply)
    public static let rulesMutationQuery = ReaderRPC<M2RulesMutationQueryParams, M2RulesMutationQueryData>(method: .rulesMutationQuery)
    public static let readingEntrySnapshot = ReaderRPC<M2ReadingEntrySnapshotParams, M2ReadingEntrySnapshotData>(method: .readingEntrySnapshot)
    public static let readingCatalogPage = ReaderRPC<M2ReadingCatalogPageParams, M2ReadingCatalogPageData>(method: .readingCatalogPage)
    public static let readingDocumentWindow = ReaderRPC<M2ReadingDocumentWindowParams, M2ReadingDocumentWindowData>(method: .readingDocumentWindow)
    public static let sourceImageRequest = ReaderRPC<M2SourceImageRequestParams, M2SourceImageRequestData>(method: .sourceImageRequest)
    public static let cacheClear = ReaderRPC<M2CacheClearParams, M2CacheClearData>(method: .cacheClear)
    public static let cacheClearOperationQuery = ReaderRPC<M2CacheClearOperationQueryParams, M2CacheClearOperationQueryData>(method: .cacheClearOperationQuery)
    public static let cacheClearOperationSettle = ReaderRPC<M2ReadingOperationBinding, M2CacheClearOperationReceipt>(method: .cacheClearOperationSettle)
    public static let runtimeHostSmokeBrowserInteractive = ReaderRPC<M2BrowserInteractiveSmokeParams, M2HostBrowserInteractiveResponse>(method: .runtimeHostSmoke)
    public static let hostCompleteBrowserInteractive = ReaderRPC<M2BrowserInteractiveCompleteParams, M2EmptyParams>(method: .hostComplete)
    public static let runtimeHostSmokeCaptchaVerify = ReaderRPC<M2CaptchaVerifySmokeParams, M2HostCaptchaVerifyResponse>(method: .runtimeHostSmoke)
    public static let hostCompleteCaptchaVerify = ReaderRPC<M2CaptchaVerifyCompleteParams, M2EmptyParams>(method: .hostComplete)
    public static let sourceLoginInspect = ReaderRPC<M2SourceLoginInspectParams, M2SourceLoginInspectData>(method: .sourceLoginInspect)
    public static let sourceLoginSubmit = ReaderRPC<M2SourceLoginSubmitParams, M2SourceLoginSubmitData>(method: .sourceLoginSubmit)
}

public struct M2HttpExecuteSmokeParams: Codable, Sendable {
    public let capability: M2HttpExecuteSmokeParamsCapability
    public let params: M2HostHttpRequest

    public init(capability: M2HttpExecuteSmokeParamsCapability = .httpExecute, params: M2HostHttpRequest) {
        self.capability = capability
        self.params = params
    }
}

/// Wire values of M2HttpExecuteSmokeParamsCapability.
public enum M2HttpExecuteSmokeParamsCapability: String, Codable, Sendable, CaseIterable {
    case httpExecute = "http.execute"
}

public struct M2HostHttpRequest: Codable, Sendable {
    public let timeoutMs: Int64?
    public let url: String
    public let method: String?
    public let headers: [String: ReaderM1JSONValue]?
    public let body: ReaderM1JSONValue?
    public let charset: String?
    public let followRedirects: Bool?
    public let maxRedirects: Int64?
    public let retry: M2HostHttpRetryPolicy?
    public let usePlatformCookieJar: Bool?
    public let session: M2HostHttpSession?
    public let responseAsset: Bool?
    public let diagnostic: M2HostHttpDiagnostic?

    public init(timeoutMs: Int64? = nil, url: String, method: String? = nil, headers: [String: ReaderM1JSONValue]? = nil, body: ReaderM1JSONValue? = nil, charset: String? = nil, followRedirects: Bool? = nil, maxRedirects: Int64? = nil, retry: M2HostHttpRetryPolicy? = nil, usePlatformCookieJar: Bool? = nil, session: M2HostHttpSession? = nil, responseAsset: Bool? = nil, diagnostic: M2HostHttpDiagnostic? = nil) {
        self.timeoutMs = timeoutMs
        self.url = url
        self.method = method
        self.headers = headers
        self.body = body
        self.charset = charset
        self.followRedirects = followRedirects
        self.maxRedirects = maxRedirects
        self.retry = retry
        self.usePlatformCookieJar = usePlatformCookieJar
        self.session = session
        self.responseAsset = responseAsset
        self.diagnostic = diagnostic
    }
}

public struct M2HostHttpRetryPolicy: Codable, Sendable {
    public let maxAttempts: Int64
    public let backoffMillis: Int64?

    public init(maxAttempts: Int64, backoffMillis: Int64? = nil) {
        self.maxAttempts = maxAttempts
        self.backoffMillis = backoffMillis
    }
}

public struct M2HostHttpSession: Codable, Sendable {
    public let id: String

    public init(id: String) {
        self.id = id
    }
}

public struct M2HostHttpDiagnostic: Codable, Sendable {
    public let traceId: String
    public let requestId: Int64
    public let sourceId: String
    public let stage: M2HostHttpDiagnosticStage

    public init(traceId: String, requestId: Int64, sourceId: String, stage: M2HostHttpDiagnosticStage) {
        self.traceId = traceId
        self.requestId = requestId
        self.sourceId = sourceId
        self.stage = stage
    }
}

/// Wire values of M2HostHttpDiagnosticStage.
public enum M2HostHttpDiagnosticStage: String, Codable, Sendable, CaseIterable {
    case l2 = "L2"
    case l3 = "L3"
    case l4 = "L4"
    case l5 = "L5"
}

public struct M2HostHttpResponse: Codable, Sendable {
    public let body: String?
    public let status: Int64?
    public let headers: [String: ReaderM1JSONValue]?
    public let finalUrl: String?
    public let charsetHint: String?
    public let bodyBase64: String?
    public let bodyAsset: M2HostHttpResponseBodyAsset?
    public let session: M2HostHttpSession?
    public let redirects: [M2HostHttpRedirect]?
    public let cookies: [M2HostHttpCookie]?

    public init(body: String? = nil, status: Int64? = nil, headers: [String: ReaderM1JSONValue]? = nil, finalUrl: String? = nil, charsetHint: String? = nil, bodyBase64: String? = nil, bodyAsset: M2HostHttpResponseBodyAsset? = nil, session: M2HostHttpSession? = nil, redirects: [M2HostHttpRedirect]? = nil, cookies: [M2HostHttpCookie]? = nil) {
        self.body = body
        self.status = status
        self.headers = headers
        self.finalUrl = finalUrl
        self.charsetHint = charsetHint
        self.bodyBase64 = bodyBase64
        self.bodyAsset = bodyAsset
        self.session = session
        self.redirects = redirects
        self.cookies = cookies
    }
}

public struct M2HostHttpResponseBodyAsset: Codable, Sendable {
    public let assetId: Int64
    public let operationId: Int64
    public let bytes: Int64
    public let contentType: String?

    public init(assetId: Int64, operationId: Int64, bytes: Int64, contentType: String? = nil) {
        self.assetId = assetId
        self.operationId = operationId
        self.bytes = bytes
        self.contentType = contentType
    }
}

public struct M2HostHttpRedirect: Codable, Sendable {
    public let status: Int64
    public let fromUrl: String
    public let toUrl: String
    public let headers: [String: ReaderM1JSONValue]?

    public init(status: Int64, fromUrl: String, toUrl: String, headers: [String: ReaderM1JSONValue]? = nil) {
        self.status = status
        self.fromUrl = fromUrl
        self.toUrl = toUrl
        self.headers = headers
    }
}

public struct M2HostHttpCookie: Codable, Sendable {
    public let name: String
    public let value: String?
    public let domain: String?
    public let path: String?
    public let expiresAt: String?
    public let httpOnly: Bool?
    public let secure: Bool?
    public let sameSite: String?

    public init(name: String, value: String? = nil, domain: String? = nil, path: String? = nil, expiresAt: String? = nil, httpOnly: Bool? = nil, secure: Bool? = nil, sameSite: String? = nil) {
        self.name = name
        self.value = value
        self.domain = domain
        self.path = path
        self.expiresAt = expiresAt
        self.httpOnly = httpOnly
        self.secure = secure
        self.sameSite = sameSite
    }
}

public struct M2HttpExecuteCompleteParams: Codable, Sendable {
    public let operationId: Int64
    public let result: M2HostHttpResponse

    public init(operationId: Int64, result: M2HostHttpResponse) {
        self.operationId = operationId
        self.result = result
    }
}

public struct M2EmptyParams: Codable, Sendable {
    public init() {
    }
}

public struct M2CookieGetSmokeParams: Codable, Sendable {
    public let capability: M2CookieGetSmokeParamsCapability
    public let params: M2HostCookieGetRequest

    public init(capability: M2CookieGetSmokeParamsCapability = .cookieGet, params: M2HostCookieGetRequest) {
        self.capability = capability
        self.params = params
    }
}

/// Wire values of M2CookieGetSmokeParamsCapability.
public enum M2CookieGetSmokeParamsCapability: String, Codable, Sendable, CaseIterable {
    case cookieGet = "cookie.get"
}

public struct M2HostCookieGetRequest: Codable, Sendable {
    public let url: String?
    public let domain: String?
    public let name: String?
    public let sessionId: String?

    public init(url: String? = nil, domain: String? = nil, name: String? = nil, sessionId: String? = nil) {
        self.url = url
        self.domain = domain
        self.name = name
        self.sessionId = sessionId
    }
}

public struct M2HostCookieGetResponse: Codable, Sendable {
    public let cookies: [M2HostCookieRecord]

    public init(cookies: [M2HostCookieRecord]) {
        self.cookies = cookies
    }
}

public struct M2HostCookieRecord: Codable, Sendable {
    public let name: String
    public let value: String?
    public let domain: String?
    public let path: String?
    public let expiresAt: String?
    public let httpOnly: Bool?
    public let secure: Bool?
    public let sameSite: String?

    public init(name: String, value: String? = nil, domain: String? = nil, path: String? = nil, expiresAt: String? = nil, httpOnly: Bool? = nil, secure: Bool? = nil, sameSite: String? = nil) {
        self.name = name
        self.value = value
        self.domain = domain
        self.path = path
        self.expiresAt = expiresAt
        self.httpOnly = httpOnly
        self.secure = secure
        self.sameSite = sameSite
    }
}

public struct M2CookieGetCompleteParams: Codable, Sendable {
    public let operationId: Int64
    public let result: M2HostCookieGetResponse

    public init(operationId: Int64, result: M2HostCookieGetResponse) {
        self.operationId = operationId
        self.result = result
    }
}

public struct M2CookieSetSmokeParams: Codable, Sendable {
    public let capability: M2CookieSetSmokeParamsCapability
    public let params: M2HostCookieSetRequest

    public init(capability: M2CookieSetSmokeParamsCapability = .cookieSet, params: M2HostCookieSetRequest) {
        self.capability = capability
        self.params = params
    }
}

/// Wire values of M2CookieSetSmokeParamsCapability.
public enum M2CookieSetSmokeParamsCapability: String, Codable, Sendable, CaseIterable {
    case cookieSet = "cookie.set"
}

public struct M2HostCookieSetRequest: Codable, Sendable {
    public let cookie: M2HostCookieRecord
    public let url: String?
    public let sessionId: String?

    public init(cookie: M2HostCookieRecord, url: String? = nil, sessionId: String? = nil) {
        self.cookie = cookie
        self.url = url
        self.sessionId = sessionId
    }
}

public struct M2HostCookieSetResponse: Codable, Sendable {
    public let stored: Bool

    public init(stored: Bool) {
        self.stored = stored
    }
}

public struct M2CookieSetCompleteParams: Codable, Sendable {
    public let operationId: Int64
    public let result: M2HostCookieSetResponse

    public init(operationId: Int64, result: M2HostCookieSetResponse) {
        self.operationId = operationId
        self.result = result
    }
}

public struct M2WebViewEvaluateJavaScriptSmokeParams: Codable, Sendable {
    public let capability: M2WebViewEvaluateJavaScriptSmokeParamsCapability
    public let params: M2HostWebViewEvaluateJavaScriptRequest

    public init(capability: M2WebViewEvaluateJavaScriptSmokeParamsCapability = .webviewEvaluateJavaScript, params: M2HostWebViewEvaluateJavaScriptRequest) {
        self.capability = capability
        self.params = params
    }
}

/// Wire values of M2WebViewEvaluateJavaScriptSmokeParamsCapability.
public enum M2WebViewEvaluateJavaScriptSmokeParamsCapability: String, Codable, Sendable, CaseIterable {
    case webviewEvaluateJavaScript = "webview.evaluateJavaScript"
}

public struct M2HostWebViewEvaluateJavaScriptRequest: Codable, Sendable {
    public let resourceUrlMatcherJavaScript: String?
    public let document: M2HostWebViewDocument
    public let javaScript: String
    public let headers: [String: ReaderM1JSONValue]?
    public let settleDelayMillis: Int64?
    public let timeoutMillis: Int64?
    public let profileId: String?

    public init(resourceUrlMatcherJavaScript: String? = nil, document: M2HostWebViewDocument, javaScript: String, headers: [String: ReaderM1JSONValue]? = nil, settleDelayMillis: Int64? = nil, timeoutMillis: Int64? = nil, profileId: String? = nil) {
        self.resourceUrlMatcherJavaScript = resourceUrlMatcherJavaScript
        self.document = document
        self.javaScript = javaScript
        self.headers = headers
        self.settleDelayMillis = settleDelayMillis
        self.timeoutMillis = timeoutMillis
        self.profileId = profileId
    }
}

public enum M2HostWebViewDocument: Codable, Sendable {
    case html(M2HostWebViewDocumentHtml)
    case url(M2HostWebViewDocumentUrl)

    private enum CodingKeys: String, CodingKey { case kind }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.kind) ? try fields.decode(String.self, forKey: .kind) : nil
        switch tag {
        case "html": self = .html(try M2HostWebViewDocumentHtml(from: decoder))
        case "url": self = .url(try M2HostWebViewDocumentUrl(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .kind, in: fields, debugDescription: "Unknown M2HostWebViewDocument tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .html(let value): try value.encode(to: encoder)
        case .url(let value): try value.encode(to: encoder)
        }
    }
}

public struct M2HostWebViewDocumentHtml: Codable, Sendable {
    public let kind: M2HostWebViewDocumentHtmlKind
    public let body: String
    public let baseUrl: String?

    public init(kind: M2HostWebViewDocumentHtmlKind = .html, body: String, baseUrl: String? = nil) {
        self.kind = kind
        self.body = body
        self.baseUrl = baseUrl
    }
}

public struct M2HostWebViewDocumentUrl: Codable, Sendable {
    public let kind: M2HostWebViewDocumentUrlKind
    public let url: String

    public init(kind: M2HostWebViewDocumentUrlKind = .url, url: String) {
        self.kind = kind
        self.url = url
    }
}

/// Wire values of M2HostWebViewDocumentHtmlKind.
public enum M2HostWebViewDocumentHtmlKind: String, Codable, Sendable, CaseIterable {
    case html = "html"
}

/// Wire values of M2HostWebViewDocumentUrlKind.
public enum M2HostWebViewDocumentUrlKind: String, Codable, Sendable, CaseIterable {
    case url = "url"
}

public struct M2HostWebViewEvaluateJavaScriptResponse: Codable, Sendable {
    public let resourceUrl: String?
    public let value: ReaderM1JSONValue
    public let finalUrl: String?
    public let title: String?

    public init(resourceUrl: String? = nil, value: ReaderM1JSONValue, finalUrl: String? = nil, title: String? = nil) {
        self.resourceUrl = resourceUrl
        self.value = value
        self.finalUrl = finalUrl
        self.title = title
    }
}

public struct M2WebViewEvaluateJavaScriptCompleteParams: Codable, Sendable {
    public let operationId: Int64
    public let result: M2HostWebViewEvaluateJavaScriptResponse

    public init(operationId: Int64, result: M2HostWebViewEvaluateJavaScriptResponse) {
        self.operationId = operationId
        self.result = result
    }
}

public struct M2MediaDownloadSmokeParams: Codable, Sendable {
    public let capability: M2MediaDownloadSmokeParamsCapability
    public let params: M2HostMediaDownloadRequest

    public init(capability: M2MediaDownloadSmokeParamsCapability = .mediaDownload, params: M2HostMediaDownloadRequest) {
        self.capability = capability
        self.params = params
    }
}

/// Wire values of M2MediaDownloadSmokeParamsCapability.
public enum M2MediaDownloadSmokeParamsCapability: String, Codable, Sendable, CaseIterable {
    case mediaDownload = "media.download"
}

public struct M2HostMediaDownloadRequest: Codable, Sendable {
    public let url: String
    public let method: M2HostMediaDownloadRequestMethod?
    public let headers: [String: String]?
    public let rangeStart: Int64?
    public let rangeEnd: Int64?
    public let ifNoneMatch: String?
    public let ifModifiedSince: String?
    public let cacheKey: String?
    public let savePath: String?
    public let maxBytes: Int64?
    public let sessionId: String?
    public let timeoutMillis: Int64?

    public init(url: String, method: M2HostMediaDownloadRequestMethod? = nil, headers: [String: String]? = nil, rangeStart: Int64? = nil, rangeEnd: Int64? = nil, ifNoneMatch: String? = nil, ifModifiedSince: String? = nil, cacheKey: String? = nil, savePath: String? = nil, maxBytes: Int64? = nil, sessionId: String? = nil, timeoutMillis: Int64? = nil) {
        self.url = url
        self.method = method
        self.headers = headers
        self.rangeStart = rangeStart
        self.rangeEnd = rangeEnd
        self.ifNoneMatch = ifNoneMatch
        self.ifModifiedSince = ifModifiedSince
        self.cacheKey = cacheKey
        self.savePath = savePath
        self.maxBytes = maxBytes
        self.sessionId = sessionId
        self.timeoutMillis = timeoutMillis
    }
}

/// Wire values of M2HostMediaDownloadRequestMethod.
public enum M2HostMediaDownloadRequestMethod: String, Codable, Sendable, CaseIterable {
    case get = "GET"
    case head = "HEAD"
}

public struct M2HostMediaDownloadResponse: Codable, Sendable {
    public let resourceId: String
    public let tempPath: String?
    public let statusCode: Int64
    public let contentType: String?
    public let contentLength: Int64?
    public let etag: String?
    public let byteLength: Int64
    public let sha256: String?
    public let fromCache: Bool?
    public let finalUrl: String?

    public init(resourceId: String, tempPath: String? = nil, statusCode: Int64, contentType: String? = nil, contentLength: Int64? = nil, etag: String? = nil, byteLength: Int64, sha256: String? = nil, fromCache: Bool? = nil, finalUrl: String? = nil) {
        self.resourceId = resourceId
        self.tempPath = tempPath
        self.statusCode = statusCode
        self.contentType = contentType
        self.contentLength = contentLength
        self.etag = etag
        self.byteLength = byteLength
        self.sha256 = sha256
        self.fromCache = fromCache
        self.finalUrl = finalUrl
    }
}

public struct M2MediaDownloadCompleteParams: Codable, Sendable {
    public let operationId: Int64
    public let result: M2HostMediaDownloadResponse

    public init(operationId: Int64, result: M2HostMediaDownloadResponse) {
        self.operationId = operationId
        self.result = result
    }
}

public struct M2HostErrorParams: Codable, Sendable {
    public let operationId: Int64
    public let error: ReaderCoreError
    public let diagnostics: M2HostErrorDiagnostics?

    public init(operationId: Int64, error: ReaderCoreError, diagnostics: M2HostErrorDiagnostics? = nil) {
        self.operationId = operationId
        self.error = error
        self.diagnostics = diagnostics
    }
}

public struct M2HostErrorDiagnostics: Codable, Sendable {
    public let code: M2HostErrorCode
    public let phase: M2HostErrorPhase
    public let message: String?
    public let details: [String: ReaderM1JSONValue]?

    public init(code: M2HostErrorCode, phase: M2HostErrorPhase, message: String? = nil, details: [String: ReaderM1JSONValue]? = nil) {
        self.code = code
        self.phase = phase
        self.message = message
        self.details = details
    }
}

/// Wire values of M2HostErrorCode.
public enum M2HostErrorCode: String, Codable, Sendable, CaseIterable {
    case capabilityUnavailable = "CAPABILITY_UNAVAILABLE"
    case permissionDenied = "PERMISSION_DENIED"
    case timeout = "TIMEOUT"
    case networkError = "NETWORK_ERROR"
    case tlsError = "TLS_ERROR"
    case httpError = "HTTP_ERROR"
    case invalidResponse = "INVALID_RESPONSE"
    case cancelled = "CANCELLED"
    case challengeRequired = "CHALLENGE_REQUIRED"
    case `internal` = "INTERNAL"
}

/// Wire values of M2HostErrorPhase.
public enum M2HostErrorPhase: String, Codable, Sendable, CaseIterable {
    case request = "request"
    case transport = "transport"
    case response = "response"
    case decode = "decode"
    case storage = "storage"
    case runtime = "runtime"
}

public struct M2RuntimeCancelParams: Codable, Sendable {
    public let requestId: Int64

    public init(requestId: Int64) {
        self.requestId = requestId
    }
}

public struct M2RuntimeCancelData: Codable, Sendable {
    public let cancelled: Bool

    public init(cancelled: Bool) {
        self.cancelled = cancelled
    }
}

public struct M2RuntimeSetHostCapabilitiesParams: Codable, Sendable {
    public let extensions: [String]?
    public let capabilities: [ReaderHostCapability]
    public let lanes: [M2HostLane]?
    public let platform: String?
    public let platformVersion: String?

    public init(extensions: [String]? = nil, capabilities: [ReaderHostCapability], lanes: [M2HostLane]? = nil, platform: String? = nil, platformVersion: String? = nil) {
        self.extensions = extensions
        self.capabilities = capabilities
        self.lanes = lanes
        self.platform = platform
        self.platformVersion = platformVersion
    }
}

/// Wire values of M2HostLane.
public enum M2HostLane: String, Codable, Sendable, CaseIterable {
    case antiBot = "anti_bot"
    case loginCookie = "login_cookie"
    case webviewRender = "webview_render"
    case mediaDownload = "media_download"
}

public struct M2RuntimeSetHostCapabilitiesData: Codable, Sendable {
    public let applied: Bool
    public let capabilities: Int64
    public let lanes: Int64

    public init(applied: Bool, capabilities: Int64, lanes: Int64) {
        self.applied = applied
        self.capabilities = capabilities
        self.lanes = lanes
    }
}

public struct M2SourceImportParams: Codable, Sendable {
    public let sourceId: String?
    public let name: String?
    public let baseUrl: String?
    public let rules: [String: ReaderM1JSONValue]?
    public let bookSource: [String: ReaderM1JSONValue]?
    public let useSourceReplacement: Bool?
    public let expectedVersion: String?

    public init(sourceId: String? = nil, name: String? = nil, baseUrl: String? = nil, rules: [String: ReaderM1JSONValue]? = nil, bookSource: [String: ReaderM1JSONValue]? = nil, useSourceReplacement: Bool? = nil, expectedVersion: String? = nil) {
        self.sourceId = sourceId
        self.name = name
        self.baseUrl = baseUrl
        self.rules = rules
        self.bookSource = bookSource
        self.useSourceReplacement = useSourceReplacement
        self.expectedVersion = expectedVersion
    }
}

public struct M2SourceImportData: Codable, Sendable {
    public let sourceId: String
    public let name: String
    public let imported: Bool

    public init(sourceId: String, name: String, imported: Bool) {
        self.sourceId = sourceId
        self.name = name
        self.imported = imported
    }
}

public struct M2BookTocParams: Codable, Sendable {
    public let preparationRevision: Int64?
    public let sourceId: String
    public let bookId: String
    public let tocResponse: String?
    public let tocRequest: M2HostHttpRequest?
    public let source: [String: ReaderM1JSONValue]?
    public let tocUrl: String?
    public let variables: [String: String]?

    public init(preparationRevision: Int64? = nil, sourceId: String, bookId: String, tocResponse: String? = nil, tocRequest: M2HostHttpRequest? = nil, source: [String: ReaderM1JSONValue]? = nil, tocUrl: String? = nil, variables: [String: String]? = nil) {
        self.preparationRevision = preparationRevision
        self.sourceId = sourceId
        self.bookId = bookId
        self.tocResponse = tocResponse
        self.tocRequest = tocRequest
        self.source = source
        self.tocUrl = tocUrl
        self.variables = variables
    }
}

public struct M2BookTocData: Codable, Sendable {
    public let sourceVersion: String?
    public let catalogAt: Int64?
    public let catalogVersion: String?
    public let contextVersion: String?
    public let continuationVariables: [String: String]?
    public let catalogInstalled: Bool?
    public let sourceId: String
    public let bookId: String
    public let toc: [M2BookTocEntryData]
    public let http: M2RemoteHttpDiagnosticsData?
    public let readableChapterIndexes: [Int64]?
    public let directoryProofState: M2BookTocDataDirectoryProofState?
    public let catalogDeferredReason: M2BookTocDataCatalogDeferredReason?

    public init(sourceVersion: String? = nil, catalogAt: Int64? = nil, catalogVersion: String? = nil, contextVersion: String? = nil, continuationVariables: [String: String]? = nil, catalogInstalled: Bool? = nil, sourceId: String, bookId: String, toc: [M2BookTocEntryData], http: M2RemoteHttpDiagnosticsData? = nil, readableChapterIndexes: [Int64]? = nil, directoryProofState: M2BookTocDataDirectoryProofState? = nil, catalogDeferredReason: M2BookTocDataCatalogDeferredReason? = nil) {
        self.sourceVersion = sourceVersion
        self.catalogAt = catalogAt
        self.catalogVersion = catalogVersion
        self.contextVersion = contextVersion
        self.continuationVariables = continuationVariables
        self.catalogInstalled = catalogInstalled
        self.sourceId = sourceId
        self.bookId = bookId
        self.toc = toc
        self.http = http
        self.readableChapterIndexes = readableChapterIndexes
        self.directoryProofState = directoryProofState
        self.catalogDeferredReason = catalogDeferredReason
    }
}

public struct M2BookTocEntryData: Codable, Sendable {
    public let displayTitle: String?
    public let contextTitle: String?
    public let isVip: Bool?
    public let isPay: Bool?
    public let index: Int64
    public let title: String
    public let url: String
    public let level: Int64?
    public let variables: [String: String]?

    public init(displayTitle: String? = nil, contextTitle: String? = nil, isVip: Bool? = nil, isPay: Bool? = nil, index: Int64, title: String, url: String, level: Int64? = nil, variables: [String: String]? = nil) {
        self.displayTitle = displayTitle
        self.contextTitle = contextTitle
        self.isVip = isVip
        self.isPay = isPay
        self.index = index
        self.title = title
        self.url = url
        self.level = level
        self.variables = variables
    }
}

public struct M2RemoteHttpDiagnosticsData: Codable, Sendable {
    public let responseBytes: Int64?
    public let firstResponseBytes: Int64?
    public let responseDigest: String?
    public let firstResponseDigest: String?
    public let finalUrlDigest: String?
    public let status: Int64?
    public let headers: [String: ReaderM1JSONValue]?
    public let finalUrl: String?
    public let charsetHint: String?
    public let session: M2HostHttpSession?
    public let redirects: [M2HostHttpRedirect]?
    public let cookies: [M2HostHttpCookie]?

    public init(responseBytes: Int64? = nil, firstResponseBytes: Int64? = nil, responseDigest: String? = nil, firstResponseDigest: String? = nil, finalUrlDigest: String? = nil, status: Int64? = nil, headers: [String: ReaderM1JSONValue]? = nil, finalUrl: String? = nil, charsetHint: String? = nil, session: M2HostHttpSession? = nil, redirects: [M2HostHttpRedirect]? = nil, cookies: [M2HostHttpCookie]? = nil) {
        self.responseBytes = responseBytes
        self.firstResponseBytes = firstResponseBytes
        self.responseDigest = responseDigest
        self.firstResponseDigest = firstResponseDigest
        self.finalUrlDigest = finalUrlDigest
        self.status = status
        self.headers = headers
        self.finalUrl = finalUrl
        self.charsetHint = charsetHint
        self.session = session
        self.redirects = redirects
        self.cookies = cookies
    }
}

/// Wire values of M2BookTocDataDirectoryProofState.
public enum M2BookTocDataDirectoryProofState: String, Codable, Sendable, CaseIterable {
    case verified = "verified"
    case legacyUnknown = "legacyUnknown"
    case invalid = "invalid"
}

/// Wire values of M2BookTocDataCatalogDeferredReason.
public enum M2BookTocDataCatalogDeferredReason: String, Codable, Sendable, CaseIterable {
    case sourceSwitchPending = "sourceSwitchPending"
}

public struct M2CacheBookPrefetchParams: Codable, Sendable {
    public let preparationRevision: Int64?
    public let sourceId: String
    public let bookId: String
    public let chapterRange: [Int64]
    public let priority: Int64?
    public let requestedAt: Int64?
    public let contentKind: M2CacheBookPrefetchParamsContentKind?
    public let operationId: String?
    public let sequence: Int64?
    public let progressEvents: Bool?

    public init(preparationRevision: Int64? = nil, sourceId: String, bookId: String, chapterRange: [Int64], priority: Int64? = nil, requestedAt: Int64? = nil, contentKind: M2CacheBookPrefetchParamsContentKind? = nil, operationId: String? = nil, sequence: Int64? = nil, progressEvents: Bool? = nil) {
        self.preparationRevision = preparationRevision
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterRange = chapterRange
        self.priority = priority
        self.requestedAt = requestedAt
        self.contentKind = contentKind
        self.operationId = operationId
        self.sequence = sequence
        self.progressEvents = progressEvents
    }
}

/// Wire values of M2CacheBookPrefetchParamsContentKind.
public enum M2CacheBookPrefetchParamsContentKind: String, Codable, Sendable, CaseIterable {
    case text = "text"
    case manga = "manga"
}

public struct M2CacheBookPrefetchData: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterRange: [Int64]
    public let chapterCount: Int64
    public let prefetchedCount: Int64
    public let queuedIndexes: [Int64]
    public let alreadyQueuedIndexes: [Int64]
    public let skippedCachedIndexes: [Int64]
    public let materializations: [M2CacheChapterMaterializationData]

    public init(sourceId: String, bookId: String, chapterRange: [Int64], chapterCount: Int64, prefetchedCount: Int64, queuedIndexes: [Int64], alreadyQueuedIndexes: [Int64], skippedCachedIndexes: [Int64], materializations: [M2CacheChapterMaterializationData]) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterRange = chapterRange
        self.chapterCount = chapterCount
        self.prefetchedCount = prefetchedCount
        self.queuedIndexes = queuedIndexes
        self.alreadyQueuedIndexes = alreadyQueuedIndexes
        self.skippedCachedIndexes = skippedCachedIndexes
        self.materializations = materializations
    }
}

public enum M2DownloadOperationData: Codable, Sendable {
    case prefetch(M2CacheBookPrefetchData)
    case task(M2CacheDownloadTaskResult)
    case report(M2CacheChapterMaterializationReportData)

    private enum CodingKeys: String, CodingKey { case chapterRange, status, state }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let matches = [
            fields.contains(.chapterRange),
            fields.contains(.status),
            fields.contains(.state),
        ]
        guard matches.filter({ $0 }).count == 1, let index = matches.firstIndex(of: true) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown or ambiguous M2DownloadOperationData variant"))
        }
        switch index {
        case 0: self = .prefetch(try M2CacheBookPrefetchData(from: decoder))
        case 1: self = .task(try M2CacheDownloadTaskResult(from: decoder))
        case 2: self = .report(try M2CacheChapterMaterializationReportData(from: decoder))
        default:
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown M2DownloadOperationData variant index"))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .prefetch(let value): try value.encode(to: encoder)
        case .task(let value): try value.encode(to: encoder)
        case .report(let value): try value.encode(to: encoder)
        }
    }
}

public struct M2CacheDownloadTaskResult: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let status: M2CacheDownloadTaskResultStatus
    public let attempts: Int64
    public let maxAttempts: Int64

    public init(sourceId: String, bookId: String, chapterIndex: Int64, status: M2CacheDownloadTaskResultStatus, attempts: Int64, maxAttempts: Int64) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.status = status
        self.attempts = attempts
        self.maxAttempts = maxAttempts
    }
}

public struct M2CacheChapterMaterializationReportData: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let state: M2CacheChapterState
    public let retainedCachedBody: Bool

    public init(sourceId: String, bookId: String, chapterIndex: Int64, state: M2CacheChapterState, retainedCachedBody: Bool) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.state = state
        self.retainedCachedBody = retainedCachedBody
    }
}

public struct M2CacheChapterMaterializationData: Codable, Sendable {
    public let chapterIndex: Int64
    public let token: String
    public let manga: M2MangaChapterData?

    public init(chapterIndex: Int64, token: String, manga: M2MangaChapterData? = nil) {
        self.chapterIndex = chapterIndex
        self.token = token
        self.manga = manga
    }
}

public struct M2MangaChapterData: Codable, Sendable {
    public let manifest: M2MangaManifest
    public let chapterIndex: Int64
    public let chapterTitle: String
    public let cached: Bool
    public let resources: [M2MangaResourceData]
    public let progressMapping: M2MangaProgressMapping?
    public let anchorMapping: M2MangaAnchorMapping?

    public init(manifest: M2MangaManifest, chapterIndex: Int64, chapterTitle: String, cached: Bool, resources: [M2MangaResourceData], progressMapping: M2MangaProgressMapping? = nil, anchorMapping: M2MangaAnchorMapping? = nil) {
        self.manifest = manifest
        self.chapterIndex = chapterIndex
        self.chapterTitle = chapterTitle
        self.cached = cached
        self.resources = resources
        self.progressMapping = progressMapping
        self.anchorMapping = anchorMapping
    }
}

public struct M2MangaManifest: Codable, Sendable {
    public let chapter: M2MangaChapterIdentity
    public let sourceRuleVersion: String
    public let manifestVersion: String
    public let decodeRevision: String
    public let pages: [M2MangaManifestPage]
    public let displayHints: M2MangaDisplayHints?

    public init(chapter: M2MangaChapterIdentity, sourceRuleVersion: String, manifestVersion: String, decodeRevision: String, pages: [M2MangaManifestPage], displayHints: M2MangaDisplayHints? = nil) {
        self.chapter = chapter
        self.sourceRuleVersion = sourceRuleVersion
        self.manifestVersion = manifestVersion
        self.decodeRevision = decodeRevision
        self.pages = pages
        self.displayHints = displayHints
    }
}

public struct M2MangaChapterIdentity: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterId: String

    public init(sourceId: String, bookId: String, chapterId: String) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterId = chapterId
    }
}

public struct M2MangaManifestPage: Codable, Sendable {
    public let pageId: String
    public let ordinal: Int64
    public let resourceRef: String
    public let identity: M2MangaPageIdentity?

    public init(pageId: String, ordinal: Int64, resourceRef: String, identity: M2MangaPageIdentity? = nil) {
        self.pageId = pageId
        self.ordinal = ordinal
        self.resourceRef = resourceRef
        self.identity = identity
    }
}

public struct M2MangaPageIdentity: Codable, Sendable {
    public let kind: M2MangaPageIdentityKind
    public let value: String

    public init(kind: M2MangaPageIdentityKind, value: String) {
        self.kind = kind
        self.value = value
    }
}

/// Wire values of M2MangaPageIdentityKind.
public enum M2MangaPageIdentityKind: String, Codable, Sendable, CaseIterable {
    case sourceId = "sourceId"
    case request = "request"
}

public struct M2MangaDisplayHints: Codable, Sendable {
    public let sourceImageStyle: String
    public let fit: M2MangaDisplayHintsFit?

    public init(sourceImageStyle: String, fit: M2MangaDisplayHintsFit? = nil) {
        self.sourceImageStyle = sourceImageStyle
        self.fit = fit
    }
}

/// Wire values of M2MangaDisplayHintsFit.
public enum M2MangaDisplayHintsFit: String, Codable, Sendable, CaseIterable {
    case width = "width"
    case contain = "contain"
}

public struct M2MangaResourceData: Codable, Sendable {
    public let resourceRef: String
    public let request: M2MangaResourceDataRequest

    public init(resourceRef: String, request: M2MangaResourceDataRequest) {
        self.resourceRef = resourceRef
        self.request = request
    }
}

public struct M2MangaResourceDataRequest: Codable, Sendable {
    public let url: String
    public let requestRule: String?
    public let referrer: String?
    public let headers: [String: String]?
    public let sourcePageId: String?

    public init(url: String, requestRule: String? = nil, referrer: String? = nil, headers: [String: String]? = nil, sourcePageId: String? = nil) {
        self.url = url
        self.requestRule = requestRule
        self.referrer = referrer
        self.headers = headers
        self.sourcePageId = sourcePageId
    }
}

public struct M2MangaProgressMapping: Codable, Sendable {
    public let status: M2MangaProgressMappingStatus
    public let reason: String
    public let fromManifestVersion: String
    public let fromPageId: String
    public let progressRevision: Int64
    public let targetPageId: String?
    public let targetOrdinal: Int64?

    public init(status: M2MangaProgressMappingStatus, reason: String, fromManifestVersion: String, fromPageId: String, progressRevision: Int64, targetPageId: String? = nil, targetOrdinal: Int64? = nil) {
        self.status = status
        self.reason = reason
        self.fromManifestVersion = fromManifestVersion
        self.fromPageId = fromPageId
        self.progressRevision = progressRevision
        self.targetPageId = targetPageId
        self.targetOrdinal = targetOrdinal
    }
}

/// Wire values of M2MangaProgressMappingStatus.
public enum M2MangaProgressMappingStatus: String, Codable, Sendable, CaseIterable {
    case exact = "exact"
    case approximate = "approximate"
    case unresolved = "unresolved"
}

public struct M2MangaAnchorMapping: Codable, Sendable {
    public let status: M2MangaAnchorMappingStatus
    public let reason: String
    public let fromManifestVersion: String
    public let fromPageId: String
    public let targetPageId: String?
    public let targetOrdinal: Int64?

    public init(status: M2MangaAnchorMappingStatus, reason: String, fromManifestVersion: String, fromPageId: String, targetPageId: String? = nil, targetOrdinal: Int64? = nil) {
        self.status = status
        self.reason = reason
        self.fromManifestVersion = fromManifestVersion
        self.fromPageId = fromPageId
        self.targetPageId = targetPageId
        self.targetOrdinal = targetOrdinal
    }
}

/// Wire values of M2MangaAnchorMappingStatus.
public enum M2MangaAnchorMappingStatus: String, Codable, Sendable, CaseIterable {
    case exact = "exact"
    case approximate = "approximate"
    case unresolved = "unresolved"
}

public struct M2CacheDownloadOperationQueryParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let operationId: String?
    public let expected: M2DownloadOperationExpected?
    public let action: M2CacheDownloadOperationQueryParamsAction
    public let chapterIndex: Int64?

    public init(sourceId: String, bookId: String, operationId: String? = nil, expected: M2DownloadOperationExpected? = nil, action: M2CacheDownloadOperationQueryParamsAction, chapterIndex: Int64? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.operationId = operationId
        self.expected = expected
        self.action = action
        self.chapterIndex = chapterIndex
    }
}

public enum M2DownloadOperationExpected: Codable, Sendable {
    case prefetch(M2DownloadOperationExpectedPrefetch)
    case pause(M2DownloadOperationExpectedPause)
    case resume(M2DownloadOperationExpectedResume)
    case cancel(M2DownloadOperationExpectedCancel)
    case report(M2DownloadOperationExpectedReport)

    private enum CodingKeys: String, CodingKey { case action }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.action) ? try fields.decode(String.self, forKey: .action) : nil
        switch tag {
        case "prefetch": self = .prefetch(try M2DownloadOperationExpectedPrefetch(from: decoder))
        case "pause": self = .pause(try M2DownloadOperationExpectedPause(from: decoder))
        case "resume": self = .resume(try M2DownloadOperationExpectedResume(from: decoder))
        case "cancel": self = .cancel(try M2DownloadOperationExpectedCancel(from: decoder))
        case "report": self = .report(try M2DownloadOperationExpectedReport(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .action, in: fields, debugDescription: "Unknown M2DownloadOperationExpected tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .prefetch(let value): try value.encode(to: encoder)
        case .pause(let value): try value.encode(to: encoder)
        case .resume(let value): try value.encode(to: encoder)
        case .cancel(let value): try value.encode(to: encoder)
        case .report(let value): try value.encode(to: encoder)
        }
    }
}

public struct M2DownloadOperationExpectedPrefetch: Codable, Sendable {
    public let action: M2DownloadOperationExpectedPrefetchAction
    public let params: M2DownloadOperationExpectedPrefetchParams

    public init(action: M2DownloadOperationExpectedPrefetchAction = .prefetch, params: M2DownloadOperationExpectedPrefetchParams) {
        self.action = action
        self.params = params
    }
}

public struct M2DownloadOperationExpectedPause: Codable, Sendable {
    public let action: M2DownloadOperationExpectedPauseAction
    public let params: M2DownloadOperationExpectedPauseParams

    public init(action: M2DownloadOperationExpectedPauseAction = .pause, params: M2DownloadOperationExpectedPauseParams) {
        self.action = action
        self.params = params
    }
}

public struct M2DownloadOperationExpectedResume: Codable, Sendable {
    public let action: M2DownloadOperationExpectedResumeAction
    public let params: M2DownloadOperationExpectedResumeParams

    public init(action: M2DownloadOperationExpectedResumeAction = .resume, params: M2DownloadOperationExpectedResumeParams) {
        self.action = action
        self.params = params
    }
}

public struct M2DownloadOperationExpectedCancel: Codable, Sendable {
    public let action: M2DownloadOperationExpectedCancelAction
    public let params: M2DownloadOperationExpectedCancelParams

    public init(action: M2DownloadOperationExpectedCancelAction = .cancel, params: M2DownloadOperationExpectedCancelParams) {
        self.action = action
        self.params = params
    }
}

public struct M2DownloadOperationExpectedReport: Codable, Sendable {
    public let action: M2DownloadOperationExpectedReportAction
    public let params: M2DownloadOperationExpectedReportParams

    public init(action: M2DownloadOperationExpectedReportAction = .report, params: M2DownloadOperationExpectedReportParams) {
        self.action = action
        self.params = params
    }
}

/// Wire values of M2DownloadOperationExpectedPrefetchAction.
public enum M2DownloadOperationExpectedPrefetchAction: String, Codable, Sendable, CaseIterable {
    case prefetch = "prefetch"
}

public struct M2DownloadOperationExpectedPrefetchParams: Codable, Sendable {
    public let preparationRevision: Int64?
    public let sourceId: String
    public let bookId: String
    public let chapterRange: [Int64]
    public let priority: Int64?
    public let requestedAt: Int64?
    public let contentKind: M2DownloadOperationExpectedPrefetchParamsContentKind?
    public let operationId: String
    public let sequence: Int64
    public let progressEvents: Bool?

    public init(preparationRevision: Int64? = nil, sourceId: String, bookId: String, chapterRange: [Int64], priority: Int64? = nil, requestedAt: Int64? = nil, contentKind: M2DownloadOperationExpectedPrefetchParamsContentKind? = nil, operationId: String, sequence: Int64, progressEvents: Bool? = nil) {
        self.preparationRevision = preparationRevision
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterRange = chapterRange
        self.priority = priority
        self.requestedAt = requestedAt
        self.contentKind = contentKind
        self.operationId = operationId
        self.sequence = sequence
        self.progressEvents = progressEvents
    }
}

/// Wire values of M2DownloadOperationExpectedPrefetchParamsContentKind.
public enum M2DownloadOperationExpectedPrefetchParamsContentKind: String, Codable, Sendable, CaseIterable {
    case text = "text"
    case manga = "manga"
}

/// Wire values of M2DownloadOperationExpectedPauseAction.
public enum M2DownloadOperationExpectedPauseAction: String, Codable, Sendable, CaseIterable {
    case pause = "pause"
}

public struct M2DownloadOperationExpectedPauseParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let now: Int64?
    public let operationId: String
    public let sequence: Int64

    public init(sourceId: String, bookId: String, chapterIndex: Int64, now: Int64? = nil, operationId: String, sequence: Int64) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.now = now
        self.operationId = operationId
        self.sequence = sequence
    }
}

/// Wire values of M2DownloadOperationExpectedResumeAction.
public enum M2DownloadOperationExpectedResumeAction: String, Codable, Sendable, CaseIterable {
    case resume = "resume"
}

public struct M2DownloadOperationExpectedResumeParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let now: Int64?
    public let operationId: String
    public let sequence: Int64

    public init(sourceId: String, bookId: String, chapterIndex: Int64, now: Int64? = nil, operationId: String, sequence: Int64) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.now = now
        self.operationId = operationId
        self.sequence = sequence
    }
}

/// Wire values of M2DownloadOperationExpectedCancelAction.
public enum M2DownloadOperationExpectedCancelAction: String, Codable, Sendable, CaseIterable {
    case cancel = "cancel"
}

public struct M2DownloadOperationExpectedCancelParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let now: Int64?
    public let operationId: String
    public let sequence: Int64

    public init(sourceId: String, bookId: String, chapterIndex: Int64, now: Int64? = nil, operationId: String, sequence: Int64) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.now = now
        self.operationId = operationId
        self.sequence = sequence
    }
}

/// Wire values of M2DownloadOperationExpectedReportAction.
public enum M2DownloadOperationExpectedReportAction: String, Codable, Sendable, CaseIterable {
    case report = "report"
}

public struct M2DownloadOperationExpectedReportParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let token: String
    public let outcome: M2DownloadOperationExpectedReportParamsOutcome
    public let errorCode: String?
    public let reportedAt: Int64?
    public let manga: M2MangaOfflineReceipt?
    public let operationId: String
    public let sequence: Int64

    public init(sourceId: String, bookId: String, chapterIndex: Int64, token: String, outcome: M2DownloadOperationExpectedReportParamsOutcome, errorCode: String? = nil, reportedAt: Int64? = nil, manga: M2MangaOfflineReceipt? = nil, operationId: String, sequence: Int64) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.token = token
        self.outcome = outcome
        self.errorCode = errorCode
        self.reportedAt = reportedAt
        self.manga = manga
        self.operationId = operationId
        self.sequence = sequence
    }
}

/// Wire values of M2DownloadOperationExpectedReportParamsOutcome.
public enum M2DownloadOperationExpectedReportParamsOutcome: String, Codable, Sendable, CaseIterable {
    case completed = "completed"
    case failed = "failed"
}

public struct M2MangaOfflineReceipt: Codable, Sendable {
    public let chapter: M2MangaChapterIdentity
    public let manifestVersion: String
    public let resourceRefs: [String]

    public init(chapter: M2MangaChapterIdentity, manifestVersion: String, resourceRefs: [String]) {
        self.chapter = chapter
        self.manifestVersion = manifestVersion
        self.resourceRefs = resourceRefs
    }
}

/// Wire values of M2CacheDownloadOperationQueryParamsAction.
public enum M2CacheDownloadOperationQueryParamsAction: String, Codable, Sendable, CaseIterable {
    case prefetch = "prefetch"
    case pause = "pause"
    case resume = "resume"
    case cancel = "cancel"
    case report = "report"
}

public struct M2DownloadOperationQueryData: Codable, Sendable {
    public let head: M2ReadingOperationBinding?
    public let receipt: M2DownloadOperationReceipt?
    public let canResumeOriginal: Bool

    public init(head: M2ReadingOperationBinding?, receipt: M2DownloadOperationReceipt?, canResumeOriginal: Bool) {
        self.head = head
        self.receipt = receipt
        self.canResumeOriginal = canResumeOriginal
    }

    private enum CodingKeys: String, CodingKey {
        case head = "head"
        case receipt = "receipt"
        case canResumeOriginal = "canResumeOriginal"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        head = try fields.decode(M2ReadingOperationBinding?.self, forKey: .head)
        receipt = try fields.decode(M2DownloadOperationReceipt?.self, forKey: .receipt)
        canResumeOriginal = try fields.decode(Bool.self, forKey: .canResumeOriginal)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(head, forKey: .head)
        try fields.encode(receipt, forKey: .receipt)
        try fields.encode(canResumeOriginal, forKey: .canResumeOriginal)
    }
}

public struct M2ReadingOperationBinding: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64
    public let payloadFingerprint: String

    public init(operationId: String, sequence: Int64, payloadFingerprint: String) {
        self.operationId = operationId
        self.sequence = sequence
        self.payloadFingerprint = payloadFingerprint
    }
}

public struct M2DownloadOperationReceipt: Codable, Sendable {
    public let binding: M2ReadingOperationBinding
    public let phase: M2DownloadOperationReceiptPhase
    public let action: M2DownloadOperationReceiptAction
    public let data: M2DownloadOperationData?

    public init(binding: M2ReadingOperationBinding, phase: M2DownloadOperationReceiptPhase, action: M2DownloadOperationReceiptAction, data: M2DownloadOperationData?) {
        self.binding = binding
        self.phase = phase
        self.action = action
        self.data = data
    }

    private enum CodingKeys: String, CodingKey {
        case binding = "binding"
        case phase = "phase"
        case action = "action"
        case data = "data"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        binding = try fields.decode(M2ReadingOperationBinding.self, forKey: .binding)
        phase = try fields.decode(M2DownloadOperationReceiptPhase.self, forKey: .phase)
        action = try fields.decode(M2DownloadOperationReceiptAction.self, forKey: .action)
        data = try fields.decode(M2DownloadOperationData?.self, forKey: .data)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(binding, forKey: .binding)
        try fields.encode(phase, forKey: .phase)
        try fields.encode(action, forKey: .action)
        try fields.encode(data, forKey: .data)
    }
}

/// Wire values of M2DownloadOperationReceiptPhase.
public enum M2DownloadOperationReceiptPhase: String, Codable, Sendable, CaseIterable {
    case pending = "pending"
    case committed = "committed"
    case settled = "settled"
}

/// Wire values of M2DownloadOperationReceiptAction.
public enum M2DownloadOperationReceiptAction: String, Codable, Sendable, CaseIterable {
    case prefetch = "prefetch"
    case pause = "pause"
    case resume = "resume"
    case cancel = "cancel"
    case report = "report"
}

/// Wire values of M2CacheDownloadTaskResultStatus.
public enum M2CacheDownloadTaskResultStatus: String, Codable, Sendable, CaseIterable {
    case pending = "pending"
    case paused = "paused"
    case inProgress = "inProgress"
    case completed = "completed"
    case failed = "failed"
    case cancelled = "cancelled"
}

/// Wire values of M2CacheChapterState.
public enum M2CacheChapterState: String, Codable, Sendable, CaseIterable {
    case missing = "missing"
    case queued = "queued"
    case paused = "paused"
    case inProgress = "inProgress"
    case cached = "cached"
    case completed = "completed"
    case failed = "failed"
    case cancelled = "cancelled"
}

public struct M2CacheDownloadOperationSettleParams: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64
    public let payloadFingerprint: String
    public let sourceId: String
    public let bookId: String
    public let action: M2CacheDownloadOperationSettleParamsAction
    public let chapterIndex: Int64?

    public init(operationId: String, sequence: Int64, payloadFingerprint: String, sourceId: String, bookId: String, action: M2CacheDownloadOperationSettleParamsAction, chapterIndex: Int64? = nil) {
        self.operationId = operationId
        self.sequence = sequence
        self.payloadFingerprint = payloadFingerprint
        self.sourceId = sourceId
        self.bookId = bookId
        self.action = action
        self.chapterIndex = chapterIndex
    }
}

/// Wire values of M2CacheDownloadOperationSettleParamsAction.
public enum M2CacheDownloadOperationSettleParamsAction: String, Codable, Sendable, CaseIterable {
    case prefetch = "prefetch"
    case pause = "pause"
    case resume = "resume"
    case cancel = "cancel"
    case report = "report"
}

public struct M2SourceListParams: Codable, Sendable {
    public let includeCheckReports: Bool?
    public let checkReportVersion: M2SourceListParamsCheckReportVersion?
    public let sourceId: String?
    public let enabledOnly: Bool?
    public let includeBookSource: Bool?

    public init(includeCheckReports: Bool? = nil, checkReportVersion: M2SourceListParamsCheckReportVersion? = nil, sourceId: String? = nil, enabledOnly: Bool? = nil, includeBookSource: Bool? = nil) {
        self.includeCheckReports = includeCheckReports
        self.checkReportVersion = checkReportVersion
        self.sourceId = sourceId
        self.enabledOnly = enabledOnly
        self.includeBookSource = includeBookSource
    }
}

public enum M2SourceListParamsCheckReportVersion: Int64, Codable, Sendable, CaseIterable {
    case v1 = 1
    case v2 = 2
}

public struct M2SourceListData: Codable, Sendable {
    public let sources: [M2SourceListEntry]
    public let total: Int64

    public init(sources: [M2SourceListEntry], total: Int64) {
        self.sources = sources
        self.total = total
    }
}

public struct M2SourceListEntry: Codable, Sendable {
    public let checkReports: [M2SourceCheckHistoryEntry]?
    public let sourceVersion: String?
    public let sourceId: String
    public let name: String
    public let baseUrl: String
    public let enabled: Bool
    public let enabledExplore: Bool
    public let bookSourceGroup: String?
    public let bookSourceType: ReaderM1JSONValue?
    public let loginUrl: String?
    public let bookSource: [String: ReaderM1JSONValue]?

    public init(checkReports: [M2SourceCheckHistoryEntry]? = nil, sourceVersion: String? = nil, sourceId: String, name: String, baseUrl: String, enabled: Bool, enabledExplore: Bool, bookSourceGroup: String? = nil, bookSourceType: ReaderM1JSONValue? = nil, loginUrl: String? = nil, bookSource: [String: ReaderM1JSONValue]? = nil) {
        self.checkReports = checkReports
        self.sourceVersion = sourceVersion
        self.sourceId = sourceId
        self.name = name
        self.baseUrl = baseUrl
        self.enabled = enabled
        self.enabledExplore = enabledExplore
        self.bookSourceGroup = bookSourceGroup
        self.bookSourceType = bookSourceType
        self.loginUrl = loginUrl
        self.bookSource = bookSource
    }
}

public struct M2SourceCheckHistoryEntry: Codable, Sendable {
    public let checkedAtMs: Int64
    public let stale: Bool
    public let report: M2SourceCheckReport

    public init(checkedAtMs: Int64, stale: Bool, report: M2SourceCheckReport) {
        self.checkedAtMs = checkedAtMs
        self.stale = stale
        self.report = report
    }
}

public struct M2SourceCheckReport: Codable, Sendable {
    public let version: M2SourceCheckReportVersion
    public let mode: M2SourceCheckReportMode
    public let traceId: String
    public let ruleDigest: String?
    public let inputDigest: String
    public let executionOptions: M2SourceCheckExecutionOptions?
    public let executionOptionsDigest: String?
    public let contentKind: M2SourceCheckReportContentKind?
    public let steps: [M2SourceCheckReportStepsItem]

    public init(version: M2SourceCheckReportVersion, mode: M2SourceCheckReportMode, traceId: String, ruleDigest: String? = nil, inputDigest: String, executionOptions: M2SourceCheckExecutionOptions? = nil, executionOptionsDigest: String? = nil, contentKind: M2SourceCheckReportContentKind? = nil, steps: [M2SourceCheckReportStepsItem]) {
        self.version = version
        self.mode = mode
        self.traceId = traceId
        self.ruleDigest = ruleDigest
        self.inputDigest = inputDigest
        self.executionOptions = executionOptions
        self.executionOptionsDigest = executionOptionsDigest
        self.contentKind = contentKind
        self.steps = steps
    }
}

public enum M2SourceCheckReportVersion: Int64, Codable, Sendable, CaseIterable {
    case v1 = 1
    case v2 = 2
}

/// Wire values of M2SourceCheckReportMode.
public enum M2SourceCheckReportMode: String, Codable, Sendable, CaseIterable {
    case legacy = "legacy"
    case search = "search"
    case explore = "explore"
}

public struct M2SourceCheckExecutionOptions: Codable, Sendable {
    public let timeoutMs: Int64

    public init(timeoutMs: Int64) {
        self.timeoutMs = timeoutMs
    }
}

/// Wire values of M2SourceCheckReportContentKind.
public enum M2SourceCheckReportContentKind: String, Codable, Sendable, CaseIterable {
    case text = "text"
    case urlOnly = "url_only"
    case image = "image"
    case audio = "audio"
    case empty = "empty"
    case unsupported = "unsupported"
}

public struct M2SourceCheckReportStepsItem: Codable, Sendable {
    public let level: M2SourceCheckReportStepsItemLevel
    public let requested: Bool
    public let executed: Bool
    public let status: M2SourceCheckReportStepsItemStatus
    public let durationMs: Int64
    public let reason: String?

    public init(level: M2SourceCheckReportStepsItemLevel, requested: Bool, executed: Bool, status: M2SourceCheckReportStepsItemStatus, durationMs: Int64, reason: String? = nil) {
        self.level = level
        self.requested = requested
        self.executed = executed
        self.status = status
        self.durationMs = durationMs
        self.reason = reason
    }
}

/// Wire values of M2SourceCheckReportStepsItemLevel.
public enum M2SourceCheckReportStepsItemLevel: String, Codable, Sendable, CaseIterable {
    case l1 = "L1"
    case l2 = "L2"
    case l3 = "L3"
    case l4 = "L4"
    case l5 = "L5"
}

/// Wire values of M2SourceCheckReportStepsItemStatus.
public enum M2SourceCheckReportStepsItemStatus: String, Codable, Sendable, CaseIterable {
    case pass = "pass"
    case fail = "fail"
    case notRequested = "not_requested"
    case notSupported = "not_supported"
    case blocked = "blocked"
    case cancelled = "cancelled"
}

public struct M2SourceUpdateParams: Codable, Sendable {
    public let sourceId: String
    public let enabled: Bool
    public let expectedSourceVersion: String?

    public init(sourceId: String, enabled: Bool, expectedSourceVersion: String? = nil) {
        self.sourceId = sourceId
        self.enabled = enabled
        self.expectedSourceVersion = expectedSourceVersion
    }
}

public struct M2SourceUpdateData: Codable, Sendable {
    public let source: M2SourceListEntry

    public init(source: M2SourceListEntry) {
        self.source = source
    }
}

public struct M2SourceDeleteParams: Codable, Sendable {
    public let sourceIds: [String]

    public init(sourceIds: [String]) {
        self.sourceIds = sourceIds
    }
}

public struct M2SourceDeleteData: Codable, Sendable {
    public let deleted: Int64

    public init(deleted: Int64) {
        self.deleted = deleted
    }
}

public struct M2SourceCheckParams: Codable, Sendable {
    public let sourceIds: [String]
    public let keyword: String?
    public let timeoutMs: Int64?
    public let levels: [M2SourceCheckParamsLevelsItem]?
    public let responses: [M2SourceCheckInput]?

    public init(sourceIds: [String], keyword: String? = nil, timeoutMs: Int64? = nil, levels: [M2SourceCheckParamsLevelsItem]? = nil, responses: [M2SourceCheckInput]? = nil) {
        self.sourceIds = sourceIds
        self.keyword = keyword
        self.timeoutMs = timeoutMs
        self.levels = levels
        self.responses = responses
    }
}

/// Wire values of M2SourceCheckParamsLevelsItem.
public enum M2SourceCheckParamsLevelsItem: String, Codable, Sendable, CaseIterable {
    case l1 = "L1"
    case l2 = "L2"
    case l3 = "L3"
    case l4 = "L4"
    case l5 = "L5"
}

public struct M2SourceCheckInput: Codable, Sendable {
    public let sourceId: String
    public let searchResponse: String?
    public let detailResponse: String?
    public let tocResponse: String?
    public let contentResponse: String?
    public let book: [String: ReaderM1JSONValue]?
    public let bookId: String?
    public let chapterTitle: String?

    public init(sourceId: String, searchResponse: String? = nil, detailResponse: String? = nil, tocResponse: String? = nil, contentResponse: String? = nil, book: [String: ReaderM1JSONValue]? = nil, bookId: String? = nil, chapterTitle: String? = nil) {
        self.sourceId = sourceId
        self.searchResponse = searchResponse
        self.detailResponse = detailResponse
        self.tocResponse = tocResponse
        self.contentResponse = contentResponse
        self.book = book
        self.bookId = bookId
        self.chapterTitle = chapterTitle
    }
}

public struct M2SourceCheckResultData: Codable, Sendable {
    public let results: [M2SourceCheckResult]
    public let traceId: String?

    public init(results: [M2SourceCheckResult], traceId: String? = nil) {
        self.results = results
        self.traceId = traceId
    }
}

public struct M2SourceCheckResult: Codable, Sendable {
    public let sourceId: String
    public let available: Bool
    public let levelsPassed: [M2SourceCheckResultLevelsPassedItem]
    public let failureReason: String?
    public let durationMs: Int64
    public let report: M2SourceCheckReport?
    public let debugLogs: [M2DebugLogEntry]?

    public init(sourceId: String, available: Bool, levelsPassed: [M2SourceCheckResultLevelsPassedItem], failureReason: String? = nil, durationMs: Int64, report: M2SourceCheckReport? = nil, debugLogs: [M2DebugLogEntry]? = nil) {
        self.sourceId = sourceId
        self.available = available
        self.levelsPassed = levelsPassed
        self.failureReason = failureReason
        self.durationMs = durationMs
        self.report = report
        self.debugLogs = debugLogs
    }
}

/// Wire values of M2SourceCheckResultLevelsPassedItem.
public enum M2SourceCheckResultLevelsPassedItem: String, Codable, Sendable, CaseIterable {
    case l1 = "L1"
    case l2 = "L2"
    case l3 = "L3"
    case l4 = "L4"
    case l5 = "L5"
}

public struct M2DebugLogEntry: Codable, Sendable {
    public let state: Int64
    public let msg: String
    public let timestampMs: Int64
    public let step: String?
    public let rule: String?
    public let extractedCount: Int64?
    public let errorKind: String?

    public init(state: Int64, msg: String, timestampMs: Int64, step: String? = nil, rule: String? = nil, extractedCount: Int64? = nil, errorKind: String? = nil) {
        self.state = state
        self.msg = msg
        self.timestampMs = timestampMs
        self.step = step
        self.rule = rule
        self.extractedCount = extractedCount
        self.errorKind = errorKind
    }
}

public struct M2SourceCheckRunParams: Codable, Sendable {
    public let reportVersion: M2SourceCheckRunParamsReportVersion?
    public let mode: M2SourceCheckRunParamsMode?
    public let sourceIds: [String]
    public let keyword: String?
    public let keywordOverride: Bool?
    public let timeoutMs: Int64?
    public let levels: [M2SourceCheckRunParamsLevelsItem]?

    public init(reportVersion: M2SourceCheckRunParamsReportVersion? = nil, mode: M2SourceCheckRunParamsMode? = nil, sourceIds: [String], keyword: String? = nil, keywordOverride: Bool? = nil, timeoutMs: Int64? = nil, levels: [M2SourceCheckRunParamsLevelsItem]? = nil) {
        self.reportVersion = reportVersion
        self.mode = mode
        self.sourceIds = sourceIds
        self.keyword = keyword
        self.keywordOverride = keywordOverride
        self.timeoutMs = timeoutMs
        self.levels = levels
    }
}

public enum M2SourceCheckRunParamsReportVersion: Int64, Codable, Sendable, CaseIterable {
    case v1 = 1
    case v2 = 2
}

/// Wire values of M2SourceCheckRunParamsMode.
public enum M2SourceCheckRunParamsMode: String, Codable, Sendable, CaseIterable {
    case legacy = "legacy"
    case search = "search"
    case explore = "explore"
}

/// Wire values of M2SourceCheckRunParamsLevelsItem.
public enum M2SourceCheckRunParamsLevelsItem: String, Codable, Sendable, CaseIterable {
    case l1 = "L1"
    case l2 = "L2"
    case l3 = "L3"
    case l4 = "L4"
    case l5 = "L5"
}

public struct M2SourceCheckEphemeralRunParams: Codable, Sendable {
    public let reportVersion: Int64?
    public let sources: [ReaderM1JSONValue]
    public let mode: M2SourceCheckEphemeralRunParamsMode?
    public let keyword: String?
    public let keywordOverride: Bool?
    public let timeoutMs: Int64?
    public let levels: [M2SourceCheckRunParamsItem]?

    public init(reportVersion: Int64? = nil, sources: [ReaderM1JSONValue], mode: M2SourceCheckEphemeralRunParamsMode? = nil, keyword: String? = nil, keywordOverride: Bool? = nil, timeoutMs: Int64? = nil, levels: [M2SourceCheckRunParamsItem]? = nil) {
        self.reportVersion = reportVersion
        self.sources = sources
        self.mode = mode
        self.keyword = keyword
        self.keywordOverride = keywordOverride
        self.timeoutMs = timeoutMs
        self.levels = levels
    }
}

/// Wire values of M2SourceCheckEphemeralRunParamsMode.
public enum M2SourceCheckEphemeralRunParamsMode: String, Codable, Sendable, CaseIterable {
    case legacy = "legacy"
    case search = "search"
    case explore = "explore"
}

/// Wire values of M2SourceCheckRunParamsItem.
public enum M2SourceCheckRunParamsItem: String, Codable, Sendable, CaseIterable {
    case l1 = "L1"
    case l2 = "L2"
    case l3 = "L3"
    case l4 = "L4"
    case l5 = "L5"
}

public struct M2SourceCheckReportClearParams: Codable, Sendable {
    public let sourceIds: [String]

    public init(sourceIds: [String]) {
        self.sourceIds = sourceIds
    }
}

public struct M2SourceCheckReportClearData: Codable, Sendable {
    public let clearedCount: Int64
    public let sourceIds: [String]

    public init(clearedCount: Int64, sourceIds: [String]) {
        self.clearedCount = clearedCount
        self.sourceIds = sourceIds
    }
}

public struct M2SourceGroupCatalogParams: Codable, Sendable {
    public let reportVersion: M2SourceGroupCatalogParamsReportVersion

    public init(reportVersion: M2SourceGroupCatalogParamsReportVersion = .v1) {
        self.reportVersion = reportVersion
    }
}

public enum M2SourceGroupCatalogParamsReportVersion: Int64, Codable, Sendable, CaseIterable {
    case v1 = 1
}

public struct M2SourceGroupCatalogData: Codable, Sendable {
    public let version: M2SourceGroupCatalogDataVersion
    public let revision: Int64
    public let groups: [M2SourceGroupRecord]
    public let memberships: [M2SourceGroupMembership]

    public init(version: M2SourceGroupCatalogDataVersion = .v1, revision: Int64, groups: [M2SourceGroupRecord], memberships: [M2SourceGroupMembership]) {
        self.version = version
        self.revision = revision
        self.groups = groups
        self.memberships = memberships
    }
}

public enum M2SourceGroupCatalogDataVersion: Int64, Codable, Sendable, CaseIterable {
    case v1 = 1
}

public struct M2SourceGroupRecord: Codable, Sendable {
    public let groupId: String
    public let name: String

    public init(groupId: String, name: String) {
        self.groupId = groupId
        self.name = name
    }
}

public struct M2SourceGroupMembership: Codable, Sendable {
    public let sourceId: String
    public let groupId: String
    public let locallyAssigned: Bool

    public init(sourceId: String, groupId: String, locallyAssigned: Bool) {
        self.sourceId = sourceId
        self.groupId = groupId
        self.locallyAssigned = locallyAssigned
    }
}

public struct M2RuleSubUpdatePreviewParams: Codable, Sendable {
    public let subscriptionId: Int64
    public let remoteJson: String
    public let targetKind: M2RuleSubUpdatePreviewParamsTargetKind?
    public let expected: M2RuleSubUpdatePreviewExpected?

    public init(subscriptionId: Int64, remoteJson: String, targetKind: M2RuleSubUpdatePreviewParamsTargetKind? = nil, expected: M2RuleSubUpdatePreviewExpected? = nil) {
        self.subscriptionId = subscriptionId
        self.remoteJson = remoteJson
        self.targetKind = targetKind
        self.expected = expected
    }
}

/// Wire values of M2RuleSubUpdatePreviewParamsTargetKind.
public enum M2RuleSubUpdatePreviewParamsTargetKind: String, Codable, Sendable, CaseIterable {
    case bookSource = "bookSource"
    case replaceRule = "replaceRule"
    case rss = "rss"
}

public struct M2RuleSubUpdatePreviewExpected: Codable, Sendable {
    public let subscription: M2RuleSubPutParams
    public let rulesHead: M2ReadingOperationBinding?

    public init(subscription: M2RuleSubPutParams, rulesHead: M2ReadingOperationBinding? = nil) {
        self.subscription = subscription
        self.rulesHead = rulesHead
    }
}

public struct M2RuleSubPutParams: Codable, Sendable {
    public let id: Int64
    public let name: String?
    public let url: String?
    public let type: Int64?
    public let customOrder: Int64?
    public let autoUpdate: Bool?
    public let update: Int64?

    public init(id: Int64, name: String? = nil, url: String? = nil, type: Int64? = nil, customOrder: Int64? = nil, autoUpdate: Bool? = nil, update: Int64? = nil) {
        self.id = id
        self.name = name
        self.url = url
        self.type = type
        self.customOrder = customOrder
        self.autoUpdate = autoUpdate
        self.update = update
    }
}

public struct M2RuleSubUpdatePreviewData: Codable, Sendable {
    public let planId: String
    public let subscriptionId: Int64
    public let remoteDigest: String
    public let expiresAt: Int64
    public let changes: [M2RuleSubUpdateChange]

    public init(planId: String, subscriptionId: Int64, remoteDigest: String, expiresAt: Int64, changes: [M2RuleSubUpdateChange]) {
        self.planId = planId
        self.subscriptionId = subscriptionId
        self.remoteDigest = remoteDigest
        self.expiresAt = expiresAt
        self.changes = changes
    }
}

public struct M2RuleSubUpdateChange: Codable, Sendable {
    public let sourceId: String
    public let name: String
    public let kind: M2RuleSubUpdateChangeKind

    public init(sourceId: String, name: String, kind: M2RuleSubUpdateChangeKind) {
        self.sourceId = sourceId
        self.name = name
        self.kind = kind
    }
}

/// Wire values of M2RuleSubUpdateChangeKind.
public enum M2RuleSubUpdateChangeKind: String, Codable, Sendable, CaseIterable {
    case added = "added"
    case update = "update"
    case unchanged = "unchanged"
    case localOnly = "localOnly"
    case conflict = "conflict"
    case removedRemote = "removedRemote"
}

public struct M2BookDetailParams: Codable, Sendable {
    public let preparationRevision: Int64?
    public let sourceId: String
    public let book: M2BookDetailBookInput
    public let detailResponse: String?
    public let detailRequest: M2HostHttpRequest?
    public let source: [String: ReaderM1JSONValue]?
    public let bookUrl: String?

    public init(preparationRevision: Int64? = nil, sourceId: String, book: M2BookDetailBookInput, detailResponse: String? = nil, detailRequest: M2HostHttpRequest? = nil, source: [String: ReaderM1JSONValue]? = nil, bookUrl: String? = nil) {
        self.preparationRevision = preparationRevision
        self.sourceId = sourceId
        self.book = book
        self.detailResponse = detailResponse
        self.detailRequest = detailRequest
        self.source = source
        self.bookUrl = bookUrl
    }
}

public struct M2BookDetailBookInput: Codable, Sendable {
    public let bookId: String
    public let title: String?
    public let author: String?
    public let coverUrl: String?
    public let intro: String?
    public let kind: String?
    public let lastChapter: String?
    public let variables: [String: String]?

    public init(bookId: String, title: String? = nil, author: String? = nil, coverUrl: String? = nil, intro: String? = nil, kind: String? = nil, lastChapter: String? = nil, variables: [String: String]? = nil) {
        self.bookId = bookId
        self.title = title
        self.author = author
        self.coverUrl = coverUrl
        self.intro = intro
        self.kind = kind
        self.lastChapter = lastChapter
        self.variables = variables
    }
}

public struct M2BookDetailData: Codable, Sendable {
    public let sourceVersion: String?
    public let sourceId: String
    public let book: M2BookDetailBookData
    public let tocUrl: String?
    public let http: M2RemoteHttpDiagnosticsData?
    public let contentKind: M2BookDetailDataContentKind?
    public let variables: [String: String]?

    public init(sourceVersion: String? = nil, sourceId: String, book: M2BookDetailBookData, tocUrl: String? = nil, http: M2RemoteHttpDiagnosticsData? = nil, contentKind: M2BookDetailDataContentKind? = nil, variables: [String: String]? = nil) {
        self.sourceVersion = sourceVersion
        self.sourceId = sourceId
        self.book = book
        self.tocUrl = tocUrl
        self.http = http
        self.contentKind = contentKind
        self.variables = variables
    }
}

public struct M2BookDetailBookData: Codable, Sendable {
    public let bookId: String
    public let title: String
    public let author: String
    public let authorIdentity: M2BookAuthorIdentityData?
    public let coverUrl: String?
    public let intro: String?
    public let kind: String?
    public let lastChapter: String?

    public init(bookId: String, title: String, author: String, authorIdentity: M2BookAuthorIdentityData? = nil, coverUrl: String? = nil, intro: String? = nil, kind: String? = nil, lastChapter: String? = nil) {
        self.bookId = bookId
        self.title = title
        self.author = author
        self.authorIdentity = authorIdentity
        self.coverUrl = coverUrl
        self.intro = intro
        self.kind = kind
        self.lastChapter = lastChapter
    }
}

public struct M2BookAuthorIdentityData: Codable, Sendable {
    public let schemaVersion: M2BookAuthorIdentityDataSchemaVersion
    public let sourceVersion: String
    public let field: M2BookAuthorIdentityDataField
    public let raw: String
    public let label: String
    public let rule: M2BookAuthorIdentityDataRule

    public init(schemaVersion: M2BookAuthorIdentityDataSchemaVersion = .v1, sourceVersion: String, field: M2BookAuthorIdentityDataField, raw: String, label: String, rule: M2BookAuthorIdentityDataRule = .authorNicknameAtV1) {
        self.schemaVersion = schemaVersion
        self.sourceVersion = sourceVersion
        self.field = field
        self.raw = raw
        self.label = label
        self.rule = rule
    }
}

public enum M2BookAuthorIdentityDataSchemaVersion: Int64, Codable, Sendable, CaseIterable {
    case v1 = 1
}

/// Wire values of M2BookAuthorIdentityDataField.
public enum M2BookAuthorIdentityDataField: String, Codable, Sendable, CaseIterable {
    case search = "search"
    case detail = "detail"
}

/// Wire values of M2BookAuthorIdentityDataRule.
public enum M2BookAuthorIdentityDataRule: String, Codable, Sendable, CaseIterable {
    case authorNicknameAtV1 = "author-nickname-at-v1"
}

/// Wire values of M2BookDetailDataContentKind.
public enum M2BookDetailDataContentKind: String, Codable, Sendable, CaseIterable {
    case text = "text"
    case manga = "manga"
    case audio = "audio"
}

public struct M2ChapterContentParams: Codable, Sendable {
    public let directoryTargetProof: M2DirectoryTargetProof?
    public let preparationRevision: Int64?
    public let cacheOnly: Bool?
    public let forceRefresh: Bool?
    public let sourceId: String
    public let bookId: String
    public let chapterTitle: String?
    public let chapterIndex: Int64?
    public let chapterResponse: String?
    public let chapterRequest: M2HostHttpRequest?
    public let jsRule: String?
    public let source: [String: ReaderM1JSONValue]?
    public let chapterUrl: String?
    public let variables: [String: String]?
    public let upgradeCachedContent: Bool?
    public let positionContext: M2RemoteContentPositionContext?

    public init(directoryTargetProof: M2DirectoryTargetProof? = nil, preparationRevision: Int64? = nil, cacheOnly: Bool? = nil, forceRefresh: Bool? = nil, sourceId: String, bookId: String, chapterTitle: String? = nil, chapterIndex: Int64? = nil, chapterResponse: String? = nil, chapterRequest: M2HostHttpRequest? = nil, jsRule: String? = nil, source: [String: ReaderM1JSONValue]? = nil, chapterUrl: String? = nil, variables: [String: String]? = nil, upgradeCachedContent: Bool? = nil, positionContext: M2RemoteContentPositionContext? = nil) {
        self.directoryTargetProof = directoryTargetProof
        self.preparationRevision = preparationRevision
        self.cacheOnly = cacheOnly
        self.forceRefresh = forceRefresh
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterTitle = chapterTitle
        self.chapterIndex = chapterIndex
        self.chapterResponse = chapterResponse
        self.chapterRequest = chapterRequest
        self.jsRule = jsRule
        self.source = source
        self.chapterUrl = chapterUrl
        self.variables = variables
        self.upgradeCachedContent = upgradeCachedContent
        self.positionContext = positionContext
    }
}

public struct M2DirectoryTargetProof: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let catalogRevision: String
    public let structureRevision: String
    public let nodeId: String
    public let chapterIndex: Int64
    public let url: String

    public init(sourceId: String, bookId: String, catalogRevision: String, structureRevision: String, nodeId: String, chapterIndex: Int64, url: String) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.catalogRevision = catalogRevision
        self.structureRevision = structureRevision
        self.nodeId = nodeId
        self.chapterIndex = chapterIndex
        self.url = url
    }
}

public struct M2RemoteContentPositionContext: Codable, Sendable {
    public let bodyVersion: String
    public let processingVersion: String
    public let anchors: [M2RemoteContentPositionAnchor]

    public init(bodyVersion: String, processingVersion: String, anchors: [M2RemoteContentPositionAnchor]) {
        self.bodyVersion = bodyVersion
        self.processingVersion = processingVersion
        self.anchors = anchors
    }
}

public struct M2RemoteContentPositionAnchor: Codable, Sendable {
    public let id: String
    public let offset: Int64

    public init(id: String, offset: Int64) {
        self.id = id
        self.offset = offset
    }
}

public struct M2ChapterContentData: Codable, Sendable {
    public let bodyVersion: String?
    public let processingVersion: String?
    public let sourceId: String
    public let bookId: String
    public let chapterTitle: String
    public let content: ReaderM1JSONValue
    public let blocks: [M2ReadingDocumentBlockData]?
    public let contentFormatVersion: Int64?
    public let contentRefreshRequired: Bool?
    public let sourceCorrectionRequired: Bool?
    public let via: M2ChapterContentDataVia
    public let http: M2RemoteHttpDiagnosticsData?
    public let positionMigration: M2RemoteContentPositionMigrationData?

    public init(bodyVersion: String? = nil, processingVersion: String? = nil, sourceId: String, bookId: String, chapterTitle: String, content: ReaderM1JSONValue, blocks: [M2ReadingDocumentBlockData]? = nil, contentFormatVersion: Int64? = nil, contentRefreshRequired: Bool? = nil, sourceCorrectionRequired: Bool? = nil, via: M2ChapterContentDataVia, http: M2RemoteHttpDiagnosticsData? = nil, positionMigration: M2RemoteContentPositionMigrationData? = nil) {
        self.bodyVersion = bodyVersion
        self.processingVersion = processingVersion
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterTitle = chapterTitle
        self.content = content
        self.blocks = blocks
        self.contentFormatVersion = contentFormatVersion
        self.contentRefreshRequired = contentRefreshRequired
        self.sourceCorrectionRequired = sourceCorrectionRequired
        self.via = via
        self.http = http
        self.positionMigration = positionMigration
    }
}

public enum M2ReadingDocumentBlockData: Codable, Sendable {
    case text(M2ReadingDocumentBlockDataText)
    case image(M2ReadingDocumentBlockDataImage)

    private enum CodingKeys: String, CodingKey { case kind }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.kind) ? try fields.decode(String.self, forKey: .kind) : nil
        switch tag {
        case "text": self = .text(try M2ReadingDocumentBlockDataText(from: decoder))
        case "image": self = .image(try M2ReadingDocumentBlockDataImage(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .kind, in: fields, debugDescription: "Unknown M2ReadingDocumentBlockData tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .text(let value): try value.encode(to: encoder)
        case .image(let value): try value.encode(to: encoder)
        }
    }
}

public struct M2ReadingDocumentBlockDataText: Codable, Sendable {
    public let kind: M2ReadingDocumentBlockDataTextKind
    public let text: String
    public let startScalar: Int64
    public let endScalar: Int64

    public init(kind: M2ReadingDocumentBlockDataTextKind = .text, text: String, startScalar: Int64, endScalar: Int64) {
        self.kind = kind
        self.text = text
        self.startScalar = startScalar
        self.endScalar = endScalar
    }
}

public struct M2ReadingDocumentBlockDataImage: Codable, Sendable {
    public let kind: M2ReadingDocumentBlockDataImageKind
    public let source: String
    public let imageWidthBasisPoints: Int64?
    public let imageIntrinsicWidth: Int64?
    public let imageIntrinsicHeight: Int64?
    public let startScalar: Int64
    public let endScalar: Int64

    public init(kind: M2ReadingDocumentBlockDataImageKind = .image, source: String, imageWidthBasisPoints: Int64? = nil, imageIntrinsicWidth: Int64? = nil, imageIntrinsicHeight: Int64? = nil, startScalar: Int64, endScalar: Int64) {
        self.kind = kind
        self.source = source
        self.imageWidthBasisPoints = imageWidthBasisPoints
        self.imageIntrinsicWidth = imageIntrinsicWidth
        self.imageIntrinsicHeight = imageIntrinsicHeight
        self.startScalar = startScalar
        self.endScalar = endScalar
    }
}

/// Wire values of M2ReadingDocumentBlockDataTextKind.
public enum M2ReadingDocumentBlockDataTextKind: String, Codable, Sendable, CaseIterable {
    case text = "text"
}

/// Wire values of M2ReadingDocumentBlockDataImageKind.
public enum M2ReadingDocumentBlockDataImageKind: String, Codable, Sendable, CaseIterable {
    case image = "image"
}

/// Wire values of M2ChapterContentDataVia.
public enum M2ChapterContentDataVia: String, Codable, Sendable, CaseIterable {
    case rule = "rule"
    case js = "js"
    case cache = "cache"
}

public struct M2RemoteContentPositionMigrationData: Codable, Sendable {
    public let status: M2RemoteContentPositionMigrationDataStatus
    public let reason: String?
    public let previousBodyVersion: String
    public let bodyVersion: String
    public let previousProcessingVersion: String
    public let processingVersion: String
    public let anchors: [M2RemoteContentMappedAnchor]
    public let progress: M2ReadingProgressData?

    public init(status: M2RemoteContentPositionMigrationDataStatus, reason: String? = nil, previousBodyVersion: String, bodyVersion: String, previousProcessingVersion: String, processingVersion: String, anchors: [M2RemoteContentMappedAnchor], progress: M2ReadingProgressData? = nil) {
        self.status = status
        self.reason = reason
        self.previousBodyVersion = previousBodyVersion
        self.bodyVersion = bodyVersion
        self.previousProcessingVersion = previousProcessingVersion
        self.processingVersion = processingVersion
        self.anchors = anchors
        self.progress = progress
    }
}

/// Wire values of M2RemoteContentPositionMigrationDataStatus.
public enum M2RemoteContentPositionMigrationDataStatus: String, Codable, Sendable, CaseIterable {
    case committed = "committed"
    case unchanged = "unchanged"
    case preserved = "preserved"
}

public struct M2RemoteContentMappedAnchor: Codable, Sendable {
    public let id: String
    public let previousOffset: Int64
    public let offset: Int64

    public init(id: String, previousOffset: Int64, offset: Int64) {
        self.id = id
        self.previousOffset = previousOffset
        self.offset = offset
    }
}

public struct M2ReadingProgressData: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let chapterOffset: Int64
    public let chapterProgress: Double
    public let updatedAt: Int64
    public let deviceId: String?
    public let locationRevision: String?
    public let bodyVersion: String?
    public let processingVersion: String?

    public init(sourceId: String, bookId: String, chapterIndex: Int64, chapterOffset: Int64, chapterProgress: Double, updatedAt: Int64, deviceId: String? = nil, locationRevision: String? = nil, bodyVersion: String? = nil, processingVersion: String? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.chapterOffset = chapterOffset
        self.chapterProgress = chapterProgress
        self.updatedAt = updatedAt
        self.deviceId = deviceId
        self.locationRevision = locationRevision
        self.bodyVersion = bodyVersion
        self.processingVersion = processingVersion
    }
}

public struct M2ChangeBookSourceParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let keyword: String?
    public let sourceIds: [String]

    public init(sourceId: String, bookId: String, keyword: String? = nil, sourceIds: [String]) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.keyword = keyword
        self.sourceIds = sourceIds
    }
}

public struct M2ChangeBookSourceData: Codable, Sendable {
    public let candidates: [M2ChangeBookSourceCandidate]

    public init(candidates: [M2ChangeBookSourceCandidate]) {
        self.candidates = candidates
    }
}

public struct M2ChangeBookSourceCandidate: Codable, Sendable {
    public let sourceId: String
    public let bookUrl: String
    public let bookName: String
    public let author: String?
    public let authorIdentity: M2BookAuthorIdentityData?
    public let coverUrl: String?

    public init(sourceId: String, bookUrl: String, bookName: String, author: String? = nil, authorIdentity: M2BookAuthorIdentityData? = nil, coverUrl: String? = nil) {
        self.sourceId = sourceId
        self.bookUrl = bookUrl
        self.bookName = bookName
        self.author = author
        self.authorIdentity = authorIdentity
        self.coverUrl = coverUrl
    }
}

public struct M2SourceSwitchCommitParams: Codable, Sendable {
    public let operationId: String?
    public let sequence: Int64?
    public let from: M2SourceSwitchBookKey
    public let target: M2SourceSwitchTargetBookData
    public let newToc: [M2SourceSwitchChapterData]
    public let currentChapterTitle: String
    public let currentChapterIndex: Int64
    public let updatedAt: Int64

    public init(operationId: String? = nil, sequence: Int64? = nil, from: M2SourceSwitchBookKey, target: M2SourceSwitchTargetBookData, newToc: [M2SourceSwitchChapterData], currentChapterTitle: String, currentChapterIndex: Int64, updatedAt: Int64) {
        self.operationId = operationId
        self.sequence = sequence
        self.from = from
        self.target = target
        self.newToc = newToc
        self.currentChapterTitle = currentChapterTitle
        self.currentChapterIndex = currentChapterIndex
        self.updatedAt = updatedAt
    }
}

public struct M2SourceSwitchBookKey: Codable, Sendable {
    public let sourceId: String
    public let bookId: String

    public init(sourceId: String, bookId: String) {
        self.sourceId = sourceId
        self.bookId = bookId
    }
}

public struct M2SourceSwitchTargetBookData: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let title: String
    public let author: String?
    public let coverUrl: String?
    public let intro: String?
    public let kind: String?
    public let lastChapter: String?

    public init(sourceId: String, bookId: String, title: String, author: String? = nil, coverUrl: String? = nil, intro: String? = nil, kind: String? = nil, lastChapter: String? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.title = title
        self.author = author
        self.coverUrl = coverUrl
        self.intro = intro
        self.kind = kind
        self.lastChapter = lastChapter
    }
}

public struct M2SourceSwitchChapterData: Codable, Sendable {
    public let chapterId: String
    public let chapterTitle: String
    public let chapterUrl: String
    public let order: Int64

    public init(chapterId: String, chapterTitle: String, chapterUrl: String, order: Int64) {
        self.chapterId = chapterId
        self.chapterTitle = chapterTitle
        self.chapterUrl = chapterUrl
        self.order = order
    }
}

public struct M2SourceSwitchCommitData: Codable, Sendable {
    public let transactionId: String
    public let phase: M2SourceSwitchTransactionPhase
    public let book: M2BookshelfEntryData
    public let progress: M2ReadingProgressData?
    public let matchedChapter: M2SourceSwitchChapterData
    public let strategy: M2SourceSwitchCommitDataStrategy

    public init(transactionId: String, phase: M2SourceSwitchTransactionPhase, book: M2BookshelfEntryData, progress: M2ReadingProgressData? = nil, matchedChapter: M2SourceSwitchChapterData, strategy: M2SourceSwitchCommitDataStrategy) {
        self.transactionId = transactionId
        self.phase = phase
        self.book = book
        self.progress = progress
        self.matchedChapter = matchedChapter
        self.strategy = strategy
    }
}

/// Wire values of M2SourceSwitchTransactionPhase.
public enum M2SourceSwitchTransactionPhase: String, Codable, Sendable, CaseIterable {
    case pending = "pending"
    case finalized = "finalized"
    case rolledBack = "rolledBack"
}

public struct M2BookshelfEntryData: Codable, Sendable {
    public let readingPosition: M2BookshelfReadingPositionData?
    public let sourceName: String?
    public let sourceId: String
    public let bookId: String
    public let title: String
    public let author: String
    public let coverUrl: String?
    public let intro: String?
    public let kind: String?
    public let lastChapter: String?
    public let addedAt: Int64
    public let lastReadAt: Int64?
    public let group: String?
    public let sortIndex: Int64
    public let contentKind: M2BookshelfEntryDataContentKind?

    public init(readingPosition: M2BookshelfReadingPositionData? = nil, sourceName: String? = nil, sourceId: String, bookId: String, title: String, author: String, coverUrl: String? = nil, intro: String? = nil, kind: String? = nil, lastChapter: String? = nil, addedAt: Int64, lastReadAt: Int64? = nil, group: String? = nil, sortIndex: Int64, contentKind: M2BookshelfEntryDataContentKind? = nil) {
        self.readingPosition = readingPosition
        self.sourceName = sourceName
        self.sourceId = sourceId
        self.bookId = bookId
        self.title = title
        self.author = author
        self.coverUrl = coverUrl
        self.intro = intro
        self.kind = kind
        self.lastChapter = lastChapter
        self.addedAt = addedAt
        self.lastReadAt = lastReadAt
        self.group = group
        self.sortIndex = sortIndex
        self.contentKind = contentKind
    }
}

public struct M2BookshelfReadingPositionData: Codable, Sendable {
    public let chapterIndex: Int64
    public let chapterOffset: Int64
    public let updatedAt: Int64
    public let locationRevision: String?
    public let bodyVersion: String?
    public let processingVersion: String?

    public init(chapterIndex: Int64, chapterOffset: Int64, updatedAt: Int64, locationRevision: String? = nil, bodyVersion: String? = nil, processingVersion: String? = nil) {
        self.chapterIndex = chapterIndex
        self.chapterOffset = chapterOffset
        self.updatedAt = updatedAt
        self.locationRevision = locationRevision
        self.bodyVersion = bodyVersion
        self.processingVersion = processingVersion
    }
}

/// Wire values of M2BookshelfEntryDataContentKind.
public enum M2BookshelfEntryDataContentKind: String, Codable, Sendable, CaseIterable {
    case text = "text"
    case manga = "manga"
    case audio = "audio"
}

/// Wire values of M2SourceSwitchCommitDataStrategy.
public enum M2SourceSwitchCommitDataStrategy: String, Codable, Sendable, CaseIterable {
    case exactTitleMatch = "exactTitleMatch"
    case orderIndexMatch = "orderIndexMatch"
    case fuzzyTitleMatch = "fuzzyTitleMatch"
    case lastReadFallback = "lastReadFallback"
}

public struct M2SourceSwitchPendingListData: Codable, Sendable {
    public let pending: [M2PendingSourceSwitchData]

    public init(pending: [M2PendingSourceSwitchData]) {
        self.pending = pending
    }
}

public struct M2PendingSourceSwitchData: Codable, Sendable {
    public let transactionId: String
    public let phase: M2PendingSourceSwitchDataPhase
    public let createdAt: Int64
    public let from: M2SourceSwitchBookKey
    public let target: M2SourceSwitchBookKey

    public init(transactionId: String, phase: M2PendingSourceSwitchDataPhase = .pending, createdAt: Int64, from: M2SourceSwitchBookKey, target: M2SourceSwitchBookKey) {
        self.transactionId = transactionId
        self.phase = phase
        self.createdAt = createdAt
        self.from = from
        self.target = target
    }
}

/// Wire values of M2PendingSourceSwitchDataPhase.
public enum M2PendingSourceSwitchDataPhase: String, Codable, Sendable, CaseIterable {
    case pending = "pending"
}

public struct M2SourceSwitchTransactionQueryParams: Codable, Sendable {
    public let operationId: String
    public let expected: M2SourceSwitchCommitParams?
    public let expectedStage: M2SourceSwitchStageExpected?
    public let expectedCanonical: M2ReadingProgressUpdateParams?

    public init(operationId: String, expected: M2SourceSwitchCommitParams? = nil, expectedStage: M2SourceSwitchStageExpected? = nil, expectedCanonical: M2ReadingProgressUpdateParams? = nil) {
        self.operationId = operationId
        self.expected = expected
        self.expectedStage = expectedStage
        self.expectedCanonical = expectedCanonical
    }
}

public struct M2SourceSwitchStageExpected: Codable, Sendable {
    public let method: M2SourceSwitchStageExpectedMethod
    public let params: M2SourceSwitchTransactionParams

    public init(method: M2SourceSwitchStageExpectedMethod, params: M2SourceSwitchTransactionParams) {
        self.method = method
        self.params = params
    }
}

/// Wire values of M2SourceSwitchStageExpectedMethod.
public enum M2SourceSwitchStageExpectedMethod: String, Codable, Sendable, CaseIterable {
    case sourceSwitchFinalize = "source.switch.finalize"
    case sourceSwitchRollback = "source.switch.rollback"
}

public struct M2SourceSwitchTransactionParams: Codable, Sendable {
    public let transactionId: String
    public let operationId: String?
    public let sequence: Int64?

    public init(transactionId: String, operationId: String? = nil, sequence: Int64? = nil) {
        self.transactionId = transactionId
        self.operationId = operationId
        self.sequence = sequence
    }
}

public enum M2ReadingProgressUpdateParams: Codable, Sendable {
    case text(M2TextReadingProgressUpdateParams)
    case manga(M2MangaProgressUpdateParams)

    private enum CodingKeys: String, CodingKey { case kind }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.kind) ? try fields.decode(String.self, forKey: .kind) : nil
        switch tag {
        case nil: self = .text(try M2TextReadingProgressUpdateParams(from: decoder))
        case "manga": self = .manga(try M2MangaProgressUpdateParams(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .kind, in: fields, debugDescription: "Unknown M2ReadingProgressUpdateParams tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .text(let value): try value.encode(to: encoder)
        case .manga(let value): try value.encode(to: encoder)
        }
    }
}

public struct M2TextReadingProgressUpdateParams: Codable, Sendable {
    public let directoryTargetProof: M2DirectoryTargetProof?
    public let expectedProgressRevision: String?
    public let bookId: String
    public let sourceId: String?
    public let deviceId: String?
    public let updatedAt: Int64?
    public let chapterIndex: Int64?
    public let chapterOffset: Int64?
    public let chapterProgress: Double?
    public let anchor: M2ReaderLocationAnchorData?
    public let layout: M2ReaderLocationLayoutData?
    public let chapterTitle: String?
    public let locationRevision: String?
    public let transactionId: String?
    public let operationId: String?
    public let expectedBodyVersion: String?
    public let expectedProcessingVersion: String?

    public init(directoryTargetProof: M2DirectoryTargetProof? = nil, expectedProgressRevision: String? = nil, bookId: String, sourceId: String? = nil, deviceId: String? = nil, updatedAt: Int64? = nil, chapterIndex: Int64? = nil, chapterOffset: Int64? = nil, chapterProgress: Double? = nil, anchor: M2ReaderLocationAnchorData? = nil, layout: M2ReaderLocationLayoutData? = nil, chapterTitle: String? = nil, locationRevision: String? = nil, transactionId: String? = nil, operationId: String? = nil, expectedBodyVersion: String? = nil, expectedProcessingVersion: String? = nil) {
        self.directoryTargetProof = directoryTargetProof
        self.expectedProgressRevision = expectedProgressRevision
        self.bookId = bookId
        self.sourceId = sourceId
        self.deviceId = deviceId
        self.updatedAt = updatedAt
        self.chapterIndex = chapterIndex
        self.chapterOffset = chapterOffset
        self.chapterProgress = chapterProgress
        self.anchor = anchor
        self.layout = layout
        self.chapterTitle = chapterTitle
        self.locationRevision = locationRevision
        self.transactionId = transactionId
        self.operationId = operationId
        self.expectedBodyVersion = expectedBodyVersion
        self.expectedProcessingVersion = expectedProcessingVersion
    }
}

public struct M2MangaProgressUpdateParams: Codable, Sendable {
    public let kind: M2MangaProgressUpdateParamsKind
    public let location: M2MangaLocation
    public let expectedEpoch: Int64
    public let expectedRevision: Int64

    public init(kind: M2MangaProgressUpdateParamsKind = .manga, location: M2MangaLocation, expectedEpoch: Int64, expectedRevision: Int64) {
        self.kind = kind
        self.location = location
        self.expectedEpoch = expectedEpoch
        self.expectedRevision = expectedRevision
    }
}

public struct M2ReaderLocationAnchorData: Codable, Sendable {
    public let chapterOffset: Int64
    public let chapterProgress: Double

    public init(chapterOffset: Int64, chapterProgress: Double) {
        self.chapterOffset = chapterOffset
        self.chapterProgress = chapterProgress
    }
}

public struct M2ReaderLocationLayoutData: Codable, Sendable {
    public let viewportWidth: Int64
    public let viewportHeight: Int64
    public let fontScale: Double
    public let lineHeight: Double?
    public let pageIndex: Int64?
    public let pageCount: Int64?

    public init(viewportWidth: Int64, viewportHeight: Int64, fontScale: Double, lineHeight: Double? = nil, pageIndex: Int64? = nil, pageCount: Int64? = nil) {
        self.viewportWidth = viewportWidth
        self.viewportHeight = viewportHeight
        self.fontScale = fontScale
        self.lineHeight = lineHeight
        self.pageIndex = pageIndex
        self.pageCount = pageCount
    }
}

/// Wire values of M2MangaProgressUpdateParamsKind.
public enum M2MangaProgressUpdateParamsKind: String, Codable, Sendable, CaseIterable {
    case manga = "manga"
}

public struct M2MangaLocation: Codable, Sendable {
    public let kind: M2MangaLocationKind
    public let chapter: M2MangaChapterIdentity
    public let manifestVersion: String
    public let pageId: String
    public let pageOrdinalFallback: Int64
    public let x: Double
    public let y: Double
    public let progressRevision: Int64

    public init(kind: M2MangaLocationKind = .manga, chapter: M2MangaChapterIdentity, manifestVersion: String, pageId: String, pageOrdinalFallback: Int64, x: Double, y: Double, progressRevision: Int64) {
        self.kind = kind
        self.chapter = chapter
        self.manifestVersion = manifestVersion
        self.pageId = pageId
        self.pageOrdinalFallback = pageOrdinalFallback
        self.x = x
        self.y = y
        self.progressRevision = progressRevision
    }
}

/// Wire values of M2MangaLocationKind.
public enum M2MangaLocationKind: String, Codable, Sendable, CaseIterable {
    case manga = "manga"
}

public struct M2SourceSwitchTransactionQueryData: Codable, Sendable {
    public let head: M2SourceSwitchHeadData?
    public let transaction: M2SourceSwitchTransactionReceiptData?

    public init(head: M2SourceSwitchHeadData?, transaction: M2SourceSwitchTransactionReceiptData?) {
        self.head = head
        self.transaction = transaction
    }

    private enum CodingKeys: String, CodingKey {
        case head = "head"
        case transaction = "transaction"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        head = try fields.decode(M2SourceSwitchHeadData?.self, forKey: .head)
        transaction = try fields.decode(M2SourceSwitchTransactionReceiptData?.self, forKey: .transaction)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(head, forKey: .head)
        try fields.encode(transaction, forKey: .transaction)
    }
}

public struct M2SourceSwitchHeadData: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64

    public init(operationId: String, sequence: Int64) {
        self.operationId = operationId
        self.sequence = sequence
    }
}

public struct M2SourceSwitchTransactionReceiptData: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64
    public let payloadFingerprint: String
    public let from: M2SourceSwitchBookKey
    public let target: M2SourceSwitchBookKey
    public let phase: M2SourceSwitchTransactionPhase
    public let commit: M2SourceSwitchCommitData
    public let restoredBook: M2BookshelfEntryData?
    public let restoredProgress: M2ReadingProgressData?
    public let originalCommit: M2SourceSwitchCommitData?
    public let stage: M2SourceSwitchStageReceiptData?
    public let canonicalProgress: M2ReadingProgressUpdateData?

    public init(operationId: String, sequence: Int64, payloadFingerprint: String, from: M2SourceSwitchBookKey, target: M2SourceSwitchBookKey, phase: M2SourceSwitchTransactionPhase, commit: M2SourceSwitchCommitData, restoredBook: M2BookshelfEntryData? = nil, restoredProgress: M2ReadingProgressData? = nil, originalCommit: M2SourceSwitchCommitData? = nil, stage: M2SourceSwitchStageReceiptData? = nil, canonicalProgress: M2ReadingProgressUpdateData? = nil) {
        self.operationId = operationId
        self.sequence = sequence
        self.payloadFingerprint = payloadFingerprint
        self.from = from
        self.target = target
        self.phase = phase
        self.commit = commit
        self.restoredBook = restoredBook
        self.restoredProgress = restoredProgress
        self.originalCommit = originalCommit
        self.stage = stage
        self.canonicalProgress = canonicalProgress
    }
}

public struct M2SourceSwitchStageReceiptData: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64
    public let method: M2SourceSwitchStageReceiptDataMethod
    public let payloadFingerprint: String
    public let result: M2SourceSwitchStageReceiptDataResult?
    public let error: ReaderCoreError?

    public init(operationId: String, sequence: Int64, method: M2SourceSwitchStageReceiptDataMethod, payloadFingerprint: String, result: M2SourceSwitchStageReceiptDataResult? = nil, error: ReaderCoreError? = nil) {
        self.operationId = operationId
        self.sequence = sequence
        self.method = method
        self.payloadFingerprint = payloadFingerprint
        self.result = result
        self.error = error
    }
}

/// Wire values of M2SourceSwitchStageReceiptDataMethod.
public enum M2SourceSwitchStageReceiptDataMethod: String, Codable, Sendable, CaseIterable {
    case sourceSwitchFinalize = "source.switch.finalize"
    case sourceSwitchRollback = "source.switch.rollback"
}

public enum M2SourceSwitchStageReceiptDataResult: Codable, Sendable {
    case finalized(M2SourceSwitchFinalizeData)
    case rolledBack(M2SourceSwitchRollbackData)

    private enum CodingKeys: String, CodingKey { case phase }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.phase) ? try fields.decode(String.self, forKey: .phase) : nil
        switch tag {
        case "finalized": self = .finalized(try M2SourceSwitchFinalizeData(from: decoder))
        case "rolledBack": self = .rolledBack(try M2SourceSwitchRollbackData(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .phase, in: fields, debugDescription: "Unknown M2SourceSwitchStageReceiptDataResult tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .finalized(let value): try value.encode(to: encoder)
        case .rolledBack(let value): try value.encode(to: encoder)
        }
    }
}

public struct M2SourceSwitchFinalizeData: Codable, Sendable {
    public let transactionId: String
    public let phase: M2SourceSwitchFinalizeDataPhase
    public let changed: Bool

    public init(transactionId: String, phase: M2SourceSwitchFinalizeDataPhase = .finalized, changed: Bool) {
        self.transactionId = transactionId
        self.phase = phase
        self.changed = changed
    }
}

public struct M2SourceSwitchRollbackData: Codable, Sendable {
    public let transactionId: String
    public let phase: M2SourceSwitchRollbackDataPhase
    public let changed: Bool
    public let restoredBook: M2BookshelfEntryData
    public let restoredProgress: M2ReadingProgressData?
    public let reinstatedTargetBook: M2BookshelfEntryData?
    public let reinstatedTargetProgress: M2ReadingProgressData?

    public init(transactionId: String, phase: M2SourceSwitchRollbackDataPhase = .rolledBack, changed: Bool, restoredBook: M2BookshelfEntryData, restoredProgress: M2ReadingProgressData? = nil, reinstatedTargetBook: M2BookshelfEntryData? = nil, reinstatedTargetProgress: M2ReadingProgressData? = nil) {
        self.transactionId = transactionId
        self.phase = phase
        self.changed = changed
        self.restoredBook = restoredBook
        self.restoredProgress = restoredProgress
        self.reinstatedTargetBook = reinstatedTargetBook
        self.reinstatedTargetProgress = reinstatedTargetProgress
    }
}

/// Wire values of M2SourceSwitchFinalizeDataPhase.
public enum M2SourceSwitchFinalizeDataPhase: String, Codable, Sendable, CaseIterable {
    case finalized = "finalized"
}

/// Wire values of M2SourceSwitchRollbackDataPhase.
public enum M2SourceSwitchRollbackDataPhase: String, Codable, Sendable, CaseIterable {
    case rolledBack = "rolledBack"
}

public struct M2ReadingProgressUpdateData: Codable, Sendable {
    public let progressRevision: String?
    public let bookId: String
    public let sourceId: String
    public let deviceId: String?
    public let updatedAt: Int64
    public let chapterIndex: Int64
    public let chapterOffset: Int64
    public let chapterProgress: Double
    public let stored: Bool
    public let locationRevision: String?
    public let transactionId: String?
    public let sourceSwitchFinalized: Bool?
    public let operationId: String?
    public let operationReplayed: Bool?
    public let bodyVersion: String?
    public let processingVersion: String?

    public init(progressRevision: String? = nil, bookId: String, sourceId: String, deviceId: String? = nil, updatedAt: Int64, chapterIndex: Int64, chapterOffset: Int64, chapterProgress: Double, stored: Bool, locationRevision: String? = nil, transactionId: String? = nil, sourceSwitchFinalized: Bool? = nil, operationId: String? = nil, operationReplayed: Bool? = nil, bodyVersion: String? = nil, processingVersion: String? = nil) {
        self.progressRevision = progressRevision
        self.bookId = bookId
        self.sourceId = sourceId
        self.deviceId = deviceId
        self.updatedAt = updatedAt
        self.chapterIndex = chapterIndex
        self.chapterOffset = chapterOffset
        self.chapterProgress = chapterProgress
        self.stored = stored
        self.locationRevision = locationRevision
        self.transactionId = transactionId
        self.sourceSwitchFinalized = sourceSwitchFinalized
        self.operationId = operationId
        self.operationReplayed = operationReplayed
        self.bodyVersion = bodyVersion
        self.processingVersion = processingVersion
    }
}

public struct M2SourceSwitchRecoverData: Codable, Sendable {
    public let recovered: [M2SourceSwitchRollbackData]

    public init(recovered: [M2SourceSwitchRollbackData]) {
        self.recovered = recovered
    }
}

public struct M2CacheBookStatusParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let includeGlobalStats: Bool?
    public let includeChapterStates: Bool?

    public init(sourceId: String, bookId: String, includeGlobalStats: Bool? = nil, includeChapterStates: Bool? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.includeGlobalStats = includeGlobalStats
        self.includeChapterStates = includeChapterStates
    }
}

public struct M2CacheBookStatusData: Codable, Sendable {
    public let sourceVersion: String?
    public let catalogAt: Int64?
    public let catalogVersion: String?
    public let contextVersion: String?
    public let continuationVariables: [String: String]?
    public let sourceId: String
    public let bookId: String
    public let tocAvailable: Bool
    public let chapterStatesIncluded: Bool?
    public let chapterCount: Int64
    public let chapters: [M2CacheChapterStatusData]
    public let cachedCount: Int64
    public let queuedCount: Int64
    public let inProgressCount: Int64
    public let completedCount: Int64
    public let failedCount: Int64
    public let cancelledCount: Int64
    public let missingCount: Int64
    public let globalStats: M2CacheGlobalStatsData
    public let readableChapterCount: Int64?

    public init(sourceVersion: String? = nil, catalogAt: Int64? = nil, catalogVersion: String? = nil, contextVersion: String? = nil, continuationVariables: [String: String]? = nil, sourceId: String, bookId: String, tocAvailable: Bool, chapterStatesIncluded: Bool? = nil, chapterCount: Int64, chapters: [M2CacheChapterStatusData], cachedCount: Int64, queuedCount: Int64, inProgressCount: Int64, completedCount: Int64, failedCount: Int64, cancelledCount: Int64, missingCount: Int64, globalStats: M2CacheGlobalStatsData, readableChapterCount: Int64? = nil) {
        self.sourceVersion = sourceVersion
        self.catalogAt = catalogAt
        self.catalogVersion = catalogVersion
        self.contextVersion = contextVersion
        self.continuationVariables = continuationVariables
        self.sourceId = sourceId
        self.bookId = bookId
        self.tocAvailable = tocAvailable
        self.chapterStatesIncluded = chapterStatesIncluded
        self.chapterCount = chapterCount
        self.chapters = chapters
        self.cachedCount = cachedCount
        self.queuedCount = queuedCount
        self.inProgressCount = inProgressCount
        self.completedCount = completedCount
        self.failedCount = failedCount
        self.cancelledCount = cancelledCount
        self.missingCount = missingCount
        self.globalStats = globalStats
        self.readableChapterCount = readableChapterCount
    }
}

public struct M2CacheChapterStatusData: Codable, Sendable {
    public let level: Int64?
    public let displayTitle: String?
    public let contextTitle: String?
    public let isVip: Bool?
    public let isPay: Bool?
    public let chapterIndex: Int64
    public let title: String
    public let url: String
    public let state: M2CacheChapterState
    public let cachedBytes: Int64
    public let attempts: Int64
    public let maxAttempts: Int64
    public let lastError: String?
    public let navigable: Bool?
    public let proofState: M2CacheChapterStatusDataProofState?
    public let resumeOnly: Bool?
    public let mangaManifestVersion: String?

    public init(level: Int64? = nil, displayTitle: String? = nil, contextTitle: String? = nil, isVip: Bool? = nil, isPay: Bool? = nil, chapterIndex: Int64, title: String, url: String, state: M2CacheChapterState, cachedBytes: Int64, attempts: Int64, maxAttempts: Int64, lastError: String? = nil, navigable: Bool? = nil, proofState: M2CacheChapterStatusDataProofState? = nil, resumeOnly: Bool? = nil, mangaManifestVersion: String? = nil) {
        self.level = level
        self.displayTitle = displayTitle
        self.contextTitle = contextTitle
        self.isVip = isVip
        self.isPay = isPay
        self.chapterIndex = chapterIndex
        self.title = title
        self.url = url
        self.state = state
        self.cachedBytes = cachedBytes
        self.attempts = attempts
        self.maxAttempts = maxAttempts
        self.lastError = lastError
        self.navigable = navigable
        self.proofState = proofState
        self.resumeOnly = resumeOnly
        self.mangaManifestVersion = mangaManifestVersion
    }
}

/// Wire values of M2CacheChapterStatusDataProofState.
public enum M2CacheChapterStatusDataProofState: String, Codable, Sendable, CaseIterable {
    case verified = "verified"
    case legacyUnknown = "legacyUnknown"
    case invalid = "invalid"
}

public struct M2CacheGlobalStatsData: Codable, Sendable {
    public let entryCount: Int64
    public let totalContentBytes: Int64
    public let oldestCachedAt: Int64?
    public let newestCachedAt: Int64?
    public let queueEntryCount: Int64
    public let queuedCount: Int64
    public let inProgressCount: Int64
    public let completedCount: Int64
    public let failedCount: Int64
    public let cancelledCount: Int64

    public init(entryCount: Int64, totalContentBytes: Int64, oldestCachedAt: Int64? = nil, newestCachedAt: Int64? = nil, queueEntryCount: Int64, queuedCount: Int64, inProgressCount: Int64, completedCount: Int64, failedCount: Int64, cancelledCount: Int64) {
        self.entryCount = entryCount
        self.totalContentBytes = totalContentBytes
        self.oldestCachedAt = oldestCachedAt
        self.newestCachedAt = newestCachedAt
        self.queueEntryCount = queueEntryCount
        self.queuedCount = queuedCount
        self.inProgressCount = inProgressCount
        self.completedCount = completedCount
        self.failedCount = failedCount
        self.cancelledCount = cancelledCount
    }
}

public struct M2CacheDownloadTaskParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let now: Int64?
    public let operationId: String?
    public let sequence: Int64?

    public init(sourceId: String, bookId: String, chapterIndex: Int64, now: Int64? = nil, operationId: String? = nil, sequence: Int64? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.now = now
        self.operationId = operationId
        self.sequence = sequence
    }
}

public struct M2CacheChapterMaterializationReportParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let token: String
    public let outcome: M2CacheChapterMaterializationReportParamsOutcome
    public let errorCode: String?
    public let reportedAt: Int64?
    public let manga: M2MangaOfflineReceipt?
    public let operationId: String?
    public let sequence: Int64?

    public init(sourceId: String, bookId: String, chapterIndex: Int64, token: String, outcome: M2CacheChapterMaterializationReportParamsOutcome, errorCode: String? = nil, reportedAt: Int64? = nil, manga: M2MangaOfflineReceipt? = nil, operationId: String? = nil, sequence: Int64? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.token = token
        self.outcome = outcome
        self.errorCode = errorCode
        self.reportedAt = reportedAt
        self.manga = manga
        self.operationId = operationId
        self.sequence = sequence
    }
}

/// Wire values of M2CacheChapterMaterializationReportParamsOutcome.
public enum M2CacheChapterMaterializationReportParamsOutcome: String, Codable, Sendable, CaseIterable {
    case completed = "completed"
    case failed = "failed"
}

public struct M2CacheStorageParams: Codable, Sendable {
    public let retainCompletedQueue: Bool?
    public let retainedChapters: [M2CacheStorageChapter]?
    public let protectedChapters: [M2CacheStorageChapter]?
    public let reason: M2CacheStorageParamsReason?
    public let nowSeconds: Int64?
    public let ttlSeconds: Int64?
    public let capacityBytes: Int64?
    public let hostImageChapters: [M2CacheStorageImageChapter]?
    public let completedQueueAfter: M2CacheStorageChapter?
    public let contentScope: M2CacheStorageParamsContentScope?
    public let operationId: String?
    public let sequence: Int64?

    public init(retainCompletedQueue: Bool? = nil, retainedChapters: [M2CacheStorageChapter]? = nil, protectedChapters: [M2CacheStorageChapter]? = nil, reason: M2CacheStorageParamsReason? = nil, nowSeconds: Int64? = nil, ttlSeconds: Int64? = nil, capacityBytes: Int64? = nil, hostImageChapters: [M2CacheStorageImageChapter]? = nil, completedQueueAfter: M2CacheStorageChapter? = nil, contentScope: M2CacheStorageParamsContentScope? = nil, operationId: String? = nil, sequence: Int64? = nil) {
        self.retainCompletedQueue = retainCompletedQueue
        self.retainedChapters = retainedChapters
        self.protectedChapters = protectedChapters
        self.reason = reason
        self.nowSeconds = nowSeconds
        self.ttlSeconds = ttlSeconds
        self.capacityBytes = capacityBytes
        self.hostImageChapters = hostImageChapters
        self.completedQueueAfter = completedQueueAfter
        self.contentScope = contentScope
        self.operationId = operationId
        self.sequence = sequence
    }
}

public struct M2CacheStorageChapter: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64

    public init(sourceId: String, bookId: String, chapterIndex: Int64) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
    }
}

/// Wire values of M2CacheStorageParamsReason.
public enum M2CacheStorageParamsReason: String, Codable, Sendable, CaseIterable {
    case clear = "clear"
    case expiry = "expiry"
    case capacity = "capacity"
}

public struct M2CacheStorageImageChapter: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let contentBytes: Int64
    public let cachedAtSeconds: Int64?
    public let fileTokens: [String]?

    public init(sourceId: String, bookId: String, chapterIndex: Int64, contentBytes: Int64, cachedAtSeconds: Int64? = nil, fileTokens: [String]? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.contentBytes = contentBytes
        self.cachedAtSeconds = cachedAtSeconds
        self.fileTokens = fileTokens
    }
}
