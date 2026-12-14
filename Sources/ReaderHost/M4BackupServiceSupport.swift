import CryptoKit
import Foundation
import ReaderCoreBridge

extension M4BackupService {
    private static let maximumOriginalBytes: Int64 = 64 * 1024 * 1024
    private static let maximumJournalBytes = 8 * 1024 * 1024

    func restoreResource(
        at index: Int, journal initial: M4RestoreJournal
    ) async throws -> M4RestoreJournal {
        var journal = initial
        var resource = journal.resources[index]
        guard let original = resource.original else {
            resource.phase = .unavailable
            resource.unavailableReason = .missingDescriptor
            journal.resources[index] = resource
            try writeJournal(journal)
            return journal
        }
        let base = try M4ResourceRestoreWire.binding(
            parentOperationId: journal.operationId,
            packageSha256: journal.packageSha256,
            bundleSha256: journal.bundleSha256,
            bookId: resource.bookId,
            original: original
        )
        var status = try await resourceStatus(base, bookId: resource.bookId)

        if resource.phase == .pending, status.status == .missing {
            guard let expectation = status.originalExpectation else {
                resource.phase = .unavailable
                resource.unavailableReason = .unavailableTarget
                journal.resources[index] = resource
                try writeJournal(journal)
                return journal
            }
            try validateExpectation(
                expectation, for: original, bookId: resource.bookId
            )
            let staged = try verifiedStagedOriginal(
                original, bookId: resource.bookId
            )
            let binding = M4ResourceRestoreWire.withTargetBasis(
                base, basis: expectation.basis
            )
            let parsed = try await runtime.parseM4Resource(.init(
                bookId: resource.bookId,
                originalExpectation: expectation,
                resourceRestoreBinding: binding,
                fileName: Self.originalFileName(original),
                filePath: staged.path
            ))
            try validateParsed(
                parsed, binding: binding, expectation: expectation,
                original: original, bookId: resource.bookId
            )
            let persisted = try await runtime.persistM4Resource(
                binding, parsed: parsed
            )
            try validateResourceReceipt(
                persisted, binding: binding, bookId: resource.bookId
            )
            resource.phase = .persisted
            journal.resources[index] = resource
            try writeJournal(journal)
            status = try await resourceStatus(base, bookId: resource.bookId)
        }

        switch status.status {
        case .finalized:
            _ = try publishRetainedOriginal(original, bookId: resource.bookId)
            resource.phase = .finalized
            resource.unavailableReason = nil
            journal.resources[index] = resource
            try writeJournal(journal)
            cleanupStagedOriginalIfUnused(sha256: original.sha256, in: journal)
            return journal
        case .rolledBack:
            resource.phase = .rolledBack
            journal.resources[index] = resource
            try writeJournal(journal)
            throw M4BackupFailure.resourceRolledBack(bookId: resource.bookId)
        case .missing:
            throw M4BackupFailure.resourceChecksumMismatch(bookId: resource.bookId)
        case .persisted:
            break
        }

        guard let rollback = status.rollbackToken else {
            throw M4BackupFailure.resourceFinalizeUnconfirmed(bookId: resource.bookId)
        }
        _ = try publishRetainedOriginal(original, bookId: resource.bookId)
        let token = try bridge(rollback, as: ImportLocalBookRollbackToken.self)
        let finalized = try await runtime.request(
            ReaderM1.importFinalize, .init(rollbackToken: token)
        ).value
        guard finalized.data.bookId == resource.bookId,
              finalized.data.finalized else {
            throw M4BackupFailure.resourceFinalizeUnconfirmed(bookId: resource.bookId)
        }
        status = try await resourceStatus(base, bookId: resource.bookId)
        guard status.status == .finalized else {
            throw M4BackupFailure.resourceFinalizeUnconfirmed(bookId: resource.bookId)
        }
        resource.phase = .finalized
        resource.unavailableReason = nil
        journal.resources[index] = resource
        try writeJournal(journal)
        cleanupStagedOriginalIfUnused(sha256: original.sha256, in: journal)
        return journal
    }

