import XCTest
import UIKit
import CryptoKit

extension ReaderOnlineJourneyTests {
func testActualCapturedSourceDebugL1L2ReplayAndCloseReopenPreserveOriginalSourceFacts() throws {
    let environment = ProcessInfo.processInfo.environment
    let inputPath = try XCTUnwrap(environment["READER_SOURCE_DEBUG_REAL_RESPONSES_FILE"])
    let expectedSHA = try XCTUnwrap(environment["READER_SOURCE_DEBUG_REAL_RESPONSES_SHA256"])
    let inputURL: URL
    if inputPath.hasPrefix("bundle:") {
        let resourceName = String(inputPath.dropFirst("bundle:".count))
        inputURL = try XCTUnwrap(Bundle(for: ReaderOnlineJourneyTests.self).url(forResource: resourceName, withExtension: nil))
    } else {
        inputURL = URL(fileURLWithPath: inputPath)
    }
    try sourceToolsRequire((inputPath.hasPrefix("/") || inputPath.hasPrefix("bundle:"))
                           && expectedSHA == "f7bc4ad5b7a28101e81b48d1d321a32e31346505aab85c02efd2509ba3c16d41",
                           "Only the Root-bound original real response file is admitted", app: nil)
    let raw = try Data(contentsOf: inputURL)
    try sourceToolsRequire(raw.count == 10609 && SHA256.hash(data: raw).map { String(format: "%02x", $0) }.joined() == expectedSHA,
                           "The real capture bytes must match before any UI edit", app: nil)
    let originalInput = try XCTUnwrap(String(data: raw, encoding: .utf8))
    let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: raw) as? [String: Any])
    try sourceToolsRequire(Set(payload.keys) == ["searchResponse"] && !(payload["searchResponse"] as? String ?? "").isEmpty,
                           "This actual small capture supplies L2 only, without nested sourceId or invented later layers", app: nil)
    let sourceID = "https://m.idejian.com", app = XCUIApplication()
    app.launch(); openExistingSourceManagement(app)
    let originalSources = try sourceToolsSourceLabels(app)
    try sourceToolsRequire(originalSources.count == 3 && originalSources["online-source:" + sourceID] == "得间小说",
                           "The real captured response belongs to the existing saved idejian source", app: app)
    try sourceToolsDebugButton(sourceID: sourceID, app: app).tap()
    let key = app.textFields["source-debug-key"], responses = app.textViews["source-debug-responses"]
    let run = app.buttons["source-debug-run"], close = app.buttons["source-debug-close"]
    let result = app.staticTexts["source-debug-result"]
    try sourceToolsRequire(key.waitForExistence(timeout: 10) && responses.exists && run.exists && close.exists,
                           "Require the actual production debug editor", app: app)
    let keyBefore = key.value as? String ?? ""
    let responsesBefore = responses.value as? String ?? ""
    let isEmptyDraft = (keyBefore.isEmpty || keyBefore == key.placeholderValue) && responsesBefore == "{}"
    let isOwnedRealDraft = keyBefore == "剑来" && responsesBefore == originalInput
    try sourceToolsRequire((isEmptyDraft || isOwnedRealDraft) && run.label == "运行" && !result.exists,
                           "Never overwrite an existing user debug key/response draft or pending run", app: app)
    if isOwnedRealDraft {
        let reused = XCTAttachment(string: "reusedPreviouslyVerifiedRealDraft=true\nkey=剑来\ninputUTF8Bytes=\(raw.count)\ninputSHA256=\(expectedSHA)")
        reused.name = "source-debug-real-draft-reused-without-overwrite"; reused.lifetime = .keepAlways; add(reused)
    } else {
        key.tap(); key.typeText("剑来")
        try sourceToolsRequire(key.value as? String == "剑来", "Observe the actual captured search key", app: app)
        // The observed default occupies only the first line. A center tap in
        // this large TextEditor placed its caret before {}, so backspace had
        // no effect. Tap the visible first line after those two characters.
        try sourceToolsRequire(responses.isEnabled && responses.isHittable && responses.frame.height > 24
                               && (responses.value as? String) == "{}",
                               "Only the still-observed two-character default may be cleared", app: app)
        let defaultLinePoint = CGPoint(x: responses.frame.midX, y: responses.frame.minY + 12)
        try sourceToolsRequire(app.frame.contains(defaultLinePoint), "The actual default first line must be visible", app: app)
        let caret = XCTAttachment(string: "textViewFrame=\(responses.frame)\nnormalFirstLineTouch=\(defaultLinePoint)\nobservedDefaultUTF8Bytes=2")
        caret.name = "source-debug-default-first-line-caret-before-clear"; caret.lifetime = .keepAlways; add(caret)
        responses.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 12)).tap()
        keepScreenshot(app, name: "source-debug-actual-default-first-line-caret-before-delete")
        responses.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 2))
        // SwiftUI's TextEditor can expose a cleared native value as nil while
        // its actual visible text is empty. Treat nil and "" as the same
        // empty state; the exact real response assertion below remains strict.
        let clearedValue = responses.value as? String
        try sourceToolsRequire(clearedValue == nil || clearedValue == "", "Only the observed default two-character JSON may be cleared", app: app)
        responses.typeText(originalInput) // One normal input; no clipboard, route or App-state injection.
    }
    try sourceToolsRequire((responses.value as? String) == originalInput, "Require the entire exact actual HTTP replay JSON after native input", app: app)
    let input = XCTAttachment(string: "sourceID=\(sourceID)\nkey=剑来\ninputUTF8Bytes=\(raw.count)\ninputSHA256=\(expectedSHA)\ninputOrigin=\(inputPath)\nOriginal capture only searchResponse; omitted inner sourceId must be bound by Host, never inserted into the user's editor. L3-L5 are explicitly not supplied.")
    input.name = "source-debug-real-L2-input-binding"; input.lifetime = .keepAlways; add(input)
    keepScreenshot(app, name: "source-debug-actual-real-L2-input-before-single-run")
    try sourceToolsRequire(run.isHittable && run.isEnabled && run.label == "运行", "One actual replay action must be available", app: app)
    run.tap()
    try sourceToolsWait("Require actual Core replay terminal or visible failure, not just the debug entry", timeout: 75) {
        result.exists || app.descendants(matching: .any).matching(identifier: "source-debug-failure").firstMatch.exists
    }
    try sourceToolsRequire(result.exists && run.label == "运行", "An actual replay error is retained as FAIL, never substituted by another input or run", app: app)
    let terminalText = result.label
    let terminal = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(terminalText.utf8)) as? [String: Any])
    let logs = try XCTUnwrap(terminal["logs"] as? [[String: Any]])
    try sourceToolsRequire(terminal["finalState"] as? Int == 1000 && logs.contains { $0["step"] as? String == "import" && ($0["msg"] as? String ?? "").contains(sourceID) }
                           && logs.contains { $0["step"] as? String == "import" && $0["state"] as? Int == 10 }
                           && logs.contains { $0["step"] as? String == "search" && $0["state"] as? Int == 1 && ($0["extractedCount"] as? Int ?? 0) > 0 }
                           && !logs.contains { $0["state"] as? Int == -1 },
                           "Only this real source's actually extracted L1/L2 may pass", app: app)
    for (step, state) in [("detail", 30), ("toc", 30), ("content", 40)] {
        let entries = logs.filter { $0["step"] as? String == step }
        try sourceToolsRequire(entries.contains { $0["state"] as? Int == state && ($0["msg"] as? String ?? "").contains("跳过") && ($0["msg"] as? String ?? "").contains("未验证") }
                               && !entries.contains { ($0["extractedCount"] as? Int ?? 0) > 0 || $0["state"] as? Int == 1 },
                               "Unsupplied \(step) must be explicitly skipped, never a later-level success claim", app: app)
    }
    let diagnostic = XCTAttachment(data: try JSONSerialization.data(withJSONObject: terminal, options: [.prettyPrinted, .sortedKeys]), uniformTypeIdentifier: "public.json")
    diagnostic.name = "source-debug-actual-L1-L2-and-explicit-L3-L5-skips"; diagnostic.lifetime = .keepAlways; add(diagnostic)
    try sourceToolsRequire((responses.value as? String) == originalInput, "Host identity binding must not rewrite the user's original JSON", app: app)
    keepScreenshot(app, name: "source-debug-real-L2-terminal-not-full-L5-acceptance")
    try sourceToolsRequire(close.isHittable, "Close through the existing debug host", app: app); close.tap()
    try sourceToolsWait("Normal debug closure must reveal management", timeout: 10) { !app.buttons["source-debug-close"].exists && app.buttons["online-source-file"].exists }
    try sourceToolsRequire(try sourceToolsSourceLabels(app) == originalSources, "Replay must not change original source facts", app: app)
    try sourceToolsDebugButton(sourceID: sourceID, app: app).tap()
    try sourceToolsRequire(key.waitForExistence(timeout: 10) && (key.value as? String) == "剑来"
                           && (responses.value as? String) == originalInput && run.label == "运行" && !result.exists,
                           "New presentation must restore the exact owned original draft without rerunning or publishing the old result", app: app)
    keepScreenshot(app, name: "source-debug-real-captured-draft-normally-reopened-without-rerun")
    close.tap()
    try sourceToolsWait("Second normal close returns to the original source host", timeout: 10) { !app.buttons["source-debug-close"].exists }
    try sourceToolsRequire(try sourceToolsSourceLabels(app) == originalSources, "All source definitions remain represented by their original identities", app: app)
    leaveExistingSourceManagement(app)
}

