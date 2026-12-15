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

/// Wire values of M2CacheStorageParamsContentScope.
public enum M2CacheStorageParamsContentScope: String, Codable, Sendable, CaseIterable {
    case all = "all"
    case text = "text"
}

public struct M2CacheStorageData: Codable, Sendable {
    public let totalBytes: Int64
    public let retainedBytes: Int64
    public let automaticBytes: Int64
    public let cleanableBytes: Int64
    public let protectedChapters: [M2CacheStorageChapter]
    public let removedChapters: [M2CacheStorageChapter]
    public let hasMore: Bool
    public let cleanupError: String?
    public let removedContentBytes: Int64
    public let completedQueueChapters: [M2CacheStorageChapter]
    public let completedQueueHasMore: Bool

    public init(totalBytes: Int64, retainedBytes: Int64, automaticBytes: Int64, cleanableBytes: Int64, protectedChapters: [M2CacheStorageChapter], removedChapters: [M2CacheStorageChapter], hasMore: Bool, cleanupError: String? = nil, removedContentBytes: Int64, completedQueueChapters: [M2CacheStorageChapter], completedQueueHasMore: Bool) {
        self.totalBytes = totalBytes
        self.retainedBytes = retainedBytes
        self.automaticBytes = automaticBytes
        self.cleanableBytes = cleanableBytes
        self.protectedChapters = protectedChapters
        self.removedChapters = removedChapters
        self.hasMore = hasMore
        self.cleanupError = cleanupError
        self.removedContentBytes = removedContentBytes
        self.completedQueueChapters = completedQueueChapters
        self.completedQueueHasMore = completedQueueHasMore
    }
}

public struct M2CacheStorageCleanupOperationQueryParams: Codable, Sendable {
    public let operationId: String

    public init(operationId: String) {
        self.operationId = operationId
    }
}

public struct M2CacheStorageCleanupOperationReceipt: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64
    public let phase: M2CacheStorageCleanupOperationReceiptPhase
    public let removedChapters: [M2CacheStorageChapter]
    public let remainingChapters: [M2CacheStorageChapter]
    public let removedContentBytes: Int64
    public let pendingHostFiles: [M2CacheStorageCleanupHostFiles]
    public let cleanupError: String?

    public init(operationId: String, sequence: Int64, phase: M2CacheStorageCleanupOperationReceiptPhase, removedChapters: [M2CacheStorageChapter], remainingChapters: [M2CacheStorageChapter], removedContentBytes: Int64, pendingHostFiles: [M2CacheStorageCleanupHostFiles], cleanupError: String? = nil) {
        self.operationId = operationId
        self.sequence = sequence
        self.phase = phase
        self.removedChapters = removedChapters
        self.remainingChapters = remainingChapters
        self.removedContentBytes = removedContentBytes
        self.pendingHostFiles = pendingHostFiles
        self.cleanupError = cleanupError
    }
}

/// Wire values of M2CacheStorageCleanupOperationReceiptPhase.
public enum M2CacheStorageCleanupOperationReceiptPhase: String, Codable, Sendable, CaseIterable {
    case completed = "completed"
    case interrupted = "interrupted"
    case settled = "settled"
}

public struct M2CacheStorageCleanupHostFiles: Codable, Sendable {
    public let chapter: M2CacheStorageChapter
    public let fileTokens: [String]

    public init(chapter: M2CacheStorageChapter, fileTokens: [String]) {
        self.chapter = chapter
        self.fileTokens = fileTokens
    }
}

public struct M2CacheStorageCleanupOperationSettleParams: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64
    public let acknowledgedHostFiles: [M2CacheStorageCleanupHostFiles]

    public init(operationId: String, sequence: Int64, acknowledgedHostFiles: [M2CacheStorageCleanupHostFiles]) {
        self.operationId = operationId
        self.sequence = sequence
        self.acknowledgedHostFiles = acknowledgedHostFiles
    }
}

public struct M2DirectoryViewOpenParamsV2: Codable, Sendable {
    public let bookId: String
    public let collapsedNodeIds: [String]?
    public let query: String?
    public let descending: Bool?
    public let chapterIndex: Int64?
    public let chapterOffsetScalar: Int64?
    public let anchorNodeId: String?
    public let limit: Int64?
    public let sourceId: String

    public init(bookId: String, collapsedNodeIds: [String]? = nil, query: String? = nil, descending: Bool? = nil, chapterIndex: Int64? = nil, chapterOffsetScalar: Int64? = nil, anchorNodeId: String? = nil, limit: Int64? = nil, sourceId: String) {
        self.bookId = bookId
        self.collapsedNodeIds = collapsedNodeIds
        self.query = query
        self.descending = descending
        self.chapterIndex = chapterIndex
        self.chapterOffsetScalar = chapterOffsetScalar
        self.anchorNodeId = anchorNodeId
        self.limit = limit
        self.sourceId = sourceId
    }
}

public struct M2DirectoryViewOpenDataV2: Codable, Sendable {
    public let status: M2DirectoryViewOpenDataV2Status
    public let reason: String?
    public let viewId: String?
    public let navigationRevision: String?
    public let visibleTotal: Int64?
    public let nodes: [M2DirectoryViewNodeV2]?
    public let nextOffset: Int64?
    public let currentVisibleIndex: Int64?
    public let currentAncestorNodeId: String?
    public let anchorVisibleIndex: Int64?
    public let sourceId: String?
    public let bookId: String?
    public let catalogRevision: String?
    public let structureRevision: String?

    public init(status: M2DirectoryViewOpenDataV2Status, reason: String? = nil, viewId: String? = nil, navigationRevision: String? = nil, visibleTotal: Int64? = nil, nodes: [M2DirectoryViewNodeV2]? = nil, nextOffset: Int64? = nil, currentVisibleIndex: Int64? = nil, currentAncestorNodeId: String? = nil, anchorVisibleIndex: Int64? = nil, sourceId: String? = nil, bookId: String? = nil, catalogRevision: String? = nil, structureRevision: String? = nil) {
        self.status = status
        self.reason = reason
        self.viewId = viewId
        self.navigationRevision = navigationRevision
        self.visibleTotal = visibleTotal
        self.nodes = nodes
        self.nextOffset = nextOffset
        self.currentVisibleIndex = currentVisibleIndex
        self.currentAncestorNodeId = currentAncestorNodeId
        self.anchorVisibleIndex = anchorVisibleIndex
        self.sourceId = sourceId
        self.bookId = bookId
        self.catalogRevision = catalogRevision
        self.structureRevision = structureRevision
    }
}

/// Wire values of M2DirectoryViewOpenDataV2Status.
public enum M2DirectoryViewOpenDataV2Status: String, Codable, Sendable, CaseIterable {
    case ready = "ready"
    case unavailable = "unavailable"
}

public struct M2DirectoryViewNodeV2: Codable, Sendable {
    public let displayTitle: String?
    public let contextTitle: String?
    public let isVip: Bool?
    public let isPay: Bool?
    public let parentTitle: String?
    public let readableDescendantCount: Int64?
    public let nodeId: String
    public let parentId: String?
    public let depth: Int64
    public let title: String
    public let kind: M2DirectoryViewNodeV2Kind
    public let chapterIndex: Int64?
    public let chapterOffsetScalar: Int64?
    public let hasChildren: Bool
    public let expanded: Bool

    public init(displayTitle: String? = nil, contextTitle: String? = nil, isVip: Bool? = nil, isPay: Bool? = nil, parentTitle: String? = nil, readableDescendantCount: Int64? = nil, nodeId: String, parentId: String? = nil, depth: Int64, title: String, kind: M2DirectoryViewNodeV2Kind, chapterIndex: Int64? = nil, chapterOffsetScalar: Int64? = nil, hasChildren: Bool, expanded: Bool) {
        self.displayTitle = displayTitle
        self.contextTitle = contextTitle
        self.isVip = isVip
        self.isPay = isPay
        self.parentTitle = parentTitle
        self.readableDescendantCount = readableDescendantCount
        self.nodeId = nodeId
        self.parentId = parentId
        self.depth = depth
        self.title = title
        self.kind = kind
        self.chapterIndex = chapterIndex
        self.chapterOffsetScalar = chapterOffsetScalar
        self.hasChildren = hasChildren
        self.expanded = expanded
    }
}

/// Wire values of M2DirectoryViewNodeV2Kind.
public enum M2DirectoryViewNodeV2Kind: String, Codable, Sendable, CaseIterable {
    case group = "group"
    case target = "target"
    case disabled = "disabled"
}

public struct M2DirectoryViewPageParamsV2: Codable, Sendable {
    public let bookId: String
    public let viewId: String
    public let offset: Int64
    public let limit: Int64
    public let sourceId: String
    public let catalogRevision: String
    public let structureRevision: String

    public init(bookId: String, viewId: String, offset: Int64, limit: Int64, sourceId: String, catalogRevision: String, structureRevision: String) {
        self.bookId = bookId
        self.viewId = viewId
        self.offset = offset
        self.limit = limit
        self.sourceId = sourceId
        self.catalogRevision = catalogRevision
        self.structureRevision = structureRevision
    }
}

public struct M2DirectoryViewPageDataV2: Codable, Sendable {
    public let viewId: String
    public let navigationRevision: String
    public let visibleTotal: Int64
    public let nodes: [M2DirectoryViewNodeV2]
    public let nextOffset: Int64?
    public let sourceId: String
    public let bookId: String
    public let catalogRevision: String
    public let structureRevision: String

    public init(viewId: String, navigationRevision: String, visibleTotal: Int64, nodes: [M2DirectoryViewNodeV2], nextOffset: Int64?, sourceId: String, bookId: String, catalogRevision: String, structureRevision: String) {
        self.viewId = viewId
        self.navigationRevision = navigationRevision
        self.visibleTotal = visibleTotal
        self.nodes = nodes
        self.nextOffset = nextOffset
        self.sourceId = sourceId
        self.bookId = bookId
        self.catalogRevision = catalogRevision
        self.structureRevision = structureRevision
    }

    private enum CodingKeys: String, CodingKey {
        case viewId = "viewId"
        case navigationRevision = "navigationRevision"
        case visibleTotal = "visibleTotal"
        case nodes = "nodes"
        case nextOffset = "nextOffset"
        case sourceId = "sourceId"
        case bookId = "bookId"
        case catalogRevision = "catalogRevision"
        case structureRevision = "structureRevision"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        viewId = try fields.decode(String.self, forKey: .viewId)
        navigationRevision = try fields.decode(String.self, forKey: .navigationRevision)
        visibleTotal = try fields.decode(Int64.self, forKey: .visibleTotal)
        nodes = try fields.decode([M2DirectoryViewNodeV2].self, forKey: .nodes)
        nextOffset = try fields.decode(Int64?.self, forKey: .nextOffset)
        sourceId = try fields.decode(String.self, forKey: .sourceId)
        bookId = try fields.decode(String.self, forKey: .bookId)
        catalogRevision = try fields.decode(String.self, forKey: .catalogRevision)
        structureRevision = try fields.decode(String.self, forKey: .structureRevision)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(viewId, forKey: .viewId)
        try fields.encode(navigationRevision, forKey: .navigationRevision)
        try fields.encode(visibleTotal, forKey: .visibleTotal)
        try fields.encode(nodes, forKey: .nodes)
        try fields.encode(nextOffset, forKey: .nextOffset)
        try fields.encode(sourceId, forKey: .sourceId)
        try fields.encode(bookId, forKey: .bookId)
        try fields.encode(catalogRevision, forKey: .catalogRevision)
        try fields.encode(structureRevision, forKey: .structureRevision)
    }
}

public struct M2DirectoryTargetResolveParamsV2: Codable, Sendable {
    public let bookId: String
    public let viewId: String
    public let nodeId: String
    public let sourceId: String
    public let catalogRevision: String
    public let structureRevision: String

    public init(bookId: String, viewId: String, nodeId: String, sourceId: String, catalogRevision: String, structureRevision: String) {
        self.bookId = bookId
        self.viewId = viewId
        self.nodeId = nodeId
        self.sourceId = sourceId
        self.catalogRevision = catalogRevision
        self.structureRevision = structureRevision
    }
}

public struct M2DirectoryTargetResolveDataV2: Codable, Sendable {
    public let chapterIndex: Int64
    public let chapterOffsetScalar: Int64?
    public let positionScope: M2RemoteContentPositionScope?
    public let sourceId: String
    public let bookId: String
    public let catalogRevision: String
    public let structureRevision: String
    public let kind: M2DirectoryTargetResolveDataV2Kind
    public let viewId: String
    public let nodeId: String
    public let directoryTargetProof: M2DirectoryTargetProof
    public let navigationRevision: String?

    public init(chapterIndex: Int64, chapterOffsetScalar: Int64? = nil, positionScope: M2RemoteContentPositionScope? = nil, sourceId: String, bookId: String, catalogRevision: String, structureRevision: String, kind: M2DirectoryTargetResolveDataV2Kind, viewId: String, nodeId: String, directoryTargetProof: M2DirectoryTargetProof, navigationRevision: String? = nil) {
        self.chapterIndex = chapterIndex
        self.chapterOffsetScalar = chapterOffsetScalar
        self.positionScope = positionScope
        self.sourceId = sourceId
        self.bookId = bookId
        self.catalogRevision = catalogRevision
        self.structureRevision = structureRevision
        self.kind = kind
        self.viewId = viewId
        self.nodeId = nodeId
        self.directoryTargetProof = directoryTargetProof
        self.navigationRevision = navigationRevision
    }
}

public struct M2RemoteContentPositionScope: Codable, Sendable {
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

/// Wire values of M2DirectoryTargetResolveDataV2Kind.
public enum M2DirectoryTargetResolveDataV2Kind: String, Codable, Sendable, CaseIterable {
    case chapterStart = "chapterStart"
    case exact = "exact"
}

public struct M2SourceExportParams: Codable, Sendable {
    public let sourceIds: [String]?
    public let format: M2SourceExportParamsFormat?
    public let encryptKey: String?

    public init(sourceIds: [String]? = nil, format: M2SourceExportParamsFormat? = nil, encryptKey: String? = nil) {
        self.sourceIds = sourceIds
        self.format = format
        self.encryptKey = encryptKey
    }
}

/// Wire values of M2SourceExportParamsFormat.
public enum M2SourceExportParamsFormat: String, Codable, Sendable, CaseIterable {
    case json = "json"
    case encryptedJson = "encrypted-json"
}

public struct M2SourceExportData: Codable, Sendable {
    public let data: String
    public let count: Int64
    public let format: M2SourceExportDataFormat