    private func resourceStatus(
        _ binding: M4LibraryResourceRestoreBinding, bookId: String
    ) async throws -> M4LibraryResourceRestoreData {
        let data = try await runtime.request(
            ReaderM4.libraryResourceRestoreStatus, .init(binding: binding)
        ).value
        guard data.parentStatus == "current" else {
            throw M4BackupFailure.parentHistorical
        }
        guard M4ResourceRestoreWire.matches(
            data.binding, binding, targetBasis: false
        ) else {
            throw M4BackupFailure.resourceBindingChanged(bookId: bookId)
        }
        return data
    }

    private func validateResourceReceipt(
        _ data: M4LibraryResourceRestoreData,
        binding: M4LibraryResourceRestoreBinding, bookId: String
    ) throws {
        guard data.parentStatus == "current",
              M4ResourceRestoreWire.matches(
                data.binding, binding, targetBasis: true
              ),
              data.status == .persisted || data.status == .finalized else {
            throw M4BackupFailure.resourceBindingChanged(bookId: bookId)
        }
    }

    private func validateParsed(
        _ parsed: M4ResourceParseData,
        binding: M4LibraryResourceRestoreBinding,
        expectation: M4LocalBookOriginalExpectationData,
        original: M4LocalBookOriginalData, bookId: String
    ) throws {
        guard parsed.kind == .localBook,
              parsed.preview.input.bookId == bookId,
              Self.isSHA256(parsed.preview.contentSha256),
              parsed.preview.summary.byteLen == original.byteLength,
              let actualBinding = parsed.preview.input.resourceRestoreBinding,
              M4ResourceRestoreWire.matches(
                actualBinding, binding, targetBasis: true
              ),
              let actualExpectation = parsed.preview.input.originalExpectation,
              Self.sameExpectation(actualExpectation, expectation) else {
            throw M4BackupFailure.resourceChecksumMismatch(bookId: bookId)
        }
    }

    private func validateExpectation(
        _ expectation: M4LocalBookOriginalExpectationData,
        for original: M4LocalBookOriginalData, bookId: String
    ) throws {
        let actual = expectation.original
        guard expectation.schemaVersion == 1, Self.isSHA256(expectation.basis),
              actual.schemaVersion == original.schemaVersion,
              actual.provenance == original.provenance,
              actual.bookId == bookId,
              actual.sha256 == original.sha256,
              actual.byteLength == original.byteLength,
              actual.sourceFormat == original.sourceFormat,
              actual.fileName == original.fileName else {
            throw M4BackupFailure.resourceChecksumMismatch(bookId: bookId)
        }
    }

    func validateOriginal(
        _ original: M4LocalBookOriginalData, bookId: String
    ) throws {
        let formats = ["txt", "html", "epub", "pdf", "mobi", "azw", "umd"]
        guard !bookId.isEmpty, bookId.utf8.count <= 8_192,
              !bookId.unicodeScalars.contains(where: {
                CharacterSet.controlCharacters.contains($0)
              }),
              original.schemaVersion == 1,
              original.provenance == "rawBytes",
              original.bookId == bookId,
              Self.isSHA256(original.sha256),
              original.byteLength > 0,
              original.byteLength <= Self.maximumOriginalBytes,
              formats.contains(original.sourceFormat),
              original.fileName.map({
                !$0.isEmpty && $0.utf8.count <= 1_024 && !$0.contains("/")
                    && !$0.unicodeScalars.contains(where: {
                        CharacterSet.controlCharacters.contains($0)
                    })
              }) ?? true else {
            throw M4BackupFailure.originalFormatUnsupported(bookId: bookId)
        }
    }

