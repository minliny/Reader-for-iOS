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

// Command params models: 249 definitions.
/// Params schema `BookChapterReviewParams` (7 declared properties).
public struct BookChapterReviewParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterUrl: String?
    public let reviewResponse: String?
    public let reviewRequest: ReaderJSONValue?
    public let source: ReaderJSONValue?
    public let reviewUrl: String?

    public init(sourceId: String, bookId: String, chapterUrl: String? = nil, reviewResponse: String? = nil, reviewRequest: ReaderJSONValue? = nil, source: ReaderJSONValue? = nil, reviewUrl: String? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterUrl = chapterUrl
        self.reviewResponse = reviewResponse
        self.reviewRequest = reviewRequest
        self.source = source
        self.reviewUrl = reviewUrl
    }
}

/// Params schema `BookDetailParams` (7 declared properties).
public struct BookDetailParams: Codable, Sendable {
    public let preparationRevision: Int64?
    public let sourceId: String
    public let book: ReaderJSONValue
    public let detailResponse: String?
    public let detailRequest: ReaderJSONValue?
    public let source: ReaderJSONValue?
    public let bookUrl: String?

    public init(preparationRevision: Int64? = nil, sourceId: String, book: ReaderJSONValue, detailResponse: String? = nil, detailRequest: ReaderJSONValue? = nil, source: ReaderJSONValue? = nil, bookUrl: String? = nil) {
        self.preparationRevision = preparationRevision
        self.sourceId = sourceId
        self.book = book
        self.detailResponse = detailResponse
        self.detailRequest = detailRequest
        self.source = source
        self.bookUrl = bookUrl
    }
}

/// Params schema `BookHighlightCreateParams` (14 declared properties).
public struct BookHighlightCreateParams: Codable, Sendable {
    public let time: ReaderJSONValue?
    public let bookUrl: String?
    public let chapterUrl: String?
    public let bookName: String?
    public let bookAuthor: String?
    public let chapterIndex: Int64?
    public let chapterPos: Int64?
    public let chapterPosEnd: Int64?
    public let layoutTitleLength: Int64?
    public let chapterName: String?
    public let bookText: String?
    public let style: String?
    public let note: String?
    public let positionScope: ReaderJSONValue?

    public init(time: ReaderJSONValue? = nil, bookUrl: String? = nil, chapterUrl: String? = nil, bookName: String? = nil, bookAuthor: String? = nil, chapterIndex: Int64? = nil, chapterPos: Int64? = nil, chapterPosEnd: Int64? = nil, layoutTitleLength: Int64? = nil, chapterName: String? = nil, bookText: String? = nil, style: String? = nil, note: String? = nil, positionScope: ReaderJSONValue? = nil) {
        self.time = time
        self.bookUrl = bookUrl
        self.chapterUrl = chapterUrl
        self.bookName = bookName
        self.bookAuthor = bookAuthor
        self.chapterIndex = chapterIndex
        self.chapterPos = chapterPos
        self.chapterPosEnd = chapterPosEnd
        self.layoutTitleLength = layoutTitleLength
        self.chapterName = chapterName
        self.bookText = bookText
        self.style = style
        self.note = note
        self.positionScope = positionScope
    }
}

/// Params schema `BookHighlightUpdateParams` (14 declared properties).
public struct BookHighlightUpdateParams: Codable, Sendable {
    public let time: Int64
    public let bookUrl: String?
    public let chapterUrl: ReaderJSONValue?
    public let bookName: ReaderJSONValue?
    public let bookAuthor: ReaderJSONValue?
    public let chapterIndex: ReaderJSONValue?
    public let chapterPos: ReaderJSONValue?
    public let chapterPosEnd: ReaderJSONValue?
    public let layoutTitleLength: ReaderJSONValue?
    public let chapterName: ReaderJSONValue?
    public let bookText: ReaderJSONValue?
    public let style: ReaderJSONValue?
    public let note: ReaderJSONValue?
    public let positionScope: ReaderJSONValue?

    public init(time: Int64, bookUrl: String? = nil, chapterUrl: ReaderJSONValue? = nil, bookName: ReaderJSONValue? = nil, bookAuthor: ReaderJSONValue? = nil, chapterIndex: ReaderJSONValue? = nil, chapterPos: ReaderJSONValue? = nil, chapterPosEnd: ReaderJSONValue? = nil, layoutTitleLength: ReaderJSONValue? = nil, chapterName: ReaderJSONValue? = nil, bookText: ReaderJSONValue? = nil, style: ReaderJSONValue? = nil, note: ReaderJSONValue? = nil, positionScope: ReaderJSONValue? = nil) {
        self.time = time
        self.bookUrl = bookUrl
        self.chapterUrl = chapterUrl
        self.bookName = bookName
        self.bookAuthor = bookAuthor
        self.chapterIndex = chapterIndex
        self.chapterPos = chapterPos
        self.chapterPosEnd = chapterPosEnd
        self.layoutTitleLength = layoutTitleLength
        self.chapterName = chapterName
        self.bookText = bookText
        self.style = style
        self.note = note
        self.positionScope = positionScope
    }
}

/// Params schema `BookSearchParams` (8 declared properties).
public struct BookSearchParams: Codable, Sendable {
    public let sourceId: String
    public let searchResponse: String?
    public let searchRequest: ReaderJSONValue?
    public let source: ReaderJSONValue?
    public let keyword: String?
    public let page: Int64?
    public let pageReceipt: Bool?
    public let expectedSourceVersion: String?

    public init(sourceId: String, searchResponse: String? = nil, searchRequest: ReaderJSONValue? = nil, source: ReaderJSONValue? = nil, keyword: String? = nil, page: Int64? = nil, pageReceipt: Bool? = nil, expectedSourceVersion: String? = nil) {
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

/// Params schema `BookTocParams` (8 declared properties).
public struct BookTocParams: Codable, Sendable {
    public let preparationRevision: Int64?
    public let sourceId: String
    public let bookId: String
    public let tocResponse: String?
    public let tocRequest: ReaderJSONValue?
    public let source: ReaderJSONValue?
    public let tocUrl: String?
    public let variables: ReaderJSONValue?

    public init(preparationRevision: Int64? = nil, sourceId: String, bookId: String, tocResponse: String? = nil, tocRequest: ReaderJSONValue? = nil, source: ReaderJSONValue? = nil, tocUrl: String? = nil, variables: ReaderJSONValue? = nil) {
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

/// Params schema `BookshelfGroupAssignParams` (3 declared properties).
public struct BookshelfGroupAssignParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let group: String

    public init(sourceId: String, bookId: String, group: String) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.group = group
    }
}

/// Params schema `BookshelfManagementApplyParams` (3 declared properties).
public struct BookshelfManagementApplyParams: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64
    public let mutation: ReaderJSONValue

    public init(operationId: String, sequence: Int64, mutation: ReaderJSONValue) {
        self.operationId = operationId
        self.sequence = sequence
        self.mutation = mutation
    }
}

/// Params schema `BookshelfManagementQueryParams` (2 declared properties).
public struct BookshelfManagementQueryParams: Codable, Sendable {
    public let operationId: ReaderJSONValue?
    public let expected: ReaderJSONValue?

    public init(operationId: ReaderJSONValue? = nil, expected: ReaderJSONValue? = nil) {
        self.operationId = operationId
        self.expected = expected
    }
}

/// Params schema `CacheBookPrefetchParams` (10 declared properties).
public struct CacheBookPrefetchParams: Codable, Sendable {
    public let preparationRevision: Int64?
    public let sourceId: String
    public let bookId: String
    public let chapterRange: [ReaderJSONValue]
    public let priority: Int64?
    public let requestedAt: Int64?
    public let contentKind: String?
    public let operationId: String?
    public let sequence: Int64?
    public let progressEvents: Bool?

