// GENERATED FILE — DO NOT EDIT.
// Generator: scripts/generate-protocol-bindings.mjs
// Inputs and SHA-256 fingerprints:
//   protocol/reader-command.schema.json  17f5aa36744c079ded5d999c84218908e4bc1a67c222f326c369dd645cac74fb
//   protocol/reader-event.schema.json  3d32f95f2835f8fc1a45a68541284abf2a055ab7724765ec4bca3084a85af89e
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
//   protocol/reader-m4-bindings.schema.json  04efa843744517f9f71d53804deb0a7ed908f3ac1f70fa4f0190875ce5c2066d
// Module: ReaderCoreClient / Generated. Types are Codable + Sendable so a
// host can hand them between its own queues without shared mutable state.

import Foundation

public enum ReaderM1 {
    public static let coreInfo = ReaderRPC<EmptyParams, CoreInfoData>(method: .coreInfo)
    public static let runtimeStatus = ReaderRPC<RuntimeStatusParams, RuntimeStatusData>(method: .runtimeStatus)
    public static let runtimeSetHostCapabilities = ReaderRPC<RuntimeSetHostCapabilitiesParams, RuntimeSetHostCapabilitiesData>(method: .runtimeSetHostCapabilities)
    public static let runtimeHostSmoke = ReaderRPC<M1HostSmokeParams, M1HostEchoData>(method: .runtimeHostSmoke)
    public static let hostComplete = ReaderRPC<M1HostCompleteParams, EmptyParams>(method: .hostComplete)
    public static let hostError = ReaderRPC<HostErrorParams, EmptyParams>(method: .hostError)
    public static let importParse = ReaderRPC<ImportLocalBookParseParams, ImportLocalBookParseData>(method: .importParse)
    public static let importPersist = ReaderRPC<ImportLocalBookPersistParams, ImportLocalBookPersistData>(method: .importPersist)
    public static let importRollback = ReaderRPC<ImportLocalBookRollbackParams, ImportLocalBookRollbackData>(method: .importRollback)
    public static let importFinalize = ReaderRPC<ImportLocalBookFinalizeParams, ImportLocalBookFinalizeData>(method: .importFinalize)
    public static let importTransactionQuery = ReaderRPC<ImportTransactionQueryParams, ImportTransactionQueryData>(method: .importTransactionQuery)
    public static let bookshelfAdd = ReaderRPC<BookshelfAddParams, BookshelfAddData>(method: .bookshelfAdd)
    public static let bookshelfList = ReaderRPC<BookshelfListParams, BookshelfListData>(method: .bookshelfList)
    public static let bookshelfGet = ReaderRPC<BookshelfGetParams, BookshelfGetData>(method: .bookshelfGet)
    public static let bookshelfBookUpdate = ReaderRPC<BookshelfBookUpdateParams, BookshelfBookUpdateData>(method: .bookshelfBookUpdate)
    public static let localBookToc = ReaderRPC<LocalBookTocParams, LocalBookTocData>(method: .localBookToc)
    public static let localBookChapterContent = ReaderRPC<LocalBookChapterContentParams, LocalBookChapterContentData>(method: .localBookChapterContent)
    public static let localBookChapterPresentationV1 = ReaderRPC<LocalBookChapterPresentationParams, LocalBookChapterPresentationData>(method: .localBookChapterPresentationV1)
    public static let localBookPresentationKindV1 = ReaderRPC<LocalBookTocParams, LocalBookPresentationKindData>(method: .localBookPresentationKindV1)
    public static let readingProgressGet = ReaderRPC<TextReadingProgressGetParams, ReadingProgressGetData>(method: .readingProgressGet)
    public static let readingProgressUpdate = ReaderRPC<TextReadingProgressUpdateParams, ReadingProgressUpdateData>(method: .readingProgressUpdate)
    public static let readingProgressOperationQuery = ReaderRPC<ReadingProgressOperationQueryParams, ReadingProgressOperationQueryData>(method: .readingProgressOperationQuery)
    public static let bookmarkCreate = ReaderRPC<BookmarkCreateParams, BookmarkCreateData>(method: .bookmarkCreate)
    public static let bookmarkList = ReaderRPC<BookmarkListParams, BookmarkListData>(method: .bookmarkList)
    public static let bookmarkUpdate = ReaderRPC<BookmarkUpdateParams, BookmarkUpdateData>(method: .bookmarkUpdate)
    public static let bookmarkDelete = ReaderRPC<BookmarkDeleteParams, BookmarkDeleteData>(method: .bookmarkDelete)
    public static let bookmarkOperationQuery = ReaderRPC<BookmarkOperationQueryParams, BookmarkOperationQueryData>(method: .bookmarkOperationQuery)
    public static let runtimeHostSmokeTimeNow = ReaderRPC<M1TimeNowSmokeParams, HostTimeNowResponse>(method: .runtimeHostSmoke)
    public static let runtimeHostSmokeCookieGet = ReaderRPC<M1CookieGetSmokeParams, HostCookieGetResponse>(method: .runtimeHostSmoke)
    public static let hostCompleteTimeNow = ReaderRPC<M1HostTimeCompleteParams, EmptyParams>(method: .hostComplete)
    public static let bookshelfRemove = ReaderRPC<BookshelfRemoveParams, BookshelfRemoveData>(method: .bookshelfRemove)
    public static let bookshelfRemoveBatch = ReaderRPC<BookshelfRemoveBatchParams, BookshelfRemoveBatchData>(method: .bookshelfRemoveBatch)
    public static let bookmarkOperationSettle = ReaderRPC<ReadingOperationBinding, BookmarkOperationReceipt>(method: .bookmarkOperationSettle)
    public static let readingProgressGetManga = ReaderRPC<MangaProgressGetParams, MangaProgressState>(method: .readingProgressGet)
    public static let readingProgressUpdateManga = ReaderRPC<MangaProgressUpdateParams, MangaProgressState>(method: .readingProgressUpdate)
}

public struct EmptyParams: Codable, Sendable {
    public init() {
    }
}

public struct CoreInfoData: Codable, Sendable {
    public let abiVersion: Int64
    public let protocolVersion: Int64
    public let buildVersion: String
    public let buildIdentity: CoreBuildIdentity
    public let capabilities: [String]
    public let sqliteUserVersion: Int64?
    public let storageFormat: CoreStorageFormatInfo?

    public init(abiVersion: Int64, protocolVersion: Int64, buildVersion: String, buildIdentity: CoreBuildIdentity, capabilities: [String], sqliteUserVersion: Int64? = nil, storageFormat: CoreStorageFormatInfo? = nil) {
        self.abiVersion = abiVersion
        self.protocolVersion = protocolVersion
        self.buildVersion = buildVersion
        self.buildIdentity = buildIdentity
        self.capabilities = capabilities
        self.sqliteUserVersion = sqliteUserVersion
        self.storageFormat = storageFormat
    }
}

public struct CoreBuildIdentity: Codable, Sendable {
    public let schemaVersion: Int64
    public let buildId: String
    public let gitCommit: String
    public let gitDirty: Bool
    public let cargoLockSha256: String
    public let protocolSha256: String
    public let rustProfile: String
    public let storageCompatibility: CoreBuildIdentityStorageCompatibility?

    public init(schemaVersion: Int64, buildId: String, gitCommit: String, gitDirty: Bool, cargoLockSha256: String, protocolSha256: String, rustProfile: String, storageCompatibility: CoreBuildIdentityStorageCompatibility? = nil) {
        self.schemaVersion = schemaVersion
        self.buildId = buildId
        self.gitCommit = gitCommit
        self.gitDirty = gitDirty
        self.cargoLockSha256 = cargoLockSha256
        self.protocolSha256 = protocolSha256
        self.rustProfile = rustProfile
        self.storageCompatibility = storageCompatibility
    }
}

public struct CoreBuildIdentityStorageCompatibility: Codable, Sendable {
    public let sqliteMaxUserVersion: Int64
    public let sqliteStorageSourceSha256: String

    public init(sqliteMaxUserVersion: Int64, sqliteStorageSourceSha256: String) {
        self.sqliteMaxUserVersion = sqliteMaxUserVersion
        self.sqliteStorageSourceSha256 = sqliteStorageSourceSha256
    }
}

public struct CoreStorageFormatInfo: Codable, Sendable {
    public let format: CoreStorageFormatInfoFormat
    public let portableSnapshotSupported: Bool
    public let capabilities: CoreStorageCapabilities?

    public init(format: CoreStorageFormatInfoFormat, portableSnapshotSupported: Bool, capabilities: CoreStorageCapabilities? = nil) {
        self.format = format
        self.portableSnapshotSupported = portableSnapshotSupported
        self.capabilities = capabilities
    }
}