    func stageOriginal(
        _ file: URL, original: M4LocalBookOriginalData
    ) async throws {
        let bytes = try readOriginal(file, original: original)
        try FileManager.default.createDirectory(
            at: originalCacheDirectory, withIntermediateDirectories: true
        )
        let target = originalCacheDirectory.appendingPathComponent(
            original.sha256 + ".source"
        )
        if let existing = try? Data(contentsOf: target),
           existing.count == Int(original.byteLength),
           Self.sha256(existing) == original.sha256 {
            return
        }
        try bytes.write(
            to: target, options: [.atomic, .completeFileProtection]
        )
    }

    @discardableResult
    func publishRetainedOriginal(
        _ original: M4LocalBookOriginalData, bookId: String
    ) throws -> URL {
        let target = retainedOriginalsDirectory.appendingPathComponent(
            original.sha256 + ".source"
        )
        if M4RetainedOriginalStore.isVerifiedOriginal(
            at: target,
            in: retainedOriginalsDirectory,
            expectedSha256: original.sha256,
            expectedByteLength: original.byteLength
        ) {
            return target
        }
        let staged = try verifiedStagedOriginal(original, bookId: bookId)
        do {
            return try M4RetainedOriginalStore.retainVerifiedOriginal(
                from: staged,
                into: retainedOriginalsDirectory,
                expectedSha256: original.sha256,
                expectedByteLength: original.byteLength
            ).path
        } catch {
            throw M4BackupFailure.originalPublicationFailed(bookId: bookId)
        }
    }

    private func cleanupStagedOriginalIfUnused(
        sha256: String, in journal: M4RestoreJournal
    ) {
        let stillReferenced = journal.resources.contains {
            ($0.phase == .pending || $0.phase == .persisted)
                && $0.original?.sha256 == sha256
        }
        guard !stillReferenced else { return }
        let staged = originalCacheDirectory.appendingPathComponent(sha256 + ".source")
        try? FileManager.default.removeItem(at: staged)
    }

    func cleanupStagedOriginals(in journal: M4RestoreJournal) {
        let hashes = Set(journal.resources.compactMap { $0.original?.sha256 })
        for sha256 in hashes {
            let staged = originalCacheDirectory.appendingPathComponent(sha256 + ".source")
            try? FileManager.default.removeItem(at: staged)
        }
    }

    private func verifiedStagedOriginal(
        _ original: M4LocalBookOriginalData, bookId: String
    ) throws -> URL {
        let path = originalCacheDirectory.appendingPathComponent(
            original.sha256 + ".source"
        )
        guard FileManager.default.fileExists(atPath: path.path) else {
            throw M4BackupFailure.originalStagingMissing(bookId: bookId)
        }
        let bytes = try Data(contentsOf: path, options: [.mappedIfSafe])
        guard bytes.count == Int(original.byteLength),
              Self.sha256(bytes) == original.sha256 else {
            throw M4BackupFailure.originalHashMismatch(bookId: bookId)
        }
        return path
    }

    private func readOriginal(
        _ file: URL, original: M4LocalBookOriginalData
    ) throws -> Data {
        #if os(iOS)
        let scoped = file.startAccessingSecurityScopedResource()
        defer { if scoped { file.stopAccessingSecurityScopedResource() } }
        #endif
        let values = try file.resourceValues(
            forKeys: [.isRegularFileKey, .fileSizeKey]
        )
        guard values.isRegularFile == true,
              Int64(values.fileSize ?? -1) == original.byteLength else {
            throw M4BackupFailure.originalLengthMismatch(bookId: original.bookId)
        }
        let bytes = try Data(contentsOf: file, options: [.mappedIfSafe])
        guard bytes.count == Int(original.byteLength) else {
            throw M4BackupFailure.originalLengthMismatch(bookId: original.bookId)
        }
        guard Self.sha256(bytes) == original.sha256 else {
            throw M4BackupFailure.originalHashMismatch(bookId: original.bookId)
        }
        return bytes
    }

