import XCTest
import UIKit
import CryptoKit

extension ReaderReadingToolsJourneyTests {
func testExistingRealEpubNativeCopyAnnotationColdHighlightAndNoteJump() throws {
    realEpubJourney = true
    let app = XCUIApplication(); app.launch()
    func openExisting() {
        if app.buttons["书架"].waitForExistence(timeout: 10) { app.buttons["书架"].tap() }
        XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.textFields["shelf-filter"].exists, "Preserve any original shelf filter")
        XCTAssertTrue(app.buttons["全部分组"].exists, "Preserve any original shelf group choice")
        openBook(app)
        waitUntil("The actual original EPUB WK viewport is visible", timeout: 45) {
            self.body(app).isHittable && self.body(app).frame.width > 180 && self.body(app).frame.height > 120
                && !app.buttons["阅读控制"].exists
        }
        XCTAssertFalse(app.textViews["reading-body"].exists, "A TXT fallback cannot prove the EPUB consumer")
    }
    func readDisplay() throws -> (paper: String, mode: String, selectable: String) {
        openModule("appearance", app: app)
        let names = ["日间", "暖白", "夜间", "暖夜", "纸纹", "青叶纹", "靛夜", "林夜纹"] as NSArray
        let selected = app.buttons.matching(NSPredicate(format: "label IN %@", names))
            .allElementsBoundByIndex.filter(\.isSelected)
        XCTAssertEqual(selected.count, 1, "Observe the effective visible original paper, not absent raw preference keys")
        let paper = try XCTUnwrap(selected.first).label
        let mode = app.buttons["reading-page-mode"]
        reveal(mode, towardBottom: true, app: app)
        let value = try menuValue(mode, choices: ["滚动", "分页"])
        let selectable = app.switches["长按选择文本"]
        reveal(selectable, towardBottom: true, app: app)
        let allowsSelection = try XCTUnwrap(selectable.value as? String)
        XCTAssertEqual(allowsSelection, "1", "Preserve a disabled original choice; do not enable it for a test")
        hideControls(app)
        return (paper, value, allowsSelection)
    }
    openExisting()
    assertChapter(20, app: app) // Observe only; never reset/select a chapter.
    let originalDisplay = try readDisplay()
    // Exact frozen registry paperStart values. WK paints its solid original
    // paper; the screenshot below must independently agree with that value.
    let papers = ["日间":[247,243,234], "暖白":[242,232,211], "纸纹":[238,228,208], "青叶纹":[227,235,221],
                  "夜间":[43,40,35], "暖夜":[65,48,32], "靛夜":[38,49,63], "林夜纹":[36,56,44]]
    let expectedPaper = try XCTUnwrap(papers[originalDisplay.paper])
    let originalAnchor = try anchor(app, name: "epub-note-original-existing-chapter20-passage")
    let native = try unpaintedNativeEpubSelection(app)
    let selectionText = native.text
    XCTAssertEqual(app.staticTexts["annotation-selected-text"].label, selectionText)
    let note = textInput("annotation-note", app: app)
    XCTAssertTrue(note.waitForExistence(timeout: 5))
    guard isEmpty(note), app.buttons["save-annotation"].label == "高亮并保存笔记" else {
        XCTFail("Preserve an existing note draft/edit; this method owns no replacement")
        throw JourneyError.prerequisite
    }
    note.tap(); note.press(forDuration: 0.8)
    try menuAction(["粘贴", "Paste"], app: app).tap()
    waitUntil("System Copy/Paste equals the same original WK scalar selection", timeout: 5) {
        self.textInput("annotation-note", app: app).value as? String == selectionText
    }
    let actualPastedText = try XCTUnwrap(textInput("annotation-note", app: app).value as? String)
    XCTAssertEqual(actualPastedText, selectionText)
    let ownedNote = "EPUB原生选文-" + UUID().uuidString
    let noteText = actualPastedText + " · " + ownedNote
    textInput("annotation-note", app: app).typeText(" · " + ownedNote)
    XCTAssertEqual(textInput("annotation-note", app: app).value as? String, noteText)
    let query = app.textFields["搜索笔记"]
    XCTAssertTrue(query.isHittable); query.tap(); query.typeText("\n")
    waitUntil("The real note keyboard dismisses", timeout: 5) { !app.keyboards.firstMatch.exists }
    let context = try native.before.context(startingAt: selectionText, in: native.line, count: 20)
    let save = app.buttons["save-annotation"]
    reveal(save, towardBottom: false, app: app)
    XCTAssertTrue(save.isEnabled && save.isHittable); save.tap() // One original write only.
    replace(query, with: ownedNote)
    let rows = app.buttons.matching(NSPredicate(format:
        "identifier BEGINSWITH 'annotation-' AND label CONTAINS %@", ownedNote))
    waitUntil("Exactly one original Core note row confirms this UUID", timeout: 25) { rows.count == 1 }
    let annotationID = rows.firstMatch.identifier
    XCTAssertTrue(rows.firstMatch.label.contains(selectionText))
    let facts: [String: Any] = ["bookAXID":bookID,"sourceID":"local","chapterIndex":20,
        "annotationAXID":annotationID,"ownedNoteMarker":ownedNote,"noteText":noteText,
        "selectedText":selectionText,"actualPastedText":actualPastedText,"context":context,
        "originalPaper":originalDisplay.paper,"originalMode":originalDisplay.mode,
        "originalSelectable":originalDisplay.selectable,"selectedRange":NSNull(),
        "rangeBoundary":"Native UI does not expose scalar endpoints; Root must bind the original createHighlight ACK range/scope and exact bookText. No injected range or second save."]
    let ownership = XCTAttachment(data: try JSONSerialization.data(withJSONObject: facts, options: [.sortedKeys, .prettyPrinted]),
        uniformTypeIdentifier: "public.json")
    ownership.name = "epub-owned-original-note-visible-identity.json"; ownership.lifetime = .keepAlways; add(ownership)
    evidence(app, "epub-system-copy-paste-and-original-note-row")