func sourceToolsDebugButton(sourceID: String, app: XCUIApplication) throws -> XCUIElement {
    let scroll = app.scrollViews["online-source-scroll"]
    for _ in 0..<8 {
        let header = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "online-source:" + sourceID))
        if header.count == 1 && header.element.isHittable {
            let lower = header.element.frame.maxY
            let nextHeader = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "online-source:"))
                .allElementsBoundByIndex.map(\.frame).filter { $0.minY > lower }.map(\.minY).min() ?? scroll.frame.maxY
            let buttons = scroll.buttons.matching(NSPredicate(format: "label == %@", "调试")).allElementsBoundByIndex
                .filter { $0.isHittable && $0.frame.midY > lower && $0.frame.midY < min(nextHeader, scroll.frame.maxY) }
            if buttons.count == 1 { return buttons[0] }
        }
        scroll.swipeUp()
    }
    try sourceToolsRequire(false, "One actual debug button must belong to the exact source's visible row", app: app)
    throw SourceToolsFailure.prerequisite
}

/// Native read/review/Cancel only. Root binds the real stopped-library
/// snapshot and separately compares raw preferences/Core after this method;
/// AX field equality is not a proof of private JSON-byte preservation.
func testExistingRealSubscriptionDraftReadOnlyReviewConfirmationCancelAndColdRetentionPreservesOriginalState() throws {
#if targetEnvironment(simulator)
    XCTFail("This journey requires the bound physical iPhone")
    throw SourceToolsFailure.prerequisite
#endif
    struct Proof: Decodable {
        let schemaVersion: Int
        let policy: String
        let runID: String
        let capturedAtUnixSeconds: Double
        let targetDeviceUDID: String
        let bundleIdentifier: String
        let installedAppSHA256: String
        let installedRunnerSHA256: String
        let snapshotSHA256: String
        let pendingSubscriptionOperationIDs: [String]
        let acceptedIntentAbsent: Bool
        let sourceLabels: [String: String]
        let subscriptionRawBase64: String
        let subscriptionSHA256: String
        let draftRawBase64: String?
        let draftSHA256: String?
        let draftIdentityRawBase64: String?
        let draftIdentitySHA256: String?
    }
    struct Subscription: Decodable {
        let id: Int64; let name: String; let url: String; let type: Int32
        let customOrder: Int32; let autoUpdate: Bool; let update: Int64
    }
    struct Draft: Decodable {
        let isPresent: Bool; let id: Int64; let name: String; let url: String
        let type: Int32; let order: String; let autoUpdate: Bool; let update: Int64
    }
    func sha(_ bytes: Data) -> String { SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() }
    func validSHA(_ value: String) -> Bool {
        value.utf8.count == 64 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }
    func boundBytes(_ encoded: String?, _ expectedSHA: String?) throws -> Data? {
        if encoded == nil && expectedSHA == nil { return nil }
        guard let encoded, let expectedSHA, let bytes = Data(base64Encoded: encoded),
              !bytes.isEmpty, bytes.count <= 32 * 1024, validSHA(expectedSHA), sha(bytes) == expectedSHA else {
            try sourceToolsRequire(false, "Require complete original bytes and their exact SHA-256; never infer an empty draft", app: nil)
            throw SourceToolsFailure.prerequisite
        }
        return bytes
    }
    let environment = ProcessInfo.processInfo.environment
    let encoded = try XCTUnwrap(environment["READER_SUBSCRIPTION_REVIEW_PREPROOF_B64"])
    let expectedProofSHA = try XCTUnwrap(environment["READER_SUBSCRIPTION_REVIEW_PREPROOF_SHA256"])
    let proofBytes = try XCTUnwrap(Data(base64Encoded: encoded))
    try sourceToolsRequire(proofBytes.count <= 128 * 1024 && validSHA(expectedProofSHA) && sha(proofBytes) == expectedProofSHA,
        "Bind the exact private same-run preproof", app: nil)
    let proof = try JSONDecoder().decode(Proof.self, from: proofBytes)
    let age = Date().timeIntervalSince1970 - proof.capturedAtUnixSeconds
    try sourceToolsRequire(UIDevice.current.userInterfaceIdiom == .phone && proof.schemaVersion == 1
        && proof.policy == "physical-real-subscription-draft-review-cancel-v1"
        && UUID(uuidString: proof.runID) != nil && !proof.targetDeviceUDID.isEmpty
        && proof.bundleIdentifier == "io.reader.minliny.free" && age >= -5 && age <= 600
        && validSHA(proof.installedAppSHA256) && validSHA(proof.installedRunnerSHA256) && validSHA(proof.snapshotSHA256)
        && proof.pendingSubscriptionOperationIDs.isEmpty && proof.acceptedIntentAbsent && !proof.sourceLabels.isEmpty,
        "Require the fresh physical target/artifact/snapshot binding and no accepted or unknown subscription writes", app: nil)
    let subscriptionBytes = try XCTUnwrap(try boundBytes(proof.subscriptionRawBase64, proof.subscriptionSHA256))
    let original = try JSONDecoder().decode(Subscription.self, from: subscriptionBytes)
    let originalURL = try XCTUnwrap(URLComponents(string: original.url))
    try sourceToolsRequire(["http", "https"].contains(originalURL.scheme?.lowercased() ?? "")
        && !(originalURL.host ?? "").isEmpty, "Use only the original real saved HTTP(S) subscription DTO", app: nil)
    let originalDraftBytes = try boundBytes(proof.draftRawBase64, proof.draftSHA256)
    let originalIdentityBytes = try boundBytes(proof.draftIdentityRawBase64, proof.draftIdentitySHA256)
    let wasAbsent = originalDraftBytes == nil
    let expected: Draft
    if let originalDraftBytes {
        expected = try JSONDecoder().decode(Draft.self, from: originalDraftBytes)
        let raw = try XCTUnwrap(JSONSerialization.jsonObject(with: originalDraftBytes) as? [String: Any])
        let baseline = raw["baseline"] as? [String: Any]
        try sourceToolsRequire(expected.isPresent && expected.id == original.id && baseline?["absent"] == nil,
            "An existing user draft must belong to this exact saved subscription; never replace an unrelated or new-row draft", app: nil)
    } else {
        try sourceToolsRequire(originalIdentityBytes == nil, "Only genuinely absent draft/identity keys authorize an owned temporary editor draft", app: nil)
        // These are the real Core DTO's fields, exactly as the normal Edit
        // action copies them. No subscription, source or body is generated.
        expected = Draft(isPresent: true, id: original.id, name: original.name, url: original.url,
            type: original.type, order: String(original.customOrder), autoUpdate: original.autoUpdate, update: original.update)
    }
    let app = XCUIApplication(bundleIdentifier: proof.bundleIdentifier)
    let deadline = ProcessInfo.processInfo.systemUptime + 180
    var cleanupDeadline: TimeInterval?
    var createdDraft = false, discardedCreatedDraft = false
    func require(_ condition: Bool, _ message: String) throws { try sourceToolsRequire(condition, message, app: app) }
    func wait(_ message: String, timeout: TimeInterval = 12, _ condition: @escaping () -> Bool) throws {
        let remaining = (cleanupDeadline ?? deadline) - ProcessInfo.processInfo.systemUptime
        try require(remaining > 0, "Bounded native review deadline: " + message)
        try sourceToolsWait(message, timeout: min(timeout, remaining), condition)
    }
    func button(_ id: String) throws -> XCUIElement {
        let matches = app.buttons.matching(NSPredicate(format: "identifier == %@", id))
        try require(matches.count == 1, "One exact actual button: " + id)
        return matches.element
    }
    func labeledButton(_ label: String) throws -> XCUIElement {
        let matches = app.buttons.matching(NSPredicate(format: "label == %@", label))
        try require(matches.count == 1, "One exact actual native action: " + label)
        return matches.element
    }
    func tap(_ element: XCUIElement) throws {
        try require(element.exists && element.isEnabled && element.isHittable,
            "Use the actual visible enabled control, without coordinate fallback: " + element.identifier)
        element.tap()
    }
    func reveal(_ element: XCUIElement, in scroll: XCUIElement, towardTop: Bool = false) throws {
        let until = min(cleanupDeadline ?? deadline, ProcessInfo.processInfo.systemUptime + 24)
        var previous: CGRect?
        for _ in 0..<8 {
            try require(ProcessInfo.processInfo.systemUptime < until && scroll.exists,
                "Bounded actual scroll host must remain available")
            if element.exists {
                let frame = element.frame
                if element.isHittable && frame.intersection(scroll.frame).height > 8 { return }
                try require(previous != frame, "Stop a non-progressing viewport; do not retry another scope")
                previous = frame
            }
            if towardTop { scroll.swipeDown() } else { scroll.swipeUp() }
        }
        try require(false, "The exact real control was not reached within eight native scrolls: " + element.identifier)
    }
    func editorScroll() throws -> XCUIElement {
        let matches = app.scrollViews.containing(.textField, identifier: "subscription-name")
        try require(matches.count == 1, "Use the one actual editor ScrollView")
        return matches.element
    }
    func fieldValue(_ field: XCUIElement) -> String {
        let value = field.value as? String ?? ""
        return value == field.placeholderValue ? "" : value
    }
    func requireFields() throws {
        let names = app.textFields.matching(identifier: "subscription-name")
        let urls = app.textFields.matching(identifier: "subscription-url")
        try require(names.count == 1 && urls.count == 1, "One real retained draft editor")
        let scroll = try editorScroll()
        let orders = scroll.textFields.allElementsBoundByIndex.filter { $0.placeholderValue == "排序值" }
        let toggles = scroll.switches.matching(NSPredicate(format: "label == %@", "允许自动更新"))
        try require(orders.count == 1 && toggles.count == 1, "Observe the actual order and auto-update controls without changing them")
        try require(fieldValue(names.element) == expected.name && fieldValue(urls.element) == expected.url
            && fieldValue(orders[0]) == expected.order && toggles.element.value as? String == (expected.autoUpdate ? "1" : "0"),
            "Every visible raw input must equal the bound original draft, including whitespace")
        let kind = expected.type == 0 ? "书源包" : "现有包类型 \(expected.type)"
        try require(scroll.staticTexts.matching(NSPredicate(format: "label == %@", kind)).count >= 1,
            "Preserve the draft's original package type")
        try require(try button("subscription-save").isEnabled && !app.staticTexts["正在核对订阅操作"].exists,
            "No pending subscription write may be consumed or replaced")
    }
    func requireOriginalRow() throws {
        let name = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "subscription:\(original.id)"))
        let url = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "subscription-url:\(original.id)"))
        try require(name.count == 1 && url.count == 1 && name.element.label == (original.name.isEmpty ? "未命名订阅" : original.name)
            && url.element.label == original.url, "Retain the exact original saved subscription identity/name/URL")
    }
    func openSubscriptions() throws {
        try wait("The same real shelf must load") { app.buttons["更多书架操作"].exists }
        try tap(try labeledButton("更多书架操作"))
        try wait("Open the real search/source route") { app.buttons["搜索与书源"].exists }
        try tap(try labeledButton("搜索与书源"))
        try wait("Open existing source management") { app.buttons["online-open-sources"].exists }
        try tap(try button("online-open-sources"))
        try wait("Read the original sources") { app.buttons["online-source-file"].exists }
        try require(try sourceToolsSourceLabels(app) == proof.sourceLabels, "Original source identities remain unchanged")
        let entry = try button("online-rule-subscriptions")
        try reveal(entry, in: app.scrollViews["online-source-scroll"], towardTop: true); try tap(entry)
        try wait("Read the original subscription list") {
            app.buttons["subscription-add"].exists && app.buttons["subscription-add"].isEnabled
                && !app.staticTexts["正在读取订阅"].exists
        }
        try requireOriginalRow()
    }
    func openRetainedDraft() throws {
        let entry = try button("subscription-add")
        try require(entry.label == "继续草稿", "Reopen only the retained same-ID draft; never create a replacement")
        try tap(entry)
        try wait("The original raw draft must reopen") { app.textFields["subscription-name"].exists }
        try requireFields()
    }
    func closeEditor() throws {
        try tap(try labeledButton("保留草稿并关闭"))
        try wait("Normal editor close must preserve its draft") {
            !app.textFields["subscription-name"].exists && app.buttons["subscription-add"].label == "继续草稿"
        }
    }
    func closeReadHosts() throws {
        try tap(try labeledButton("关闭订阅管理"))
        try wait("Return to the original source host") { app.buttons["online-close-sources"].isHittable }
        try require(try sourceToolsSourceLabels(app) == proof.sourceLabels, "Read/review cannot replace the original sources")
        try tap(try button("online-close-sources"))
        try wait("Return to the original workspace") { app.buttons["online-close-workspace"].isHittable }
        try tap(try button("online-close-workspace"))
        try wait("Normal return to the original shelf") { app.buttons["更多书架操作"].isHittable }
    }
    func discardOwnedDraft() throws {
        try require(wasAbsent && createdDraft && !discardedCreatedDraft,
            "Never discard an original user draft")
        if !app.textFields["subscription-name"].exists { try openRetainedDraft() }
        try requireFields()
        let discard = try labeledButton("放弃草稿")
        try reveal(discard, in: try editorScroll()); try tap(discard)
        let alert = app.alerts["放弃这个草稿？"]
        try wait("The actual owned-draft discard confirmation must appear") { alert.exists }
        try require(alert.staticTexts["已保存的订阅不受影响。"].exists
            && alert.buttons["放弃"].isHittable && alert.buttons["取消"].exists,
            "Discard only this method's editor draft, never the saved subscription")
        keepScreenshot(app, name: "subscription-review-owned-draft-discard-confirmation")
        alert.buttons["放弃"].tap()
        try wait("The test-created draft must be withdrawn through its normal UI") {
            !app.textFields["subscription-name"].exists && app.buttons["subscription-add"].label == "添加"
        }
        discardedCreatedDraft = true
        try requireOriginalRow()
    }
    addTeardownBlock {
        if createdDraft && !discardedCreatedDraft {
            cleanupDeadline = ProcessInfo.processInfo.systemUptime + 45
            do {
                try require(app.state == .runningForeground, "Owned draft cleanup requires its known foreground App; no relaunch fallback")
                let reviewAlert = app.alerts["使用本次核对的编辑基线？"]
                if reviewAlert.exists { try tap(reviewAlert.buttons["取消"]) }
                try require(!app.alerts.firstMatch.exists, "Never accept an unknown alert during owned cleanup")
                try discardOwnedDraft()
            } catch {
                let result = XCTAttachment(string: "OWNED_DRAFT_CLEANUP_NOT_COMPLETED\nrunID=\(proof.runID)\nDo not discard any other draft or alter preferences externally. Root must inspect the same-run stopped snapshot before further work.")
                result.name = "subscription-review-owned-cleanup-required"; result.lifetime = .keepAlways; self.add(result)
                XCTFail("The method-created draft could not be safely withdrawn through native UI: \(error)")
            }
        }
    }
    app.launch()
    try openSubscriptions()
    let entry = try button("subscription-add")
    try require(entry.label == (wasAbsent ? "添加" : "继续草稿"), "UI draft presence must agree with the exact stopped-state bytes")
    if wasAbsent {
        let check = try button("subscription-check:\(original.id)")
        let scroll = app.scrollViews["subscription-scroll"]
        try reveal(check, in: scroll)
        let edits = scroll.buttons.matching(NSPredicate(format: "label == %@", "编辑")).allElementsBoundByIndex.filter {
            $0.isHittable && $0.isEnabled && abs($0.frame.midY - check.frame.midY) < 24
        }
        try require(edits.count == 1, "The Edit action must belong to this exact original subscription's control row")
        createdDraft = true // Ownership starts before the one real Edit tap.
        try tap(edits[0])
        try wait("Only the original DTO's editor draft may be created") { app.textFields["subscription-name"].exists }
        try requireFields()
    } else { try openRetainedDraft() }
    keepScreenshot(app, name: "subscription-review-original-raw-editor-fields")
    let review = try button("subscription-review-draft")
    try reveal(review, in: try editorScroll()); try tap(review)
    let editor = try editorScroll()
    // The comparison VStack's identifier is inherited by its AX children,
    // including the confirmation button. Bind real labels/types to this editor.
    let heading = editor.staticTexts.matching(NSPredicate(format: "label == %@", "当前订阅与保留草稿"))
    let identifierRows = editor.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "订阅编号："))
    let confirmButtons = editor.buttons.matching(NSPredicate(format: "label == %@", "确认核对，保留草稿"))
    try wait("Render the real local Core subscription/draft comparison without a provider request") {
        heading.count == 1 && identifierRows.count == 1 && confirmButtons.count == 1
    }
    let displayedID = String(identifierRows.element.label.dropFirst("订阅编号：".count))
    let numberFormatter = NumberFormatter()
    numberFormatter.locale = .current
    numberFormatter.numberStyle = .decimal
    numberFormatter.maximumFractionDigits = 0
    numberFormatter.generatesDecimalNumbers = true
    numberFormatter.isLenient = false
    let originalNumber = NSNumber(value: original.id)
    // Require the entire locale-formatted value as well as its exact integer
    // meaning; a numeric prefix or another subscription cannot pass.
    try require(numberFormatter.number(from: displayedID)?.decimalValue == originalNumber.decimalValue
        && numberFormatter.string(from: originalNumber) == displayedID
        && !editor.staticTexts["未找到原订阅"].exists,
        "The comparison must belong to the same actual saved subscription")
    let pairs = [(original.name, expected.name), (original.url, expected.url),
        (original.type == 0 ? "书源包" : "现有包类型 \(original.type)", expected.type == 0 ? "书源包" : "现有包类型 \(expected.type)"),
        (String(original.customOrder), expected.order), (original.autoUpdate ? "允许" : "关闭", expected.autoUpdate ? "允许" : "关闭")]
    for pair in pairs {
        try require(editor.staticTexts.matching(NSPredicate(format: "label == %@", "当前：" + pair.0)).count >= 1
            && editor.staticTexts.matching(NSPredicate(format: "label == %@", "草稿：" + pair.1)).count >= 1,
            "Every full current/draft field must be shown, without truncating its AX value")
    }
    try reveal(heading.element, in: editor)
    keepScreenshot(app, name: "subscription-review-actual-current-and-retained-fields")
    let confirmReview = confirmButtons.element
    try reveal(confirmReview, in: editor); try tap(confirmReview)
    let alert = app.alerts["使用本次核对的编辑基线？"]
    try wait("The production native baseline confirmation must appear") { alert.exists }
    try require(alert.buttons["确认核对"].exists && alert.buttons["取消"].isHittable
        && alert.staticTexts["全部草稿输入都会保留。本次确认不保存；之后另点保存会用草稿的全部配置更新订阅。"].exists,
        "The actual confirmation must explicitly separate baseline confirmation from Save")
    keepScreenshot(app, name: "subscription-review-native-baseline-confirmation-before-cancel")
    let actualAX = XCTAttachment(string: app.debugDescription); actualAX.name = "subscription-review-native-confirmation-actual-AX"
    actualAX.lifetime = .keepAlways; add(actualAX)
    alert.buttons["取消"].tap()
    try wait("Cancel must return to the same unchanged comparison") {
        !alert.exists && heading.count == 1 && confirmButtons.count == 1
    }
    try requireFields()
    try closeEditor(); try requireOriginalRow(); try closeReadHosts()
    app.terminate(); app.launch()
    try openSubscriptions(); try openRetainedDraft()
    let coldEditor = try editorScroll()
    try require(coldEditor.staticTexts.matching(NSPredicate(format: "label == %@", "当前订阅与保留草稿")).count == 0
        && coldEditor.buttons.matching(NSPredicate(format: "label == %@", "确认核对，保留草稿")).count == 0,
        "A cold editor must retain input without reviving the old read comparison")
    keepScreenshot(app, name: "subscription-review-cold-retained-original-fields")
    if createdDraft { try discardOwnedDraft() } else { try closeEditor() }
    try closeReadHosts()
    let facts: [String: Any] = ["schemaVersion": 1, "runID": proof.runID, "preproofSHA256": expectedProofSHA,
        "targetDeviceUDID": proof.targetDeviceUDID, "installedAppSHA256": proof.installedAppSHA256,
        "installedRunnerSHA256": proof.installedRunnerSHA256, "snapshotSHA256": proof.snapshotSHA256,
        "subscriptionSHA256": proof.subscriptionSHA256, "originalDraftSHA256": (proof.draftSHA256 as Any?) ?? NSNull(),
        "originalDraftIdentitySHA256": (proof.draftIdentitySHA256 as Any?) ?? NSNull(), "originalDraftAbsent": wasAbsent,
        "createdEditorDraft": createdDraft, "discardedOnlyCreatedDraft": discardedCreatedDraft,
        "reviewTapCount": 1, "baselineConfirmationCancelCount": 1, "coldLaunchCount": 1,
        "saveTapCount": 0, "applyTapCount": 0, "subscriptionDeleteTapCount": 0, "providerCheckTapCount": 0,
        "boundary": "Actual native read/review/Cancel and cold raw-field retention only. No baseline confirmation or Core write. Original private draft/companion JSON bytes, hidden id/type/update/baseline/revision, full subscription DTO, source definitions, original commands and user library require Root's independent same-run stopped postproof. New editor draft is discarded only when both original keys were absent. Artifact/target hashes are external preproof bindings, not bytes read by this UI method. No upstream freshness, authentication or full visual-parity claim."]
    let result = XCTAttachment(data: try JSONSerialization.data(withJSONObject: facts, options: [.prettyPrinted, .sortedKeys]), uniformTypeIdentifier: "public.json")
    result.name = "subscription-review-native-cancel-cold-retention-and-external-postproof-boundary"
    result.lifetime = .keepAlways; add(result)
}

