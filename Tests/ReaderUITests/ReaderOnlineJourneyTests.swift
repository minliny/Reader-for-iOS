import XCTest
import UIKit
import CryptoKit

/// Wire shape of the runtime receipt's pending operations, shared by the
/// online journey and download-control preproofs.
struct PendingOperation: Decodable {
    let operationID: String
    let method: String
    let scope: String
    let commandSHA256: String
    let completed: Bool
    let resultPresent: Bool
    let failurePresent: Bool
    let sourceId: String
    let bookId: String
    let title: String
}

final class ReaderOnlineJourneyTests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    /// The Runner records the original phone package's read-only hash/size.
    /// This opens its existing Baidu source's native sheet and closes it;
    /// no source import, form submission or credential save is requested.
    func testExistingRealBaiduLoginSheetOpensAndCancelsWithoutChangingSourceOrShelfIdentities() throws {
#if targetEnvironment(simulator)
        XCTFail("This journey requires the original physical iPhone")
        throw SourceToolsFailure.prerequisite
#endif
        let environment = ProcessInfo.processInfo.environment
        let packageSHA = "f26fa3bd2c9928f8a40a374e5af09dd747a484ff5094f8baf19b880c6f8ea322"
        try sourceToolsRequire(UIDevice.current.userInterfaceIdiom == .phone
            && environment["READER_SOURCE_LOGIN_PACKAGE_SHA256"] == packageSHA
            && environment["READER_SOURCE_LOGIN_PACKAGE_BYTES"] == "5606",
            "Require a fresh read-only observation of the original phone's 5606-byte package; this method never provisions it", app: nil)
        let sourceID = "https://dushu.baidu.com/"
        let app = XCUIApplication()
        app.launch()
        try sourceToolsRequire(app.buttons["更多书架操作"].waitForExistence(timeout: 20),
            "The original shelf must load before entering source management", app: app)
        func shelfEntries() throws -> [String: String] {
            let entries = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ OR identifier == %@",
                "book-", "shelf-continue-card")).allElementsBoundByIndex
            try sourceToolsRequire(!entries.isEmpty && Set(entries.map(\.identifier)).count == entries.count
                && entries.contains(where: \.isHittable), "Require existing unambiguous shelf reading entries", app: app)
            return Dictionary(uniqueKeysWithValues: entries.map { ($0.identifier, $0.label) })
        }
        let originalShelf = try shelfEntries()
        openExistingSourceManagement(app)
        try sourceToolsRequire(!app.textViews["online-source-draft"].exists,
            "An existing source draft must remain untouched", app: app)
        let originalSources = try sourceToolsSourceLabels(app)
        try sourceToolsRequire(originalSources["online-source:" + sourceID] == "百度小说"
            && originalSources["online-source:https://m.idejian.com"] == "得间小说",
            "Require the two original saved package identities; no alternate source may be imported", app: app)
        let login = app.buttons.matching(identifier: "online-source-login:" + sourceID)
        try sourceToolsRequire(login.count == 1, "The Baidu login action must have one exact source-bound AX identity", app: app)
        let scroll = app.scrollViews["online-source-scroll"]
        for _ in 0..<6 {
            if login.element.isHittable { break }
            try sourceToolsRequire(scroll.exists && scroll.isHittable, "The actual source list must remain scrollable", app: app)
            scroll.swipeUp()
        }
        try sourceToolsRequire(login.element.isEnabled && login.element.isHittable,
            "The exact existing Baidu action must be reachable by normal source-list scrolling", app: app)
        let close = app.buttons.matching(identifier: "online-source-login-close")
        addTeardownBlock {
            if close.count == 1, close.element.isHittable { close.element.tap() }
        }
        login.element.tap()
        try sourceToolsWait("The real source login sheet must expose its native close control and WKWebView", timeout: 20) {
            close.count == 1 && close.element.isHittable && app.webViews.count >= 1
        }
        let title = app.staticTexts.matching(identifier: "online-source-login-title:" + sourceID)
        try sourceToolsRequire(title.count == 1 && title.element.label == "百度小说",
            "The sheet's source title must identify the same original Baidu source", app: app)
        let provenance = XCTAttachment(string: "sourceId=\(sourceID)\noriginalPackageSHA256=\(packageSHA)\noriginalPackageBytes=5606\nroute=existing source -> native WKWebView sheet -> close\nNo Complete Login, password input, source mutation or Cookie save.\nOrigin reachability, anonymous Cookie acquisition, authentication and relative loginUrl remain OPEN.")
        provenance.name = "existing-real-baidu-native-login-sheet-cancel-boundary"
        provenance.lifetime = .keepAlways; add(provenance)
        keepScreenshot(app, name: "existing-real-baidu-native-login-sheet-before-cancel")
        close.element.tap()
        try sourceToolsWait("Closing must retire only the sheet and reveal original source management", timeout: 10) {
            close.count == 0 && app.webViews.count == 0 && app.buttons["online-close-sources"].isHittable
        }
        try sourceToolsRequire(try sourceToolsSourceLabels(app) == originalSources && login.count == 1,
            "Closing without saving must retain every original visible source identity and its Baidu login entry", app: app)
        leaveExistingSourceManagement(app)
        try sourceToolsRequire(try shelfEntries() == originalShelf,
            "Returning must preserve the original shelf and reading-entry identities", app: app)
        keepScreenshot(app, name: "existing-real-baidu-login-cancel-returned-original-shelf")
    }

    /// The Runner binds an existing, real source-file draft before this method.
    /// This cancels replacement and reselects those same real file bytes. It
    /// never edits the draft or submits a Core source import/save.
    func testExistingRealSourceDraftCancelledReplacementAndColdReopenPreserveExactInput() throws {
        let environment = ProcessInfo.processInfo.environment
        let expectedSHA = try XCTUnwrap(environment["READER_SOURCE_DRAFT_EXPECTED_SHA256"])
        let expectedBytes = try XCTUnwrap(Int(environment["READER_SOURCE_DRAFT_EXPECTED_BYTES"] ?? ""))
        XCTAssertEqual(expectedSHA.count, 64)
        XCTAssertGreaterThan(expectedBytes, 0)
        let app = XCUIApplication()
        app.launch()
        openExistingSourceManagement(app)
        assertPreservedSourceDraft(app, sha: expectedSHA, bytes: expectedBytes)
        closePreservedSourceDraft(app)

        let edits = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "online-source-edit:"))
        XCTAssertGreaterThan(edits.count, 0, "An actual already saved source is required; no source is generated or imported here.")
        let edit = edits.element(boundBy: 0)
        let sourceIdentity = edit.identifier
        XCTAssertTrue(edit.isHittable, app.debugDescription)
        edit.tap()
        let alert = app.alerts["替换当前书源草稿？"]
        XCTAssertTrue(alert.waitForExistence(timeout: 10), "Editing a different saved source must protect the existing unsaved real-file draft.\n" + app.debugDescription)
        let identity = XCTAttachment(string: "incomingSavedSource=\(sourceIdentity)\noriginalDraftSHA256=\(expectedSHA)\noriginalDraftUTF8Bytes=\(expectedBytes)\nNo save, text edit, confirmation acceptance or Core mutation is requested.")
        identity.name = "real-source-draft-cancelled-replacement-identity"
        identity.lifetime = .keepAlways
        add(identity)
        keepScreenshot(app, name: "real-source-draft-replacement-requires-confirmation")
        let cancel = alert.buttons["取消"]
        XCTAssertTrue(cancel.isHittable)
        cancel.tap()
        waitFor(alert, timeout: 5, message: "Cancellation must dismiss only the replacement confirmation") { !$0.exists }
        assertPreservedSourceDraft(app, sha: expectedSHA, bytes: expectedBytes)
        closePreservedSourceDraft(app)
        leaveExistingSourceManagement(app)

        // Cold startup follows the normal parent return, with no accepted save.
        app.terminate()
        app.launch()
        openExistingSourceManagement(app)
        assertPreservedSourceDraft(app, sha: expectedSHA, bytes: expectedBytes)
        keepScreenshot(app, name: "real-source-draft-cold-reopened-exact-input")
        closePreservedSourceDraft(app)
        let file = app.buttons["online-source-file"]
        revealSourceFile(file, app: app)
        if file.isHittable {
            file.tap()
        } else {
            // SwiftUI may expose the visible toolbar button as non-hittable
            // while its native screen coordinate remains actionable. Keep
            // the real file picker path; do not turn that AX quirk into a
            // product-flow failure.
            file.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
        selectProvisionedSourcePackage(in: app)
        assertSourceDraftValue(app, sha: expectedSHA, bytes: expectedBytes)
        keepScreenshot(app, name: "real-source-draft-same-original-file-read-without-save")
        closePreservedSourceDraft(app)
        leaveExistingSourceManagement(app)
    }

    /// Uses one source already present in the real saved source library and
    /// currently disabled by the user. The method temporarily enables that
    /// exact source through the public management UI, performs one real
    /// search, observes its failure/empty outcome alongside the two existing
    /// enabled sources, then restores the disabled state through the same UI.
    /// No source JSON, URL, network response, delay, or result is fabricated.
    func testExistingRealDisabledSourceFailureIsolatedFromEnabledSearchResultsAndRestored() throws {
        let disabledSourceID = "http://199.33.126.51"
        let enabledSourceIDs = ["https://m.idejian.com", "https://dushu.baidu.com/"]
        let keyword = "剑来"
        let app = XCUIApplication()
        var changed = false
        var restored = false

        func toggle(_ sourceID: String) -> XCUIElement {
            app.switches["online-source-enabled:\(sourceID)"]
        }
        func toggleValue(_ sourceID: String) -> String? {
            toggle(sourceID).value as? String
        }
        func waitToggle(_ sourceID: String, _ expected: String) throws {
            try sourceToolsWait("The existing source toggle did not settle to \(expected): \(sourceID)", timeout: 30) {
                toggleValue(sourceID) == expected
            }
        }
        func closeSourcesKeepWorkspace() throws {
            let close = app.buttons["online-close-sources"]
            if close.exists, close.isHittable { close.tap() }
            try sourceToolsRequire(app.buttons["online-search-submit"].waitForExistence(timeout: 10),
                "Return to the actual search workspace", app: app)
        }
        func restoreDisabledSource() {
            guard changed, app.state != .notRunning else { return }
            if !toggle(disabledSourceID).exists {
                if app.buttons["online-open-sources"].exists, app.buttons["online-open-sources"].isHittable {
                    app.buttons["online-open-sources"].tap()
                    _ = app.buttons["online-source-file"].waitForExistence(timeout: 10)
                }
            }
            let sourceToggle = toggle(disabledSourceID)
            if sourceToggle.exists, (sourceToggle.value as? String) == "1" {
                sourceToggle.tap()
                try? sourceToolsWait("Restore the existing disabled source in teardown", timeout: 30) {
                    (sourceToggle.value as? String) == "0"
                }
            }
            restored = sourceToggle.exists && (sourceToggle.value as? String) == "0"
            if app.buttons["online-close-sources"].exists, app.buttons["online-close-sources"].isHittable {
                app.buttons["online-close-sources"].tap()
            }
            if app.buttons["online-close-workspace"].exists, app.buttons["online-close-workspace"].isHittable {
                app.buttons["online-close-workspace"].tap()
            }
        }
        addTeardownBlock { restoreDisabledSource() }

        app.launch()
        openExistingSourceManagement(app)
        let sourceRows = try sourceToolsSourceLabels(app)
        try sourceToolsRequire(sourceRows["online-source:\(disabledSourceID)"] == "👍 同人圈",
            "Require the existing disabled source identity and name; no substitute source is allowed", app: app)
        for sourceID in enabledSourceIDs {
            try sourceToolsRequire(toggleValue(sourceID) == "1",
                "The two known real sources must remain enabled before this search", app: app)
        }
        try sourceToolsRequire(toggleValue(disabledSourceID) == "0",
            "The historical real source must start disabled", app: app)
        let before = XCTAttachment(string: "disabledSource=\(disabledSourceID)\nname=👍 同人圈\nenabledSources=\(enabledSourceIDs.joined(separator: ","))\nkeyword=\(keyword)")
        before.name = "real-disabled-source-before-enable"; before.lifetime = .keepAlways; add(before)

        toggle(disabledSourceID).tap(); changed = true
        try waitToggle(disabledSourceID, "1")
        try closeSourcesKeepWorkspace()

        let query = app.textFields["online-search-query"]
        // SwiftUI's empty TextField can expose nil through XCTest AX while
        // its placeholder is rendered as "书名或作者". Accept that native
        // empty representation without treating it as a retained query.
        let queryValue = query.value as? String
        try sourceToolsRequire(query.waitForExistence(timeout: 10) && (queryValue == "书名或作者" || queryValue == "" || queryValue == nil),
            "The real search query must start empty", app: app)
        query.tap(); query.typeText(keyword)
        app.buttons["online-search-submit"].tap()
        try sourceToolsWait("Wait for this actual mixed-source search to settle", timeout: 180) {
            !app.buttons["online-search-stop"].exists
        }
        let failures = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "个书源未完成"))
        let candidates = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "online-result:"))
            .allElementsBoundByIndex
        let enabledResults = candidates.filter { button in
            enabledSourceIDs.contains { button.identifier.contains($0 + "|") }
        }
        let resultFacts: [String: Any] = [
            "disabledSourceID": disabledSourceID,
            "enabledSourceIDs": enabledSourceIDs,
            "keyword": keyword,
            "failureMessageCount": failures.count,
            "allResultIdentifiers": candidates.map(\.identifier),
            "enabledResultIdentifiers": enabledResults.map(\.identifier),
            "restoredAfterTest": false
        ]
        let resultAttachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: resultFacts, options: [.prettyPrinted, .sortedKeys]), uniformTypeIdentifier: "public.json")
        resultAttachment.name = "real-disabled-source-failure-isolation-outcome"; resultAttachment.lifetime = .keepAlways; add(resultAttachment)
        try sourceToolsRequire(failures.count == 1,
            "The actual disabled-source request must surface one public failure indicator; no synthetic failure is accepted", app: app)
        try sourceToolsRequire(!enabledResults.isEmpty,
            "At least one existing enabled source must retain real results while the disabled-source failure is shown", app: app)

        try closeSourcesKeepWorkspace()
        app.buttons["online-close-workspace"].tap()
        XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 10))
        app.buttons["更多书架操作"].tap(); app.buttons["搜索与书源"].tap(); app.buttons["online-open-sources"].tap()
        XCTAssertTrue(toggle(disabledSourceID).waitForExistence(timeout: 10))
        if (toggleValue(disabledSourceID) == "1") { toggle(disabledSourceID).tap() }
        try waitToggle(disabledSourceID, "0")
        restored = true
        try sourceToolsRequire(try sourceToolsSourceLabels(app)["online-source:\(disabledSourceID)"] == "👍 同人圈",
            "Restoring the real source must preserve its original identity and definition", app: app)
        let after = XCTAttachment(string: "disabledSource=\(disabledSourceID)\nenabled=\(toggleValue(disabledSourceID) ?? "unknown")\nrestored=true")
        after.name = "real-disabled-source-restored-disabled"; after.lifetime = .keepAlways; add(after)
        try closeSourcesKeepWorkspace(); app.buttons["online-close-workspace"].tap()
        XCTAssertTrue(restored)
    }

    /// Stop a real search as soon as the public stop control appears. The two
    /// enabled sources and the real keyword come from the existing saved
}

private extension Array {
    var sourceToolsOnly: Element? { count == 1 ? first : nil }
}