    func writeJournal(_ journal: M4RestoreJournal) throws {
        try FileManager.default.createDirectory(
            at: dataDirectory, withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(journal)
        guard data.count <= Self.maximumJournalBytes else {
            throw M4BackupFailure.invalidEnvelope
        }
        try data.write(
            to: journalURL, options: [.atomic, .completeFileProtection]
        )
    }

    func readJournal() throws -> M4RestoreJournal? {
        guard FileManager.default.fileExists(atPath: journalURL.path) else {
            return nil
        }
        let data = try Data(contentsOf: journalURL, options: [.mappedIfSafe])
        guard data.count <= Self.maximumJournalBytes else {
            throw M4BackupFailure.invalidEnvelope
        }
        let journal = try JSONDecoder().decode(
            M4RestoreJournal.self, from: data
        )
        guard journal.schemaVersion == M4RestoreJournal.currentSchemaVersion,
              journal.resources.count <= M4RestoreJournal.maximumOriginals else {
            throw M4BackupFailure.invalidEnvelope
        }
        return journal
    }

    static func receiptStatus(
        _ resource: M4RestoreResourceJournal
    ) -> LibraryRestoreResourceStatus {
        switch resource.phase {
        case .finalized:
            return .finalized
        case .rolledBack:
            return .rolledBack
        case .unavailable:
            switch resource.unavailableReason {
            case .missingDescriptor:
                return .missingDescriptor
            case .unincluded:
                return .unincluded
            case .unavailableTarget, .none:
                return .unavailableTarget
            }
        case .pending, .persisted:
            return .unavailableTarget
        }
    }

    static func originalFileName(
        _ original: M4LocalBookOriginalData
    ) -> String {
        if let name = original.fileName, !name.isEmpty {
            return name
        }
        return "original." + original.sourceFormat
    }

    static func sameExpectation(
        _ lhs: M4LocalBookOriginalExpectationData,
        _ rhs: M4LocalBookOriginalExpectationData
    ) -> Bool {
        lhs.schemaVersion == rhs.schemaVersion && lhs.basis == rhs.basis
            && lhs.original.schemaVersion == rhs.original.schemaVersion
            && lhs.original.provenance == rhs.original.provenance
            && lhs.original.bookId == rhs.original.bookId
            && lhs.original.sha256 == rhs.original.sha256
            && lhs.original.byteLength == rhs.original.byteLength
            && lhs.original.sourceFormat == rhs.original.sourceFormat
            && lhs.original.fileName == rhs.original.fileName
    }

    static func describe(_ error: Error) -> String {
        if let localized = error as? LocalizedError,
           let description = localized.errorDescription {
            return description
        }
        if let failure = error as? CoreRequestFailure {
            var parts = [failure.m2Value.code.rawValue]
            if let category = failure.m2Value.details?.category {
                parts.append(category)
            }
            if let storageReason = failure.storageReason {
                parts.append(storageReason)
            }
            parts.append(failure.m2Value.message)
            if let reason = failure.m2Value.details?.reason,
               !parts.contains(reason) {
                parts.append(reason)
            }
            return parts.joined(separator: " / ")
        }
        return String(reflecting: error)
    }

    static func isSHA256(_ value: String) -> Bool {
        value.utf8.count == 64 && value.utf8.allSatisfy {
            (48...57).contains($0) || (97...102).contains($0)
        }
    }

    static func isBackupId(_ value: String) -> Bool {
        value.utf8.count == 32 && value.utf8.allSatisfy {
            (48...57).contains($0) || (97...102).contains($0)
        }
    }

    static func sha256(_ content: String) -> String {
        sha256(Data(content.utf8))
    }

    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    func bridge<Input: Encodable, Output: Decodable>(
        _ value: Input, as: Output.Type
    ) throws -> Output {
        try JSONDecoder().decode(Output.self, from: JSONEncoder().encode(value))
    }
}
