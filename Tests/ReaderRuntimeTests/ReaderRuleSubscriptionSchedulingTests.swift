import Combine
import BackgroundTasks
import CryptoKit
import Foundation
import SwiftUI
import UIKit
import XCTest
@testable import Reader

/// Controlled pending-request copies exercise scheduling policy only. These
/// methods never register with BGTaskScheduler or launch a background task.
@MainActor
final class ReaderRuleSubscriptionSchedulingTests: XCTestCase {
    func testExistingEarlierOrUndelayedRequestSurvivesRepeatedForegroundScheduling() async throws {
        let origin = Date(timeIntervalSince1970: 1_000_000)
        for date in [nil, origin.addingTimeInterval(-1), origin.addingTimeInterval(12 * 60 * 60),
                     origin.addingTimeInterval(24 * 60 * 60)] as [Date?] {
            let queue = SubscriptionSchedulingQueue()
            let original = BGAppRefreshTaskRequest(identifier: ReaderRuleSubscriptionScheduler.identifier)
            original.earliestBeginDate = date
            queue.pending = [original]
            var current = origin
            let scheduler = ReaderRuleSubscriptionScheduler(checkDue: {
                XCTFail("Scheduling must not check or apply subscriptions"); return []
            }, scheduling: queue, now: { current })
            scheduler.register()
            let revision = scheduler.completedOpportunityRevision
            let first = try XCTUnwrap(scheduler.requestNextOpportunity())
            await first.value
            current = origin.addingTimeInterval(6 * 60 * 60)
            let second = try XCTUnwrap(scheduler.requestNextOpportunity())
            await second.value
            XCTAssertEqual(queue.lookups, 2)
            XCTAssertTrue(queue.submitted.isEmpty, "A later foreground visit cannot postpone the existing request")
            XCTAssertEqual(queue.pending.first?.earliestBeginDate, date)
            XCTAssertEqual(scheduler.completedOpportunityRevision, revision)
        }
    }

    func testMissingOrLaterMatchingRequestGetsOneEarlierRefreshRequest() async throws {
        let origin = Date(timeIntervalSince1970: 1_000_000)
        let later = BGAppRefreshTaskRequest(identifier: ReaderRuleSubscriptionScheduler.identifier)
        later.earliestBeginDate = origin.addingTimeInterval(48 * 60 * 60)
        let unrelated = BGAppRefreshTaskRequest(identifier: "other-owner")
        let wrongType = BGProcessingTaskRequest(identifier: ReaderRuleSubscriptionScheduler.identifier)
        for pending in [[], [later], [unrelated], [wrongType]] as [[BGTaskRequest]] {
            let queue = SubscriptionSchedulingQueue()
            queue.pending = pending
            let scheduler = ReaderRuleSubscriptionScheduler(checkDue: {
                XCTFail("Scheduling must not check or apply subscriptions"); return []
            }, scheduling: queue, now: { origin })
            scheduler.register()
            let flight = try XCTUnwrap(scheduler.requestNextOpportunity())
            await flight.value
            XCTAssertEqual(queue.submitted.count, 1)
            let submitted = try XCTUnwrap(queue.submitted.first)
            XCTAssertEqual(submitted.identifier, ReaderRuleSubscriptionScheduler.identifier)
            XCTAssertEqual(submitted.earliestBeginDate, origin.addingTimeInterval(24 * 60 * 60))
            if pending.contains(where: { $0.identifier == unrelated.identifier }) {
                XCTAssertTrue(queue.pending.contains(where: { $0.identifier == unrelated.identifier }))
            }
        }
    }

