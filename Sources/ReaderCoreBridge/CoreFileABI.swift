import Foundation
import ReaderCore

public struct LibraryProbe: Decodable, Sendable {
    public struct Observation: Decodable, Sendable {
        public struct Layout: Decodable, Sendable {
            public let layoutId: String
            public let databaseIdentity: String?
        }

        public let freshStorage: Bool
        public let layout: Layout?
    }

    public let observation: Observation
}

public enum CoreFileABI {
    private static let maximumStorageProbeDirectoryBytes = 4_096
    private static let maximumLibraryExportPasswordBytes = 1_024
    private static let maximumLibraryExportBytes = 28 * 1024 * 1024
    private static let maximumLibraryBackupIdentityBytes = 64 * 1024

    public static func encodeText(_ text: String, charset: String, maximumBytes: Int) throws -> Data {
        let input = Array(text.utf8)
        let label = Array(charset.utf8)
        var out = rc_owned_bytes_t()
        try CoreTransport.check(rc_text_encode(input, input.count, label, label.count, maximumBytes, &out),
                                "rc_text_encode")
        defer { rc_owned_bytes_free(&out) }
        guard out.length > 0 else { return Data() }
        guard let bytes = out.data else { throw CoreBridgeFailure.invalidEvent }
        return Data(bytes: bytes, count: out.length)
    }

    public static func probe(_ directory: URL) throws -> LibraryProbe {
        let path = Array(directory.path.utf8)
        var out = rc_owned_bytes_t()
        try CoreTransport.check(rc_storage_probe_v1(path, path.count, &out), "rc_storage_probe_v1")
        defer { rc_owned_bytes_free(&out) }
        guard let data = out.data else { throw CoreBridgeFailure.invalidEvent }
        return try JSONDecoder().decode(LibraryProbe.self, from: Data(bytes: data, count: out.length))
    }

    /// Read-only encrypted metadata export. Core returns a JSON envelope with
    /// the authenticated package content and its SHA-256 fingerprint.
    public static func exportLibraryReadOnly(_ directory: URL, password: String) throws -> Data {
        guard directory.path.hasPrefix("/"), !directory.path.contains("\0"),
              directory.path.utf8.count <= maximumStorageProbeDirectoryBytes,
              !password.isEmpty, !password.contains("\0"),
              password.utf8.count <= maximumLibraryExportPasswordBytes else {
            throw CoreBridgeFailure.native(operation: "rc_library_export_read_only_v1", status: 2,
                                           diagnostic: "directory/password is invalid")
        }
        let directoryBytes = Array(directory.path.utf8)
        let passwordBytes = Array(password.utf8)
        var output = rc_owned_bytes_t()
        let status = directoryBytes.withUnsafeBufferPointer { directoryPointer in
            passwordBytes.withUnsafeBufferPointer { passwordPointer in
                rc_library_export_read_only_v1(
                    directoryPointer.baseAddress, directoryPointer.count,
                    passwordPointer.baseAddress, passwordPointer.count,
                    &output
                )
            }
        }
        try CoreTransport.check(status, "rc_library_export_read_only_v1")
        defer { rc_owned_bytes_free(&output) }
        guard let bytes = output.data else { throw CoreBridgeFailure.invalidEvent }
        return Data(bytes: bytes, count: output.length)
    }

    /// Read-only public library identity and writer-generation fingerprint.
    public static func libraryBackupIdentity(_ directory: URL) throws -> String {
        try readDirectoryJSON(directory, operation: "rc_library_backup_identity_v1") { pointer, count, output in
            rc_library_backup_identity_v1(pointer, count, &output)
        }
    }

    /// Read-only live database identity and logical write-generation proof.
    public static func libraryLiveDatabaseProof(_ directory: URL) throws -> String {
        try readDirectoryJSON(directory, operation: "rc_library_live_database_proof_v1") { pointer, count, output in
            rc_library_live_database_proof_v1(pointer, count, &output)
        }
    }

    private static func readDirectoryJSON(
        _ directory: URL,
        operation: String,
        call: (UnsafePointer<UInt8>?, Int, inout rc_owned_bytes_t) -> Int32
    ) throws -> String {
        guard directory.path.hasPrefix("/"), !directory.path.contains("\0"),
              directory.path.utf8.count <= maximumStorageProbeDirectoryBytes else {
            throw CoreBridgeFailure.native(operation: operation, status: 2,
                                           diagnostic: "directory is invalid")
        }
        let directoryBytes = Array(directory.path.utf8)
        var output = rc_owned_bytes_t()
        let status = directoryBytes.withUnsafeBufferPointer { pointer in
            call(pointer.baseAddress, pointer.count, &output)
        }
        try CoreTransport.check(status, operation)
        defer { rc_owned_bytes_free(&output) }
        guard output.length <= maximumLibraryBackupIdentityBytes else {
            throw CoreBridgeFailure.native(
                operation: operation,
                status: 2,
                diagnostic: "\(operation) exceeded its 64 KiB contract"
            )
        }
        guard let bytes = output.data else { throw CoreBridgeFailure.invalidEvent }
        return String(decoding: UnsafeBufferPointer(start: bytes, count: output.length), as: UTF8.self)
    }

    public static func epubEntry(_ archive: URL, path: String, maxBytes: Int) throws -> Data {
        let archiveBytes = Array(archive.path.utf8)
        let entryBytes = Array(path.utf8)
        var out = rc_owned_bytes_t()
        try CoreTransport.check(
            rc_epub_read_entry(archiveBytes, archiveBytes.count, entryBytes, entryBytes.count, maxBytes, &out),
            "rc_epub_read_entry"
        )
        defer { rc_owned_bytes_free(&out) }
        guard let data = out.data else { throw CoreBridgeFailure.invalidEvent }
        return Data(bytes: data, count: out.length)
    }
}