/// Wire values of CoreStorageFormatInfoFormat.
public enum CoreStorageFormatInfoFormat: String, Codable, Sendable, CaseIterable {
    case legacy = "legacy"
    case library47 = "library47"
    case library48 = "library48"
    case library49 = "library49"
    case library50 = "library50"
}

public struct CoreStorageCapabilities: Codable, Sendable {
    public let logicalExport: Bool
    public let logicalRestore: Bool
    public let legacyHostImport: Bool
    public let physicalBackup: Bool
    public let physicalRestore: Bool
    public let webdavConfigRestore: Bool
    public let activeLibrarySync: Bool
    public let logicalExportRequiresDataPreflight: Bool
    public let logicalRestoreRequiresCompleteCoverage: Bool
    public let resourceEvidenceOnly: Bool
    public let externalFilesIncluded: Bool

    public init(logicalExport: Bool, logicalRestore: Bool, legacyHostImport: Bool, physicalBackup: Bool, physicalRestore: Bool, webdavConfigRestore: Bool, activeLibrarySync: Bool, logicalExportRequiresDataPreflight: Bool, logicalRestoreRequiresCompleteCoverage: Bool, resourceEvidenceOnly: Bool, externalFilesIncluded: Bool) {
        self.logicalExport = logicalExport
        self.logicalRestore = logicalRestore
        self.legacyHostImport = legacyHostImport
        self.physicalBackup = physicalBackup
        self.physicalRestore = physicalRestore
        self.webdavConfigRestore = webdavConfigRestore
        self.activeLibrarySync = activeLibrarySync
        self.logicalExportRequiresDataPreflight = logicalExportRequiresDataPreflight
        self.logicalRestoreRequiresCompleteCoverage = logicalRestoreRequiresCompleteCoverage
        self.resourceEvidenceOnly = resourceEvidenceOnly
        self.externalFilesIncluded = externalFilesIncluded
    }
}

public struct RuntimeStatusParams: Codable, Sendable {
    public let includeCapacity: Bool?

    public init(includeCapacity: Bool? = nil) {
        self.includeCapacity = includeCapacity
    }
}

public struct RuntimeStatusData: Codable, Sendable {
    public let activeRequestCount: Int64
    public let activeRequestIds: [Int64]
    public let pendingHostOperationCount: Int64
    public let pendingHostOperations: [PendingHostOperationStatus]
    public let shuttingDown: Bool
    public let capacity: RuntimeCapacityStatusData?

    public init(activeRequestCount: Int64, activeRequestIds: [Int64], pendingHostOperationCount: Int64, pendingHostOperations: [PendingHostOperationStatus], shuttingDown: Bool, capacity: RuntimeCapacityStatusData? = nil) {
        self.activeRequestCount = activeRequestCount
        self.activeRequestIds = activeRequestIds
        self.pendingHostOperationCount = pendingHostOperationCount
        self.pendingHostOperations = pendingHostOperations
        self.shuttingDown = shuttingDown
        self.capacity = capacity
    }
}

public struct PendingHostOperationStatus: Codable, Sendable {
    public let operationId: Int64
    public let requestId: Int64
    public let capability: ReaderHostCapability
    public let state: String

    public init(operationId: Int64, requestId: Int64, capability: ReaderHostCapability, state: String) {
        self.operationId = operationId
        self.requestId = requestId
        self.capability = capability
        self.state = state
    }
}

public struct RuntimeCapacityStatusData: Codable, Sendable {
    public let current: RuntimeCapacityUsageData
    public let peak: RuntimeCapacityUsageData

    public init(current: RuntimeCapacityUsageData, peak: RuntimeCapacityUsageData) {
        self.current = current
        self.peak = peak
    }
}

public struct RuntimeCapacityUsageData: Codable, Sendable {
    public let retainedRequestCount: Int64
    public let queuedCommandCount: Int64
    public let queuedInputBytes: Int64
    public let inputReservedBytes: Int64
    public let resultReservedBytes: Int64
    public let hostReservedBytes: Int64
    public let pendingDeliveryCount: Int64
    public let hostOperationCount: Int64

    public init(retainedRequestCount: Int64, queuedCommandCount: Int64, queuedInputBytes: Int64, inputReservedBytes: Int64, resultReservedBytes: Int64, hostReservedBytes: Int64, pendingDeliveryCount: Int64, hostOperationCount: Int64) {
        self.retainedRequestCount = retainedRequestCount
        self.queuedCommandCount = queuedCommandCount
        self.queuedInputBytes = queuedInputBytes
        self.inputReservedBytes = inputReservedBytes
        self.resultReservedBytes = resultReservedBytes
        self.hostReservedBytes = hostReservedBytes
        self.pendingDeliveryCount = pendingDeliveryCount
        self.hostOperationCount = hostOperationCount
    }
}

public struct RuntimeSetHostCapabilitiesParams: Codable, Sendable {
    public let extensions: [String]?
    public let capabilities: [ReaderHostCapability]
    public let lanes: [HostLane]?
    public let platform: String?
    public let platformVersion: String?

    public init(extensions: [String]? = nil, capabilities: [ReaderHostCapability], lanes: [HostLane]? = nil, platform: String? = nil, platformVersion: String? = nil) {
        self.extensions = extensions
        self.capabilities = capabilities
        self.lanes = lanes
        self.platform = platform
        self.platformVersion = platformVersion
    }
}

/// Wire values of HostLane.
public enum HostLane: String, Codable, Sendable, CaseIterable {
    case antiBot = "anti_bot"
    case loginCookie = "login_cookie"
    case webviewRender = "webview_render"
    case mediaDownload = "media_download"
}

public struct RuntimeSetHostCapabilitiesData: Codable, Sendable {
    public let applied: Bool
    public let capabilities: Int64
    public let lanes: Int64

    public init(applied: Bool, capabilities: Int64, lanes: Int64) {
        self.applied = applied
        self.capabilities = capabilities
        self.lanes = lanes
    }
}

public struct M1HostSmokeParams: Codable, Sendable {
    public let capability: M1HostSmokeParamsCapability
    public let params: M1HostSmokePayload

    public init(capability: M1HostSmokeParamsCapability = .hostSmokeEcho, params: M1HostSmokePayload) {
        self.capability = capability
        self.params = params
    }
}

/// Wire values of M1HostSmokeParamsCapability.
public enum M1HostSmokeParamsCapability: String, Codable, Sendable, CaseIterable {
    case hostSmokeEcho = "host.smoke.echo"
}

public struct M1HostSmokePayload: Codable, Sendable {
    public let message: String?
    public let clock: String?
    public let timezone: String?

    public init(message: String? = nil, clock: String? = nil, timezone: String? = nil) {
        self.message = message
        self.clock = clock
        self.timezone = timezone
    }
}

public struct M1HostEchoData: Codable, Sendable {
    public let message: String

    public init(message: String) {
        self.message = message
    }
}

public struct M1HostCompleteParams: Codable, Sendable {
    public let operationId: Int64
    public let result: M1HostEchoData

    public init(operationId: Int64, result: M1HostEchoData) {
        self.operationId = operationId
        self.result = result
    }
}

public struct HostErrorParams: Codable, Sendable {
    public let operationId: Int64
    public let error: ReaderCoreError
    public let diagnostics: HostErrorDiagnostics?

    public init(operationId: Int64, error: ReaderCoreError, diagnostics: HostErrorDiagnostics? = nil) {
        self.operationId = operationId
        self.error = error
        self.diagnostics = diagnostics
    }
}

public struct HostErrorDiagnostics: Codable, Sendable {
    public let code: HostErrorCode
    public let phase: HostErrorPhase
    public let message: String?
    public let details: [String: ReaderM1JSONValue]?

    public init(code: HostErrorCode, phase: HostErrorPhase, message: String? = nil, details: [String: ReaderM1JSONValue]? = nil) {
        self.code = code
        self.phase = phase
        self.message = message
        self.details = details
    }
}

/// Wire values of HostErrorCode.
public enum HostErrorCode: String, Codable, Sendable, CaseIterable {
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

/// Wire values of HostErrorPhase.
public enum HostErrorPhase: String, Codable, Sendable, CaseIterable {
    case request = "request"
    case transport = "transport"
    case response = "response"
    case decode = "decode"
    case storage = "storage"
    case runtime = "runtime"
}

public struct ImportLocalBookParseParams: Codable, Sendable {
    public let kind: ImportLocalBookParseParamsKind
    public let input: LocalBookParseParams

    public init(kind: ImportLocalBookParseParamsKind = .localBook, input: LocalBookParseParams) {
        self.kind = kind
        self.input = input
    }
}

/// Wire values of ImportLocalBookParseParamsKind.
public enum ImportLocalBookParseParamsKind: String, Codable, Sendable, CaseIterable {
    case localBook = "localBook"
}

public struct LocalBookParseParams: Codable, Sendable {
    public let bookId: String
    public let title: String?
    public let author: String?
    public let fileName: String?
    public let filePath: String?
    public let text: String?
    public let bytesBase64: String?
    public let format: String?