    // Normal exit from the notes panel. Cold process retirement clears the
    // live system selection without a guessed outside tap or injected DOM.
    leaveReader(app); app.terminate(); app.launch(); openExisting()
    try assertVisible(originalAnchor, app: app, name: "epub-note-cold-restored-original-passage")
    let cold = try screen(app)
    let coldLine = try XCTUnwrap(cold.lines.first { normalized($0.text) == normalized(native.line.text) })
    let painted = try cold.wordImage(selectionText, in: coldLine)
    try assertEpubAlphaHighlight(painted, baseline: native.crop, expectedPaper: expectedPaper, name: originalDisplay.paper)
    let crop = XCTAttachment(image: UIImage(cgImage: painted))
    crop.name = "epub-cold-WK-original-alpha-highlight-no-live-selection"; crop.lifetime = .keepAlways; add(crop)
    assertChapter(20, app: app)

    // Return from a genuinely different visible passage, using the original
    // page mode. No mode/transition/paper/selectable setting is written.
    if originalDisplay.mode == "分页" { try turn(app, awayFrom: context) }
    else {
        body(app).swipeUp()
        waitUntil("The original scroll mode leaves the note passage", timeout: 20) {
            guard let text = try? self.screen(app).text else { return false }
            return !self.normalized(text).contains(context)
        }
    }
    XCTAssertFalse(normalized(try screen(app).text).contains(context))
    openTool("高亮与笔记", app: app)
    replace(app.textFields["搜索笔记"], with: ownedNote)
    let restored = app.buttons[annotationID]
    XCTAssertTrue(restored.waitForExistence(timeout: 25))
    XCTAssertTrue(restored.label.contains(ownedNote) && restored.label.contains(selectionText))
    restored.tap(); hideControls(app)
    try assertVisible(context, app: app, name: "epub-persisted-note-jump-back-from-different-passage")
    assertChapter(20, app: app)
    let finalDisplay = try readDisplay()
    XCTAssertEqual(finalDisplay.paper, originalDisplay.paper)
    XCTAssertEqual(finalDisplay.mode, originalDisplay.mode)
    XCTAssertEqual(finalDisplay.selectable, originalDisplay.selectable)
    leaveReader(app)
    // Keep exactly this UUID-owned note/original ACK for Root's accounting.
    // No old note, rule, draft or reading preference is edited/deleted.
}

