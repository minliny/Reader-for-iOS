import Foundation

public enum ReaderShareKind: String, Sendable {
    case selection
    case bookNews
    case original
}

public enum ReaderShareFailure: Error, Sendable, Equatable {
    case invalidName
    case invalidSource
    case unsupportedExtension
}

/// Creates a disposable, read-only share copy. Callers pass bytes or an
/// already-authorized source URL. The returned URL is always rooted in the
/// app's share cache, so UIActivityViewController never receives a database
/// path or an original archive path.
public actor ReaderShareService {
    private let directory: URL
    private let retainedDirectory: URL
    private static let allowedExtensions: Set<String> = ["txt", "epub", "mobi", "html", "md", "json"]

    public init(root: URL) {
        self.directory = root.appendingPathComponent("share-cache", isDirectory: true)
        self.retainedDirectory = root.appendingPathComponent("originals", isDirectory: true)
    }

    public func makeTextCopy(_ text: String, kind: ReaderShareKind) throws -> URL {
        let name = "reader-\(kind.rawValue)-\(UUID().uuidString.lowercased()).txt"
        return try write(Data(text.utf8), name: name)
    }

    public func makeFileCopy(from source: URL, kind: ReaderShareKind,
                             fileName: String? = nil) throws -> URL {
        guard source.isFileURL,
              try source.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw ReaderShareFailure.invalidSource
        }
        let candidate = fileName ?? source.lastPathComponent
        let safe = try Self.safeName(candidate)
        let ext = URL(fileURLWithPath: safe).pathExtension.lowercased()
        guard Self.allowedExtensions.contains(ext) else { throw ReaderShareFailure.unsupportedExtension }
        let name = "reader-\(kind.rawValue)-\(UUID().uuidString.lowercased())-\(safe)"
        return try write(Data(contentsOf: source, options: [.mappedIfSafe]), name: name)
    }

    public func makeOriginalCopy(from source: URL, sourceFormat: String) throws -> URL {
        guard let ext = Self.canonicalExtension(for: sourceFormat) else {
            throw ReaderShareFailure.unsupportedExtension
        }
        let retained = retainedDirectory.resolvingSymlinksInPath().standardizedFileURL
        let resolved = source.resolvingSymlinksInPath().standardizedFileURL
        guard resolved.deletingLastPathComponent() == retained,
              resolved.pathExtension == "source" else {
            throw ReaderShareFailure.invalidSource
        }
        return try makeFileCopy(from: source, kind: .original, fileName: "original.\(ext)")
    }

    private func write(_ data: Data, name: String) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
        let target = directory.appendingPathComponent(name)
        do {
            try data.write(to: target, options: [.atomic, .completeFileProtection])
            try FileManager.default.setAttributes([.posixPermissions: 0o400], ofItemAtPath: target.path)
            return target
        } catch {
            try? FileManager.default.removeItem(at: target)
            throw error
        }
    }

    private static func canonicalExtension(for sourceFormat: String) -> String? {
        switch sourceFormat.lowercased() {
        case "txt", "text", "plaintext": "txt"
        case "epub": "epub"
        case "mobi": "mobi"
        case "html", "xhtml": "html"
        case "md", "markdown": "md"
        case "json": "json"
        default: nil
        }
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
