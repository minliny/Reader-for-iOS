import CryptoKit
import Foundation
import ReaderCoreBridge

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

    /// Protocol wire representation for Core backup restore and status RPCs.
    public var runtimeProof: M4RuntimeStorageLiveDatabaseProof {
        M4RuntimeStorageLiveDatabaseProof(
            schemaVersion: 1,
            databaseIdentity: databaseIdentity,
            libraryId: libraryId,
            writerInstanceId: writerInstanceId,
            writeGeneration: writeGeneration
        )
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
    private struct LiveDatabaseProofPayload: Decodable {
        let schemaVersion: Int
        let databaseIdentity: String?
        let libraryId: String?
        let writerInstanceId: String?
        let writeGeneration: String?
    }

    public static func observe(dataDirectory: URL) throws -> M4LiveDatabaseProof {
        let proofJSON = try CoreFileABI.libraryLiveDatabaseProof(dataDirectory)
        let payload = try JSONDecoder().decode(
            LiveDatabaseProofPayload.self, from: Data(proofJSON.utf8)
        )
        return try validateFields(
            schemaVersion: payload.schemaVersion,
            databaseIdentity: payload.databaseIdentity,
            libraryId: payload.libraryId,
            writerInstanceId: payload.writerInstanceId,
            writeGeneration: payload.writeGeneration
        )
    }

    /// Validates a protocol live-database proof returned by Core RPCs.
    public static func validate(
        _ proof: M4RuntimeStorageLiveDatabaseProof
    ) throws -> M4LiveDatabaseProof {
        try validateFields(
            schemaVersion: Int(proof.schemaVersion),
            databaseIdentity: proof.databaseIdentity,
            libraryId: proof.libraryId,
            writerInstanceId: proof.writerInstanceId,
            writeGeneration: proof.writeGeneration
        )
    }

    private static func validateFields(
        schemaVersion: Int,
        databaseIdentity: String?,
        libraryId: String?,
        writerInstanceId: String?,
        writeGeneration: String?
    ) throws -> M4LiveDatabaseProof {
        guard schemaVersion == 1,
              let databaseIdentity,
              isHex(databaseIdentity, count: 64),
              let libraryId,
              isHex(libraryId, count: 32),
              let writerInstanceId,
              isHex(writerInstanceId, count: 64),
              let writeGeneration,
              isValidWriteGeneration(writeGeneration) else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        return M4LiveDatabaseProof(
            databaseIdentity: databaseIdentity,
            libraryId: libraryId,
            writerInstanceId: writerInstanceId,
            writeGeneration: writeGeneration
        )
    }

    private static func isValidWriteGeneration(_ value: String) -> Bool {
        let parts = value.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else { return false }
        let generation = parts[0]
        guard (1...20).contains(generation.count),
              generation.utf8.allSatisfy({ (48...57).contains($0) }) else {
            return false
        }
        return isHex(String(parts[1]), count: 64)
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