/// EPUB-only alpha evidence. Existing TXT >=36/.12 checks remain unchanged.
func assertEpubAlphaHighlight(_ image: CGImage, baseline: CGImage, expectedPaper: [Int], name: String) throws {
    let selection = [89,70,50], alpha = 0.2
    let composite = zip(selection, expectedPaper).map { Int((Double($0.0) * alpha + Double($0.1) * (1 - alpha)).rounded()) }
    func measure(_ image: CGImage) throws -> (modal: [Int], fraction: Double) {
        let pixels = try rgba(image); var bins: [Int: Int] = [:]; var matching = 0
        for offset in stride(from: 0, to: pixels.count, by: 4) {
            let rgb = [Int(pixels[offset]),Int(pixels[offset+1]),Int(pixels[offset+2])]
            let key = rgb[0] << 16 | rgb[1] << 8 | rgb[2]; bins[key, default: 0] += 1
            if zip(rgb, composite).allSatisfy({ abs($0.0 - $0.1) <= 2 }) { matching += 1 }
        }
        let modal = try XCTUnwrap(bins.max { $0.value < $1.value }?.key)
        return ([modal >> 16 & 255,modal >> 8 & 255,modal & 255], Double(matching) / Double(max(1,image.width * image.height)))
    }
    let before = try measure(baseline), after = try measure(image)
    for (actual, expected) in zip(before.modal, expectedPaper) {
        XCTAssertEqual(Double(actual), Double(expected), accuracy: 2, "The original unpainted WK word must expose the actual selected paper")
    }
    for (actual, expected) in zip(after.modal, composite) {
        XCTAssertEqual(Double(actual), Double(expected), accuracy: 2, "Cold WK highlight must retain the frozen 0.2 alpha, not opaque or twice-multiplied selection")
    }
    XCTAssertLessThan(before.fraction, 0.01, "The before image cannot already contain the target highlight")
    XCTAssertGreaterThan(after.fraction, 0.30, "A real highlight background must occupy the selected glyph ROI")
    XCTAssertGreaterThan(after.fraction - before.fraction, 0.12, "Glyph ink or a saved note row cannot prove painted background")
    let facts: [String: Any] = ["paperName":name,"expectedPaperRGB":expectedPaper,"selectionRGB":selection,
        "selectionAlpha":alpha,"expectedCompositeRGB":composite,"channelTolerance":2,
        "beforeModalRGB":before.modal,"coldModalRGB":after.modal,
        "beforeCompositeFraction":before.fraction,"coldCompositeFraction":after.fraction,
        "boundary":"Same uniquely mapped original OCR word before selection vs cold WK with no live selection. No threshold change to TXT; no paper or display write."]
    let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: facts, options: [.sortedKeys,.prettyPrinted]), uniformTypeIdentifier: "public.json")
    attachment.name = "epub-original-paper-alpha-pixel-measurement.json"; attachment.lifetime = .keepAlways; add(attachment)
}