    public init(bookId: String, title: String? = nil, author: String? = nil, fileName: String? = nil, filePath: String? = nil, text: String? = nil, bytesBase64: String? = nil, format: String? = nil) {
        self.bookId = bookId
        self.title = title
        self.author = author
        self.fileName = fileName
        self.filePath = filePath
        self.text = text
        self.bytesBase64 = bytesBase64
        self.format = format
    }
}

public struct ImportLocalBookParseData: Codable, Sendable {
    public let kind: ImportLocalBookParseDataKind
    public let preview: ImportLocalBookPreview

    public init(kind: ImportLocalBookParseDataKind = .localBook, preview: ImportLocalBookPreview) {
        self.kind = kind
        self.preview = preview
    }
}

/// Wire values of ImportLocalBookParseDataKind.
public enum ImportLocalBookParseDataKind: String, Codable, Sendable, CaseIterable {
    case localBook = "localBook"
}

public struct ImportLocalBookPreview: Codable, Sendable {
    public let input: LocalBookParseParams
    public let summary: LocalBookImportData
    public let contentSha256: String

    public init(input: LocalBookParseParams, summary: LocalBookImportData, contentSha256: String) {
        self.input = input
        self.summary = summary
        self.contentSha256 = contentSha256
    }
}

public struct LocalBookImportData: Codable, Sendable {
    public let integrity: LocalBookIntegrity?
    public let book: LocalBookImportBook
    public let format: String
    public let encoding: String
    public let byteLen: Int64
    public let charLen: Int64
    public let chapterCount: Int64
    public let toc: [BookTocEntryData]

    public init(integrity: LocalBookIntegrity? = nil, book: LocalBookImportBook, format: String, encoding: String, byteLen: Int64, charLen: Int64, chapterCount: Int64, toc: [BookTocEntryData]) {
        self.integrity = integrity
        self.book = book
        self.format = format
        self.encoding = encoding
        self.byteLen = byteLen
        self.charLen = charLen
        self.chapterCount = chapterCount
        self.toc = toc
    }
}

public struct LocalBookIntegrity: Codable, Sendable {
    public let schemaVersion: Int64
    public let parserVersion: String
    public let readability: LocalBookIntegrityReadability
    public let sourceDocumentCount: Int64
    public let warnings: [String]

    public init(schemaVersion: Int64, parserVersion: String, readability: LocalBookIntegrityReadability, sourceDocumentCount: Int64, warnings: [String]) {
        self.schemaVersion = schemaVersion
        self.parserVersion = parserVersion
        self.readability = readability
        self.sourceDocumentCount = sourceDocumentCount
        self.warnings = warnings
    }
}

/// Wire values of LocalBookIntegrityReadability.
public enum LocalBookIntegrityReadability: String, Codable, Sendable, CaseIterable {
    case complete = "complete"
    case recoverable = "recoverable"
    case metadataOnly = "metadataOnly"
    case unreadable = "unreadable"
    case unverified = "unverified"
}

public struct LocalBookImportBook: Codable, Sendable {
    public let bookId: String
    public let title: String
    public let author: String
    public let coverUrl: String?
    public let intro: String?
    public let kind: String?
    public let lastChapter: String?
    public let variables: [String: String]?

    public init(bookId: String, title: String, author: String, coverUrl: String? = nil, intro: String? = nil, kind: String? = nil, lastChapter: String? = nil, variables: [String: String]? = nil) {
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

public struct BookTocEntryData: Codable, Sendable {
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

public struct ImportLocalBookPersistParams: Codable, Sendable {
    public let transactionId: String
    public let parsed: ImportLocalBookParseData

    public init(transactionId: String, parsed: ImportLocalBookParseData) {
        self.transactionId = transactionId
        self.parsed = parsed
    }
}

public struct ImportLocalBookPersistData: Codable, Sendable {
    public let persisted: ImportLocalBookPersistedData
    public let rollbackToken: ImportLocalBookRollbackToken

    public init(persisted: ImportLocalBookPersistedData, rollbackToken: ImportLocalBookRollbackToken) {
        self.persisted = persisted
        self.rollbackToken = rollbackToken
    }
}

public struct ImportLocalBookPersistedData: Codable, Sendable {
    public let kind: ImportLocalBookPersistedDataKind
    public let data: LocalBookImportData

    public init(kind: ImportLocalBookPersistedDataKind = .localBook, data: LocalBookImportData) {
        self.kind = kind
        self.data = data
    }
}

/// Wire values of ImportLocalBookPersistedDataKind.
public enum ImportLocalBookPersistedDataKind: String, Codable, Sendable, CaseIterable {
    case localBook = "localBook"
}

public struct ImportLocalBookRollbackToken: Codable, Sendable {
    public let kind: ImportLocalBookRollbackTokenKind
    public let token: ImportRollbackTokenBody

    public init(kind: ImportLocalBookRollbackTokenKind = .localBook, token: ImportRollbackTokenBody) {
        self.kind = kind
        self.token = token
    }
}

/// Wire values of ImportLocalBookRollbackTokenKind.
public enum ImportLocalBookRollbackTokenKind: String, Codable, Sendable, CaseIterable {
    case localBook = "localBook"
}

public struct ImportRollbackTokenBody: Codable, Sendable {
    public let transactionId: String
    public let journal: ReaderM1JSONValue

    public init(transactionId: String, journal: ReaderM1JSONValue) {
        self.transactionId = transactionId
        self.journal = journal
    }
}

public struct ImportLocalBookRollbackParams: Codable, Sendable {
    public let rollbackToken: ImportLocalBookRollbackToken

    public init(rollbackToken: ImportLocalBookRollbackToken) {
        self.rollbackToken = rollbackToken
    }
}

public struct ImportLocalBookRollbackData: Codable, Sendable {
    public let kind: ImportLocalBookRollbackDataKind
    public let data: ImportLocalBookRollbackDataData

    public init(kind: ImportLocalBookRollbackDataKind = .localBook, data: ImportLocalBookRollbackDataData) {
        self.kind = kind
        self.data = data
    }
}

/// Wire values of ImportLocalBookRollbackDataKind.
public enum ImportLocalBookRollbackDataKind: String, Codable, Sendable, CaseIterable {
    case localBook = "localBook"
}

public struct ImportLocalBookRollbackDataData: Codable, Sendable {
    public let bookId: String
    public let restored: Bool

    public init(bookId: String, restored: Bool) {
        self.bookId = bookId
        self.restored = restored
    }

    private enum CodingKeys: String, CodingKey {
        case bookId = "book_id"
        case restored = "restored"
    }
}

public struct ImportLocalBookFinalizeParams: Codable, Sendable {
    public let rollbackToken: ImportLocalBookRollbackToken

    public init(rollbackToken: ImportLocalBookRollbackToken) {
        self.rollbackToken = rollbackToken
    }
}

public struct ImportLocalBookFinalizeData: Codable, Sendable {
    public let kind: ImportLocalBookFinalizeDataKind
    public let data: ImportLocalBookFinalizeDataData

    public init(kind: ImportLocalBookFinalizeDataKind = .localBook, data: ImportLocalBookFinalizeDataData) {
        self.kind = kind
        self.data = data
    }
}

/// Wire values of ImportLocalBookFinalizeDataKind.
public enum ImportLocalBookFinalizeDataKind: String, Codable, Sendable, CaseIterable {
    case localBook = "localBook"
}

public struct ImportLocalBookFinalizeDataData: Codable, Sendable {
    public let bookId: String
    public let finalized: Bool

    public init(bookId: String, finalized: Bool) {
        self.bookId = bookId
        self.finalized = finalized
    }
}

public struct ImportTransactionQueryParams: Codable, Sendable {
    public let transactionId: String

    public init(transactionId: String) {
        self.transactionId = transactionId
    }
}

public struct ImportTransactionQueryData: Codable, Sendable {
    public let receipt: ImportTransactionReceiptData?

    public init(receipt: ImportTransactionReceiptData? = nil) {
        self.receipt = receipt
    }
}

public struct ImportTransactionReceiptData: Codable, Sendable {
    public let transactionId: String
    public let sourceId: String
    public let bookId: String
    public let status: ImportTransactionStatus
    public let journalSha256: String
    public let rollbackToken: ImportLocalBookRollbackToken?

    public init(transactionId: String, sourceId: String, bookId: String, status: ImportTransactionStatus, journalSha256: String, rollbackToken: ImportLocalBookRollbackToken? = nil) {
        self.transactionId = transactionId
        self.sourceId = sourceId
        self.bookId = bookId
        self.status = status
        self.journalSha256 = journalSha256
        self.rollbackToken = rollbackToken
    }
}

/// Wire values of ImportTransactionStatus.
public enum ImportTransactionStatus: String, Codable, Sendable, CaseIterable {
    case committed = "committed"
    case rolledBack = "rolledBack"
    case finalized = "finalized"
}

public struct BookshelfAddParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let title: String
    public let author: String
    public let coverUrl: String?
    public let intro: String?
    public let kind: String?
    public let lastChapter: String?
    public let group: String?
    public let sortIndex: Int64?
    public let mangaFirstImage: MangaFirstImageReceipt?
    public let preparationRevision: Int64?
    public let requireReadable: Bool?

    public init(sourceId: String, bookId: String, title: String, author: String, coverUrl: String? = nil, intro: String? = nil, kind: String? = nil, lastChapter: String? = nil, group: String? = nil, sortIndex: Int64? = nil, mangaFirstImage: MangaFirstImageReceipt? = nil, preparationRevision: Int64? = nil, requireReadable: Bool? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.title = title
        self.author = author
        self.coverUrl = coverUrl
        self.intro = intro
        self.kind = kind
        self.lastChapter = lastChapter
        self.group = group
        self.sortIndex = sortIndex
        self.mangaFirstImage = mangaFirstImage
        self.preparationRevision = preparationRevision
        self.requireReadable = requireReadable
    }
}

public struct MangaFirstImageReceipt: Codable, Sendable {
    public let chapter: MangaChapterIdentity
    public let chapterIndex: Int64
    public let width: Int64
    public let height: Int64
    public let manifestVersion: String
    public let sourceRuleVersion: String
    public let decodeRevision: String
    public let pageId: String
    public let resourceRef: String
    public let imageRevision: String

    public init(chapter: MangaChapterIdentity, chapterIndex: Int64, width: Int64, height: Int64, manifestVersion: String, sourceRuleVersion: String, decodeRevision: String, pageId: String, resourceRef: String, imageRevision: String) {
        self.chapter = chapter
        self.chapterIndex = chapterIndex
        self.width = width
        self.height = height
        self.manifestVersion = manifestVersion
        self.sourceRuleVersion = sourceRuleVersion
        self.decodeRevision = decodeRevision
        self.pageId = pageId
        self.resourceRef = resourceRef
        self.imageRevision = imageRevision
    }
}

public struct MangaChapterIdentity: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterId: String

    public init(sourceId: String, bookId: String, chapterId: String) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterId = chapterId
    }
}

public struct BookshelfAddData: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let created: Bool
    public let addedAt: Int64