    func testOverlappingRequestsShareLookupAndSubmissionThenKeepOriginalDate() async throws {
        let origin = Date(timeIntervalSince1970: 1_000_000)
        var current = origin
        let queue = SubscriptionSchedulingQueue()
        queue.suspendLookup = true
        queue.suspendSubmission = true
        let entered = expectation(description: "Pending lookup suspended before submission")
        let submitting = expectation(description: "Submission suspended until its completion")
        queue.onLookup = { entered.fulfill() }
        queue.onSubmission = { submitting.fulfill() }
        let scheduler = ReaderRuleSubscriptionScheduler(checkDue: {
            XCTFail("Scheduling must not check or apply subscriptions"); return []
        }, scheduling: queue, now: { current })
        scheduler.register()
        let first = try XCTUnwrap(scheduler.requestNextOpportunity())
        await fulfillment(of: [entered], timeout: 2)
        current = origin.addingTimeInterval(6 * 60 * 60)
        let joined = try XCTUnwrap(scheduler.requestNextOpportunity())
        XCTAssertEqual(queue.lookups, 1)
        XCTAssertTrue(queue.submitted.isEmpty)
        queue.onLookup = nil
        queue.releaseLookup()
        await fulfillment(of: [submitting], timeout: 2)
        let joinedDuringSubmit = try XCTUnwrap(scheduler.requestNextOpportunity())
        XCTAssertEqual(queue.lookups, 1, "A pending submission remains part of the same scheduling flight")
        XCTAssertEqual(queue.submitted.count, 1)
        queue.onSubmission = nil
        queue.releaseSubmission()
        await first.value
        await joined.value
        await joinedDuringSubmit.value
        XCTAssertEqual(queue.submitted.count, 1, "Overlapping callers cannot both replace the pending request")
        XCTAssertEqual(queue.submitted.first?.earliestBeginDate, origin.addingTimeInterval(24 * 60 * 60))
        let later = try XCTUnwrap(scheduler.requestNextOpportunity())
        await later.value
        XCTAssertEqual(queue.lookups, 2)
        XCTAssertEqual(queue.submitted.count, 1)
    }

    func testRejectedSubmissionReleasesSchedulingFlightWithoutAutomaticRetry() async throws {
        let queue = SubscriptionSchedulingQueue()
        let scheduler = ReaderRuleSubscriptionScheduler(checkDue: {
            XCTFail("Scheduling must not check or apply subscriptions"); return []
        }, scheduling: queue)
        XCTAssertNil(scheduler.requestNextOpportunity(), "Unregistered schedulers cannot submit requests")
        XCTAssertEqual(queue.lookups, 0)
        scheduler.register()
        let revision = scheduler.completedOpportunityRevision
        queue.rejectSubmission = true
        let first = try XCTUnwrap(scheduler.requestNextOpportunity())
        await first.value
        XCTAssertEqual(queue.submitted.count, 1)
        XCTAssertTrue(queue.pending.isEmpty)
        XCTAssertEqual(scheduler.completedOpportunityRevision, revision)
        queue.rejectSubmission = false
        let explicitLaterRequest = try XCTUnwrap(scheduler.requestNextOpportunity())
        await explicitLaterRequest.value
        XCTAssertEqual(queue.lookups, 2)
        XCTAssertEqual(queue.submitted.count, 2)
        XCTAssertEqual(queue.pending.count, 1)
        XCTAssertEqual(scheduler.completedOpportunityRevision, revision)
    }
}

@MainActor
final class SubscriptionSchedulingQueue: ReaderRuleSubscriptionScheduling {
    enum Failure: Error { case submissionRejected }
    var pending: [BGTaskRequest] = []
    var suspendLookup = false
    var suspendSubmission = false
    var rejectSubmission = false
    var onLookup: (() -> Void)?
    var onSubmission: (() -> Void)?
    private(set) var lookups = 0
    private(set) var submitted: [BGAppRefreshTaskRequest] = []
    var continuation: CheckedContinuation<[BGTaskRequest], Never>?
    var submissionContinuation: CheckedContinuation<Void, Never>?

