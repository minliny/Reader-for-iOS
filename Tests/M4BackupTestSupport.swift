import CryptoKit
import Foundation
import ReaderCoreBridge
import XCTest
@testable import ReaderHost

@MainActor
extension M4BackupTests {
    struct LibrarySnapshot: Codable, Equatable {
        struct PendingRestore: Codable, Equatable {
            let archiveIds: [String]
            let progressEntries: Int64
            let legacyProgressEntries: Int64
            let historyEntries: Int64
            let bookmarkEntries: Int64
            let highlightEntries: Int64
            let currentProgressUnverified: Bool

            init(_ value: LocalPositionPendingRestoreData) {
                archiveIds = value.archiveIds
                progressEntries = value.progressEntries
                legacyProgressEntries = value.legacyProgressEntries
                historyEntries = value.historyEntries
                bookmarkEntries = value.bookmarkEntries
                highlightEntries = value.highlightEntries
                currentProgressUnverified = value.currentProgressUnverified
            }
        }

        struct Original: Codable, Equatable {
            let key: String
            let descriptorSHA256: String?
            let descriptorByteLength: Int64?
            let physicalSHA256: String?
            let physicalByteLength: Int64?
        }

        let shelf: Data
        let originals: [Original]
        let progress: [String: Data]
        let pendingRestores: [String: PendingRestore]
    }

    func librarySnapshot(
        _ runtime: CoreRuntimeActor, dataDirectory: URL
    ) async throws -> LibrarySnapshot {
        let data = try await runtime.request(ReaderM1.bookshelfList, .init(
            sourceKind: .all,
            contentKind: .text,
            sortBy: .title,
            sortDirection: .ascending,
            offset: 0,
            limit: 100
        )).value
        var originals: [LibrarySnapshot.Original] = []
        var progress: [String: Data] = [:]
        var pendingRestores: [String: LibrarySnapshot.PendingRestore] = [:]
        for book in data.books {
            let key = "\(book.sourceId):\(book.bookId)"
            if book.sourceId == "local" {
                let detail = try await runtime.request(
                    ReaderM1.bookshelfGet,
                    .init(sourceId: book.sourceId, bookId: book.bookId)
                ).value
                let descriptor = detail.original
                let physical = descriptor.flatMap {
                    physicalOriginal(
                        dataDirectory: dataDirectory, sha256: $0.sha256
                    )
                }
                originals.append(.init(
                    key: key,
                    descriptorSHA256: descriptor?.sha256,
                    descriptorByteLength: descriptor?.byteLength,
                    physicalSHA256: physical?.sha256,
                    physicalByteLength: physical?.byteLength
                ))
            }
            let stored = try await runtime.request(
                ReaderM1.readingProgressGet,
                .init(bookId: book.bookId, sourceId: book.sourceId)
            ).value
            if let value = stored.progress {
                progress[progressKey(
                    bookId: book.bookId, sourceId: book.sourceId
                )] = try canonical(value)
            }
            if let value = stored.pendingRestore {
                pendingRestores[progressKey(
                    bookId: book.bookId, sourceId: book.sourceId
                )] = .init(value)
            }
        }
        return LibrarySnapshot(
            shelf: try canonical(data.books),
            originals: originals,
            progress: progress,
            pendingRestores: pendingRestores
        )
    }

    @discardableResult
    func seedProgress(
        _ runtime: CoreRuntimeActor, bookId: String, chapterOffset: Int64,
        sourceId: String = "local"
    ) async throws -> Data {
        let update = try await runtime.request(ReaderM1.readingProgressUpdate, .init(
            bookId: bookId,
            sourceId: sourceId,
            deviceId: "m4-backup-test",
            updatedAt: 1_800_000_000_000,
            chapterIndex: 0,
            chapterOffset: chapterOffset,
            chapterProgress: 0.25
        )).value
        XCTAssertTrue(update.stored)
        let stored = try await runtime.request(
            ReaderM1.readingProgressGet,
            .init(bookId: bookId, sourceId: sourceId)
        ).value
        return try canonical(try XCTUnwrap(stored.progress))
    }

    func progressKey(
        bookId: String, sourceId: String = "local"
    ) -> String {
        "\(sourceId):\(bookId)"
    }

    func physicalOriginal(
        dataDirectory: URL, sha256: String
    ) -> (sha256: String, byteLength: Int64)? {
        let parent = dataDirectory.deletingLastPathComponent()
        let directories = [
            parent.appendingPathComponent("Assets/originals", isDirectory: true),
            parent.appendingPathComponent("assets/originals", isDirectory: true),
            dataDirectory.appendingPathComponent("Assets/originals", isDirectory: true),
            dataDirectory.appendingPathComponent("assets/originals", isDirectory: true),
            dataDirectory.appendingPathComponent("m4-backups/originals", isDirectory: true),
        ]
        for directory in directories {
            let file = directory.appendingPathComponent(sha256 + ".source")
            guard FileManager.default.fileExists(atPath: file.path),
                  let bytes = try? Data(contentsOf: file, options: [.mappedIfSafe])
            else {
                continue
            }
            let digest = SHA256.hash(data: bytes).map {
                String(format: "%02x", $0)
            }.joined()
            return (digest, Int64(bytes.count))
        }
        return nil
    }

    func canonical<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }
}