    public init(preparationRevision: Int64? = nil, sourceId: String, bookId: String, chapterRange: [ReaderJSONValue], priority: Int64? = nil, requestedAt: Int64? = nil, contentKind: String? = nil, operationId: String? = nil, sequence: Int64? = nil, progressEvents: Bool? = nil) {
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

/// Params schema `CacheBookStatusParams` (4 declared properties).
public struct CacheBookStatusParams: Codable, Sendable {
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

/// Params schema `CacheChapterMaterializationReportParams` (10 declared properties).
public struct CacheChapterMaterializationReportParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let token: String
    public let outcome: String
    public let errorCode: String?
    public let reportedAt: Int64?
    public let manga: ReaderJSONValue?
    public let operationId: String?
    public let sequence: Int64?

    public init(sourceId: String, bookId: String, chapterIndex: Int64, token: String, outcome: String, errorCode: String? = nil, reportedAt: Int64? = nil, manga: ReaderJSONValue? = nil, operationId: String? = nil, sequence: Int64? = nil) {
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

/// Params schema `CacheClearOperationQueryParams` (2 declared properties).
public struct CacheClearOperationQueryParams: Codable, Sendable {
    public let operationId: ReaderJSONValue?
    public let expected: ReaderJSONValue?

    public init(operationId: ReaderJSONValue? = nil, expected: ReaderJSONValue? = nil) {
        self.operationId = operationId
        self.expected = expected
    }
}

/// Params schema `CacheClearParams` has no declared properties.
public struct CacheClearParams: Codable, Sendable {
    public init() {}
}

/// Params schema `CacheDownloadTaskParams` (6 declared properties).
public struct CacheDownloadTaskParams: Codable, Sendable {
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

/// Params schema `CacheStorageCleanupOperationQueryParams` (1 declared properties).
public struct CacheStorageCleanupOperationQueryParams: Codable, Sendable {
    public let operationId: String

    public init(operationId: String) {
        self.operationId = operationId
    }
}

/// Params schema `CacheStorageCleanupOperationSettleParams` (3 declared properties).
public struct CacheStorageCleanupOperationSettleParams: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64
    public let acknowledgedHostFiles: [ReaderJSONValue]

    public init(operationId: String, sequence: Int64, acknowledgedHostFiles: [ReaderJSONValue]) {
        self.operationId = operationId
        self.sequence = sequence
        self.acknowledgedHostFiles = acknowledgedHostFiles
    }
}

/// Params schema `CacheStorageParams` (12 declared properties).
public struct CacheStorageParams: Codable, Sendable {
    public let retainCompletedQueue: Bool?
    public let retainedChapters: [ReaderJSONValue]?
    public let protectedChapters: [ReaderJSONValue]?
    public let reason: String?
    public let nowSeconds: ReaderJSONValue?
    public let ttlSeconds: ReaderJSONValue?
    public let capacityBytes: ReaderJSONValue?
    public let hostImageChapters: [ReaderJSONValue]?
    public let completedQueueAfter: ReaderJSONValue?
    public let contentScope: String?
    public let operationId: String?
    public let sequence: Int64?

    public init(retainCompletedQueue: Bool? = nil, retainedChapters: [ReaderJSONValue]? = nil, protectedChapters: [ReaderJSONValue]? = nil, reason: String? = nil, nowSeconds: ReaderJSONValue? = nil, ttlSeconds: ReaderJSONValue? = nil, capacityBytes: ReaderJSONValue? = nil, hostImageChapters: [ReaderJSONValue]? = nil, completedQueueAfter: ReaderJSONValue? = nil, contentScope: String? = nil, operationId: String? = nil, sequence: Int64? = nil) {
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

/// Params schema `ChangeBookSourceParams` (4 declared properties).
public struct ChangeBookSourceParams: Codable, Sendable {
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

/// Params schema `ChangeCoverParams` (3 declared properties).
public struct ChangeCoverParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let sourceIds: [String]

    public init(sourceId: String, bookId: String, sourceIds: [String]) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.sourceIds = sourceIds
    }
}

/// Params schema `ChapterContentParams` (16 declared properties).
public struct ChapterContentParams: Codable, Sendable {
    public let directoryTargetProof: ReaderJSONValue?
    public let preparationRevision: Int64?
    public let cacheOnly: Bool?
    public let forceRefresh: Bool?
    public let sourceId: String
    public let bookId: String
    public let chapterTitle: String?
    public let chapterIndex: Int64?
    public let chapterResponse: String?
    public let chapterRequest: ReaderJSONValue?
    public let jsRule: String?
    public let source: ReaderJSONValue?
    public let chapterUrl: String?
    public let variables: ReaderJSONValue?
    public let upgradeCachedContent: Bool?
    public let positionContext: ReaderJSONValue?

    public init(directoryTargetProof: ReaderJSONValue? = nil, preparationRevision: Int64? = nil, cacheOnly: Bool? = nil, forceRefresh: Bool? = nil, sourceId: String, bookId: String, chapterTitle: String? = nil, chapterIndex: Int64? = nil, chapterResponse: String? = nil, chapterRequest: ReaderJSONValue? = nil, jsRule: String? = nil, source: ReaderJSONValue? = nil, chapterUrl: String? = nil, variables: ReaderJSONValue? = nil, upgradeCachedContent: Bool? = nil, positionContext: ReaderJSONValue? = nil) {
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

/// Params schema `ChineseConversionPutParams` (1 declared properties).
public struct ChineseConversionPutParams: Codable, Sendable {
    public let mode: ReaderJSONValue

    public init(mode: ReaderJSONValue) {
        self.mode = mode
    }
}

/// Params schema `ContentEditDeleteParams` (3 declared properties).
public struct ContentEditDeleteParams: Codable, Sendable {
    public let editId: Int64?
    public let sourceId: String?
    public let bookId: String?

    public init(editId: Int64? = nil, sourceId: String? = nil, bookId: String? = nil) {
        self.editId = editId
        self.sourceId = sourceId
        self.bookId = bookId
    }
}

/// Params schema `ContentEditGetParams` (3 declared properties).
public struct ContentEditGetParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64

    public init(sourceId: String, bookId: String, chapterIndex: Int64) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
    }
}

/// Params schema `ContentEditListParams` (2 declared properties).
public struct ContentEditListParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String

    public init(sourceId: String, bookId: String) {
        self.sourceId = sourceId
        self.bookId = bookId
    }
}

/// Params schema `ContentEditPutParams` (5 declared properties).
public struct ContentEditPutParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let editedContent: String?
    public let editedAt: Int64?

    public init(sourceId: String, bookId: String, chapterIndex: Int64, editedContent: String? = nil, editedAt: Int64? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.editedContent = editedContent
        self.editedAt = editedAt
    }
}

/// Params schema `DictRuleDeleteParams` (1 declared properties).
public struct DictRuleDeleteParams: Codable, Sendable {
    public let name: String

    public init(name: String) {
        self.name = name
    }
}

/// Params schema `DictRulePutParams` (5 declared properties).
public struct DictRulePutParams: Codable, Sendable {
    public let name: String
    public let urlRule: String?
    public let showRule: String?
    public let enabled: Bool?
    public let sortNumber: Int64?

    public init(name: String, urlRule: String? = nil, showRule: String? = nil, enabled: Bool? = nil, sortNumber: Int64? = nil) {
        self.name = name
        self.urlRule = urlRule
        self.showRule = showRule
        self.enabled = enabled
        self.sortNumber = sortNumber
    }
}

/// Params schema `DictRuleQueryParams` (4 declared properties).
public struct DictRuleQueryParams: Codable, Sendable {
    public let ruleName: String
    public let word: String
    public let dictResponse: String?
    public let dictRequest: ReaderJSONValue?

    public init(ruleName: String, word: String, dictResponse: String? = nil, dictRequest: ReaderJSONValue? = nil) {
        self.ruleName = ruleName
        self.word = word
        self.dictResponse = dictResponse
        self.dictRequest = dictRequest
    }
}

/// Params schema `DirectoryRulesParamsV2` (3 declared properties).
public struct DirectoryRulesParamsV2: Codable, Sendable {
    public let sourceId: ReaderJSONValue
    public let bookId: String
    public let rules: [ReaderJSONValue]

    public init(sourceId: ReaderJSONValue, bookId: String, rules: [ReaderJSONValue]) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.rules = rules
    }
}

/// Params schema `DirectoryRulesPrepareParamsV2` (3 declared properties).
public struct DirectoryRulesPrepareParamsV2: Codable, Sendable {
    public let sourceId: ReaderJSONValue
    public let bookId: String
    public let rules: [ReaderJSONValue]?

    public init(sourceId: ReaderJSONValue, bookId: String, rules: [ReaderJSONValue]? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.rules = rules
    }
}

/// Params schema `DirectoryTargetResolveParamsV2` (6 declared properties).
public struct DirectoryTargetResolveParamsV2: Codable, Sendable {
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

/// Params schema `DirectoryViewOpenParams` (8 declared properties).
public struct DirectoryViewOpenParams: Codable, Sendable {
    public let bookId: String
    public let collapsedNodeIds: [String]?
    public let query: String?
    public let descending: Bool?
    public let chapterIndex: Int64?
    public let chapterOffsetScalar: Int64?
    public let anchorNodeId: String?
    public let limit: Int64?

    public init(bookId: String, collapsedNodeIds: [String]? = nil, query: String? = nil, descending: Bool? = nil, chapterIndex: Int64? = nil, chapterOffsetScalar: Int64? = nil, anchorNodeId: String? = nil, limit: Int64? = nil) {
        self.bookId = bookId
        self.collapsedNodeIds = collapsedNodeIds
        self.query = query
        self.descending = descending
        self.chapterIndex = chapterIndex
        self.chapterOffsetScalar = chapterOffsetScalar
        self.anchorNodeId = anchorNodeId
        self.limit = limit
    }
}

/// Params schema `DirectoryViewOpenParamsV2` (9 declared properties).
public struct DirectoryViewOpenParamsV2: Codable, Sendable {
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

/// Params schema `DirectoryViewPageParams` (4 declared properties).
public struct DirectoryViewPageParams: Codable, Sendable {
    public let bookId: String
    public let viewId: String
    public let offset: Int64
    public let limit: Int64

    public init(bookId: String, viewId: String, offset: Int64, limit: Int64) {
        self.bookId = bookId
        self.viewId = viewId
        self.offset = offset
        self.limit = limit
    }
}

/// Params schema `DirectoryViewPageParamsV2` (7 declared properties).
public struct DirectoryViewPageParamsV2: Codable, Sendable {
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

/// Params schema `DirectoryViewTargetResolveParams` (3 declared properties).
public struct DirectoryViewTargetResolveParams: Codable, Sendable {
    public let bookId: String
    public let viewId: String
    public let nodeId: String

    public init(bookId: String, viewId: String, nodeId: String) {
        self.bookId = bookId
        self.viewId = viewId
        self.nodeId = nodeId
    }
}

/// Params schema `DownloadOperationQueryParams` (6 declared properties).
public struct DownloadOperationQueryParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let operationId: String?
    public let expected: ReaderJSONValue?
    public let action: String
    public let chapterIndex: Int64?

    public init(sourceId: String, bookId: String, operationId: String? = nil, expected: ReaderJSONValue? = nil, action: String, chapterIndex: Int64? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.operationId = operationId
        self.expected = expected
        self.action = action
        self.chapterIndex = chapterIndex
    }
}

/// Params schema `DownloadOperationSettleParams` (7 declared properties).
public struct DownloadOperationSettleParams: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64
    public let payloadFingerprint: String
    public let sourceId: String
    public let bookId: String
    public let action: String
    public let chapterIndex: Int64?

    public init(operationId: String, sequence: Int64, payloadFingerprint: String, sourceId: String, bookId: String, action: String, chapterIndex: Int64? = nil) {
        self.operationId = operationId
        self.sequence = sequence
        self.payloadFingerprint = payloadFingerprint
        self.sourceId = sourceId
        self.bookId = bookId
        self.action = action
        self.chapterIndex = chapterIndex
    }
}

/// Params schema `HostBrowserInteractiveRequest` (4 declared properties).
public struct HostBrowserInteractiveRequest: Codable, Sendable {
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

/// Params schema `HostCacheGetRequest` (2 declared properties).
public struct HostCacheGetRequest: Codable, Sendable {
    public let namespace: String
    public let key: String

    public init(namespace: String, key: String) {
        self.namespace = namespace
        self.key = key
    }
}

/// Params schema `HostCachePutRequest` (5 declared properties).
public struct HostCachePutRequest: Codable, Sendable {
    public let namespace: String
    public let key: String
    public let value: String?
    public let valueBase64: String?
    public let ttlMillis: Int64?

    public init(namespace: String, key: String, value: String? = nil, valueBase64: String? = nil, ttlMillis: Int64? = nil) {
        self.namespace = namespace
        self.key = key
        self.value = value
        self.valueBase64 = valueBase64
        self.ttlMillis = ttlMillis
    }
}

/// Params schema `HostCaptchaVerifyRequest` (1 declared properties).
public struct HostCaptchaVerifyRequest: Codable, Sendable {
    public let imageUrl: String

    public init(imageUrl: String) {
        self.imageUrl = imageUrl
    }
}

/// Params schema `HostCompleteParams` (2 declared properties).
public struct HostCompleteParams: Codable, Sendable {
    public let operationId: Int64
    public let result: ReaderJSONValue

    public init(operationId: Int64, result: ReaderJSONValue) {
        self.operationId = operationId
        self.result = result
    }
}

/// Params schema `HostCookieSetRequest` (3 declared properties).
public struct HostCookieSetRequest: Codable, Sendable {
    public let cookie: ReaderJSONValue
    public let url: String?
    public let sessionId: String?

    public init(cookie: ReaderJSONValue, url: String? = nil, sessionId: String? = nil) {
        self.cookie = cookie
        self.url = url
        self.sessionId = sessionId
    }
}

/// Params schema `HostFileReadRequest` (4 declared properties).
public struct HostFileReadRequest: Codable, Sendable {
    public let path: String
    public let encoding: String?
    public let byteOffset: Int64?
    public let maxBytes: Int64?

    public init(path: String, encoding: String? = nil, byteOffset: Int64? = nil, maxBytes: Int64? = nil) {
        self.path = path
        self.encoding = encoding
        self.byteOffset = byteOffset
        self.maxBytes = maxBytes
    }
}

/// Params schema `HostFileWriteRequest` (6 declared properties).
public struct HostFileWriteRequest: Codable, Sendable {
    public let path: String
    public let content: String?
    public let contentBase64: String?
    public let encoding: String?
    public let createDirectories: Bool?
    public let append: Bool?

    public init(path: String, content: String? = nil, contentBase64: String? = nil, encoding: String? = nil, createDirectories: Bool? = nil, append: Bool? = nil) {
        self.path = path
        self.content = content
        self.contentBase64 = contentBase64
        self.encoding = encoding
        self.createDirectories = createDirectories
        self.append = append
    }
}

/// Params schema `HostLogEmitRequest` (4 declared properties).
public struct HostLogEmitRequest: Codable, Sendable {
    public let level: ReaderJSONValue
    public let message: String
    public let target: String?
    public let fields: ReaderJSONValue?

    public init(level: ReaderJSONValue, message: String, target: String? = nil, fields: ReaderJSONValue? = nil) {
        self.level = level
        self.message = message
        self.target = target
        self.fields = fields
    }
}

/// Params schema `HostPersistenceGetRequest` (2 declared properties).
public struct HostPersistenceGetRequest: Codable, Sendable {
    public let namespace: String
    public let key: String

    public init(namespace: String, key: String) {
        self.namespace = namespace
        self.key = key
    }
}

/// Params schema `HostPersistencePutRequest` (5 declared properties).
public struct HostPersistencePutRequest: Codable, Sendable {
    public let namespace: String
    public let key: String
    public let value: String?
    public let valueBase64: String?
    public let expectedRevision: String?

    public init(namespace: String, key: String, value: String? = nil, valueBase64: String? = nil, expectedRevision: String? = nil) {
        self.namespace = namespace
        self.key = key
        self.value = value
        self.valueBase64 = valueBase64
        self.expectedRevision = expectedRevision
    }
}

/// Params schema `HostSmokeParams` (2 declared properties).
public struct HostSmokeParams: Codable, Sendable {
    public let capability: ReaderJSONValue?
    public let params: ReaderJSONValue?

    public init(capability: ReaderJSONValue? = nil, params: ReaderJSONValue? = nil) {
        self.capability = capability
        self.params = params
    }
}

/// Params schema `HostSourceActionRequest` (3 declared properties).
public struct HostSourceActionRequest: Codable, Sendable {
    public let action: String
    public let message: String?
    public let sourceId: String?

    public init(action: String, message: String? = nil, sourceId: String? = nil) {
        self.action = action
        self.message = message
        self.sourceId = sourceId
    }
}

/// Params schema `HostSystemInfoRequest` (1 declared properties).
public struct HostSystemInfoRequest: Codable, Sendable {
    public let keys: [String]?

    public init(keys: [String]? = nil) {
        self.keys = keys
    }
}

/// Params schema `HostWebViewEvaluateJavaScriptRequest` (7 declared properties).
public struct HostWebViewEvaluateJavaScriptRequest: Codable, Sendable {
    public let resourceUrlMatcherJavaScript: String?
    public let document: ReaderJSONValue
    public let javaScript: String
    public let headers: ReaderJSONValue?
    public let settleDelayMillis: Int64?
    public let timeoutMillis: Int64?
    public let profileId: String?

    public init(resourceUrlMatcherJavaScript: String? = nil, document: ReaderJSONValue, javaScript: String, headers: ReaderJSONValue? = nil, settleDelayMillis: Int64? = nil, timeoutMillis: Int64? = nil, profileId: String? = nil) {
        self.resourceUrlMatcherJavaScript = resourceUrlMatcherJavaScript
        self.document = document
        self.javaScript = javaScript
        self.headers = headers
        self.settleDelayMillis = settleDelayMillis
        self.timeoutMillis = timeoutMillis
        self.profileId = profileId
    }
}

/// Params schema `HttpTtsImportParams` (2 declared properties).
public struct HttpTtsImportParams: Codable, Sendable {
    public let json: String
    public let replaceExisting: Bool?

    public init(json: String, replaceExisting: Bool? = nil) {
        self.json = json
        self.replaceExisting = replaceExisting
    }
}

/// Params schema `ImportFinalizeParams` has no declared properties.
public struct ImportFinalizeParams: Codable, Sendable {
    public init() {}
}

/// Params schema `ImportParseParams` has no declared properties.
public struct ImportParseParams: Codable, Sendable {
    public init() {}
}

/// Params schema `ImportPersistParams` has no declared properties.
public struct ImportPersistParams: Codable, Sendable {
    public init() {}
}

/// Params schema `ImportRollbackParams` has no declared properties.
public struct ImportRollbackParams: Codable, Sendable {
    public init() {}
}

/// Params schema `LibraryPackageExportParams` (1 declared properties).
public struct LibraryPackageExportParams: Codable, Sendable {
    public let password: String

    public init(password: String) {
        self.password = password
    }
}

/// Params schema `LibraryPackageInspectParams` (4 declared properties).
public struct LibraryPackageInspectParams: Codable, Sendable {
    public let includeLocalOriginals: Bool?
    public let includeSourceLibraryId: Bool?
    public let content: String
    public let password: String

    public init(includeLocalOriginals: Bool? = nil, includeSourceLibraryId: Bool? = nil, content: String, password: String) {
        self.includeLocalOriginals = includeLocalOriginals
        self.includeSourceLibraryId = includeSourceLibraryId
        self.content = content
        self.password = password
    }
}

/// Params schema `LibraryPackageRestoreApplyParams` (5 declared properties).
public struct LibraryPackageRestoreApplyParams: Codable, Sendable {
    public let operationId: String
    public let packageSha256: String
    public let password: String
    public let content: String
    public let quarantineRestoredRules: Bool?

    public init(operationId: String, packageSha256: String, password: String, content: String, quarantineRestoredRules: Bool? = nil) {
        self.operationId = operationId
        self.packageSha256 = packageSha256
        self.password = password
        self.content = content
        self.quarantineRestoredRules = quarantineRestoredRules
    }
}

/// Params schema `LibraryPackageRestoreStatusParams` (2 declared properties).
public struct LibraryPackageRestoreStatusParams: Codable, Sendable {
    public let operationId: String
    public let packageSha256: String

    public init(operationId: String, packageSha256: String) {
        self.operationId = operationId
        self.packageSha256 = packageSha256
    }
}

/// Params schema `LibraryResourceRestorePersistParams` (2 declared properties).
public struct LibraryResourceRestorePersistParams: Codable, Sendable {
    public let binding: ReaderJSONValue
    public let parsed: ReaderJSONValue

    public init(binding: ReaderJSONValue, parsed: ReaderJSONValue) {
        self.binding = binding
        self.parsed = parsed
    }
}

/// Params schema `LibraryResourceRestoreStatusParams` (1 declared properties).
public struct LibraryResourceRestoreStatusParams: Codable, Sendable {
    public let binding: ReaderJSONValue

    public init(binding: ReaderJSONValue) {
        self.binding = binding
    }
}

/// Params schema `LocalBookCatalogParams` (4 declared properties).
public struct LocalBookCatalogParams: Codable, Sendable {
    public let catalog: ReaderJSONValue
    public let entry: ReaderJSONValue
    public let chapters: [ReaderJSONValue]?
    public let resources: [ReaderJSONValue]?

    public init(catalog: ReaderJSONValue, entry: ReaderJSONValue, chapters: [ReaderJSONValue]? = nil, resources: [ReaderJSONValue]? = nil) {
        self.catalog = catalog
        self.entry = entry
        self.chapters = chapters
        self.resources = resources
    }
}

/// Params schema `LocalBookContentMetricsParams` (1 declared properties).
public struct LocalBookContentMetricsParams: Codable, Sendable {
    public let bookId: String

    public init(bookId: String) {
        self.bookId = bookId
    }
}

/// Params schema `LocalBookNavigationBackfillParams` (2 declared properties).
public struct LocalBookNavigationBackfillParams: Codable, Sendable {
    public let bookId: String
    public let filePath: String

    public init(bookId: String, filePath: String) {
        self.bookId = bookId
        self.filePath = filePath
    }
}

/// Params schema `LocalBookPositionArchiveListParams` (3 declared properties).
public struct LocalBookPositionArchiveListParams: Codable, Sendable {
    public let bookId: String
    public let offset: Int64?
    public let limit: Int64?

    public init(bookId: String, offset: Int64? = nil, limit: Int64? = nil) {
        self.bookId = bookId
        self.offset = offset
        self.limit = limit
    }
}

/// Params schema `MangaCacheClassifyBatchParams` (1 declared properties).
public struct MangaCacheClassifyBatchParams: Codable, Sendable {
    public let versions: [ReaderJSONValue]

    public init(versions: [ReaderJSONValue]) {
        self.versions = versions
    }
}

/// Params schema `MangaCacheEvictParams` (2 declared properties).
public struct MangaCacheEvictParams: Codable, Sendable {
    public let nowSeconds: Int64
    public let ttlSeconds: Int64

    public init(nowSeconds: Int64, ttlSeconds: Int64) {
        self.nowSeconds = nowSeconds
        self.ttlSeconds = ttlSeconds
    }
}

/// Params schema `MangaCacheEvictionClaimParams` (4 declared properties).
public struct MangaCacheEvictionClaimParams: Codable, Sendable {
    public let chapter: ReaderJSONValue
    public let manifestVersion: String
    public let nowSeconds: Int64?
    public let ttlSeconds: Int64?

    public init(chapter: ReaderJSONValue, manifestVersion: String, nowSeconds: Int64? = nil, ttlSeconds: Int64? = nil) {
        self.chapter = chapter
        self.manifestVersion = manifestVersion
        self.nowSeconds = nowSeconds
        self.ttlSeconds = ttlSeconds
    }
}

/// Params schema `MangaCacheEvictionCompleteParams` (2 declared properties).
public struct MangaCacheEvictionCompleteParams: Codable, Sendable {
    public let token: String
    public let removed: Bool

    public init(token: String, removed: Bool) {
        self.token = token
        self.removed = removed
    }
}

/// Params schema `MangaCacheEvictionPendingParams` has no declared properties.
public struct MangaCacheEvictionPendingParams: Codable, Sendable {
    public init() {}
}

/// Params schema `MangaCacheMaterializationAbortParams` (1 declared properties).
public struct MangaCacheMaterializationAbortParams: Codable, Sendable {
    public let token: String

    public init(token: String) {
        self.token = token
    }
}

/// Params schema `MangaCacheMaterializationCompleteParams` (4 declared properties).
public struct MangaCacheMaterializationCompleteParams: Codable, Sendable {
    public let chapter: ReaderJSONValue
    public let manifestVersion: String
    public let token: String
    public let resourceRefs: [String]

    public init(chapter: ReaderJSONValue, manifestVersion: String, token: String, resourceRefs: [String]) {
        self.chapter = chapter
        self.manifestVersion = manifestVersion
        self.token = token
        self.resourceRefs = resourceRefs
    }
}

/// Params schema `MangaCacheMaterializationPrepareParams` (3 declared properties).
public struct MangaCacheMaterializationPrepareParams: Codable, Sendable {
    public let chapter: ReaderJSONValue
    public let manifestVersion: String
    public let intent: String

    public init(chapter: ReaderJSONValue, manifestVersion: String, intent: String) {
        self.chapter = chapter
        self.manifestVersion = manifestVersion
        self.intent = intent
    }
}

/// Params schema `MangaCacheRecordReadParams` (3 declared properties).
public struct MangaCacheRecordReadParams: Codable, Sendable {
    public let chapter: ReaderJSONValue
    public let manifestVersion: String
    public let readAt: Int64

    public init(chapter: ReaderJSONValue, manifestVersion: String, readAt: Int64) {
        self.chapter = chapter
        self.manifestVersion = manifestVersion
        self.readAt = readAt
    }
}

/// Params schema `MangaCacheVersionParams` (2 declared properties).
public struct MangaCacheVersionParams: Codable, Sendable {
    public let chapter: ReaderJSONValue
    public let manifestVersion: String

    public init(chapter: ReaderJSONValue, manifestVersion: String) {
        self.chapter = chapter
        self.manifestVersion = manifestVersion
    }
}

/// Params schema `MangaChapterGetParams` (8 declared properties).
public struct MangaChapterGetParams: Codable, Sendable {
    public let directoryTargetProof: ReaderJSONValue?
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let policy: String?
    public let expectedManifestVersion: String?
    public let preparationRevision: Int64?
    public let anchor: ReaderJSONValue?

    public init(directoryTargetProof: ReaderJSONValue? = nil, sourceId: String, bookId: String, chapterIndex: Int64, policy: String? = nil, expectedManifestVersion: String? = nil, preparationRevision: Int64? = nil, anchor: ReaderJSONValue? = nil) {
        self.directoryTargetProof = directoryTargetProof
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.policy = policy
        self.expectedManifestVersion = expectedManifestVersion
        self.preparationRevision = preparationRevision
        self.anchor = anchor
    }
}

/// Params schema `MangaEntryGetParams` (4 declared properties).
public struct MangaEntryGetParams: Codable, Sendable {
    public let directoryTargetProof: ReaderJSONValue?
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64?

    public init(directoryTargetProof: ReaderJSONValue? = nil, sourceId: String, bookId: String, chapterIndex: Int64? = nil) {
        self.directoryTargetProof = directoryTargetProof
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
    }
}

/// Params schema `MangaPagesExtractParams` (8 declared properties).
public struct MangaPagesExtractParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterTitle: String?
    public let chapterResponse: String?
    public let chapterRequest: ReaderJSONValue?
    public let source: ReaderJSONValue?
    public let chapterUrl: String?
    public let variables: ReaderJSONValue?

    public init(sourceId: String, bookId: String, chapterTitle: String? = nil, chapterResponse: String? = nil, chapterRequest: ReaderJSONValue? = nil, source: ReaderJSONValue? = nil, chapterUrl: String? = nil, variables: ReaderJSONValue? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterTitle = chapterTitle
        self.chapterResponse = chapterResponse
        self.chapterRequest = chapterRequest
        self.source = source
        self.chapterUrl = chapterUrl
        self.variables = variables
    }
}

/// Params schema `MangaPagesWindowParams` (6 declared properties).
public struct MangaPagesWindowParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterId: String
    public let manifestVersion: String
    public let start: Int64
    public let limit: Int64

    public init(sourceId: String, bookId: String, chapterId: String, manifestVersion: String, start: Int64, limit: Int64) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterId = chapterId
        self.manifestVersion = manifestVersion
        self.start = start
        self.limit = limit
    }
}

/// Params schema `MangaResourceInspectParams` (3 declared properties).
public struct MangaResourceInspectParams: Codable, Sendable {
    public let transferId: String
    public let sha256: String
    public let bytes: Int64