    public init(data: String, count: Int64, format: M2SourceExportDataFormat) {
        self.data = data
        self.count = count
        self.format = format
    }
}

/// Wire values of M2SourceExportDataFormat.
public enum M2SourceExportDataFormat: String, Codable, Sendable, CaseIterable {
    case json = "json"
    case encryptedJson = "encrypted-json"
}

public struct M2SourceDebugParams: Codable, Sendable {
    public let sourceId: String
    public let key: String?
    public let responses: M2SourceCheckInput?

    public init(sourceId: String, key: String? = nil, responses: M2SourceCheckInput? = nil) {
        self.sourceId = sourceId
        self.key = key
        self.responses = responses
    }
}

public struct M2SourceDebugData: Codable, Sendable {
    public let logs: [M2SourceDebugLog]
    public let finalState: Int64
    public let durationMs: Int64

    public init(logs: [M2SourceDebugLog], finalState: Int64, durationMs: Int64) {
        self.logs = logs
        self.finalState = finalState
        self.durationMs = durationMs
    }
}

public struct M2SourceDebugLog: Codable, Sendable {
    public let state: Int64
    public let msg: String
    public let timestampMs: Int64
    public let step: String?

    public init(state: Int64, msg: String, timestampMs: Int64, step: String? = nil) {
        self.state = state
        self.msg = msg
        self.timestampMs = timestampMs
        self.step = step
    }
}

public struct M2RuleSubListData: Codable, Sendable {
    public let subs: [M2RuleSubData]

    public init(subs: [M2RuleSubData]) {
        self.subs = subs
    }
}

public struct M2RuleSubData: Codable, Sendable {
    public let id: Int64
    public let name: String
    public let url: String
    public let type: Int64
    public let customOrder: Int64
    public let autoUpdate: Bool
    public let update: Int64

    public init(id: Int64, name: String, url: String, type: Int64, customOrder: Int64, autoUpdate: Bool, update: Int64) {
        self.id = id
        self.name = name
        self.url = url
        self.type = type
        self.customOrder = customOrder
        self.autoUpdate = autoUpdate
        self.update = update
    }
}

public struct M2RuleSubPutData: Codable, Sendable {
    public let sub: M2RuleSubData

    public init(sub: M2RuleSubData) {
        self.sub = sub
    }
}

public struct M2RuleSubKeyParams: Codable, Sendable {
    public let id: Int64

    public init(id: Int64) {
        self.id = id
    }
}

public struct M2RuleSubGetData: Codable, Sendable {
    public let sub: M2RuleSubData?

    public init(sub: M2RuleSubData?) {
        self.sub = sub
    }

    private enum CodingKeys: String, CodingKey {
        case sub = "sub"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        sub = try fields.decode(M2RuleSubData?.self, forKey: .sub)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(sub, forKey: .sub)
    }
}

public struct M2RuleSubDeleteData: Codable, Sendable {
    public let id: Int64
    public let deleted: Bool

    public init(id: Int64, deleted: Bool) {
        self.id = id
        self.deleted = deleted
    }
}

public struct M2BookSearchParams: Codable, Sendable {
    public let sourceId: String
    public let searchResponse: String?
    public let searchRequest: M2HostHttpRequest?
    public let source: [String: ReaderM1JSONValue]?
    public let keyword: String?
    public let page: Int64?
    public let pageReceipt: Bool?
    public let expectedSourceVersion: String?

    public init(sourceId: String, searchResponse: String? = nil, searchRequest: M2HostHttpRequest? = nil, source: [String: ReaderM1JSONValue]? = nil, keyword: String? = nil, page: Int64? = nil, pageReceipt: Bool? = nil, expectedSourceVersion: String? = nil) {
        self.sourceId = sourceId
        self.searchResponse = searchResponse
        self.searchRequest = searchRequest
        self.source = source
        self.keyword = keyword
        self.page = page
        self.pageReceipt = pageReceipt
        self.expectedSourceVersion = expectedSourceVersion
    }
}

public struct M2BookSearchData: Codable, Sendable {
    public let searchTiming: M2BookSearchDataSearchTiming?
    public let sourceVersion: String?
    public let sourceId: String
    public let books: [M2BookSearchBookData]
    public let http: M2RemoteHttpDiagnosticsData?
    public let contentKind: M2BookSearchDataContentKind?
    public let pageReceipt: M2BookSearchPageReceiptData?

    public init(searchTiming: M2BookSearchDataSearchTiming? = nil, sourceVersion: String? = nil, sourceId: String, books: [M2BookSearchBookData], http: M2RemoteHttpDiagnosticsData? = nil, contentKind: M2BookSearchDataContentKind? = nil, pageReceipt: M2BookSearchPageReceiptData? = nil) {
        self.searchTiming = searchTiming
        self.sourceVersion = sourceVersion
        self.sourceId = sourceId
        self.books = books
        self.http = http
        self.contentKind = contentKind
        self.pageReceipt = pageReceipt
    }
}

public struct M2BookSearchDataSearchTiming: Codable, Sendable {
    public let kind: M2BookSearchDataSearchTimingKind
    public let durationMs: Int64
    public let measuredAt: Int64
    public let sourceVersion: String

    public init(kind: M2BookSearchDataSearchTimingKind = .search, durationMs: Int64, measuredAt: Int64, sourceVersion: String) {
        self.kind = kind
        self.durationMs = durationMs
        self.measuredAt = measuredAt
        self.sourceVersion = sourceVersion
    }
}

/// Wire values of M2BookSearchDataSearchTimingKind.
public enum M2BookSearchDataSearchTimingKind: String, Codable, Sendable, CaseIterable {
    case search = "search"
}

public struct M2BookSearchBookData: Codable, Sendable {
    public let bookId: String
    public let title: String
    public let authorIdentity: M2BookAuthorIdentityData?
    public let author: String?
    public let coverUrl: String?
    public let intro: String?
    public let tocUrl: String?
    public let kind: String?
    public let lastChapter: String?
    public let wordCount: String?
    public let variables: [String: String]?

    public init(bookId: String, title: String, authorIdentity: M2BookAuthorIdentityData? = nil, author: String? = nil, coverUrl: String? = nil, intro: String? = nil, tocUrl: String? = nil, kind: String? = nil, lastChapter: String? = nil, wordCount: String? = nil, variables: [String: String]? = nil) {
        self.bookId = bookId
        self.title = title
        self.authorIdentity = authorIdentity
        self.author = author
        self.coverUrl = coverUrl
        self.intro = intro
        self.tocUrl = tocUrl
        self.kind = kind
        self.lastChapter = lastChapter
        self.wordCount = wordCount
        self.variables = variables
    }
}

/// Wire values of M2BookSearchDataContentKind.
public enum M2BookSearchDataContentKind: String, Codable, Sendable, CaseIterable {
    case text = "text"
    case manga = "manga"
    case audio = "audio"
}

public struct M2BookSearchPageReceiptData: Codable, Sendable {
    public let sourceId: String
    public let sourceVersion: String?
    public let query: String
    public let requestedPage: Int64
    public let state: M2BookSearchPageReceiptDataState
    public let nextPage: Int64?
    public let requestFingerprint: String?
    public let responseFingerprint: String
    public let candidateFingerprint: String
    public let reason: String?

    public init(sourceId: String, sourceVersion: String? = nil, query: String, requestedPage: Int64, state: M2BookSearchPageReceiptDataState, nextPage: Int64? = nil, requestFingerprint: String? = nil, responseFingerprint: String, candidateFingerprint: String, reason: String? = nil) {
        self.sourceId = sourceId
        self.sourceVersion = sourceVersion
        self.query = query
        self.requestedPage = requestedPage
        self.state = state
        self.nextPage = nextPage
        self.requestFingerprint = requestFingerprint
        self.responseFingerprint = responseFingerprint
        self.candidateFingerprint = candidateFingerprint
        self.reason = reason
    }
}

/// Wire values of M2BookSearchPageReceiptDataState.
public enum M2BookSearchPageReceiptDataState: String, Codable, Sendable, CaseIterable {
    case next = "next"
    case end = "end"
    case unknown = "unknown"
}

public struct M2SearchBookPutParams: Codable, Sendable {
    public let bookUrl: String
    public let origin: String?
    public let originName: String?
    public let type: Int64?
    public let name: String?
    public let author: String?
    public let kind: String?
    public let coverUrl: String?
    public let intro: String?
    public let wordCount: String?
    public let latestChapterTitle: String?
    public let tocUrl: String?
    public let time: Int64?
    public let variable: String?
    public let originOrder: Int64?
    public let chapterWordCountText: String?
    public let chapterWordCount: Int64?
    public let respondTime: Int64?
    public let acquisition: M2BookAcquisitionVerdict?

    public init(bookUrl: String, origin: String? = nil, originName: String? = nil, type: Int64? = nil, name: String? = nil, author: String? = nil, kind: String? = nil, coverUrl: String? = nil, intro: String? = nil, wordCount: String? = nil, latestChapterTitle: String? = nil, tocUrl: String? = nil, time: Int64? = nil, variable: String? = nil, originOrder: Int64? = nil, chapterWordCountText: String? = nil, chapterWordCount: Int64? = nil, respondTime: Int64? = nil, acquisition: M2BookAcquisitionVerdict? = nil) {
        self.bookUrl = bookUrl
        self.origin = origin
        self.originName = originName
        self.type = type
        self.name = name
        self.author = author
        self.kind = kind
        self.coverUrl = coverUrl
        self.intro = intro
        self.wordCount = wordCount
        self.latestChapterTitle = latestChapterTitle
        self.tocUrl = tocUrl
        self.time = time
        self.variable = variable
        self.originOrder = originOrder
        self.chapterWordCountText = chapterWordCountText
        self.chapterWordCount = chapterWordCount
        self.respondTime = respondTime
        self.acquisition = acquisition
    }
}

public enum M2BookAcquisitionVerdict: Codable, Sendable {
    case v1(M2BookAcquisitionVerdictV1)
    case v2(M2BookAcquisitionVerdictV2)

    private enum CodingKeys: String, CodingKey { case schemaVersion }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.schemaVersion) ? try fields.decode(Int64.self, forKey: .schemaVersion) : nil
        switch tag {
        case 1: self = .v1(try M2BookAcquisitionVerdictV1(from: decoder))
        case 2: self = .v2(try M2BookAcquisitionVerdictV2(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .schemaVersion, in: fields, debugDescription: "Unknown M2BookAcquisitionVerdict tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .v1(let value): try value.encode(to: encoder)
        case .v2(let value): try value.encode(to: encoder)
        }
    }
}

public struct M2BookAcquisitionVerdictV1: Codable, Sendable {
    public let schemaVersion: M2BookAcquisitionVerdictV1SchemaVersion
    public let sourceVersion: String
    public let stage: M2BookAcquisitionVerdictV1Stage
    public let checkedAt: Int64
    public let chapterUrl: String?
    public let message: String?

    public init(schemaVersion: M2BookAcquisitionVerdictV1SchemaVersion = .v1, sourceVersion: String, stage: M2BookAcquisitionVerdictV1Stage, checkedAt: Int64, chapterUrl: String? = nil, message: String? = nil) {
        self.schemaVersion = schemaVersion
        self.sourceVersion = sourceVersion
        self.stage = stage
        self.checkedAt = checkedAt
        self.chapterUrl = chapterUrl
        self.message = message
    }
}

public struct M2BookAcquisitionVerdictV2: Codable, Sendable {
    public let schemaVersion: M2BookAcquisitionVerdictV2SchemaVersion
    public let sourceVersion: String
    public let stage: M2BookAcquisitionVerdictV2Stage
    public let checkedAt: Int64
    public let catalogVersion: String?
    public let contextVersion: String?
    public let chapterIndex: Int64?
    public let chapterUrl: String?
    public let bodyVersion: String?
    public let processingVersion: String?
    public let contentVersion: String?
    public let projectionVersion: String?
    public let failureStage: M2BookAcquisitionVerdictV2FailureStage?
    public let failureCategory: M2BookAcquisitionVerdictV2FailureCategory?
    public let message: String?

    public init(schemaVersion: M2BookAcquisitionVerdictV2SchemaVersion = .v2, sourceVersion: String, stage: M2BookAcquisitionVerdictV2Stage, checkedAt: Int64, catalogVersion: String? = nil, contextVersion: String? = nil, chapterIndex: Int64? = nil, chapterUrl: String? = nil, bodyVersion: String? = nil, processingVersion: String? = nil, contentVersion: String? = nil, projectionVersion: String? = nil, failureStage: M2BookAcquisitionVerdictV2FailureStage? = nil, failureCategory: M2BookAcquisitionVerdictV2FailureCategory? = nil, message: String? = nil) {
        self.schemaVersion = schemaVersion
        self.sourceVersion = sourceVersion
        self.stage = stage
        self.checkedAt = checkedAt
        self.catalogVersion = catalogVersion
        self.contextVersion = contextVersion
        self.chapterIndex = chapterIndex
        self.chapterUrl = chapterUrl
        self.bodyVersion = bodyVersion
        self.processingVersion = processingVersion
        self.contentVersion = contentVersion
        self.projectionVersion = projectionVersion
        self.failureStage = failureStage
        self.failureCategory = failureCategory
        self.message = message
    }
}

public enum M2BookAcquisitionVerdictV1SchemaVersion: Int64, Codable, Sendable, CaseIterable {
    case v1 = 1
}

/// Wire values of M2BookAcquisitionVerdictV1Stage.
public enum M2BookAcquisitionVerdictV1Stage: String, Codable, Sendable, CaseIterable {
    case readable = "readable"
    case failed = "failed"
}

public enum M2BookAcquisitionVerdictV2SchemaVersion: Int64, Codable, Sendable, CaseIterable {
    case v2 = 2
}

/// Wire values of M2BookAcquisitionVerdictV2Stage.
public enum M2BookAcquisitionVerdictV2Stage: String, Codable, Sendable, CaseIterable {
    case readable = "readable"
    case failed = "failed"
}

/// Wire values of M2BookAcquisitionVerdictV2FailureStage.
public enum M2BookAcquisitionVerdictV2FailureStage: String, Codable, Sendable, CaseIterable {
    case detail = "detail"
    case catalog = "catalog"
    case chapter = "chapter"
    case refresh = "refresh"
}

/// Wire values of M2BookAcquisitionVerdictV2FailureCategory.
public enum M2BookAcquisitionVerdictV2FailureCategory: String, Codable, Sendable, CaseIterable {
    case cacheMissing = "CACHE_MISSING"
    case cacheDerivedCorrupt = "CACHE_DERIVED_CORRUPT"
    case storageFailure = "STORAGE_FAILURE"
    case cancelled = "CANCELLED"
    case identityMismatch = "IDENTITY_MISMATCH"
    case sourceVersionChanged = "SOURCE_VERSION_CHANGED"
    case sourceHttpFailed = "SOURCE_HTTP_FAILED"
    case sourceResponseFormat = "SOURCE_RESPONSE_FORMAT"
    case sourceRuleFailed = "SOURCE_RULE_FAILED"
    case sourceTocEmpty = "SOURCE_TOC_EMPTY"
    case sourceContentEmpty = "SOURCE_CONTENT_EMPTY"
    case positionContextStale = "POSITION_CONTEXT_STALE"
    case networkEnvironment = "NETWORK_ENVIRONMENT"
}

public struct M2SearchBookPutData: Codable, Sendable {
    public let book: M2SearchBookData