    public init(sourceId: String, bookId: String, created: Bool, addedAt: Int64) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.created = created
        self.addedAt = addedAt
    }
}

public struct BookshelfListParams: Codable, Sendable {
    public let anchor: BookshelfGetParams?
    public let pageProjection: Bool?
    public let membershipOnly: Bool?
    public let projectionRevision: String?
    public let readingState: BookshelfListParamsReadingState?
    public let sourceKind: BookshelfListParamsSourceKind?
    public let contentKind: BookshelfListParamsContentKind?
    public let sourceId: String?
    public let bookId: String?
    public let group: String?
    public let keyword: String?
    public let hasReadingProgress: Bool?
    public let sortBy: BookshelfListParamsSortBy?
    public let sortDirection: BookshelfListParamsSortDirection?
    public let offset: Int64?
    public let limit: Int64?
    public let hasGroup: Bool?

    public init(anchor: BookshelfGetParams? = nil, pageProjection: Bool? = nil, membershipOnly: Bool? = nil, projectionRevision: String? = nil, readingState: BookshelfListParamsReadingState? = nil, sourceKind: BookshelfListParamsSourceKind? = nil, contentKind: BookshelfListParamsContentKind? = nil, sourceId: String? = nil, bookId: String? = nil, group: String? = nil, keyword: String? = nil, hasReadingProgress: Bool? = nil, sortBy: BookshelfListParamsSortBy? = nil, sortDirection: BookshelfListParamsSortDirection? = nil, offset: Int64? = nil, limit: Int64? = nil, hasGroup: Bool? = nil) {
        self.anchor = anchor
        self.pageProjection = pageProjection
        self.membershipOnly = membershipOnly
        self.projectionRevision = projectionRevision
        self.readingState = readingState
        self.sourceKind = sourceKind
        self.contentKind = contentKind
        self.sourceId = sourceId
        self.bookId = bookId
        self.group = group
        self.keyword = keyword
        self.hasReadingProgress = hasReadingProgress
        self.sortBy = sortBy
        self.sortDirection = sortDirection
        self.offset = offset
        self.limit = limit
        self.hasGroup = hasGroup
    }
}

public struct BookshelfGetParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String

    public init(sourceId: String, bookId: String) {
        self.sourceId = sourceId
        self.bookId = bookId
    }
}

/// Wire values of BookshelfListParamsReadingState.
public enum BookshelfListParamsReadingState: String, Codable, Sendable, CaseIterable {
    case all = "all"
    case unread = "unread"
    case reading = "reading"
    case finished = "finished"
}

/// Wire values of BookshelfListParamsSourceKind.
public enum BookshelfListParamsSourceKind: String, Codable, Sendable, CaseIterable {
    case all = "all"
    case local = "local"
    case online = "online"
}

/// Wire values of BookshelfListParamsContentKind.
public enum BookshelfListParamsContentKind: String, Codable, Sendable, CaseIterable {
    case all = "all"
    case text = "text"
    case manga = "manga"
}

/// Wire values of BookshelfListParamsSortBy.
public enum BookshelfListParamsSortBy: String, Codable, Sendable, CaseIterable {
    case manual = "manual"
    case addedAt = "addedAt"
    case lastReadAt = "lastReadAt"
    case title = "title"
    case author = "author"
}

/// Wire values of BookshelfListParamsSortDirection.
public enum BookshelfListParamsSortDirection: String, Codable, Sendable, CaseIterable {
    case ascending = "ascending"
    case descending = "descending"
}

public struct BookshelfListData: Codable, Sendable {
    public let offset: Int64?
    public let anchorFound: Bool?
    public let unfilteredTotal: Int64?
    public let unfilteredOnlineTotal: Int64?
    public let projectionRevision: String?
    public let changed: Bool?
    public let books: [BookshelfEntryData]
    public let total: Int64

    public init(offset: Int64? = nil, anchorFound: Bool? = nil, unfilteredTotal: Int64? = nil, unfilteredOnlineTotal: Int64? = nil, projectionRevision: String? = nil, changed: Bool? = nil, books: [BookshelfEntryData], total: Int64) {
        self.offset = offset
        self.anchorFound = anchorFound
        self.unfilteredTotal = unfilteredTotal
        self.unfilteredOnlineTotal = unfilteredOnlineTotal
        self.projectionRevision = projectionRevision
        self.changed = changed
        self.books = books
        self.total = total
    }
}

public struct BookshelfEntryData: Codable, Sendable {
    public let readingPosition: BookshelfReadingPositionData?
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
    public let contentKind: BookshelfEntryDataContentKind?
    public let unreadCount: Int64?
    public let lastCheckAt: Int64?
    public let currentChapterTitle: String?
    public let currentChapterIndex: Int64?
    public let chapterCount: Int64?
    public let readProgress: Int64?

    public init(readingPosition: BookshelfReadingPositionData? = nil, sourceName: String? = nil, sourceId: String, bookId: String, title: String, author: String, coverUrl: String? = nil, intro: String? = nil, kind: String? = nil, lastChapter: String? = nil, addedAt: Int64, lastReadAt: Int64? = nil, group: String? = nil, sortIndex: Int64, contentKind: BookshelfEntryDataContentKind? = nil, unreadCount: Int64? = nil, lastCheckAt: Int64? = nil, currentChapterTitle: String? = nil, currentChapterIndex: Int64? = nil, chapterCount: Int64? = nil, readProgress: Int64? = nil) {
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
        self.unreadCount = unreadCount
        self.lastCheckAt = lastCheckAt
        self.currentChapterTitle = currentChapterTitle
        self.currentChapterIndex = currentChapterIndex
        self.chapterCount = chapterCount
        self.readProgress = readProgress
    }
}

public struct BookshelfReadingPositionData: Codable, Sendable {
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

/// Wire values of BookshelfEntryDataContentKind.
public enum BookshelfEntryDataContentKind: String, Codable, Sendable, CaseIterable {
    case text = "text"
    case manga = "manga"
    case audio = "audio"
}

public struct BookshelfGetData: Codable, Sendable {
    public let book: BookshelfEntryData?
    public let original: LocalBookOriginalData?
    public let originalExpectation: LocalBookOriginalExpectationData?

