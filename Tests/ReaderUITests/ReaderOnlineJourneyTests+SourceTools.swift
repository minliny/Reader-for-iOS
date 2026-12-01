import XCTest
import UIKit
import CryptoKit

extension ReaderOnlineJourneyTests {
func testExistingRealSourceDraftValidationExportFileReturnAndDiagnosticPreserveOriginalSources() throws {
    let environment = ProcessInfo.processInfo.environment
    let expectedSHA = try XCTUnwrap(environment["READER_SOURCE_DRAFT_EXPECTED_SHA256"])
    let expectedBytes = try XCTUnwrap(Int(environment["READER_SOURCE_DRAFT_EXPECTED_BYTES"] ?? ""))
    try sourceToolsRequire(expectedSHA == "f26fa3bd2c9928f8a40a374e5af09dd747a484ff5094f8baf19b880c6f8ea322" && expectedBytes == 5606,
                           "Require the existing complete real two-source package; no substitute draft", app: nil)
    let app = XCUIApplication(); app.launch()
    openExistingSourceManagement(app)
    let originalSources = try sourceToolsSourceLabels(app)
    try sourceToolsRequire(originalSources.count == 3 && originalSources["online-source:https://dushu.baidu.com/"] == "百度小说"
                           && originalSources["online-source:https://m.idejian.com"] == "得间小说",
                           "Use the actual saved three-source library, preserving its third source", app: app)
    assertPreservedSourceDraft(app, sha: expectedSHA, bytes: expectedBytes)
    let validation = app.buttons.matching(NSPredicate(format: "label == %@", "校验"))
    try sourceToolsRequire(validation.count == 1 && validation.element.isHittable && validation.element.isEnabled,
                           "Use the existing explicit Core validation action", app: app)
    validation.element.tap()
    try sourceToolsWait("Both real definitions must return the actual unsaved Core validation result", timeout: 75) {
        app.staticTexts["百度小说 · 结构校验通过，尚未保存"].exists && app.staticTexts["得间小说 · 结构校验通过，尚未保存"].exists
            && !app.staticTexts["正在校验"].exists
    }
    assertSourceDraftValue(app, sha: expectedSHA, bytes: expectedBytes)
    keepScreenshot(app, name: "source-tools-actual-two-definition-explicit-validation")
    closePreservedSourceDraft(app)
    try sourceToolsRequire(try sourceToolsSourceLabels(app) == originalSources, "Validation must not save or replace sources", app: app)

    let fileBase = "Reader-Source-Tools-" + UUID().uuidString.lowercased()
    let fileFacts: [String: Any] = ["ownedFilename": fileBase + ".json", "originalDraftSHA256": expectedSHA,
        "originalDraftUTF8Bytes": expectedBytes, "actualSourceLabels": originalSources,
        "scope": "Normal App source.export through Files only. Root separately verifies actual complete exported UTF8/schema/each current source definition against fresh original Core rows. No source save or replacement is authorized."]
    let binding = XCTAttachment(data: try JSONSerialization.data(withJSONObject: fileFacts, options: [.prettyPrinted, .sortedKeys]), uniformTypeIdentifier: "public.json")
    binding.name = "source-tools-owned-export-file-and-original-source-binding"; binding.lifetime = .keepAlways; add(binding)
    let export = app.buttons.matching(NSPredicate(format: "label == %@", "导出"))
    let exportButton = export.element
    try sourceToolsRequire(export.count == 1 && exportButton.isEnabled && exportButton.frame.width > 0
                           && exportButton.frame.height > 0 && app.frame.intersects(exportButton.frame),
                           "Use one actual source export action; no background file creation", app: app)
    if exportButton.isHittable {
        exportButton.tap()
    } else {
        // SwiftUI can report this visible toolbar control as non-hittable
        // while its native screen coordinate remains actionable.
        exportButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }
    let names = app.textFields.matching(identifier: "DOCPicker.filenameTextField")
    let saveLabels = ["导出", "存储", "保存", "移动", "Export", "Save", "Move"]
    try sourceToolsWait("Wait for actual native export presentation before Files navigation", timeout: 30) {
        app.navigationBars.firstMatch.exists && (names.count == 1 || app.navigationBars.buttons.matching(NSPredicate(format: "label IN %@", saveLabels + ["取消", "Cancel"])).allElementsBoundByIndex.contains(where: \.isHittable))
    }
    try sourceToolsEnterReaderDocuments(app)
    try sourceToolsWait("Require one native filename control", timeout: 15) { names.count == 1 && names.element.isHittable }
    let initialName = try XCTUnwrap(names.element.value as? String)
    try sourceToolsRequire(["Reader-书源", "Reader-书源.json"].contains(initialName), "Do not rename an unrelated native document", app: app)
    let conflicts = app.cells.containing(NSPredicate(format: "label == %@ OR label == %@", fileBase, fileBase + ".json"))
    try sourceToolsRequire(conflicts.count == 0, "Do not overwrite an existing Files entry", app: app)
    try sourceToolsReplaceNativeFilename(names, with: fileBase, app: app)
    let saves = app.navigationBars.buttons.matching(NSPredicate(format: "label IN %@", saveLabels))
        .allElementsBoundByIndex.filter { $0.isHittable && $0.isEnabled }
    try sourceToolsRequire(saves.count == 1 && names.count == 1 && [fileBase, fileBase + ".json"].contains(names.element.value as? String ?? ""),
                           "Require the entire UUID-owned name before the one native save", app: app)
    keepScreenshot(app, name: "source-tools-actual-owned-filename-before-only-files-save")
    saves[0].tap()
    let sourceFileButton = app.buttons["online-source-file"]
    try sourceToolsWait("Return from actual native export without replacing a file", timeout: 30) {
        let frame = sourceFileButton.frame
        let visible = sourceFileButton.exists && sourceFileButton.isEnabled && frame.width > 0
            && frame.height > 0 && app.frame.intersects(frame)
        return (names.count == 0 && visible) || app.alerts.firstMatch.exists
    }
    let sourceFileFrame = sourceFileButton.frame
    try sourceToolsRequire(!app.alerts.firstMatch.exists && sourceFileButton.exists && sourceFileButton.isEnabled
                           && sourceFileFrame.width > 0 && sourceFileFrame.height > 0
                           && app.frame.intersects(sourceFileFrame),
                           "Never accept a file-overwrite or unexpected save confirmation", app: app)
    try sourceToolsRequire(try sourceToolsSourceLabels(app) == originalSources, "Export must not change source facts", app: app)
    if sourceFileButton.isHittable {
        sourceFileButton.tap()
    } else {
        sourceFileButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }
    try sourceToolsEnterReaderDocuments(app)
    let files = app.cells.containing(NSPredicate(format: "label == %@ OR label == %@", fileBase, fileBase + ".json"))
    try sourceToolsWait("Select only the same actual App-exported file", timeout: 15) { files.count == 1 && files.element.isHittable }
    keepScreenshot(app, name: "source-tools-same-actual-exported-file-in-native-picker")
    files.element.tap()
    let opens = app.navigationBars.buttons.matching(NSPredicate(format: "label IN %@", ["打开", "Open"]))
        .allElementsBoundByIndex.filter { $0.isHittable && $0.isEnabled }
    if opens.count == 1 { opens[0].tap() }
    let replacement = app.alerts["替换当前书源草稿？"]
    try sourceToolsRequire(replacement.waitForExistence(timeout: 15),
                           "The three-source export must not silently overwrite the existing two-source draft", app: app)
    let cancel = replacement.buttons["取消"]
    try sourceToolsRequire(cancel.isHittable, "Cancel replacement, never apply exported text to the old draft", app: app)
    keepScreenshot(app, name: "source-tools-exported-input-original-draft-replacement-cancel")
    cancel.tap()
    try sourceToolsWait("Only the original replacement confirmation may dismiss", timeout: 5) { !replacement.exists }
    assertPreservedSourceDraft(app, sha: expectedSHA, bytes: expectedBytes)
    closePreservedSourceDraft(app)
    try sourceToolsRequire(try sourceToolsSourceLabels(app) == originalSources, "Picker return and cancellation must not import sources", app: app)

    let sourceID = "https://dushu.baidu.com/"
    let detector = try sourceToolsDiagnosticButton(sourceID: sourceID, app: app)
    detector.tap()
    var actualReport: [String: Any]?
    try sourceToolsWait("Require this actual diagnostic terminal, not just its entry/loading label", timeout: 80) {
        actualReport = self.sourceToolsDiagnosticReport(sourceID: sourceID, app: app)
        return actualReport != nil
    }
    let result = try XCTUnwrap(actualReport)
    let rows = try XCTUnwrap(result["results"] as? [[String: Any]])
    try sourceToolsRequire(rows.count == 1 && rows[0]["sourceId"] as? String == sourceID, "Exact selected diagnostic source", app: app)
    let row = rows[0], report = try XCTUnwrap(row["report"] as? [String: Any])
    let trace = try XCTUnwrap(result["traceId"] as? String), options = try XCTUnwrap(report["executionOptions"] as? [String: Any])
    let steps = try XCTUnwrap(report["steps"] as? [[String: Any]])
    let levels = ["L1", "L2", "L3", "L4", "L5"]
    try sourceToolsRequire(!trace.isEmpty && report["traceId"] as? String == trace && report["version"] as? Int == 2
                           && options["timeoutMs"] as? Int == 60000 && steps.map { $0["level"] as? String ?? "" } == levels
                           && steps.allSatisfy { $0["requested"] as? Bool == true }, "Full original v2 execution report", app: app)
    try sourceToolsRequire(steps.first?["executed"] as? Bool == true && steps.first?["status"] as? String == "pass",
                           "The existing original source must actually load at L1", app: app)
    let statuses = Set(["pass", "fail", "not_requested", "not_supported", "blocked", "cancelled"])
    try sourceToolsRequire(steps.allSatisfy { statuses.contains($0["status"] as? String ?? "") }, "Use actual Core diagnostic statuses", app: app)
    let passed = try XCTUnwrap(row["levelsPassed"] as? [String])
    try sourceToolsRequire(passed == steps.filter { $0["status"] as? String == "pass" }.map { $0["level"] as? String ?? "" },
                           "Per-level original outcomes must agree", app: app)
    let available = try XCTUnwrap(row["available"] as? Bool)
    if available {
        try sourceToolsRequire(passed == levels && row["failureReason"] == nil, "Healthy means every requested level truly passed", app: app)
    } else {
        try sourceToolsRequire(!(row["failureReason"] as? String ?? "").isEmpty && passed != levels,
                               "A genuine negative diagnosis must expose its actual failure; never label it healthy", app: app)
    }
    let diagnostic = XCTAttachment(data: try JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys]), uniformTypeIdentifier: "public.json")
    diagnostic.name = "source-tools-actual-original-diagnostic-v2-terminal"; diagnostic.lifetime = .keepAlways; add(diagnostic)
    // Expose the actual returned feedback through this existing ScrollView.
    for _ in 0..<8 {
        if app.staticTexts.allElementsBoundByIndex.contains(where: { text in
            text.isHittable && (text.label.contains(trace)) && text.frame.intersects(app.frame)
        }) { break }
        app.scrollViews["online-source-scroll"].swipeUp()
    }
    try sourceToolsRequire(app.staticTexts.allElementsBoundByIndex.contains { $0.isHittable && $0.label.contains(trace) },
                           "The actual report/failure must be visibly reachable", app: app)
    keepScreenshot(app, name: available ? "source-tools-diagnostic-actual-all-levels-passed" : "source-tools-diagnostic-actual-failure-visible-not-healthy")
    for _ in 0..<8 {
        if app.buttons["导入 JSON"].isHittable { break }
        app.scrollViews["online-source-scroll"].swipeDown()
    }
    try sourceToolsRequire(app.buttons["导入 JSON"].isHittable, "Return to the original draft entry through the actual source ScrollView", app: app)
    assertPreservedSourceDraft(app, sha: expectedSHA, bytes: expectedBytes)
    closePreservedSourceDraft(app)
    try sourceToolsRequire(try sourceToolsSourceLabels(app) == originalSources, "Diagnostic must retain every original source identity/name", app: app)
    leaveExistingSourceManagement(app)
}