    public init(book: M2SearchBookData) {
        self.book = book
    }
}

public struct M2SearchBookData: Codable, Sendable {
    public let bookUrl: String
    public let origin: String
    public let originName: String
    public let type: Int64
    public let name: String
    public let author: String
    public let kind: String?
    public let coverUrl: String?
    public let intro: String?
    public let wordCount: String?
    public let latestChapterTitle: String?
    public let tocUrl: String
    public let time: Int64
    public let variable: String?
    public let originOrder: Int64
    public let chapterWordCountText: String?
    public let chapterWordCount: Int64
    public let respondTime: Int64
    public let acquisition: M2BookAcquisitionVerdict?
    public let relationKey: String?
    public let relationRevision: String?

    public init(bookUrl: String, origin: String, originName: String, type: Int64, name: String, author: String, kind: String? = nil, coverUrl: String? = nil, intro: String? = nil, wordCount: String? = nil, latestChapterTitle: String? = nil, tocUrl: String, time: Int64, variable: String? = nil, originOrder: Int64, chapterWordCountText: String? = nil, chapterWordCount: Int64, respondTime: Int64, acquisition: M2BookAcquisitionVerdict? = nil, relationKey: String? = nil, relationRevision: String? = nil) {
        self.bookUrl = bookUrl
        self.origin = origin
        self.originName = originName
        self.type = type
        self.name = name
        self.author = author
        self.kind = kind
        self.coverUrl = coverUrl
        self.intro = intro
        self.wordCount = wordCount
        self.latestChapterTitle = latestChapterTitle
        self.tocUrl = tocUrl
        self.time = time
        self.variable = variable
        self.originOrder = originOrder
        self.chapterWordCountText = chapterWordCountText
        self.chapterWordCount = chapterWordCount
        self.respondTime = respondTime
        self.acquisition = acquisition
        self.relationKey = relationKey
        self.relationRevision = relationRevision
    }
}

public struct M2SearchBookKeyParams: Codable, Sendable {
    public let bookUrl: String
    public let origin: String?

    public init(bookUrl: String, origin: String? = nil) {
        self.bookUrl = bookUrl
        self.origin = origin
    }
}

public struct M2SearchBookGetData: Codable, Sendable {
    public let book: M2SearchBookData?

    public init(book: M2SearchBookData?) {
        self.book = book
    }

    private enum CodingKeys: String, CodingKey {
        case book = "book"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        book = try fields.decode(M2SearchBookData?.self, forKey: .book)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(book, forKey: .book)
    }
}

public struct M2SearchBookBatchGetParams: Codable, Sendable {
    public let identities: [M2SearchBookIdentity]

    public init(identities: [M2SearchBookIdentity]) {
        self.identities = identities
    }
}

public struct M2SearchBookIdentity: Codable, Sendable {
    public let sourceId: String
    public let bookId: String

    public init(sourceId: String, bookId: String) {
        self.sourceId = sourceId
        self.bookId = bookId
    }
}

public struct M2SearchBookBatchGetData: Codable, Sendable {
    public let books: [M2SearchBookData]
    public let missing: [M2SearchBookIdentity]
    public let sourceVersions: [M2SearchBookSourceVersion]
    public let snapshotRevision: String
    public let complete: Bool

    public init(books: [M2SearchBookData], missing: [M2SearchBookIdentity], sourceVersions: [M2SearchBookSourceVersion], snapshotRevision: String, complete: Bool) {
        self.books = books
        self.missing = missing
        self.sourceVersions = sourceVersions
        self.snapshotRevision = snapshotRevision
        self.complete = complete
    }
}

public struct M2SearchBookSourceVersion: Codable, Sendable {
    public let sourceId: String
    public let sourceVersion: String
    public let enabled: Bool

    public init(sourceId: String, sourceVersion: String, enabled: Bool) {
        self.sourceId = sourceId
        self.sourceVersion = sourceVersion
        self.enabled = enabled
    }
}

public struct M2SearchBookRelatedParams: Codable, Sendable {
    public let mode: M2SearchBookRelatedParamsMode?
    public let identity: M2SearchBookIdentity?
    public let name: String?
    public let author: String?
    public let limit: Int64?
    public let cursor: String?

    public init(mode: M2SearchBookRelatedParamsMode? = nil, identity: M2SearchBookIdentity? = nil, name: String? = nil, author: String? = nil, limit: Int64? = nil, cursor: String? = nil) {
        self.mode = mode
        self.identity = identity
        self.name = name
        self.author = author
        self.limit = limit
        self.cursor = cursor
    }
}

/// Wire values of M2SearchBookRelatedParamsMode.
public enum M2SearchBookRelatedParamsMode: String, Codable, Sendable, CaseIterable {
    case mangaCandidates = "mangaCandidates"
}

public struct M2SearchBookRelatedData: Codable, Sendable {
    public let books: [M2SearchBookData]
    public let sourceVersions: [M2SearchBookSourceVersion]
    public let snapshotRevision: String
    public let complete: Bool
    public let nextCursor: String?

    public init(books: [M2SearchBookData], sourceVersions: [M2SearchBookSourceVersion], snapshotRevision: String, complete: Bool, nextCursor: String? = nil) {
        self.books = books
        self.sourceVersions = sourceVersions
        self.snapshotRevision = snapshotRevision
        self.complete = complete
        self.nextCursor = nextCursor
    }
}

public struct M2SearchBookDeleteData: Codable, Sendable {
    public let bookUrl: String
    public let deleted: Bool

    public init(bookUrl: String, deleted: Bool) {
        self.bookUrl = bookUrl
        self.deleted = deleted
    }
}

public struct M2SearchBookListParams: Codable, Sendable {
    public let origin: String?

    public init(origin: String? = nil) {
        self.origin = origin
    }
}

public struct M2SearchBookListData: Codable, Sendable {
    public let books: [M2SearchBookData]

    public init(books: [M2SearchBookData]) {
        self.books = books
    }
}

public struct M2SearchHistoryListParams: Codable, Sendable {
    public let limit: Int64?

    public init(limit: Int64? = nil) {
        self.limit = limit
    }
}

public struct M2SearchHistoryListData: Codable, Sendable {
    public let keywords: [String]
    public let count: Int64

    public init(keywords: [String], count: Int64) {
        self.keywords = keywords
        self.count = count
    }
}

public struct M2SearchHistoryAddParams: Codable, Sendable {
    public let keyword: String

    public init(keyword: String) {
        self.keyword = keyword
    }
}

public struct M2SearchHistoryAddData: Codable, Sendable {
    public let added: Bool
    public let keyword: String

    public init(added: Bool, keyword: String) {
        self.added = added
        self.keyword = keyword
    }
}

public struct M2SearchHistoryClearParams: Codable, Sendable {
    public init() {
    }
}

public struct M2SearchHistoryClearData: Codable, Sendable {
    public let cleared: Int64

    public init(cleared: Int64) {
        self.cleared = cleared
    }
}

public struct M2SearchKeywordKeyParams: Codable, Sendable {
    public let word: String

    public init(word: String) {
        self.word = word
    }
}

public struct M2SearchKeywordDeleteData: Codable, Sendable {
    public let word: String
    public let deleted: Bool

    public init(word: String, deleted: Bool) {
        self.word = word
        self.deleted = deleted
    }
}

public struct M2ReadingPreparationParams: Codable, Sendable {
    public let action: M2ReadingPreparationParamsAction
    public let sourceId: String?
    public let bookId: String?
    public let reason: M2ReadingPreparationParamsReason?
    public let revision: Int64?
    public let blockReason: String?
    public let pendingAdd: [String: ReaderM1JSONValue]?
    public let offset: Int64?
    public let limit: Int64?

    public init(action: M2ReadingPreparationParamsAction, sourceId: String? = nil, bookId: String? = nil, reason: M2ReadingPreparationParamsReason? = nil, revision: Int64? = nil, blockReason: String? = nil, pendingAdd: [String: ReaderM1JSONValue]? = nil, offset: Int64? = nil, limit: Int64? = nil) {
        self.action = action
        self.sourceId = sourceId
        self.bookId = bookId
        self.reason = reason
        self.revision = revision
        self.blockReason = blockReason
        self.pendingAdd = pendingAdd
        self.offset = offset
        self.limit = limit
    }
}

/// Wire values of M2ReadingPreparationParamsAction.
public enum M2ReadingPreparationParamsAction: String, Codable, Sendable, CaseIterable {
    case begin = "begin"
    case list = "list"
    case status = "status"
    case pause = "pause"
    case resume = "resume"
    case cancel = "cancel"
    case block = "block"
}

/// Wire values of M2ReadingPreparationParamsReason.
public enum M2ReadingPreparationParamsReason: String, Codable, Sendable, CaseIterable {
    case add = "add"
    case read = "read"
    case download = "download"
}

public struct M2ReadingPreparationData: Codable, Sendable {
    public let intents: [M2ReadingPreparationIntent]
    public let total: Int64?
    public let issues: [M2ReadingPreparationIssue]?

    public init(intents: [M2ReadingPreparationIntent], total: Int64? = nil, issues: [M2ReadingPreparationIssue]? = nil) {
        self.intents = intents
        self.total = total
        self.issues = issues
    }
}

public struct M2ReadingPreparationIntent: Codable, Sendable {
    public let schemaVersion: Int64
    public let sourceId: String
    public let bookId: String
    public let revision: Int64
    public let sourceVersion: String
    public let reason: String
    public let state: String
    public let updatedAt: Int64
    public let blockReason: String?
    public let pendingAdd: M2BookshelfAddParams?
    public let entryChapterIndex: Int64?

    public init(schemaVersion: Int64, sourceId: String, bookId: String, revision: Int64, sourceVersion: String, reason: String, state: String, updatedAt: Int64, blockReason: String? = nil, pendingAdd: M2BookshelfAddParams? = nil, entryChapterIndex: Int64? = nil) {
        self.schemaVersion = schemaVersion
        self.sourceId = sourceId
        self.bookId = bookId
        self.revision = revision
        self.sourceVersion = sourceVersion
        self.reason = reason
        self.state = state
        self.updatedAt = updatedAt
        self.blockReason = blockReason
        self.pendingAdd = pendingAdd
        self.entryChapterIndex = entryChapterIndex
    }
}

public struct M2BookshelfAddParams: Codable, Sendable {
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
    public let mangaFirstImage: M2MangaFirstImageReceipt?
    public let preparationRevision: Int64?
    public let requireReadable: Bool?