/// Uses the exact existing subscription bound from a fresh, read-only
/// device snapshot through the UI test runner. This method never
/// creates/edits/deletes a subscription, changes a toggle or applies sources.
/// Real HTTP/admission failures stay FAIL; an empty diff is not a new release.
func testExistingRealSubscriptionPreviewForegroundInvalidationAndExplicitRecheckPreserveOriginalState() throws {
    let environment = ProcessInfo.processInfo.environment
    let subscriptionID = try XCTUnwrap(environment["READER_SUBSCRIPTION_OWNED_ID"],
                                        "Bind the current real Core subscription ID before running")
    let expectedName = try XCTUnwrap(environment["READER_SUBSCRIPTION_OWNED_NAME"],
                                     "Bind the current real Core subscription name before running")
    let expectedURL = try XCTUnwrap(environment["READER_REAL_SUBSCRIPTION_URL"],
                                    "Bind the current real saved URL before running")
    XCTAssertNotNil(Int64(subscriptionID), "The bound subscription ID must be a Core integer identity")
    XCTAssertTrue(expectedName.hasPrefix("原生订阅-"), "Use the existing owned subscription")
    XCTAssertEqual(expectedURL, "https://shuyuan-api.yiove.com/import/book-source-collection/3d9f811b-0831-4203-9fcb-3e8020f8aa2d",
                   "Use the original real provider URL, not a replacement package")
    let app = XCUIApplication(); app.launch()
    addTeardownBlock { self.subscriptionPreviewCloseOnlyKnownReadHosts(app) }
    openExistingSourceManagement(app)
    let originalSources = try sourceToolsSourceLabels(app)
    try sourceToolsRequire(!app.textViews["online-source-draft"].exists,
        "Do not open, replace or close an unknown source draft", app: app)
    let subscriptions = subscriptionPreviewButton("online-rule-subscriptions", app: app)
    try subscriptionPreviewReveal(subscriptions, app: app, scrollID: "online-source-scroll", towardTop: true)
    try sourceToolsRequire(subscriptions.isEnabled && subscriptions.isHittable, "Open only the existing subscription manager", app: app)
    subscriptions.tap()
    let addEntry = subscriptionPreviewButton("subscription-add", app: app)
    try sourceToolsRequire(addEntry.waitForExistence(timeout: 15), "Existing subscription list must open normally", app: app)
    let originalDraftEntryLabel = addEntry.label // Observe only; never open the draft.
    let name = subscriptionPreviewText("subscription:" + subscriptionID, app: app)
    let url = subscriptionPreviewText("subscription-url:" + subscriptionID, app: app)
    let check = subscriptionPreviewButton("subscription-check:" + subscriptionID, app: app)
    try subscriptionPreviewReveal(check, app: app, scrollID: "subscription-scroll", towardTop: true)
    try sourceToolsRequire(name.exists && name.label == expectedName && url.exists && url.label == expectedURL,
        "Require the entire original Core subscription identity and real saved URL; never create a replacement", app: app)
    try sourceToolsRequire(check.isEnabled && check.isHittable && !app.staticTexts["原操作待核对"].exists
        && !app.staticTexts["正在核对订阅操作"].exists && !app.textFields["subscription-url"].exists,
        "No unknown accepted operation or subscription editor may be touched", app: app)
    check.tap() // First explicit real fetch + Core preview; no apply.
    let apply = subscriptionPreviewButton("subscription-apply-selection", app: app)
    let invalid = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@", "subscription-preview-invalid:" + subscriptionID)).firstMatch
    try subscriptionPreviewWaitForActualPlan(app, apply: apply, check: check, invalid: invalid, phase: "first explicit check")
    let originalApplyLabel = apply.label
    let selectedCount = try subscriptionPreviewSelectionCount(apply, app: app)
    let firstRow = try subscriptionPreviewObserveOneActualDifference(subscriptionID: subscriptionID,
        selectedCount: selectedCount, app: app)
    let firstFacts: [String: Any] = ["subscriptionID": subscriptionID, "subscriptionName": expectedName,
        "subscriptionURL": expectedURL, "applyLabel": originalApplyLabel, "selectedSafeCount": selectedCount,
        "actualObservedRow": firstRow, "draftEntryLabel": originalDraftEntryLabel,
        "scope": "Actual real URL preview only. No remote-version publication/update/apply claim; no toggle changes."]
    let firstAttachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: firstFacts, options: [.prettyPrinted, .sortedKeys]), uniformTypeIdentifier: "public.json")
    firstAttachment.name = "subscription-preview-actual-original-identity-selection-and-observed-row"
    firstAttachment.lifetime = .keepAlways; add(firstAttachment)
    keepScreenshot(app, name: "subscription-preview-real-first-diff")

    XCUIDevice.shared.press(.home)
    try sourceToolsWait("Observe actual background transition; do not substitute a delay", timeout: 10) {
        app.state == .runningBackground || app.state == .runningBackgroundSuspended
    }
    app.activate()
    try sourceToolsWait("The same App must return to the foreground", timeout: 15) { app.state == .runningForeground }
    // This production detail reports read-state invalidation only. It is
    // not a successful source-update receipt or remote publication claim.
    let invalidTitle = app.staticTexts.matching(NSPredicate(format: "label == %@", "差异需要重新检查")).firstMatch
    try sourceToolsWait("The actual page-state title must be rendered after foreground return", timeout: 30) {
        invalid.exists && invalidTitle.exists
    }
    try subscriptionPreviewReveal(invalidTitle, app: app, scrollID: "subscription-scroll", towardTop: true)
    try sourceToolsWait("Actual ReaderPageState must retain the stale preview until explicit recheck", timeout: 30) {
        invalid.exists && app.staticTexts["差异需要重新检查"].exists
            && app.staticTexts["订阅检查状态已变化，请重新检查差异。"].exists
            && apply.exists && apply.label == originalApplyLabel && !apply.isEnabled
    }
    try sourceToolsRequire(addEntry.label == originalDraftEntryLabel,
        "Scene transitions must not replace the untouched subscription draft entry", app: app)
    keepScreenshot(app, name: "subscription-preview-actual-read-state-requires-explicit-recheck")
    if let switchID = firstRow["switchIdentifier"] {
        let toggle = subscriptionPreviewSwitch(switchID, app: app)
        try subscriptionPreviewReveal(toggle, app: app, scrollID: "subscription-scroll")
        try sourceToolsRequire(toggle.exists && !toggle.isEnabled && toggle.label == firstRow["switchLabel"]
            && (toggle.value as? String) == firstRow["switchValue"],
            "The original safe source toggle must retain its exact selection and become disabled", app: app)
    }
    if let rowID = firstRow["kindIdentifier"] {
        let row = subscriptionPreviewText(rowID, app: app)
        try subscriptionPreviewReveal(row, app: app, scrollID: "subscription-scroll")
        try sourceToolsRequire(row.label == firstRow["kindLabel"], "The same actual old difference must remain visible", app: app)
    } else {
        try sourceToolsRequire(firstRow["actualEmptyDiff"] == "true" && app.staticTexts["订阅没有变更"].exists,
            "A real empty preview must remain empty; it is not update/publication evidence", app: app)
    }
    try sourceToolsRequire(apply.label == originalApplyLabel && !apply.isEnabled,
        "No scene callback may replace the retained selection or enable Apply", app: app)
    keepScreenshot(app, name: "subscription-preview-old-actual-diff-and-selection-disabled")

    let retry = app.buttons.matching(NSPredicate(format: "label == %@", "重新检查"))
    try sourceToolsRequire(retry.count == 1, "Only the actual ReaderPageState recheck action may start the second check", app: app)
    try subscriptionPreviewReveal(retry.element, app: app, scrollID: "subscription-scroll", towardTop: true)
    try sourceToolsRequire(retry.element.isHittable && retry.element.isEnabled, "The normal explicit recheck must be available", app: app)
    retry.element.tap() // Second and final explicit fetch/preview; still no apply.
    try subscriptionPreviewWaitForActualPlan(app, apply: apply, check: check, invalid: invalid, phase: "explicit PageState recheck")
    let secondCount = try subscriptionPreviewSelectionCount(apply, app: app)
    try sourceToolsRequire(addEntry.label == originalDraftEntryLabel, "Explicit reads must retain the untouched draft entry", app: app)
    let finalFacts: [String: Any] = ["subscriptionID": subscriptionID, "subscriptionURL": expectedURL,
        "secondApplyLabel": apply.label, "secondSelectedSafeCount": secondCount,
        "safeToggleEvidence": firstRow["switchIdentifier"] == nil ? "not applicable: actual first preview has zero safe items" : "one actual source toggle retained and disabled",
        "normalUIActions": "open existing subscription; explicit check; Home; activate; explicit PageState recheck; normal exits",
        "remotePublicationVerified": false, "sourceApplyRequested": false, "businessMutationRequested": false]
    let finalAttachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: finalFacts, options: [.prettyPrinted, .sortedKeys]), uniformTypeIdentifier: "public.json")
    finalAttachment.name = "subscription-preview-real-explicit-recheck-scope-and-empty-safe-boundary"
    finalAttachment.lifetime = .keepAlways; add(finalAttachment)
    keepScreenshot(app, name: "subscription-preview-real-explicit-recheck-restored")
    let close = app.buttons.matching(NSPredicate(format: "label == %@", "关闭订阅管理"))
    try sourceToolsRequire(close.count == 1 && close.element.isHittable, "Exit through the same normal subscription host", app: app)
    close.element.tap()
    try sourceToolsRequire(subscriptions.waitForExistence(timeout: 15), "Normal close returns to the original source host", app: app)
    try sourceToolsRequire(try sourceToolsSourceLabels(app) == originalSources,
        "The original sources must remain represented after the read-only journey", app: app)
    leaveExistingSourceManagement(app)
}