/// Continue only the preserved native63 note-jump tail. Copy/Paste, save
/// and cold alpha painting already passed and must never be replayed here.
func testExistingOwnedEpubNoteJumpTailWithoutCopyOrAnnotationMutation() throws {
    realEpubJourney = true
    let ownedNote = "EPUB原生选文-7866D199-304A-41C5-8000-9748A1977313"
    let annotationID = "annotation-1"
    let originalContext = "到珠翠楼耍下次再有这种事派我去吧我林子旁"
    let app = XCUIApplication(); app.launch()
    if app.buttons["书架"].waitForExistence(timeout: 10) { app.buttons["书架"].tap() }
    XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 20))
    XCTAssertFalse(app.textFields["shelf-filter"].exists, "Preserve any original shelf filter")
    XCTAssertTrue(app.buttons["全部分组"].exists, "Preserve any original group selection")
    openBook(app)
    waitUntil("The original EPUB WK is visible", timeout: 45) {
        self.body(app).isHittable && self.body(app).frame.width > 180 && self.body(app).frame.height > 120
    }
    XCTAssertFalse(app.textViews["reading-body"].exists)
    assertChapter(20, app: app) // Observe; never select/reset a chapter.
    // Native65 already recorded the original cold context. Observe this
    // fresh session without seeking back to its historical scalar offset.
    func readOriginalDisplay() throws {
        openModule("appearance", app: app)
        let names = ["日间", "暖白", "夜间", "暖夜", "纸纹", "青叶纹", "靛夜", "林夜纹"] as NSArray
        let papers = app.buttons.matching(NSPredicate(format: "label IN %@", names))
            .allElementsBoundByIndex.filter(\.isSelected)
        XCTAssertEqual(papers.count, 1)
        XCTAssertEqual(try XCTUnwrap(papers.first).label, "日间", "Preserve native63's effective original paper")
        let mode = app.buttons["reading-page-mode"]
        reveal(mode, towardBottom: true, app: app)
        XCTAssertEqual(try menuValue(mode, choices: ["滚动", "分页"]), "分页")
        let select = app.switches["长按选择文本"]
        reveal(select, towardBottom: true, app: app)
        XCTAssertEqual(select.value as? String, "1")
        hideControls(app)
    }
    func findOriginalNote() throws -> XCUIElement {
        openTool("高亮与笔记", app: app)
        let note = textInput("annotation-note", app: app)
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        XCTAssertTrue(isEmpty(note), "Preserve any existing note draft; do not replace/edit/save it")
        let query = app.textFields["搜索笔记"]
        XCTAssertTrue(query.waitForExistence(timeout: 5))
        let before = try XCTUnwrap(query.value as? String)
        let alreadyOwned = before == ownedNote
        guard alreadyOwned || isEmpty(query) else {
            evidence(app, "epub-original-owned-note-tail-unexpected-query-preserved")
            XCTFail("Preserve an unknown existing note query instead of replacing or deleting it")
            throw JourneyError.prerequisite
        }
        if !alreadyOwned {
            XCTAssertTrue(query.isHittable)
            query.tap()
            query.typeText(ownedNote + "\n") // One input into an observed empty field; no Delete.
        } else if app.keyboards.count > 0 {
            query.tap()
            query.typeText("\n") // Submit only; never rewrite the retained marker.
        }
        waitUntil("The original note query keyboard is dismissed", timeout: 5) { app.keyboards.count == 0 }
        let after = try XCTUnwrap(query.value as? String)
        let queryFacts: [String: Any] = ["before":before,"after":after,
            "reusedExactOwnedQuery":alreadyOwned,"markerInputsRequested":alreadyOwned ? 0 : 1,
            "deletesRequested":0,"lookupsRequested":1]
        let queryAttachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: queryFacts,
            options: [.sortedKeys,.prettyPrinted]), uniformTypeIdentifier: "public.json")
        queryAttachment.name = "epub-original-owned-note-tail-exact-query.json"
        queryAttachment.lifetime = .keepAlways; add(queryAttachment)
        guard after == ownedNote else {
            XCTFail("The actual full query must equal the original owned marker after normal input")
            throw JourneyError.prerequisite
        }
        let rows = app.buttons.matching(NSPredicate(format:
            "identifier == %@ AND label CONTAINS %@", annotationID, ownedNote))
        waitUntil("Read exactly the original existing note", timeout: 25) { rows.count == 1 }
        XCTAssertTrue(rows.firstMatch.label.contains("第19章 说客"))
        XCTAssertTrue(rows.firstMatch.label.contains("到"))
        return rows.firstMatch
    }
    try readOriginalDisplay()
    waitUntil("Actual chapter 20 prose before the read-only tail", timeout: 25) {
        guard let capture = try? self.screen(app) else { return false }
        return self.normalized(capture.text).count >= 18
    }
    let entry = try screen(app)
    let entryAtOriginalContext = normalized(entry.text).contains(originalContext)
    let entryText = XCTAttachment(string: entry.lines.map(\.text).joined(separator: "\n")
        + "\nENTRY_AT_ORIGINAL_CONTEXT=\(entryAtOriginalContext)")
    entryText.name = "epub-original-owned-note-tail-fresh-entry-OCR"
    entryText.lifetime = .keepAlways; add(entryText)
    evidence(app, "epub-original-owned-note-tail-fresh-entry")
    if entryAtOriginalContext { try turn(app, awayFrom: originalContext) }
    waitUntil("Actual readable away passage before the only note lookup", timeout: 25) {
        guard let capture = try? self.screen(app) else { return false }
        let text = self.normalized(capture.text)
        return text.count >= 18 && !text.contains(originalContext)
    }
    let away = try screen(app)
    XCTAssertGreaterThanOrEqual(normalized(away.text).count, 18)
    XCTAssertFalse(normalized(away.text).contains(originalContext))
    let awayText = XCTAttachment(string: away.lines.map(\.text).joined(separator: "\n"))
    awayText.name = "epub-original-owned-note-tail-actual-away-OCR"
    awayText.lifetime = .keepAlways; add(awayText)
    evidence(app, "epub-original-owned-note-tail-actual-away-passage")
    let original = try findOriginalNote()
    let binding: [String: Any] = ["originalRun":"large-epub-annotation-native63-1",
        "bookAXID":bookID,"sourceID":"local","chapterIndex":20,"originalRange":[236,237],
        "annotationAXID":annotationID,"ownedNoteMarker":ownedNote,"selectedText":"到",
        "originalCreateOperationID":"afab99b5-07e5-4dc8-8607-8f54ad32f5b1",
        "context":originalContext,"annotationWritesRequested":0,"copyPasteRequested":false,
        "boundary":"Root must bind fresh preflight to the exact original completed ACK/one SQL mark. Only this original row is tapped once; no save/update/delete, synthesized selection or second note."]
    let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: binding, options: [.sortedKeys,.prettyPrinted]), uniformTypeIdentifier: "public.json")
    attachment.name = "epub-original-owned-note-readonly-jump-tail-binding.json"; attachment.lifetime = .keepAlways; add(attachment)
    original.tap(); hideControls(app)
    try assertVisible(originalContext, app: app, name: "epub-original-owned-note-tail-returned-visible-context")
    assertChapter(20, app: app)
    try readOriginalDisplay()
    leaveReader(app)
}