    public init(book: BookshelfEntryData?, original: LocalBookOriginalData? = nil, originalExpectation: LocalBookOriginalExpectationData? = nil) {
        self.book = book
        self.original = original
        self.originalExpectation = originalExpectation
    }

    private enum CodingKeys: String, CodingKey {
        case book = "book"
        case original = "original"
        case originalExpectation = "originalExpectation"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        book = try fields.decode(BookshelfEntryData?.self, forKey: .book)
        original = try fields.decodeIfPresent(LocalBookOriginalData.self, forKey: .original)
        originalExpectation = try fields.decodeIfPresent(LocalBookOriginalExpectationData.self, forKey: .originalExpectation)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(book, forKey: .book)
        try fields.encodeIfPresent(original, forKey: .original)
        try fields.encodeIfPresent(originalExpectation, forKey: .originalExpectation)
    }
}

public struct LocalBookOriginalData: Codable, Sendable {
    public let schemaVersion: Int64
    public let provenance: String
    public let bookId: String
    public let sha256: String
    public let byteLength: Int64
    public let sourceFormat: String
    public let fileName: String?

    public init(schemaVersion: Int64, provenance: String, bookId: String, sha256: String, byteLength: Int64, sourceFormat: String, fileName: String? = nil) {
        self.schemaVersion = schemaVersion
        self.provenance = provenance
        self.bookId = bookId
        self.sha256 = sha256
        self.byteLength = byteLength
        self.sourceFormat = sourceFormat
        self.fileName = fileName
    }
}

public struct LocalBookOriginalExpectationData: Codable, Sendable {
    public let schemaVersion: Int64
    public let original: LocalBookOriginalData
    public let basis: String

    public init(schemaVersion: Int64, original: LocalBookOriginalData, basis: String) {
        self.schemaVersion = schemaVersion
        self.original = original
        self.basis = basis
    }
}

public struct BookshelfBookUpdateParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let title: String?
    public let author: PatchField<String>
    public let coverUrl: PatchField<String>
    public let intro: PatchField<String>
    public let kind: PatchField<String>
    public let lastChapter: PatchField<String>

    public init(sourceId: String, bookId: String, title: String? = nil, author: PatchField<String> = .absent, coverUrl: PatchField<String> = .absent, intro: PatchField<String> = .absent, kind: PatchField<String> = .absent, lastChapter: PatchField<String> = .absent) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.title = title
        self.author = author
        self.coverUrl = coverUrl
        self.intro = intro
        self.kind = kind
        self.lastChapter = lastChapter
    }

    private enum CodingKeys: String, CodingKey {
        case sourceId = "sourceId"
        case bookId = "bookId"
        case title = "title"
        case author = "author"
        case coverUrl = "coverUrl"
        case intro = "intro"
        case kind = "kind"
        case lastChapter = "lastChapter"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        sourceId = try fields.decode(String.self, forKey: .sourceId)
        bookId = try fields.decode(String.self, forKey: .bookId)
        title = try fields.decodeIfPresent(String.self, forKey: .title)
        author = try fields.decodePatchField(String.self, forKey: .author)
        coverUrl = try fields.decodePatchField(String.self, forKey: .coverUrl)
        intro = try fields.decodePatchField(String.self, forKey: .intro)
        kind = try fields.decodePatchField(String.self, forKey: .kind)
        lastChapter = try fields.decodePatchField(String.self, forKey: .lastChapter)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(sourceId, forKey: .sourceId)
        try fields.encode(bookId, forKey: .bookId)
        try fields.encodeIfPresent(title, forKey: .title)
        try fields.encodePatchField(author, forKey: .author)
        try fields.encodePatchField(coverUrl, forKey: .coverUrl)
        try fields.encodePatchField(intro, forKey: .intro)
        try fields.encodePatchField(kind, forKey: .kind)
        try fields.encodePatchField(lastChapter, forKey: .lastChapter)
    }
}

public struct BookshelfBookUpdateData: Codable, Sendable {
    public let book: BookshelfEntryData

    public init(book: BookshelfEntryData) {
        self.book = book
    }
}

public struct LocalBookTocParams: Codable, Sendable {
    public let bookId: String

    public init(bookId: String) {
        self.bookId = bookId
    }
}

public struct LocalBookTocData: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let toc: [BookTocEntryData]

    public init(sourceId: String, bookId: String, toc: [BookTocEntryData]) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.toc = toc
    }
}

public struct LocalBookChapterContentParams: Codable, Sendable {
    public let directoryTargetProof: DirectoryTargetProof?
    public let bookId: String
    public let chapterIndex: Int64

    public init(directoryTargetProof: DirectoryTargetProof? = nil, bookId: String, chapterIndex: Int64) {
        self.directoryTargetProof = directoryTargetProof
        self.bookId = bookId
        self.chapterIndex = chapterIndex
    }
}

public struct DirectoryTargetProof: Codable, Sendable {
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

public struct LocalBookChapterContentData: Codable, Sendable {
    public let bodyVersion: String?
    public let processingVersion: String?
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let chapterTitle: String
    public let content: String
    public let blocks: [ReadingDocumentBlockData]?

    public init(bodyVersion: String? = nil, processingVersion: String? = nil, sourceId: String, bookId: String, chapterIndex: Int64, chapterTitle: String, content: String, blocks: [ReadingDocumentBlockData]? = nil) {
        self.bodyVersion = bodyVersion
        self.processingVersion = processingVersion
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.chapterTitle = chapterTitle
        self.content = content
        self.blocks = blocks
    }
}

public enum ReadingDocumentBlockData: Codable, Sendable {
    case text(ReadingDocumentBlockDataText)
    case image(ReadingDocumentBlockDataImage)

    private enum CodingKeys: String, CodingKey { case kind }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.kind) ? try fields.decode(String.self, forKey: .kind) : nil
        switch tag {
        case "text": self = .text(try ReadingDocumentBlockDataText(from: decoder))
        case "image": self = .image(try ReadingDocumentBlockDataImage(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .kind, in: fields, debugDescription: "Unknown ReadingDocumentBlockData tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .text(let value): try value.encode(to: encoder)
        case .image(let value): try value.encode(to: encoder)
        }
    }
}

public struct ReadingDocumentBlockDataText: Codable, Sendable {
    public let kind: ReadingDocumentBlockDataTextKind
    public let text: String
    public let startScalar: Int64
    public let endScalar: Int64

    public init(kind: ReadingDocumentBlockDataTextKind = .text, text: String, startScalar: Int64, endScalar: Int64) {
        self.kind = kind
        self.text = text
        self.startScalar = startScalar
        self.endScalar = endScalar
    }
}

/// Wire values of ReadingDocumentBlockDataTextKind.
public enum ReadingDocumentBlockDataTextKind: String, Codable, Sendable, CaseIterable {
    case text = "text"
}

public struct ReadingDocumentBlockDataImage: Codable, Sendable {
    public let kind: ReadingDocumentBlockDataImageKind
    public let source: String
    public let imageWidthBasisPoints: Int64?
    public let imageIntrinsicWidth: Int64?
    public let imageIntrinsicHeight: Int64?
    public let startScalar: Int64
    public let endScalar: Int64

    public init(kind: ReadingDocumentBlockDataImageKind = .image, source: String, imageWidthBasisPoints: Int64? = nil, imageIntrinsicWidth: Int64? = nil, imageIntrinsicHeight: Int64? = nil, startScalar: Int64, endScalar: Int64) {
        self.kind = kind
        self.source = source
        self.imageWidthBasisPoints = imageWidthBasisPoints
        self.imageIntrinsicWidth = imageIntrinsicWidth
        self.imageIntrinsicHeight = imageIntrinsicHeight
        self.startScalar = startScalar
        self.endScalar = endScalar
    }
}

/// Wire values of ReadingDocumentBlockDataImageKind.
public enum ReadingDocumentBlockDataImageKind: String, Codable, Sendable, CaseIterable {
    case image = "image"
}

public struct LocalBookChapterPresentationParams: Codable, Sendable {
    public let bookId: String
    public let chapterIndex: Int64
    public let localSourcePath: String

    public init(bookId: String, chapterIndex: Int64, localSourcePath: String) {
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.localSourcePath = localSourcePath
    }
}

public struct LocalBookChapterPresentationData: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let bodyVersion: String
    public let processingVersion: String
    public let entryPath: String
    public let documentCanonicalContent: String
    public let chapterStartScalar: Int64
    public let chapterEndScalar: Int64

    public init(sourceId: String, bookId: String, chapterIndex: Int64, bodyVersion: String, processingVersion: String, entryPath: String, documentCanonicalContent: String, chapterStartScalar: Int64, chapterEndScalar: Int64) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.bodyVersion = bodyVersion
        self.processingVersion = processingVersion
        self.entryPath = entryPath
        self.documentCanonicalContent = documentCanonicalContent
        self.chapterStartScalar = chapterStartScalar
        self.chapterEndScalar = chapterEndScalar
    }
}

