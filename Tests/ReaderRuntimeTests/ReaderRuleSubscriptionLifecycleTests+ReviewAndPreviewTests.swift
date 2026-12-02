import Combine
import BackgroundTasks
import CryptoKit
import Foundation
import SwiftUI
import UIKit
import XCTest
@testable import Reader

/// Controlled DTOs exercise Host lifetime/ownership and Core metadata lineage. They are not
/// Core books, real source packages, HTTP responses or subscription acceptance.
@MainActor
extension ReaderRuleSubscriptionLifecycleTests {
    func testGuardedSavePreservesCurrentUpdateAndRejectsChangedBaselineConfiguration() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("ReaderSubscriptionSaveBaseline-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let service = try ReaderLibraryService(storageURL: root.appendingPathComponent("Core"), sourceURL: root.appendingPathComponent("Sources"))
        let original = SubscriptionLifecycleService().subscription
        func value(_ field: Int, update: Int64 = 4000) -> ReaderSourceSubscription {
            .init(id: original.id, name: field == 0 ? "Other name" : original.name,
                url: field == 1 ? original.url + "?changed=1" : original.url,
                type: field == 2 ? 1 : original.type, customOrder: field == 3 ? 1 : original.customOrder,
                autoUpdate: field == 4 ? !original.autoUpdate : original.autoUpdate, update: update)
        }
        do {
            for field in 0..<5 {
                let current = value(field)
                _ = try await service.saveRuleSubscription(current, operationID: UUID().uuidString)
                let rejectedID = UUID().uuidString
                do {
                    _ = try await service.saveRuleSubscription(original, baseline: .existing(original), operationID: rejectedID)
                    XCTFail("A stale original configuration must not replace the current row")
                } catch is ReaderSubscriptionCheckChanged { }
                let rows = try await service.ruleSubscriptions()
                XCTAssertEqual(rows, [current])
                let record = try await service.existingCoreParameters(operationID: rejectedID, method: "rules.mutation.apply")
                XCTAssertNil(record, "A baseline conflict is rejected before allocating a Core write")
            }
            let current = value(-1)
            _ = try await service.saveRuleSubscription(current, operationID: UUID().uuidString)
            let desired = ReaderSourceSubscription(id: original.id, name: "Retained user name", url: original.url,
                type: original.type, customOrder: 7, autoUpdate: false, update: original.update)
            let saved = try await service.saveRuleSubscription(desired, baseline: .existing(original), operationID: UUID().uuidString)
            XCTAssertTrue(saved.hasSameConfiguration(as: desired))
            XCTAssertEqual(saved.update, current.update, "A retained draft cannot roll back Core's newer update clock")

            let missingOrAbsent: [ReaderSubscriptionBaseline?] = [.absent, nil]
            for baseline in missingOrAbsent {
                do {
                    _ = try await service.saveRuleSubscription(desired, baseline: baseline, operationID: UUID().uuidString)
                    XCTFail("An existing row cannot be treated as new or silently adopt a missing baseline")
                } catch is ReaderSubscriptionCheckChanged { }
            }
            let fresh = ReaderSourceSubscription(id: original.id + 1, name: original.name, url: original.url,
                type: 0, customOrder: 0, autoUpdate: false, update: 9000)
            let added = try await service.saveRuleSubscription(fresh, baseline: .absent, operationID: UUID().uuidString)
            XCTAssertEqual(added.update, 0, "A new editor cannot invent an acknowledged update timestamp")
            try await service.close()
        } catch { try? await service.close(); throw error }
    }

