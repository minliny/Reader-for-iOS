import Combine
import Foundation
import UIKit
import XCTest
@testable import Reader

@MainActor
final class ApplicationModelBackgroundTasksFake: ReaderBackgroundTaskManaging {
    var nextID = 1
    var expirations: [Int: @MainActor () -> Void] = [:]
    private(set) var beganIDs: [Int] = []
    private(set) var endedIDs: [Int] = []
    private(set) var activeIDs: Set<Int> = []

    func begin(name: String, expiration: @escaping @MainActor () -> Void) -> UIBackgroundTaskIdentifier {
        let id = nextID
        nextID += 1
        beganIDs.append(id)
        activeIDs.insert(id)
        expirations[id] = expiration
        return UIBackgroundTaskIdentifier(rawValue: id)
    }
    func end(_ identifier: UIBackgroundTaskIdentifier) {
        endedIDs.append(identifier.rawValue)
        activeIDs.remove(identifier.rawValue)
    }
    func expire(_ id: Int) { expirations[id]?() }
}

/// A controllable protocol fake: replies are released by the test, so race
/// assertions do not depend on scheduler sleeps or a copied state-machine model.
@MainActor
final class ApplicationModelServiceFake: ReaderDownloadServing {
    static let sampleBook = ReaderBook(bookId: "local:sample", title: "Sample", chapterCount: 2)
    struct SaveCall {
        let content: ReaderChapterContent
        let offset: UInt64
        let expectedRevision: String?
    }
    enum Failure: Error { case rejected, releasedAtTeardown }

    var holdLists = false
    var holdImports = false
    var holdSaves = false
    var holdFlushes = false
    var holdProgressReconciliations = false
    var holdCacheWindows = false
    var rejectSaves = false
    var flushFailuresRemaining = 0
    var pending: [ReaderPendingImport] = []
    var pendingError: Error?
    var recoverError: Error?
    var openingProgress: ReaderProgressSnapshot?
    var progressReconciliationResult: ReaderProgressSnapshot?
    var progressReconciliationError: Error?
    var contentError: Error?
    var importResult = ReaderImportResult(book: ApplicationModelServiceFake.sampleBook, created: true)
    private(set) var listCount = 0
    private(set) var importCount = 0
    private(set) var flushCount = 0
    private(set) var recoverCount = 0
    private(set) var progressReadCount = 0
    private(set) var progressReconciliationCount = 0
    private(set) var contentReadCount = 0
    private(set) var cacheWindowCount = 0
    private(set) var saves: [SaveCall] = []
    var onList: ((Int) -> Void)?
    var onImport: ((Int) -> Void)?
    var onSave: ((Int) -> Void)?
    var onFlush: ((Int) -> Void)?
    var onProgressReconciliation: ((Int) -> Void)?
    var onCacheWindow: ((Int) -> Void)?
    var listContinuations: [Int: CheckedContinuation<[ReaderBook], Error>] = [:]
    var importContinuation: CheckedContinuation<ReaderImportResult, Error>?
    var saveContinuations: [Int: CheckedContinuation<ReaderProgressSnapshot, Error>] = [:]
    var flushContinuations: [Int: CheckedContinuation<Void, Error>] = [:]
    var progressReconciliationContinuations: [Int: CheckedContinuation<ReaderProgressSnapshot?, Error>] = [:]
    var returnedFlushes: Set<Int> = []
    var flushReturnWaiters: [Int: [CheckedContinuation<Void, Never>]] = [:]
    var cacheWindowContinuations: [Int: CheckedContinuation<ReaderReadingCacheWindow, Error>] = [:]
    var returnedCacheWindows: Set<Int> = []
    var cacheWindowReturnWaiters: [Int: [CheckedContinuation<Void, Never>]] = [:]

    func listBooks() async throws -> [ReaderBook] {
        let index = listCount
        listCount += 1
        if !holdLists { onList?(listCount); return [Self.sampleBook] }
        return try await withCheckedThrowingContinuation { continuation in
            listContinuations[index] = continuation
            onList?(listCount)
        }
    }

    func importBook(at url: URL) async throws -> ReaderImportResult {
        importCount += 1
        if !holdImports { onImport?(importCount); return importResult }
        return try await withCheckedThrowingContinuation { continuation in
            importContinuation = continuation
            onImport?(importCount)
        }
    }