func subscriptionPreviewWaitForActualPlan(_ app: XCUIApplication, apply: XCUIElement,
                                                  check: XCUIElement, invalid: XCUIElement, phase: String) throws {
    try sourceToolsWait("Actual remote subscription terminal: " + phase, timeout: 180) {
        (apply.exists && check.exists && check.isEnabled && !invalid.exists)
            || app.staticTexts["订阅检查未完成"].exists
    }
    try sourceToolsRequire(apply.exists && check.isEnabled && !invalid.exists
        && !app.staticTexts["订阅检查未完成"].exists && !app.staticTexts["正在检查订阅"].exists,
        "The actual URL fetch/encoding/admission/preview must succeed; failures are FAIL, without fallback: " + phase, app: app)
}

func subscriptionPreviewSelectionCount(_ apply: XCUIElement, app: XCUIApplication) throws -> Int {
    let pieces = apply.label.split(separator: " ")
    try sourceToolsRequire(pieces.count == 3 && pieces.first == "应用所选" && pieces.last == "项",
        "Observe the production Apply label without replacing actual selection", app: app)
    let count = try XCTUnwrap(Int(pieces[1])); try sourceToolsRequire(count >= 0, "Actual selected item count", app: app)
    return count
}

func subscriptionPreviewObserveOneActualDifference(subscriptionID: String, selectedCount: Int,
                                                           app: XCUIApplication) throws -> [String: String] {
    let changePrefix = "subscription-change:" + subscriptionID + ":"
    let kindPrefix = "subscription-change-kind:" + subscriptionID + ":"
    if selectedCount > 0 {
        let toggle = app.switches.matching(NSPredicate(format: "identifier BEGINSWITH %@", changePrefix)).firstMatch
        try subscriptionPreviewReveal(toggle, app: app, scrollID: "subscription-scroll")
        try sourceToolsRequire(toggle.isEnabled && (toggle.value as? String) == "1",
            "A fresh real preview must expose an actual selected safe item", app: app)
        let kindID = kindPrefix + String(toggle.identifier.dropFirst(changePrefix.count))
        let kind = subscriptionPreviewText(kindID, app: app)
        try sourceToolsRequire(kind.exists && ["新增", "可更新"].contains(kind.label), "Full original safe source identity and kind", app: app)
        return ["switchIdentifier": toggle.identifier, "switchLabel": toggle.label,
            "switchValue": try XCTUnwrap(toggle.value as? String), "kindIdentifier": kindID, "kindLabel": kind.label]
    }
    let empty = app.staticTexts["订阅没有变更"]
    let row = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", kindPrefix)).firstMatch
    if !empty.exists { try subscriptionPreviewReveal(row, app: app, scrollID: "subscription-scroll") }
    if row.exists { return ["kindIdentifier": row.identifier, "kindLabel": row.label] }
    try sourceToolsRequire(empty.exists, "Zero safe items must retain an actual unsafe/unchanged difference or the real empty state", app: app)
    return ["actualEmptyDiff": "true"]
}

