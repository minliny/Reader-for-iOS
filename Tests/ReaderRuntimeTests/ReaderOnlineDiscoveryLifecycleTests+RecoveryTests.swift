import Combine
import Foundation
import XCTest
import UIKit
import SwiftUI
@testable import Reader

/// Controlled protocol continuations test only the Host's discovery lifetime.
/// These DTO identities are not a book/source fixture or real network evidence.
@MainActor
extension ReaderOnlineDiscoveryLifecycleTests {
    func testResearchCandidateTimingRequiresExactCurrentIdentityAcrossReturns() async throws {
        let service = DiscoveryControlledService()
        let state = ReaderOnlineWorkspaceModel()
        defer { state.retireCachedDiscovery(); service.releaseAll() }
        state.service = service
        state.sources = DiscoveryControlledService.sources(2)
        state.query = "candidate timing ownership"
        let presentation = UUID(); state.activateDiscoveryPresentation(presentation)
        let firstSource = state.sources[0].id, secondSource = state.sources[1].id
        let old = ReaderOnlineCandidate(sourceId: firstSource, bookId: "shared-book", title: "Original candidate")
        let other = ReaderOnlineCandidate(sourceId: secondSource, bookId: old.bookId, title: old.title)
        let replacement = ReaderOnlineCandidate(sourceId: firstSource, bookId: "replacement-book", title: old.title)

        func waitForSearches(_ count: Int) async {
            let entered = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in service.searchCalls.count == count }, object: nil)
            await fulfillment(of: [entered], timeout: 2)
        }
        func complete(_ sourceID: String, from start: Int, books: [ReaderOnlineCandidate], elapsed: Int) throws {
            let index = try XCTUnwrap(service.searchCalls.indices.dropFirst(start).first { service.searchCalls[$0].sourceID == sourceID })
            try service.completeSearch(index, books: books, elapsedMilliseconds: elapsed)
        }
        func waitForSettlement() async {
            let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in !state.searching }, object: nil)
            await fulfillment(of: [settled], timeout: 2)
        }

        state.search(); await waitForSearches(2)
        try complete(firstSource, from: 0, books: [old], elapsed: 17)
        try complete(secondSource, from: 0, books: [other], elapsed: 23)
        await waitForSettlement()
        XCTAssertEqual(state.candidateElapsedMilliseconds(old), 17)
        XCTAssertEqual(state.candidateElapsedMilliseconds(other), 23)
        XCTAssertNil(state.candidateSearchStatus(old))
        state.scrollAnchor = old.id

        state.researchCandidates(); await waitForSearches(4)
        XCTAssertTrue(state.results.contains(old))
        XCTAssertEqual(state.scrollAnchor, old.id)
        XCTAssertNil(state.candidateElapsedMilliseconds(old))
        XCTAssertEqual(state.candidateSearchStatus(old), "上次候选 · 本次搜索中")
        try complete(firstSource, from: 2, books: [replacement], elapsed: 91)
        try complete(secondSource, from: 2, books: [other], elapsed: 92)
        await waitForSettlement()
        XCTAssertEqual(state.timings[firstSource], 91, "The source really completed this generation")
        XCTAssertNil(state.candidateElapsedMilliseconds(old), "An absent retained candidate cannot inherit its source's newer request timing")
        XCTAssertEqual(state.candidateSearchStatus(old), "上次候选 · 本次未确认")
        XCTAssertEqual(state.candidateElapsedMilliseconds(replacement), 91)
        XCTAssertNil(state.candidateSearchStatus(replacement))
        XCTAssertEqual(state.candidateElapsedMilliseconds(other), 92, "The same book ID from another source is a different candidate")

        let beforeReturn = DiscoverySnapshot(state)
        state.showDetail(old)
        XCTAssertEqual(state.selected?.id, old.id)
        state.closeDetail()
        XCTAssertEqual(DiscoverySnapshot(state), beforeReturn)
        state.retireDiscoveryPresentation(presentation)
        state.activateDiscoveryPresentation(UUID())
        XCTAssertEqual(DiscoverySnapshot(state), beforeReturn)
        XCTAssertNil(state.candidateElapsedMilliseconds(old))
        XCTAssertEqual(state.candidateElapsedMilliseconds(replacement), 91)

        state.researchCandidates(); await waitForSearches(6)
        try complete(firstSource, from: 4, books: [], elapsed: 101)
        try complete(secondSource, from: 4, books: [], elapsed: 102)
        await waitForSettlement()
        XCTAssertTrue(state.currentResultIDs.isEmpty)
        XCTAssertEqual(state.results, beforeReturn.results, "A confirmed empty retry retains the earlier candidates with explicit ownership")
        for candidate in state.results {
            XCTAssertNil(state.candidateElapsedMilliseconds(candidate))
            XCTAssertEqual(state.candidateSearchStatus(candidate), "上次候选 · 本次未确认")
        }
        XCTAssertEqual(state.query, beforeReturn.query)
        XCTAssertEqual(state.scrollAnchor, beforeReturn.scrollAnchor)
        XCTAssertTrue(service.writeCalls.isEmpty)
    }

    // Controlled continuations below establish only Host owner boundaries.
    // They do not represent source availability, HTTP failures or device acceptance.
    func testRecoveryRetriesOnlyIncompleteSourcesAndKeepsSuccessfulFactsOwnerBoundary() async throws {
        let service = DiscoveryControlledService()
        let state = ReaderOnlineWorkspaceModel()
        let trace = RecoverySearchTraceCapture()
        defer { state.retireCachedDiscovery(); service.releaseAll() }
        state.service = service; state.sources = DiscoveryControlledService.sources(4)
        state.query = "recovery owner boundary"
        state.searchTraceSink = { trace.receive($0) }
        let sourceIDs = state.sources.map(\.id)
        let candidate = ReaderOnlineCandidate(sourceId: sourceIDs[0], bookId: "retained-identity", title: "Host candidate identity")
        func waitFor(_ condition: @escaping () -> Bool) async {
            let reached = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
            await fulfillment(of: [reached], timeout: 2)
        }
        func call(_ sourceID: String, from start: Int) throws -> Int {
            try XCTUnwrap(service.searchCalls.indices.dropFirst(start).first { service.searchCalls[$0].sourceID == sourceID })
        }

        state.search()
        await waitFor { service.searchCalls.count == 4 }
        try service.completeSearch(call(sourceIDs[0], from: 0), books: [candidate], elapsedMilliseconds: 17)
        try service.completeSearch(call(sourceIDs[1], from: 0), books: [], elapsedMilliseconds: 23)
        try service.failSearch(call(sourceIDs[2], from: 0))
        await waitFor { state.timings.count == 2 && state.failures.count == 1 }
        state.scrollAnchor = candidate.id
        state.stop()
        state.retryIncompleteSources()
        await waitFor { service.searchCalls.count == 6 }

        XCTAssertEqual(Set(service.searchCalls.dropFirst(4).map(\.sourceID)), Set(sourceIDs.suffix(2)))
        XCTAssertEqual(state.results, [candidate])
        XCTAssertEqual(state.scrollAnchor, candidate.id)
        XCTAssertEqual(state.currentResultIDs, [candidate.id])
        XCTAssertEqual(state.timings, [sourceIDs[0]: 17, sourceIDs[1]: 23], "Confirmed empty sources are successful buckets too")
        XCTAssertNil(state.candidateSearchStatus(candidate))
        XCTAssertEqual(state.searchSourceCount, 4)
        XCTAssertTrue(state.failures.isEmpty)
        try service.completeSearch(call(sourceIDs[3], from: 0), elapsedMilliseconds: 99)
        try service.completeSearch(call(sourceIDs[2], from: 4), elapsedMilliseconds: 91)
        try service.completeSearch(call(sourceIDs[3], from: 4), elapsedMilliseconds: 92)
        await waitFor { !state.searching }
        XCTAssertEqual(state.candidateElapsedMilliseconds(candidate), 17)
        XCTAssertEqual(state.results.count, 3, "The stopped generation cannot publish its late candidate")
        let generations = trace.events.filter { $0.stage == .generationStarted }
        XCTAssertEqual(generations.map(\.count), [4, 2])
        let recoveryID = try XCTUnwrap(generations.last?.searchID)
        let recoveryEvents = trace.events.filter { $0.searchID == recoveryID }
        XCTAssertEqual(Set(recoveryEvents.filter { $0.stage == .sourceAttemptStarted }.compactMap(\.sourceOrdinal)), [1, 2])
        XCTAssertEqual(recoveryEvents.filter { $0.stage == .sourceResultApplied }.count, 2)
        XCTAssertEqual(Set(recoveryEvents.filter { $0.stage == .sourceResultApplied }.compactMap(\.durationMilliseconds)), [91, 92], "Retained timings must not masquerade as new request observations")
        state.retryIncompleteSources()
        XCTAssertFalse(state.searching)
        XCTAssertEqual(service.searchCalls.count, 6, "A fully completed recovery has no remaining requests")
        XCTAssertEqual(trace.events.filter { $0.stage == .generationStarted }.count, 2, "Reused successes do not create an empty request generation")
        XCTAssertTrue(service.writeCalls.isEmpty)
    }

    func testRecoveryInvalidatesChangedRegistryAndExactKeywordOwnerBoundary() async throws {
        let service = DiscoveryControlledService()
        let state = ReaderOnlineWorkspaceModel()
        defer { state.retireCachedDiscovery(); service.releaseAll() }
        state.service = service; state.sources = DiscoveryControlledService.sources(4)
        state.query = "Caf\u{00E9}"
        let original = state.sources
        func waitFor(_ condition: @escaping () -> Bool) async {
            let reached = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
            await fulfillment(of: [reached], timeout: 2)
        }
        func changed(_ source: ReaderOnlineSource, enabled: Bool = true, version: String) -> ReaderOnlineSource {
            .init(sourceId: source.id, name: source.name, baseURL: source.baseURL, enabled: enabled,
                  version: version, group: source.group, definition: source.definition)
        }
        state.search(); await waitFor { service.searchCalls.count == 4 }
        try service.completeRemainingSearches()
        await waitFor { !state.searching }
        let retained = try XCTUnwrap(state.results.first { $0.sourceId == original[0].id })
        let invalidated = try XCTUnwrap(state.results.first { $0.sourceId == original[1].id })
        let retainedTiming = try XCTUnwrap(state.timings[retained.sourceId])
        state.scrollAnchor = invalidated.id
        let added = ReaderOnlineSource(sourceId: "added-recovery-owner", name: "Added owner identity", baseURL: "",
                                       enabled: true, version: "contract-1", group: "", definition: Data())
        state.sources = [original[0], changed(original[1], version: "contract-2"),
                         changed(original[2], enabled: false, version: original[2].version), added]
        state.retryIncompleteSources()
        await waitFor { service.searchCalls.count == 6 }
        XCTAssertEqual(Set(service.searchCalls.dropFirst(4).map(\.sourceID)), [original[1].id, added.id])
        XCTAssertEqual(state.results, [retained], "Changed, disabled and deleted source rows are invalidated")
        XCTAssertEqual(state.currentResultIDs, [retained.id])
        XCTAssertEqual(state.timings, [retained.sourceId: retainedTiming])
        XCTAssertNil(state.scrollAnchor)
        XCTAssertEqual(state.searchSourceCount, 3)
        try service.completeRemainingSearches()
        await waitFor { !state.searching }

        let originalKeyword = state.query
        state.query = "Cafe\u{0301}"
        XCTAssertEqual(state.query, originalKeyword, "Swift text equality alone merges these distinct request bytes")
        XCTAssertNotEqual(Data(state.query.utf8), Data(originalKeyword.utf8))
        state.retryIncompleteSources()
        await waitFor { service.searchCalls.count == 9 }
        XCTAssertEqual(Set(service.searchCalls.dropFirst(6).map(\.sourceID)), [original[0].id, original[1].id, added.id])
        XCTAssertTrue(state.results.isEmpty, "Only the exact keyword can retain successful buckets")
        XCTAssertTrue(state.currentResultIDs.isEmpty)
        XCTAssertTrue(state.timings.isEmpty)
        XCTAssertEqual(state.searchSourceCount, 3)
        state.sources = []
        XCTAssertEqual(state.searchSourceCount, 3, "A later registry observation cannot alter the active run's denominator")
        state.stop()
        XCTAssertTrue(service.writeCalls.isEmpty)
    }

    func testRetiredProductionWorkspaceIgnoresOpportunityAndDrainsLateSourceRefresh() async throws {
        let service = DiscoveryControlledService()
        let gate = DiscoverySubscriptionOpportunityGate()
        let scheduler = ReaderRuleSubscriptionScheduler(checkDue: { try await gate.check() })
        let state = ReaderOnlineWorkspaceModel()
        state.query = "retained query"; state.sourceFilter = "retained filter"
        let initial = expectation(description: "Production Workspace initial read")
        let refresh = expectation(description: "Opportunity started the production read owner")
        service.onSourcesEntered = { index in
            if index == 0 { initial.fulfill() }
            else if index == 1 { refresh.fulfill() }
            else { XCTFail("A retired Workspace must not issue another source read") }
        }
        let mount = try mountSubscriptionWorkspace(state: state, service: service, scheduler: scheduler)
        defer { mount.unmount(); state.retireCachedDiscovery(); service.releaseAll(); gate.release() }
        await fulfillment(of: [initial], timeout: 3)
        try service.completeSources(0, with: .success(DiscoveryControlledService.sources(1)))
        let initialValue = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in state.sources.count == 1 }, object: nil)
        await fulfillment(of: [initialValue], timeout: 3)
        let before = DiscoverySnapshot(state)
        var revisions = 0
        let opportunityObservation = scheduler.$completedOpportunityRevision.dropFirst().sink { _ in revisions += 1 }
        defer { opportunityObservation.cancel() }
        let entered = expectation(description: "First finite opportunity entered")
        gate.onEntered = { entered.fulfill() }
        let opportunity = Task { await scheduler.foregroundOpportunity() }
        defer { opportunity.cancel() }
        await fulfillment(of: [entered], timeout: 2)
        // Cancellation after entry cannot imply that no ACK was committed.
        // This gate returns no ACK; it exercises only completion invalidation.
        opportunity.cancel()
        gate.complete(); await opportunity.value
        await fulfillment(of: [refresh], timeout: 3)
        XCTAssertEqual(revisions, 1, "A finite check returning after cancellation still invalidates the source projection")

        let cancelled = expectation(description: "Production disappearance cancelled the original refresh read")
        service.onSourcesCancelled = { index in if index == 1 { cancelled.fulfill() } }
        let unexpectedPublication = expectation(description: "Retired list cannot publish a late value")
        unexpectedPublication.isInverted = true
        let observation = state.$sources.dropFirst().sink { _ in unexpectedPublication.fulfill() }
        defer { observation.cancel() }
        mount.unmount()
        await fulfillment(of: [cancelled], timeout: 3)
        try service.completeSources(1, with: .success(DiscoveryControlledService.sources(2)))
        let enteredAgain = expectation(description: "A later opportunity is independent of the retired UI")
        gate.onEntered = { enteredAgain.fulfill() }
        let later = Task { await scheduler.foregroundOpportunity() }
        defer { later.cancel() }
        await fulfillment(of: [enteredAgain], timeout: 2)
        gate.complete(); await later.value
        XCTAssertEqual(revisions, 2)
        await fulfillment(of: [unexpectedPublication], timeout: 0.3)
        XCTAssertEqual(DiscoverySnapshot(state), before)
        XCTAssertEqual(service.sourceReadCount, 2)
        XCTAssertEqual(service.cancelledSources, [1])
        XCTAssertTrue(service.searchCalls.isEmpty); XCTAssertTrue(service.writeCalls.isEmpty)
    }

    func mountSubscriptionWorkspace(state: ReaderOnlineWorkspaceModel,
                                             service: DiscoveryControlledService,
                                             scheduler: ReaderRuleSubscriptionScheduler) throws
        -> (unmount: @MainActor () -> Void, host: UIHostingController<ReaderOnlineWorkspace>) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = try XCTUnwrap(scenes.flatMap(\.windows).first {
            $0.isKeyWindow && !$0.isHidden && $0.windowLevel == .normal
        }, "This Host wiring method requires the real foreground test App window")
        var parent = try XCTUnwrap(window.rootViewController)
        while let presented = parent.presentedViewController { parent = presented }
        let domain = "ReaderSubscriptionRefresh-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        let model = ReaderApplicationModel(service: service)
        let preferences = ReaderPreferences(defaults: defaults)
        let host = UIHostingController(rootView: ReaderOnlineWorkspace(model: model, preferences: preferences,
            close: {}, state: state, subscriptionScheduler: scheduler))
        parent.addChild(host)
        host.view.frame = parent.view.bounds; host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.beginAppearanceTransition(true, animated: false)
        parent.view.addSubview(host.view); host.didMove(toParent: parent)
        host.endAppearanceTransition(); host.view.layoutIfNeeded()
        XCTAssertTrue(host.view.window === window)
        let unmount: @MainActor () -> Void = {
            guard host.parent != nil else { return }
            host.beginAppearanceTransition(false, animated: false)
            host.willMove(toParent: nil); host.view.removeFromSuperview(); host.removeFromParent()
            host.endAppearanceTransition()
            defaults.removePersistentDomain(forName: domain)
        }
        return (unmount, host)
    }

}