    public init(transferId: String, sha256: String, bytes: Int64) {
        self.transferId = transferId
        self.sha256 = sha256
        self.bytes = bytes
    }
}

/// Params schema `MangaResourcePrepareParams` (5 declared properties).
public struct MangaResourcePrepareParams: Codable, Sendable {
    public let chapter: ReaderJSONValue
    public let manifestVersion: String
    public let resourceRef: String
    public let sourceRuleVersion: String
    public let transferId: String

    public init(chapter: ReaderJSONValue, manifestVersion: String, resourceRef: String, sourceRuleVersion: String, transferId: String) {
        self.chapter = chapter
        self.manifestVersion = manifestVersion
        self.resourceRef = resourceRef
        self.sourceRuleVersion = sourceRuleVersion
        self.transferId = transferId
    }
}

/// Params schema `MangaRetentionGetParams` (1 declared properties).
public struct MangaRetentionGetParams: Codable, Sendable {
    public let chapter: ReaderJSONValue

    public init(chapter: ReaderJSONValue) {
        self.chapter = chapter
    }
}

/// Params schema `MangaRetentionListParams` (2 declared properties).
public struct MangaRetentionListParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String

    public init(sourceId: String, bookId: String) {
        self.sourceId = sourceId
        self.bookId = bookId
    }
}

/// Params schema `MangaRetentionSetParams` (3 declared properties).
public struct MangaRetentionSetParams: Codable, Sendable {
    public let chapter: ReaderJSONValue
    public let retain: Bool
    public let retainedAt: Int64?

