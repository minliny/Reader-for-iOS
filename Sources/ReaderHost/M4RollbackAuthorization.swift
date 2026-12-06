import CryptoKit
import Foundation
import ReaderCoreBridge
import SQLite3

public struct M4LiveDatabaseProof: Codable, Sendable, Equatable {
    public let databaseIdentity: String
    public let libraryId: String
    public let writerInstanceId: String
    public let writeGeneration: String

    public init(
        databaseIdentity: String,
        libraryId: String,
        writerInstanceId: String,
        writeGeneration: String
    ) {
        self.databaseIdentity = databaseIdentity
        self.libraryId = libraryId
        self.writerInstanceId = writerInstanceId
        self.writeGeneration = writeGeneration
    }
}

public struct M4PhysicalRollbackReceipt: Sendable, Equatable {
    public let backupId: String
    public let sha256: String
    public let revokedResourceGrants: Int64
    public let resourceEvidenceRequiringValidation: Int64

    public init(
        backupId: String,
        sha256: String,
        revokedResourceGrants: Int64,
        resourceEvidenceRequiringValidation: Int64
    ) {
        self.backupId = backupId
        self.sha256 = sha256
        self.revokedResourceGrants = revokedResourceGrants
        self.resourceEvidenceRequiringValidation = resourceEvidenceRequiringValidation
    }
}

public enum M4LiveDatabaseObserver {
    private struct BackupIdentityPayload: Decodable {
        let schemaVersion: Int
        let libraryId: String?
        let writerInstanceId: String?
    }

    public static func observe(dataDirectory: URL) throws -> M4LiveDatabaseProof {
        let probe = try CoreFileABI.probe(dataDirectory)
        guard let databaseIdentity = probe.observation.layout?.databaseIdentity,
              isHex(databaseIdentity, count: 64) else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        let identityJSON = try CoreFileABI.libraryBackupIdentity(dataDirectory)
        let identity = try JSONDecoder().decode(
            BackupIdentityPayload.self, from: Data(identityJSON.utf8)
        )
        guard identity.schemaVersion == 1,
              let libraryId = identity.libraryId,
              isHex(libraryId, count: 32),
              let writerInstanceId = identity.writerInstanceId,
              isHex(writerInstanceId, count: 64) else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        let writeGeneration = try readWriteGeneration(dataDirectory: dataDirectory)
        return M4LiveDatabaseProof(
            databaseIdentity: databaseIdentity,
            libraryId: libraryId,
            writerInstanceId: writerInstanceId,
            writeGeneration: writeGeneration
        )
    }