    public init(sourceId: String, bookId: String, title: String, author: String, coverUrl: String? = nil, intro: String? = nil, kind: String? = nil, lastChapter: String? = nil, group: String? = nil, sortIndex: Int64? = nil, mangaFirstImage: M2MangaFirstImageReceipt? = nil, preparationRevision: Int64? = nil, requireReadable: Bool? = nil) {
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

public struct M2MangaFirstImageReceipt: Codable, Sendable {
    public let chapter: M2MangaChapterIdentity
    public let chapterIndex: Int64
    public let width: Int64
    public let height: Int64
    public let manifestVersion: String
    public let sourceRuleVersion: String
    public let decodeRevision: String
    public let pageId: String
    public let resourceRef: String
    public let imageRevision: String

    public init(chapter: M2MangaChapterIdentity, chapterIndex: Int64, width: Int64, height: Int64, manifestVersion: String, sourceRuleVersion: String, decodeRevision: String, pageId: String, resourceRef: String, imageRevision: String) {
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

public struct M2ReadingPreparationIssue: Codable, Sendable {
    public let sourceId: String?
    public let bookId: String?
    public let reason: String?

    public init(sourceId: String? = nil, bookId: String? = nil, reason: String? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.reason = reason
    }
}

public struct M2ReadingEntryPrepareParams: Codable, Sendable {
    public let localSourcePath: String?
    public let chapterIndex: Int64?
    public let sourceId: String
    public let bookId: String
    public let neighborOffset: Int64

    public init(localSourcePath: String? = nil, chapterIndex: Int64? = nil, sourceId: String, bookId: String, neighborOffset: Int64) {
        self.localSourcePath = localSourcePath
        self.chapterIndex = chapterIndex
        self.sourceId = sourceId
        self.bookId = bookId
        self.neighborOffset = neighborOffset
    }
}

public struct M2ReadingEntryPrepareData: Codable, Sendable {
    public let kind: String
    public let reason: String
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64?
    public let imagePresentationChanged: Bool?
    public let pendingRestore: M2LocalPositionPendingRestoreData?

    public init(kind: String, reason: String, sourceId: String, bookId: String, chapterIndex: Int64?, imagePresentationChanged: Bool? = nil, pendingRestore: M2LocalPositionPendingRestoreData? = nil) {
        self.kind = kind
        self.reason = reason
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.imagePresentationChanged = imagePresentationChanged
        self.pendingRestore = pendingRestore
    }

    private enum CodingKeys: String, CodingKey {
        case kind = "kind"
        case reason = "reason"
        case sourceId = "sourceId"
        case bookId = "bookId"
        case chapterIndex = "chapterIndex"
        case imagePresentationChanged = "imagePresentationChanged"
        case pendingRestore = "pendingRestore"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        kind = try fields.decode(String.self, forKey: .kind)
        reason = try fields.decode(String.self, forKey: .reason)
        sourceId = try fields.decode(String.self, forKey: .sourceId)
        bookId = try fields.decode(String.self, forKey: .bookId)
        chapterIndex = try fields.decode(Int64?.self, forKey: .chapterIndex)
        imagePresentationChanged = try fields.decodeIfPresent(Bool.self, forKey: .imagePresentationChanged)
        pendingRestore = try fields.decodeIfPresent(M2LocalPositionPendingRestoreData.self, forKey: .pendingRestore)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(kind, forKey: .kind)
        try fields.encode(reason, forKey: .reason)
        try fields.encode(sourceId, forKey: .sourceId)
        try fields.encode(bookId, forKey: .bookId)
        try fields.encode(chapterIndex, forKey: .chapterIndex)
        try fields.encodeIfPresent(imagePresentationChanged, forKey: .imagePresentationChanged)
        try fields.encodeIfPresent(pendingRestore, forKey: .pendingRestore)
    }
}

public struct M2LocalPositionPendingRestoreData: Codable, Sendable {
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

public struct M2RulesMutationApplyParams: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64
    public let mutation: M2RulesMutation

    public init(operationId: String, sequence: Int64, mutation: M2RulesMutation) {
        self.operationId = operationId
        self.sequence = sequence
        self.mutation = mutation
    }
}

public enum M2RulesMutation: Codable, Sendable {
    case ruleSubPut(M2RulesMutationRuleSubPut)
    case ruleSubDelete(M2RulesMutationRuleSubDelete)
    case sourceImport(M2RulesMutationSourceImport)
    case sourceUpdate(M2RulesMutationSourceUpdate)
    case sourceDelete(M2RulesMutationSourceDelete)
    case ruleSubUpdateApplyV1(M2RulesMutationRuleSubUpdateApplyV1)
    case sourceGroupMutate(M2RulesMutationSourceGroupMutate)
    case sourceImportGrouped(M2RulesMutationSourceImportGrouped)

    private enum CodingKeys: String, CodingKey { case method }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.method) ? try fields.decode(String.self, forKey: .method) : nil
        switch tag {
        case "rule-sub.put": self = .ruleSubPut(try M2RulesMutationRuleSubPut(from: decoder))
        case "rule-sub.delete": self = .ruleSubDelete(try M2RulesMutationRuleSubDelete(from: decoder))
        case "source.import": self = .sourceImport(try M2RulesMutationSourceImport(from: decoder))
        case "source.update": self = .sourceUpdate(try M2RulesMutationSourceUpdate(from: decoder))
        case "source.delete": self = .sourceDelete(try M2RulesMutationSourceDelete(from: decoder))
        case "rule-sub.update.apply.v1": self = .ruleSubUpdateApplyV1(try M2RulesMutationRuleSubUpdateApplyV1(from: decoder))
        case "source.group.mutate": self = .sourceGroupMutate(try M2RulesMutationSourceGroupMutate(from: decoder))
        case "source.import.grouped": self = .sourceImportGrouped(try M2RulesMutationSourceImportGrouped(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .method, in: fields, debugDescription: "Unknown M2RulesMutation tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .ruleSubPut(let value): try value.encode(to: encoder)
        case .ruleSubDelete(let value): try value.encode(to: encoder)
        case .sourceImport(let value): try value.encode(to: encoder)
        case .sourceUpdate(let value): try value.encode(to: encoder)
        case .sourceDelete(let value): try value.encode(to: encoder)
        case .ruleSubUpdateApplyV1(let value): try value.encode(to: encoder)
        case .sourceGroupMutate(let value): try value.encode(to: encoder)
        case .sourceImportGrouped(let value): try value.encode(to: encoder)
        }
    }
}

public struct M2RulesMutationRuleSubPut: Codable, Sendable {
    public let method: M2RulesMutationRuleSubPutMethod
    public let params: M2RuleSubPutParams

    public init(method: M2RulesMutationRuleSubPutMethod = .ruleSubPut, params: M2RuleSubPutParams) {
        self.method = method
        self.params = params
    }
}

public struct M2RulesMutationRuleSubDelete: Codable, Sendable {
    public let method: M2RulesMutationRuleSubDeleteMethod
    public let params: M2RuleSubKeyParams

    public init(method: M2RulesMutationRuleSubDeleteMethod = .ruleSubDelete, params: M2RuleSubKeyParams) {
        self.method = method
        self.params = params
    }
}

public struct M2RulesMutationSourceImport: Codable, Sendable {
    public let method: M2RulesMutationSourceImportMethod
    public let params: M2SourceImportParams

    public init(method: M2RulesMutationSourceImportMethod = .sourceImport, params: M2SourceImportParams) {
        self.method = method
        self.params = params
    }
}

public struct M2RulesMutationSourceUpdate: Codable, Sendable {
    public let method: M2RulesMutationSourceUpdateMethod
    public let params: M2SourceUpdateParams

    public init(method: M2RulesMutationSourceUpdateMethod = .sourceUpdate, params: M2SourceUpdateParams) {
        self.method = method
        self.params = params
    }
}

public struct M2RulesMutationSourceDelete: Codable, Sendable {
    public let method: M2RulesMutationSourceDeleteMethod
    public let params: M2SourceDeleteParams

    public init(method: M2RulesMutationSourceDeleteMethod = .sourceDelete, params: M2SourceDeleteParams) {
        self.method = method
        self.params = params
    }
}

public struct M2RulesMutationRuleSubUpdateApplyV1: Codable, Sendable {
    public let method: M2RulesMutationRuleSubUpdateApplyV1Method
    public let params: M2RuleSubUpdateApplyParams

    public init(method: M2RulesMutationRuleSubUpdateApplyV1Method = .ruleSubUpdateApplyV1, params: M2RuleSubUpdateApplyParams) {
        self.method = method
        self.params = params
    }
}

public struct M2RulesMutationSourceGroupMutate: Codable, Sendable {
    public let method: M2RulesMutationSourceGroupMutateMethod
    public let params: M2SourceGroupMutateParams

    public init(method: M2RulesMutationSourceGroupMutateMethod = .sourceGroupMutate, params: M2SourceGroupMutateParams) {
        self.method = method
        self.params = params
    }
}

public struct M2RulesMutationSourceImportGrouped: Codable, Sendable {
    public let method: M2RulesMutationSourceImportGroupedMethod
    public let params: M2SourceGroupedImportParams

    public init(method: M2RulesMutationSourceImportGroupedMethod = .sourceImportGrouped, params: M2SourceGroupedImportParams) {
        self.method = method
        self.params = params
    }
}

/// Wire values of M2RulesMutationRuleSubPutMethod.
public enum M2RulesMutationRuleSubPutMethod: String, Codable, Sendable, CaseIterable {
    case ruleSubPut = "rule-sub.put"
}

/// Wire values of M2RulesMutationRuleSubDeleteMethod.
public enum M2RulesMutationRuleSubDeleteMethod: String, Codable, Sendable, CaseIterable {
    case ruleSubDelete = "rule-sub.delete"
}

/// Wire values of M2RulesMutationSourceImportMethod.
public enum M2RulesMutationSourceImportMethod: String, Codable, Sendable, CaseIterable {
    case sourceImport = "source.import"
}

/// Wire values of M2RulesMutationSourceUpdateMethod.
public enum M2RulesMutationSourceUpdateMethod: String, Codable, Sendable, CaseIterable {
    case sourceUpdate = "source.update"
}

/// Wire values of M2RulesMutationSourceDeleteMethod.
public enum M2RulesMutationSourceDeleteMethod: String, Codable, Sendable, CaseIterable {
    case sourceDelete = "source.delete"
}

/// Wire values of M2RulesMutationRuleSubUpdateApplyV1Method.
public enum M2RulesMutationRuleSubUpdateApplyV1Method: String, Codable, Sendable, CaseIterable {
    case ruleSubUpdateApplyV1 = "rule-sub.update.apply.v1"
}

public struct M2RuleSubUpdateApplyParams: Codable, Sendable {
    public let planId: String
    public let sourceIds: [String]
    public let targetKind: M2RuleSubUpdateApplyParamsTargetKind?

    public init(planId: String, sourceIds: [String], targetKind: M2RuleSubUpdateApplyParamsTargetKind? = nil) {
        self.planId = planId
        self.sourceIds = sourceIds
        self.targetKind = targetKind
    }
}

/// Wire values of M2RuleSubUpdateApplyParamsTargetKind.
public enum M2RuleSubUpdateApplyParamsTargetKind: String, Codable, Sendable, CaseIterable {
    case bookSource = "bookSource"
    case replaceRule = "replaceRule"
    case rss = "rss"
}

/// Wire values of M2RulesMutationSourceGroupMutateMethod.
public enum M2RulesMutationSourceGroupMutateMethod: String, Codable, Sendable, CaseIterable {
    case sourceGroupMutate = "source.group.mutate"
}

public struct M2SourceGroupMutateParams: Codable, Sendable {
    public let expectedRevision: Int64
    public let action: M2SourceGroupMutateParamsAction
    public let groupId: String?
    public let name: String?
    public let targetGroupId: String?
    public let sourceIds: [String]?

    public init(expectedRevision: Int64, action: M2SourceGroupMutateParamsAction, groupId: String? = nil, name: String? = nil, targetGroupId: String? = nil, sourceIds: [String]? = nil) {
        self.expectedRevision = expectedRevision
        self.action = action
        self.groupId = groupId
        self.name = name
        self.targetGroupId = targetGroupId
        self.sourceIds = sourceIds
    }
}

/// Wire values of M2SourceGroupMutateParamsAction.
public enum M2SourceGroupMutateParamsAction: String, Codable, Sendable, CaseIterable {
    case create = "create"
    case rename = "rename"
    case delete = "delete"
    case assign = "assign"
}

/// Wire values of M2RulesMutationSourceImportGroupedMethod.
public enum M2RulesMutationSourceImportGroupedMethod: String, Codable, Sendable, CaseIterable {
    case sourceImportGrouped = "source.import.grouped"
}

public struct M2SourceGroupedImportParams: Codable, Sendable {
    public let expectedRevision: Int64
    public let strategy: M2SourceGroupedImportParamsStrategy
    public let targetGroupId: String?
    public let targetGroupName: String?
    public let items: [M2SourceImportParams]

    public init(expectedRevision: Int64, strategy: M2SourceGroupedImportParamsStrategy, targetGroupId: String? = nil, targetGroupName: String? = nil, items: [M2SourceImportParams]) {
        self.expectedRevision = expectedRevision
        self.strategy = strategy
        self.targetGroupId = targetGroupId
        self.targetGroupName = targetGroupName
        self.items = items
    }
}

/// Wire values of M2SourceGroupedImportParamsStrategy.
public enum M2SourceGroupedImportParamsStrategy: String, Codable, Sendable, CaseIterable {
    case preserve = "preserve"
    case fill = "fill"
    case all = "all"
}

public enum M2RulesMutationReceipt: Codable, Sendable {
    case sourceImport(M2RulesMutationReceiptSourceImport)
    case sourceUpdate(M2RulesMutationReceiptSourceUpdate)
    case sourceDelete(M2RulesMutationReceiptSourceDelete)
    case sourceGroupMutate(M2RulesMutationReceiptSourceGroupMutate)
    case sourceImportGrouped(M2RulesMutationReceiptSourceImportGrouped)
    case ruleSubPut(M2RulesMutationReceiptRuleSubPut)
    case ruleSubDelete(M2RulesMutationReceiptRuleSubDelete)
    case ruleSubUpdateApplyV1(M2RulesMutationReceiptRuleSubUpdateApplyV1)
    case rejected(M2RulesMutationReceiptRejected)

    private enum CodingKeys: String, CodingKey { case method, outcome }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let method = try fields.decodeIfPresent(String.self, forKey: .method)
        let outcome = try fields.decodeIfPresent(String.self, forKey: .outcome)
        let matches = [
            method == "source.import" && outcome == "applied",
            method == "source.update" && outcome == "applied",
            method == "source.delete" && outcome == "applied",
            method == "source.group.mutate" && outcome == "applied",
            method == "source.import.grouped" && outcome == "applied",
            method == "rule-sub.put" && outcome == "applied",
            method == "rule-sub.delete" && outcome == "applied",
            method == "rule-sub.update.apply.v1" && outcome == "applied",
            outcome == "rejected",
        ]
        guard matches.filter({ $0 }).count == 1, let index = matches.firstIndex(of: true) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown or ambiguous M2RulesMutationReceipt variant"))
        }
        switch index {
        case 0: self = .sourceImport(try M2RulesMutationReceiptSourceImport(from: decoder))
        case 1: self = .sourceUpdate(try M2RulesMutationReceiptSourceUpdate(from: decoder))
        case 2: self = .sourceDelete(try M2RulesMutationReceiptSourceDelete(from: decoder))
        case 3: self = .sourceGroupMutate(try M2RulesMutationReceiptSourceGroupMutate(from: decoder))
        case 4: self = .sourceImportGrouped(try M2RulesMutationReceiptSourceImportGrouped(from: decoder))
        case 5: self = .ruleSubPut(try M2RulesMutationReceiptRuleSubPut(from: decoder))
        case 6: self = .ruleSubDelete(try M2RulesMutationReceiptRuleSubDelete(from: decoder))
        case 7: self = .ruleSubUpdateApplyV1(try M2RulesMutationReceiptRuleSubUpdateApplyV1(from: decoder))
        case 8: self = .rejected(try M2RulesMutationReceiptRejected(from: decoder))
        default:
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown M2RulesMutationReceipt variant index"))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .sourceImport(let value): try value.encode(to: encoder)
        case .sourceUpdate(let value): try value.encode(to: encoder)
        case .sourceDelete(let value): try value.encode(to: encoder)
        case .sourceGroupMutate(let value): try value.encode(to: encoder)
        case .sourceImportGrouped(let value): try value.encode(to: encoder)
        case .ruleSubPut(let value): try value.encode(to: encoder)
        case .ruleSubDelete(let value): try value.encode(to: encoder)
        case .ruleSubUpdateApplyV1(let value): try value.encode(to: encoder)
        case .rejected(let value): try value.encode(to: encoder)
        }
    }
}

public struct M2RulesMutationReceiptSourceImport: Codable, Sendable {
    public let binding: M2RulesMutationBinding
    public let ackFingerprint: String
    public let method: M2RulesMutationReceiptSourceImportMethod
    public let outcome: M2RulesMutationReceiptSourceImportOutcome
    public let data: M2SourceImportData

    public init(binding: M2RulesMutationBinding, ackFingerprint: String, method: M2RulesMutationReceiptSourceImportMethod = .sourceImport, outcome: M2RulesMutationReceiptSourceImportOutcome = .applied, data: M2SourceImportData) {
        self.binding = binding
        self.ackFingerprint = ackFingerprint
        self.method = method
        self.outcome = outcome
        self.data = data
    }
}

public struct M2RulesMutationReceiptSourceUpdate: Codable, Sendable {
    public let binding: M2RulesMutationBinding
    public let ackFingerprint: String
    public let method: M2RulesMutationReceiptSourceUpdateMethod
    public let outcome: M2RulesMutationReceiptSourceUpdateOutcome
    public let data: M2SourceUpdateData

    public init(binding: M2RulesMutationBinding, ackFingerprint: String, method: M2RulesMutationReceiptSourceUpdateMethod = .sourceUpdate, outcome: M2RulesMutationReceiptSourceUpdateOutcome = .applied, data: M2SourceUpdateData) {
        self.binding = binding
        self.ackFingerprint = ackFingerprint
        self.method = method
        self.outcome = outcome
        self.data = data
    }
}

public struct M2RulesMutationReceiptSourceDelete: Codable, Sendable {
    public let binding: M2RulesMutationBinding
    public let ackFingerprint: String
    public let method: M2RulesMutationReceiptSourceDeleteMethod
    public let outcome: M2RulesMutationReceiptSourceDeleteOutcome
    public let data: M2SourceDeleteData

    public init(binding: M2RulesMutationBinding, ackFingerprint: String, method: M2RulesMutationReceiptSourceDeleteMethod = .sourceDelete, outcome: M2RulesMutationReceiptSourceDeleteOutcome = .applied, data: M2SourceDeleteData) {
        self.binding = binding
        self.ackFingerprint = ackFingerprint
        self.method = method
        self.outcome = outcome
        self.data = data
    }
}

public struct M2RulesMutationReceiptSourceGroupMutate: Codable, Sendable {
    public let binding: M2RulesMutationBinding
    public let ackFingerprint: String
    public let method: M2RulesMutationReceiptSourceGroupMutateMethod
    public let outcome: M2RulesMutationReceiptSourceGroupMutateOutcome
    public let data: M2SourceGroupMutateData

    public init(binding: M2RulesMutationBinding, ackFingerprint: String, method: M2RulesMutationReceiptSourceGroupMutateMethod = .sourceGroupMutate, outcome: M2RulesMutationReceiptSourceGroupMutateOutcome = .applied, data: M2SourceGroupMutateData) {
        self.binding = binding
        self.ackFingerprint = ackFingerprint
        self.method = method
        self.outcome = outcome
        self.data = data
    }
}

public struct M2RulesMutationReceiptSourceImportGrouped: Codable, Sendable {
    public let binding: M2RulesMutationBinding
    public let ackFingerprint: String
    public let method: M2RulesMutationReceiptSourceImportGroupedMethod
    public let outcome: M2RulesMutationReceiptSourceImportGroupedOutcome
    public let data: M2SourceGroupedImportData

    public init(binding: M2RulesMutationBinding, ackFingerprint: String, method: M2RulesMutationReceiptSourceImportGroupedMethod = .sourceImportGrouped, outcome: M2RulesMutationReceiptSourceImportGroupedOutcome = .applied, data: M2SourceGroupedImportData) {
        self.binding = binding
        self.ackFingerprint = ackFingerprint
        self.method = method
        self.outcome = outcome
        self.data = data
    }
}

public struct M2RulesMutationReceiptRuleSubPut: Codable, Sendable {
    public let binding: M2RulesMutationBinding
    public let ackFingerprint: String
    public let method: M2RulesMutationReceiptRuleSubPutMethod
    public let outcome: M2RulesMutationReceiptRuleSubPutOutcome
    public let data: M2RuleSubPutData

    public init(binding: M2RulesMutationBinding, ackFingerprint: String, method: M2RulesMutationReceiptRuleSubPutMethod = .ruleSubPut, outcome: M2RulesMutationReceiptRuleSubPutOutcome = .applied, data: M2RuleSubPutData) {
        self.binding = binding
        self.ackFingerprint = ackFingerprint
        self.method = method
        self.outcome = outcome
        self.data = data
    }
}

public struct M2RulesMutationReceiptRuleSubDelete: Codable, Sendable {
    public let binding: M2RulesMutationBinding
    public let ackFingerprint: String
    public let method: M2RulesMutationReceiptRuleSubDeleteMethod
    public let outcome: M2RulesMutationReceiptRuleSubDeleteOutcome
    public let data: M2RuleSubDeleteData

    public init(binding: M2RulesMutationBinding, ackFingerprint: String, method: M2RulesMutationReceiptRuleSubDeleteMethod = .ruleSubDelete, outcome: M2RulesMutationReceiptRuleSubDeleteOutcome = .applied, data: M2RuleSubDeleteData) {
        self.binding = binding
        self.ackFingerprint = ackFingerprint
        self.method = method
        self.outcome = outcome
        self.data = data
    }
}

public struct M2RulesMutationReceiptRuleSubUpdateApplyV1: Codable, Sendable {
    public let binding: M2RulesMutationBinding
    public let ackFingerprint: String
    public let method: M2RulesMutationReceiptRuleSubUpdateApplyV1Method
    public let outcome: M2RulesMutationReceiptRuleSubUpdateApplyV1Outcome
    public let data: M2RuleSubUpdateApplyData

    public init(binding: M2RulesMutationBinding, ackFingerprint: String, method: M2RulesMutationReceiptRuleSubUpdateApplyV1Method = .ruleSubUpdateApplyV1, outcome: M2RulesMutationReceiptRuleSubUpdateApplyV1Outcome = .applied, data: M2RuleSubUpdateApplyData) {
        self.binding = binding
        self.ackFingerprint = ackFingerprint
        self.method = method
        self.outcome = outcome
        self.data = data
    }
}

public struct M2RulesMutationReceiptRejected: Codable, Sendable {
    public let binding: M2RulesMutationBinding
    public let ackFingerprint: String
    public let method: M2RulesMutationReceiptRejectedMethod
    public let outcome: M2RulesMutationReceiptRejectedOutcome
    public let data: M2RulesMutationReceiptRejectedData

    public init(binding: M2RulesMutationBinding, ackFingerprint: String, method: M2RulesMutationReceiptRejectedMethod, outcome: M2RulesMutationReceiptRejectedOutcome = .rejected, data: M2RulesMutationReceiptRejectedData) {
        self.binding = binding
        self.ackFingerprint = ackFingerprint
        self.method = method
        self.outcome = outcome
        self.data = data
    }
}

public struct M2RulesMutationBinding: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64
    public let payloadFingerprint: String

    public init(operationId: String, sequence: Int64, payloadFingerprint: String) {
        self.operationId = operationId
        self.sequence = sequence
        self.payloadFingerprint = payloadFingerprint
    }
}

/// Wire values of M2RulesMutationReceiptSourceImportMethod.
public enum M2RulesMutationReceiptSourceImportMethod: String, Codable, Sendable, CaseIterable {
    case sourceImport = "source.import"
}

/// Wire values of M2RulesMutationReceiptSourceImportOutcome.
public enum M2RulesMutationReceiptSourceImportOutcome: String, Codable, Sendable, CaseIterable {
    case applied = "applied"
}

/// Wire values of M2RulesMutationReceiptSourceUpdateMethod.
public enum M2RulesMutationReceiptSourceUpdateMethod: String, Codable, Sendable, CaseIterable {
    case sourceUpdate = "source.update"
}

/// Wire values of M2RulesMutationReceiptSourceUpdateOutcome.
public enum M2RulesMutationReceiptSourceUpdateOutcome: String, Codable, Sendable, CaseIterable {
    case applied = "applied"
}

/// Wire values of M2RulesMutationReceiptSourceDeleteMethod.
public enum M2RulesMutationReceiptSourceDeleteMethod: String, Codable, Sendable, CaseIterable {
    case sourceDelete = "source.delete"
}

/// Wire values of M2RulesMutationReceiptSourceDeleteOutcome.
public enum M2RulesMutationReceiptSourceDeleteOutcome: String, Codable, Sendable, CaseIterable {
    case applied = "applied"
}

/// Wire values of M2RulesMutationReceiptSourceGroupMutateMethod.
public enum M2RulesMutationReceiptSourceGroupMutateMethod: String, Codable, Sendable, CaseIterable {
    case sourceGroupMutate = "source.group.mutate"
}

/// Wire values of M2RulesMutationReceiptSourceGroupMutateOutcome.
public enum M2RulesMutationReceiptSourceGroupMutateOutcome: String, Codable, Sendable, CaseIterable {
    case applied = "applied"
}

public struct M2SourceGroupMutateData: Codable, Sendable {
    public let version: M2SourceGroupMutateDataVersion
    public let revision: Int64
    public let action: M2SourceGroupMutateDataAction
    public let groupId: String
    public let affectedSourceIds: [String]

