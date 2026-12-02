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
final class ReaderRuleSubscriptionLifecycleTests: XCTestCase {
    #if DEBUG
    func testPhysicalIsolatedUnitHostRejectsSharedProductionLibrary() async throws {
        guard ReaderIsolatedUnitTestLaunch.isRequested else {
            throw XCTSkip("This method requires the explicitly selected physical isolated unit-test host")
        }
        guard ReaderIsolatedUnitTestLaunch.isAdmitted else {
            XCTFail("The requested isolated unit-test host failed its physical identity or input checks")
            return
        }
        XCTAssertTrue(ReaderNativeCleanupLaunch.backgroundHandlerRegistered,
                      "The isolated host must reject any delivered background opportunity")
        do {
            _ = try await ReaderAppRuntimeStore.shared.library()
            XCTFail("The isolated unit host must not open the shared production library")
        } catch ReaderLibraryError.invalidResponse(let message) {
            XCTAssertEqual(message, "An isolated test launch cannot open the shared App library")
        }
    }
    #endif

    func testAutomaticSubscriptionDueCheckHandlesTimestampExtremesAndDisabledRows() {
        let day: Int64 = 86_400_000
        let now: Int64 = 1_800_000_000_000
        let threshold: Int64 = 1_799_913_600_000
        let highestThreshold: Int64 = 9_223_372_036_768_375_807
        let scenarios: [(now: Int64, update: Int64, due: Bool, label: String)] = [
            (now, .min, true, "oldest imported timestamp"),
            (now, .max, false, "latest imported timestamp"),
            (now, now + 1, false, "future timestamp"),
            (now, now, false, "current timestamp"),
            (now, threshold - 1, true, "just before threshold"),
            (now, threshold, true, "exactly one day old"),
            (now, threshold + 1, false, "just after threshold"),
            (.min, .min, false, "minimum now has no representable due timestamp"),
            (.min, .max, false, "minimum now with maximum update"),
            (.min + day - 1, .min, false, "threshold still below representable range"),
            (.min + day, .min, true, "first representable threshold"),
            (.min + day, .min + 1, false, "one tick after first threshold"),
            (.max, .min, true, "maximum now with minimum update"),
            (.max, .max, false, "maximum now with current update"),
            (.max, highestThreshold - 1, true, "before maximum-now threshold"),
            (.max, highestThreshold, true, "maximum-now exact threshold"),
            (.max, highestThreshold + 1, false, "after maximum-now threshold"),
            (0, -day, true, "epoch exact threshold"),
            (0, -day + 1, false, "epoch after threshold")
        ]
        let original = SubscriptionLifecycleService().subscription
        for enabled in [true, false] {
            for scenario in scenarios {
                let value = ReaderSourceSubscription(id: original.id, name: original.name, url: original.url,
                    type: original.type, customOrder: original.customOrder, autoUpdate: enabled, update: scenario.update)
                XCTAssertEqual(value.isDueForAutomaticUpdate(at: scenario.now), enabled && scenario.due, scenario.label)
                XCTAssertEqual(value.update, scenario.update, "Due checks must not rewrite imported timestamps")
                XCTAssertEqual(value.autoUpdate, enabled, "Manual subscriptions must remain disabled")
            }
        }
    }

