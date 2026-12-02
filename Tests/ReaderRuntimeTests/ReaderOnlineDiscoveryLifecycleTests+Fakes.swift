import Combine
import Foundation
import XCTest
import UIKit
import SwiftUI
@testable import Reader

final class RecoverySearchTraceCapture: @unchecked Sendable {
    let lock = NSLock()
    var recorded: [ReaderSearchTraceEvent] = []
    func receive(_ event: ReaderSearchTraceEvent) { lock.withLock { recorded.append(event) } }
    var events: [ReaderSearchTraceEvent] { lock.withLock { recorded } }
}

struct DiscoverySnapshot: Equatable {
    let query: String
    let filter: String
    let sources: [ReaderOnlineSource]
    let results: [ReaderOnlineCandidate]
    let timings: [String: Int]
    let failures: [String: String]
    let currentResultIDs: Set<String>
    let scrollAnchor: String?
    let sourceReadFailure: String?
    let sourceReadFailureID: UUID?
    @MainActor init(_ state: ReaderOnlineWorkspaceModel) {
        query = state.query; filter = state.sourceFilter; sources = state.sources
        results = state.results; timings = state.timings; failures = state.failures
        currentResultIDs = state.currentResultIDs; scrollAnchor = state.scrollAnchor
        sourceReadFailure = state.sourceReadFailure; sourceReadFailureID = state.sourceReadFailureID
    }
}

@MainActor
final class DiscoveryControlledService: ReaderOnlineServing {
    enum Failure: Error { case unsupported, lateRead, teardown, missingContinuation }
    struct SearchCall { let sourceID: String; let keyword: String; let page: Int }
    private(set) var sourceReadCount = 0
    private(set) var detailReadCount = 0
    private(set) var cancelledDetails = Set<Int>()
    private(set) var searchCalls: [SearchCall] = []
    private(set) var cancelledSources = Set<Int>()
    private(set) var cancelledSearches = Set<Int>()
    private(set) var writeCalls: [String] = []
    var onSourcesEntered: ((Int) -> Void)?
    var onSourcesCancelled: ((Int) -> Void)?
    var onSearchEntered: ((Int) -> Void)?
    var onSearchCancelled: ((Int) -> Void)?
    var onDetailEntered: ((Int) -> Void)?
    var onDetailCancelled: ((Int) -> Void)?
    var sourceReads: [Int: CheckedContinuation<[ReaderOnlineSource], Error>] = [:]
    var searches: [Int: CheckedContinuation<ReaderSourceSearchResult, Error>] = [:]
    var details: [Int: CheckedContinuation<ReaderOnlineDetail, Error>] = [:]
    var closed = false

    static func sources(_ count: Int) -> [ReaderOnlineSource] {
        (0..<count).map {
            ReaderOnlineSource(sourceId: "discovery-contract-\($0)", name: "Source identity \($0)",
                baseURL: "", enabled: true, version: "contract-1", group: "", definition: Data())
        }
    }

    func onlineSources() async throws -> [ReaderOnlineSource] {
        guard !closed else { throw Failure.teardown }
        let index = sourceReadCount; sourceReadCount += 1
        return try await withTaskCancellationHandler(operation: {
            try await withCheckedThrowingContinuation { continuation in
                sourceReads[index] = continuation; onSourcesEntered?(index)
            }
        }, onCancel: { [weak self] in
            Task { @MainActor in
                guard let self, self.cancelledSources.insert(index).inserted else { return }
                self.onSourcesCancelled?(index)
            }
        })
    }

    func searchSource(_ sourceID: String, keyword: String, page: Int) async throws -> ReaderSourceSearchResult {
        guard !closed else { throw Failure.teardown }
        let index = searchCalls.count
        searchCalls.append(.init(sourceID: sourceID, keyword: keyword, page: page))
        return try await withTaskCancellationHandler(operation: {
            try await withCheckedThrowingContinuation { continuation in
                searches[index] = continuation; onSearchEntered?(index + 1)
            }
        }, onCancel: { [weak self] in
            Task { @MainActor in
                guard let self, self.cancelledSearches.insert(index).inserted else { return }
                self.onSearchCancelled?(index)
            }
        })
    }

    func completeSources(_ index: Int, with result: Result<[ReaderOnlineSource], Error>) throws {
        guard let continuation = sourceReads.removeValue(forKey: index) else {
            XCTFail("The exact source read has not entered"); throw Failure.missingContinuation
        }
        continuation.resume(with: result)
    }
    func completeSearch(_ index: Int, books: [ReaderOnlineCandidate]? = nil, elapsedMilliseconds: Int? = nil) throws {
        guard let continuation = searches.removeValue(forKey: index) else {
            XCTFail("The exact search read has not entered"); throw Failure.missingContinuation
        }
        let call = searchCalls[index]
        continuation.resume(returning: .init(sourceId: call.sourceID,
            books: books ?? [.init(sourceId: call.sourceID, bookId: "candidate-\(index)", title: "Candidate identity \(index)")],
            elapsedMilliseconds: elapsedMilliseconds ?? 10 + index, timing: nil))
    }
    func completeRemainingSearches() throws { for index in searches.keys.sorted() { try completeSearch(index) } }
    func failSearch(_ index: Int) throws {
        guard let continuation = searches.removeValue(forKey: index) else {
            XCTFail("The exact search read has not entered"); throw Failure.missingContinuation
        }
        continuation.resume(throwing: Failure.lateRead)
    }
    func failDetail(_ index: Int) throws {
        guard let continuation = details.removeValue(forKey: index) else {
            XCTFail("The exact detail read has not entered"); throw Failure.missingContinuation
        }
        continuation.resume(throwing: Failure.lateRead)
    }
    func releaseAll() {
        closed = true
        onSourcesEntered = nil; onSourcesCancelled = nil; onSearchEntered = nil; onSearchCancelled = nil
        onDetailEntered = nil; onDetailCancelled = nil
        let pendingDetails = details; details.removeAll()
        let reads = sourceReads; sourceReads.removeAll()
        let pendingSearches = searches; searches.removeAll()
        for continuation in pendingDetails.values { continuation.resume(throwing: Failure.teardown) }
        for continuation in reads.values { continuation.resume(throwing: Failure.teardown) }
        for continuation in pendingSearches.values { continuation.resume(throwing: Failure.teardown) }
    }