public struct LocalBookPresentationKindData: Codable, Sendable {
    public let sourceId: LocalBookPresentationKindDataSourceId
    public let bookId: String
    public let kind: LocalBookPresentationKindDataKind
    public let format: String
    public let reimportRequired: Bool

    public init(sourceId: LocalBookPresentationKindDataSourceId = .local, bookId: String, kind: LocalBookPresentationKindDataKind, format: String, reimportRequired: Bool) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.kind = kind
        self.format = format
        self.reimportRequired = reimportRequired
    }
}

/// Wire values of LocalBookPresentationKindDataSourceId.
public enum LocalBookPresentationKindDataSourceId: String, Codable, Sendable, CaseIterable {
    case local = "local"
}

/// Wire values of LocalBookPresentationKindDataKind.
public enum LocalBookPresentationKindDataKind: String, Codable, Sendable, CaseIterable {
    case text = "text"
    case ebook = "ebook"
}

public struct TextReadingProgressGetParams: Codable, Sendable {
    public let bookId: String
    public let sourceId: String?

    public init(bookId: String, sourceId: String? = nil) {
        self.bookId = bookId
        self.sourceId = sourceId
    }
}

public struct ReadingProgressGetData: Codable, Sendable {
    public let progressRevision: String?
    public let found: Bool
    public let progress: ReadingProgressData?
    public let pendingRestore: LocalPositionPendingRestoreData?

    public init(progressRevision: String? = nil, found: Bool, progress: ReadingProgressData?, pendingRestore: LocalPositionPendingRestoreData? = nil) {
        self.progressRevision = progressRevision
        self.found = found
        self.progress = progress
        self.pendingRestore = pendingRestore
    }

    private enum CodingKeys: String, CodingKey {
        case progressRevision = "progressRevision"
        case found = "found"
        case progress = "progress"
        case pendingRestore = "pendingRestore"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        progressRevision = try fields.decodeIfPresent(String.self, forKey: .progressRevision)
        found = try fields.decode(Bool.self, forKey: .found)
        progress = try fields.decode(ReadingProgressData?.self, forKey: .progress)
        pendingRestore = try fields.decodeIfPresent(LocalPositionPendingRestoreData.self, forKey: .pendingRestore)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encodeIfPresent(progressRevision, forKey: .progressRevision)
        try fields.encode(found, forKey: .found)
        try fields.encode(progress, forKey: .progress)
        try fields.encodeIfPresent(pendingRestore, forKey: .pendingRestore)
    }
}

public struct ReadingProgressData: Codable, Sendable {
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

public struct LocalPositionPendingRestoreData: Codable, Sendable {
    public let archiveIds: [String]
    public let progressEntries: Int64
    public let legacyProgressEntries: Int64
    public let historyEntries: Int64
    public let bookmarkEntries: Int64
    public let highlightEntries: Int64
    public let currentProgressUnverified: Bool

    public init(archiveIds: [String], progressEntries: Int64, legacyProgressEntries: Int64, historyEntries: Int64, bookmarkEntries: Int64, highlightEntries: Int64, currentProgressUnverified: Bool) {
        self.archiveIds = archiveIds
        self.progressEntries = progressEntries
        self.legacyProgressEntries = legacyProgressEntries
        self.historyEntries = historyEntries
        self.bookmarkEntries = bookmarkEntries
        self.highlightEntries = highlightEntries
        self.currentProgressUnverified = currentProgressUnverified
    }
}

public struct TextReadingProgressUpdateParams: Codable, Sendable {
    public let directoryTargetProof: DirectoryTargetProof?
    public let expectedProgressRevision: String?
    public let bookId: String
    public let sourceId: String?
    public let deviceId: String?
    public let updatedAt: Int64?
    public let chapterIndex: Int64?
    public let chapterOffset: Int64?
    public let chapterProgress: Double?
    public let anchor: ReaderLocationAnchorData?
    public let layout: ReaderLocationLayoutData?
    public let chapterTitle: String?
    public let locationRevision: String?
    public let transactionId: String?
    public let operationId: String?
    public let expectedBodyVersion: String?
    public let expectedProcessingVersion: String?

    public init(directoryTargetProof: DirectoryTargetProof? = nil, expectedProgressRevision: String? = nil, bookId: String, sourceId: String? = nil, deviceId: String? = nil, updatedAt: Int64? = nil, chapterIndex: Int64? = nil, chapterOffset: Int64? = nil, chapterProgress: Double? = nil, anchor: ReaderLocationAnchorData? = nil, layout: ReaderLocationLayoutData? = nil, chapterTitle: String? = nil, locationRevision: String? = nil, transactionId: String? = nil, operationId: String? = nil, expectedBodyVersion: String? = nil, expectedProcessingVersion: String? = nil) {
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

public struct ReaderLocationAnchorData: Codable, Sendable {
    public let chapterOffset: Int64
    public let chapterProgress: Double

    public init(chapterOffset: Int64, chapterProgress: Double) {
        self.chapterOffset = chapterOffset
        self.chapterProgress = chapterProgress
    }
}

public struct ReaderLocationLayoutData: Codable, Sendable {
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

public struct ReadingProgressUpdateData: Codable, Sendable {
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

public struct ReadingProgressOperationQueryParams: Codable, Sendable {
    public let bookId: String
    public let sourceId: String?
    public let operationId: String

    public init(bookId: String, sourceId: String? = nil, operationId: String) {
        self.bookId = bookId
        self.sourceId = sourceId
        self.operationId = operationId
    }
}

public struct ReadingProgressOperationQueryData: Codable, Sendable {
    public let status: ReadingProgressOperationStatus
    public let receipt: ReadingProgressOperationReceipt?

    public init(status: ReadingProgressOperationStatus, receipt: ReadingProgressOperationReceipt? = nil) {
        self.status = status
        self.receipt = receipt
    }
}

/// Wire values of ReadingProgressOperationStatus.
public enum ReadingProgressOperationStatus: String, Codable, Sendable, CaseIterable {
    case committed = "committed"
    case notFound = "not_found"
}

public struct ReadingProgressOperationReceipt: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let operationId: String
    public let sequence: Int64
    public let committedRevision: String
    public let committedAt: Int64
    public let result: ReadingProgressUpdateData

    public init(sourceId: String, bookId: String, operationId: String, sequence: Int64, committedRevision: String, committedAt: Int64, result: ReadingProgressUpdateData) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.operationId = operationId
        self.sequence = sequence
        self.committedRevision = committedRevision
        self.committedAt = committedAt
        self.result = result
    }
}

public struct BookmarkCreateParams: Codable, Sendable {
    public let time: Int64?
    public let bookName: String?
    public let bookAuthor: String?
    public let chapterIndex: Int64?
    public let chapterPos: Int64?
    public let chapterName: String?
    public let bookText: String?
    public let content: String?
    public let positionScope: RemoteContentPositionScope?
    public let operationId: String?
    public let sequence: Int64?

    public init(time: Int64? = nil, bookName: String? = nil, bookAuthor: String? = nil, chapterIndex: Int64? = nil, chapterPos: Int64? = nil, chapterName: String? = nil, bookText: String? = nil, content: String? = nil, positionScope: RemoteContentPositionScope? = nil, operationId: String? = nil, sequence: Int64? = nil) {
        self.time = time
        self.bookName = bookName
        self.bookAuthor = bookAuthor
        self.chapterIndex = chapterIndex
        self.chapterPos = chapterPos
        self.chapterName = chapterName
        self.bookText = bookText
        self.content = content
        self.positionScope = positionScope
        self.operationId = operationId
        self.sequence = sequence
    }
}

public struct RemoteContentPositionScope: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let bodyVersion: String
    public let processingVersion: String

    public init(sourceId: String, bookId: String, chapterIndex: Int64, bodyVersion: String, processingVersion: String) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.bodyVersion = bodyVersion
        self.processingVersion = processingVersion
    }
}

public struct BookmarkCreateData: Codable, Sendable {
    public let bookmark: BookmarkData

    public init(bookmark: BookmarkData) {
        self.bookmark = bookmark
    }
}

public struct BookmarkData: Codable, Sendable {
    public let time: Int64
    public let bookName: String
    public let bookAuthor: String
    public let chapterIndex: Int64
    public let chapterPos: Int64
    public let chapterName: String
    public let bookText: String
    public let content: String
    public let positionScope: RemoteContentPositionScope?