    func testDraftKeepsOriginalBaselineAndLegacyInputCannotCreateANewSave() async throws {
        let service = SubscriptionLifecycleService()
        let domain = "ReaderSubscriptionDraftBaseline-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain); service.release() }
        let state = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
        state.edit(service.subscription)
        state.draft.name = "User retained edit"
        let retained = state.draft
        XCTAssertEqual(retained.baseline, .existing(service.subscription))
        state.editorPresented = false
        let restored = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
        XCTAssertEqual(restored.draft, retained)
        service.rejectSave = true
        restored.actions.pendingChecker = { _ in false }
        restored.saveDraft()
        await waitUntil("A definite baseline conflict settles through the existing action owner", {
            !restored.actions.busy && !restored.actions.hasPending && restored.actions.feedback != nil
        })
        XCTAssertEqual(restored.draft, retained)
        XCTAssertNil(restored.pendingIntent)
        XCTAssertEqual(restored.actions.feedback, ReaderSubscriptionCheckChanged().errorDescription)
        service.rejectSave = false

        // Simulate the old on-disk format by removing only the newly introduced
        // baseline key. It must not silently adopt a current-row snapshot.
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(retained)) as? [String: Any])
        legacy.removeValue(forKey: "baseline")
        let bytes = try JSONSerialization.data(withJSONObject: legacy, options: [.sortedKeys])
        defaults.set(bytes, forKey: "reader.ruleSubscriptions.draft.v1")
        let old = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
        XCTAssertNil(old.draft.baseline)
        old.saveDraft()
        XCTAssertEqual(old.draft.name, retained.name)
        XCTAssertEqual(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"), bytes)
        XCTAssertEqual(old.draftFailure, "旧草稿缺少原订阅基线。请先核对当前订阅并确认，再保存；原输入已保留。")
        XCTAssertNil(old.pendingIntent); XCTAssertNil(old.actions.pendingOperationID)
        XCTAssertTrue(service.writes.isEmpty)

        let newDefaults = try XCTUnwrap(UserDefaults(suiteName: domain + "-new"))
        defer { newDefaults.removePersistentDomain(forName: domain + "-new") }
        let new = ReaderRuleSubscriptionPanelModel(service: service, defaults: newDefaults)
        new.newOrContinueDraft()
        XCTAssertEqual(new.draft.baseline, .absent)
        let reopened = ReaderRuleSubscriptionPanelModel(service: service, defaults: newDefaults)
        XCTAssertEqual(reopened.draft.baseline, .absent)
    }

    func testSaveACKClearsOnlySubmittedDraftAndRetainsRawEditsAndABAOnOriginalRetry() async throws {
        for retry in [false, true] {
            for edit in 0..<3 {
                let service = SubscriptionLifecycleService()
                let domain = "ReaderSubscriptionSaveDraftACK-" + UUID().uuidString
                let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
                defer { defaults.removePersistentDomain(forName: domain); service.release() }
                let state = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
                defer { state.retire() }
                state.activate(); state.edit(service.subscription)
                let submitted = state.draft
                let submittedValue = try submitted.subscription()
                service.holdSaveReplies = !retry
                state.saveDraft()
                await waitUntil("The exact original save entered", {
                    service.writes.count == 1 && (retry ? state.actions.hasPending && !state.actions.busy : service.pendingSaveReplyCount == 1)
                })
                let accepted = try XCTUnwrap(state.pendingIntent)
                XCTAssertEqual(accepted.saveDraft, submitted)
                XCTAssertNotNil(accepted.saveDraftRevision)
                let frozenIntent = try encode(accepted)
                switch edit {
                case 1:
                    state.draft.name = "  " + submitted.name + "  "
                    state.draft.url = "  " + submitted.url + "  "
                    state.draft.order = " 000 "
                case 2:
                    state.draft.name = submitted.name + " changed"
                    state.draft.name = submitted.name
                default: break
                }
                let retained = state.draft
                let retainedBytes = defaults.data(forKey: "reader.ruleSubscriptions.draft.v1")
                XCTAssertEqual(try retained.subscription(), submittedValue, "The DTO alone cannot identify newer raw input or A -> B -> A")
                var retryTask: Task<Bool, Never>?
                if retry {
                    service.holdSaveReplies = true
                    retryTask = Task { await state.actions.resumeOriginal() }
                    await waitUntil("The original owner's retry is awaiting its controlled ACK", { service.pendingSaveReplyCount == 1 })
                }
                let storedIntent = try JSONDecoder().decode(ReaderSubscriptionIntent.self,
                    from: XCTUnwrap(defaults.data(forKey: "reader.ruleSubscriptions.intent.v1")))
                XCTAssertEqual(try encode(storedIntent), frozenIntent)
                try service.completeSaveReply()
                await waitUntil("The successful original save settles its own owner and journal", {
                    !state.actions.busy && !state.actions.hasPending && state.pendingIntent == nil
                })
                if let retryTask {
                    let succeeded = await retryTask.value
                    XCTAssertTrue(succeeded)
                }
                XCTAssertNil(defaults.data(forKey: "reader.ruleSubscriptions.intent.v1"))
                XCTAssertEqual(service.writes.count, retry ? 2 : 1)
                XCTAssertTrue(service.writes.allSatisfy { $0.operationID == accepted.operationID })
                if edit == 0 {
                    XCTAssertFalse(state.draft.isPresent); XCTAssertFalse(state.editorPresented)
                    XCTAssertNil(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"))
                } else {
                    XCTAssertEqual(state.draft, retained); XCTAssertTrue(state.editorPresented)
                    XCTAssertEqual(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"), retainedBytes)
                }
            }
        }
    }

    func testColdSaveACKRetainsChangedRawDraftAndLegacyIntentWithoutSubmittedSnapshot() async throws {
        // One unedited positive control, then raw edits, ABA, rejected identity
        // writes, missing/legacy metadata and an independently changed draft key.
        for boundary in 0..<12 {
            let service = SubscriptionLifecycleService()
            let domain = "ReaderSubscriptionColdSaveDraftACK-" + UUID().uuidString
            let defaults = try XCTUnwrap(SubscriptionDraftDefaults(suiteName: domain))
            defer { defaults.removePersistentDomain(forName: domain); service.release() }
            let original = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
            defaults.dropDraftIdentityWrites = boundary == 3
            original.edit(service.subscription); original.saveDraft()
            await waitUntil("An unknown original save is retained in its Host journal", {
                service.writes.count == 1 && original.actions.hasPending && !original.actions.busy
            })
            let accepted = try XCTUnwrap(original.pendingIntent)
            let originalIdentity = defaults.data(forKey: "reader.ruleSubscriptions.draftIdentity.v1")
            XCTAssertEqual(accepted.saveDraftRevision == nil, boundary == 3)
            switch boundary {
            case 1:
                original.draft.name = "  " + original.draft.name + "  "
                original.draft.order = " 000 "
            case 2, 4:
                defaults.dropDraftIdentityWrites = boundary == 4
                let rejectedWrites = defaults.rejectedDraftIdentityWrites
                let rejectedRemovals = defaults.rejectedDraftIdentityRemovals
                let name = original.draft.name
                original.draft.name = name + " changed"
                original.draft.name = name
                if boundary == 4 {
                    // This fault rejects both replacement and set(nil) used by
                    // removal. The old companion really remains; the new raw
                    // inline generation must prevent its later reuse after ABA.
                    XCTAssertNotNil(originalIdentity)
                    XCTAssertEqual(defaults.rejectedDraftIdentityWrites, rejectedWrites + 2)
                    XCTAssertEqual(defaults.rejectedDraftIdentityRemovals, rejectedRemovals + 2)
                    XCTAssertEqual(defaults.data(forKey: "reader.ruleSubscriptions.draftIdentity.v1"), originalIdentity)
                    let data = try XCTUnwrap(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"))
                    let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
                    let revision = try XCTUnwrap((object["_readerDraftRevision"] as? String).flatMap(UUID.init(uuidString:)))
                    XCTAssertNotEqual(revision, try XCTUnwrap(accepted.saveDraftRevision))
                }
            case 5:
                var encoded = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(accepted)) as? [String: Any])
                encoded.removeValue(forKey: "saveDraft")
                encoded.removeValue(forKey: "saveDraftRevision")
                defaults.set(try JSONSerialization.data(withJSONObject: encoded), forKey: "reader.ruleSubscriptions.intent.v1")
            case 6:
                defaults.removeObject(forKey: "reader.ruleSubscriptions.draftIdentity.v1")
            case 7, 8, 11:
                var raw = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(original.draft)) as? [String: Any])
                if boundary == 7 { raw["name"] = "  " + original.draft.name + "  " }
                else if boundary == 8 { raw.removeValue(forKey: "baseline") }
                // JSONEncoder's original flat draft format has no private
                // inline identity; unchanged legacy input is still unowned.
                defaults.set(try JSONSerialization.data(withJSONObject: raw), forKey: "reader.ruleSubscriptions.draft.v1")
            default: break
            }
            let beforeRecoveryBytes = try XCTUnwrap(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"))
            let beforeRecovery = try JSONDecoder().decode(ReaderSubscriptionDraft.self, from: beforeRecoveryBytes)
            XCTAssertEqual(try beforeRecovery.subscription(), service.subscription)
            original.retire()
            service.holdSaveReplies = true
            let restored = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
            defer { restored.retire() }
            restored.activate()
            await waitUntil("Cold recovery consumes the frozen original save", { service.pendingSaveReplyCount == 1 })
            XCTAssertEqual(restored.pendingIntent?.operationID, accepted.operationID)
            XCTAssertEqual(restored.pendingIntent?.saveDraft, boundary == 5 ? nil : accepted.saveDraft)
            if boundary == 9 {
                var otherDraft = restored.draft
                otherDraft.name = "Another owner's retained input"
                defaults.set(try JSONEncoder().encode(otherDraft), forKey: "reader.ruleSubscriptions.draft.v1")
            } else if boundary == 10 {
                defaults.removeObject(forKey: "reader.ruleSubscriptions.draftIdentity.v1")
            }
            let retainedBytes = try XCTUnwrap(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"))
            let retainedMemory = restored.draft
            try service.completeSaveReply()
            await waitUntil("Cold recovery settles the exact accepted write", {
                !restored.actions.busy && !restored.actions.hasPending && restored.pendingIntent == nil
            })
            if boundary == 0 {
                XCTAssertFalse(restored.draft.isPresent)
                XCTAssertNil(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"))
                XCTAssertNil(defaults.data(forKey: "reader.ruleSubscriptions.draftIdentity.v1"))
            } else {
                XCTAssertEqual(restored.draft, retainedMemory)
                XCTAssertEqual(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"), retainedBytes)
            }
            XCTAssertNil(defaults.data(forKey: "reader.ruleSubscriptions.intent.v1"))
            XCTAssertEqual(service.writes.count, 2)
            XCTAssertTrue(service.writes.allSatisfy { $0.operationID == accepted.operationID })
        }
    }

    func testDeleteACKRetainsDraftAcrossLateReplyOriginalRetryAndColdRecovery() async throws {
        // Controlled typed ACKs exercise only the production Panel's ownership.
        // Saved-row deletion and source retention have separate real Core tests.
        for recovery in 0..<3 {
            for edit in 0..<3 {
                let service = SubscriptionLifecycleService()
                service.allowDelete = true
                service.holdDeleteReplies = recovery == 0
                let domain = "ReaderSubscriptionDeleteDraftACK-" + UUID().uuidString
                let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
                defer { defaults.removePersistentDomain(forName: domain); service.release() }
                let original = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
                defer { original.retire() }
                original.activate(); original.edit(service.subscription)
                // The native UI can retain normalized-equivalent raw input,
                // close the editor and then delete the saved row from its card.
                original.draft.order = " 000 "
                original.editorPresented = false
                original.delete(service.subscription)
                await waitUntil("The exact original delete entered", {
                    service.writes.count == 1 && (recovery == 0 ? service.pendingDeleteReplyCount == 1 : original.actions.hasPending && !original.actions.busy)
                })
                let accepted = try XCTUnwrap(original.pendingIntent)
                switch edit {
                case 1:
                    original.draft.name = "  " + original.draft.name + "  "
                    original.draft.url = "  " + original.draft.url + "  "
                case 2:
                    let name = original.draft.name
                    original.draft.name = name + " changed"
                    original.draft.name = name
                default: break
                }
                let retained = original.draft
                let retainedBytes = defaults.data(forKey: "reader.ruleSubscriptions.draft.v1")
                let retainedIdentity = defaults.data(forKey: "reader.ruleSubscriptions.draftIdentity.v1")
                XCTAssertEqual(try retained.subscription(), service.subscription)
                service.holdDeleteReplies = true
                let target: ReaderRuleSubscriptionPanelModel
                var retryTask: Task<Bool, Never>?
                if recovery == 2 {
                    original.retire()
                    target = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
                    target.activate()
                } else {
                    target = original
                    if recovery == 1 { retryTask = Task { await original.actions.resumeOriginal() } }
                }
                defer { target.retire() }
                await waitUntil("The original delete awaits its controlled reply", { service.pendingDeleteReplyCount == 1 })
                XCTAssertEqual(target.pendingIntent?.operationID, accepted.operationID)
                try service.completeDeleteReply()
                await waitUntil("The original delete ACK settles without claiming the retained draft", {
                    !target.actions.busy && !target.actions.hasPending && target.pendingIntent == nil
                })
                if let retryTask {
                    let succeeded = await retryTask.value
                    XCTAssertTrue(succeeded)
                }
                XCTAssertEqual(target.draft, retained)
                XCTAssertEqual(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"), retainedBytes)
                XCTAssertEqual(defaults.data(forKey: "reader.ruleSubscriptions.draftIdentity.v1"), retainedIdentity)
                XCTAssertNil(defaults.data(forKey: "reader.ruleSubscriptions.intent.v1"))
                XCTAssertEqual(service.writes.count, recovery == 0 ? 1 : 2)
                XCTAssertTrue(service.writes.allSatisfy { $0.operationID == accepted.operationID })
                let deleteBytes = try encode(ReaderSubscriptionMutation.delete(service.subscription))
                for write in service.writes { XCTAssertEqual(try encode(write.mutation), deleteBytes) }

                target.newOrContinueDraft()
                XCTAssertEqual(target.draft, retained)
                target.reviewDraft()
                await waitUntil("Retained input can explicitly review the now-missing original", { target.draftReview != nil })
                let review = try XCTUnwrap(target.draftReview)
                XCTAssertNil(review.current)
                target.confirmDraftReview(review)
                XCTAssertEqual(target.draft, retained)
                XCTAssertEqual(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"), retainedBytes)
                XCTAssertEqual(service.checks, 0)
                XCTAssertEqual(service.writes.count, recovery == 0 ? 1 : 2, "Reviewing a missing original must not recreate it")
            }
        }
    }

    func testLegacyAndConflictedDraftReviewPreservesEveryInputAndRequiresSeparateSave() async throws {
        for legacy in [true, false] {
            let service = SubscriptionLifecycleService()
            let domain = "ReaderSubscriptionExplicitReview-" + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
            defer { defaults.removePersistentDomain(forName: domain); service.release() }
            let current = ReaderSourceSubscription(id: service.subscription.id, name: "Current saved name",
                url: service.subscription.url + "?current=1", type: 1, customOrder: 2, autoUpdate: false, update: 7000)
            service.listedSubscriptions = [current]
            let state = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
            defer { state.retire() }
            state.activate(); state.edit(service.subscription)
            state.draft.name = "  Retained raw name  "
            state.draft.url = "  " + service.subscription.url + "?draft=1  "
            state.draft.order = " 007 "
            state.draft.autoUpdate = true
            if legacy { state.draft.baseline = nil }
            await waitUntil("The normal metadata projection is ready", { state.loaded })
            if !legacy {
                state.actions.pendingChecker = { _ in false }
                state.saveDraft()
                await waitUntil("A changed saved configuration preserves its draft and exposes review", {
                    state.draftFailure != nil && !state.actions.busy && !state.actions.hasPending && state.pendingIntent == nil
                })
            }
            let captured = state.draft
            let originalBytes = defaults.data(forKey: "reader.ruleSubscriptions.draft.v1")
            XCTAssertTrue(service.writes.isEmpty)
            let readsBeforeReview = service.listReads
            service.failNextListRead = true
            state.reviewDraft()
            await waitUntil("A failed metadata read releases the explicit retry without replacing its draft", {
                state.draftReviewFailure != nil && !state.reviewingDraft
            })
            XCTAssertEqual(state.draft, captured)
            XCTAssertEqual(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"), originalBytes)
            XCTAssertNil(state.draftReview); XCTAssertTrue(state.canReviewDraft)
            XCTAssertEqual(service.listReads, readsBeforeReview + 1, "A failed review must not automatically retry")
            XCTAssertTrue(service.writes.isEmpty); XCTAssertEqual(service.checks, 0)
            state.reviewDraft()
            await waitUntil("Explicit metadata review returned its current row", { state.draftReview != nil })
            let review = try XCTUnwrap(state.draftReview)
            XCTAssertEqual(service.listReads, readsBeforeReview + 2)
            XCTAssertNil(state.draftReviewFailure)
            XCTAssertEqual(review.current, current); XCTAssertEqual(review.draft, captured)
            XCTAssertEqual(state.draft, captured)
            XCTAssertEqual(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"), originalBytes)
            XCTAssertTrue(service.writes.isEmpty); XCTAssertEqual(service.checks, 0)
            XCTAssertNil(state.pendingIntent); XCTAssertNil(state.actions.pendingOperationID)

            // This is the production native-confirmation callback. Cancelling
            // that alert invokes no callback and leaves this read-only snapshot.
            state.confirmDraftReview(review)
            var expected = captured; expected.baseline = .existing(current)
            XCTAssertEqual(state.draft, expected, "Only baseline metadata may change; raw fields and update survive")
            XCTAssertNil(state.draftReview)
            XCTAssertTrue(service.writes.isEmpty); XCTAssertNil(state.pendingIntent)
            let reopened = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
            XCTAssertEqual(reopened.draft, expected)

            // A user's acknowledgement is only a baseline. A later current-row
            // edit or deletion must still be rejected by a separate Save.
            let later = ReaderSourceSubscription(id: current.id, name: current.name + " changed again",
                url: current.url, type: current.type, customOrder: current.customOrder + 1,
                autoUpdate: current.autoUpdate, update: current.update)
            state.actions.pendingChecker = { _ in false }
            for laterRows in [[later], []] {
                service.listedSubscriptions = laterRows
                let attempts = service.guardedSaveAttempts
                state.saveDraft()
                await waitUntil("Save rejects the changed or deleted row without silently replacing it", {
                    service.guardedSaveAttempts == attempts + 1 && state.pendingIntent == nil
                        && !state.actions.busy && !state.actions.hasPending
                })
                XCTAssertEqual(service.listedSubscriptions, laterRows)
                XCTAssertEqual(state.draft, expected)
                XCTAssertEqual(try JSONDecoder().decode(ReaderSubscriptionDraft.self,
                    from: XCTUnwrap(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"))), expected)
                XCTAssertNotNil(state.draftFailure)
                XCTAssertTrue(service.writes.isEmpty); XCTAssertTrue(service.savedBaselines.isEmpty)
                XCTAssertEqual(service.checks, 0)
            }
            // Restore the controlled current row to the acknowledged snapshot;
            // this does not retry. Only another explicit Save may dispatch.
            service.listedSubscriptions = [current]
            XCTAssertTrue(service.writes.isEmpty)
            state.saveDraft()
            await waitUntil("Only a separate Save dispatches the user's original intent", { service.writes.count == 1 })
            XCTAssertEqual(service.savedBaselines, [.existing(current)])
            XCTAssertEqual(state.draft, expected)
            XCTAssertEqual(service.checks, 0)
        }
    }

    func testDraftReviewRejectsLateReadsAndConfirmationsAfterDraftABAOrPresentationRetirement() async throws {
        for confirmStage in [false, true] {
            // Input ABA, editor close/reopen, background/foreground, panel
            // retire/reactivate, and a separately accepted unresolved operation.
            for boundary in 0..<5 {
                let service = SubscriptionLifecycleService()
                let domain = "ReaderSubscriptionReviewRetirement-" + UUID().uuidString
                let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
                defer { defaults.removePersistentDomain(forName: domain); service.release() }
                let state = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
                defer { state.retire() }
                state.activate(); state.edit(service.subscription); state.draft.baseline = nil
                await waitUntil("The initial panel read completed", { state.loaded && !state.loading })
                service.holdListReads = !confirmStage
                state.reviewDraft()
                var review: ReaderSubscriptionDraftReview?
                if confirmStage {
                    await waitUntil("A comparison is ready for a captured alert callback", { state.draftReview != nil })
                    review = state.draftReview
                } else {
                    await waitUntil("The explicit review is held before publishing", { service.pendingListReadCount == 1 })
                }
                service.holdListReads = false
                switch boundary {
                case 0:
                    let original = state.draft.name
                    state.draft.name = original + " changed"
                    state.draft.name = original
                case 1: state.editorPresented = false; state.editorPresented = true
                case 2: state.setForeground(false); state.setForeground(true)
                case 3: state.retire(); state.activate()
                default:
                    XCTAssertTrue(state.actions.restoreAccepted(id: UUID().uuidString, label: "Unresolved original",
                        scope: "rule-subscriptions/810", action: { id in throw ReaderLibraryError.operationPending(id) }))
                }
                let retained = state.draft
                let bytes = defaults.data(forKey: "reader.ruleSubscriptions.draft.v1")
                if let review {
                    state.confirmDraftReview(review)
                    await waitUntil("The retired confirmation cannot remain actionable", { state.draftReview == nil })
                } else {
                    let unexpected = expectation(description: "Retired metadata cannot publish even if its read completes")
                    unexpected.isInverted = true
                    let observation = state.$draftReview.dropFirst().sink { value in
                        if value != nil { unexpected.fulfill() }
                    }
                    try service.completeListRead(rows: [service.subscription])
                    await fulfillment(of: [unexpected], timeout: 0.1)
                    observation.cancel()
                }
                XCTAssertNil(state.draftReview)
                XCTAssertEqual(state.draft, retained); XCTAssertNil(state.draft.baseline)
                XCTAssertEqual(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"), bytes)
                XCTAssertTrue(service.writes.isEmpty); XCTAssertEqual(service.checks, 0)
            }
        }
    }

    func testDiscardDraftConfirmationRejectsABAAndRetiredEditor() async throws {
        // Exercise the real registered alert callback and persisted draft. A
        // subscription DTO here is controlled metadata, not a remote package.
        for boundary in 0..<10 {
            let service = SubscriptionLifecycleService()
            let domain = "ReaderSubscriptionDiscard-" + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
            defer { defaults.removePersistentDomain(forName: domain); service.release() }
            let state = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
            defer { state.retire() }
            state.activate(); state.edit(service.subscription)
            state.draft.name = "User retained input"
            await waitUntil("The initial panel read completed", { state.loaded && !state.loading })
            let confirmation = ReaderNativeAlertOwner()
            confirmation.confirm("放弃这个草稿？", message: "已保存的订阅不受影响。",
                actionTitle: "放弃", destructive: true,
                action: try XCTUnwrap(state.makeDiscardDraftConfirmation()))
            let request = try XCTUnwrap(confirmation.request)
            switch boundary {
            case 0: break // The same live editor may discard its own draft.
            case 1:
                let original = state.draft.name
                state.draft.name = original + " changed"; state.draft.name = original
            case 2: state.draft.name += " changed"
            case 3: state.editorPresented = false; state.editorPresented = true
            case 4: state.setForeground(false); state.setForeground(true)
            case 5: state.retire(); state.activate()
            case 6: state.setForeground(false)
            case 7: state.editorPresented = false
            case 8: state.retire()
            default:
                XCTAssertTrue(state.actions.restoreAccepted(id: UUID().uuidString, label: "Unresolved original",
                    scope: "rule-subscriptions/810", action: { id in throw ReaderLibraryError.operationPending(id) }))
            }
            let retained = state.draft, presented = state.editorPresented
            let bytes = defaults.data(forKey: "reader.ruleSubscriptions.draft.v1")
            let identity = defaults.data(forKey: "reader.ruleSubscriptions.draftIdentity.v1")
            request.action()
            if boundary == 0 {
                XCTAssertFalse(state.draft.isPresent); XCTAssertFalse(state.editorPresented)
                XCTAssertNil(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"))
                XCTAssertNil(defaults.data(forKey: "reader.ruleSubscriptions.draftIdentity.v1"))
            } else {
                XCTAssertEqual(state.draft, retained, "A retired confirmation must not clear current input")
                XCTAssertEqual(state.editorPresented, presented)
                XCTAssertEqual(defaults.data(forKey: "reader.ruleSubscriptions.draft.v1"), bytes)
                XCTAssertEqual(defaults.data(forKey: "reader.ruleSubscriptions.draftIdentity.v1"), identity)
                let restored = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
                XCTAssertEqual(restored.draft, retained, "Rejected stale confirmation preserves cold restoration")
            }
            XCTAssertTrue(service.writes.isEmpty); XCTAssertEqual(service.checks, 0)
            XCTAssertNil(state.pendingIntent)
        }
    }

    func testMissingOriginalReviewCannotResurrectSubscriptionAndNewDraftDoesNotReview() async throws {
        let service = SubscriptionLifecycleService()
        let domain = "ReaderSubscriptionMissingReview-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain); service.release() }
        service.listedSubscriptions = []
        let state = ReaderRuleSubscriptionPanelModel(service: service, defaults: defaults)
        defer { state.retire() }
        state.activate(); state.edit(service.subscription); state.draft.baseline = nil
        await waitUntil("The absent row is projected", { state.loaded })
        let captured = state.draft
        state.reviewDraft()
        await waitUntil("The explicit absent-row result is ready", { state.draftReview != nil })
        let review = try XCTUnwrap(state.draftReview)
        XCTAssertNil(review.current)
        state.confirmDraftReview(review)
        XCTAssertEqual(state.draft, captured); XCTAssertNil(state.draft.baseline)
        XCTAssertTrue(service.writes.isEmpty); XCTAssertNil(state.pendingIntent)
        try XCTUnwrap(state.makeDiscardDraftConfirmation())()
        state.newOrContinueDraft()
        XCTAssertEqual(state.draft.baseline, .absent)
        XCTAssertFalse(state.supportsDraftReview); XCTAssertFalse(state.canReviewDraft)
        let reads = service.listReads
        state.reviewDraft()
        XCTAssertEqual(service.listReads, reads)
        XCTAssertNil(state.draftReview)
        XCTAssertTrue(service.writes.isEmpty); XCTAssertEqual(service.checks, 0)
    }

    /// Controlled subscription metadata exercises the real pinned Core's row
    /// and lineage boundary. No provider is fetched or source package created.
}