    public init(version: M2SourceGroupMutateDataVersion = .v1, revision: Int64, action: M2SourceGroupMutateDataAction, groupId: String, affectedSourceIds: [String]) {
        self.version = version
        self.revision = revision
        self.action = action
        self.groupId = groupId
        self.affectedSourceIds = affectedSourceIds
    }
}

public enum M2SourceGroupMutateDataVersion: Int64, Codable, Sendable, CaseIterable {
    case v1 = 1
}

/// Wire values of M2SourceGroupMutateDataAction.
public enum M2SourceGroupMutateDataAction: String, Codable, Sendable, CaseIterable {
    case create = "create"
    case rename = "rename"
    case delete = "delete"
    case assign = "assign"
}

/// Wire values of M2RulesMutationReceiptSourceImportGroupedMethod.
public enum M2RulesMutationReceiptSourceImportGroupedMethod: String, Codable, Sendable, CaseIterable {
    case sourceImportGrouped = "source.import.grouped"
}

/// Wire values of M2RulesMutationReceiptSourceImportGroupedOutcome.
public enum M2RulesMutationReceiptSourceImportGroupedOutcome: String, Codable, Sendable, CaseIterable {
    case applied = "applied"
}

public struct M2SourceGroupedImportData: Codable, Sendable {
    public let version: M2SourceGroupedImportDataVersion
    public let revision: Int64
    public let importedCount: Int64
    public let failedCount: Int64
    public let results: [M2SourceGroupedImportResult]

    public init(version: M2SourceGroupedImportDataVersion = .v1, revision: Int64, importedCount: Int64, failedCount: Int64, results: [M2SourceGroupedImportResult]) {
        self.version = version
        self.revision = revision
        self.importedCount = importedCount
        self.failedCount = failedCount
        self.results = results
    }
}

public enum M2SourceGroupedImportDataVersion: Int64, Codable, Sendable, CaseIterable {
    case v1 = 1
}

public struct M2SourceGroupedImportResult: Codable, Sendable {
    public let index: Int64
    public let sourceId: String
    public let status: M2SourceGroupedImportResultStatus
    public let name: String?
    public let groupId: String?
    public let locallyAssigned: Bool?
    public let error: String?

    public init(index: Int64, sourceId: String, status: M2SourceGroupedImportResultStatus, name: String? = nil, groupId: String? = nil, locallyAssigned: Bool? = nil, error: String? = nil) {
        self.index = index
        self.sourceId = sourceId
        self.status = status
        self.name = name
        self.groupId = groupId
        self.locallyAssigned = locallyAssigned
        self.error = error
    }
}

/// Wire values of M2SourceGroupedImportResultStatus.
public enum M2SourceGroupedImportResultStatus: String, Codable, Sendable, CaseIterable {
    case imported = "imported"
    case failed = "failed"
}

/// Wire values of M2RulesMutationReceiptRuleSubPutMethod.
public enum M2RulesMutationReceiptRuleSubPutMethod: String, Codable, Sendable, CaseIterable {
    case ruleSubPut = "rule-sub.put"
}

/// Wire values of M2RulesMutationReceiptRuleSubPutOutcome.
public enum M2RulesMutationReceiptRuleSubPutOutcome: String, Codable, Sendable, CaseIterable {
    case applied = "applied"
}

/// Wire values of M2RulesMutationReceiptRuleSubDeleteMethod.
public enum M2RulesMutationReceiptRuleSubDeleteMethod: String, Codable, Sendable, CaseIterable {
    case ruleSubDelete = "rule-sub.delete"
}

/// Wire values of M2RulesMutationReceiptRuleSubDeleteOutcome.
public enum M2RulesMutationReceiptRuleSubDeleteOutcome: String, Codable, Sendable, CaseIterable {
    case applied = "applied"
}

/// Wire values of M2RulesMutationReceiptRuleSubUpdateApplyV1Method.
public enum M2RulesMutationReceiptRuleSubUpdateApplyV1Method: String, Codable, Sendable, CaseIterable {
    case ruleSubUpdateApplyV1 = "rule-sub.update.apply.v1"
}

/// Wire values of M2RulesMutationReceiptRuleSubUpdateApplyV1Outcome.
public enum M2RulesMutationReceiptRuleSubUpdateApplyV1Outcome: String, Codable, Sendable, CaseIterable {
    case applied = "applied"
}

public struct M2RuleSubUpdateApplyData: Codable, Sendable {
    public let subscriptionId: Int64
    public let remoteDigest: String
    public let appliedSourceIds: [String]
    public let skippedSourceIds: [String]
    public let updatedAt: Int64

    public init(subscriptionId: Int64, remoteDigest: String, appliedSourceIds: [String], skippedSourceIds: [String], updatedAt: Int64) {
        self.subscriptionId = subscriptionId
        self.remoteDigest = remoteDigest
        self.appliedSourceIds = appliedSourceIds
        self.skippedSourceIds = skippedSourceIds
        self.updatedAt = updatedAt
    }
}

/// Wire values of M2RulesMutationReceiptRejectedMethod.
public enum M2RulesMutationReceiptRejectedMethod: String, Codable, Sendable, CaseIterable {
    case sourceImport = "source.import"
    case sourceUpdate = "source.update"
    case sourceDelete = "source.delete"
    case sourceGroupMutate = "source.group.mutate"
    case sourceImportGrouped = "source.import.grouped"
    case ruleSubPut = "rule-sub.put"
    case ruleSubDelete = "rule-sub.delete"
    case ruleSubUpdateApplyV1 = "rule-sub.update.apply.v1"
}

/// Wire values of M2RulesMutationReceiptRejectedOutcome.
public enum M2RulesMutationReceiptRejectedOutcome: String, Codable, Sendable, CaseIterable {
    case rejected = "rejected"
}

public struct M2RulesMutationReceiptRejectedData: Codable, Sendable {
    public let error: M2ProtocolError

    public init(error: M2ProtocolError) {
        self.error = error
    }
}

public struct M2ProtocolError: Codable, Sendable {
    public let code: ReaderErrorCode
    public let message: String
    public let retryable: Bool
    public let details: M2ProtocolErrorDetails?

    public init(code: ReaderErrorCode, message: String, retryable: Bool, details: M2ProtocolErrorDetails? = nil) {
        self.code = code
        self.message = message
        self.retryable = retryable
        self.details = details
    }
}

public struct M2ProtocolErrorDetails: Codable, Sendable {
    public let reason: String?
    public let category: String?
    public let domain: String?
    public let stage: String?
    public let httpStatus: Int64?
    public let originalPending: Bool?
    public let nonExecution: Bool?
    public let binding: M2ProtocolErrorDetailsBinding?
    public let host: M2ProtocolHostErrorDetails?

    public init(reason: String? = nil, category: String? = nil, domain: String? = nil, stage: String? = nil, httpStatus: Int64? = nil, originalPending: Bool? = nil, nonExecution: Bool? = nil, binding: M2ProtocolErrorDetailsBinding? = nil, host: M2ProtocolHostErrorDetails? = nil) {
        self.reason = reason
        self.category = category
        self.domain = domain
        self.stage = stage
        self.httpStatus = httpStatus
        self.originalPending = originalPending
        self.nonExecution = nonExecution
        self.binding = binding
        self.host = host
    }
}

public struct M2ProtocolErrorDetailsBinding: Codable, Sendable {
    public let operationId: String?
    public let sequence: Int64?
    public let payloadFingerprint: String?