    func unexpectedRead<T>(_ name: String) throws -> T {
        XCTFail("Unselected read boundary: \(name)"); throw Failure.unsupported
    }
    func forbiddenWrite<T>(_ name: String) throws -> T {
        writeCalls.append(name); XCTFail("Discovery crossed write boundary: \(name)"); throw Failure.unsupported
    }
    func listBooks() async throws -> [ReaderBook] { try unexpectedRead("listBooks") }
    func chapters(for book: ReaderBook) async throws -> [ReaderChapter] { try unexpectedRead("chapters") }
    func content(for book: ReaderBook, chapterIndex: UInt32) async throws -> ReaderChapterContent { try unexpectedRead("content") }
    func progress(for book: ReaderBook) async throws -> ReaderProgressSnapshot { try unexpectedRead("progress") }
    func pendingImports() async throws -> [ReaderPendingImport] { try unexpectedRead("pendingImports") }
    func importBook(at url: URL) async throws -> ReaderImportResult { try forbiddenWrite("importBook") }
    func reconcilePendingProgress(for book: ReaderBook) async throws -> ReaderProgressSnapshot? { try forbiddenWrite("reconcilePendingProgress") }
    func saveProgress(for book: ReaderBook, content: ReaderChapterContent, scalarOffset: UInt64,
                      expectedRevision: String?) async throws -> ReaderProgressSnapshot { try forbiddenWrite("saveProgress") }
    func flush() async throws { let _: Void = try forbiddenWrite("flush") }
    func close() async throws { let _: Void = try forbiddenWrite("close") }
    func recoverPendingImports() async throws -> [ReaderPendingImport] { try forbiddenWrite("recoverPendingImports") }
    func importSources(_ data: Data, operationID: String) async throws -> [ReaderSourceImportItem] { try forbiddenWrite("importSources") }
    func updateSource(_ sourceID: String, enabled: Bool, operationID: String) async throws { let _: Void = try forbiddenWrite("updateSource") }
    func deleteSource(_ sourceID: String, operationID: String) async throws { let _: Void = try forbiddenWrite("deleteSource") }
    func addOnlineBook(_ detail: ReaderOnlineDetail, chapterIndex: UInt32, operationID: String) async throws -> ReaderBook { try forbiddenWrite("addOnlineBook") }
    func completeLogin(_ sourceID: String, cookies: [HTTPCookie], originalCookies: [HTTPCookie]) async throws { let _: Void = try forbiddenWrite("completeLogin") }
    func onlineCommand(_ method: String, parameters: Data, operationID: String?) async throws -> Data { try forbiddenWrite("onlineCommand") }
    func validateSources(_ data: Data) async throws -> [ReaderSourceImportItem] { try unexpectedRead("validateSources") }
    func exportSources(_ identities: [String]?) async throws -> Data { try unexpectedRead("exportSources") }
    func onlineDetail(_ candidate: ReaderOnlineCandidate) async throws -> ReaderOnlineDetail {
        guard !closed else { throw Failure.teardown }
        let index = detailReadCount; detailReadCount += 1
        return try await withTaskCancellationHandler(operation: {
            try await withCheckedThrowingContinuation { continuation in
                details[index] = continuation; onDetailEntered?(index)
            }
        }, onCancel: { [weak self] in
            Task { @MainActor in
                guard let self, self.cancelledDetails.insert(index).inserted else { return }
                self.onDetailCancelled?(index)
            }
        })
    }
    func refreshOnlineCatalog(for book: ReaderBook) async throws -> ReaderOnlineDetail { try unexpectedRead("refreshOnlineCatalog") }
    func onlineDiagnostic(_ sourceID: String, keyword: String) async throws -> Data { try unexpectedRead("onlineDiagnostic") }
    func onlineFetch(_ url: URL) async throws -> Data { try unexpectedRead("onlineFetch") }
    func prepareLogin(_ sourceID: String) async throws -> [HTTPCookie] { try unexpectedRead("prepareLogin") }
}


/// Controls only the finite OS/foreground opportunity boundary. It does not
/// emulate a package, HTTP response, subscription ACK, source parser or Book.
@MainActor
final class DiscoverySubscriptionOpportunityGate {
    private(set) var checks = 0
    var onEntered: (() -> Void)?
    var continuation: CheckedContinuation<[String], Error>?
    func check() async throws -> [String] {
        checks += 1
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation; onEntered?()
        }
    }
    func complete(failures: [String] = []) {
        let current = continuation; continuation = nil; current?.resume(returning: failures)
    }
    func release() {
        onEntered = nil
        let current = continuation; continuation = nil
        current?.resume(throwing: DiscoveryControlledService.Failure.teardown)
    }
}
