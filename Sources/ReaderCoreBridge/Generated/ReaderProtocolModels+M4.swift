// GENERATED FILE — DO NOT EDIT.
// Generator: scripts/generate-protocol-bindings.mjs
// Inputs and SHA-256 fingerprints:
//   protocol/reader-command.schema.json  359671c6a466fbb427cf2a9c7727bd429aba31a57f5e5eeb7fff959c539765a7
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

public enum ReaderM4 {
    public static let libraryPackageExport = ReaderRPC<M4LibraryPackageExportParams, M4LibraryPackageExportData>(method: .libraryPackageExport)
    public static let libraryPackageInspect = ReaderRPC<M4LibraryPackageInspectParams, M4LibraryPackageInspectData>(method: .libraryPackageInspect)
    public static let libraryPackageRestoreApply = ReaderRPC<M4LibraryPackageRestoreApplyParams, M4LibraryPackageRestoreApplyData>(method: .libraryPackageRestoreApply)
    public static let libraryPackageRestoreStatus = ReaderRPC<M4LibraryPackageRestoreStatusParams, M4LibraryPackageRestoreStatusData>(method: .libraryPackageRestoreStatus)
    public static let libraryResourceRestoreStatus = ReaderRPC<M4LibraryResourceRestoreStatusParams, M4LibraryResourceRestoreData>(method: .libraryResourceRestoreStatus)
    public static let libraryResourceRestorePersist = ReaderRPC<M4LibraryResourceRestorePersistParams, M4LibraryResourceRestoreData>(method: .libraryResourceRestorePersist)
    public static let runtimeStorageBackupCreate = ReaderRPC<M4RuntimeStorageBackupCreateParams, M4RuntimeStorageBackupCreateData>(method: .runtimeStorageBackupCreate)
    public static let runtimeStorageBackupRestore = ReaderRPC<M4RuntimeStorageBackupRestoreParams, M4RuntimeStorageBackupRestoreData>(method: .runtimeStorageBackupRestore)
    public static let runtimeStorageBackupRestoreStatus = ReaderRPC<M4RuntimeStorageBackupRestoreStatusParams, M4RuntimeStorageBackupRestoreStatusData>(method: .runtimeStorageBackupRestoreStatus)
}

public struct M4LibraryPackageExportParams: Codable, Sendable {
    public let password: String

    public init(password: String) {
        self.password = password
    }
}

public struct M4LibraryPackageExportData: Codable, Sendable {
    public let format: String
    public let version: Int64
    public let content: String
    public let packageSha256: String
    public let businessSha256: String?
    public let byteLength: Int64

    public init(format: String, version: Int64, content: String, packageSha256: String, businessSha256: String? = nil, byteLength: Int64) {
        self.format = format
        self.version = version
        self.content = content
        self.packageSha256 = packageSha256
        self.businessSha256 = businessSha256
        self.byteLength = byteLength
    }
}

public struct M4LibraryPackageInspectParams: Codable, Sendable {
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

public struct M4LibraryPackageInspectData: Codable, Sendable {
    public let format: String
    public let version: Int64
    public let packageSha256: String
    public let businessSha256: String?
    public let byteLength: Int64
    public let createdAtUnixMillis: Int64
    public let scope: String
    public let resourcesIncluded: Bool
    public let counts: M4LibraryPackageInspectCounts
    public let localOriginals: [ReaderM1JSONValue]?
    public let sourceLibraryId: String?

    public init(format: String, version: Int64, packageSha256: String, businessSha256: String? = nil, byteLength: Int64, createdAtUnixMillis: Int64, scope: String, resourcesIncluded: Bool, counts: M4LibraryPackageInspectCounts, localOriginals: [ReaderM1JSONValue]? = nil, sourceLibraryId: String? = nil) {
        self.format = format
        self.version = version
        self.packageSha256 = packageSha256
        self.businessSha256 = businessSha256
        self.byteLength = byteLength
        self.createdAtUnixMillis = createdAtUnixMillis
        self.scope = scope
        self.resourcesIncluded = resourcesIncluded
        self.counts = counts
        self.localOriginals = localOriginals
        self.sourceLibraryId = sourceLibraryId
    }
}

public struct M4LibraryPackageInspectCounts: Codable, Sendable {
    public let books: Int64
    public let shelfEntries: Int64
    public let progressEntries: Int64
    public let historyEntries: Int64
    public let bookmarks: Int64
    public let highlights: Int64
    public let groups: Int64
    public let readRecords: Int64
    public let sources: Int64
    public let configurationEntries: Int64