// Full predicates preserve every source-URL byte beyond XCTest's subscript limit.
func subscriptionPreviewText(_ id: String, app: XCUIApplication) -> XCUIElement {
    app.staticTexts.matching(NSPredicate(format: "identifier == %@", id)).firstMatch
}
func subscriptionPreviewButton(_ id: String, app: XCUIApplication) -> XCUIElement {
    app.buttons.matching(NSPredicate(format: "identifier == %@", id)).firstMatch
}
func subscriptionPreviewSwitch(_ id: String, app: XCUIApplication) -> XCUIElement {
    app.switches.matching(NSPredicate(format: "identifier == %@", id)).firstMatch
}
func subscriptionPreviewReveal(_ element: XCUIElement, app: XCUIApplication,
                                       scrollID: String, towardTop: Bool = false) throws {
    let scroll = app.scrollViews.matching(NSPredicate(format: "identifier == %@", scrollID)).firstMatch
    try sourceToolsRequire(scroll.exists, "The existing native scroll host is required", app: app)
    for _ in 0..<24 {
        if element.exists && element.frame.width > 0 && element.frame.height > 0
            && element.frame.intersection(scroll.frame).height > 8 { return }
        if towardTop { scroll.swipeDown() } else { scroll.swipeUp() }
    }
    try sourceToolsRequire(false, "Reveal only the exact actual UI element through ordinary scrolling: " + element.identifier, app: app)
}
func subscriptionPreviewCloseOnlyKnownReadHosts(_ app: XCUIApplication) {
    guard app.state == .runningForeground, !app.textViews["online-source-draft"].exists,
          !app.textFields["subscription-url"].exists, !app.alerts.firstMatch.exists else { return }
    let close = app.buttons.matching(NSPredicate(format: "label == %@", "关闭订阅管理")).firstMatch
    if close.exists && close.isHittable { close.tap() }
    let search = subscriptionPreviewButton("online-close-sources", app: app)
    if search.exists && search.isHittable { search.tap() }
    let workspace = subscriptionPreviewButton("online-close-workspace", app: app)
    if workspace.exists && workspace.isHittable { workspace.tap() }
}