    public init(chapter: ReaderJSONValue, retain: Bool, retainedAt: Int64? = nil) {
        self.chapter = chapter
        self.retain = retain
        self.retainedAt = retainedAt
    }
}

/// Params schema `MangaSessionProtectParams` (2 declared properties).
public struct MangaSessionProtectParams: Codable, Sendable {
    public let chapters: [ReaderJSONValue]
    public let sessionEpoch: Int64

    public init(chapters: [ReaderJSONValue], sessionEpoch: Int64) {
        self.chapters = chapters
        self.sessionEpoch = sessionEpoch
    }
}

/// Params schema `MangaSessionReleaseParams` (2 declared properties).
public struct MangaSessionReleaseParams: Codable, Sendable {
    public let sessionEpoch: Int64
    public let expectedRuntimeEpoch: Int64?

    public init(sessionEpoch: Int64, expectedRuntimeEpoch: Int64? = nil) {
        self.sessionEpoch = sessionEpoch
        self.expectedRuntimeEpoch = expectedRuntimeEpoch
    }
}

/// Params schema `MangaSessionReplaceParams` (3 declared properties).
public struct MangaSessionReplaceParams: Codable, Sendable {
    public let chapters: [ReaderJSONValue]
    public let sessionEpoch: Int64
    public let expectedRuntimeEpoch: Int64

    public init(chapters: [ReaderJSONValue], sessionEpoch: Int64, expectedRuntimeEpoch: Int64) {
        self.chapters = chapters
        self.sessionEpoch = sessionEpoch
        self.expectedRuntimeEpoch = expectedRuntimeEpoch
    }
}

/// Params schema `MangaSessionRuntimeParams` has no declared properties.
public struct MangaSessionRuntimeParams: Codable, Sendable {
    public init() {}
}

/// Params schema `MangaSourceSwitchOperationParams` (9 declared properties).
public struct MangaSourceSwitchOperationParams: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64
    public let fromSourceId: String
    public let fromBookId: String
    public let expectedFrom: ReaderJSONValue
    public let expectedTarget: ReaderJSONValue
    public let firstImage: ReaderJSONValue
    public let targetPageOrdinal: Int64
    public let acceptApproximate: ReaderJSONValue

    public init(operationId: String, sequence: Int64, fromSourceId: String, fromBookId: String, expectedFrom: ReaderJSONValue, expectedTarget: ReaderJSONValue, firstImage: ReaderJSONValue, targetPageOrdinal: Int64, acceptApproximate: ReaderJSONValue) {
        self.operationId = operationId
        self.sequence = sequence
        self.fromSourceId = fromSourceId
        self.fromBookId = fromBookId
        self.expectedFrom = expectedFrom
        self.expectedTarget = expectedTarget
        self.firstImage = firstImage
        self.targetPageOrdinal = targetPageOrdinal
        self.acceptApproximate = acceptApproximate
    }
}

/// Params schema `MangaSourceSwitchOperationQueryParams` (2 declared properties).
public struct MangaSourceSwitchOperationQueryParams: Codable, Sendable {
    public let operationId: String?
    public let expected: ReaderJSONValue?

    public init(operationId: String? = nil, expected: ReaderJSONValue? = nil) {
        self.operationId = operationId
        self.expected = expected
    }
}

/// Params schema `MangaSourceSwitchParams` (7 declared properties).
public struct MangaSourceSwitchParams: Codable, Sendable {
    public let fromSourceId: String
    public let fromBookId: String
    public let expectedFrom: ReaderJSONValue
    public let expectedTarget: ReaderJSONValue
    public let firstImage: ReaderJSONValue
    public let targetPageOrdinal: Int64
    public let acceptApproximate: ReaderJSONValue

    public init(fromSourceId: String, fromBookId: String, expectedFrom: ReaderJSONValue, expectedTarget: ReaderJSONValue, firstImage: ReaderJSONValue, targetPageOrdinal: Int64, acceptApproximate: ReaderJSONValue) {
        self.fromSourceId = fromSourceId
        self.fromBookId = fromBookId
        self.expectedFrom = expectedFrom
        self.expectedTarget = expectedTarget
        self.firstImage = firstImage
        self.targetPageOrdinal = targetPageOrdinal
        self.acceptApproximate = acceptApproximate
    }
}

/// Params schema `ProcessingSettingsGetParams` (2 declared properties).
public struct ProcessingSettingsGetParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String

    public init(sourceId: String, bookId: String) {
        self.sourceId = sourceId
        self.bookId = bookId
    }
}

/// Params schema `ProcessingSettingsPutParams` (5 declared properties).
public struct ProcessingSettingsPutParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let useReplace: Bool?
    public let reSegment: Bool?
    public let upRemoveSameTitle: Bool?

    public init(sourceId: String, bookId: String, useReplace: Bool? = nil, reSegment: Bool? = nil, upRemoveSameTitle: Bool? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.useReplace = useReplace
        self.reSegment = reSegment
        self.upRemoveSameTitle = upRemoveSameTitle
    }
}

/// Params schema `ReadRecordAccumulateParams` (7 declared properties).
public struct ReadRecordAccumulateParams: Codable, Sendable {
    public let deviceId: String
    public let bookName: String
    public let author: String?
    public let elapsedMillis: Int64
    public let readAt: Int64
    public let operationId: String?
    public let sequence: Int64?

    public init(deviceId: String, bookName: String, author: String? = nil, elapsedMillis: Int64, readAt: Int64, operationId: String? = nil, sequence: Int64? = nil) {
        self.deviceId = deviceId
        self.bookName = bookName
        self.author = author
        self.elapsedMillis = elapsedMillis
        self.readAt = readAt
        self.operationId = operationId
        self.sequence = sequence
    }
}

/// Params schema `ReadRecordClearParams` has no declared properties.
public struct ReadRecordClearParams: Codable, Sendable {
    public init() {}
}

/// Params schema `ReadRecordCreateParams` (5 declared properties).
public struct ReadRecordCreateParams: Codable, Sendable {
    public let deviceId: String?
    public let bookName: String
    public let author: String?
    public let readTime: Int64?
    public let lastRead: Int64?

    public init(deviceId: String? = nil, bookName: String, author: String? = nil, readTime: Int64? = nil, lastRead: Int64? = nil) {
        self.deviceId = deviceId
        self.bookName = bookName
        self.author = author
        self.readTime = readTime
        self.lastRead = lastRead
    }
}

/// Params schema `ReadRecordDeleteByBookParams` (1 declared properties).
public struct ReadRecordDeleteByBookParams: Codable, Sendable {
    public let bookName: String

    public init(bookName: String) {
        self.bookName = bookName
    }
}

/// Params schema `ReadRecordDeleteParams` (2 declared properties).
public struct ReadRecordDeleteParams: Codable, Sendable {
    public let deviceId: String
    public let bookName: String

    public init(deviceId: String, bookName: String) {
        self.deviceId = deviceId
        self.bookName = bookName
    }
}

/// Params schema `ReadRecordListParams` (1 declared properties).
public struct ReadRecordListParams: Codable, Sendable {
    public let deviceId: String?

    public init(deviceId: String? = nil) {
        self.deviceId = deviceId
    }
}

/// Params schema `ReadRecordSummaryParams` (2 declared properties).
public struct ReadRecordSummaryParams: Codable, Sendable {
    public let query: String?
    public let sortBy: String?

    public init(query: String? = nil, sortBy: String? = nil) {
        self.query = query
        self.sortBy = sortBy
    }
}

/// Params schema `ReadRecordUpdateParams` (5 declared properties).
public struct ReadRecordUpdateParams: Codable, Sendable {
    public let deviceId: String
    public let bookName: String
    public let author: String?
    public let readTime: Int64?
    public let lastRead: Int64?

    public init(deviceId: String, bookName: String, author: String? = nil, readTime: Int64? = nil, lastRead: Int64? = nil) {
        self.deviceId = deviceId
        self.bookName = bookName
        self.author = author
        self.readTime = readTime
        self.lastRead = lastRead
    }
}

/// Params schema `ReaderLocationResolveParams` (6 declared properties).
public struct ReaderLocationResolveParams: Codable, Sendable {
    public let sourceId: String?
    public let bookId: String
    public let chapterIndex: Int64
    public let chapterTitle: String?
    public let anchor: ReaderJSONValue
    public let layout: ReaderJSONValue

    public init(sourceId: String? = nil, bookId: String, chapterIndex: Int64, chapterTitle: String? = nil, anchor: ReaderJSONValue, layout: ReaderJSONValue) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.chapterTitle = chapterTitle
        self.anchor = anchor
        self.layout = layout
    }
}

/// Params schema `ReadingCatalogPageParams` (5 declared properties).
public struct ReadingCatalogPageParams: Codable, Sendable {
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

/// Params schema `ReadingDocumentWindowParams` (6 declared properties).
public struct ReadingDocumentWindowParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let startScalar: Int64
    public let scalarLimit: Int64
    public let positionContext: ReaderJSONValue

    public init(sourceId: String, bookId: String, chapterIndex: Int64, startScalar: Int64, scalarLimit: Int64, positionContext: ReaderJSONValue) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.startScalar = startScalar
        self.scalarLimit = scalarLimit
        self.positionContext = positionContext
    }
}

/// Params schema `ReadingEntryPrepareParams` (5 declared properties).
public struct ReadingEntryPrepareParams: Codable, Sendable {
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

/// Params schema `ReadingEntrySnapshotParams` (6 declared properties).
public struct ReadingEntrySnapshotParams: Codable, Sendable {
    public let directoryTargetProof: ReaderJSONValue?
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64?
    public let windowScalarLimit: Int64?
    public let positionContext: ReaderJSONValue?

    public init(directoryTargetProof: ReaderJSONValue? = nil, sourceId: String, bookId: String, chapterIndex: Int64? = nil, windowScalarLimit: Int64? = nil, positionContext: ReaderJSONValue? = nil) {
        self.directoryTargetProof = directoryTargetProof
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.windowScalarLimit = windowScalarLimit
        self.positionContext = positionContext
    }
}

/// Params schema `ReadingPreparationParams` (9 declared properties).
public struct ReadingPreparationParams: Codable, Sendable {
    public let action: String
    public let sourceId: String?
    public let bookId: String?
    public let reason: String?
    public let revision: Int64?
    public let blockReason: String?
    public let pendingAdd: ReaderJSONValue?
    public let offset: Int64?
    public let limit: Int64?

