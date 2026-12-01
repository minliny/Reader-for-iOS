import CryptoKit
import Foundation
import ReaderCoreBridge

public enum M4BackupFailure: Error, Sendable, Equatable {
    case invalidEnvelope
    case packageHashMismatch
    case packageTooLarge
    case journalConflict
    case missingPackage
}

public struct LibraryBackupExportReceipt: Sendable, Equatable {
    public let file: URL
    public let packageSha256: String
    public let byteLength: Int64
    public let identityJSON: String
}

public struct LibraryRestoreReceipt: Sendable, Equatable {
    public let operationId: String
    public let packageSha256: String
    public let status: M4LibraryPackageRestoreApplyDataStatus
    public let rollbackBackupId: String?
}

/// Owns the iOS side of the M4 package lifecycle. Core owns package
/// authentication, metadata replacement, and storage backup bytes. This actor
/// owns the immutable package copy and the operation journal that lets a cold
/// launch reconcile a lost terminal without guessing.
public actor M4BackupService {
    private struct ExportEnvelope: Decodable {
        let format: String
        let version: Int64
        let content: String
        let packageSha256: String
        let byteLength: Int64
    }

    private struct JournalEntry: Codable, Sendable, Equatable {
        enum Phase: String, Codable, Sendable {
            case prepared
            case committed
            case rolledBack
        }

        let operationId: String
        let packageSha256: String
        let rollbackBackupId: String
        let rollbackSha256: String
        var phase: Phase
    }

    private let dataDirectory: URL
    private let runtime: CoreRuntimeActor
    private let cacheDirectory: URL
    private let journalURL: URL
    private static let maximumPackageBytes = 28 * 1024 * 1024

    public init(dataDirectory: URL, runtime: CoreRuntimeActor) {
        self.dataDirectory = dataDirectory
        self.runtime = runtime
        self.cacheDirectory = dataDirectory.appendingPathComponent("m4-backups", isDirectory: true)
        self.journalURL = dataDirectory.appendingPathComponent("m4-restore-journal.json")
    }

    public func export(password: String) async throws -> LibraryBackupExportReceipt {
        let directory = dataDirectory
        let envelopeData = try await Task.detached {
            try CoreFileABI.exportLibraryReadOnly(directory, password: password)
        }.value
        guard envelopeData.count <= Self.maximumPackageBytes else { throw M4BackupFailure.packageTooLarge }
        let envelope = try JSONDecoder().decode(ExportEnvelope.self, from: envelopeData)
        guard envelope.format == "reader.library.package", envelope.version == 2,
              envelope.byteLength == envelope.content.utf8.count else {
            throw M4BackupFailure.invalidEnvelope
        }
        let digest = Self.sha256(envelope.content)
        guard digest == envelope.packageSha256 else { throw M4BackupFailure.packageHashMismatch }
        let identity = try await Task.detached {
            try CoreFileABI.libraryBackupIdentity(directory)
        }.value
        let target = try cachePackage(envelope.content, sha256: digest)
        return LibraryBackupExportReceipt(file: target, packageSha256: digest,
                                          byteLength: envelope.byteLength, identityJSON: identity)
    }

    public func inspect(package: URL, password: String,
                        includeLocalOriginals: Bool = true) async throws -> M4LibraryPackageInspectData {
        let content = try readPackage(package)
        return try await runtime.request(ReaderM4.libraryPackageInspect, .init(
            includeLocalOriginals: includeLocalOriginals,
            includeSourceLibraryId: true,
            content: content,
            password: password
        )).value
    }

    public func restore(package: URL, password: String,
                        quarantineRestoredRules: Bool = true) async throws -> LibraryRestoreReceipt {
        let content = try readPackage(package)
        let packageSha256 = Self.sha256(content)
        _ = try cachePackage(content, sha256: packageSha256)
        let operationId = quarantineRestoredRules
            ? "quarantined-v1-\(UUID().uuidString.lowercased())"
            : UUID().uuidString.lowercased()
        let rollback = try await runtime.request(ReaderM4.runtimeStorageBackupCreate,
                                                 M4RuntimeStorageBackupCreateParams()).value
        let entry = JournalEntry(operationId: operationId, packageSha256: packageSha256,
                                 rollbackBackupId: rollback.backupId, rollbackSha256: rollback.sha256,
                                 phase: .prepared)
        try writeJournal(entry)
        return try await apply(content: content, password: password, entry: entry,
                               quarantineRestoredRules: quarantineRestoredRules)
    }

    public func resumePending(password: String) async throws -> LibraryRestoreReceipt? {
        guard let entry = try readJournal(), entry.phase == .prepared else { return nil }
        let package = cacheDirectory.appendingPathComponent(entry.packageSha256 + ".readerbackup")
        let content = try readPackage(package)
        guard Self.sha256(content) == entry.packageSha256 else { throw M4BackupFailure.packageHashMismatch }
        let quarantine = entry.operationId.hasPrefix("quarantined-v1-")
        return try await apply(content: content, password: password, entry: entry,
                               quarantineRestoredRules: quarantine)
    }

    public func pendingJournal() throws -> String? {
        guard let entry = try readJournal(), entry.phase == .prepared else { return nil }
        return entry.operationId
    }

    /// Re-associates one local original after a metadata restore. Core owns the
    /// binding and rollback token. The Host only stages the selected bytes and
    /// bridges the shared import parser's DTO into the M4 resource contract.
    public func restoreResource(binding: M4LibraryResourceRestoreBinding,
                                file: URL) async throws -> M4LibraryResourceRestoreData {
        #if os(iOS)
        let scoped = file.startAccessingSecurityScopedResource()
        defer { if scoped { file.stopAccessingSecurityScopedResource() } }
        #endif
        let digest = try Self.sha256(file: file)
        guard digest == binding.originalSha256 else { throw M4BackupFailure.packageHashMismatch }
        let parsedM1 = try await runtime.request(ReaderM1.importParse, .init(
            input: .init(bookId: binding.bookId, fileName: file.lastPathComponent, filePath: file.path)
        )).value
        let parsed = try bridge(parsedM1, as: M4ImportLocalBookParseData.self)
        let current = try await runtime.request(ReaderM4.libraryResourceRestoreStatus, .init(binding: binding)).value
        if current.status == .finalized { return current }
        let persisted = try await runtime.request(ReaderM4.libraryResourceRestorePersist, .init(
            binding: binding, parsed: parsed
        )).value
        guard let rollback = persisted.rollbackToken else { return persisted }
        let rollbackM1 = try bridge(rollback, as: ImportLocalBookRollbackToken.self)
        _ = try await runtime.request(ReaderM1.importFinalize, .init(rollbackToken: rollbackM1)).value
        return try await runtime.request(ReaderM4.libraryResourceRestoreStatus, .init(binding: binding)).value
    }

    private func apply(content: String, password: String, entry: JournalEntry,
                       quarantineRestoredRules: Bool) async throws -> LibraryRestoreReceipt {
        let status = try await runtime.request(ReaderM4.libraryPackageRestoreStatus, .init(
            operationId: entry.operationId, packageSha256: entry.packageSha256
        )).value
        if status.status == .committedCurrent || status.status == .committedHistorical {
            try markCommitted(entry)
            return LibraryRestoreReceipt(operationId: entry.operationId, packageSha256: entry.packageSha256,
                                         status: status.status == .committedCurrent ? .committedCurrent : .committedHistorical,
                                         rollbackBackupId: entry.rollbackBackupId)
        }
        do {
            let result = try await runtime.request(ReaderM4.libraryPackageRestoreApply, .init(
                operationId: entry.operationId, packageSha256: entry.packageSha256,
                password: password, content: content,
                quarantineRestoredRules: quarantineRestoredRules
            )).value
            try markCommitted(entry)
            return LibraryRestoreReceipt(operationId: result.operationId, packageSha256: result.packageSha256,
                                         status: result.status, rollbackBackupId: entry.rollbackBackupId)
        } catch {
            // A lost terminal may still have committed the package. Reconcile
            // before using the physical rollback point.
            if let committed = try? await runtime.request(ReaderM4.libraryPackageRestoreStatus, .init(
                operationId: entry.operationId, packageSha256: entry.packageSha256
            )).value, committed.status == .committedCurrent || committed.status == .committedHistorical {
                try markCommitted(entry)
                return LibraryRestoreReceipt(operationId: entry.operationId, packageSha256: entry.packageSha256,
                                             status: committed.status == .committedCurrent ? .committedCurrent : .committedHistorical,
                                             rollbackBackupId: entry.rollbackBackupId)
            }
            _ = try? await runtime.request(ReaderM4.runtimeStorageBackupRestore, .init(
                backupId: entry.rollbackBackupId, expectedSha256: entry.rollbackSha256
            ))
            try markRolledBack(entry)
            throw error
        }
    }

    private func readPackage(_ url: URL) throws -> String {
        #if os(iOS)
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        #endif
        let data = try Data(contentsOf: url, options: [.mappedIfSafe])
        guard data.count <= Self.maximumPackageBytes else { throw M4BackupFailure.packageTooLarge }
        guard let content = String(data: data, encoding: .utf8), !content.isEmpty else {
            throw M4BackupFailure.invalidEnvelope
        }
        return content
    }

    private func cachePackage(_ content: String, sha256: String) throws -> URL {
        try FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        let target = cacheDirectory.appendingPathComponent(sha256 + ".readerbackup")
        try Data(content.utf8).write(to: target, options: [.atomic, .completeFileProtection])
        return target
    }

    private func readJournal() throws -> JournalEntry? {
        guard FileManager.default.fileExists(atPath: journalURL.path) else { return nil }
        return try JSONDecoder().decode(JournalEntry.self, from: Data(contentsOf: journalURL))
    }

    private func writeJournal(_ entry: JournalEntry) throws {
        if let existing = try readJournal(), existing.phase == .prepared,
           existing.operationId != entry.operationId {
            throw M4BackupFailure.journalConflict
        }
        let data = try JSONEncoder().encode(entry)
        try data.write(to: journalURL, options: [.atomic, .completeFileProtection])
    }

    private func markCommitted(_ entry: JournalEntry) throws {
        var updated = entry
        updated.phase = .committed
        try writeJournal(updated)
    }

    private func markRolledBack(_ entry: JournalEntry) throws {
        var updated = entry
        updated.phase = .rolledBack
        try writeJournal(updated)
    }

    private static func sha256(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private static func sha256(file: URL) throws -> String {
        let input = try FileHandle(forReadingFrom: file)
        defer { try? input.close() }
        var digest = SHA256()
        while let chunk = try input.read(upToCount: 128 * 1024), !chunk.isEmpty {
            digest.update(data: chunk)
        }
        return digest.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private func bridge<Input: Encodable, Output: Decodable>(_ value: Input, as: Output.Type) throws -> Output {
        try JSONDecoder().decode(Output.self, from: JSONEncoder().encode(value))
    }
}