    func register(identifier: String, launchHandler: @escaping (BGTask) -> Void) -> Bool {
        XCTAssertEqual(identifier, ReaderRuleSubscriptionScheduler.identifier)
        // The launch handler is deliberately never invoked by these methods.
        return true
    }
    func pendingRequests() async -> [BGTaskRequest] {
        lookups += 1
        if suspendLookup {
            return await withCheckedContinuation { continuation in
                self.continuation = continuation
                onLookup?()
            }
        }
        onLookup?()
        return pending
    }
    func releaseLookup() {
        suspendLookup = false
        let waiting = continuation; continuation = nil
        waiting?.resume(returning: pending)
    }
    func releaseSubmission() {
        suspendSubmission = false
        let waiting = submissionContinuation; submissionContinuation = nil
        waiting?.resume()
    }
    func submit(_ request: BGAppRefreshTaskRequest) async throws {
        submitted.append(request)
        if suspendSubmission {
            await withCheckedContinuation { continuation in
                submissionContinuation = continuation
                onSubmission?()
            }
        } else { onSubmission?() }
        if rejectSubmission { throw Failure.submissionRejected }
        pending.removeAll { $0.identifier == request.identifier }
        pending.append(request)
    }
}

final class SubscriptionDraftDefaults: UserDefaults, @unchecked Sendable {
    var dropDraftIdentityWrites = false
    private(set) var rejectedDraftIdentityWrites = 0
    private(set) var rejectedDraftIdentityRemovals = 0
    override func set(_ value: Any?, forKey defaultName: String) {
        if dropDraftIdentityWrites, defaultName == "reader.ruleSubscriptions.draftIdentity.v1" {
            rejectedDraftIdentityWrites += 1; return
        }
        super.set(value, forKey: defaultName)
    }
    override func removeObject(forKey defaultName: String) {
        // Refuse deletion explicitly, independently of Foundation routing its
        // implementation through set(nil). This is the exact failure boundary.
        if dropDraftIdentityWrites, defaultName == "reader.ruleSubscriptions.draftIdentity.v1" {
            rejectedDraftIdentityRemovals += 1; return
        }
        super.removeObject(forKey: defaultName)
    }
}