    public init(books: Int64, shelfEntries: Int64, progressEntries: Int64, historyEntries: Int64, bookmarks: Int64, highlights: Int64, groups: Int64, readRecords: Int64, sources: Int64, configurationEntries: Int64) {
        self.books = books
        self.shelfEntries = shelfEntries
        self.progressEntries = progressEntries
        self.historyEntries = historyEntries
        self.bookmarks = bookmarks
        self.highlights = highlights
        self.groups = groups
        self.readRecords = readRecords
        self.sources = sources
        self.configurationEntries = configurationEntries
    }
}

public struct M4LibraryPackageRestoreApplyParams: Codable, Sendable {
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

public struct M4LibraryPackageRestoreApplyData: Codable, Sendable {
    public let operationId: String
    public let packageSha256: String
    public let status: M4LibraryPackageRestoreApplyDataStatus

    public init(operationId: String, packageSha256: String, status: M4LibraryPackageRestoreApplyDataStatus) {
        self.operationId = operationId
        self.packageSha256 = packageSha256
        self.status = status
    }
}

/// Wire values of M4LibraryPackageRestoreApplyDataStatus.
public enum M4LibraryPackageRestoreApplyDataStatus: String, Codable, Sendable, CaseIterable {
    case committedCurrent = "committedCurrent"
    case committedHistorical = "committedHistorical"
}

public struct M4LibraryPackageRestoreStatusParams: Codable, Sendable {
    public let operationId: String
    public let packageSha256: String

    public init(operationId: String, packageSha256: String) {
        self.operationId = operationId
        self.packageSha256 = packageSha256
    }
}

public struct M4LibraryPackageRestoreStatusData: Codable, Sendable {
    public let operationId: String
    public let packageSha256: String
    public let status: M4LibraryPackageRestoreStatusDataStatus

    public init(operationId: String, packageSha256: String, status: M4LibraryPackageRestoreStatusDataStatus) {
        self.operationId = operationId
        self.packageSha256 = packageSha256
        self.status = status
    }
}

/// Wire values of M4LibraryPackageRestoreStatusDataStatus.
public enum M4LibraryPackageRestoreStatusDataStatus: String, Codable, Sendable, CaseIterable {
    case missing = "missing"
    case committedCurrent = "committedCurrent"
    case committedHistorical = "committedHistorical"
}

public struct M4LibraryResourceRestoreStatusParams: Codable, Sendable {
    public let binding: M4LibraryResourceRestoreBinding

    public init(binding: M4LibraryResourceRestoreBinding) {
        self.binding = binding
    }
}

public struct M4LibraryResourceRestoreBinding: Codable, Sendable {
    public let schemaVersion: Int64
    public let parentOperationId: String
    public let packageSha256: String
    public let bundleSha256: String
    public let childOperationId: String
    public let bookId: String
    public let originalSha256: String
    public let originalBytes: Int64
    public let sourceFormat: String
    public let targetBasis: String?

    public init(schemaVersion: Int64, parentOperationId: String, packageSha256: String, bundleSha256: String, childOperationId: String, bookId: String, originalSha256: String, originalBytes: Int64, sourceFormat: String, targetBasis: String? = nil) {
        self.schemaVersion = schemaVersion
        self.parentOperationId = parentOperationId
        self.packageSha256 = packageSha256
        self.bundleSha256 = bundleSha256
        self.childOperationId = childOperationId
        self.bookId = bookId
        self.originalSha256 = originalSha256
        self.originalBytes = originalBytes
        self.sourceFormat = sourceFormat
        self.targetBasis = targetBasis
    }
}

public struct M4LibraryResourceRestoreData: Codable, Sendable {
    public let binding: M4LibraryResourceRestoreBinding
    public let status: M4LibraryResourceRestoreDataStatus
    public let parentStatus: String
    public let book: M4LibraryResourceRestoreBook?
    public let rollbackToken: M4ImportLocalBookRollbackToken?
    public let originalExpectation: M4LocalBookOriginalExpectationData?

