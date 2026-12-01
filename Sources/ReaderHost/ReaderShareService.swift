import Foundation

public enum ReaderShareKind: String, Sendable {
    case selection
    case bookNews
    case original
}

public enum ReaderShareFailure: Error, Sendable, Equatable {
    case invalidName
    case unsupportedExtension
}

/// Creates a disposable, read-only share copy. Callers pass bytes or an
/// already-authorized source URL. The returned URL is always rooted in the
/// app's share cache, so UIActivityViewController never receives a database
/// path or an original archive path.
public actor ReaderShareService {
    private let directory: URL
    private static let allowedExtensions: Set<String> = ["txt", "epub", "mobi", "html", "md", "json"]

    public init(root: URL) {
        self.directory = root.appendingPathComponent("share-cache", isDirectory: true)
    }

    public func makeTextCopy(_ text: String, kind: ReaderShareKind) throws -> URL {
        let name = "reader-\(kind.rawValue)-\(UUID().uuidString.lowercased()).txt"
        return try write(Data(text.utf8), name: name)
    }

    public func makeFileCopy(from source: URL, kind: ReaderShareKind,
                             fileName: String? = nil) throws -> URL {
        let candidate = fileName ?? source.lastPathComponent
        let safe = try Self.safeName(candidate)
        let ext = URL(fileURLWithPath: safe).pathExtension.lowercased()
        guard Self.allowedExtensions.contains(ext) else { throw ReaderShareFailure.unsupportedExtension }
        let name = "reader-\(kind.rawValue)-\(UUID().uuidString.lowercased())-\(safe)"
        return try write(Data(contentsOf: source, options: [.mappedIfSafe]), name: name)
    }

    private func write(_ data: Data, name: String) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let target = directory.appendingPathComponent(name)
        try data.write(to: target, options: [.atomic, .completeFileProtection])
        return target
    }

    private static func safeName(_ name: String) throws -> String {
        let base = URL(fileURLWithPath: name).lastPathComponent
        guard !base.isEmpty, base != ".", base != "..", !base.contains("\0"),
              !base.contains(where: { $0 == "/" || $0 == "\\" }) else {
            throw ReaderShareFailure.invalidName
        }
        return base
    }
}
