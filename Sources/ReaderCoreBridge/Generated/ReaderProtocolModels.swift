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

/// Dynamic JSON payload used where the v1 schema is method-polymorphic.
public enum ReaderJSONValue: Codable, Sendable, Equatable {
    case null
    case bool(Bool)
    case integer(Int64)
    case number(Double)
    case string(String)
    case array([ReaderJSONValue])
    case object([String: ReaderJSONValue])

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Int64.self) {
            self = .integer(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([ReaderJSONValue].self) {
            self = .array(value)
        } else if let value = try? container.decode([String: ReaderJSONValue].self) {
            self = .object(value)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "ReaderJSONValue cannot decode this token"
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .integer(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }
}

/// Every command method declared by reader-command.schema.json (263).
public enum ReaderCommandMethod: String, Codable, Sendable, CaseIterable {
    case bookHighlightCreate = "book-highlight.create"
    case bookHighlightUpdate = "book-highlight.update"
    case bookChapterReview = "book.chapterReview"
    case bookDetail = "book.detail"
    case bookSearch = "book.search"
    case bookToc = "book.toc"
    case bookmarkCreate = "bookmark.create"
    case bookmarkDelete = "bookmark.delete"
    case bookmarkList = "bookmark.list"
    case bookmarkOperationQuery = "bookmark.operation.query"
    case bookmarkOperationSettle = "bookmark.operation.settle"
    case bookmarkUpdate = "bookmark.update"
    case bookshelfAdd = "bookshelf.add"
    case bookshelfBookUpdate = "bookshelf.book.update"
    case bookshelfGet = "bookshelf.get"
    case bookshelfGroupAssign = "bookshelf.group.assign"
    case bookshelfList = "bookshelf.list"
    case bookshelfManagementMutationApply = "bookshelf.management.mutation.apply"
    case bookshelfManagementMutationQuery = "bookshelf.management.mutation.query"
    case bookshelfRemove = "bookshelf.remove"
    case bookshelfRemoveBatch = "bookshelf.removeBatch"
    case cacheBookPrefetch = "cache.book.prefetch"
    case cacheBookStatus = "cache.book.status"
    case cacheChapterMaterializationReport = "cache.chapter.materialization.report"
    case cacheClear = "cache.clear"
    case cacheClearOperationQuery = "cache.clear.operation.query"
    case cacheClearOperationSettle = "cache.clear.operation.settle"
    case cacheDownloadCancel = "cache.download.cancel"
    case cacheDownloadOperationQuery = "cache.download.operation.query"
    case cacheDownloadOperationSettle = "cache.download.operation.settle"
    case cacheDownloadPause = "cache.download.pause"
    case cacheDownloadResume = "cache.download.resume"
    case cacheStorageCleanup = "cache.storage.cleanup"
    case cacheStorageCleanupOperationQuery = "cache.storage.cleanup.operation.query"
    case cacheStorageCleanupOperationSettle = "cache.storage.cleanup.operation.settle"
    case cacheStorageSummary = "cache.storage.summary"
    case changeBookSource = "change.bookSource"
    case changeCover = "change.cover"
    case chapterContent = "chapter.content"
    case contentEditDelete = "content-edit.delete"
    case contentEditGet = "content-edit.get"
    case contentEditList = "content-edit.list"
    case contentEditPut = "content-edit.put"
    case coreInfo = "core.info"
    case dictRuleDelete = "dict-rule.delete"
    case dictRuleList = "dict-rule.list"
    case dictRulePut = "dict-rule.put"
    case dictRuleQuery = "dict-rule.query"
    case hostComplete = "host.complete"
    case hostError = "host.error"
    case httpTtsBuildRequest = "http-tts.build-request"
    case httpTtsDelete = "http-tts.delete"
    case httpTtsGet = "http-tts.get"
    case httpTtsImport = "http-tts.import"
    case httpTtsList = "http-tts.list"
    case httpTtsPut = "http-tts.put"
    case importFinalize = "import.finalize"
    case importParse = "import.parse"
    case importPersist = "import.persist"
    case importRollback = "import.rollback"
    case importTransactionQuery = "import.transaction.query"
    case libraryPackageExport = "library.package.export"
    case libraryPackageInspect = "library.package.inspect"
    case libraryPackageRestoreApply = "library.package.restore.apply"
    case libraryPackageRestoreStatus = "library.package.restore.status"
    case libraryResourceRestorePersist = "library.resource.restore.persist"
    case libraryResourceRestoreStatus = "library.resource.restore.status"
    case localBookPositionArchiveList = "local.book.positionArchive.list"
    case localBookCatalog = "local_book.catalog"
    case localBookChapterContent = "local_book.chapter.content"
    case localBookChapterPresentationV1 = "local_book.chapter.presentation.v1"
    case localBookContentMetrics = "local_book.content.metrics"
    case localBookImport = "local_book.import"
    case localBookNavigationBackfillV1 = "local_book.navigation.backfill.v1"
    case localBookParse = "local_book.parse"
    case localBookPresentationKindV1 = "local_book.presentation.kind.v1"
    case localBookToc = "local_book.toc"
    case mangaCacheClassify = "manga.cache.classify"
    case mangaCacheClassifyBatch = "manga.cache.classifyBatch"
    case mangaCacheEvict = "manga.cache.evict"
    case mangaCacheEvictionClaim = "manga.cache.eviction.claim"
    case mangaCacheEvictionComplete = "manga.cache.eviction.complete"
    case mangaCacheEvictionPending = "manga.cache.eviction.pending"
    case mangaCacheMaterializationAbort = "manga.cache.materialization.abort"
    case mangaCacheMaterializationComplete = "manga.cache.materialization.complete"
    case mangaCacheMaterializationPrepare = "manga.cache.materialization.prepare"
    case mangaCacheRecordRead = "manga.cache.recordRead"
    case mangaChapterGet = "manga.chapter.get"
    case mangaEntryGet = "manga.entry.get"
    case mangaPagesExtract = "manga.pages.extract"
    case mangaPagesWindow = "manga.pages.window"
    case mangaResourceInspect = "manga.resource.inspect"
    case mangaResourcePrepare = "manga.resource.prepare"
    case mangaRetentionGet = "manga.retention.get"
    case mangaRetentionList = "manga.retention.list"
    case mangaRetentionSet = "manga.retention.set"
    case mangaSessionProtect = "manga.session.protect"
    case mangaSessionRelease = "manga.session.release"
    case mangaSessionReplace = "manga.session.replace"
    case mangaSessionRuntime = "manga.session.runtime"
    case mangaSourceSwitchCommit = "manga.sourceSwitch.commit"
    case mangaSourceSwitchCommitV2 = "manga.sourceSwitch.commit.v2"
    case mangaSourceSwitchOperationQueryV1 = "manga.sourceSwitch.operation.query.v1"
    case readRecordAccumulate = "read-record.accumulate"
    case readRecordAccumulateReceipt = "read-record.accumulate-receipt"
    case readRecordClear = "read-record.clear"
    case readRecordCreate = "read-record.create"
    case readRecordDelete = "read-record.delete"
    case readRecordDeleteByBook = "read-record.deleteByBook"
    case readRecordList = "read-record.list"
    case readRecordSummary = "read-record.summary"
    case readRecordUpdate = "read-record.update"
    case readerChineseConversionGet = "reader.chinese-conversion.get"
    case readerChineseConversionPut = "reader.chinese-conversion.put"
    case readerLocationResolve = "reader.location.resolve"
    case readingCatalogPage = "reading.catalog.page"
    case readingDirectoryRulesApplyV2 = "reading.directory.rules.apply.v2"
    case readingDirectoryRulesGetV2 = "reading.directory.rules.get.v2"
    case readingDirectoryRulesPrepareV2 = "reading.directory.rules.prepare.v2"
    case readingDirectoryRulesPreviewV2 = "reading.directory.rules.preview.v2"
    case readingDirectoryTargetResolveV2 = "reading.directory.target.resolve.v2"
    case readingDirectoryViewOpenV1 = "reading.directory.view.open.v1"
    case readingDirectoryViewOpenV2 = "reading.directory.view.open.v2"
    case readingDirectoryViewPageV1 = "reading.directory.view.page.v1"
    case readingDirectoryViewPageV2 = "reading.directory.view.page.v2"
    case readingDirectoryViewTargetResolveV1 = "reading.directory.view.target.resolve.v1"
    case readingDocumentWindow = "reading.document.window"
    case readingEntryPrepare = "reading.entry.prepare"
    case readingEntrySnapshot = "reading.entry.snapshot"
    case readingPreparation = "reading.preparation"
    case readingProcessingSettingsGet = "reading.processing-settings.get"
    case readingProcessingSettingsPut = "reading.processing-settings.put"
    case readingProgressGet = "reading.progress.get"
    case readingProgressOperationQuery = "reading.progress.operation.query"
    case readingProgressUpdate = "reading.progress.update"
    case replaceRuleCreate = "replace-rule.create"
    case replaceRuleDelete = "replace-rule.delete"
    case replaceRuleList = "replace-rule.list"
    case replaceRuleUpdate = "replace-rule.update"
    case replaceApply = "replace.apply"
    case replacePersist = "replace.persist"
    case replacePreview = "replace.preview"
    case replaceUndo = "replace.undo"
    case replaceValidate = "replace.validate"
    case rssSourceExport = "rss-source.export"
    case rssSourceImport = "rss-source.import"
    case rssSourceList = "rss-source.list"
    case rssSourcePut = "rss-source.put"
    case rssFavoriteList = "rss.favorite.list"
    case rssItemRead = "rss.item.read"
    case rssList = "rss.list"
    case rssParse = "rss.parse"
    case rssRefresh = "rss.refresh"
    case rssSubscriptionAdd = "rss.subscription.add"
    case rssSubscriptionCreate = "rss.subscription.create"
    case rssSubscriptionDelete = "rss.subscription.delete"
    case rssSubscriptionItems = "rss.subscription.items"
    case rssSubscriptionList = "rss.subscription.list"
    case rssSubscriptionRefresh = "rss.subscription.refresh"
    case rssSubscriptionUpdate = "rss.subscription.update"
    case ruleBundleExport = "rule-bundle.export"
    case ruleBundleImport = "rule-bundle.import"
    case ruleSubDelete = "rule-sub.delete"
    case ruleSubGet = "rule-sub.get"
    case ruleSubList = "rule-sub.list"
    case ruleSubPut = "rule-sub.put"
    case ruleSubUpdatePreviewV1 = "rule-sub.update.preview.v1"
    case rulesMutationApply = "rules.mutation.apply"
    case rulesMutationQuery = "rules.mutation.query"
    case runtimeCancel = "runtime.cancel"
    case runtimeHostSmoke = "runtime.hostSmoke"
    case runtimePing = "runtime.ping"
    case runtimeSetHostCapabilities = "runtime.setHostCapabilities"
    case runtimeShutdown = "runtime.shutdown"
    case runtimeStatus = "runtime.status"
    case runtimeStorageApply = "runtime.storage.apply"
    case runtimeStorageBackupCreate = "runtime.storage.backup.create"
    case runtimeStorageBackupRestore = "runtime.storage.backup.restore"
    case runtimeStorageBackupRestoreStatus = "runtime.storage.backup.restore.status"
    case runtimeStorageExport = "runtime.storage.export"
    case runtimeStorageFlush = "runtime.storage.flush"
    case runtimeStorageRestore = "runtime.storage.restore"
    case searchBookBatchGet = "search-book.batch.get"
    case searchBookDelete = "search-book.delete"
    case searchBookGet = "search-book.get"
    case searchBookList = "search-book.list"
    case searchBookPut = "search-book.put"
    case searchBookRelated = "search-book.related"
    case searchKeywordDelete = "search-keyword.delete"
    case searchKeywordGet = "search-keyword.get"
    case searchKeywordList = "search-keyword.list"
    case searchKeywordPut = "search-keyword.put"
    case searchContent = "search.content"
    case searchCover = "search.cover"
    case searchHistoryAdd = "search.history.add"
    case searchHistoryClear = "search.history.clear"
    case searchHistoryList = "search.history.list"
    case sourceCheck = "source.check"
    case sourceCheckEphemeralRun = "source.check.ephemeral.run"
    case sourceCheckReportClear = "source.check.report.clear"
    case sourceCheckRun = "source.check.run"
    case sourceDebug = "source.debug"
    case sourceDelete = "source.delete"
    case sourceExplore = "source.explore"
    case sourceExploreKinds = "source.exploreKinds"
    case sourceExport = "source.export"
    case sourceGroupCatalog = "source.group.catalog"
    case sourceImageRequest = "source.imageRequest"
    case sourceImport = "source.import"
    case sourceList = "source.list"
    case sourceLoginInspect = "source.login.inspect"
    case sourceLoginSubmit = "source.login.submit"
    case sourceSupply = "source.supply"
    case sourceSwitchCommit = "source.switch.commit"
    case sourceSwitchFinalize = "source.switch.finalize"
    case sourceSwitchPendingList = "source.switch.pending.list"
    case sourceSwitchRecover = "source.switch.recover"
    case sourceSwitchRollback = "source.switch.rollback"
    case sourceSwitchTransactionQuery = "source.switch.transaction.query"
    case sourceUpdate = "source.update"
    case syncBackup = "sync.backup"
    case syncBackupAutoDecision = "sync.backup.auto.decision"
    case syncBackupContentPlan = "sync.backup.content.plan"
    case syncBackupRestoreScopePlan = "sync.backup.restore.scope.plan"
    case syncBackupRetention = "sync.backup.retention"
    case syncConflictResolve = "sync.conflict.resolve"
    case syncMerge = "sync.merge"
    case syncWebdavBackupReceiptQuery = "sync.webdav.backup.receipt.query"
    case syncWebdavBackupRetentionSkip = "sync.webdav.backup.retention.skip"
    case syncWebdavDirectoryListPlan = "sync.webdav.directory.list.plan"
    case syncWebdavMultistatusParse = "sync.webdav.multistatus.parse"
    case syncWebdavPlan = "sync.webdav.plan"
    case syncWebdavProgressMerge = "sync.webdav.progress.merge"
    case syncWebdavProgressPushPlan = "sync.webdav.progress.push.plan"
    case syncWebdavRemoteBookLocalImportPlan = "sync.webdav.remote-book.local-import.plan"
    case syncWebdavRemoteBookPlan = "sync.webdav.remote-book.plan"
    case syncWebdavRemoteBookResult = "sync.webdav.remote-book.result"
    case syncWebdavTransactionAbort = "sync.webdav.transaction.abort"
    case syncWebdavTransactionAdvance = "sync.webdav.transaction.advance"
    case syncWebdavTransactionCommit = "sync.webdav.transaction.commit"
    case syncWebdavTransactionResolve = "sync.webdav.transaction.resolve"
    case syncWebdavTransactionStart = "sync.webdav.transaction.start"
    case ttsChapterPlan = "tts.chapter.plan"
    case ttsConfigGet = "tts.config.get"
    case ttsConfigPut = "tts.config.put"
    case ttsQueueNext = "tts.queue.next"
    case ttsQueuePause = "tts.queue.pause"
    case ttsQueuePlay = "tts.queue.play"
    case ttsQueuePrev = "tts.queue.prev"
    case ttsQueueReportCallback = "tts.queue.report-callback"
    case ttsQueueReportStatus = "tts.queue.report-status"
    case ttsQueueResume = "tts.queue.resume"
    case ttsQueueSeek = "tts.queue.seek"
    case ttsQueueSetRate = "tts.queue.set-rate"
    case ttsQueueSkip = "tts.queue.skip"
    case ttsQueueStatus = "tts.queue.status"
    case ttsQueueStop = "tts.queue.stop"
    case ttsSlice = "tts.slice"
    case txtTocRuleCreate = "txt-toc-rule.create"
    case txtTocRuleDelete = "txt-toc-rule.delete"
    case txtTocRuleList = "txt-toc-rule.list"
    case txtTocRulePreview = "txt-toc-rule.preview"
    case txtTocRuleUpdate = "txt-toc-rule.update"
}

/// Host capabilities declared by reader-command.schema.json (19).
public enum ReaderHostCapability: String, Codable, Sendable, CaseIterable {
    case browserInteractive = "browser.interactive"
    case cacheGet = "cache.get"
    case cachePut = "cache.put"
    case captchaVerify = "captcha.verify"
    case cookieGet = "cookie.get"
    case cookieSet = "cookie.set"
    case fileRead = "file.read"
    case fileWrite = "file.write"
    case hostSmokeEcho = "host.smoke.echo"
    case httpExecute = "http.execute"
    case logEmit = "log.emit"
    case mangaResourceTransfer = "manga.resource.transfer"
    case mediaDownload = "media.download"
    case persistenceGet = "persistence.get"
    case persistencePut = "persistence.put"
    case sourceAction = "source.action"
    case systemInfo = "system.info"
    case timeNow = "time.now"
    case webviewEvaluateJavaScript = "webview.evaluateJavaScript"
}

/// ErrorCode vocabulary from reader-event.schema.json (11).
public enum ReaderErrorCode: String, Codable, Sendable, CaseIterable {
    case bookAlreadyOnShelf = "BOOK_ALREADY_ON_SHELF"
    case busy = "BUSY"
    case cancelled = "CANCELLED"
    case `internal` = "INTERNAL"
    case invalidMessage = "INVALID_MESSAGE"
    case invalidParams = "INVALID_PARAMS"
    case invalidProtocolVersion = "INVALID_PROTOCOL_VERSION"
    case resourceExhausted = "RESOURCE_EXHAUSTED"
    case timeout = "TIMEOUT"
    case transactionPending = "TRANSACTION_PENDING"
    case unknownMethod = "UNKNOWN_METHOD"
}

/// Advertised feature-gate names (x-reader-core-v1-capabilities).
/// These are capability gates, not 1:1 method names; keep them as raw wire strings.
public enum ReaderAdvertisedCapabilities {
    public static let names: [String] = [
        "core.info",
        "runtime.ping",
        "runtime.hostSmoke",
        "runtime.cancel",
        "runtime.status",
        "runtime.storage.restore",
        "runtime.storage.flush",
        "runtime.storage.export",
        "runtime.storage.apply",
        "runtime.shutdown",
        "runtime.setHostCapabilities",
        "host.complete",
        "host.error",
        "manga.chapter.v1",
        "manga.resource.prepare.v1",
        "manga.offline.v1",
        "manga.entry.v1",
        "manga.sourceSwitch.receipt.v1",
        "host.bus.v1",
        "http.execute",
        "runtime.config.v1",
        "remote.reading.v1",
        "sync.v1",
        "local_book.v1",
        "bookshelf.v1",
        "search.content.cursor.v1",
        "chapter.content.cacheOnly.v1",
        "reading.document.window.v1",
        "reading.progress.compareAndSet.v1",
        "reading.progress.sourceFinalizeReceipt.v1",
        "reading.catalog.page.v1",
        "reading.directory.view.v1",
        "reading.directory.view.v2",
        "local_book.navigation.v1",
        "bookshelf.pageProjection.v1",
        "bookshelf.anchorPage.v1",
        "bookshelf.contentKindFilter.v1",
        "reading.preparation.v1",
        "reading.entry.prepare.v1",
        "reading.entry.localImageStyle.v1",
        "reading.entry.snapshot.v1",
        "reading.entry.firstFrame.v1",
        "reading.entry.snapshot.window.v1",
        "source.supply.v1",
        "source.list.byId.v1",
        "source.check.mode.v1",
        "host.http.timeout.v1",
        "source.check.report.v1",
        "source.check.report.v2",
        "rules.mutation.exact.v1",
        "rules.mutation.subscription.v1",
        "rules.mutation.conversion.v1",
        "bookshelf.managementMutation.v1",
        "rules.mutation.source-management.v1",
        "source.group.metadata.v1",
        "rules.mutation.source-groups.v1",
        "bookshelf.removalMutation.v1",
        "rules.mutation.directory-rules.v1",
        "library.metadataRestore.status.v1",
        "library.metadataRestore.apply.v1",
        "library.metadataExport.v1",
        "library.metadataInspect.v1",
        "sync.webdav.restoreSelection.v1",
        "local_book.originalExpectation.v1",
        "library.resourceBundle.v1",
        "library.resourceRestore.v1",
        "runtime.storage.backup.create",
        "runtime.storage.backup.restore",
        "source.check.keyword_override.v1",
        "source.check.ephemeral.v1",
        "source.check.report.clear.v1",
        "source.import.conditional.v1",
        "source.list.summary.v1",
        "cache.storage.cleanup.operation.v1",
        "book.search.page-receipt.v1",
    ]
}

/// Method -> result data $ref name, from x-reader-core-v1-result-data-defs.
public enum ReaderResultDataDefs {
    public static let defByMethod: [String: String] = [
        "book-highlight.create": "BookHighlightCreateData",
        "book-highlight.list": "BookHighlightListData",
        "book-highlight.update": "BookHighlightUpdateData",
        "bookmark.create": "BookmarkCreateData",
        "bookmark.delete": "BookmarkDeleteData",
        "bookmark.list": "BookmarkListData",
        "bookmark.operation.query": "BookmarkOperationQueryData",
        "bookmark.operation.settle": "BookmarkOperationReceipt",
        "bookmark.update": "BookmarkUpdateData",
        "bookshelf.add": "BookshelfAddData",
        "bookshelf.book.update": "BookshelfBookUpdateData",
        "bookshelf.get": "BookshelfGetData",
        "bookshelf.list": "BookshelfListData",
        "bookshelf.management.mutation.apply": "BookshelfManagementReceipt",
        "bookshelf.management.mutation.query": "BookshelfManagementQueryData",
        "bookshelf.remove": "BookshelfRemoveData",
        "bookshelf.removeBatch": "BookshelfRemoveBatchData",
        "cache.book.prefetch": "CacheBookPrefetchData",
        "cache.book.status": "CacheBookStatusData",
        "cache.chapter.materialization.report": "CacheChapterMaterializationReportData",
        "cache.clear": "CacheClearData",
        "cache.clear.operation.query": "CacheClearOperationQueryData",
        "cache.clear.operation.settle": "CacheClearOperationReceipt",
        "cache.download.cancel": "CacheDownloadTaskResult",
        "cache.download.operation.query": "DownloadOperationQueryData",
        "cache.download.operation.settle": "DownloadOperationReceipt",
        "cache.download.pause": "CacheDownloadTaskResult",
        "cache.download.resume": "CacheDownloadTaskResult",
        "cache.storage.cleanup": "CacheStorageData",
        "cache.storage.cleanup.operation.query": "CacheStorageCleanupOperationReceipt",
        "cache.storage.cleanup.operation.settle": "CacheStorageCleanupOperationReceipt",
        "cache.storage.summary": "CacheStorageData",
        "chapter.content": "ChapterContentData",
        "core.info": "CoreInfoData",
        "import.transaction.query": "ImportTransactionQueryData",
        "library.package.export": "LibraryPackageExportData",
        "library.package.inspect": "LibraryPackageInspectData",
        "library.package.restore.apply": "LibraryPackageRestoreApplyData",
        "library.package.restore.status": "LibraryPackageRestoreStatusData",
        "library.resource.restore.persist": "LibraryResourceRestoreData",
        "library.resource.restore.status": "LibraryResourceRestoreData",
        "local.book.positionArchive.list": "LocalBookPositionArchiveListData",
        "local_book.chapter.content": "LocalBookChapterContentData",
        "local_book.chapter.presentation.v1": "LocalBookChapterPresentationData",
        "local_book.content.metrics": "LocalBookContentMetricsData",
        "local_book.navigation.backfill.v1": "LocalBookNavigationBackfillData",
        "local_book.presentation.kind.v1": "LocalBookPresentationKindData",
        "local_book.toc": "LocalBookTocData",
        "manga.cache.classify": "MangaCacheClassifyResult",
        "manga.cache.classifyBatch": "MangaCacheClassifyBatchResult",
        "manga.cache.evict": "MangaCacheEvictResult",
        "manga.cache.eviction.claim": "MangaCacheEvictionClaimResult",
        "manga.cache.eviction.complete": "MangaCacheEvictionCompleteResult",
        "manga.cache.eviction.pending": "MangaCacheEvictionPendingResult",
        "manga.cache.materialization.abort": "MangaCacheMaterializationAbortResult",
        "manga.cache.materialization.complete": "MangaCacheMaterializationCompleteResult",
        "manga.cache.materialization.prepare": "MangaCacheMaterializationPrepareResult",
        "manga.cache.recordRead": "MangaCacheRecordReadResult",
        "manga.chapter.get": "MangaChapterData",
        "manga.entry.get": "MangaEntryData",
        "manga.pages.window": "MangaChapterWindow",
        "manga.resource.inspect": "MangaResourceInspectData",
        "manga.resource.prepare": "MangaResourcePrepareData",
        "manga.retention.get": "MangaRetentionSetResult",
        "manga.retention.list": "MangaRetentionListResult",
        "manga.retention.set": "MangaRetentionSetResult",
        "manga.session.protect": "MangaSessionProtectResult",
        "manga.session.release": "MangaSessionReleaseResult",
        "manga.session.replace": "MangaSessionReplaceResult",
        "manga.session.runtime": "MangaSessionRuntimeResult",
        "manga.sourceSwitch.commit": "MangaSourceSwitchData",
        "manga.sourceSwitch.commit.v2": "MangaSourceSwitchOperationReceipt",
        "manga.sourceSwitch.operation.query.v1": "MangaSourceSwitchOperationQueryData",
        "read-record.accumulate": "ReadRecordAccumulateData",
        "read-record.accumulate-receipt": "ReadRecordAccumulateReceiptData",
        "read-record.clear": "ReadRecordClearData",
        "read-record.create": "ReadRecordCreateData",
        "read-record.delete": "ReadRecordDeleteData",
        "read-record.deleteByBook": "ReadRecordDeleteByBookData",
        "read-record.list": "ReadRecordListData",
        "read-record.summary": "ReadRecordSummaryData",
        "read-record.update": "ReadRecordUpdateData",
        "reading.directory.rules.apply.v2": "DirectoryRulesDataV2",
        "reading.directory.rules.get.v2": "DirectoryRulesDataV2",
        "reading.directory.rules.prepare.v2": "DirectoryRulesDataV2",
        "reading.directory.rules.preview.v2": "DirectoryRulesDataV2",
        "reading.directory.target.resolve.v2": "DirectoryTargetResolveDataV2",
        "reading.directory.view.open.v1": "DirectoryViewOpenData",
        "reading.directory.view.open.v2": "DirectoryViewOpenDataV2",
        "reading.directory.view.page.v1": "DirectoryViewPageData",
        "reading.directory.view.page.v2": "DirectoryViewPageDataV2",
        "reading.directory.view.target.resolve.v1": "DirectoryViewTargetResolveData",
        "reading.progress.get": "ReadingProgressGetData",
        "reading.progress.operation.query": "ReadingProgressOperationQueryData",
        "reading.progress.update": "ReadingProgressUpdateData",
        "replace.apply": "ReplaceApplyData",
        "replace.persist": "ReplacePersistData",
        "replace.preview": "ReplacePreviewData",
        "replace.undo": "ReplaceUndoData",
        "replace.validate": "ReplaceValidateData",
        "rules.mutation.apply": "RulesMutationReceipt",
        "rules.mutation.query": "RulesMutationQueryData",
        "runtime.setHostCapabilities": "RuntimeSetHostCapabilitiesData",
        "runtime.status": "RuntimeStatusData",
        "runtime.storage.backup.create": "RuntimeStorageBackupCreateData",
        "runtime.storage.backup.restore": "RuntimeStorageBackupRestoreData",
        "runtime.storage.backup.restore.status": "RuntimeStorageBackupRestoreStatusData",
        "search-book.batch.get": "SearchBookBatchGetData",
        "search-book.related": "SearchBookRelatedData",
        "search.content": "SearchContentData",
        "source.check.ephemeral.run": "SourceCheckResultData",
        "source.check.report.clear": "SourceCheckReportClearData",
        "source.check.run": "SourceCheckResultData",
        "source.group.catalog": "SourceGroupCatalogData",
        "source.login.inspect": "SourceLoginInspectData",
        "source.login.submit": "SourceLoginSubmitData",
        "source.switch.commit": "SourceSwitchCommitData",
        "source.switch.finalize": "SourceSwitchFinalizeData",
        "source.switch.pending.list": "SourceSwitchPendingListData",
        "source.switch.recover": "SourceSwitchRecoverData",
        "source.switch.rollback": "SourceSwitchRollbackData",
        "source.switch.transaction.query": "SourceSwitchTransactionQueryData",
        "sync.backup.auto.decision": "SyncBackupAutoDecisionData",
        "sync.backup.content.plan": "SyncBackupContentPlanData",
        "sync.backup.restore.scope.plan": "SyncBackupRestoreScopePlanData",
        "sync.webdav.backup.receipt.query": "SyncWebDavBackupReceiptData",
        "sync.webdav.backup.retention.skip": "SyncWebDavBackupReceiptData",
        "sync.webdav.directory.list.plan": "SyncWebDavDirectoryListPlanData",
        "sync.webdav.multistatus.parse": "SyncWebDavMultistatusParseData",
        "sync.webdav.progress.merge": "SyncWebDavProgressMergeData",
        "sync.webdav.progress.push.plan": "SyncWebDavProgressPushPlanData",
        "sync.webdav.remote-book.local-import.plan": "SyncWebDavRemoteBookLocalImportPlanData",
        "sync.webdav.remote-book.plan": "SyncWebDavRemoteBookPlanData",
        "sync.webdav.remote-book.result": "SyncWebDavRemoteBookResultData",
        "sync.webdav.transaction.abort": "SyncWebDavTransactionData",
        "sync.webdav.transaction.advance": "SyncWebDavTransactionData",
        "sync.webdav.transaction.commit": "SyncWebDavTransactionData",
        "sync.webdav.transaction.resolve": "SyncWebDavTransactionData",
        "sync.webdav.transaction.start": "SyncWebDavTransactionData",
    ]
}

/// Structured Core error carried by `error` events.
public struct ReaderCoreError: Codable, Sendable, Equatable {
    public let code: ReaderErrorCode
    public let message: String
    public let retryable: Bool
    public let details: [String: ReaderJSONValue]?

    public init(code: ReaderErrorCode, message: String, retryable: Bool, details: [String: ReaderJSONValue]? = nil) {
        self.code = code
        self.message = message
        self.retryable = retryable
        self.details = details
    }
}

/// Command envelope. `params` is a dynamic object because v1 is method-polymorphic;
/// typed bodies are published below and selected by ReaderCommandMethod.
public struct ReaderCommandEnvelope: Codable, Sendable {
    public let protocolVersion: Int
    public let requestId: Int64
    public let method: ReaderCommandMethod
    public let params: [String: ReaderJSONValue]?

    public init(requestId: Int64, method: ReaderCommandMethod, params: [String: ReaderJSONValue]? = nil, protocolVersion: Int = 1) {
        self.protocolVersion = protocolVersion
        self.requestId = requestId
        self.method = method
        self.params = params
    }
}

/// Event envelopes from reader-event.schema.json.
public struct ReaderResultEvent: Codable, Sendable {
    public let deliveryId: Int64?
    public let protocolVersion: Int
    public let requestId: Int64
    public let type: String
    public let data: [String: ReaderJSONValue]
}

public struct ReaderErrorEvent: Codable, Sendable {
    public let deliveryId: Int64?
    public let protocolVersion: Int
    public let requestId: Int64
    public let type: String
    public let error: ReaderCoreError
}

public struct ReaderHostRequestEvent: Codable, Sendable {
    public let deliveryId: Int64?
    public let protocolVersion: Int
    public let requestId: Int64
    public let type: String
    public let operationId: Int64
    public let capability: ReaderHostCapability
    public let params: [String: ReaderJSONValue]
}

/// Kind of non-terminal command update.
public enum ReaderUpdateKind: String, Codable, Sendable, CaseIterable {
    case bookChanged = "bookChanged"
    case downloadProgress = "downloadProgress"
    case sourceChanged = "sourceChanged"
}

public struct ReaderUpdateEvent: Codable, Sendable {
    public let deliveryId: Int64?
    public let protocolVersion: Int
    public let requestId: Int64
    public let type: String
    public let kind: ReaderUpdateKind
    public let data: [String: ReaderJSONValue]
}

/// Event kinds declared by the schema: result, error, host.request, update.
public enum ReaderEventKinds {
    public static let wires: [String] = ["result", "error", "host.request", "update"]
}

/// Storage format selection for a fresh runtime directory.
public enum ReaderFreshStorageFormat: String, Codable, Sendable, CaseIterable {
    case library47 = "library47"
    case library48 = "library48"
    case library49 = "library49"
    case library50 = "library50"
}

/// Runtime config (reader-runtime-config.schema.json).
public struct ReaderRuntimeConfig: Codable, Sendable {
    public let dataDirectory: String?
    public let cacheDirectory: String?
    public let storageMigration: ReaderStorageMigration?
    public let freshStorageFormat: ReaderFreshStorageFormat?
    public init(dataDirectory: String? = nil, cacheDirectory: String? = nil, storageMigration: ReaderStorageMigration? = nil, freshStorageFormat: ReaderFreshStorageFormat? = nil) {
        self.dataDirectory = dataDirectory
        self.cacheDirectory = cacheDirectory
        self.storageMigration = storageMigration
        self.freshStorageFormat = freshStorageFormat
    }
}

public struct ReaderStorageMigration: Codable, Sendable {
    public let sourceSchemaVersion: Int64
    public let targetSchemaVersion: Int64
    public init(sourceSchemaVersion: Int64, targetSchemaVersion: Int64) {
        self.sourceSchemaVersion = sourceSchemaVersion
        self.targetSchemaVersion = targetSchemaVersion
    }
}

/// Losslessly carries open objects owned by Core, including import journals.
public enum ReaderM1JSONValue: Codable, Sendable, Equatable {
    case null
    case bool(Bool)
    case integer(Int64)
    case unsignedInteger(UInt64)
    case number(Double)
    case string(String)
    case array([ReaderM1JSONValue])
    case object([String: ReaderM1JSONValue])

    public init(from decoder: any Decoder) throws {
        let value = try decoder.singleValueContainer()
        if value.decodeNil() { self = .null }
        else if let boolean = try? value.decode(Bool.self) { self = .bool(boolean) }
        else if let integer = try? value.decode(Int64.self) { self = .integer(integer) }
        else if let integer = try? value.decode(UInt64.self) { self = .unsignedInteger(integer) }
        else if let number = try? value.decode(Double.self) { self = .number(number) }
        else if let string = try? value.decode(String.self) { self = .string(string) }
        else if let array = try? value.decode([ReaderM1JSONValue].self) { self = .array(array) }
        else { self = .object(try value.decode([String: ReaderM1JSONValue].self)) }
    }

    public func encode(to encoder: any Encoder) throws {
        var value = encoder.singleValueContainer()
        switch self {
        case .null: try value.encodeNil()
        case .bool(let boolean): try value.encode(boolean)
        case .integer(let integer): try value.encode(integer)
        case .unsignedInteger(let integer): try value.encode(integer)
        case .number(let number): try value.encode(number)
        case .string(let string): try value.encode(string)
        case .array(let array): try value.encode(array)
        case .object(let object): try value.encode(object)
        }
    }
}

/// An optional property whose explicit null is a business operation.
public enum PatchField<Value: Codable & Sendable>: Sendable {
    case absent
    case null
    case value(Value)
}

extension KeyedDecodingContainer {
    func decodePatchField<Value: Codable & Sendable>(
        _ valueType: Value.Type, forKey key: Key
    ) throws -> PatchField<Value> {
        guard contains(key) else { return .absent }
        if try decodeNil(forKey: key) { return .null }
        return .value(try decode(valueType, forKey: key))
    }
}

extension KeyedEncodingContainer {
    mutating func encodePatchField<Value: Codable & Sendable>(
        _ field: PatchField<Value>, forKey key: Key
    ) throws {
        switch field {
        case .absent: break
        case .null: try encodeNil(forKey: key)
        case .value(let value): try encode(value, forKey: key)
        }
    }
}

public struct ReaderTypedCommand<Params: Codable & Sendable>: Codable, Sendable {
    public let protocolVersion: Int
    public let requestId: Int64
    public let method: ReaderCommandMethod
    public let params: Params

    public init(requestId: Int64, method: ReaderCommandMethod, params: Params) {
        self.protocolVersion = 1
        self.requestId = requestId
        self.method = method
        self.params = params
    }
}

public struct ReaderTypedResult<Payload: Codable & Sendable>: Codable, Sendable {
    public let deliveryId: Int64?
    public let protocolVersion: Int
    public let requestId: Int64
    public let type: String
    public let data: Payload
}

public struct ReaderTypedHostRequest<Params: Codable & Sendable>: Codable, Sendable {
    public let deliveryId: Int64?
    public let protocolVersion: Int
    public let requestId: Int64
    public let type: String
    public let operationId: Int64
    public let capability: ReaderHostCapability
    public let params: Params
}

/// The method identity and codec types retained by the original pending request.
public struct ReaderRPC<Params: Codable & Sendable, Payload: Codable & Sendable>: Sendable {
    public let method: ReaderCommandMethod

    public func encode(requestId: Int64, params: Params) throws -> Data {
        try JSONEncoder().encode(ReaderTypedCommand(requestId: requestId, method: method, params: params))
    }

    public func decode(_ bytes: Data) throws -> ReaderTypedResult<Payload> {
        try JSONDecoder().decode(ReaderTypedResult<Payload>.self, from: bytes)
    }
}