    func chapters(for book: ReaderBook) async throws -> [ReaderChapter] {
        [ReaderChapter(index: 0, title: "First"), ReaderChapter(index: 1, title: "Second")]
    }

    func content(for book: ReaderBook, chapterIndex: UInt32) async throws -> ReaderChapterContent {
        contentReadCount += 1
        if let contentError { throw contentError }
        return ReaderChapterContent(sourceId: book.sourceId, bookId: book.bookId, chapterIndex: chapterIndex,
                                    chapterTitle: "Chapter \(chapterIndex)", content: String(repeating: "文", count: 100),
                                    bodyVersion: "body-\(chapterIndex)", processingVersion: "processing-1")
    }

    func progress(for book: ReaderBook) async throws -> ReaderProgressSnapshot {
        progressReadCount += 1
        if let openingProgress { return openingProgress }
        return ReaderProgressSnapshot(found: true, progressRevision: "revision-0", progress:
            ReaderProgress(bookId: book.bookId, chapterIndex: 0, chapterOffset: 0, chapterProgress: 0,
                           bodyVersion: "body-0", processingVersion: "processing-1"))
    }

    func reconcilePendingProgress(for book: ReaderBook) async throws -> ReaderProgressSnapshot? {
        let index = progressReconciliationCount
        progressReconciliationCount += 1
        if holdProgressReconciliations {
            return try await withCheckedThrowingContinuation { continuation in
                progressReconciliationContinuations[index] = continuation
                onProgressReconciliation?(progressReconciliationCount)
            }
        }
        onProgressReconciliation?(progressReconciliationCount)
        if let progressReconciliationError { throw progressReconciliationError }
        return progressReconciliationResult
    }

    func saveProgress(for book: ReaderBook, content: ReaderChapterContent, scalarOffset: UInt64,
                      expectedRevision: String?) async throws -> ReaderProgressSnapshot {
        let index = saves.count
        saves.append(SaveCall(content: content, offset: scalarOffset, expectedRevision: expectedRevision))
        if rejectSaves { onSave?(saves.count); throw Failure.rejected }
        if !holdSaves { onSave?(saves.count); return saveReceipt(index, revision: "saved-\(index)") }
        return try await withCheckedThrowingContinuation { continuation in
            saveContinuations[index] = continuation
            onSave?(saves.count)
        }
    }

    func flush() async throws {
        let index = flushCount
        flushCount += 1
        defer {
            returnedFlushes.insert(index)
            flushReturnWaiters.removeValue(forKey: index)?.forEach { $0.resume() }
        }
        if holdFlushes {
            return try await withCheckedThrowingContinuation { continuation in
                flushContinuations[index] = continuation
                onFlush?(flushCount)
            }
        }
        onFlush?(flushCount)
        if flushFailuresRemaining > 0 { flushFailuresRemaining -= 1; throw Failure.rejected }
    }
    func close() async throws {}
    func pendingImports() async throws -> [ReaderPendingImport] {
        if let pendingError { throw pendingError }
        return pending
    }
    func recoverPendingImports() async throws -> [ReaderPendingImport] {
        recoverCount += 1
        if let recoverError { self.recoverError = nil; throw recoverError }
        return pending
    }

    func cacheReadingWindow(_ book: ReaderBook, around chapterIndex: UInt32) async throws -> ReaderReadingCacheWindow {
        let index = cacheWindowCount
        cacheWindowCount += 1
        defer {
            returnedCacheWindows.insert(index)
            cacheWindowReturnWaiters.removeValue(forKey: index)?.forEach { $0.resume() }
        }
        if !holdCacheWindows {
            onCacheWindow?(cacheWindowCount)
            return .init(requestedIndexes: [], cachedIndexes: [], failedIndexes: [])
        }
        return try await withCheckedThrowingContinuation { continuation in
            cacheWindowContinuations[index] = continuation
            onCacheWindow?(cacheWindowCount)
        }
    }

