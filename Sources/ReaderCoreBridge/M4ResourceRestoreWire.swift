import CryptoKit
import Foundation

/// Exact `import.parse` local-book input for an M4 resource restore.
///
/// Core accepts two fields that the generated Swift DTO does not yet declare:
/// `resourceRestoreBinding` and `originalExpectation`. Keeping this adapter in
/// a hand-authored file preserves the generated binding bytes while retaining
/// those fields through parse and persist.
public struct M4ResourceParseInput: Codable, Sendable {
    public let bookId: String
    public let originalExpectation: M4LocalBookOriginalExpectationData?
    public let resourceRestoreBinding: M4LibraryResourceRestoreBinding?
    public let title: String?
    public let author: String?
    public let fileName: String?
    public let filePath: String?
    public let text: String?
    public let bytesBase64: String?
    public let format: String?

    public init(bookId: String, originalExpectation: M4LocalBookOriginalExpectationData? = nil,
                resourceRestoreBinding: M4LibraryResourceRestoreBinding? = nil,
                title: String? = nil, author: String? = nil, fileName: String? = nil,
                filePath: String? = nil, text: String? = nil, bytesBase64: String? = nil,
                format: String? = nil) {
        self.bookId = bookId
        self.originalExpectation = originalExpectation
        self.resourceRestoreBinding = resourceRestoreBinding
        self.title = title
        self.author = author
        self.fileName = fileName
        self.filePath = filePath
        self.text = text
        self.bytesBase64 = bytesBase64
        self.format = format
    }
}

public struct M4ResourceParseParams: Codable, Sendable {
    public let kind: ImportLocalBookParseParamsKind
    public let input: M4ResourceParseInput

    public init(kind: ImportLocalBookParseParamsKind = .localBook, input: M4ResourceParseInput) {
        self.kind = kind
        self.input = input
    }
}

public struct M4ResourceParsePreview: Codable, Sendable {
    public let input: M4ResourceParseInput
    public let summary: M4LocalBookImportData
    public let contentSha256: String

    public init(input: M4ResourceParseInput, summary: M4LocalBookImportData,
                contentSha256: String) {
        self.input = input
        self.summary = summary
        self.contentSha256 = contentSha256
    }
}

public struct M4ResourceParseData: Codable, Sendable {
    public let kind: ImportLocalBookParseDataKind
    public let preview: M4ResourceParsePreview

    public init(kind: ImportLocalBookParseDataKind = .localBook,
                preview: M4ResourceParsePreview) {
        self.kind = kind
        self.preview = preview
    }
}

public struct M4ResourcePersistParams: Codable, Sendable {
    public let binding: M4LibraryResourceRestoreBinding
    public let parsed: M4ResourceParseData

    public init(binding: M4LibraryResourceRestoreBinding, parsed: M4ResourceParseData) {
        self.binding = binding
        self.parsed = parsed
    }
}

public enum M4ResourceRestoreWire {
    public static let parse = ReaderRPC<M4ResourceParseParams, M4ResourceParseData>(
        method: .importParse
    )
    public static let persistResource = ReaderRPC<
        M4ResourcePersistParams, M4LibraryResourceRestoreData
    >(method: .libraryResourceRestorePersist)

    /// Core derives the child identity from compact JSON over this exact tuple.
    /// Foundation escapes `/` while serde_json does not, so normalize that one
    /// difference before hashing.
    public static func childOperationId(parentOperationId: String, bookId: String,
                                        originalSha256: String) throws -> String {
        let encoded = try JSONEncoder().encode([
            parentOperationId, "local", bookId, originalSha256,
        ])
        let json = String(decoding: encoded, as: UTF8.self)
            .replacingOccurrences(of: "\\/", with: "/")
        let digest = SHA256.hash(data: Data(json.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
        return "resource-" + digest
    }

    public static func binding(parentOperationId: String, packageSha256: String,
                               bundleSha256: String, bookId: String,
                               original: M4LocalBookOriginalData,
                               targetBasis: String? = nil) throws
        -> M4LibraryResourceRestoreBinding {
        M4LibraryResourceRestoreBinding(
            schemaVersion: 1,
            parentOperationId: parentOperationId,
            packageSha256: packageSha256,
            bundleSha256: bundleSha256,
            childOperationId: try childOperationId(
                parentOperationId: parentOperationId,
                bookId: bookId,
                originalSha256: original.sha256
            ),
            bookId: bookId,
            originalSha256: original.sha256,
            originalBytes: original.byteLength,
            sourceFormat: original.sourceFormat,
            targetBasis: targetBasis
        )
    }

    public static func withTargetBasis(
        _ binding: M4LibraryResourceRestoreBinding, basis: String
    ) -> M4LibraryResourceRestoreBinding {
        M4LibraryResourceRestoreBinding(
            schemaVersion: binding.schemaVersion,
            parentOperationId: binding.parentOperationId,
            packageSha256: binding.packageSha256,
            bundleSha256: binding.bundleSha256,
            childOperationId: binding.childOperationId,
            bookId: binding.bookId,
            originalSha256: binding.originalSha256,
            originalBytes: binding.originalBytes,
            sourceFormat: binding.sourceFormat,
            targetBasis: basis
        )
    }

    public static func matches(
        _ actual: M4LibraryResourceRestoreBinding,
        _ expected: M4LibraryResourceRestoreBinding, targetBasis: Bool = true
    ) -> Bool {
        actual.schemaVersion == expected.schemaVersion
            && actual.parentOperationId == expected.parentOperationId
            && actual.packageSha256 == expected.packageSha256
            && actual.bundleSha256 == expected.bundleSha256
            && actual.childOperationId == expected.childOperationId
            && actual.bookId == expected.bookId
            && actual.originalSha256 == expected.originalSha256
            && actual.originalBytes == expected.originalBytes
            && actual.sourceFormat == expected.sourceFormat
            && (!targetBasis || actual.targetBasis == expected.targetBasis)
    }
}

public extension CoreRuntimeActor {
    func parseM4Resource(_ input: M4ResourceParseInput) async throws -> M4ResourceParseData {
        try await request(M4ResourceRestoreWire.parse, M4ResourceParseParams(input: input)).value
    }

    func persistM4Resource(_ binding: M4LibraryResourceRestoreBinding,
                           parsed: M4ResourceParseData) async throws
        -> M4LibraryResourceRestoreData {
        try await request(
            M4ResourceRestoreWire.persistResource,
            M4ResourcePersistParams(binding: binding, parsed: parsed)
        ).value
    }
}