    public init(operationId: String? = nil, sequence: Int64? = nil, payloadFingerprint: String? = nil) {
        self.operationId = operationId
        self.sequence = sequence
        self.payloadFingerprint = payloadFingerprint
    }
}

public struct M2ProtocolHostErrorDetails: Codable, Sendable {
    public let capability: ReaderHostCapability
    public let operationId: Int64?
    public let requestId: Int64?
    public let diagnostics: M2HostErrorDiagnostics?

    public init(capability: ReaderHostCapability, operationId: Int64? = nil, requestId: Int64? = nil, diagnostics: M2HostErrorDiagnostics? = nil) {
        self.capability = capability
        self.operationId = operationId
        self.requestId = requestId
        self.diagnostics = diagnostics
    }
}

public struct M2RulesMutationQueryParams: Codable, Sendable {
    public let operationId: String?
    public let expected: M2RulesMutationApplyParams?

    public init(operationId: String? = nil, expected: M2RulesMutationApplyParams? = nil) {
        self.operationId = operationId
        self.expected = expected
    }
}

public struct M2RulesMutationQueryData: Codable, Sendable {
    public let head: M2RulesMutationBinding?
    public let receipt: M2RulesMutationReceipt?

    public init(head: M2RulesMutationBinding?, receipt: M2RulesMutationReceipt?) {
        self.head = head
        self.receipt = receipt
    }

    private enum CodingKeys: String, CodingKey {
        case head = "head"
        case receipt = "receipt"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        head = try fields.decode(M2RulesMutationBinding?.self, forKey: .head)
        receipt = try fields.decode(M2RulesMutationReceipt?.self, forKey: .receipt)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(head, forKey: .head)
        try fields.encode(receipt, forKey: .receipt)
    }
}

public struct M2ReadingEntrySnapshotParams: Codable, Sendable {
    public let directoryTargetProof: M2DirectoryTargetProof?
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64?
    public let windowScalarLimit: Int64?
    public let positionContext: M2RemoteContentPositionContext?

    public init(directoryTargetProof: M2DirectoryTargetProof? = nil, sourceId: String, bookId: String, chapterIndex: Int64? = nil, windowScalarLimit: Int64? = nil, positionContext: M2RemoteContentPositionContext? = nil) {
        self.directoryTargetProof = directoryTargetProof
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.windowScalarLimit = windowScalarLimit
        self.positionContext = positionContext
    }
}

public enum M2ReadingEntrySnapshotData: Codable, Sendable {
    case missing(M2ReadingEntrySnapshotDataMissing)
    case ready(M2ReadingEntrySnapshotDataReady)

    private enum CodingKeys: String, CodingKey { case kind }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.kind) ? try fields.decode(String.self, forKey: .kind) : nil
        switch tag {
        case "missing": self = .missing(try M2ReadingEntrySnapshotDataMissing(from: decoder))
        case "ready": self = .ready(try M2ReadingEntrySnapshotDataReady(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .kind, in: fields, debugDescription: "Unknown M2ReadingEntrySnapshotData tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .missing(let value): try value.encode(to: encoder)
        case .ready(let value): try value.encode(to: encoder)
        }
    }
}

public struct M2ReadingEntrySnapshotDataMissing: Codable, Sendable {
    public let kind: M2ReadingEntrySnapshotDataMissingKind
    public let sourceId: String
    public let bookId: String
    public let reason: String
    public let pendingRestore: M2LocalPositionPendingRestoreData?

    public init(kind: M2ReadingEntrySnapshotDataMissingKind = .missing, sourceId: String, bookId: String, reason: String, pendingRestore: M2LocalPositionPendingRestoreData? = nil) {
        self.kind = kind
        self.sourceId = sourceId
        self.bookId = bookId
        self.reason = reason
        self.pendingRestore = pendingRestore
    }
}

public struct M2ReadingEntrySnapshotDataReady: Codable, Sendable {
    public let kind: M2ReadingEntrySnapshotDataReadyKind
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let chapterTitle: String
    public let resumeOnly: Bool?
    public let content: String
    public let blocks: [M2ReadingDocumentBlockData]
    public let positionScope: M2RemoteContentPositionScope
    public let progress: M2ReadingProgressData?
    public let pendingRestore: M2LocalPositionPendingRestoreData?
    public let navigation: M2ReadingNavigation?
    public let baseUrl: String?
    public let contentFormatVersion: Int64
    public let contentRefreshRequired: Bool
    public let sourceCorrectionRequired: Bool
    public let imagePresentationVersion: String?
    public let documentWindow: M2ReadingEntryWindow?

    public init(kind: M2ReadingEntrySnapshotDataReadyKind = .ready, sourceId: String, bookId: String, chapterIndex: Int64, chapterTitle: String, resumeOnly: Bool? = nil, content: String, blocks: [M2ReadingDocumentBlockData], positionScope: M2RemoteContentPositionScope, progress: M2ReadingProgressData?, pendingRestore: M2LocalPositionPendingRestoreData?, navigation: M2ReadingNavigation?, baseUrl: String?, contentFormatVersion: Int64, contentRefreshRequired: Bool, sourceCorrectionRequired: Bool, imagePresentationVersion: String? = nil, documentWindow: M2ReadingEntryWindow?) {
        self.kind = kind
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.chapterTitle = chapterTitle
        self.resumeOnly = resumeOnly
        self.content = content
        self.blocks = blocks
        self.positionScope = positionScope
        self.progress = progress
        self.pendingRestore = pendingRestore
        self.navigation = navigation
        self.baseUrl = baseUrl
        self.contentFormatVersion = contentFormatVersion
        self.contentRefreshRequired = contentRefreshRequired
        self.sourceCorrectionRequired = sourceCorrectionRequired
        self.imagePresentationVersion = imagePresentationVersion
        self.documentWindow = documentWindow
    }

    private enum CodingKeys: String, CodingKey {
        case kind = "kind"
        case sourceId = "sourceId"
        case bookId = "bookId"
        case chapterIndex = "chapterIndex"
        case chapterTitle = "chapterTitle"
        case resumeOnly = "resumeOnly"
        case content = "content"
        case blocks = "blocks"
        case positionScope = "positionScope"
        case progress = "progress"
        case pendingRestore = "pendingRestore"
        case navigation = "navigation"
        case baseUrl = "baseUrl"
        case contentFormatVersion = "contentFormatVersion"
        case contentRefreshRequired = "contentRefreshRequired"
        case sourceCorrectionRequired = "sourceCorrectionRequired"
        case imagePresentationVersion = "imagePresentationVersion"
        case documentWindow = "documentWindow"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        kind = try fields.decode(M2ReadingEntrySnapshotDataReadyKind.self, forKey: .kind)
        sourceId = try fields.decode(String.self, forKey: .sourceId)
        bookId = try fields.decode(String.self, forKey: .bookId)
        chapterIndex = try fields.decode(Int64.self, forKey: .chapterIndex)
        chapterTitle = try fields.decode(String.self, forKey: .chapterTitle)
        resumeOnly = try fields.decodeIfPresent(Bool.self, forKey: .resumeOnly)
        content = try fields.decode(String.self, forKey: .content)
        blocks = try fields.decode([M2ReadingDocumentBlockData].self, forKey: .blocks)
        positionScope = try fields.decode(M2RemoteContentPositionScope.self, forKey: .positionScope)
        progress = try fields.decode(M2ReadingProgressData?.self, forKey: .progress)
        pendingRestore = try fields.decode(M2LocalPositionPendingRestoreData?.self, forKey: .pendingRestore)
        navigation = try fields.decode(M2ReadingNavigation?.self, forKey: .navigation)
        baseUrl = try fields.decode(String?.self, forKey: .baseUrl)
        contentFormatVersion = try fields.decode(Int64.self, forKey: .contentFormatVersion)
        contentRefreshRequired = try fields.decode(Bool.self, forKey: .contentRefreshRequired)
        sourceCorrectionRequired = try fields.decode(Bool.self, forKey: .sourceCorrectionRequired)
        imagePresentationVersion = try fields.decodeIfPresent(String.self, forKey: .imagePresentationVersion)
        documentWindow = try fields.decode(M2ReadingEntryWindow?.self, forKey: .documentWindow)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(kind, forKey: .kind)
        try fields.encode(sourceId, forKey: .sourceId)
        try fields.encode(bookId, forKey: .bookId)
        try fields.encode(chapterIndex, forKey: .chapterIndex)
        try fields.encode(chapterTitle, forKey: .chapterTitle)
        try fields.encodeIfPresent(resumeOnly, forKey: .resumeOnly)
        try fields.encode(content, forKey: .content)
        try fields.encode(blocks, forKey: .blocks)
        try fields.encode(positionScope, forKey: .positionScope)
        try fields.encode(progress, forKey: .progress)
        try fields.encode(pendingRestore, forKey: .pendingRestore)
        try fields.encode(navigation, forKey: .navigation)
        try fields.encode(baseUrl, forKey: .baseUrl)
        try fields.encode(contentFormatVersion, forKey: .contentFormatVersion)
        try fields.encode(contentRefreshRequired, forKey: .contentRefreshRequired)
        try fields.encode(sourceCorrectionRequired, forKey: .sourceCorrectionRequired)
        try fields.encodeIfPresent(imagePresentationVersion, forKey: .imagePresentationVersion)
        try fields.encode(documentWindow, forKey: .documentWindow)
    }
}

/// Wire values of M2ReadingEntrySnapshotDataMissingKind.
public enum M2ReadingEntrySnapshotDataMissingKind: String, Codable, Sendable, CaseIterable {
    case missing = "missing"
}

/// Wire values of M2ReadingEntrySnapshotDataReadyKind.
public enum M2ReadingEntrySnapshotDataReadyKind: String, Codable, Sendable, CaseIterable {
    case ready = "ready"
}

public struct M2ReadingNavigation: Codable, Sendable {
    public let revision: String
    public let chapterCount: Int64
    public let readableChapterCount: Int64
    public let current: M2ReadingCatalogChapter
    public let before: [M2ReadingCatalogChapter]
    public let after: [M2ReadingCatalogChapter]

    public init(revision: String, chapterCount: Int64, readableChapterCount: Int64, current: M2ReadingCatalogChapter, before: [M2ReadingCatalogChapter], after: [M2ReadingCatalogChapter]) {
        self.revision = revision
        self.chapterCount = chapterCount
        self.readableChapterCount = readableChapterCount
        self.current = current
        self.before = before
        self.after = after
    }
}

public struct M2ReadingCatalogChapter: Codable, Sendable {
    public let index: Int64
    public let position: Int64
    public let readablePosition: Int64?
    public let title: String
    public let navigable: Bool
    public let level: Int64?

    public init(index: Int64, position: Int64, readablePosition: Int64?, title: String, navigable: Bool, level: Int64? = nil) {
        self.index = index
        self.position = position
        self.readablePosition = readablePosition
        self.title = title
        self.navigable = navigable
        self.level = level
    }

    private enum CodingKeys: String, CodingKey {
        case index = "index"
        case position = "position"
        case readablePosition = "readablePosition"
        case title = "title"
        case navigable = "navigable"
        case level = "level"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        index = try fields.decode(Int64.self, forKey: .index)
        position = try fields.decode(Int64.self, forKey: .position)
        readablePosition = try fields.decode(Int64?.self, forKey: .readablePosition)
        title = try fields.decode(String.self, forKey: .title)
        navigable = try fields.decode(Bool.self, forKey: .navigable)
        level = try fields.decodeIfPresent(Int64.self, forKey: .level)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(index, forKey: .index)
        try fields.encode(position, forKey: .position)
        try fields.encode(readablePosition, forKey: .readablePosition)
        try fields.encode(title, forKey: .title)
        try fields.encode(navigable, forKey: .navigable)
        try fields.encodeIfPresent(level, forKey: .level)
    }
}

public struct M2ReadingEntryWindow: Codable, Sendable {
    public let startScalar: Int64
    public let endScalar: Int64
    public let totalScalars: Int64
    public let requestedScalar: Int64

    public init(startScalar: Int64, endScalar: Int64, totalScalars: Int64, requestedScalar: Int64) {
        self.startScalar = startScalar
        self.endScalar = endScalar
        self.totalScalars = totalScalars
        self.requestedScalar = requestedScalar
    }
}

public struct M2ReadingCatalogPageParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let offset: Int64?
    public let limit: Int64
    public let revision: String?

    public init(sourceId: String, bookId: String, offset: Int64? = nil, limit: Int64, revision: String? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.offset = offset
        self.limit = limit
        self.revision = revision
    }
}

public enum M2ReadingCatalogPageData: Codable, Sendable {
    case missing(M2ReadingCatalogPageDataMissing)
    case changed(M2ReadingCatalogPageDataChanged)
    case ready(M2ReadingCatalogPageDataReady)

    private enum CodingKeys: String, CodingKey { case kind }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.kind) ? try fields.decode(String.self, forKey: .kind) : nil
        switch tag {
        case "missing": self = .missing(try M2ReadingCatalogPageDataMissing(from: decoder))
        case "changed": self = .changed(try M2ReadingCatalogPageDataChanged(from: decoder))
        case "ready": self = .ready(try M2ReadingCatalogPageDataReady(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .kind, in: fields, debugDescription: "Unknown M2ReadingCatalogPageData tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .missing(let value): try value.encode(to: encoder)
        case .changed(let value): try value.encode(to: encoder)
        case .ready(let value): try value.encode(to: encoder)
        }
    }
}

public struct M2ReadingCatalogPageDataMissing: Codable, Sendable {
    public let kind: M2ReadingCatalogPageDataMissingKind
    public let sourceId: String
    public let bookId: String

    public init(kind: M2ReadingCatalogPageDataMissingKind = .missing, sourceId: String, bookId: String) {
        self.kind = kind
        self.sourceId = sourceId
        self.bookId = bookId
    }
}

public struct M2ReadingCatalogPageDataChanged: Codable, Sendable {
    public let kind: M2ReadingCatalogPageDataChangedKind
    public let sourceId: String
    public let bookId: String
    public let revision: String

    public init(kind: M2ReadingCatalogPageDataChangedKind = .changed, sourceId: String, bookId: String, revision: String) {
        self.kind = kind
        self.sourceId = sourceId
        self.bookId = bookId
        self.revision = revision
    }
}

public struct M2ReadingCatalogPageDataReady: Codable, Sendable {
    public let kind: M2ReadingCatalogPageDataReadyKind
    public let sourceId: String
    public let bookId: String
    public let revision: String
    public let offset: Int64
    public let chapterCount: Int64
    public let readableChapterCount: Int64
    public let entries: [M2ReadingCatalogChapter]