    public init(action: String, sourceId: String? = nil, bookId: String? = nil, reason: String? = nil, revision: Int64? = nil, blockReason: String? = nil, pendingAdd: ReaderJSONValue? = nil, offset: Int64? = nil, limit: Int64? = nil) {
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

/// Params schema `ReplaceApplyParams` (4 declared properties).
public struct ReplaceApplyParams: Codable, Sendable {
    public let text: String
    public let bookName: String
    public let bookOrigin: String
    public let target: String

    public init(text: String, bookName: String, bookOrigin: String, target: String) {
        self.text = text
        self.bookName = bookName
        self.bookOrigin = bookOrigin
        self.target = target
    }
}

/// Params schema `ReplacePersistParams` has no declared properties.
public struct ReplacePersistParams: Codable, Sendable {
    public init() {}
}

/// Params schema `ReplacePreviewParams` (4 declared properties).
public struct ReplacePreviewParams: Codable, Sendable {
    public let sourceId: String
    public let bookId: String
    public let chapterIndex: Int64
    public let maxScalars: Int64?

    public init(sourceId: String, bookId: String, chapterIndex: Int64, maxScalars: Int64? = nil) {
        self.sourceId = sourceId
        self.bookId = bookId
        self.chapterIndex = chapterIndex
        self.maxScalars = maxScalars
    }
}

/// Params schema `ReplaceRuleCreateParams` (14 declared properties).
public struct ReplaceRuleCreateParams: Codable, Sendable {
    public let id: Int64?
    public let name: String?
    public let group: String?
    public let pattern: String?
    public let replacement: String?
    public let scope: String?
    public let scopeTitle: Bool?
    public let scopeSource: Bool?
    public let scopeContent: Bool?
    public let excludeScope: String?
    public let isEnabled: Bool?
    public let isRegex: Bool?
    public let timeoutMillisecond: Int64?
    public let order: Int64?

    public init(id: Int64? = nil, name: String? = nil, group: String? = nil, pattern: String? = nil, replacement: String? = nil, scope: String? = nil, scopeTitle: Bool? = nil, scopeSource: Bool? = nil, scopeContent: Bool? = nil, excludeScope: String? = nil, isEnabled: Bool? = nil, isRegex: Bool? = nil, timeoutMillisecond: Int64? = nil, order: Int64? = nil) {
        self.id = id
        self.name = name
        self.group = group
        self.pattern = pattern
        self.replacement = replacement
        self.scope = scope
        self.scopeTitle = scopeTitle
        self.scopeSource = scopeSource
        self.scopeContent = scopeContent
        self.excludeScope = excludeScope
        self.isEnabled = isEnabled
        self.isRegex = isRegex
        self.timeoutMillisecond = timeoutMillisecond
        self.order = order
    }
}

/// Params schema `ReplaceRuleDeleteParams` (1 declared properties).
public struct ReplaceRuleDeleteParams: Codable, Sendable {
    public let id: Int64

    public init(id: Int64) {
        self.id = id
    }
}

/// Params schema `ReplaceRuleListParams` (1 declared properties).
public struct ReplaceRuleListParams: Codable, Sendable {
    public let enabledOnly: Bool?

    public init(enabledOnly: Bool? = nil) {
        self.enabledOnly = enabledOnly
    }
}

/// Params schema `ReplaceRuleUpdateParams` (14 declared properties).
public struct ReplaceRuleUpdateParams: Codable, Sendable {
    public let id: Int64
    public let name: String?
    public let group: String?
    public let pattern: String?
    public let replacement: String?
    public let scope: String?
    public let scopeTitle: Bool?
    public let scopeSource: Bool?
    public let scopeContent: Bool?
    public let excludeScope: String?
    public let isEnabled: Bool?
    public let isRegex: Bool?
    public let timeoutMillisecond: Int64?
    public let order: Int64?

    public init(id: Int64, name: String? = nil, group: String? = nil, pattern: String? = nil, replacement: String? = nil, scope: String? = nil, scopeTitle: Bool? = nil, scopeSource: Bool? = nil, scopeContent: Bool? = nil, excludeScope: String? = nil, isEnabled: Bool? = nil, isRegex: Bool? = nil, timeoutMillisecond: Int64? = nil, order: Int64? = nil) {
        self.id = id
        self.name = name
        self.group = group
        self.pattern = pattern
        self.replacement = replacement
        self.scope = scope
        self.scopeTitle = scopeTitle
        self.scopeSource = scopeSource
        self.scopeContent = scopeContent
        self.excludeScope = excludeScope
        self.isEnabled = isEnabled
        self.isRegex = isRegex
        self.timeoutMillisecond = timeoutMillisecond
        self.order = order
    }
}

/// Params schema `ReplaceUndoParams` (1 declared properties).
public struct ReplaceUndoParams: Codable, Sendable {
    public let undoToken: ReaderJSONValue

    public init(undoToken: ReaderJSONValue) {
        self.undoToken = undoToken
    }
}

/// Params schema `ReplaceValidateParams` (3 declared properties).
public struct ReplaceValidateParams: Codable, Sendable {
    public let pattern: String
    public let isRegex: Bool?
    public let scope: [String]

    public init(pattern: String, isRegex: Bool? = nil, scope: [String]) {
        self.pattern = pattern
        self.isRegex = isRegex
        self.scope = scope
    }
}

/// Params schema `RssFavoriteListParams` (2 declared properties).
public struct RssFavoriteListParams: Codable, Sendable {
    public let subscriptionId: String?
    public let limit: Int64?

    public init(subscriptionId: String? = nil, limit: Int64? = nil) {
        self.subscriptionId = subscriptionId
        self.limit = limit
    }
}

/// Params schema `RssItemReadParams` (3 declared properties).
public struct RssItemReadParams: Codable, Sendable {
    public let guid: String
    public let read: Bool
    public let subscriptionId: String?

    public init(guid: String, read: Bool, subscriptionId: String? = nil) {
        self.guid = guid
        self.read = read
        self.subscriptionId = subscriptionId
    }
}

/// Params schema `RssListParams` (4 declared properties).
public struct RssListParams: Codable, Sendable {
    public let feedUrl: String?
    public let xml: String
    public let unreadOnly: Bool?
    public let limit: Int64?

    public init(feedUrl: String? = nil, xml: String, unreadOnly: Bool? = nil, limit: Int64? = nil) {
        self.feedUrl = feedUrl
        self.xml = xml
        self.unreadOnly = unreadOnly
        self.limit = limit
    }
}

/// Params schema `RssParseParams` (2 declared properties).
public struct RssParseParams: Codable, Sendable {
    public let feedUrl: String?
    public let xml: String

    public init(feedUrl: String? = nil, xml: String) {
        self.feedUrl = feedUrl
        self.xml = xml
    }
}

/// Params schema `RssRefreshParams` (6 declared properties).
public struct RssRefreshParams: Codable, Sendable {
    public let subscriptionId: String
    public let enabled: Bool?
    public let updateIntervalMinutes: Int64?
    public let lastFetchedAt: Int64?
    public let forceRefresh: Bool?
    public let evaluatedAt: Int64

    public init(subscriptionId: String, enabled: Bool? = nil, updateIntervalMinutes: Int64? = nil, lastFetchedAt: Int64? = nil, forceRefresh: Bool? = nil, evaluatedAt: Int64) {
        self.subscriptionId = subscriptionId
        self.enabled = enabled
        self.updateIntervalMinutes = updateIntervalMinutes
        self.lastFetchedAt = lastFetchedAt
        self.forceRefresh = forceRefresh
        self.evaluatedAt = evaluatedAt
    }
}

/// Params schema `RssSourceExportParams` (1 declared properties).
public struct RssSourceExportParams: Codable, Sendable {
    public let exportedAt: Int64?

    public init(exportedAt: Int64? = nil) {
        self.exportedAt = exportedAt
    }
}

/// Params schema `RssSourceImportParams` (2 declared properties).
public struct RssSourceImportParams: Codable, Sendable {
    public let json: String
    public let replaceExisting: Bool?

    public init(json: String, replaceExisting: Bool? = nil) {
        self.json = json
        self.replaceExisting = replaceExisting
    }
}

/// Params schema `RssSourcePutParams` (2 declared properties).
public struct RssSourcePutParams: Codable, Sendable {
    public let subscriptionId: String?
    public let source: ReaderJSONValue

    public init(subscriptionId: String? = nil, source: ReaderJSONValue) {
        self.subscriptionId = subscriptionId
        self.source = source
    }
}

/// Params schema `RssSubscriptionAddParams` (5 declared properties).
public struct RssSubscriptionAddParams: Codable, Sendable {
    public let subscriptionId: String
    public let feedUrl: String
    public let title: String?
    public let siteUrl: String?
    public let enabled: Bool?

    public init(subscriptionId: String, feedUrl: String, title: String? = nil, siteUrl: String? = nil, enabled: Bool? = nil) {
        self.subscriptionId = subscriptionId
        self.feedUrl = feedUrl
        self.title = title
        self.siteUrl = siteUrl
        self.enabled = enabled
    }
}

/// Params schema `RssSubscriptionCreateParams` (3 declared properties).
public struct RssSubscriptionCreateParams: Codable, Sendable {
    public let feedUrl: String
    public let title: String?
    public let enabled: Bool?

    public init(feedUrl: String, title: String? = nil, enabled: Bool? = nil) {
        self.feedUrl = feedUrl
        self.title = title
        self.enabled = enabled
    }
}

/// Params schema `RssSubscriptionDeleteParams` (1 declared properties).
public struct RssSubscriptionDeleteParams: Codable, Sendable {
    public let subscriptionId: String

    public init(subscriptionId: String) {
        self.subscriptionId = subscriptionId
    }
}

/// Params schema `RssSubscriptionItemsParams` (3 declared properties).
public struct RssSubscriptionItemsParams: Codable, Sendable {
    public let subscriptionId: String
    public let unreadOnly: Bool?
    public let limit: Int64?

    public init(subscriptionId: String, unreadOnly: Bool? = nil, limit: Int64? = nil) {
        self.subscriptionId = subscriptionId
        self.unreadOnly = unreadOnly
        self.limit = limit
    }
}

/// Params schema `RssSubscriptionListParams` has no declared properties.
public struct RssSubscriptionListParams: Codable, Sendable {
    public init() {}
}

/// Params schema `RssSubscriptionRefreshParams` (2 declared properties).
public struct RssSubscriptionRefreshParams: Codable, Sendable {
    public let subscriptionId: String
    public let evaluatedAt: Int64?

    public init(subscriptionId: String, evaluatedAt: Int64? = nil) {
        self.subscriptionId = subscriptionId
        self.evaluatedAt = evaluatedAt
    }
}

/// Params schema `RssSubscriptionUpdateParams` (4 declared properties).
public struct RssSubscriptionUpdateParams: Codable, Sendable {
    public let subscriptionId: String
    public let feedUrl: String?
    public let title: String?
    public let enabled: Bool?

    public init(subscriptionId: String, feedUrl: String? = nil, title: String? = nil, enabled: Bool? = nil) {
        self.subscriptionId = subscriptionId
        self.feedUrl = feedUrl
        self.title = title
        self.enabled = enabled
    }
}

/// Params schema `RuleBundleImportParams` (3 declared properties).
public struct RuleBundleImportParams: Codable, Sendable {
    public let json: String
    public let replaceExisting: Bool?
    public let format: String?

    public init(json: String, replaceExisting: Bool? = nil, format: String? = nil) {
        self.json = json
        self.replaceExisting = replaceExisting
        self.format = format
    }
}

/// Params schema `RuleSubKeyParams` (1 declared properties).
public struct RuleSubKeyParams: Codable, Sendable {
    public let id: Int64

    public init(id: Int64) {
        self.id = id
    }
}

/// Params schema `RuleSubPutParams` (7 declared properties).
public struct RuleSubPutParams: Codable, Sendable {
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

/// Params schema `RuleSubUpdatePreviewParams` (4 declared properties).
public struct RuleSubUpdatePreviewParams: Codable, Sendable {
    public let subscriptionId: Int64
    public let remoteJson: String
    public let targetKind: String?
    public let expected: ReaderJSONValue?

    public init(subscriptionId: Int64, remoteJson: String, targetKind: String? = nil, expected: ReaderJSONValue? = nil) {
        self.subscriptionId = subscriptionId
        self.remoteJson = remoteJson
        self.targetKind = targetKind
        self.expected = expected
    }
}

/// Params schema `RulesMutationApplyParams` (3 declared properties).
public struct RulesMutationApplyParams: Codable, Sendable {
    public let operationId: String
    public let sequence: Int64
    public let mutation: ReaderJSONValue

    public init(operationId: String, sequence: Int64, mutation: ReaderJSONValue) {
        self.operationId = operationId
        self.sequence = sequence
        self.mutation = mutation
    }
}

/// Params schema `RulesMutationQueryParams` (2 declared properties).
public struct RulesMutationQueryParams: Codable, Sendable {
    public let operationId: ReaderJSONValue?
    public let expected: ReaderJSONValue?

    public init(operationId: ReaderJSONValue? = nil, expected: ReaderJSONValue? = nil) {
        self.operationId = operationId
        self.expected = expected
    }
}

/// Params schema `RuntimeCancelParams` (1 declared properties).
public struct RuntimeCancelParams: Codable, Sendable {
    public let requestId: Int64

    public init(requestId: Int64) {
        self.requestId = requestId
    }
}

/// Params schema `RuntimeShutdownParams` has no declared properties.
public struct RuntimeShutdownParams: Codable, Sendable {
    public init() {}
}

/// Params schema `RuntimeStorageApplyParams` (2 declared properties).
public struct RuntimeStorageApplyParams: Codable, Sendable {
    public let manifest: ReaderJSONValue
    public let payload: String

    public init(manifest: ReaderJSONValue, payload: String) {
        self.manifest = manifest
        self.payload = payload
    }
}

/// Params schema `RuntimeStorageBackupCreateParams` has no declared properties.
public struct RuntimeStorageBackupCreateParams: Codable, Sendable {
    public init() {}
}

/// Params schema `RuntimeStorageBackupRestoreParams` (4 declared properties).
public struct RuntimeStorageBackupRestoreParams: Codable, Sendable {
    public let operationId: String
    public let backupId: String
    public let expectedSha256: String
    public let expectedLiveProof: ReaderJSONValue

    public init(operationId: String, backupId: String, expectedSha256: String, expectedLiveProof: ReaderJSONValue) {
        self.operationId = operationId
        self.backupId = backupId
        self.expectedSha256 = expectedSha256
        self.expectedLiveProof = expectedLiveProof
    }
}

/// Params schema `RuntimeStorageBackupRestoreStatusParams` (2 declared properties).
public struct RuntimeStorageBackupRestoreStatusParams: Codable, Sendable {
    public let operationId: String
    public let expectedLiveProof: ReaderJSONValue?

    public init(operationId: String, expectedLiveProof: ReaderJSONValue? = nil) {
        self.operationId = operationId
        self.expectedLiveProof = expectedLiveProof
    }
}

/// Params schema `RuntimeStorageExportParams` has no declared properties.
public struct RuntimeStorageExportParams: Codable, Sendable {
    public init() {}
}

/// Params schema `RuntimeStorageFlushParams` has no declared properties.
public struct RuntimeStorageFlushParams: Codable, Sendable {
    public init() {}
}

/// Params schema `RuntimeStorageRestoreParams` has no declared properties.
public struct RuntimeStorageRestoreParams: Codable, Sendable {
    public init() {}
}

/// Params schema `SearchBookBatchGetParams` (1 declared properties).
public struct SearchBookBatchGetParams: Codable, Sendable {
    public let identities: [ReaderJSONValue]

    public init(identities: [ReaderJSONValue]) {
        self.identities = identities
    }
}

/// Params schema `SearchBookKeyParams` (2 declared properties).
public struct SearchBookKeyParams: Codable, Sendable {
    public let bookUrl: String
    public let origin: String?

    public init(bookUrl: String, origin: String? = nil) {
        self.bookUrl = bookUrl
        self.origin = origin
    }
}

/// Params schema `SearchBookListParams` (1 declared properties).
public struct SearchBookListParams: Codable, Sendable {
    public let origin: String?

    public init(origin: String? = nil) {
        self.origin = origin
    }
}

/// Params schema `SearchBookPutParams` (19 declared properties).
public struct SearchBookPutParams: Codable, Sendable {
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
    public let acquisition: ReaderJSONValue?

    public init(bookUrl: String, origin: String? = nil, originName: String? = nil, type: Int64? = nil, name: String? = nil, author: String? = nil, kind: String? = nil, coverUrl: String? = nil, intro: String? = nil, wordCount: String? = nil, latestChapterTitle: String? = nil, tocUrl: String? = nil, time: Int64? = nil, variable: String? = nil, originOrder: Int64? = nil, chapterWordCountText: String? = nil, chapterWordCount: Int64? = nil, respondTime: Int64? = nil, acquisition: ReaderJSONValue? = nil) {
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

/// Params schema `SearchBookRelatedParams` (6 declared properties).
public struct SearchBookRelatedParams: Codable, Sendable {
    public let mode: String?
    public let identity: ReaderJSONValue?
    public let name: String?
    public let author: String?
    public let limit: Int64?
    public let cursor: String?

    public init(mode: String? = nil, identity: ReaderJSONValue? = nil, name: String? = nil, author: String? = nil, limit: Int64? = nil, cursor: String? = nil) {
        self.mode = mode
        self.identity = identity
        self.name = name
        self.author = author
        self.limit = limit
        self.cursor = cursor
    }
}

/// Params schema `SearchContentParams` (8 declared properties).
public struct SearchContentParams: Codable, Sendable {
    public let keyword: String
    public let sourceId: String?
    public let bookId: String?
    public let maxResults: Int64?
    public let offset: Int64?
    public let useCursor: Bool?
    public let cursor: String?
    public let closeCursor: Bool?

    public init(keyword: String, sourceId: String? = nil, bookId: String? = nil, maxResults: Int64? = nil, offset: Int64? = nil, useCursor: Bool? = nil, cursor: String? = nil, closeCursor: Bool? = nil) {
        self.keyword = keyword
        self.sourceId = sourceId
        self.bookId = bookId
        self.maxResults = maxResults
        self.offset = offset
        self.useCursor = useCursor
        self.cursor = cursor
        self.closeCursor = closeCursor
    }
}

/// Params schema `SearchCoverParams` (3 declared properties).
public struct SearchCoverParams: Codable, Sendable {
    public let bookName: String
    public let author: String?
    public let sourceIds: [String]

    public init(bookName: String, author: String? = nil, sourceIds: [String]) {
        self.bookName = bookName
        self.author = author
        self.sourceIds = sourceIds
    }
}

/// Params schema `SearchHistoryAddParams` (1 declared properties).
public struct SearchHistoryAddParams: Codable, Sendable {
    public let keyword: String

    public init(keyword: String) {
        self.keyword = keyword
    }
}

/// Params schema `SearchHistoryClearParams` has no declared properties.
public struct SearchHistoryClearParams: Codable, Sendable {
    public init() {}
}

/// Params schema `SearchHistoryListParams` (1 declared properties).
public struct SearchHistoryListParams: Codable, Sendable {
    public let limit: Int64?

    public init(limit: Int64? = nil) {
        self.limit = limit
    }
}

/// Params schema `SearchKeywordKeyParams` (1 declared properties).
public struct SearchKeywordKeyParams: Codable, Sendable {
    public let word: String

    public init(word: String) {
        self.word = word
    }
}

/// Params schema `SearchKeywordPutParams` (3 declared properties).
public struct SearchKeywordPutParams: Codable, Sendable {
    public let word: String
    public let usage: Int64?
    public let lastUseTime: Int64?

    public init(word: String, usage: Int64? = nil, lastUseTime: Int64? = nil) {
        self.word = word
        self.usage = usage
        self.lastUseTime = lastUseTime
    }
}

/// Params schema `SourceCheckEphemeralRunParams` (7 declared properties).
public struct SourceCheckEphemeralRunParams: Codable, Sendable {
    public let reportVersion: Int64?
    public let sources: [ReaderJSONValue]
    public let mode: String?
    public let keyword: ReaderJSONValue?
    public let keywordOverride: ReaderJSONValue?
    public let timeoutMs: ReaderJSONValue?
    public let levels: ReaderJSONValue?

    public init(reportVersion: Int64? = nil, sources: [ReaderJSONValue], mode: String? = nil, keyword: ReaderJSONValue? = nil, keywordOverride: ReaderJSONValue? = nil, timeoutMs: ReaderJSONValue? = nil, levels: ReaderJSONValue? = nil) {
        self.reportVersion = reportVersion
        self.sources = sources
        self.mode = mode
        self.keyword = keyword
        self.keywordOverride = keywordOverride
        self.timeoutMs = timeoutMs
        self.levels = levels
    }
}

/// Params schema `SourceCheckParams` (5 declared properties).
public struct SourceCheckParams: Codable, Sendable {
    public let sourceIds: [String]
    public let keyword: String?
    public let timeoutMs: Int64?
    public let levels: [String]?
    public let responses: [ReaderJSONValue]?

    public init(sourceIds: [String], keyword: String? = nil, timeoutMs: Int64? = nil, levels: [String]? = nil, responses: [ReaderJSONValue]? = nil) {
        self.sourceIds = sourceIds
        self.keyword = keyword
        self.timeoutMs = timeoutMs
        self.levels = levels
        self.responses = responses
    }
}

/// Params schema `SourceCheckReportClearParams` (1 declared properties).
public struct SourceCheckReportClearParams: Codable, Sendable {
    public let sourceIds: [String]

    public init(sourceIds: [String]) {
        self.sourceIds = sourceIds
    }
}

/// Params schema `SourceCheckRunParams` (7 declared properties).
public struct SourceCheckRunParams: Codable, Sendable {
    public let reportVersion: String?
    public let mode: String?
    public let sourceIds: [String]
    public let keyword: String?
    public let keywordOverride: Bool?
    public let timeoutMs: Int64?
    public let levels: [String]?

    public init(reportVersion: String? = nil, mode: String? = nil, sourceIds: [String], keyword: String? = nil, keywordOverride: Bool? = nil, timeoutMs: Int64? = nil, levels: [String]? = nil) {
        self.reportVersion = reportVersion
        self.mode = mode
        self.sourceIds = sourceIds
        self.keyword = keyword
        self.keywordOverride = keywordOverride
        self.timeoutMs = timeoutMs
        self.levels = levels
    }
}

/// Params schema `SourceDebugParams` (3 declared properties).
public struct SourceDebugParams: Codable, Sendable {
    public let sourceId: String
    public let key: String?
    public let responses: ReaderJSONValue?

    public init(sourceId: String, key: String? = nil, responses: ReaderJSONValue? = nil) {
        self.sourceId = sourceId
        self.key = key
        self.responses = responses
    }
}

/// Params schema `SourceDeleteParams` (1 declared properties).
public struct SourceDeleteParams: Codable, Sendable {
    public let sourceIds: [String]

    public init(sourceIds: [String]) {
        self.sourceIds = sourceIds
    }
}

/// Params schema `SourceExploreKindsParams` (3 declared properties).
public struct SourceExploreKindsParams: Codable, Sendable {
    public let source: ReaderJSONValue?
    public let sourceId: String?
    public let exploreUrl: String?

    public init(source: ReaderJSONValue? = nil, sourceId: String? = nil, exploreUrl: String? = nil) {
        self.source = source
        self.sourceId = sourceId
        self.exploreUrl = exploreUrl
    }
}

/// Params schema `SourceExploreParams` (6 declared properties).
public struct SourceExploreParams: Codable, Sendable {
    public let source: ReaderJSONValue?
    public let sourceId: String?
    public let url: String?
    public let page: Int64?
    public let exploreResponse: String?
    public let exploreRequest: ReaderJSONValue?

    public init(source: ReaderJSONValue? = nil, sourceId: String? = nil, url: String? = nil, page: Int64? = nil, exploreResponse: String? = nil, exploreRequest: ReaderJSONValue? = nil) {
        self.source = source
        self.sourceId = sourceId
        self.url = url
        self.page = page
        self.exploreResponse = exploreResponse
        self.exploreRequest = exploreRequest
    }
}

/// Params schema `SourceExportParams` (3 declared properties).
public struct SourceExportParams: Codable, Sendable {
    public let sourceIds: [String]?
    public let format: String?
    public let encryptKey: String?

    public init(sourceIds: [String]? = nil, format: String? = nil, encryptKey: String? = nil) {
        self.sourceIds = sourceIds
        self.format = format
        self.encryptKey = encryptKey
    }
}

/// Params schema `SourceGroupCatalogParams` (1 declared properties).
public struct SourceGroupCatalogParams: Codable, Sendable {
    public let reportVersion: ReaderJSONValue

    public init(reportVersion: ReaderJSONValue) {
        self.reportVersion = reportVersion
    }
}

/// Params schema `SourceImageRequestParams` (5 declared properties).
public struct SourceImageRequestParams: Codable, Sendable {
    public let sourceId: String
    public let imageUrl: String
    public let baseUrl: String?
    public let source: ReaderJSONValue?
    public let expectedSourceVersion: String?

    public init(sourceId: String, imageUrl: String, baseUrl: String? = nil, source: ReaderJSONValue? = nil, expectedSourceVersion: String? = nil) {
        self.sourceId = sourceId
        self.imageUrl = imageUrl
        self.baseUrl = baseUrl
        self.source = source
        self.expectedSourceVersion = expectedSourceVersion
    }
}

/// Params schema `SourceImportParams` (7 declared properties).
public struct SourceImportParams: Codable, Sendable {
    public let sourceId: String?
    public let name: String?
    public let baseUrl: String?
    public let rules: ReaderJSONValue?
    public let bookSource: ReaderJSONValue?
    public let useSourceReplacement: Bool?
    public let expectedVersion: String?

    public init(sourceId: String? = nil, name: String? = nil, baseUrl: String? = nil, rules: ReaderJSONValue? = nil, bookSource: ReaderJSONValue? = nil, useSourceReplacement: Bool? = nil, expectedVersion: String? = nil) {
        self.sourceId = sourceId
        self.name = name
        self.baseUrl = baseUrl
        self.rules = rules
        self.bookSource = bookSource
        self.useSourceReplacement = useSourceReplacement
        self.expectedVersion = expectedVersion
    }
}

/// Params schema `SourceListParams` (5 declared properties).
public struct SourceListParams: Codable, Sendable {
    public let includeCheckReports: Bool?
    public let checkReportVersion: String?
    public let sourceId: String?
    public let enabledOnly: Bool?
    public let includeBookSource: Bool?

    public init(includeCheckReports: Bool? = nil, checkReportVersion: String? = nil, sourceId: String? = nil, enabledOnly: Bool? = nil, includeBookSource: Bool? = nil) {
        self.includeCheckReports = includeCheckReports
        self.checkReportVersion = checkReportVersion
        self.sourceId = sourceId
        self.enabledOnly = enabledOnly
        self.includeBookSource = includeBookSource
    }
}

/// Params schema `SourceLoginInspectParams` (1 declared properties).
public struct SourceLoginInspectParams: Codable, Sendable {
    public let sourceId: String

    public init(sourceId: String) {
        self.sourceId = sourceId
    }
}

/// Params schema `SourceLoginSubmitParams` (4 declared properties).
public struct SourceLoginSubmitParams: Codable, Sendable {
    public let sourceId: String
    public let fields: ReaderJSONValue?
    public let action: String?
    public let responseBody: String?

    public init(sourceId: String, fields: ReaderJSONValue? = nil, action: String? = nil, responseBody: String? = nil) {
        self.sourceId = sourceId
        self.fields = fields
        self.action = action
        self.responseBody = responseBody
    }
}

/// Params schema `SourceSupplyParams` has no declared properties.
public struct SourceSupplyParams: Codable, Sendable {
    public init() {}
}

/// Params schema `SourceSwitchCommitParams` (8 declared properties).
public struct SourceSwitchCommitParams: Codable, Sendable {
    public let operationId: String?
    public let sequence: Int64?
    public let from: ReaderJSONValue
    public let target: ReaderJSONValue
    public let newToc: [ReaderJSONValue]
    public let currentChapterTitle: String
    public let currentChapterIndex: Int64
    public let updatedAt: Int64

    public init(operationId: String? = nil, sequence: Int64? = nil, from: ReaderJSONValue, target: ReaderJSONValue, newToc: [ReaderJSONValue], currentChapterTitle: String, currentChapterIndex: Int64, updatedAt: Int64) {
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

/// Params schema `SourceSwitchTransactionParams` (3 declared properties).
public struct SourceSwitchTransactionParams: Codable, Sendable {
    public let transactionId: String
    public let operationId: String?
    public let sequence: Int64?

    public init(transactionId: String, operationId: String? = nil, sequence: Int64? = nil) {
        self.transactionId = transactionId
        self.operationId = operationId
        self.sequence = sequence
    }
}

/// Params schema `SourceSwitchTransactionQueryParams` (4 declared properties).
public struct SourceSwitchTransactionQueryParams: Codable, Sendable {
    public let operationId: String
    public let expected: ReaderJSONValue?
    public let expectedStage: ReaderJSONValue?
    public let expectedCanonical: ReaderJSONValue?

    public init(operationId: String, expected: ReaderJSONValue? = nil, expectedStage: ReaderJSONValue? = nil, expectedCanonical: ReaderJSONValue? = nil) {
        self.operationId = operationId
        self.expected = expected
        self.expectedStage = expectedStage
        self.expectedCanonical = expectedCanonical
    }
}

/// Params schema `SourceUpdateParams` (3 declared properties).
public struct SourceUpdateParams: Codable, Sendable {
    public let sourceId: String
    public let enabled: Bool
    public let expectedSourceVersion: String?

    public init(sourceId: String, enabled: Bool, expectedSourceVersion: String? = nil) {
        self.sourceId = sourceId
        self.enabled = enabled
        self.expectedSourceVersion = expectedSourceVersion
    }
}

/// Params schema `SyncBackupAutoDecisionParams` (3 declared properties).
public struct SyncBackupAutoDecisionParams: Codable, Sendable {
    public let enabled: Bool
    public let lastBackupAt: Int64?
    public let evaluatedAt: Int64

    public init(enabled: Bool, lastBackupAt: Int64? = nil, evaluatedAt: Int64) {
        self.enabled = enabled
        self.lastBackupAt = lastBackupAt
        self.evaluatedAt = evaluatedAt
    }
}

/// Params schema `SyncBackupContentPlanParams` (1 declared properties).
public struct SyncBackupContentPlanParams: Codable, Sendable {
    public let request: ReaderJSONValue

    public init(request: ReaderJSONValue) {
        self.request = request
    }
}

/// Params schema `SyncBackupParams` (2 declared properties).
public struct SyncBackupParams: Codable, Sendable {
    public let package: ReaderJSONValue
    public let policy: ReaderJSONValue

    public init(package: ReaderJSONValue, policy: ReaderJSONValue) {
        self.package = package
        self.policy = policy
    }
}

/// Params schema `SyncBackupRestoreScopePlanParams` (1 declared properties).
public struct SyncBackupRestoreScopePlanParams: Codable, Sendable {
    public let request: ReaderJSONValue

    public init(request: ReaderJSONValue) {
        self.request = request
    }
}

/// Params schema `SyncBackupRetentionParams` (4 declared properties).
public struct SyncBackupRetentionParams: Codable, Sendable {
    public let config: ReaderJSONValue
    public let preservingBackupId: String
    public let evaluatedAt: Int64
    public let candidates: [ReaderJSONValue]?

    public init(config: ReaderJSONValue, preservingBackupId: String, evaluatedAt: Int64, candidates: [ReaderJSONValue]? = nil) {
        self.config = config
        self.preservingBackupId = preservingBackupId
        self.evaluatedAt = evaluatedAt
        self.candidates = candidates
    }
}

/// Params schema `SyncConflictResolveParams` (6 declared properties).
public struct SyncConflictResolveParams: Codable, Sendable {
    public let local: ReaderJSONValue
    public let remote: ReaderJSONValue
    public let mergedSnapshotId: String?
    public let mergedDeviceId: String?
    public let mergedCreatedAt: Int64?
    public let resolutions: [ReaderJSONValue]

    public init(local: ReaderJSONValue, remote: ReaderJSONValue, mergedSnapshotId: String? = nil, mergedDeviceId: String? = nil, mergedCreatedAt: Int64? = nil, resolutions: [ReaderJSONValue]) {
        self.local = local
        self.remote = remote
        self.mergedSnapshotId = mergedSnapshotId
        self.mergedDeviceId = mergedDeviceId
        self.mergedCreatedAt = mergedCreatedAt
        self.resolutions = resolutions
    }
}

/// Params schema `SyncMergeParams` (5 declared properties).
public struct SyncMergeParams: Codable, Sendable {
    public let local: ReaderJSONValue
    public let remote: ReaderJSONValue
    public let mergedSnapshotId: String?
    public let mergedDeviceId: String?
    public let mergedCreatedAt: Int64?

    public init(local: ReaderJSONValue, remote: ReaderJSONValue, mergedSnapshotId: String? = nil, mergedDeviceId: String? = nil, mergedCreatedAt: Int64? = nil) {
        self.local = local
        self.remote = remote
        self.mergedSnapshotId = mergedSnapshotId
        self.mergedDeviceId = mergedDeviceId
        self.mergedCreatedAt = mergedCreatedAt
    }
}

/// Params schema `SyncWebDavBackupReceiptQueryParams` (3 declared properties).
public struct SyncWebDavBackupReceiptQueryParams: Codable, Sendable {
    public let transactionId: String
    public let auth: String?
    public let response: ReaderJSONValue?

    public init(transactionId: String, auth: String? = nil, response: ReaderJSONValue? = nil) {
        self.transactionId = transactionId
        self.auth = auth
        self.response = response
    }
}

/// Params schema `SyncWebDavBackupRetentionSkipParams` (2 declared properties).
public struct SyncWebDavBackupRetentionSkipParams: Codable, Sendable {
    public let transactionId: String
    public let response: ReaderJSONValue?

    public init(transactionId: String, response: ReaderJSONValue? = nil) {
        self.transactionId = transactionId
        self.response = response
    }
}

/// Params schema `SyncWebDavDirectoryListPlanParams` (3 declared properties).
public struct SyncWebDavDirectoryListPlanParams: Codable, Sendable {
    public let baseUrl: String
    public let directory: String
    public let auth: String?

    public init(baseUrl: String, directory: String, auth: String? = nil) {
        self.baseUrl = baseUrl
        self.directory = directory
        self.auth = auth
    }
}

/// Params schema `SyncWebDavMultistatusParseParams` (1 declared properties).
public struct SyncWebDavMultistatusParseParams: Codable, Sendable {
    public let response: ReaderJSONValue

    public init(response: ReaderJSONValue) {
        self.response = response
    }
}

/// Params schema `SyncWebDavPlanParams` (3 declared properties).
public struct SyncWebDavPlanParams: Codable, Sendable {
    public let baseUrl: String
    public let auth: String?
    public let requests: [ReaderJSONValue]?

    public init(baseUrl: String, auth: String? = nil, requests: [ReaderJSONValue]? = nil) {
        self.baseUrl = baseUrl
        self.auth = auth
        self.requests = requests
    }
}

/// Params schema `SyncWebDavProgressMergeParams` (3 declared properties).
public struct SyncWebDavProgressMergeParams: Codable, Sendable {
    public let localRecords: [ReaderJSONValue]
    public let remoteRecords: [ReaderJSONValue]
    public let config: ReaderJSONValue

    public init(localRecords: [ReaderJSONValue], remoteRecords: [ReaderJSONValue], config: ReaderJSONValue) {
        self.localRecords = localRecords
        self.remoteRecords = remoteRecords
        self.config = config
    }
}

/// Params schema `SyncWebDavProgressPushPlanParams` (3 declared properties).
public struct SyncWebDavProgressPushPlanParams: Codable, Sendable {
    public let localRecords: [ReaderJSONValue]
    public let remoteRecords: [ReaderJSONValue]
    public let conflictPolicy: String

    public init(localRecords: [ReaderJSONValue], remoteRecords: [ReaderJSONValue], conflictPolicy: String) {
        self.localRecords = localRecords
        self.remoteRecords = remoteRecords
        self.conflictPolicy = conflictPolicy
    }
}

/// Params schema `SyncWebDavRemoteBookLocalImportPlanParams` (2 declared properties).
public struct SyncWebDavRemoteBookLocalImportPlanParams: Codable, Sendable {
    public let book: ReaderJSONValue
    public let downloadedByteCount: Int64

    public init(book: ReaderJSONValue, downloadedByteCount: Int64) {
        self.book = book
        self.downloadedByteCount = downloadedByteCount
    }
}

/// Params schema `SyncWebDavRemoteBookPlanParams` (1 declared properties).
public struct SyncWebDavRemoteBookPlanParams: Codable, Sendable {
    public let request: ReaderJSONValue

    public init(request: ReaderJSONValue) {
        self.request = request
    }
}

/// Params schema `SyncWebDavRemoteBookResultParams` (1 declared properties).
public struct SyncWebDavRemoteBookResultParams: Codable, Sendable {
    public let request: ReaderJSONValue

    public init(request: ReaderJSONValue) {
        self.request = request
    }
}

/// Params schema `SyncWebDavTransactionAbortParams` (2 declared properties).
public struct SyncWebDavTransactionAbortParams: Codable, Sendable {
    public let transactionId: String
    public let publisherUndispatched: Bool?

    public init(transactionId: String, publisherUndispatched: Bool? = nil) {
        self.transactionId = transactionId
        self.publisherUndispatched = publisherUndispatched
    }
}

/// Params schema `SyncWebDavTransactionAdvanceParams` (2 declared properties).
public struct SyncWebDavTransactionAdvanceParams: Codable, Sendable {
    public let transactionId: String
    public let responses: [ReaderJSONValue]

    public init(transactionId: String, responses: [ReaderJSONValue]) {
        self.transactionId = transactionId
        self.responses = responses
    }
}

/// Params schema `SyncWebDavTransactionCommitParams` (4 declared properties).
public struct SyncWebDavTransactionCommitParams: Codable, Sendable {
    public let hostConfigApplied: Bool?
    public let queryOnly: Bool?
    public let transactionId: String
    public let appliedChecksum: String

    public init(hostConfigApplied: Bool? = nil, queryOnly: Bool? = nil, transactionId: String, appliedChecksum: String) {
        self.hostConfigApplied = hostConfigApplied
        self.queryOnly = queryOnly
        self.transactionId = transactionId
        self.appliedChecksum = appliedChecksum
    }
}

/// Params schema `SyncWebDavTransactionResolveParams` (2 declared properties).
public struct SyncWebDavTransactionResolveParams: Codable, Sendable {
    public let transactionId: String
    public let choice: String

    public init(transactionId: String, choice: String) {
        self.transactionId = transactionId
        self.choice = choice
    }
}

/// Params schema `SyncWebDavTransactionStartParams` (10 declared properties).
public struct SyncWebDavTransactionStartParams: Codable, Sendable {
    public let systemScheme: String?
    public let hostConfig: ReaderJSONValue?
    public let operation: String
    public let baseUrl: String
    public let auth: String?
    public let directory: String
    public let encryptionKey: String?
    public let maxBackups: Int64?
    public let maxAgeDays: Int64?
    public let operationId: String?

    public init(systemScheme: String? = nil, hostConfig: ReaderJSONValue? = nil, operation: String, baseUrl: String, auth: String? = nil, directory: String, encryptionKey: String? = nil, maxBackups: Int64? = nil, maxAgeDays: Int64? = nil, operationId: String? = nil) {
        self.systemScheme = systemScheme
        self.hostConfig = hostConfig
        self.operation = operation
        self.baseUrl = baseUrl
        self.auth = auth
        self.directory = directory
        self.encryptionKey = encryptionKey
        self.maxBackups = maxBackups
        self.maxAgeDays = maxAgeDays
        self.operationId = operationId
    }
}

/// Params schema `TtsChapterPlanParams` (3 declared properties).
public struct TtsChapterPlanParams: Codable, Sendable {
    public let chapter: ReaderJSONValue
    public let drainBehavior: ReaderJSONValue?
    public let nextChapter: ReaderJSONValue?

    public init(chapter: ReaderJSONValue, drainBehavior: ReaderJSONValue? = nil, nextChapter: ReaderJSONValue? = nil) {
        self.chapter = chapter
        self.drainBehavior = drainBehavior
        self.nextChapter = nextChapter
    }
}

/// Params schema `TtsConfigPutParams` (5 declared properties).
public struct TtsConfigPutParams: Codable, Sendable {
    public let engine: String?
    public let rate: Int64
    public let pitch: Int64
    public let followSys: Bool
    public let ratePercent: Int64?

    public init(engine: String? = nil, rate: Int64, pitch: Int64, followSys: Bool, ratePercent: Int64? = nil) {
        self.engine = engine
        self.rate = rate
        self.pitch = pitch
        self.followSys = followSys
        self.ratePercent = ratePercent
    }
}

/// Params schema `TtsQueueNextParams` (1 declared properties).
public struct TtsQueueNextParams: Codable, Sendable {
    public let chapter: ReaderJSONValue

    public init(chapter: ReaderJSONValue) {
        self.chapter = chapter
    }
}

/// Params schema `TtsQueuePauseParams` (1 declared properties).
public struct TtsQueuePauseParams: Codable, Sendable {
    public let chapter: ReaderJSONValue

    public init(chapter: ReaderJSONValue) {
        self.chapter = chapter
    }
}

/// Params schema `TtsQueuePlayParams` (2 declared properties).
public struct TtsQueuePlayParams: Codable, Sendable {
    public let plan: ReaderJSONValue
    public let startSliceIndex: Int64?

    public init(plan: ReaderJSONValue, startSliceIndex: Int64? = nil) {
        self.plan = plan
        self.startSliceIndex = startSliceIndex
    }
}

/// Params schema `TtsQueuePrevParams` (1 declared properties).
public struct TtsQueuePrevParams: Codable, Sendable {
    public let chapter: ReaderJSONValue

    public init(chapter: ReaderJSONValue) {
        self.chapter = chapter
    }
}

/// Params schema `TtsQueueReportCallbackParams` (6 declared properties).
public struct TtsQueueReportCallbackParams: Codable, Sendable {
    public let chapter: ReaderJSONValue
    public let sliceIndex: Int64
    public let status: ReaderJSONValue
    public let callbackId: String
    public let failurePolicy: ReaderJSONValue?
    public let failureLimit: Int64?

    public init(chapter: ReaderJSONValue, sliceIndex: Int64, status: ReaderJSONValue, callbackId: String, failurePolicy: ReaderJSONValue? = nil, failureLimit: Int64? = nil) {
        self.chapter = chapter
        self.sliceIndex = sliceIndex
        self.status = status
        self.callbackId = callbackId
        self.failurePolicy = failurePolicy
        self.failureLimit = failureLimit
    }
}

/// Params schema `TtsQueueReportStatusParams` (3 declared properties).
public struct TtsQueueReportStatusParams: Codable, Sendable {
    public let chapter: ReaderJSONValue
    public let sliceIndex: Int64
    public let status: ReaderJSONValue

    public init(chapter: ReaderJSONValue, sliceIndex: Int64, status: ReaderJSONValue) {
        self.chapter = chapter
        self.sliceIndex = sliceIndex
        self.status = status
    }
}

/// Params schema `TtsQueueResumeParams` (1 declared properties).
public struct TtsQueueResumeParams: Codable, Sendable {
    public let chapter: ReaderJSONValue

    public init(chapter: ReaderJSONValue) {
        self.chapter = chapter
    }
}

/// Params schema `TtsQueueSeekParams` (2 declared properties).
public struct TtsQueueSeekParams: Codable, Sendable {
    public let chapter: ReaderJSONValue
    public let sliceIndex: Int64

    public init(chapter: ReaderJSONValue, sliceIndex: Int64) {
        self.chapter = chapter
        self.sliceIndex = sliceIndex
    }
}

/// Params schema `TtsQueueSetRateParams` (2 declared properties).
public struct TtsQueueSetRateParams: Codable, Sendable {
    public let chapter: ReaderJSONValue
    public let rate: Int64

    public init(chapter: ReaderJSONValue, rate: Int64) {
        self.chapter = chapter
        self.rate = rate
    }
}

/// Params schema `TtsQueueSkipParams` (1 declared properties).
public struct TtsQueueSkipParams: Codable, Sendable {
    public let chapter: ReaderJSONValue

    public init(chapter: ReaderJSONValue) {
        self.chapter = chapter
    }
}

/// Params schema `TtsQueueStatusParams` (1 declared properties).
public struct TtsQueueStatusParams: Codable, Sendable {
    public let chapter: ReaderJSONValue

    public init(chapter: ReaderJSONValue) {
        self.chapter = chapter
    }
}

/// Params schema `TtsQueueStopParams` (1 declared properties).
public struct TtsQueueStopParams: Codable, Sendable {
    public let chapter: ReaderJSONValue

    public init(chapter: ReaderJSONValue) {
        self.chapter = chapter
    }
}

/// Params schema `TtsSliceParams` (3 declared properties).
public struct TtsSliceParams: Codable, Sendable {
    public let chapter: ReaderJSONValue
    public let content: String
    public let strategy: ReaderJSONValue?

    public init(chapter: ReaderJSONValue, content: String, strategy: ReaderJSONValue? = nil) {
        self.chapter = chapter
        self.content = content
        self.strategy = strategy
    }
}

/// Params schema `TxtTocRuleCreateParams` (6 declared properties).
public struct TxtTocRuleCreateParams: Codable, Sendable {
    public let id: Int64?
    public let name: String
    public let rule: String
    public let example: String?
    public let serialNumber: Int64?
    public let enable: Bool?

    public init(id: Int64? = nil, name: String, rule: String, example: String? = nil, serialNumber: Int64? = nil, enable: Bool? = nil) {
        self.id = id
        self.name = name
        self.rule = rule
        self.example = example
        self.serialNumber = serialNumber
        self.enable = enable
    }
}

/// Params schema `TxtTocRuleDeleteParams` (1 declared properties).
public struct TxtTocRuleDeleteParams: Codable, Sendable {
    public let id: Int64

    public init(id: Int64) {
        self.id = id
    }
}

/// Params schema `TxtTocRuleListParams` (1 declared properties).
public struct TxtTocRuleListParams: Codable, Sendable {
    public let enabledOnly: Bool?

    public init(enabledOnly: Bool? = nil) {
        self.enabledOnly = enabledOnly
    }
}

/// Params schema `TxtTocRulePreviewParams` (5 declared properties).
public struct TxtTocRulePreviewParams: Codable, Sendable {
    public let bookId: String
    public let filePath: String
    public let draft: ReaderJSONValue
    public let editingRuleId: Int64?
    public let limit: Int64?

    public init(bookId: String, filePath: String, draft: ReaderJSONValue, editingRuleId: Int64? = nil, limit: Int64? = nil) {
        self.bookId = bookId
        self.filePath = filePath
        self.draft = draft
        self.editingRuleId = editingRuleId
        self.limit = limit
    }
}

/// Params schema `TxtTocRuleUpdateParams` (6 declared properties).
public struct TxtTocRuleUpdateParams: Codable, Sendable {
    public let id: Int64
    public let name: String?
    public let rule: String?
    public let example: String?
    public let serialNumber: Int64?
    public let enable: Bool?

    public init(id: Int64, name: String? = nil, rule: String? = nil, example: String? = nil, serialNumber: Int64? = nil, enable: Bool? = nil) {
        self.id = id
        self.name = name
        self.rule = rule
        self.example = example
        self.serialNumber = serialNumber
        self.enable = enable
    }
}