    public init(time: Int64, bookName: String, bookAuthor: String, chapterIndex: Int64, chapterPos: Int64, chapterName: String, bookText: String, content: String, positionScope: RemoteContentPositionScope? = nil) {
        self.time = time
        self.bookName = bookName
        self.bookAuthor = bookAuthor
        self.chapterIndex = chapterIndex
        self.chapterPos = chapterPos
        self.chapterName = chapterName
        self.bookText = bookText
        self.content = content
        self.positionScope = positionScope
    }
}

public struct BookmarkListParams: Codable, Sendable {
    public let bookName: String?
    public let bookAuthor: String?
    public let query: String?
    public let sortBy: BookmarkListParamsSortBy?

    public init(bookName: String? = nil, bookAuthor: String? = nil, query: String? = nil, sortBy: BookmarkListParamsSortBy? = nil) {
        self.bookName = bookName
        self.bookAuthor = bookAuthor
        self.query = query
        self.sortBy = sortBy
    }
}

/// Wire values of BookmarkListParamsSortBy.
public enum BookmarkListParamsSortBy: String, Codable, Sendable, CaseIterable {
    case time = "time"
    case bookLocation = "bookLocation"
}

public struct BookmarkListData: Codable, Sendable {
    public let bookmarks: [BookmarkData]

    public init(bookmarks: [BookmarkData]) {
        self.bookmarks = bookmarks
    }
}

public struct BookmarkUpdateParams: Codable, Sendable {
    public let time: Int64
    public let bookName: String?
    public let bookAuthor: String?
    public let chapterIndex: Int64?
    public let chapterPos: Int64?
    public let chapterName: String?
    public let bookText: String?
    public let content: String?
    public let positionScope: RemoteContentPositionScope?

    public init(time: Int64, bookName: String? = nil, bookAuthor: String? = nil, chapterIndex: Int64? = nil, chapterPos: Int64? = nil, chapterName: String? = nil, bookText: String? = nil, content: String? = nil, positionScope: RemoteContentPositionScope? = nil) {
        self.time = time
        self.bookName = bookName
        self.bookAuthor = bookAuthor
        self.chapterIndex = chapterIndex
        self.chapterPos = chapterPos
        self.chapterName = chapterName
        self.bookText = bookText
        self.content = content
        self.positionScope = positionScope
    }
}

public struct BookmarkUpdateData: Codable, Sendable {
    public let bookmark: BookmarkData

    public init(bookmark: BookmarkData) {
        self.bookmark = bookmark
    }
}

public struct BookmarkDeleteParams: Codable, Sendable {
    public let time: Int64
    public let operationId: String?
    public let sequence: Int64?

    public init(time: Int64, operationId: String? = nil, sequence: Int64? = nil) {
        self.time = time
        self.operationId = operationId
        self.sequence = sequence
    }
}

public struct BookmarkDeleteData: Codable, Sendable {
    public let time: Int64
    public let deleted: Bool

    public init(time: Int64, deleted: Bool) {
        self.time = time
        self.deleted = deleted
    }
}

public struct BookmarkOperationQueryParams: Codable, Sendable {
    public let operationId: String?
    public let expected: BookmarkOperationExpected?

    public init(operationId: String? = nil, expected: BookmarkOperationExpected? = nil) {
        self.operationId = operationId
        self.expected = expected
    }
}

public enum BookmarkOperationExpected: Codable, Sendable {
    case create(BookmarkOperationExpectedCreate)
    case delete(BookmarkOperationExpectedDelete)

    private enum CodingKeys: String, CodingKey { case action }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.action) ? try fields.decode(String.self, forKey: .action) : nil
        switch tag {
        case "create": self = .create(try BookmarkOperationExpectedCreate(from: decoder))
        case "delete": self = .delete(try BookmarkOperationExpectedDelete(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .action, in: fields, debugDescription: "Unknown BookmarkOperationExpected tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .create(let value): try value.encode(to: encoder)
        case .delete(let value): try value.encode(to: encoder)
        }
    }
}

public struct BookmarkOperationExpectedCreate: Codable, Sendable {
    public let action: BookmarkOperationExpectedCreateAction
    public let params: BookmarkCreateParams

    public init(action: BookmarkOperationExpectedCreateAction = .create, params: BookmarkCreateParams) {
        self.action = action
        self.params = params
    }
}

/// Wire values of BookmarkOperationExpectedCreateAction.
public enum BookmarkOperationExpectedCreateAction: String, Codable, Sendable, CaseIterable {
    case create = "create"
}

public struct BookmarkOperationExpectedDelete: Codable, Sendable {
    public let action: BookmarkOperationExpectedDeleteAction
    public let params: BookmarkDeleteParams

    public init(action: BookmarkOperationExpectedDeleteAction = .delete, params: BookmarkDeleteParams) {
        self.action = action
        self.params = params
    }
}

/// Wire values of BookmarkOperationExpectedDeleteAction.
public enum BookmarkOperationExpectedDeleteAction: String, Codable, Sendable, CaseIterable {
    case delete = "delete"
}

public struct BookmarkOperationQueryData: Codable, Sendable {
    public let head: ReadingOperationBinding?
    public let receipt: BookmarkOperationReceipt?

    public init(head: ReadingOperationBinding?, receipt: BookmarkOperationReceipt?) {
        self.head = head
        self.receipt = receipt
    }

    private enum CodingKeys: String, CodingKey {
        case head = "head"
        case receipt = "receipt"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        head = try fields.decode(ReadingOperationBinding?.self, forKey: .head)
        receipt = try fields.decode(BookmarkOperationReceipt?.self, forKey: .receipt)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(head, forKey: .head)
        try fields.encode(receipt, forKey: .receipt)
    }
}

public struct ReadingOperationBinding: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64
    public let payloadFingerprint: String

    public init(operationId: String, sequence: Int64, payloadFingerprint: String) {
        self.operationId = operationId
        self.sequence = sequence
        self.payloadFingerprint = payloadFingerprint
    }
}

public struct BookmarkOperationReceipt: Codable, Sendable {
    public let binding: ReadingOperationBinding
    public let phase: BookmarkOperationReceiptPhase
    public let outcome: BookmarkOperationResult

    public init(binding: ReadingOperationBinding, phase: BookmarkOperationReceiptPhase, outcome: BookmarkOperationResult) {
        self.binding = binding
        self.phase = phase
        self.outcome = outcome
    }
}

/// Wire values of BookmarkOperationReceiptPhase.
public enum BookmarkOperationReceiptPhase: String, Codable, Sendable, CaseIterable {
    case committed = "committed"
    case settled = "settled"
}

public enum BookmarkOperationResult: Codable, Sendable {
    case create(BookmarkOperationResultCreate)
    case delete(BookmarkOperationResultDelete)

    private enum CodingKeys: String, CodingKey { case action }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.action) ? try fields.decode(String.self, forKey: .action) : nil
        switch tag {
        case "create": self = .create(try BookmarkOperationResultCreate(from: decoder))
        case "delete": self = .delete(try BookmarkOperationResultDelete(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .action, in: fields, debugDescription: "Unknown BookmarkOperationResult tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .create(let value): try value.encode(to: encoder)
        case .delete(let value): try value.encode(to: encoder)
        }
    }
}

public struct BookmarkOperationResultCreate: Codable, Sendable {
    public let action: BookmarkOperationResultCreateAction
    public let result: BookmarkCreateData

    public init(action: BookmarkOperationResultCreateAction = .create, result: BookmarkCreateData) {
        self.action = action
        self.result = result
    }
}

/// Wire values of BookmarkOperationResultCreateAction.
public enum BookmarkOperationResultCreateAction: String, Codable, Sendable, CaseIterable {
    case create = "create"
}

public struct BookmarkOperationResultDelete: Codable, Sendable {
    public let action: BookmarkOperationResultDeleteAction
    public let result: BookmarkDeleteData

    public init(action: BookmarkOperationResultDeleteAction = .delete, result: BookmarkDeleteData) {
        self.action = action
        self.result = result
    }
}

/// Wire values of BookmarkOperationResultDeleteAction.
public enum BookmarkOperationResultDeleteAction: String, Codable, Sendable, CaseIterable {
    case delete = "delete"
}

public struct M1TimeNowSmokeParams: Codable, Sendable {
    public let capability: M1TimeNowSmokeParamsCapability
    public let params: HostTimeNowRequest

    public init(capability: M1TimeNowSmokeParamsCapability = .timeNow, params: HostTimeNowRequest) {
        self.capability = capability
        self.params = params
    }
}

/// Wire values of M1TimeNowSmokeParamsCapability.
public enum M1TimeNowSmokeParamsCapability: String, Codable, Sendable, CaseIterable {
    case timeNow = "time.now"
}

public struct HostTimeNowRequest: Codable, Sendable {
    public let clock: String?
    public let timezone: String?

    public init(clock: String? = nil, timezone: String? = nil) {
        self.clock = clock
        self.timezone = timezone
    }
}