    func testCapturedSaveSequenceRejectsInterveningConfigurationAndABAWithoutReplacingCurrentRow() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("ReaderSubscriptionSaveSequence-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let service = try ReaderLibraryService(storageURL: root.appendingPathComponent("Core"), sourceURL: root.appendingPathComponent("Sources"))
        let original = SubscriptionLifecycleService().subscription
        let changed = ReaderSourceSubscription(id: original.id, name: original.name, url: original.url + "?new=1",
            type: original.type, customOrder: original.customOrder, autoUpdate: original.autoUpdate, update: 5000)
        let desired = ReaderSourceSubscription(id: original.id, name: "Draft name", url: original.url,
            type: original.type, customOrder: original.customOrder, autoUpdate: original.autoUpdate, update: 0)
        do {
            for aba in [false, true] {
                _ = try await service.saveRuleSubscription(original, operationID: UUID().uuidString)
                let prepared = try await service.prepareRuleSubscriptionSave(desired, baseline: .existing(original))
                _ = try await service.saveRuleSubscription(changed, operationID: UUID().uuidString)
                if aba { _ = try await service.saveRuleSubscription(original, operationID: UUID().uuidString) }
                let parameters = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(prepared.subscription)) as? [String: Any])
                do {
                    // This is the production dispatch boundary after its final
                    // awaited head read. The captured sequence must not rebase.
                    _ = try await service.rulesMutation("rule-sub.put", parameters,
                        operationID: UUID().uuidString, nextSequence: prepared.nextSequence)
                    XCTFail("Core must reject an intervening write, including A -> B -> A")
                } catch ReaderLibraryError.core(let code, _, _, let reason) {
                    XCTAssertEqual(code, "INVALID_PARAMS"); XCTAssertEqual(reason, "rules_mutation_rejected")
                }
                let rows = try await service.ruleSubscriptions()
                XCTAssertEqual(rows, [aba ? original : changed])
                let pending = try await service.pendingCoreCommands()
                XCTAssertTrue(pending.isEmpty)
            }
            try await service.close()
        } catch { try? await service.close(); throw error }
    }

    func testColdAcceptedSaveReusesOriginalWrapperAndUpdateWithoutBaselineReadOrRedispatch() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("ReaderSubscriptionSaveReplay-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = root.appendingPathComponent("Core"), sources = root.appendingPathComponent("Sources")
        var gate = try StagingCoreGate(storage: storage)
        defer { gate.release(); gate.destroy() }
        var service = try ReaderLibraryService(storageURL: storage, sourceURL: sources, client: gate, timing: gate.timing)
        let original = SubscriptionLifecycleService().subscription
        let current = ReaderSourceSubscription(id: original.id, name: original.name, url: original.url,
            type: original.type, customOrder: original.customOrder, autoUpdate: original.autoUpdate, update: 6000)
        let desired = ReaderSourceSubscription(id: original.id, name: "Accepted user edit", url: original.url,
            type: original.type, customOrder: original.customOrder, autoUpdate: original.autoUpdate, update: 0)
        let operationID = UUID().uuidString
        _ = try await service.saveRuleSubscription(current, operationID: UUID().uuidString)
        gate.hold("rules.mutation.apply", advanceObserverDeadline: true)
        do {
            _ = try await service.saveRuleSubscription(desired, baseline: .existing(original), operationID: operationID)
            XCTFail("The real original Core terminal is held")
        } catch ReaderLibraryError.operationPending(_) { }
        let originalParameters = try await service.existingCoreParameters(operationID: operationID, method: "rules.mutation.apply")
        let frozen = try XCTUnwrap(originalParameters)
        let bytes = try JSONSerialization.data(withJSONObject: frozen, options: [.sortedKeys])
        gate.destroy()
        gate = try StagingCoreGate(storage: storage)
        service = try ReaderLibraryService(storageURL: storage, sourceURL: sources, client: gate, timing: gate.timing)
        do {
            // An accepted legacy Host intent may lack baseline metadata. Only
            // its exact pre-existing journal is eligible for this recovery.
            let recovered = try await service.saveRuleSubscription(desired, baseline: nil, operationID: operationID)
            XCTAssertTrue(recovered.hasSameConfiguration(as: desired)); XCTAssertEqual(recovered.update, current.update)
            XCTAssertEqual(gate.count("rule-sub.list"), 0, "Accepted retry must not fetch a new row or rebase its parameters")
            XCTAssertEqual(gate.count("rules.mutation.apply"), 0, "Consume the original receipt without another write")
            let retainedParameters = try await service.existingCoreParameters(operationID: operationID, method: "rules.mutation.apply")
            let retained = try XCTUnwrap(retainedParameters)
            XCTAssertEqual(try JSONSerialization.data(withJSONObject: retained, options: [.sortedKeys]), bytes)
            let pending = try await service.pendingCoreCommands()
            XCTAssertTrue(pending.isEmpty)
            try await service.close()
        } catch { try? await service.close(); throw error }
    }

    func testProductionPanelInvalidatesRetainedPreviewWithoutAutomaticCheckOrWrite() async throws {
        let service = SubscriptionLifecycleService()
        let domain = "ReaderSubscriptionLifecycle-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain); service.release() }
        let state = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
        let scheduler = ReaderRuleSubscriptionScheduler(checkDue: { ["Controlled partial opportunity failure"] })
        let mount = try mountPanel(state: state, scheduler: scheduler)
        defer { mount.unmount() }
        await waitUntil("Production Panel activated", { state.loaded && state.canCheckPreview })

        state.check(service.subscription)
        await waitUntil("Explicit original check entered", { service.checks == 1 })
        let first = service.plan("first")
        try service.completeCheck(0, plan: first)
        await waitUntil("Original preview published", { state.plan == first })
        state.selectedSourceIDs = [first.changes[0].sourceId]
        let originalSelection = state.selectedSourceIDs
        let readsBeforeOpportunity = service.listReads
        await scheduler.foregroundOpportunity()
        await waitUntil("Production completion observer invalidated the original preview and refreshed the current subscription projection", {
            state.previewInvalidation != nil && service.listReads == readsBeforeOpportunity + 1 && !state.loading
        })
        XCTAssertEqual(state.plan, first); XCTAssertEqual(state.selectedSourceIDs, originalSelection)
        XCTAssertFalse(state.canApplyPreview); XCTAssertEqual(service.checks, 1)
        state.applySelection()
        XCTAssertTrue(service.writes.isEmpty, "Invalidation must not create or retry an apply")

        // Only this explicit user-action entry obtains another preview.
        state.check(service.subscription)
        await waitUntil("Explicit recheck entered", { service.checks == 2 })
        let second = service.plan("second")
        try service.completeCheck(1, plan: second)
        await waitUntil("User-requested preview published", { state.plan == second && state.canApplyPreview })
        XCTAssertNil(state.previewInvalidation); XCTAssertTrue(service.writes.isEmpty)
        state.selectedSourceIDs = [second.changes[1].sourceId]
        let secondSelection = state.selectedSourceIDs
        service.rejectApply = true
        // This test-only owner fact is controlled. The separate real Core method
        // proves where production can construct the exact-receipt marker.
        state.actions.pendingChecker = { _ in false }
        state.applySelection()
        await waitUntil("Confirmed rejection retired only the read preview", {
            state.previewInvalidation != nil && !state.actions.busy && !state.actions.hasPending
        })
        XCTAssertEqual(service.writes.count, 1)
        XCTAssertEqual(state.plan, second); XCTAssertEqual(state.selectedSourceIDs, secondSelection)
        XCTAssertFalse(state.canApplyPreview); XCTAssertNil(state.pendingIntent)
        state.applySelection()
        XCTAssertEqual(service.writes.count, 1, "A rejected old preview cannot repeatedly allocate new operations")

        state.check(service.subscription)
        await waitUntil("Third explicit check entered before scene suspension", { service.checks == 3 })
        let late = service.plan("late")
        mount.setPhase(.inactive)
        await waitUntil("Actual Panel scene observer retired only the pending read", {
            state.previewInvalidation != nil && !state.canCheckPreview && state.checkingID == nil
        })
        let unexpected = expectation(description: "Cancelled check cannot publish a late preview")
        unexpected.isInverted = true
        let observation = state.$plan.dropFirst().sink { value in if value != nil { unexpected.fulfill() } }
        defer { observation.cancel() }
        try service.completeCheck(2, plan: late)
        mount.setPhase(.active)
        await waitUntil("Foreground restores only the explicit check action", { state.canCheckPreview })
        await fulfillment(of: [unexpected], timeout: 0.3)
        XCTAssertNil(state.plan); XCTAssertNotNil(state.previewInvalidation)
        XCTAssertEqual(service.checks, 3); XCTAssertEqual(service.writes.count, 1)
    }

    func testConfigurationConflictRetiresOldPreviewBeforeSaveCanSettle() async throws {
        let service = SubscriptionLifecycleService()
        let domain = "ReaderSubscriptionConfigurationConflict-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain); service.release() }
        let state = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
        let scheduler = ReaderRuleSubscriptionScheduler(checkDue: { [] })
        let mount = try mountPanel(state: state, scheduler: scheduler)
        defer { mount.unmount() }
        await waitUntil("Production Panel active before configuration conflict", { state.loaded && state.canCheckPreview })

        state.check(service.subscription)
        await waitUntil("Preview check entered", { service.checks == 1 })
        let plan = service.plan("before-save-conflict")
        try service.completeCheck(0, plan: plan)
        await waitUntil("Preview published", { state.plan == plan && state.canApplyPreview })

        var draft = ReaderSubscriptionDraft(service.subscription)
        draft.name = "Changed after preview"
        state.draft = draft
        state.editorPresented = true
        service.rejectSave = true
        state.actions.pendingChecker = { [weak state] operationID in
            // This fixture rejects before dispatch. Match that fact to the
            // accepted Host intent before reporting its write as absent.
            guard state?.pendingIntent?.operationID == operationID,
                  service.guardedSaveAttempts == 1, service.writes.isEmpty else { return nil }
            return false
        }
        state.saveDraft()

        await waitUntil("Save conflict settled", {
            state.draftFailure != nil && !state.actions.busy && !state.actions.hasPending
        })
        XCTAssertEqual(state.plan, plan, "The old plan remains inspectable")
        XCTAssertNotNil(state.previewInvalidation)
        XCTAssertFalse(state.canApplyPreview, "A configuration conflict must retire the old plan")
        XCTAssertEqual(service.guardedSaveAttempts, 1)
        XCTAssertTrue(service.writes.isEmpty, "The controlled conflict rejects before allocating a write")
        XCTAssertEqual(state.draft.name, "Changed after preview")
    }

    func testPreviewLifecycleDoesNotReplaceAcceptedSaveOrUnknownApplyIdentity() async throws {
        for isApply in [false, true] {
            let service = SubscriptionLifecycleService()
            let domain = "ReaderSubscriptionUnknown-" + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
            defer { defaults.removePersistentDomain(forName: domain); service.release() }
            let state = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
            let scheduler = ReaderRuleSubscriptionScheduler(checkDue: { [] })
            let mount = try mountPanel(state: state, scheduler: scheduler)
            defer { mount.unmount() }
            await waitUntil("Production Panel active for original intent", { state.loaded && state.canCheckPreview })
            if isApply {
                state.check(service.subscription)
                await waitUntil("Original apply preview check entered", { service.checks == 1 })
                let plan = service.plan("accepted")
                try service.completeCheck(0, plan: plan)
                await waitUntil("Original apply preview visible", { state.plan == plan })
                state.selectedSourceIDs = [plan.changes[0].sourceId]
                state.applySelection()
            } else {
                state.draft = ReaderSubscriptionDraft(service.subscription)
                state.saveDraft()
            }
            await waitUntil("Original write remains unknown in its actual action owner", {
                service.writes.count == 1 && state.actions.hasPending && !state.actions.busy
            })
            let original = try XCTUnwrap(state.pendingIntent)
            let frozenIntent = try encode(original)
            let frozenDraft = try encode(state.draft)
            let frozenSelection = state.selectedSourceIDs
            let frozenPlan = state.plan
            let originalHostJournal = defaults.data(forKey: "reader.ruleSubscriptions.intent.v1")
            XCTAssertEqual(state.actions.pendingOperationID, original.operationID)
            XCTAssertNotNil(state.actions.recovery)

            mount.setPhase(.inactive)
            await waitUntil("Scene inactivation observed", { !state.canCheckPreview })
            await scheduler.foregroundOpportunity()
            mount.setPhase(.active)
            mount.unmount()
            state.check(service.subscription); state.applySelection(); state.saveDraft()
            XCTAssertEqual(service.writes.count, 1, "Read lifetime signals cannot resend an unknown accepted write")
            XCTAssertEqual(service.checks, isApply ? 1 : 0)
            XCTAssertEqual(try encode(try XCTUnwrap(state.pendingIntent)), frozenIntent)
            XCTAssertEqual(try encode(state.draft), frozenDraft)
            XCTAssertEqual(state.plan, frozenPlan); XCTAssertEqual(state.selectedSourceIDs, frozenSelection)
            XCTAssertEqual(defaults.data(forKey: "reader.ruleSubscriptions.intent.v1"), originalHostJournal)
            XCTAssertEqual(state.actions.pendingOperationID, original.operationID)
            XCTAssertTrue(state.actions.hasPending); XCTAssertNotNil(state.actions.recovery)
            XCTAssertEqual(service.writes[0].operationID, original.operationID)
            XCTAssertEqual(try encode(service.writes[0].mutation), try encode(original.mutation))
        }
    }

    /// Uses the existing unmodified 5,606-byte Harmony Git source-package copy.
    /// No URL is fetched; this proves original Core receipt eligibility only,
    /// not an actual remotely published subscription update or native UI journey.
    func testOriginalSourcePackageCoreRejectionRequiresExactCompletedFrozenReceipt() async throws {
        let documents = try XCTUnwrap(FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first)
        let packageURL = documents.appendingPathComponent("Reader-real-sources.json")
        let package = try Data(contentsOf: packageURL)
        XCTAssertEqual(package.count, 5606)
        XCTAssertEqual(SHA256.hash(data: package).map { String(format: "%02x", $0) }.joined(),
            "f26fa3bd2c9928f8a40a374e5af09dd747a484ff5094f8baf19b880c6f8ea322")
        let originalJSON = try XCTUnwrap(String(data: package, encoding: .utf8))
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("ReaderOriginalSubscriptionReceipt-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let service = try ReaderLibraryService(storageURL: root.appendingPathComponent("Core"), sourceURL: root.appendingPathComponent("Sources"))
        do {
            let subscription = ReaderSourceSubscription(id: 941006, name: "Original source package receipt boundary",
                url: "https://shuyuan-api.yiove.com/import/book-source-collection/3d9f811b-0831-4203-9fcb-3e8020f8aa2d",
                type: 0, customOrder: 0, autoUpdate: false, update: 0)
            let saveID = UUID().uuidString
            _ = try await service.saveRuleSubscription(subscription, operationID: saveID)
            let params = try JSONSerialization.data(withJSONObject: ["subscriptionId": subscription.id, "remoteJson": originalJSON])
            let first = try JSONDecoder().decode(ReaderSubscriptionPlan.self,
                from: await service.performCoreCommand(method: "rule-sub.update.preview.v1", parameters: params))
            let second = try JSONDecoder().decode(ReaderSubscriptionPlan.self,
                from: await service.performCoreCommand(method: "rule-sub.update.preview.v1", parameters: params))
            XCTAssertNotEqual(first.planId, second.planId); XCTAssertEqual(first.remoteDigest, second.remoteDigest)
            let selected = [try XCTUnwrap(first.changes.first(where: \.safeToApply)).sourceId]
            let operationID = UUID().uuidString
            do {
                _ = try await service.applyRuleSubscription(first, sourceIDs: selected, operationID: operationID)
                XCTFail("Core must reject the original plan after its real single slot was replaced")
            } catch let rejection as ReaderSubscriptionPreviewRejected {
                XCTAssertEqual(rejection.operationID, operationID); XCTAssertEqual(rejection.planID, first.planId)
                let original = try await service.confirmedRuleSubscriptionRejection(operationID: operationID,
                    planID: first.planId, sourceIDs: selected)
                XCTAssertEqual(original, rejection.originalError)
                if case .core(let code, _, _, _) = rejection.originalError { XCTAssertEqual(code, "INVALID_PARAMS") }
                else { XCTFail("Only the exact original Core rejection may mark this preview") }
            }
            let wrongID = try await service.confirmedRuleSubscriptionRejection(operationID: UUID().uuidString,
                planID: first.planId, sourceIDs: selected)
            let wrongPlan = try await service.confirmedRuleSubscriptionRejection(operationID: operationID,
                planID: second.planId, sourceIDs: selected)
            let wrongSelection = try await service.confirmedRuleSubscriptionRejection(operationID: operationID,
                planID: first.planId, sourceIDs: [])
            let wrongMethod = try await service.confirmedRuleSubscriptionRejection(operationID: saveID,
                planID: first.planId, sourceIDs: selected)
            XCTAssertNil(wrongID); XCTAssertNil(wrongPlan); XCTAssertNil(wrongSelection); XCTAssertNil(wrongMethod)
            let sources = try await service.onlineSources()
            let subscriptions = try await service.ruleSubscriptions()
            let pending = try await service.pendingCoreCommands()
            XCTAssertTrue(sources.isEmpty); XCTAssertEqual(subscriptions, [subscription]); XCTAssertTrue(pending.isEmpty)
            XCTAssertEqual(try Data(contentsOf: packageURL), package)
            try await service.close()
        } catch { try? await service.close(); throw error }
    }

    func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }

    func waitUntil(_ message: String, _ predicate: @escaping () -> Bool) async {
        // The action often settled on the current or next main-actor turn.
        // Check that directly before XCTest's slower predicate polling; keep
        // the existing bounded waiter for real asynchronous work.
        if predicate() { return }
        for _ in 0..<16 {
            await Task.yield()
            if predicate() { return }
        }
        let condition = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in predicate() }, object: nil)
        await fulfillment(of: [condition], timeout: 3)
        XCTAssertTrue(predicate(), message)
    }

    final class PanelPhase: ObservableObject {
        @Published var value = ScenePhase.active
    }

    struct PanelHost: View {
        @ObservedObject var phase: PanelPhase
        let state: ReaderRuleSubscriptionPanelModel
        let scheduler: ReaderRuleSubscriptionScheduler

        var body: some View {
            ReaderRuleSubscriptionPanel(state: state, subscriptionScheduler: scheduler)
                .environment(\.scenePhase, phase.value)
        }
    }

    func mountPanel(state: ReaderRuleSubscriptionPanelModel, scheduler: ReaderRuleSubscriptionScheduler) throws
        -> (setPhase: @MainActor (ScenePhase) -> Void, unmount: @MainActor () -> Void) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let previousKeyWindow = try XCTUnwrap(scenes.flatMap(\.windows).first {
            $0.isKeyWindow && !$0.isHidden && $0.windowLevel == .normal
        }, "This Host method requires the actual foreground test App window")
        let scene = try XCTUnwrap(previousKeyWindow.windowScene)
        let phase = PanelPhase()
        let host = UIHostingController(rootView: PanelHost(phase: phase, state: state, scheduler: scheduler))
        let window = UIWindow(windowScene: scene)
        window.frame = scene.coordinateSpace.bounds
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.layoutIfNeeded()
        XCTAssertTrue(host.view.window === window)
        return ({ phase.value = $0 }, {
            guard window.rootViewController === host else { return }
            window.isHidden = true
            window.rootViewController = nil
            previousKeyWindow.makeKey()
        })
    }
}