@MainActor
final class SubscriptionLifecycleService: ReaderRuleSubscriptionServing {
    enum Failure: Error { case forbidden, missingContinuation, teardown }
    struct Write { let operationID: String; let mutation: ReaderSubscriptionMutation }
    let subscription = ReaderSourceSubscription(id: 810, name: "Host lifetime DTO", url: "https://subscription-host-boundary.invalid/package.json",
        type: 0, customOrder: 0, autoUpdate: true, update: 0)
    private(set) var checks = 0
    private(set) var listReads = 0
    private(set) var writes: [Write] = []
    private(set) var savedBaselines: [ReaderSubscriptionBaseline?] = []
    private(set) var guardedSaveAttempts = 0
    var listedSubscriptions: [ReaderSourceSubscription]?
    var holdListReads = false
    var failNextListRead = false
    var pendingListReads: [CheckedContinuation<[ReaderSourceSubscription], Error>] = []
    var pendingListReadCount: Int { pendingListReads.count }
    var rejectApply = false
    var rejectSave = false
    var holdSaveReplies = false
    var pendingSaveReplies: [(ReaderSourceSubscription, CheckedContinuation<ReaderSourceSubscription, Error>)] = []
    var pendingSaveReplyCount: Int { pendingSaveReplies.count }
    var allowDelete = false
    var holdDeleteReplies = false
    var pendingDeleteReplies: [CheckedContinuation<Void, Error>] = []
    var pendingDeleteReplyCount: Int { pendingDeleteReplies.count }
    var pending: [Int: CheckedContinuation<ReaderSubscriptionPlan, Error>] = [:]
    func plan(_ nonce: String) -> ReaderSubscriptionPlan {
        .init(planId: "host-plan-" + nonce, subscriptionId: subscription.id, remoteDigest: String(repeating: "0", count: 64),
            expiresAt: Int64(Date().timeIntervalSince1970 * 1000) + 900_000,
            changes: [.init(sourceId: "host-change-a", name: "Host A", kind: "added"),
                      .init(sourceId: "host-change-b", name: "Host B", kind: "update")])
    }
    func ruleSubscriptions() async throws -> [ReaderSourceSubscription] {
        listReads += 1
        if failNextListRead { failNextListRead = false; throw Failure.forbidden }
        if holdListReads {
            return try await withCheckedThrowingContinuation { pendingListReads.append($0) }
        }
        return listedSubscriptions ?? [subscription]
    }
    func completeListRead(rows: [ReaderSourceSubscription]) throws {
        guard !pendingListReads.isEmpty else { throw Failure.missingContinuation }
        pendingListReads.removeFirst().resume(returning: rows)
    }
    func checkRuleSubscription(_ subscription: ReaderSourceSubscription) async throws -> ReaderSubscriptionPlan {
        let index = checks; checks += 1
        return try await withCheckedThrowingContinuation { pending[index] = $0 }
    }
    func completeCheck(_ index: Int, plan: ReaderSubscriptionPlan) throws {
        guard let continuation = pending.removeValue(forKey: index) else { throw Failure.missingContinuation }
        continuation.resume(returning: plan)
    }
    func saveRuleSubscription(_ subscription: ReaderSourceSubscription, operationID: String) async throws -> ReaderSourceSubscription {
        writes.append(.init(operationID: operationID, mutation: .save(subscription)))
        if holdSaveReplies {
            return try await withCheckedThrowingContinuation { pendingSaveReplies.append((subscription, $0)) }
        }
        throw ReaderLibraryError.operationPending(operationID)
    }
    func completeSaveReply() throws {
        guard !pendingSaveReplies.isEmpty else { throw Failure.missingContinuation }
        let (subscription, continuation) = pendingSaveReplies.removeFirst()
        continuation.resume(returning: subscription)
    }
    func saveRuleSubscription(_ subscription: ReaderSourceSubscription, baseline: ReaderSubscriptionBaseline?, operationID: String) async throws -> ReaderSourceSubscription {
        guardedSaveAttempts += 1
        let current = (listedSubscriptions ?? [self.subscription]).first { $0.id == subscription.id }
        guard let baseline, baseline == current.map(ReaderSubscriptionBaseline.existing) || baseline == .absent else { throw ReaderSubscriptionCheckChanged() }
        if rejectSave { throw ReaderSubscriptionCheckChanged() }
        savedBaselines.append(baseline)
        return try await saveRuleSubscription(subscription, operationID: operationID)
    }
    func deleteRuleSubscription(_ subscription: ReaderSourceSubscription, operationID: String) async throws {
        guard allowDelete else { XCTFail("Read lifetime must not delete subscriptions"); throw Failure.forbidden }
        writes.append(.init(operationID: operationID, mutation: .delete(subscription)))
        if holdDeleteReplies {
            return try await withCheckedThrowingContinuation { pendingDeleteReplies.append($0) }
        }
        throw ReaderLibraryError.operationPending(operationID)
    }
    func completeDeleteReply() throws {
        guard !pendingDeleteReplies.isEmpty else { throw Failure.missingContinuation }
        listedSubscriptions = []
        pendingDeleteReplies.removeFirst().resume(returning: ())
    }
    func applyRuleSubscription(_ plan: ReaderSubscriptionPlan, sourceIDs: [String], operationID: String) async throws -> ReaderSubscriptionApplied {
        writes.append(.init(operationID: operationID, mutation: .apply(plan, sourceIDs)))
        if rejectApply {
            // A controlled marker tests only the Panel's response to this typed
            // boundary; the actual Core method above proves production provenance.
            throw ReaderSubscriptionPreviewRejected(operationID: operationID, planID: plan.planId,
                originalError: .core(code: "INVALID_PARAMS", message: "Controlled original rejection", retryable: false, reason: nil))
        }
        throw ReaderLibraryError.operationPending(operationID)
    }
    func checkDueRuleSubscriptions() async -> [String] { XCTFail("The Panel must not start automatic checks"); return [] }
    func resumeRuleSubscriptionUpdates() async throws -> [ReaderSubscriptionApplied] { try forbidden("resumeRuleSubscriptionUpdates") }
    func release() {
        let values = Array(pending.values); pending.removeAll(); values.forEach { $0.resume(throwing: Failure.teardown) }
        let reads = pendingListReads; pendingListReads.removeAll(); reads.forEach { $0.resume(throwing: Failure.teardown) }
        let saves = pendingSaveReplies; pendingSaveReplies.removeAll(); saves.forEach { $0.1.resume(throwing: Failure.teardown) }
        let deletes = pendingDeleteReplies; pendingDeleteReplies.removeAll(); deletes.forEach { $0.resume(throwing: Failure.teardown) }
    }
    func forbidden<T>(_ name: String) throws -> T { XCTFail("Unselected boundary: " + name); throw Failure.forbidden }
    func listBooks() async throws -> [ReaderBook] { try forbidden("listBooks") }
    func importBook(at url: URL) async throws -> ReaderImportResult { try forbidden("importBook") }
    func chapters(for book: ReaderBook) async throws -> [ReaderChapter] { try forbidden("chapters") }
    func content(for book: ReaderBook, chapterIndex: UInt32) async throws -> ReaderChapterContent { try forbidden("content") }
    func progress(for book: ReaderBook) async throws -> ReaderProgressSnapshot { try forbidden("progress") }
    func saveProgress(for book: ReaderBook, content: ReaderChapterContent, scalarOffset: UInt64, expectedRevision: String?) async throws -> ReaderProgressSnapshot { try forbidden("saveProgress") }
    func flush() async throws { let _: Void = try forbidden("flush") }
    func close() async throws { let _: Void = try forbidden("close") }
    func pendingImports() async throws -> [ReaderPendingImport] { try forbidden("pendingImports") }
    func recoverPendingImports() async throws -> [ReaderPendingImport] { try forbidden("recoverPendingImports") }
    func onlineSources() async throws -> [ReaderOnlineSource] { try forbidden("onlineSources") }
    func importSources(_ data: Data, operationID: String) async throws -> [ReaderSourceImportItem] { try forbidden("importSources") }
    func validateSources(_ data: Data) async throws -> [ReaderSourceImportItem] { try forbidden("validateSources") }
    func exportSources(_ identities: [String]?) async throws -> Data { try forbidden("exportSources") }
    func updateSource(_ sourceID: String, enabled: Bool, operationID: String) async throws { let _: Void = try forbidden("updateSource") }
    func deleteSource(_ sourceID: String, operationID: String) async throws { let _: Void = try forbidden("deleteSource") }
    func searchSource(_ sourceID: String, keyword: String, page: Int) async throws -> ReaderSourceSearchResult { try forbidden("searchSource") }
    func onlineDetail(_ candidate: ReaderOnlineCandidate) async throws -> ReaderOnlineDetail { try forbidden("onlineDetail") }
    func refreshOnlineCatalog(for book: ReaderBook) async throws -> ReaderOnlineDetail { try forbidden("refreshOnlineCatalog") }
    func addOnlineBook(_ detail: ReaderOnlineDetail, chapterIndex: UInt32, operationID: String) async throws -> ReaderBook { try forbidden("addOnlineBook") }
    func onlineDiagnostic(_ sourceID: String, keyword: String) async throws -> Data { try forbidden("onlineDiagnostic") }
    func onlineFetch(_ url: URL) async throws -> Data { try forbidden("onlineFetch") }
    func onlineCommand(_ method: String, parameters: Data, operationID: String?) async throws -> Data { try forbidden("onlineCommand") }
    func prepareLogin(_ sourceID: String) async throws -> [HTTPCookie] { try forbidden("prepareLogin") }
    func completeLogin(_ sourceID: String, cookies: [HTTPCookie], originalCookies: [HTTPCookie]) async throws { let _: Void = try forbidden("completeLogin") }
}