enum SourceToolsFailure: Error { case prerequisite }
func sourceToolsRequire(_ valid: Bool, _ message: String, app: XCUIApplication?, file: StaticString = #filePath, line: UInt = #line) throws {
    guard valid else {
        if let app {
            keepScreenshot(app, name: "source-tools-prerequisite-or-consumer-failure")
            let attachment = XCTAttachment(string: app.debugDescription); attachment.name = "source-tools-actual-failure-AX"; attachment.lifetime = .keepAlways; add(attachment)
        }
        XCTFail(message, file: file, line: line); throw SourceToolsFailure.prerequisite
    }
}
func sourceToolsWait(_ message: String, timeout: TimeInterval, _ condition: @escaping () -> Bool) throws {
    let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
    try sourceToolsRequire(XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed, message, app: XCUIApplication())
}
struct SourceToolsSourceState: Equatable {
    let revision: Int
    let read: String
    let operation: String
    let operationID: String
}
func sourceToolsSourceState(_ app: XCUIApplication) -> SourceToolsSourceState? {
    // The existing filter projects the persisted-read and original write
    // owners. A native toggle value by itself cannot prove completion.
    let prefix = "online-source-state:"
    let states = app.textFields.matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
    guard states.count == 1 else { return nil }
    let fields = states.element.identifier.dropFirst(prefix.count).split(separator: "|", omittingEmptySubsequences: false)
    guard fields.count == 4, let revision = Int(fields[0]), revision >= 0,
          ["loading", "ready", "failed"].contains(String(fields[1])),
          ["busy", "pending", "terminal"].contains(String(fields[2])),
          (fields[2] == "terminal") == fields[3].isEmpty else { return nil }
    return SourceToolsSourceState(revision: revision, read: String(fields[1]), operation: String(fields[2]), operationID: String(fields[3]))
}
func sourceToolsObservedSourceValues(_ app: XCUIApplication, sourceIDs: Set<String>) -> [String: String]? {
    let toggles = app.switches.matching(NSPredicate(format: "identifier BEGINSWITH %@", "online-source-enabled:"))
        .allElementsBoundByIndex
    let expectedIDs = Set(sourceIDs.map { "online-source-enabled:" + $0 })
    guard toggles.count == expectedIDs.count && Set(toggles.map(\.identifier)) == expectedIDs else { return nil }
    var values: [String: String] = [:]
    for sourceID in sourceIDs {
        let matches = app.switches.matching(identifier: "online-source-enabled:" + sourceID)
        guard matches.count == 1, let value = matches.element.value as? String, value == "0" || value == "1" else { return nil }
        values[sourceID] = value
    }
    return values
}
func sourceToolsSourceValues(_ app: XCUIApplication, sourceIDs: Set<String>) throws -> [String: String] {
    let observed = sourceToolsObservedSourceValues(app, sourceIDs: sourceIDs)
    try sourceToolsRequire(observed != nil, "Require exactly the original unambiguous source toggles and native enabled values", app: app)
    return try XCTUnwrap(observed)
}
struct SourceToolsVisibleSourceToggle {
    let toggle: XCUIElement
    let frame: CGRect
    let viewport: CGRect
    let rowBand: CGRect
}
func sourceToolsVisibleSourceToggle(_ app: XCUIApplication, sourceID: String, sourceIDs: Set<String>) -> SourceToolsVisibleSourceToggle? {
    guard app.state == .runningForeground, app.alerts.count == 0, app.sheets.count == 0, app.keyboards.count == 0,
          !app.textViews["online-source-draft"].exists else { return nil }
    let close = app.buttons.matching(identifier: "online-close-sources")
    guard close.count == 1, close.element.isEnabled, close.element.isHittable else { return nil }
    let toggleID = "online-source-enabled:" + sourceID
    let windows = app.windows.containing(.switch, identifier: toggleID)
    guard windows.count == 1 else { return nil }
    let scrolls = windows.element.scrollViews.matching(identifier: "online-source-scroll")
    guard scrolls.count == 1, scrolls.element.isEnabled else { return nil }
    let scroll = scrolls.element
    let toggles = scroll.switches.matching(identifier: toggleID)
    let headers = scroll.staticTexts.matching(identifier: "online-source:" + sourceID)
    let edits = scroll.buttons.matching(identifier: "online-source-edit:" + sourceID)
    guard toggles.count == 1, headers.count == 1, edits.count == 1, toggles.element.isEnabled else { return nil }
    let frame = toggles.element.frame, header = headers.element.frame, edit = edits.element.frame
    func valid(_ rect: CGRect) -> Bool {
        !rect.isNull && !rect.isInfinite && rect.width > 0 && rect.height > 0
            && [rect.minX, rect.minY, rect.maxX, rect.maxY].allSatisfy(\.isFinite)
    }
    let viewport = app.frame.intersection(windows.element.frame).intersection(scroll.frame)
    guard valid(frame), valid(header), valid(edit), valid(viewport),
          viewport.insetBy(dx: 1, dy: 1).contains(frame), viewport.contains(header), viewport.contains(edit),
          abs(frame.midY - header.midY) <= 2, frame.minX > header.maxX, frame.maxY < edit.minY else { return nil }
    // SwiftUI flattens the source cards in AX. Bind the visible switch to
    // its exact source header/edit band, never to a generic Other ancestor.
    let top = min(frame.minY, header.minY)
    let rowBand = CGRect(x: viewport.minX, y: top, width: viewport.width, height: edit.maxY - top)
    guard valid(rowBand), rowBand.contains(frame), rowBand.contains(header), rowBand.contains(edit) else { return nil }
    for otherID in sourceIDs where otherID != sourceID {
        let otherHeaders = scroll.staticTexts.matching(identifier: "online-source:" + otherID)
        let otherToggles = scroll.switches.matching(identifier: "online-source-enabled:" + otherID)
        guard otherHeaders.count == 1, otherToggles.count == 1,
              valid(otherHeaders.element.frame), valid(otherToggles.element.frame),
              !rowBand.intersects(otherHeaders.element.frame), !rowBand.intersects(otherToggles.element.frame) else { return nil }
    }
    return SourceToolsVisibleSourceToggle(toggle: toggles.element, frame: frame, viewport: viewport, rowBand: rowBand)
}
func sourceToolsDisableExactVisibleSource(_ app: XCUIApplication, sourceID: String, labels: [String: String],
    values: [String: String], readRevision: Int, tapCount: inout Int, beforeTap: () -> Void) throws {
    let sourceIDs = Set(values.keys)
    let expectedState = SourceToolsSourceState(revision: readRevision, read: "ready", operation: "terminal", operationID: "")
    try sourceToolsRequire(tapCount == 0 && readRevision > 0 && values[sourceID] == "1"
        && sourceToolsSourceState(app) == expectedState,
        "A sole disable requires the exact terminal source owner and its successful current read", app: app)
    try sourceToolsRequire(try sourceToolsSourceLabels(app) == labels && sourceToolsSourceValues(app, sourceIDs: sourceIDs) == values,
        "The sole disable must preserve every exact original source identity and enabled value", app: app)
    try sourceToolsRequire(sourceToolsVisibleSourceToggle(app, sourceID: sourceID, sourceIDs: sourceIDs) != nil,
        "The exact source toggle must be fully visible in its source-bound row, list and window", app: app)
    let selection = try XCTUnwrap(sourceToolsVisibleSourceToggle(app, sourceID: sourceID, sourceIDs: sourceIDs))
    let facts = XCTAttachment(string: "sourceId=\(sourceID)\nsourceReadRevision=\(readRevision)\nnativeHittable=\(selection.toggle.isHittable)\nswitchFrame=\(selection.frame)\nsourceViewport=\(selection.viewport)\nexactHeaderEditBand=\(selection.rowBand)\nOnly this exact switch may receive one tap; a coordinate fallback uses its current native center.")
    facts.name = "exact-original-source-disable-selection"; facts.lifetime = .keepAlways; add(facts)
    // Recheck after recording selection, then derive the action from fresh
    // geometry. Neither an offscreen frame nor a stale read can be tapped.
    try sourceToolsRequire(sourceToolsSourceState(app) == expectedState
        && sourceToolsSourceLabels(app) == labels && sourceToolsSourceValues(app, sourceIDs: sourceIDs) == values,
        "The original source state must remain unchanged immediately before its sole disable", app: app)
    let current = try XCTUnwrap(sourceToolsVisibleSourceToggle(app, sourceID: sourceID, sourceIDs: sourceIDs))
    beforeTap(); tapCount += 1
    if current.toggle.isHittable {
        current.toggle.tap()
    } else {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: current.frame.midX - app.frame.minX,
            dy: current.frame.midY - app.frame.minY)).tap()
    }
}
func sourceToolsSourceLabels(_ app: XCUIApplication) throws -> [String: String] {
    let rows = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "online-source:")).allElementsBoundByIndex
    try sourceToolsRequire(!rows.isEmpty && Set(rows.map(\.identifier)).count == rows.count, "Complete unambiguous existing source identities", app: app)
    return Dictionary(uniqueKeysWithValues: rows.map { ($0.identifier, $0.label) })
}
func sourceToolsDiagnosticReport(sourceID: String, app: XCUIApplication) -> [String: Any]? {
    let reports = app.staticTexts.allElementsBoundByIndex.compactMap { text -> [String: Any]? in
        guard text.label.hasPrefix("{"), let data = text.label.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rows = object["results"] as? [[String: Any]], rows.count == 1,
              rows[0]["sourceId"] as? String == sourceID, object["traceId"] as? String != nil else { return nil }
        return object
    }
    return reports.count == 1 ? reports[0] : nil
}
func sourceToolsDiagnosticButton(sourceID: String, app: XCUIApplication) throws -> XCUIElement {
    let scroll = app.scrollViews["online-source-scroll"]
    for _ in 0..<8 {
        let header = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "online-source:" + sourceID))
        if header.count == 1 && header.element.isHittable {
            let lower = header.element.frame.maxY
            let nextHeader = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "online-source:"))
                .allElementsBoundByIndex.map(\.frame).filter { $0.minY > lower }.map(\.minY).min() ?? scroll.frame.maxY
            let buttons = scroll.buttons.matching(NSPredicate(format: "label == %@", "检测")).allElementsBoundByIndex
                .filter { $0.isHittable && $0.frame.midY > lower && $0.frame.midY < min(nextHeader, scroll.frame.maxY) }
            if buttons.count == 1 { return buttons[0] }
        }
        scroll.swipeUp()
    }
    try sourceToolsRequire(false, "One actual diagnostic button must belong to the selected source's visible row", app: app)
    throw SourceToolsFailure.prerequisite
}