    // These tests exercise automatic cache reads, never explicit queue or
    // cleanup commands. An unexpected use fails instead of inventing an ACK.
    func readerDownloadStatus(_ book: ReaderBook) async throws -> ReaderDownloadStatus { throw Failure.rejected }
    func downloadChapters(_ book: ReaderBook, range: Range<UInt32>, operationID: String) async throws -> ReaderDownloadReceipt { throw Failure.rejected }
    func pauseDownload(_ book: ReaderBook, chapterIndex: UInt32, operationID: String) async throws -> ReaderDownloadTaskReceipt { throw Failure.rejected }
    func resumeDownload(_ book: ReaderBook, chapterIndex: UInt32, operationID: String) async throws -> ReaderDownloadTaskReceipt { throw Failure.rejected }
    func cancelDownload(_ book: ReaderBook, chapterIndex: UInt32, operationID: String) async throws -> ReaderDownloadTaskReceipt { throw Failure.rejected }
    func readerStorageSummary(protected: [ReaderCachedChapterIdentity]) async throws -> ReaderStorageSummary { throw Failure.rejected }
    func cleanupReaderStorage(retained: [ReaderCachedChapterIdentity], protected: [ReaderCachedChapterIdentity], operationID: String) async throws -> ReaderStorageSummary { throw Failure.rejected }

    func completeCacheWindow(_ index: Int, result: Result<ReaderReadingCacheWindow, Error>) {
        cacheWindowContinuations.removeValue(forKey: index)?.resume(with: result)
    }
    func waitForCacheWindowReturn(_ index: Int) async {
        guard index < cacheWindowCount else { return }
        if returnedCacheWindows.contains(index) { return }
        await withCheckedContinuation { continuation in
            cacheWindowReturnWaiters[index, default: []].append(continuation)
        }
    }

    func completeList(_ index: Int, books: [ReaderBook]) { listContinuations.removeValue(forKey: index)?.resume(returning: books) }
    func completeImport(_ result: Result<ReaderImportResult, Error>) {
        let continuation = importContinuation
        importContinuation = nil
        continuation?.resume(with: result)
    }
    func completeSave(_ index: Int, revision: String) {
        saveContinuations.removeValue(forKey: index)?.resume(returning: saveReceipt(index, revision: revision))
    }
    func failSave(_ index: Int, error: Error) { saveContinuations.removeValue(forKey: index)?.resume(throwing: error) }
    func completeFlush(_ index: Int) { flushContinuations.removeValue(forKey: index)?.resume(returning: ()) }
    func failFlush(_ index: Int) { flushContinuations.removeValue(forKey: index)?.resume(throwing: Failure.rejected) }
    func waitForFlushReturn(_ index: Int) async {
        guard index < flushCount else { return }
        if returnedFlushes.contains(index) { return }
        await withCheckedContinuation { continuation in
            flushReturnWaiters[index, default: []].append(continuation)
        }
    }
    func completeProgressReconciliation(_ index: Int, result: Result<ReaderProgressSnapshot?, Error>) {
        progressReconciliationContinuations.removeValue(forKey: index)?.resume(with: result)
    }
    func receipt(forSave index: Int, revision: String) -> ReaderProgressSnapshot { saveReceipt(index, revision: revision) }
    func saveReceipt(_ index: Int, revision: String) -> ReaderProgressSnapshot {
        let call = saves[index]
        return ReaderProgressSnapshot(found: true, progressRevision: revision, progress:
            ReaderProgress(bookId: call.content.bookId, chapterIndex: call.content.chapterIndex,
                           chapterOffset: call.offset, chapterProgress: Double(call.offset) / 100,
                           bodyVersion: call.content.bodyVersion, processingVersion: call.content.processingVersion))
    }
    func releasePendingRequests() {
        let lists = Array(listContinuations.values)
        listContinuations.removeAll()
        lists.forEach { $0.resume(throwing: Failure.releasedAtTeardown) }
        let saves = Array(saveContinuations.values)
        saveContinuations.removeAll()
        saves.forEach { $0.resume(throwing: Failure.releasedAtTeardown) }
        let flushes = Array(flushContinuations.values)
        flushContinuations.removeAll()
        flushes.forEach { $0.resume(throwing: Failure.releasedAtTeardown) }
        let reconciliations = Array(progressReconciliationContinuations.values)
        progressReconciliationContinuations.removeAll()
        reconciliations.forEach { $0.resume(throwing: Failure.releasedAtTeardown) }
        let windows = Array(cacheWindowContinuations.values)
        cacheWindowContinuations.removeAll()
        windows.forEach { $0.resume(throwing: Failure.releasedAtTeardown) }
        completeImport(.failure(Failure.releasedAtTeardown))
    }
}