    private static func readWriteGeneration(dataDirectory: URL) throws -> String {
        let dbURL = dataDirectory.appendingPathComponent("reader-core.sqlite3")
        guard FileManager.default.fileExists(atPath: dbURL.path) else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        var handle: OpaquePointer?
        guard sqlite3_open_v2(dbURL.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
              let db = handle else {
            if let handle { sqlite3_close(handle) }
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        defer { sqlite3_close(db) }
        guard sqlite3_busy_timeout(db, 250) == SQLITE_OK else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        try execSQL(db, "PRAGMA query_only = ON;")
        guard try queryInt64(db, "PRAGMA query_only;") == 1 else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        try execSQL(db, "BEGIN DEFERRED;")
        var committed = false
        defer {
            if !committed {
                _ = sqlite3_exec(db, "ROLLBACK;", nil, nil, nil)
            }
        }
        let syncClockEpoch = try queryInt64(
            db, "SELECT COALESCE((SELECT epoch FROM library_sync_clock WHERE id = 1), 0);"
        )
        let auxMetrics = [
            "receipts=\(try queryInt64Pair(db, "SELECT COUNT(*), COALESCE(MAX(rowid), 0) FROM library_metadata_restore_receipts;"))",
            "adoptions=\(try queryInt64(db, "SELECT COUNT(*) FROM library_resource_adoptions;"))",
            "downloads=\(try queryInt64Triple(db, "SELECT COUNT(*), COALESCE(MAX(rowid), 0), COALESCE(MAX(updated_at), 0) FROM chapter_download_queue;"))",
            "cache=\(try queryInt64Triple(db, "SELECT COUNT(*), COALESCE(MAX(rowid), 0), COALESCE(SUM(length(key) + length(payload)), 0) FROM cache;"))",
            "journals=\(try queryInt64Pair(db, "SELECT COUNT(*), COALESCE(MAX(rowid), 0) FROM library_identity_journals;"))",
            "syncLog=\(try queryInt64Pair(db, "SELECT COUNT(*), COALESCE(MAX(rowid), 0) FROM library_sync_log_receipts;"))",
            "switchTx=\(try queryInt64Pair(db, "SELECT COUNT(*), COALESCE(MAX(rowid), 0) FROM source_switch_transactions;"))",
            "docClock=\(try queryInt64(db, "SELECT COALESCE((SELECT generation FROM reader_document_clock WHERE id = 1), 0);"))",
            "cacheTotals=\(try queryInt64Pair(db, "SELECT COALESCE((SELECT entry_count FROM chapter_cache_totals WHERE singleton = 1), 0), COALESCE((SELECT content_bytes FROM chapter_cache_totals WHERE singleton = 1), 0);"))",
        ].joined(separator: ";")
        try execSQL(db, "COMMIT;")
        committed = true
        let auxDigest = SHA256.hash(data: Data(auxMetrics.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
        return "\(syncClockEpoch):\(auxDigest)"
    }

    private static func execSQL(_ db: OpaquePointer, _ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
    }

    private static func queryInt64(_ db: OpaquePointer, _ sql: String) throws -> Int64 {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            if let stmt { sqlite3_finalize(stmt) }
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_step(stmt) == SQLITE_ROW else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        return sqlite3_column_int64(stmt, 0)
    }

    private static func queryInt64Pair(_ db: OpaquePointer, _ sql: String) throws -> String {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            if let stmt { sqlite3_finalize(stmt) }
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_step(stmt) == SQLITE_ROW else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        return "\(sqlite3_column_int64(stmt, 0)):\(sqlite3_column_int64(stmt, 1))"
    }

    private static func queryInt64Triple(_ db: OpaquePointer, _ sql: String) throws -> String {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            if let stmt { sqlite3_finalize(stmt) }
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_step(stmt) == SQLITE_ROW else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        return "\(sqlite3_column_int64(stmt, 0)):\(sqlite3_column_int64(stmt, 1)):\(sqlite3_column_int64(stmt, 2))"
    }

    private static func isHex(_ value: String, count: Int) -> Bool {
        value.utf8.count == count && value.utf8.allSatisfy {
            (48...57).contains($0) || (97...102).contains($0)
        }
    }
}

public enum M4RetainedOriginalStore {
    private static let maximumOriginalBytes: Int64 = 256 * 1024 * 1024

    @discardableResult
    public static func retainVerifiedOriginal(
        from source: URL,
        into originalsDirectory: URL,
        expectedSha256: String,
        expectedByteLength: Int64
    ) throws -> RetainedSource {
        guard isSHA256(expectedSha256), expectedByteLength > 0,
              expectedByteLength <= maximumOriginalBytes else {
            throw FileAndAssetFailure.corruptSource
        }
        try FileManager.default.createDirectory(
            at: originalsDirectory, withIntermediateDirectories: true
        )
        let target = originalsDirectory.appendingPathComponent(expectedSha256 + ".source")
        if isVerifiedOriginal(
            at: target, in: originalsDirectory,
            expectedSha256: expectedSha256, expectedByteLength: expectedByteLength
        ) {
            return RetainedSource(path: target, sha256: expectedSha256)
        }
        let values = try source.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard values.isSymbolicLink != true, values.isRegularFile == true,
              Int64(values.fileSize ?? -1) == expectedByteLength else {
            throw FileAndAssetFailure.corruptSource
        }
        let temporary = originalsDirectory.appendingPathComponent(
            ".\(expectedSha256).\(UUID().uuidString.lowercased()).tmp"
        )
        do {
            let (actualLength, actualSha256) = try copyAndHash(from: source, to: temporary)
            guard actualLength == expectedByteLength, actualSha256 == expectedSha256 else {
                throw FileAndAssetFailure.corruptSource
            }
            if FileManager.default.fileExists(atPath: target.path) {
                _ = try FileManager.default.replaceItemAt(target, withItemAt: temporary)
            } else {
                try FileManager.default.moveItem(at: temporary, to: target)
            }
            try? FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.complete], ofItemAtPath: target.path
            )
            guard isVerifiedOriginal(
                at: target, in: originalsDirectory,
                expectedSha256: expectedSha256, expectedByteLength: expectedByteLength
            ) else {
                throw FileAndAssetFailure.corruptSource
            }
            return RetainedSource(path: target, sha256: expectedSha256)
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            throw error
        }
    }

    public static func isVerifiedOriginal(
        at file: URL,
        in directory: URL,
        expectedSha256: String,
        expectedByteLength: Int64
    ) -> Bool {
        guard isSHA256(expectedSha256), FileManager.default.fileExists(atPath: file.path) else {
            return false
        }
        let resolvedDir = directory.resolvingSymlinksInPath().standardizedFileURL
        let resolvedFile = file.resolvingSymlinksInPath().standardizedFileURL
        guard resolvedFile.deletingLastPathComponent() == resolvedDir,
              let values = try? resolvedFile.resourceValues(forKeys: [
                  .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey,
              ]),
              values.isSymbolicLink != true,
              values.isRegularFile == true,
              Int64(values.fileSize ?? -1) == expectedByteLength,
              let (actualLength, actualSha256) = try? hashFile(resolvedFile) else {
            return false
        }
        return actualLength == expectedByteLength && actualSha256 == expectedSha256
    }

    private static func copyAndHash(from source: URL, to destination: URL) throws -> (Int64, String) {
        let input = try FileHandle(forReadingFrom: source)
        defer { try? input.close() }
        guard FileManager.default.createFile(
            atPath: destination.path, contents: nil,
            attributes: [.posixPermissions: 0o600, .protectionKey: FileProtectionType.complete]
        ) else {
            throw FileAndAssetFailure.unauthorized
        }
        let output = try FileHandle(forWritingTo: destination)
        defer { try? output.close() }
        var total: Int64 = 0
        var hasher = SHA256()
        while let chunk = try input.read(upToCount: 128 * 1024), !chunk.isEmpty {
            total += Int64(chunk.count)
            guard total <= maximumOriginalBytes else {
                throw FileAndAssetFailure.fileTooLarge
            }
            hasher.update(data: chunk)
            try output.write(contentsOf: chunk)
        }
        try output.synchronize()
        let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        return (total, digest)
    }

    private static func hashFile(_ source: URL) throws -> (Int64, String) {
        let input = try FileHandle(forReadingFrom: source)
        defer { try? input.close() }
        var total: Int64 = 0
        var hasher = SHA256()
        while let chunk = try input.read(upToCount: 128 * 1024), !chunk.isEmpty {
            total += Int64(chunk.count)
            guard total <= maximumOriginalBytes else {
                throw FileAndAssetFailure.fileTooLarge
            }
            hasher.update(data: chunk)
        }
        let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        return (total, digest)
    }

    private static func isSHA256(_ value: String) -> Bool {
        value.utf8.count == 64 && value.utf8.allSatisfy {
            (48...57).contains($0) || (97...102).contains($0)
        }
    }
}

extension FileAndAssetHost {
    public func retainVerifiedOriginal(
        from source: URL,
        expectedSha256: String,
        expectedByteLength: Int64
    ) throws -> RetainedSource {
        let originals = try folder("originals")
        return try M4RetainedOriginalStore.retainVerifiedOriginal(
            from: source,
            into: originals,
            expectedSha256: expectedSha256,
            expectedByteLength: expectedByteLength
        )
    }
}