    public init(kind: M2ReadingCatalogPageDataReadyKind = .ready, sourceId: String, bookId: String, revision: String, offset: Int64, chapterCount: Int64, readableChapterCount: Int64, entries: [M2ReadingCatalogChapter]) {
        self.kind = kind
        self.sourceId = sourceId
        self.bookId = bookId
        self.revision = revision
        self.offset = offset
        self.chapterCount = chapterCount
        self.readableChapterCount = readableChapterCount
        self.entries = entries
    }
}

/// Wire values of M2ReadingCatalogPageDataMissingKind.
public enum M2ReadingCatalogPageDataMissingKind: String, Codable, Sendable, CaseIterable {
    case missing = "missing"
}

/// Wire values of M2ReadingCatalogPageDataChangedKind.
public enum M2ReadingCatalogPageDataChangedKind: String, Codable, Sendable, CaseIterable {
    case changed = "changed"
}

/// Wire values of M2ReadingCatalogPageDataReadyKind.
public enum M2ReadingCatalogPageDataReadyKind: String, Codable, Sendable, CaseIterable {
    case ready = "ready"
}

public struct M2ReadingDocumentWindowParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let startScalar: Int64
    public let scalarLimit: Int64
    public let positionContext: M2RemoteContentPositionContext

    public init(sourceId: String, bookId: String, chapterIndex: Int64, startScalar: Int64, scalarLimit: Int64, positionContext: M2RemoteContentPositionContext) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.startScalar = startScalar
        self.scalarLimit = scalarLimit
        self.positionContext = positionContext
    }
}

public enum M2ReadingDocumentWindowData: Codable, Sendable {
    case missing(M2ReadingDocumentWindowDataMissing)
    case ready(M2ReadingDocumentWindowDataReady)

    private enum CodingKeys: String, CodingKey { case kind }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.kind) ? try fields.decode(String.self, forKey: .kind) : nil
        switch tag {
        case "missing": self = .missing(try M2ReadingDocumentWindowDataMissing(from: decoder))
        case "ready": self = .ready(try M2ReadingDocumentWindowDataReady(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .kind, in: fields, debugDescription: "Unknown M2ReadingDocumentWindowData tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .missing(let value): try value.encode(to: encoder)
        case .ready(let value): try value.encode(to: encoder)
        }
    }
}

public struct M2ReadingDocumentWindowDataMissing: Codable, Sendable {
    public let kind: M2ReadingDocumentWindowDataMissingKind
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let reason: String

    public init(kind: M2ReadingDocumentWindowDataMissingKind = .missing, sourceId: String, bookId: String, chapterIndex: Int64, reason: String) {
        self.kind = kind
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.reason = reason
    }
}

public struct M2ReadingDocumentWindowDataReady: Codable, Sendable {
    public let kind: M2ReadingDocumentWindowDataReadyKind
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let positionScope: M2RemoteContentPositionScope
    public let startScalar: Int64
    public let endScalar: Int64
    public let totalScalars: Int64
    public let hasMore: Bool
    public let content: String
    public let blocks: [M2ReadingDocumentBlockData]
    public let baseUrl: String?
    public let chapterTitle: String

    public init(kind: M2ReadingDocumentWindowDataReadyKind = .ready, sourceId: String, bookId: String, chapterIndex: Int64, positionScope: M2RemoteContentPositionScope, startScalar: Int64, endScalar: Int64, totalScalars: Int64, hasMore: Bool, content: String, blocks: [M2ReadingDocumentBlockData], baseUrl: String?, chapterTitle: String) {
        self.kind = kind
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.positionScope = positionScope
        self.startScalar = startScalar
        self.endScalar = endScalar
        self.totalScalars = totalScalars
        self.hasMore = hasMore
        self.content = content
        self.blocks = blocks
        self.baseUrl = baseUrl
        self.chapterTitle = chapterTitle
    }

    private enum CodingKeys: String, CodingKey {
        case kind = "kind"
        case sourceId = "sourceId"
        case bookId = "bookId"
        case chapterIndex = "chapterIndex"
        case positionScope = "positionScope"
        case startScalar = "startScalar"
        case endScalar = "endScalar"
        case totalScalars = "totalScalars"
        case hasMore = "hasMore"
        case content = "content"
        case blocks = "blocks"
        case baseUrl = "baseUrl"
        case chapterTitle = "chapterTitle"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        kind = try fields.decode(M2ReadingDocumentWindowDataReadyKind.self, forKey: .kind)
        sourceId = try fields.decode(String.self, forKey: .sourceId)
        bookId = try fields.decode(String.self, forKey: .bookId)
        chapterIndex = try fields.decode(Int64.self, forKey: .chapterIndex)
        positionScope = try fields.decode(M2RemoteContentPositionScope.self, forKey: .positionScope)
        startScalar = try fields.decode(Int64.self, forKey: .startScalar)
        endScalar = try fields.decode(Int64.self, forKey: .endScalar)
        totalScalars = try fields.decode(Int64.self, forKey: .totalScalars)
        hasMore = try fields.decode(Bool.self, forKey: .hasMore)
        content = try fields.decode(String.self, forKey: .content)
        blocks = try fields.decode([M2ReadingDocumentBlockData].self, forKey: .blocks)
        baseUrl = try fields.decode(String?.self, forKey: .baseUrl)
        chapterTitle = try fields.decode(String.self, forKey: .chapterTitle)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(kind, forKey: .kind)
        try fields.encode(sourceId, forKey: .sourceId)
        try fields.encode(bookId, forKey: .bookId)
        try fields.encode(chapterIndex, forKey: .chapterIndex)
        try fields.encode(positionScope, forKey: .positionScope)
        try fields.encode(startScalar, forKey: .startScalar)
        try fields.encode(endScalar, forKey: .endScalar)
        try fields.encode(totalScalars, forKey: .totalScalars)
        try fields.encode(hasMore, forKey: .hasMore)
        try fields.encode(content, forKey: .content)
        try fields.encode(blocks, forKey: .blocks)
        try fields.encode(baseUrl, forKey: .baseUrl)
        try fields.encode(chapterTitle, forKey: .chapterTitle)
    }
}

/// Wire values of M2ReadingDocumentWindowDataMissingKind.
public enum M2ReadingDocumentWindowDataMissingKind: String, Codable, Sendable, CaseIterable {
    case missing = "missing"
}

/// Wire values of M2ReadingDocumentWindowDataReadyKind.
public enum M2ReadingDocumentWindowDataReadyKind: String, Codable, Sendable, CaseIterable {
    case ready = "ready"
}

public struct M2SourceImageRequestParams: Codable, Sendable {
    public let sourceId: String
    public let imageUrl: String
    public let baseUrl: String?
    public let source: [String: ReaderM1JSONValue]?
    public let expectedSourceVersion: String?

    public init(sourceId: String, imageUrl: String, baseUrl: String? = nil, source: [String: ReaderM1JSONValue]? = nil, expectedSourceVersion: String? = nil) {
        self.sourceId = sourceId
        self.imageUrl = imageUrl
        self.baseUrl = baseUrl
        self.source = source
        self.expectedSourceVersion = expectedSourceVersion
    }
}

public struct M2SourceImageRequestData: Codable, Sendable {
    public let request: M2HostHttpRequest
    public let coverDecodeJs: String?

    public init(request: M2HostHttpRequest, coverDecodeJs: String? = nil) {
        self.request = request
        self.coverDecodeJs = coverDecodeJs
    }
}

public enum M2CacheClearParams: Codable, Sendable {
    case all(M2CacheClearParamsAll)
    case cache(M2CacheClearParamsCache)
    case book(M2CacheClearParamsBook)
    case chapter(M2CacheClearParamsChapter)

    private enum CodingKeys: String, CodingKey { case scope }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let tag = fields.contains(.scope) ? try fields.decode(String.self, forKey: .scope) : nil
        switch tag {
        case "all": self = .all(try M2CacheClearParamsAll(from: decoder))
        case "cache": self = .cache(try M2CacheClearParamsCache(from: decoder))
        case "book": self = .book(try M2CacheClearParamsBook(from: decoder))
        case "chapter": self = .chapter(try M2CacheClearParamsChapter(from: decoder))
        default:
            throw DecodingError.dataCorruptedError(forKey: .scope, in: fields, debugDescription: "Unknown M2CacheClearParams tag")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .all(let value): try value.encode(to: encoder)
        case .cache(let value): try value.encode(to: encoder)
        case .book(let value): try value.encode(to: encoder)
        case .chapter(let value): try value.encode(to: encoder)
        }
    }
}

public struct M2CacheClearParamsAll: Codable, Sendable {
    public let scope: M2CacheClearParamsAllScope
    public let operationId: String?
    public let sequence: Int64?

    public init(scope: M2CacheClearParamsAllScope = .all, operationId: String? = nil, sequence: Int64? = nil) {
        self.scope = scope
        self.operationId = operationId
        self.sequence = sequence
    }
}

public struct M2CacheClearParamsCache: Codable, Sendable {
    public let scope: M2CacheClearParamsCacheScope
    public let operationId: String?
    public let sequence: Int64?

    public init(scope: M2CacheClearParamsCacheScope = .cache, operationId: String? = nil, sequence: Int64? = nil) {
        self.scope = scope
        self.operationId = operationId
        self.sequence = sequence
    }
}

public struct M2CacheClearParamsBook: Codable, Sendable {
    public let scope: M2CacheClearParamsBookScope
    public let sourceId: String
    public let bookId: String
    public let operationId: String?
    public let sequence: Int64?
    public let expectedCatalogVersion: String?

    public init(scope: M2CacheClearParamsBookScope = .book, sourceId: String, bookId: String, operationId: String? = nil, sequence: Int64? = nil, expectedCatalogVersion: String? = nil) {
        self.scope = scope
        self.sourceId = sourceId
        self.bookId = bookId
        self.operationId = operationId
        self.sequence = sequence
        self.expectedCatalogVersion = expectedCatalogVersion
    }
}

public struct M2CacheClearParamsChapter: Codable, Sendable {
    public let scope: M2CacheClearParamsChapterScope
    public let sourceId: String
    public let bookId: String
    public let operationId: String?
    public let sequence: Int64?
    public let chapterIndex: Int64
    public let expectedCatalogVersion: String?
    public let expectedChapterId: String?

    public init(scope: M2CacheClearParamsChapterScope = .chapter, sourceId: String, bookId: String, operationId: String? = nil, sequence: Int64? = nil, chapterIndex: Int64, expectedCatalogVersion: String? = nil, expectedChapterId: String? = nil) {
        self.scope = scope
        self.sourceId = sourceId
        self.bookId = bookId
        self.operationId = operationId
        self.sequence = sequence
        self.chapterIndex = chapterIndex
        self.expectedCatalogVersion = expectedCatalogVersion
        self.expectedChapterId = expectedChapterId
    }
}

/// Wire values of M2CacheClearParamsAllScope.
public enum M2CacheClearParamsAllScope: String, Codable, Sendable, CaseIterable {
    case all = "all"
}

/// Wire values of M2CacheClearParamsCacheScope.
public enum M2CacheClearParamsCacheScope: String, Codable, Sendable, CaseIterable {
    case cache = "cache"
}

/// Wire values of M2CacheClearParamsBookScope.
public enum M2CacheClearParamsBookScope: String, Codable, Sendable, CaseIterable {
    case book = "book"
}

/// Wire values of M2CacheClearParamsChapterScope.
public enum M2CacheClearParamsChapterScope: String, Codable, Sendable, CaseIterable {
    case chapter = "chapter"
}

public struct M2CacheClearData: Codable, Sendable {
    public let scope: M2CacheClearScope
    public let cacheEntriesRemoved: Int64
    public let chapterEntriesRemoved: Int64
    public let queueEntriesRemoved: Int64
    public let removedContentBytes: Int64

    public init(scope: M2CacheClearScope, cacheEntriesRemoved: Int64, chapterEntriesRemoved: Int64, queueEntriesRemoved: Int64, removedContentBytes: Int64) {
        self.scope = scope
        self.cacheEntriesRemoved = cacheEntriesRemoved
        self.chapterEntriesRemoved = chapterEntriesRemoved
        self.queueEntriesRemoved = queueEntriesRemoved
        self.removedContentBytes = removedContentBytes
    }
}

/// Wire values of M2CacheClearScope.
public enum M2CacheClearScope: String, Codable, Sendable, CaseIterable {
    case all = "all"
    case cache = "cache"
    case book = "book"
    case chapter = "chapter"
}

public struct M2CacheClearOperationQueryParams: Codable, Sendable {
    public let operationId: String?
    public let expected: M2CacheClearParams?

    public init(operationId: String? = nil, expected: M2CacheClearParams? = nil) {
        self.operationId = operationId
        self.expected = expected
    }
}

public struct M2CacheClearOperationQueryData: Codable, Sendable {
    public let head: M2ReadingOperationBinding?
    public let receipt: M2CacheClearOperationReceipt?

    public init(head: M2ReadingOperationBinding?, receipt: M2CacheClearOperationReceipt?) {
        self.head = head
        self.receipt = receipt
    }

    private enum CodingKeys: String, CodingKey {
        case head = "head"
        case receipt = "receipt"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        head = try fields.decode(M2ReadingOperationBinding?.self, forKey: .head)
        receipt = try fields.decode(M2CacheClearOperationReceipt?.self, forKey: .receipt)
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(head, forKey: .head)
        try fields.encode(receipt, forKey: .receipt)
    }
}

public struct M2CacheClearOperationReceipt: Codable, Sendable {
    public let binding: M2ReadingOperationBinding
    public let phase: M2CacheClearOperationReceiptPhase
    public let result: M2CacheClearData

    public init(binding: M2ReadingOperationBinding, phase: M2CacheClearOperationReceiptPhase, result: M2CacheClearData) {
        self.binding = binding
        self.phase = phase
        self.result = result
    }
}

/// Wire values of M2CacheClearOperationReceiptPhase.
public enum M2CacheClearOperationReceiptPhase: String, Codable, Sendable, CaseIterable {
    case committed = "committed"
    case settled = "settled"
}

public struct M2BrowserInteractiveSmokeParams: Codable, Sendable {
    public let capability: M2BrowserInteractiveSmokeParamsCapability
    public let params: M2HostBrowserInteractiveRequest

    public init(capability: M2BrowserInteractiveSmokeParamsCapability = .browserInteractive, params: M2HostBrowserInteractiveRequest) {
        self.capability = capability
        self.params = params
    }
}

/// Wire values of M2BrowserInteractiveSmokeParamsCapability.
public enum M2BrowserInteractiveSmokeParamsCapability: String, Codable, Sendable, CaseIterable {
    case browserInteractive = "browser.interactive"
}