func sourceToolsEnterReaderDocuments(_ app: XCUIApplication) throws {
    // Navigate only actual native Files locations. A missing filename or
    // location fails; there is no shell path, injected file or URL route.
    let localNames = ["我的 iPhone", "我的iPhone", "我的 iPad", "我的iPad", "On My iPhone", "On My iPad"]
    var visited = Set<String>()
    for _ in 0..<6 {
        if sourceToolsReaderDocumentsVisible(app) { return }
        let reader = app.cells.matching(NSPredicate(format: "identifier == 'Reader, Container' OR label BEGINSWITH 'Reader,'"))
        if let cell = reader.allElementsBoundByIndex.filter(\.isHittable).sourceToolsOnly {
            cell.tap()
            let arrival = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                self.sourceToolsReaderDocumentsVisible(app)
            }, object: nil)
            let arrived = XCTWaiter.wait(for: [arrival], timeout: 10) == .completed
            if !arrived {
                keepScreenshot(app, name: "source-tools-native-reader-folder-not-recognized")
            }
            try sourceToolsRequire(arrived, "Enter the actual Reader Documents folder", app: app)
            keepScreenshot(app, name: "source-tools-actual-native-reader-folder")
            return
        }
        let local = app.cells.containing(NSPredicate(format: "label IN %@", localNames))
            .allElementsBoundByIndex.filter(\.isHittable)
        if let cell = local.sourceToolsOnly, visited.insert("local:" + cell.label).inserted { cell.tap(); continue }
        let browse = app.navigationBars.buttons.matching(NSPredicate(format: "label IN %@", ["浏览", "Browse"])).allElementsBoundByIndex
            + app.tabBars.buttons.matching(NSPredicate(format: "label IN %@", ["浏览", "Browse"])).allElementsBoundByIndex
        if let button = browse.filter(\.isHittable).first, visited.insert("browse:" + button.identifier + button.label).inserted {
            button.tap(); continue
        }
        let backToLocal = app.navigationBars.buttons.matching(NSPredicate(format: "label IN %@", localNames))
            .allElementsBoundByIndex.filter(\.isHittable)
        if let button = backToLocal.sourceToolsOnly, visited.insert("back:" + button.label).inserted { button.tap(); continue }
        break
    }
    keepScreenshot(app, name: "source-tools-native-Files-location-not-available")
    try sourceToolsRequire(false, "The normal Files sheet must expose the actual local Reader folder; do not write or provision a file behind the UI", app: app)
}
func sourceToolsReaderDocumentsVisible(_ app: XCUIApplication) -> Bool {
    if app.navigationBars.matching(NSPredicate(format: "identifier == 'Reader' OR label == 'Reader'")).firstMatch.exists { return true }
    // The actual iOS 26 save sheet shows its current folder as the
    // navigation bar's Reader menu button, rather than naming the bar.
    // Accept only that visible exact title within the native bar.
    for bar in app.navigationBars.allElementsBoundByIndex {
        let titleRegion = bar.frame.insetBy(dx: bar.frame.width * 0.25, dy: -2)
        let buttons = bar.buttons.matching(NSPredicate(format: "label IN %@ AND identifier != 'BackButton'", ["Reader", "Reader, 操作菜单"]))
            .allElementsBoundByIndex.filter {
                $0.isHittable && titleRegion.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY))
            }
        if buttons.count == 1 { return true }
        let titles = bar.staticTexts.matching(NSPredicate(format: "label == 'Reader'"))
            .allElementsBoundByIndex.filter {
                $0.isHittable && titleRegion.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY))
            }
        if titles.count == 1 { return true }
    }
    return false
}
func sourceToolsReplaceNativeFilename(_ fields: XCUIElementQuery, with filename: String, app: XCUIApplication) throws {
    try sourceToolsRequire(fields.count == 1 && fields.element.isHittable && fields.element.isEnabled,
                "The native identifier must resolve one editable exported filename", app: app)
    let originalValue = try XCTUnwrap(fields.element.value as? String)
    try sourceToolsRequire(originalValue.count > 1, "The original filename must contain more than one character", app: app)
    fields.element.tap()
    try sourceToolsSettleNativeFilenameKeyboard(fields, app: app)
    try sourceToolsRequire(fields.count == 1 && (fields.element.value as? String) == originalValue,
                "Keyboard setup must preserve the original exported filename", app: app)
    // Use one native Delete and one UUID input. The complete resulting
    // value, rather than the empty field's AX representation, gates Save.
    fields.element.typeText(XCUIKeyboardKey.delete.rawValue)
    try sourceToolsRequire(fields.count == 1 && (fields.element.value as? String) == "", "The one native Delete must leave the filename actually empty before typing", app: app)
    fields.element.typeText(filename)
    let actualValue = fields.count == 1 ? (fields.element.value as? String) : nil
    guard actualValue == filename || actualValue == filename + ".json" else {
        keepScreenshot(app, name: "source-tools-native-owned-filename-mismatch-after-input")
        try sourceToolsRequire(false, "The actual system filename must contain only the new UUID-owned name", app: app)
        return
    }
}
func sourceToolsSettleNativeFilenameKeyboard(_ fields: XCUIElementQuery, app: XCUIApplication) throws {
    let explanation = "Speed up your typing by sliding your finger across the letters to compose a word."
    let guide = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR value == %@", explanation, explanation))
    func visibleGuide() -> [XCUIElement] {
        guide.allElementsBoundByIndex.filter { !$0.frame.isEmpty && app.frame.contains($0.frame) }
    }
    // The explanation is literal evidence from Rule6's native video; its
    // AX role is not assumed. Without this exact text, retain the ordinary
    // filename path and never select an unrelated Continue action.
    let appeared = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in !visibleGuide().isEmpty }, object: nil)
    guard XCTWaiter.wait(for: [appeared], timeout: 1) == .completed else { return }

    var previousField: CGRect?, previousKeyboard: CGRect?, stableSince: Date?
    func resetStability() { previousField = nil; previousKeyboard = nil; stableSince = nil }
    func sameFrame(_ first: CGRect, _ second: CGRect) -> Bool {
        abs(first.minX - second.minX) < 0.5 && abs(first.minY - second.minY) < 0.5 &&
            abs(first.width - second.width) < 0.5 && abs(first.height - second.height) < 0.5
    }
    func inputIsStable() -> Bool {
        let keyboard = app.keyboards.firstMatch
        guard fields.count == 1 else { resetStability(); return false }
        let field = fields.element
        guard field.exists, field.isHittable, field.isEnabled, keyboard.exists else { resetStability(); return false }
        let fieldFrame = field.frame, keyboardFrame = keyboard.frame
        guard !fieldFrame.isEmpty, !keyboardFrame.isEmpty, app.frame.contains(fieldFrame),
              keyboardFrame.intersects(app.frame), fieldFrame.maxY <= keyboardFrame.minY + 1 else {
            resetStability(); return false
        }
        if let previousField, let previousKeyboard, let stableSince,
           sameFrame(fieldFrame, previousField), sameFrame(keyboardFrame, previousKeyboard) {
            return Date().timeIntervalSince(stableSince) >= 0.25
        }
        previousField = fieldFrame; previousKeyboard = keyboardFrame; stableSince = Date()
        return false
    }
    var action: XCUIElement?
    let actionable = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
        let buttons = app.buttons.matching(NSPredicate(format: "label == 'Continue'"))
            .allElementsBoundByIndex.filter { $0.isHittable && $0.isEnabled && app.frame.contains($0.frame) }
        guard let text = visibleGuide().sourceToolsOnly, let button = buttons.sourceToolsOnly,
              button.frame.minY >= text.frame.maxY else { return false }
        action = button; return true
    }, object: nil)
    if XCTWaiter.wait(for: [actionable], timeout: 5) != .completed {
        keepScreenshot(app, name: "source-tools-native-quickpath-not-actionable")
        try sourceToolsRequire(false, "The exact QuickPath explanation must expose one visible enabled Continue", app: app)
    }
    keepScreenshot(app, name: "source-tools-observed-native-quickpath-guide")
    try XCTUnwrap(action).tap()
    resetStability()
    let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
        !guide.firstMatch.exists && inputIsStable()
    }, object: nil)
    if XCTWaiter.wait(for: [settled], timeout: 10) != .completed {
        keepScreenshot(app, name: "source-tools-native-filename-keyboard-not-settled")
        try sourceToolsRequire(false, "QuickPath must dismiss and the same filename/keyboard must settle before editing", app: app)
    }
}

/// The only replay input is Root's original 10609-byte real HTTP capture.
/// Missing nested sourceId exercises the production current-source binding.
}