public struct HostTimeNowResponse: Codable, Sendable {
    public let unixMillis: Int64
    public let iso8601: String
    public let timezone: String?

    public init(unixMillis: Int64, iso8601: String, timezone: String? = nil) {
        self.unixMillis = unixMillis
        self.iso8601 = iso8601
        self.timezone = timezone
    }
}

public struct M1CookieGetSmokeParams: Codable, Sendable {
    public let capability: M1CookieGetSmokeParamsCapability
    public let params: HostCookieGetRequest

    public init(capability: M1CookieGetSmokeParamsCapability = .cookieGet, params: HostCookieGetRequest) {
        self.capability = capability
        self.params = params
    }
}

/// Wire values of M1CookieGetSmokeParamsCapability.
public enum M1CookieGetSmokeParamsCapability: String, Codable, Sendable, CaseIterable {
    case cookieGet = "cookie.get"
}

public struct HostCookieGetRequest: Codable, Sendable {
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

public struct HostCookieGetResponse: Codable, Sendable {
    public let cookies: [HostCookieRecord]

    public init(cookies: [HostCookieRecord]) {
        self.cookies = cookies
    }
}

public struct HostCookieRecord: Codable, Sendable {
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

public struct M1HostTimeCompleteParams: Codable, Sendable {
    public let operationId: Int64
    public let result: HostTimeNowResponse

    public init(operationId: Int64, result: HostTimeNowResponse) {
        self.operationId = operationId
        self.result = result
    }
}

public struct BookshelfRemoveParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String

    public init(sourceId: String, bookId: String) {
        self.sourceId = sourceId
        self.bookId = bookId
    }
}

public struct BookshelfRemoveData: Codable, Sendable {
    public let removed: Bool

    public init(removed: Bool) {
        self.removed = removed
    }
}

public struct BookshelfRemoveBatchParams: Codable, Sendable {
    public let targets: [BookshelfRemoveBatchTarget]

    public init(targets: [BookshelfRemoveBatchTarget]) {
        self.targets = targets
    }
}

public struct BookshelfRemoveBatchTarget: Codable, Sendable {
    public let sourceId: String
    public let bookId: String

    public init(sourceId: String, bookId: String) {
        self.sourceId = sourceId
        self.bookId = bookId
    }
}

public struct BookshelfRemoveBatchData: Codable, Sendable {
    public let requestedCount: Int64
    public let uniqueCount: Int64
    public let removedTargets: [BookshelfRemoveBatchTarget]
    public let missingTargets: [BookshelfRemoveBatchTarget]
    public let duplicateTargets: [BookshelfRemoveBatchTarget]

    public init(requestedCount: Int64, uniqueCount: Int64, removedTargets: [BookshelfRemoveBatchTarget], missingTargets: [BookshelfRemoveBatchTarget], duplicateTargets: [BookshelfRemoveBatchTarget]) {
        self.requestedCount = requestedCount
        self.uniqueCount = uniqueCount
        self.removedTargets = removedTargets
        self.missingTargets = missingTargets
        self.duplicateTargets = duplicateTargets
    }
}

public struct MangaProgressGetParams: Codable, Sendable {
    public let kind: MangaProgressGetParamsKind
    public let sourceId: String
    public let bookId: String

    public init(kind: MangaProgressGetParamsKind = .manga, sourceId: String, bookId: String) {
        self.kind = kind
        self.sourceId = sourceId
        self.bookId = bookId
    }
}

/// Wire values of MangaProgressGetParamsKind.
public enum MangaProgressGetParamsKind: String, Codable, Sendable, CaseIterable {
    case manga = "manga"
}

public struct MangaProgressState: Codable, Sendable {
    public let token: MangaProgressToken
    public let location: MangaLocation?

    public init(token: MangaProgressToken, location: MangaLocation?) {
        self.token = token
        self.location = location
    }

    private enum CodingKeys: String, CodingKey {
        case token = "token"
        case location = "location"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        token = try fields.decode(MangaProgressToken.self, forKey: .token)
        location = try fields.decode(MangaLocation?.self, forKey: .location)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(token, forKey: .token)
        try fields.encode(location, forKey: .location)
    }
}

public struct MangaProgressToken: Codable, Sendable {
    public let epoch: Int64
    public let revision: Int64

    public init(epoch: Int64, revision: Int64) {
        self.epoch = epoch
        self.revision = revision
    }
}

public struct MangaLocation: Codable, Sendable {
    public let kind: MangaLocationKind
    public let chapter: MangaChapterIdentity
    public let manifestVersion: String
    public let pageId: String
    public let pageOrdinalFallback: Int64
    public let x: Double
    public let y: Double
    public let progressRevision: Int64

    public init(kind: MangaLocationKind = .manga, chapter: MangaChapterIdentity, manifestVersion: String, pageId: String, pageOrdinalFallback: Int64, x: Double, y: Double, progressRevision: Int64) {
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

/// Wire values of MangaLocationKind.
public enum MangaLocationKind: String, Codable, Sendable, CaseIterable {
    case manga = "manga"
}

public struct MangaProgressUpdateParams: Codable, Sendable {
    public let kind: MangaProgressUpdateParamsKind
    public let location: MangaLocation
    public let expectedEpoch: Int64
    public let expectedRevision: Int64

    public init(kind: MangaProgressUpdateParamsKind = .manga, location: MangaLocation, expectedEpoch: Int64, expectedRevision: Int64) {
        self.kind = kind
        self.location = location
        self.expectedEpoch = expectedEpoch
        self.expectedRevision = expectedRevision
    }
}

/// Wire values of MangaProgressUpdateParamsKind.
public enum MangaProgressUpdateParamsKind: String, Codable, Sendable, CaseIterable {
    case manga = "manga"
}

public enum ReadingProgressGetParams: Codable, Sendable {
    case text(TextReadingProgressGetParams)
    case manga(MangaProgressGetParams)

    private enum CodingKeys: String, CodingKey { case kind }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.kind) ? try fields.decode(String.self, forKey: .kind) : nil
        switch tag {
        case nil: self = .text(try TextReadingProgressGetParams(from: decoder))
        case "manga": self = .manga(try MangaProgressGetParams(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .kind, in: fields, debugDescription: "Unknown ReadingProgressGetParams tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .text(let value): try value.encode(to: encoder)
        case .manga(let value): try value.encode(to: encoder)
        }
    }
}

public enum ReadingProgressUpdateParams: Codable, Sendable {
    case text(TextReadingProgressUpdateParams)
    case manga(MangaProgressUpdateParams)

    private enum CodingKeys: String, CodingKey { case kind }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.kind) ? try fields.decode(String.self, forKey: .kind) : nil
        switch tag {
        case nil: self = .text(try TextReadingProgressUpdateParams(from: decoder))
        case "manga": self = .manga(try MangaProgressUpdateParams(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .kind, in: fields, debugDescription: "Unknown ReadingProgressUpdateParams tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .text(let value): try value.encode(to: encoder)
        case .manga(let value): try value.encode(to: encoder)
        }
    }
}

public struct ReaderM1ErrorEvent: Codable, Sendable {
    public let deliveryId: Int64?
    public let protocolVersion: Int64
    public let requestId: Int64
    public let type: String
    public let error: ReaderM1Error

    public init(deliveryId: Int64? = nil, protocolVersion: Int64, requestId: Int64, type: String, error: ReaderM1Error) {
        self.deliveryId = deliveryId
        self.protocolVersion = protocolVersion
        self.requestId = requestId
        self.type = type
        self.error = error
    }
}

public struct ReaderM1Error: Codable, Sendable {
    public let code: ReaderErrorCode
    public let message: String
    public let retryable: Bool
    public let details: ReaderM1ErrorDetails?

    public init(code: ReaderErrorCode, message: String, retryable: Bool, details: ReaderM1ErrorDetails? = nil) {
        self.code = code
        self.message = message
        self.retryable = retryable
        self.details = details
    }
}

public struct ReaderM1ErrorDetails: Codable, Sendable {
    public let reason: String?
    public let host: ReaderM1HostErrorDetails?

    public init(reason: String? = nil, host: ReaderM1HostErrorDetails? = nil) {
        self.reason = reason
        self.host = host
    }
}

public struct ReaderM1HostErrorDetails: Codable, Sendable {
    public let capability: ReaderHostCapability
    public let operationId: Int64?
    public let requestId: Int64?
    public let diagnostics: HostErrorDiagnostics?

    public init(capability: ReaderHostCapability, operationId: Int64? = nil, requestId: Int64? = nil, diagnostics: HostErrorDiagnostics? = nil) {
        self.capability = capability
        self.operationId = operationId
        self.requestId = requestId
        self.diagnostics = diagnostics
    }
}