/// One normal real URL read reaches the existing UTF-8/replacement consumer.
/// Only Cancel is selected. This does not prove URLSession cancellation,
/// JSON save/import, an upstream new version or a newly installed source.
func testExistingRealSourceLinkReadReplacementCancelledAndColdReopenPreserveExactDraft() throws {
    let expectedSHA = "f26fa3bd2c9928f8a40a374e5af09dd747a484ff5094f8baf19b880c6f8ea322"
    let expectedBytes = 5606
    let expectedURL = "https://shuyuan-api.yiove.com/import/book-source-collection/3d9f811b-0831-4203-9fcb-3e8020f8aa2d"
    let expectedMessage = "导入链接中的书源将覆盖当前未保存的内容。取消可保留原草稿。"
    let app = XCUIApplication(); app.launch()
    openExistingSourceManagement(app)
    let originalSources = try sourceToolsSourceLabels(app)
    try sourceToolsRequire(originalSources.count == 3
        && originalSources["online-source:https://dushu.baidu.com/"] == "百度小说"
        && originalSources["online-source:https://m.idejian.com"] == "得间小说",
        "Use the same actual existing three-source library, preserving its third source", app: app)
    assertPreservedSourceDraft(app, sha: expectedSHA, bytes: expectedBytes)
    keepScreenshot(app, name: "source-link-original-complete-unsaved-draft-before-read")
    closePreservedSourceDraft(app)
    try sourceToolsRequire(try sourceToolsSourceLabels(app) == originalSources,
        "Observing and normally closing the original editor must preserve all original source identities", app: app)
    try sourceToolsRequire(!app.alerts.firstMatch.exists && !app.staticTexts["原操作待核对"].exists
        && !app.staticTexts["书源操作未完成"].exists,
        "Do not proceed under an unrelated pending operation, error or confirmation", app: app)

    let fields = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "书源包链接"))
    try sourceToolsRequire(fields.count == 1 && fields.element.isEnabled && fields.element.isHittable,
        "Require the actual unique normal source-package URL field", app: app)
    let initialValue = try XCTUnwrap(fields.element.value as? String)
    try sourceToolsRequire(initialValue.isEmpty || initialValue == "书源包链接",
        "Do not overwrite an existing user-entered link", app: app)
    fields.element.tap(); fields.element.typeText(expectedURL)
    try sourceToolsRequire(fields.count == 1 && fields.element.value as? String == expectedURL,
        "The complete original real subscription URL must be entered through normal UI", app: app)
    let reads = app.buttons.matching(NSPredicate(format: "label == %@", "读取"))
    try sourceToolsRequire(reads.count == 1 && reads.element.isEnabled && reads.element.isHittable,
        "Use exactly one ordinary visible source-link read action", app: app)
    keepScreenshot(app, name: "source-link-exact-real-url-before-only-read")
    reads.element.tap()
    let replacement = app.alerts["替换当前书源草稿？"]
    // Host's real read deadline is 30 seconds. Observe its actual terminal,
    // allowing UI delivery time; never race a close or fabricate a response.
    try sourceToolsWait("The real source-link read must reach replacement confirmation or an actual error", timeout: 70) {
        replacement.exists || app.staticTexts["书源操作未完成"].exists
    }
    try sourceToolsRequire(replacement.exists && !app.staticTexts["书源操作未完成"].exists,
        "Real HTTP/UTF-8 failure is FAIL; only the actual replacement consumer satisfies this journey", app: app)
    let completeMessage = replacement.staticTexts.matching(NSPredicate(format: "label == %@", expectedMessage))
    try sourceToolsRequire(completeMessage.count == 1 && completeMessage.element.label.contains("导入链接中的书源"),
        "Require the entire actual link-replacement message, including its incoming origin and preservation consequence", app: app)
    let facts: [String: Any] = ["actualInputURL": expectedURL,
        "originalDraftSHA256": expectedSHA, "originalDraftUTF8Bytes": expectedBytes,
        "originalSourceLabels": originalSources,
        "actualAlertTexts": replacement.staticTexts.allElementsBoundByIndex.map(\.label),
        "actualReplacementMessage": completeMessage.element.label,
        "sourceSaveRequested": false, "replacementAccepted": false,
        "urlSessionCancellationVerified": false, "remoteNewVersionVerified": false]
    let terminal = XCTAttachment(data: try JSONSerialization.data(withJSONObject: facts, options: [.prettyPrinted, .sortedKeys]),
        uniformTypeIdentifier: "public.json")
    terminal.name = "source-link-real-read-terminal-and-original-input-binding"; terminal.lifetime = .keepAlways; add(terminal)
    keepScreenshot(app, name: "source-link-actual-full-replacement-confirmation-before-cancel")
    let cancellations = replacement.buttons.matching(NSPredicate(format: "label == %@", "取消"))
    try sourceToolsRequire(cancellations.count == 1 && cancellations.element.isEnabled && cancellations.element.isHittable,
        "Only cancel the actual original-draft replacement; never accept or save", app: app)
    cancellations.element.tap()
    try sourceToolsWait("Cancellation must dismiss only the actual replacement confirmation", timeout: 5) { !replacement.exists }
    try subscriptionPreviewReveal(app.buttons["导入 JSON"], app: app, scrollID: "online-source-scroll", towardTop: true)
    assertPreservedSourceDraft(app, sha: expectedSHA, bytes: expectedBytes)
    closePreservedSourceDraft(app)
    try sourceToolsRequire(try sourceToolsSourceLabels(app) == originalSources,
        "The real URL read and Cancel must leave every original source identity/name unchanged", app: app)
    leaveExistingSourceManagement(app)

    // Cold startup follows normal parent exit and the completed read.
    // No source save/import/delete, draft edit or source update is submitted.
    app.terminate(); app.launch()
    openExistingSourceManagement(app)
    try sourceToolsRequire(try sourceToolsSourceLabels(app) == originalSources,
        "Cold startup must retain the same original source identities/names", app: app)
    assertPreservedSourceDraft(app, sha: expectedSHA, bytes: expectedBytes)
    keepScreenshot(app, name: "source-link-original-full-draft-cold-reopened-after-cancel")
    closePreservedSourceDraft(app)
    try sourceToolsRequire(try sourceToolsSourceLabels(app) == originalSources,
        "Normal cold-session editor close must still retain all original source projections", app: app)
    leaveExistingSourceManagement(app)
}
}