    public init(binding: M4LibraryResourceRestoreBinding, status: M4LibraryResourceRestoreDataStatus, parentStatus: String, book: M4LibraryResourceRestoreBook? = nil, rollbackToken: M4ImportLocalBookRollbackToken? = nil, originalExpectation: M4LocalBookOriginalExpectationData? = nil) {
        self.binding = binding
        self.status = status
        self.parentStatus = parentStatus
        self.book = book
        self.rollbackToken = rollbackToken
        self.originalExpectation = originalExpectation
    }
}

/// Wire values of M4LibraryResourceRestoreDataStatus.
public enum M4LibraryResourceRestoreDataStatus: String, Codable, Sendable, CaseIterable {
    case missing = "missing"
    case persisted = "persisted"
    case finalized = "finalized"
    case rolledBack = "rolledBack"
}

public struct M4LibraryResourceRestoreBook: Codable, Sendable {
    public let bookId: String
    public let title: String
    public let author: String

    public init(bookId: String, title: String, author: String) {
        self.bookId = bookId
        self.title = title
        self.author = author
    }
}

public struct M4ImportLocalBookRollbackToken: Codable, Sendable {
    public let kind: M4ImportLocalBookRollbackTokenKind
    public let token: M4ImportRollbackTokenBody

    public init(kind: M4ImportLocalBookRollbackTokenKind = .localBook, token: M4ImportRollbackTokenBody) {
        self.kind = kind
        self.token = token
    }
}

/// Wire values of M4ImportLocalBookRollbackTokenKind.
public enum M4ImportLocalBookRollbackTokenKind: String, Codable, Sendable, CaseIterable {
    case localBook = "localBook"
}

public struct M4ImportRollbackTokenBody: Codable, Sendable {
    public let transactionId: String
    public let journal: ReaderM1JSONValue

    public init(transactionId: String, journal: ReaderM1JSONValue) {
        self.transactionId = transactionId
        self.journal = journal
    }
}

public struct M4LocalBookOriginalExpectationData: Codable, Sendable {
    public let schemaVersion: Int64
    public let original: M4LocalBookOriginalData
    public let basis: String

    public init(schemaVersion: Int64, original: M4LocalBookOriginalData, basis: String) {
        self.schemaVersion = schemaVersion
        self.original = original
        self.basis = basis
    }
}

public struct M4LocalBookOriginalData: Codable, Sendable {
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

public struct M4LibraryResourceRestorePersistParams: Codable, Sendable {
    public let binding: M4LibraryResourceRestoreBinding
    public let parsed: M4ImportLocalBookParseData

    public init(binding: M4LibraryResourceRestoreBinding, parsed: M4ImportLocalBookParseData) {
        self.binding = binding
        self.parsed = parsed
    }
}

public struct M4ImportLocalBookParseData: Codable, Sendable {
    public let kind: M4ImportLocalBookParseDataKind
    public let preview: M4ImportLocalBookPreview

    public init(kind: M4ImportLocalBookParseDataKind = .localBook, preview: M4ImportLocalBookPreview) {
        self.kind = kind
        self.preview = preview
    }
}

/// Wire values of M4ImportLocalBookParseDataKind.
public enum M4ImportLocalBookParseDataKind: String, Codable, Sendable, CaseIterable {
    case localBook = "localBook"
}

public struct M4ImportLocalBookPreview: Codable, Sendable {
    public let input: M4LocalBookParseParams
    public let summary: M4LocalBookImportData
    public let contentSha256: String

    public init(input: M4LocalBookParseParams, summary: M4LocalBookImportData, contentSha256: String) {
        self.input = input
        self.summary = summary
        self.contentSha256 = contentSha256
    }
}

public struct M4LocalBookParseParams: Codable, Sendable {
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

public struct M4LocalBookImportData: Codable, Sendable {
    public let integrity: M4LocalBookIntegrity?
    public let book: M4LocalBookImportBook
    public let format: String
    public let encoding: String
    public let byteLen: Int64
    public let charLen: Int64
    public let chapterCount: Int64
    public let toc: [M4BookTocEntryData]