public struct M2HostBrowserInteractiveRequest: Codable, Sendable {
    public let url: String
    public let title: String?
    public let awaitCompletion: Bool?
    public let refetchAfterSuccess: Bool?

    public init(url: String, title: String? = nil, awaitCompletion: Bool? = nil, refetchAfterSuccess: Bool? = nil) {
        self.url = url
        self.title = title
        self.awaitCompletion = awaitCompletion
        self.refetchAfterSuccess = refetchAfterSuccess
    }
}

public struct M2HostBrowserInteractiveResponse: Codable, Sendable {
    public let accepted: Bool
    public let completed: Bool
    public let finalUrl: String?

    public init(accepted: Bool, completed: Bool, finalUrl: String? = nil) {
        self.accepted = accepted
        self.completed = completed
        self.finalUrl = finalUrl
    }
}

public struct M2BrowserInteractiveCompleteParams: Codable, Sendable {
    public let operationId: Int64
    public let result: M2HostBrowserInteractiveResponse

    public init(operationId: Int64, result: M2HostBrowserInteractiveResponse) {
        self.operationId = operationId
        self.result = result
    }
}

public struct M2CaptchaVerifySmokeParams: Codable, Sendable {
    public let capability: M2CaptchaVerifySmokeParamsCapability
    public let params: M2HostCaptchaVerifyRequest

    public init(capability: M2CaptchaVerifySmokeParamsCapability = .captchaVerify, params: M2HostCaptchaVerifyRequest) {
        self.capability = capability
        self.params = params
    }
}

/// Wire values of M2CaptchaVerifySmokeParamsCapability.
public enum M2CaptchaVerifySmokeParamsCapability: String, Codable, Sendable, CaseIterable {
    case captchaVerify = "captcha.verify"
}

public struct M2HostCaptchaVerifyRequest: Codable, Sendable {
    public let imageUrl: String

    public init(imageUrl: String) {
        self.imageUrl = imageUrl
    }
}

public struct M2HostCaptchaVerifyResponse: Codable, Sendable {
    public let code: String

    public init(code: String) {
        self.code = code
    }
}

public struct M2CaptchaVerifyCompleteParams: Codable, Sendable {
    public let operationId: Int64
    public let result: M2HostCaptchaVerifyResponse

    public init(operationId: Int64, result: M2HostCaptchaVerifyResponse) {
        self.operationId = operationId
        self.result = result
    }
}

public struct M2SourceLoginInspectParams: Codable, Sendable {
    public let sourceId: String

    public init(sourceId: String) {
        self.sourceId = sourceId
    }
}

public struct M2SourceLoginInspectData: Codable, Sendable {
    public let sourceId: String
    public let mode: M2SourceLoginInspectDataMode
    public let fields: [M2SourceLoginField]
    public let loginUrl: String?

    public init(sourceId: String, mode: M2SourceLoginInspectDataMode, fields: [M2SourceLoginField], loginUrl: String? = nil) {
        self.sourceId = sourceId
        self.mode = mode
        self.fields = fields
        self.loginUrl = loginUrl
    }
}

/// Wire values of M2SourceLoginInspectDataMode.
public enum M2SourceLoginInspectDataMode: String, Codable, Sendable, CaseIterable {
    case form = "form"
    case webview = "webview"
    case none = "none"
}

public struct M2SourceLoginField: Codable, Sendable {
    public let name: String
    public let type: String
    public let label: String?
    public let action: String?
    public let `default`: String?
    public let hint: String?
    public let options: [String]?
    public let countdown: Int64?

    public init(name: String, type: String, label: String? = nil, action: String? = nil, `default`: String? = nil, hint: String? = nil, options: [String]? = nil, countdown: Int64? = nil) {
        self.name = name
        self.type = type
        self.label = label
        self.action = action
        self.`default` = `default`
        self.hint = hint
        self.options = options
        self.countdown = countdown
    }
}

public struct M2SourceLoginSubmitParams: Codable, Sendable {
    public let sourceId: String
    public let fields: [String: String]?
    public let action: String?
    public let responseBody: String?

    public init(sourceId: String, fields: [String: String]? = nil, action: String? = nil, responseBody: String? = nil) {
        self.sourceId = sourceId
        self.fields = fields
        self.action = action
        self.responseBody = responseBody
    }
}

public struct M2SourceLoginSubmitData: Codable, Sendable {
    public let sourceId: String
    public let mode: M2SourceLoginSubmitDataMode
    public let request: M2HostHttpRequest?
    public let updatedLoginHeader: ReaderM1JSONValue?
    public let updatedLoginInfo: ReaderM1JSONValue?

    public init(sourceId: String, mode: M2SourceLoginSubmitDataMode, request: M2HostHttpRequest? = nil, updatedLoginHeader: ReaderM1JSONValue? = nil, updatedLoginInfo: ReaderM1JSONValue? = nil) {
        self.sourceId = sourceId
        self.mode = mode
        self.request = request
        self.updatedLoginHeader = updatedLoginHeader
        self.updatedLoginInfo = updatedLoginInfo
    }
}

/// Wire values of M2SourceLoginSubmitDataMode.
public enum M2SourceLoginSubmitDataMode: String, Codable, Sendable, CaseIterable {
    case form = "form"
    case webview = "webview"
    case none = "none"
}

public struct M2HttpExecuteHostRequest: Codable, Sendable {
    public let protocolVersion: Int64
    public let requestId: Int64
    public let type: M2HttpExecuteHostRequestType
    public let operationId: Int64
    public let capability: M2HttpExecuteHostRequestCapability
    public let params: M2HostHttpRequest
    public let deliveryId: Int64?

    public init(protocolVersion: Int64, requestId: Int64, type: M2HttpExecuteHostRequestType = .hostRequest, operationId: Int64, capability: M2HttpExecuteHostRequestCapability = .httpExecute, params: M2HostHttpRequest, deliveryId: Int64? = nil) {
        self.protocolVersion = protocolVersion
        self.requestId = requestId
        self.type = type
        self.operationId = operationId
        self.capability = capability
        self.params = params
        self.deliveryId = deliveryId
    }
}

/// Wire values of M2HttpExecuteHostRequestType.
public enum M2HttpExecuteHostRequestType: String, Codable, Sendable, CaseIterable {
    case hostRequest = "host.request"
}

/// Wire values of M2HttpExecuteHostRequestCapability.
public enum M2HttpExecuteHostRequestCapability: String, Codable, Sendable, CaseIterable {
    case httpExecute = "http.execute"
}

public struct M2CookieGetHostRequest: Codable, Sendable {
    public let protocolVersion: Int64
    public let requestId: Int64
    public let type: M2CookieGetHostRequestType
    public let operationId: Int64
    public let capability: M2CookieGetHostRequestCapability
    public let params: M2HostCookieGetRequest
    public let deliveryId: Int64?

    public init(protocolVersion: Int64, requestId: Int64, type: M2CookieGetHostRequestType = .hostRequest, operationId: Int64, capability: M2CookieGetHostRequestCapability = .cookieGet, params: M2HostCookieGetRequest, deliveryId: Int64? = nil) {
        self.protocolVersion = protocolVersion
        self.requestId = requestId
        self.type = type
        self.operationId = operationId
        self.capability = capability
        self.params = params
        self.deliveryId = deliveryId
    }
}

/// Wire values of M2CookieGetHostRequestType.
public enum M2CookieGetHostRequestType: String, Codable, Sendable, CaseIterable {
    case hostRequest = "host.request"
}

/// Wire values of M2CookieGetHostRequestCapability.
public enum M2CookieGetHostRequestCapability: String, Codable, Sendable, CaseIterable {
    case cookieGet = "cookie.get"
}

public struct M2CookieSetHostRequest: Codable, Sendable {
    public let protocolVersion: Int64
    public let requestId: Int64
    public let type: M2CookieSetHostRequestType
    public let operationId: Int64
    public let capability: M2CookieSetHostRequestCapability
    public let params: M2HostCookieSetRequest
    public let deliveryId: Int64?

    public init(protocolVersion: Int64, requestId: Int64, type: M2CookieSetHostRequestType = .hostRequest, operationId: Int64, capability: M2CookieSetHostRequestCapability = .cookieSet, params: M2HostCookieSetRequest, deliveryId: Int64? = nil) {
        self.protocolVersion = protocolVersion
        self.requestId = requestId
        self.type = type
        self.operationId = operationId
        self.capability = capability
        self.params = params
        self.deliveryId = deliveryId
    }
}

/// Wire values of M2CookieSetHostRequestType.
public enum M2CookieSetHostRequestType: String, Codable, Sendable, CaseIterable {
    case hostRequest = "host.request"
}

/// Wire values of M2CookieSetHostRequestCapability.
public enum M2CookieSetHostRequestCapability: String, Codable, Sendable, CaseIterable {
    case cookieSet = "cookie.set"
}

public struct M2WebViewEvaluateJavaScriptHostRequest: Codable, Sendable {
    public let protocolVersion: Int64
    public let requestId: Int64
    public let type: M2WebViewEvaluateJavaScriptHostRequestType
    public let operationId: Int64
    public let capability: M2WebViewEvaluateJavaScriptHostRequestCapability
    public let params: M2HostWebViewEvaluateJavaScriptRequest
    public let deliveryId: Int64?

    public init(protocolVersion: Int64, requestId: Int64, type: M2WebViewEvaluateJavaScriptHostRequestType = .hostRequest, operationId: Int64, capability: M2WebViewEvaluateJavaScriptHostRequestCapability = .webviewEvaluateJavaScript, params: M2HostWebViewEvaluateJavaScriptRequest, deliveryId: Int64? = nil) {
        self.protocolVersion = protocolVersion
        self.requestId = requestId
        self.type = type
        self.operationId = operationId
        self.capability = capability
        self.params = params
        self.deliveryId = deliveryId
    }
}

/// Wire values of M2WebViewEvaluateJavaScriptHostRequestType.
public enum M2WebViewEvaluateJavaScriptHostRequestType: String, Codable, Sendable, CaseIterable {
    case hostRequest = "host.request"
}

/// Wire values of M2WebViewEvaluateJavaScriptHostRequestCapability.
public enum M2WebViewEvaluateJavaScriptHostRequestCapability: String, Codable, Sendable, CaseIterable {
    case webviewEvaluateJavaScript = "webview.evaluateJavaScript"
}

public struct M2MediaDownloadHostRequest: Codable, Sendable {
    public let protocolVersion: Int64
    public let requestId: Int64
    public let type: M2MediaDownloadHostRequestType
    public let operationId: Int64
    public let capability: M2MediaDownloadHostRequestCapability
    public let params: M2HostMediaDownloadRequest
    public let deliveryId: Int64?

    public init(protocolVersion: Int64, requestId: Int64, type: M2MediaDownloadHostRequestType = .hostRequest, operationId: Int64, capability: M2MediaDownloadHostRequestCapability = .mediaDownload, params: M2HostMediaDownloadRequest, deliveryId: Int64? = nil) {
        self.protocolVersion = protocolVersion
        self.requestId = requestId
        self.type = type
        self.operationId = operationId
        self.capability = capability
        self.params = params
        self.deliveryId = deliveryId
    }
}

/// Wire values of M2MediaDownloadHostRequestType.
public enum M2MediaDownloadHostRequestType: String, Codable, Sendable, CaseIterable {
    case hostRequest = "host.request"
}

/// Wire values of M2MediaDownloadHostRequestCapability.
public enum M2MediaDownloadHostRequestCapability: String, Codable, Sendable, CaseIterable {
    case mediaDownload = "media.download"
}

public struct M2ProtocolErrorEvent: Codable, Sendable {
    public let deliveryId: Int64?
    public let protocolVersion: Int64
    public let requestId: Int64
    public let type: M2ProtocolErrorEventType
    public let error: M2ProtocolError

    public init(deliveryId: Int64? = nil, protocolVersion: Int64, requestId: Int64, type: M2ProtocolErrorEventType = .error, error: M2ProtocolError) {
        self.deliveryId = deliveryId
        self.protocolVersion = protocolVersion
        self.requestId = requestId
        self.type = type
        self.error = error
    }
}

/// Wire values of M2ProtocolErrorEventType.
public enum M2ProtocolErrorEventType: String, Codable, Sendable, CaseIterable {
    case error = "error"
}

public struct M2BrowserInteractiveHostRequest: Codable, Sendable {
    public let protocolVersion: Int64
    public let requestId: Int64
    public let type: M2BrowserInteractiveHostRequestType
    public let operationId: Int64
    public let capability: M2BrowserInteractiveHostRequestCapability
    public let params: M2HostBrowserInteractiveRequest
    public let deliveryId: Int64?

    public init(protocolVersion: Int64, requestId: Int64, type: M2BrowserInteractiveHostRequestType = .hostRequest, operationId: Int64, capability: M2BrowserInteractiveHostRequestCapability = .browserInteractive, params: M2HostBrowserInteractiveRequest, deliveryId: Int64? = nil) {
        self.protocolVersion = protocolVersion
        self.requestId = requestId
        self.type = type
        self.operationId = operationId
        self.capability = capability
        self.params = params
        self.deliveryId = deliveryId
    }
}

/// Wire values of M2BrowserInteractiveHostRequestType.
public enum M2BrowserInteractiveHostRequestType: String, Codable, Sendable, CaseIterable {
    case hostRequest = "host.request"
}

/// Wire values of M2BrowserInteractiveHostRequestCapability.
public enum M2BrowserInteractiveHostRequestCapability: String, Codable, Sendable, CaseIterable {
    case browserInteractive = "browser.interactive"
}

public struct M2CaptchaVerifyHostRequest: Codable, Sendable {
    public let protocolVersion: Int64
    public let requestId: Int64
    public let type: M2CaptchaVerifyHostRequestType
    public let operationId: Int64
    public let capability: M2CaptchaVerifyHostRequestCapability
    public let params: M2HostCaptchaVerifyRequest
    public let deliveryId: Int64?

    public init(protocolVersion: Int64, requestId: Int64, type: M2CaptchaVerifyHostRequestType = .hostRequest, operationId: Int64, capability: M2CaptchaVerifyHostRequestCapability = .captchaVerify, params: M2HostCaptchaVerifyRequest, deliveryId: Int64? = nil) {
        self.protocolVersion = protocolVersion
        self.requestId = requestId
        self.type = type
        self.operationId = operationId
        self.capability = capability
        self.params = params
        self.deliveryId = deliveryId
    }
}

/// Wire values of M2CaptchaVerifyHostRequestType.
public enum M2CaptchaVerifyHostRequestType: String, Codable, Sendable, CaseIterable {
    case hostRequest = "host.request"
}

/// Wire values of M2CaptchaVerifyHostRequestCapability.
public enum M2CaptchaVerifyHostRequestCapability: String, Codable, Sendable, CaseIterable {
    case captchaVerify = "captcha.verify"
}
