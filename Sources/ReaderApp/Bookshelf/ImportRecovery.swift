import CryptoKit
import Foundation
import ReaderCoreBridge
import ReaderHost

struct ImportRecoveryResult: Equatable, Sendable {
    let resolved: Int
    let pending: Int
}

extension LocalImportCoordinator {
    @discardableResult
    func verifyPending() async -> ImportRecoveryResult {
        guard let pending = try? await journal.pending() else {
            return ImportRecoveryResult(resolved: 0, pending: 0)
        }
        var resolved = 0
        for entry in pending {
            let finished = switch entry.phase {
            case .persistDispatched:
                await recoverPersistDispatched(entry)
            case .persisted, .shelfDispatched, .shelfCommitted:
                await recoverShelfAndFinalize(entry)
            case .completed, .rolledBack:
                true
            }
            if finished { resolved += 1 }
        }
        let remaining = (try? await journal.pending())?.count ?? max(0, pending.count - resolved)
        return ImportRecoveryResult(resolved: resolved, pending: remaining)
    }

    /// A dispatch marker can exist before Core committed, after Core committed,
    /// or before the Host recorded its response. Only the first case is safe to
    /// retry with the original transaction identity. `localBookToc` is the
    /// authoritative materialization query; a materialized book without its
    /// persisted rollback token remains pending rather than inventing an ACK.
    private func recoverPersistDispatched(_ source: ImportJournal.Entry) async -> Bool {
        guard (try? await materialized(bookId: source.bookId)) == false,
              let parsed = try? await parseStaged(source) else { return false }
        do {
            let persisted = try await runtime.request(
                ReaderM1.importPersist,
                ImportLocalBookPersistParams(transactionId: source.transactionId, parsed: parsed)
            ).value
            var entry = source
            entry.rollbackToken = persisted.rollbackToken
            entry.shelfAddParams = LocalImportCoordinator.shelfAddParams(
                for: persisted.persisted.data.book
            )
            entry.phase = .persisted
            try await journal.record(entry)
            return await recoverShelfAndFinalize(entry)
        } catch {
            return false
        }
    }

    private func materialized(bookId: String) async throws -> Bool {
        do {
            _ = try await runtime.request(ReaderM1.localBookToc, .init(bookId: bookId)).value
            return true
        } catch let rejection as CoreRequestFailure where rejection.value.code == .invalidParams {
            return false
        }
    }

    private func parseStaged(_ entry: ImportJournal.Entry) async throws -> ImportLocalBookParseData {
        let readable: URL
        if let staged = try await files.journalStage(path: entry.stagedPath) {
            guard try Self.sha256(staged) == entry.sha256 else { throw CoreBridgeFailure.endpointMismatch }
            readable = staged
        } else {
            readable = try await files.retained(sha256: entry.sha256).path
        }
        let parsed = try await runtime.request(ReaderM1.importParse, ImportLocalBookParseParams(
            input: LocalBookParseParams(
                bookId: entry.bookId, fileName: entry.fileName ?? readable.lastPathComponent,
                filePath: readable.path
            )
        )).value
        guard parsed.preview.summary.book.bookId == entry.bookId,
              parsed.preview.summary.book.variables?["localBookSourceSha256"] == entry.sha256 else {
            throw CoreBridgeFailure.endpointMismatch
        }
        return parsed
    }

    private func recoverShelfAndFinalize(_ source: ImportJournal.Entry) async -> Bool {
        var entry = source
        guard let token = entry.rollbackToken else { return false }
        do {
            guard await ensureRetained(entry) else { return false }
            let existing = try await runtime.request(
                ReaderM1.bookshelfGet, .init(sourceId: "local", bookId: entry.bookId)
            ).value
            if let book = existing.book {
                guard book.bookId == entry.bookId, existing.original?.sha256 == entry.sha256 else {
                    return false
                }
            } else {
                guard let params = try await shelfParams(entry, source: source) else { return false }
                entry.phase = .shelfDispatched
                try await journal.record(entry)
                _ = try await runtime.request(ReaderM1.bookshelfAdd, params).value
            }
            entry.phase = .shelfCommitted
            try await journal.record(entry)

            // Only finalize after a fresh Core shelf query proves both the
            // membership and the exact retained original are committed.
            let lookup = try await runtime.request(
                ReaderM1.bookshelfGet, .init(sourceId: "local", bookId: entry.bookId)
            ).value
            guard lookup.book?.bookId == entry.bookId, lookup.original?.sha256 == entry.sha256 else {
                return false
            }
            let finalized = try await runtime.request(
                ReaderM1.importFinalize, .init(rollbackToken: token)
            ).value
            guard finalized.data.finalized, finalized.data.bookId == entry.bookId else { return false }
            try? await files.discardJournalStage(path: entry.stagedPath)
            entry.phase = .completed
            try await journal.record(entry)
            return true
        } catch {
            return false
        }
    }

    private func ensureRetained(_ entry: ImportJournal.Entry) async -> Bool {
        if (try? await files.retained(sha256: entry.sha256)) != nil { return true }
        guard let staged = try? await files.journalStage(path: entry.stagedPath),
              let digest = try? Self.sha256(staged),
              digest == entry.sha256 else { return false }
        return (try? await files.retain(StagedSource(
            path: staged, name: entry.fileName ?? staged.lastPathComponent, sha256: entry.sha256
        ))) != nil
    }

    private func shelfParams(
        _ entry: ImportJournal.Entry, source: ImportJournal.Entry
    ) async throws -> BookshelfAddParams? {
        if let saved = entry.shelfAddParams { return saved }
        guard let parsed = try? await parseStaged(source) else { return nil }
        let book = parsed.preview.summary.book
        return book.bookId == entry.bookId ? LocalImportCoordinator.shelfAddParams(for: book) : nil
    }

    private static func sha256(_ file: URL) throws -> String {
        try SHA256.hash(data: Data(contentsOf: file, options: [.mappedIfSafe]))
            .map { String(format: "%02x", $0) }.joined()
    }
}