    public init(integrity: M4LocalBookIntegrity? = nil, book: M4LocalBookImportBook, format: String, encoding: String, byteLen: Int64, charLen: Int64, chapterCount: Int64, toc: [M4BookTocEntryData]) {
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

public struct M4LocalBookIntegrity: Codable, Sendable {
    public let schemaVersion: Int64
    public let parserVersion: String
    public let readability: M4LocalBookIntegrityReadability
    public let sourceDocumentCount: Int64
    public let warnings: [String]

    public init(schemaVersion: Int64, parserVersion: String, readability: M4LocalBookIntegrityReadability, sourceDocumentCount: Int64, warnings: [String]) {
        self.schemaVersion = schemaVersion
        self.parserVersion = parserVersion
        self.readability = readability
        self.sourceDocumentCount = sourceDocumentCount
        self.warnings = warnings
    }
}

/// Wire values of M4LocalBookIntegrityReadability.
public enum M4LocalBookIntegrityReadability: String, Codable, Sendable, CaseIterable {
    case complete = "complete"
    case recoverable = "recoverable"
    case metadataOnly = "metadataOnly"
    case unreadable = "unreadable"
    case unverified = "unverified"
}

public struct M4LocalBookImportBook: Codable, Sendable {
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

public struct M4BookTocEntryData: Codable, Sendable {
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

public struct M4RuntimeStorageBackupCreateParams: Codable, Sendable {
    public init() {
    }
}

public struct M4RuntimeStorageBackupCreateData: Codable, Sendable {
    public let backupId: String
    public let sha256: String
    public let format: M4RuntimeStorageBackupCreateDataFormat
    public let schemaUserVersion: M4RuntimeStorageBackupCreateDataSchemaUserVersion
    public let bytes: Int64
    public let liveProof: M4RuntimeStorageLiveDatabaseProof

    public init(backupId: String, sha256: String, format: M4RuntimeStorageBackupCreateDataFormat, schemaUserVersion: M4RuntimeStorageBackupCreateDataSchemaUserVersion, bytes: Int64, liveProof: M4RuntimeStorageLiveDatabaseProof) {
        self.backupId = backupId
        self.sha256 = sha256
        self.format = format
        self.schemaUserVersion = schemaUserVersion
        self.bytes = bytes
        self.liveProof = liveProof
    }
}

/// Wire values of M4RuntimeStorageBackupCreateDataFormat.
public enum M4RuntimeStorageBackupCreateDataFormat: String, Codable, Sendable, CaseIterable {
    case library47 = "library47"
    case library48 = "library48"
    case library49 = "library49"
    case library50 = "library50"
}

public enum M4RuntimeStorageBackupCreateDataSchemaUserVersion: Int64, Codable, Sendable, CaseIterable {
    case v47 = 47
    case v48 = 48
    case v49 = 49
    case v50 = 50
}

public struct M4RuntimeStorageLiveDatabaseProof: Codable, Sendable {
    public let schemaVersion: Int64
    public let databaseIdentity: String
    public let libraryId: String
    public let writerInstanceId: String
    public let writeGeneration: String

    public init(schemaVersion: Int64, databaseIdentity: String, libraryId: String, writerInstanceId: String, writeGeneration: String) {
        self.schemaVersion = schemaVersion
        self.databaseIdentity = databaseIdentity
        self.libraryId = libraryId
        self.writerInstanceId = writerInstanceId
        self.writeGeneration = writeGeneration
    }
}

public struct M4RuntimeStorageBackupRestoreParams: Codable, Sendable {
    public let operationId: String
    public let backupId: String
    public let expectedSha256: String
    public let expectedLiveProof: M4RuntimeStorageLiveDatabaseProof

    public init(operationId: String, backupId: String, expectedSha256: String, expectedLiveProof: M4RuntimeStorageLiveDatabaseProof) {
        self.operationId = operationId
        self.backupId = backupId
        self.expectedSha256 = expectedSha256
        self.expectedLiveProof = expectedLiveProof
    }
}

public struct M4RuntimeStorageBackupRestoreData: Codable, Sendable {
    public let operationId: String
    public let backupId: String
    public let sha256: String
    public let format: M4RuntimeStorageBackupRestoreDataFormat
    public let schemaUserVersion: M4RuntimeStorageBackupRestoreDataSchemaUserVersion
    public let restored: Bool
    public let revokedResourceGrants: Int64
    public let resourceEvidenceRequiringValidation: Int64

    public init(operationId: String, backupId: String, sha256: String, format: M4RuntimeStorageBackupRestoreDataFormat, schemaUserVersion: M4RuntimeStorageBackupRestoreDataSchemaUserVersion, restored: Bool, revokedResourceGrants: Int64, resourceEvidenceRequiringValidation: Int64) {
        self.operationId = operationId
        self.backupId = backupId
        self.sha256 = sha256
        self.format = format
        self.schemaUserVersion = schemaUserVersion
        self.restored = restored
        self.revokedResourceGrants = revokedResourceGrants
        self.resourceEvidenceRequiringValidation = resourceEvidenceRequiringValidation
    }
}

/// Wire values of M4RuntimeStorageBackupRestoreDataFormat.
public enum M4RuntimeStorageBackupRestoreDataFormat: String, Codable, Sendable, CaseIterable {
    case library47 = "library47"
    case library48 = "library48"
    case library49 = "library49"
    case library50 = "library50"
}

public enum M4RuntimeStorageBackupRestoreDataSchemaUserVersion: Int64, Codable, Sendable, CaseIterable {
    case v47 = 47
    case v48 = 48
    case v49 = 49
    case v50 = 50
}

public struct M4RuntimeStorageBackupRestoreStatusParams: Codable, Sendable {
    public let operationId: String
    public let expectedLiveProof: M4RuntimeStorageLiveDatabaseProof?

    public init(operationId: String, expectedLiveProof: M4RuntimeStorageLiveDatabaseProof? = nil) {
        self.operationId = operationId
        self.expectedLiveProof = expectedLiveProof
    }
}

public struct M4RuntimeStorageBackupRestoreStatusData: Codable, Sendable {
    public let operationId: String
    public let status: M4RuntimeStorageBackupRestoreStatusDataStatus
    public let liveProof: M4RuntimeStorageLiveDatabaseProof?
    public let receipt: M4RuntimeStorageBackupRestoreReceipt?

    public init(operationId: String, status: M4RuntimeStorageBackupRestoreStatusDataStatus, liveProof: M4RuntimeStorageLiveDatabaseProof? = nil, receipt: M4RuntimeStorageBackupRestoreReceipt? = nil) {
        self.operationId = operationId
        self.status = status
        self.liveProof = liveProof
        self.receipt = receipt
    }
}

/// Wire values of M4RuntimeStorageBackupRestoreStatusDataStatus.
public enum M4RuntimeStorageBackupRestoreStatusDataStatus: String, Codable, Sendable, CaseIterable {
    case current = "current"
    case historical = "historical"
    case notCommitted = "notCommitted"
    case unknown = "unknown"
}

public struct M4RuntimeStorageBackupRestoreReceipt: Codable, Sendable {
    public let backupId: String
    public let sha256: String
    public let format: M4RuntimeStorageBackupRestoreReceiptFormat
    public let schemaUserVersion: M4RuntimeStorageBackupRestoreReceiptSchemaUserVersion
    public let revokedResourceGrants: Int64
    public let resourceEvidenceRequiringValidation: Int64
    public let committedLibraryId: String
    public let committedWriterInstanceId: String
    public let committedAt: Int64

    public init(backupId: String, sha256: String, format: M4RuntimeStorageBackupRestoreReceiptFormat, schemaUserVersion: M4RuntimeStorageBackupRestoreReceiptSchemaUserVersion, revokedResourceGrants: Int64, resourceEvidenceRequiringValidation: Int64, committedLibraryId: String, committedWriterInstanceId: String, committedAt: Int64) {
        self.backupId = backupId
        self.sha256 = sha256
        self.format = format
        self.schemaUserVersion = schemaUserVersion
        self.revokedResourceGrants = revokedResourceGrants
        self.resourceEvidenceRequiringValidation = resourceEvidenceRequiringValidation
        self.committedLibraryId = committedLibraryId
        self.committedWriterInstanceId = committedWriterInstanceId
        self.committedAt = committedAt
    }
}

/// Wire values of M4RuntimeStorageBackupRestoreReceiptFormat.
public enum M4RuntimeStorageBackupRestoreReceiptFormat: String, Codable, Sendable, CaseIterable {
    case library47 = "library47"
    case library48 = "library48"
    case library49 = "library49"
    case library50 = "library50"
}

public enum M4RuntimeStorageBackupRestoreReceiptSchemaUserVersion: Int64, Codable, Sendable, CaseIterable {
    case v47 = 47
    case v48 = 48
    case v49 = 49
    case v50 = 50
}