/// A new Large-owned rule intent. This does not resume or replace the
/// Compact rejected draft. Root's final fresh clone gate is required first.
func testRealTXTNewSavedRuleExplicitReprocessDisableReprocessAndDeleteRestoresVisibleOriginal() throws {
    let proof = try realRuleRoundtripProof()
    let app = XCUIApplication()
    var requestedStage = "none"
    var normalExit = false
    defer {
        if !normalExit {
            let retained = XCTAttachment(string: "lastRequestedStage=\(requestedStage)\nStop here. Preserve the original action UUID, frozen parameters, Host command/reprocess journal, owned rule and draft. No automatic cleanup, re-dispatch or replacement UUID is authorized. UI rows alone never establish the original ACK.\n" + app.debugDescription)
            retained.name = "real-rule-roundtrip-failure-preserve-original-intent"
            retained.lifetime = .keepAlways; add(retained)
            evidence(app, "real-rule-roundtrip-failed-current-interface")
        }
    }
    app.launch()
    try openExistingRuleRoundtripBook(app)
    try recordRuleRoundtripHeader(app, stage: "initial", expectedChapter: proof.chapterIndex)
    hideControls(app)
    try captureRuleRoundtripPaper(app, present: proof.pattern, absent: proof.replacement,
                                  stage: "original-before-any-draft-edit")
    openTool("替换、字典与目录规则", app: app)
    let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '规则类型'"))
    guard picker.count == 1, picker.element.isHittable else { throw JourneyError.prerequisite }
    picker.element.tap()
    let kind = app.buttons["替换"]
    guard kind.waitForExistence(timeout: 5), kind.isHittable else { throw JourneyError.prerequisite }
    kind.tap()
    waitUntil("Actual saved-rule reads finish before inspecting the clean draft", timeout: 30) {
        !app.staticTexts["正在读取规则"].exists
    }
    try requireEmptyRuleRoundtripDraft(app)
    guard app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'replace-rule-' ")).count == 0 else {
        XCTFail("Root's fresh clean-scope prerequisite changed; preserve all saved rules")
        throw JourneyError.prerequisite
    }
    let ownedName = "真实原文规则-" + UUID().uuidString.lowercased()
    let input = XCTAttachment(string: "intent=new-owned-rule-not-replay\nownedName=\(ownedName)\npattern=\(proof.pattern)\nreplacement=\(proof.replacement)\nincludeScope=\(proof.includeScope)\nexcludeScope=\(proof.excludeScope)\nplain=true\nscopeContent=true\nscopeTitle=false\nscopeSource=false\nenabled=true\nproofSHA256=\(ProcessInfo.processInfo.environment["READER_RULE_SLICE_PROOF_SHA256"] ?? "")\nThis name is not a Core operation UUID. Every original action is resolved separately from the actual retained journal.")
    input.name = "real-rule-roundtrip-owned-input-before-save"
    input.lifetime = .keepAlways; add(input)
    try fill("规则名称", ownedName, towardBottom: false, app: app)
    try fill("匹配内容", proof.pattern, app: app)
    try fill("替换为", proof.replacement, app: app)
    try fill("作用范围，留空为全部", proof.includeScope, app: app)
    setToggle("正则表达式", value: "0", app: app)
    setToggle("作用于正文", value: "1", app: app)
    setToggle("作用于标题", value: "0", app: app)
    setToggle("作用于书源", value: "0", app: app)
    setToggle("启用此规则", value: "1", app: app)
    guard isEmpty(textInput("排除范围", app: app)), isEmpty(textInput("规则分组", app: app)) else {
        throw JourneyError.prerequisite
    }
    let save = app.buttons["保存规则"]
    reveal(save, towardBottom: true, app: app)
    guard save.isHittable, save.isEnabled else { throw JourneyError.prerequisite }
    requestedStage = "create"
    recordRuleRoundtripIntent("create", name: ownedName, ruleID: nil, app: app)
    save.tap() // Exactly one new save; no retry or alternative literal.
    let owned = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'replace-rule-' AND label == %@", ownedName))
    waitUntil("The actual owned saved rule is projected only after the original owner ends", timeout: 30) {
        owned.count == 1 && app.buttons["保存规则"].isEnabled && app.staticTexts["编辑替换规则"].exists
    }
    guard owned.count == 1, app.buttons["保存规则"].isEnabled else {
        XCTFail("Save is rejected, unknown or not projected. Preserve its original intent")
        throw JourneyError.missingOwnedRule
    }
    let ruleID = String(owned.element.identifier.dropFirst("replace-rule-".count))
    guard Int64(ruleID) != nil else { throw JourneyError.missingOwnedRule }
    recordRuleRoundtripIntent("create-ui-projection-await-external-original-ack-audit", name: ownedName, ruleID: ruleID, app: app)
    requestedStage = "enabled-reprocess"
    try explicitRuleRoundtripReprocess(app, stage: requestedStage, name: ownedName, ruleID: ruleID)
    // Save is not body adoption. The existing explicit reprocess must finish
    // and the new actual reader must consume the changed text first.
    try captureRuleRoundtripPaper(app, present: proof.replacement, absent: proof.pattern, stage: "enabled-reprocessed-body")
    try recordRuleRoundtripHeader(app, stage: "enabled-adopted")
    hideControls(app)
    openTool("替换、字典与目录规则", app: app)
    let enabled = app.switches.matching(NSPredicate(format: "identifier == %@", "enable-replace-rule-" + ruleID))
    guard enabled.count == 1 else { throw JourneyError.missingOwnedRule }
    reveal(enabled.element, towardBottom: false, app: app)
    guard enabled.element.value as? String == "1", enabled.element.label.contains(ownedName) else {
        throw JourneyError.prerequisite
    }
    requestedStage = "disable"
    recordRuleRoundtripIntent(requestedStage, name: ownedName, ruleID: ruleID, app: app)
    setSwitch(enabled.element, to: "0") // Existing one-touch native switch driver.
    waitUntil("The original disable owner ends with the same saved rule disabled", timeout: 30) {
        enabled.count == 1 && enabled.element.value as? String == "0" && app.buttons["保存规则"].isEnabled
    }
    guard enabled.element.value as? String == "0", app.buttons["保存规则"].isEnabled else {
        throw JourneyError.prerequisite
    }
    requestedStage = "disabled-reprocess"
    try explicitRuleRoundtripReprocess(app, stage: requestedStage, name: ownedName, ruleID: ruleID)
    try captureRuleRoundtripPaper(app, present: proof.pattern, absent: proof.replacement, stage: "disabled-reprocessed-original-body")
    try recordRuleRoundtripHeader(app, stage: "disabled-adopted")
    hideControls(app)
    openTool("替换、字典与目录规则", app: app)
    let disabled = app.switches.matching(NSPredicate(format: "identifier == %@", "enable-replace-rule-" + ruleID))
    guard disabled.count == 1 else { throw JourneyError.missingOwnedRule }
    reveal(disabled.element, towardBottom: false, app: app)
    guard disabled.element.value as? String == "0", disabled.element.label.contains(ownedName), app.buttons["保存规则"].isEnabled else {
        throw JourneyError.prerequisite
    }
    requestedStage = "delete"
    recordRuleRoundtripIntent(requestedStage, name: ownedName, ruleID: ruleID, app: app)
    removeOwnedRule(ruleID, name: ownedName, app: app) // Exact ID + named native confirmation, once.
    waitUntil("The original delete owner ends, with only the same owned rule removed", timeout: 30) {
        !app.buttons.matching(NSPredicate(format: "identifier == %@", "replace-rule-" + ruleID)).firstMatch.exists && app.buttons["保存规则"].isEnabled
    }
    guard !app.buttons.matching(NSPredicate(format: "identifier == %@", "replace-rule-" + ruleID)).firstMatch.exists,
          app.buttons["保存规则"].isEnabled else { throw JourneyError.prerequisite }
    // Only the exact completed/deleted owned draft can now be reset through
    // the existing normal confirmation. An unknown write never reaches here.
    let nameField = textInput("规则名称", app: app)
    reveal(nameField, towardBottom: false, app: app)
    guard nameField.value as? String == ownedName,
          textInput("匹配内容", app: app).value as? String == proof.pattern,
          textInput("替换为", app: app).value as? String == proof.replacement,
          textInput("作用范围，留空为全部", app: app).value as? String == proof.includeScope,
          isEmpty(textInput("排除范围", app: app)), isEmpty(textInput("规则分组", app: app)) else {
        XCTFail("Do not clear a draft whose exact owned input changed")
        throw JourneyError.prerequisite
    }
    let create = app.buttons["新建"]; reveal(create, towardBottom: false, app: app)
    guard create.isEnabled, create.isHittable else { throw JourneyError.prerequisite }
    create.tap()
    let discard = app.alerts["替换当前草稿？"]
    guard discard.waitForExistence(timeout: 5), discard.buttons["替换"].isHittable else { throw JourneyError.prerequisite }
    discard.buttons["替换"].tap()
    try requireEmptyRuleRoundtripDraft(app)
    requestedStage = "all-five-original-intents-ui-complete-external-ack-audit-required"
    hideControls(app)
    try captureRuleRoundtripPaper(app, present: proof.pattern, absent: proof.replacement, stage: "deleted-original-body")
    leaveReader(app)
    app.terminate(); app.launch()
    try openExistingRuleRoundtripBook(app)
    try recordRuleRoundtripHeader(app, stage: "cold-restored")
    hideControls(app)
    try captureRuleRoundtripPaper(app, present: proof.pattern, absent: proof.replacement, stage: "cold-original-body")
    leaveReader(app)
    XCUIDevice.shared.press(.home); app.terminate()
    normalExit = true
    // Core may migrate complete protected positions. Root verifies each
    // original mutation/reprocess ACK and all resulting position/version
    // facts, not pixel equality, guessed scalar mapping or one wholeDB hash.
}

/// Reads the existing four Core-backed records. The sole destructive
/// confirmation is cancelled; no record is removed or constructed.
}
