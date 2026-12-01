import XCTest
import UIKit
import CryptoKit

extension ReaderReadingToolsJourneyTests {
/// Native evidence proves this measured center reaches the real action even
/// when XCTest reports AXHittable=false. Keep that AX observation, require
/// the same settled/unique/visible control, and send exactly one touch.
@discardableResult
func tapSavedReplacementPreviewOnce(_ app: XCUIApplication, evidenceName: String) throws -> CGRect {
    waitUntil("The existing rule load must finish before measuring a physical control", timeout: 30) {
        !app.staticTexts["正在读取规则"].exists
    }
    XCTAssertFalse(app.staticTexts["规则工具尚未完成"].exists)
    let preview = app.buttons.matching(NSPredicate(format: "label == '预览已保存规则'"))
    XCTAssertEqual(preview.count, 1, "Use the one actual existing replacement preview control")
    let button = preview.element
    let viewports = app.scrollViews.allElementsBoundByIndex.filter { scroll in
        scroll.buttons.matching(NSPredicate(format: "label == '预览已保存规则'")).count == 1
            && scroll.frame.intersection(app.frame).height > 100
    }
    let scroll = try XCTUnwrap(viewports.min(by: { $0.frame.height < $1.frame.height }))
    var viewport = scroll.frame.intersection(app.frame).insetBy(dx: 4, dy: 4)
    var visible = false
    for _ in 0..<24 {
        viewport = scroll.frame.intersection(app.frame).insetBy(dx: 4, dy: 4)
        if button.exists, button.frame.width > 0, button.frame.height > 0, viewport.contains(button.frame) {
            visible = true; break
        }
        let high = coordinate(CGPoint(x: viewport.midX, y: viewport.minY + 30), app: app)
        let low = coordinate(CGPoint(x: viewport.midX, y: viewport.maxY - 30), app: app)
        if button.exists && button.frame.midY < viewport.minY { high.press(forDuration: 0.05, thenDragTo: low) }
        else { low.press(forDuration: 0.05, thenDragTo: high) }
    }
    XCTAssertTrue(visible, "The actual unique preview label must be completely inside its real native scroll viewport")
    XCTAssertTrue(button.isEnabled)
    XCTAssertFalse(app.keyboards.firstMatch.exists)
    XCTAssertEqual(app.alerts.count, 0)
    XCTAssertTrue(app.buttons["control-grabber"].label.hasPrefix("完整控制栏"))
    let frame = button.frame, secondFrame = button.frame
    XCTAssertLessThan(abs(frame.midX - secondFrame.midX), 0.5)
    XCTAssertLessThan(abs(frame.midY - secondFrame.midY), 0.5)
    let point = CGPoint(x: frame.midX, y: frame.midY)
    let reportedHittable = button.isHittable
    let observation = XCTAttachment(string: "physicalControlDriver=true\nAXHittable=\(reportedHittable)\nactualButtonFrame=\(frame)\nactualScrollViewport=\(viewport)\nsingleNativeTouchPoint=\(point)\nThis helper performs no rule save, deletion, draft edit, direct Runner Core call or retry. Historical failures remain; callers require actual Core results.")
    observation.name = evidenceName + "-boundary"; observation.lifetime = .keepAlways; add(observation)
    evidence(app, evidenceName + "-before-touch")
    let finalViewport = scroll.frame.intersection(app.frame).insetBy(dx: 4, dy: 4)
    let finalFrame = button.frame
    guard preview.count == 1, button.isEnabled, finalViewport.contains(finalFrame),
          finalFrame.width > 0, finalFrame.height > 0,
          abs(frame.midX - finalFrame.midX) < 0.5, abs(frame.midY - finalFrame.midY) < 0.5,
          !app.staticTexts["正在读取规则"].exists, !app.staticTexts["规则工具尚未完成"].exists,
          !app.keyboards.firstMatch.exists, app.alerts.count == 0,
          app.buttons["control-grabber"].label.hasPrefix("完整控制栏") else {
        XCTFail("The same actual preview moved or became unavailable before the one diagnostic touch")
        throw JourneyError.prerequisite
    }
    coordinate(CGPoint(x: finalFrame.midX, y: finalFrame.midY), app: app).tap()
    return finalViewport
}

/// WK Copy preserves the original native selection after dismissing its
/// menu. One public blank-paper tap must visibly clear that selection before
/// one new long press at the same original point. No business retry or DOM
/// injection; the existing TXT helper below remains byte-for-byte unchanged.
func unpaintedNativeEpubSelection(_ app: XCUIApplication) throws -> UnpaintedNativeSelection {
    let before = try screen(app)
    let prose = try XCTUnwrap(before.lines.dropFirst().first { $0.text.count >= 14 },
        "The existing EPUB must expose actual long prose; do not navigate or generate input")
    let baseline = XCTAttachment(image: UIImage(cgImage: before.image))
    baseline.name = "epub-WK-exact-original-preselection-baseline"; baseline.lifetime = .keepAlways; add(baseline)
    let point = before.point(in: prose.box, xFraction: 0.27)
    let region = CGRect(x: before.pixelCrop.minX + prose.box.minX * before.pixelCrop.width,
        y: before.pixelCrop.minY + (1 - prose.box.maxY) * before.pixelCrop.height,
        width: prose.box.width * before.pixelCrop.width, height: prose.box.height * before.pixelCrop.height).integral
    let original = try XCTUnwrap(before.image.cropping(to: region))
    let originalPixels = try rgba(original)
    func selectionDifference(_ image: CGImage) throws -> Double {
        XCTAssertEqual(image.width, before.image.width); XCTAssertEqual(image.height, before.image.height)
        let crop = try XCTUnwrap(image.cropping(to: region)), pixels = try rgba(crop)
        guard pixels.count == originalPixels.count else { throw JourneyError.prerequisite }
        var changed = 0
        for offset in stride(from: 0, to: pixels.count, by: 4) {
            let distance = (0..<3).reduce(0) { $0 + abs(Int(pixels[offset+$1]) - Int(originalPixels[offset+$1])) }
            if distance >= 12 { changed += 1 }
        }
        return Double(changed) / Double(max(1, crop.width * crop.height))
    }
    func noNativeMenu() -> Bool {
        !app.menuItems.allElementsBoundByIndex.contains(where: \.isHittable)
    }
    coordinate(point, app: app).press(forDuration: 0.8)
    let copy = try menuAction(["拷贝", "复制", "Copy"], app: app)
    // Prove the original selection's Reader actions exist before Copy. This
    // is the same first native menu observed in the preserved failed run.
    let noteMenu = app.menuItems["高亮与笔记"]
    XCTAssertTrue(noteMenu.exists && noteMenu.isHittable, "The first actual WK menu must retain the original note action")
    evidence(app, "epub-WK-first-native-menu-before-system-copy")
    copy.tap()
    waitUntil("System Copy dismisses its native menu", timeout: 5) { noNativeMenu() }
    let copied = try screen(app), copiedDifference = try selectionDifference(copied.image)
    evidence(app, "epub-WK-copy-menu-dismissed-original-selection-observation")
    var clearPoint: CGPoint?
    if copiedDifference > 0.005 {
        // Find actual OCR paragraph whitespace in the middle third, then
        // independently require its screenshot to be blank paper. No edge
        // tap may accidentally turn a page, and no word/handle is retapped.
        let paper = try backgroundColour(before.paperMarginImage(near: prose))
        let rows = before.lines.map { line in
            CGRect(x: before.viewport.minX + line.box.minX * before.viewport.width,
                y: before.viewport.minY + (1 - line.box.maxY) * before.viewport.height,
                width: line.box.width * before.viewport.width, height: line.box.height * before.viewport.height)
        }.sorted { $0.minY < $1.minY }
        for pair in zip(rows, rows.dropFirst()) where pair.1.minY - pair.0.maxY >= 10 {
            let proposed = CGPoint(x: before.viewport.midX, y: (pair.0.maxY + pair.1.minY) / 2)
            let blank = CGRect(x: before.pixelCrop.minX + (proposed.x - before.viewport.minX - 3) * before.pixelCrop.width / before.viewport.width,
                y: before.pixelCrop.minY + (proposed.y - before.viewport.minY - 2) * before.pixelCrop.height / before.viewport.height,
                width: 6 * before.pixelCrop.width / before.viewport.width,
                height: 4 * before.pixelCrop.height / before.viewport.height).integral
            if let sample = before.image.cropping(to: blank), try backgroundColour(sample) == paper {
                clearPoint = proposed; break
            }
        }
        let blankPoint = try XCTUnwrap(clearPoint, "One real blank middle-third paper point is required; preserve the original selection if absent")
        coordinate(blankPoint, app: app).tap() // Exactly one selection-clear touch.
        if app.buttons["control-grabber"].isHittable { hideControls(app) }
    }
    waitUntil("The same original WK line has no native selection or menu", timeout: 5) {
        guard noNativeMenu(), !app.buttons["control-grabber"].isHittable,
              let image = app.screenshot().image.cgImage,
              let difference = try? selectionDifference(image) else { return false }
        return difference <= 0.005
    }
    let cleared = try screen(app), clearedDifference = try selectionDifference(cleared.image)
    XCTAssertEqual(normalized(cleared.text), normalized(before.text),
        "Clearing native selection cannot navigate, reflow or replace the original viewport")
    XCTAssertLessThanOrEqual(clearedDifference, 0.005)
    let clearFacts: [String: Any] = ["copyMenuExited":noNativeMenu(),"beforeCopyPoint":[point.x,point.y],
        "copyLinePixelDifference":copiedDifference,"clearedLinePixelDifference":clearedDifference,
        "clearTouchCount":clearPoint == nil ? 0 : 1,
        "clearTouchPoint":clearPoint.map { [$0.x,$0.y] } as Any? ?? NSNull(),
        "secondSelectionTouchCount":1,"boundary":"Native public touches only; no range/selection injection, no save retry, original full viewport OCR unchanged. Pixel return confirms native selection cleared before reselecting the same original point."]
    let receipt = XCTAttachment(data: try JSONSerialization.data(withJSONObject: clearFacts, options: [.sortedKeys,.prettyPrinted]), uniformTypeIdentifier: "public.json")
    receipt.name = "epub-WK-copy-clear-selection-before-one-reselection.json"; receipt.lifetime = .keepAlways; add(receipt)
    evidence(app, "epub-WK-original-selection-cleared-before-one-reselection")
    coordinate(point, app: app).press(forDuration: 0.8) // One new actual selection only.
    try menuAction(["高亮与笔记"], app: app).tap()
    let selected = app.staticTexts["annotation-selected-text"]
    XCTAssertTrue(selected.waitForExistence(timeout: 10))
    let text = selected.label, note = textInput("annotation-note", app: app)
    guard !text.isEmpty, text.count <= 80, prose.text.components(separatedBy: text).count == 2,
          note.waitForExistence(timeout: 5), isEmpty(note), app.buttons["save-annotation"].label == "高亮并保存笔记" else {
        XCTFail("Require one uniquely mapped original word and empty new note draft; preserve every existing note/edit")
        throw JourneyError.prerequisite
    }
    let crop = try before.wordImage(text, in: prose)
    let paper = try backgroundColour(before.paperMarginImage(near: prose)), background = try backgroundColour(crop)
    XCTAssertEqual(background, paper, "The original word must be unpainted before any note write")
    for part in 0..<min(4,crop.width) {
        let count = min(4,crop.width), left = part * crop.width / count, right = (part+1) * crop.width / count
        let image = try XCTUnwrap(crop.cropping(to: CGRect(x: CGFloat(left),y: 0,width: CGFloat(right-left),height: CGFloat(crop.height))))
        XCTAssertEqual(try backgroundColour(image), paper, "No pre-existing partial highlight may be used as the baseline")
    }
    let word = XCTAttachment(image: UIImage(cgImage: crop))
    word.name = "epub-WK-original-word-before-first-selection"; word.lifetime = .keepAlways; add(word)
    return UnpaintedNativeSelection(before: before, line: prose, text: text, crop: crop, background: background)
}

struct UnpaintedNativeSelection {
    let before: Screen
    let line: Line
    let text: String
    let crop: CGImage
    let background: [Int]
}

func unpaintedNativeSelection(_ app: XCUIApplication) throws -> UnpaintedNativeSelection {
    let initial = try screen(app)
    let candidates = Array(initial.lines.dropFirst().filter { $0.text.count >= 14 }.prefix(6))
    XCTAssertFalse(candidates.isEmpty, "Use real visible long prose, never generated or substituted text")
    for (offset, candidate) in candidates.enumerated() {
        let before = try screen(app)
        let prose = try XCTUnwrap(before.lines.first { normalized($0.text) == normalized(candidate.text) },
            "Trying another visible word must not navigate or replace the original page")
        let point = before.point(in: prose.box, xFraction: 0.27)
        coordinate(point, app: app).press(forDuration: 0.8)
        try menuAction(["拷贝", "复制", "Copy"], app: app).tap()
        coordinate(point, app: app).press(forDuration: 0.8)
        try menuAction(["高亮与笔记"], app: app).tap()
        let selected = app.staticTexts["annotation-selected-text"]
        XCTAssertTrue(selected.waitForExistence(timeout: 10))
        let text = selected.label
        XCTAssertGreaterThanOrEqual(text.count, 1)
        XCTAssertLessThanOrEqual(text.count, 80)
        let note = textInput("annotation-note", app: app)
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        guard isEmpty(note), app.buttons["save-annotation"].label == "高亮并保存笔记" else {
            XCTFail("An existing note draft/edit must be preserved; do not close, replace or save it")
            throw JourneyError.prerequisite
        }

        // A repeated OCR word cannot identify the native-selected occurrence
        // precisely. Only accept a uniquely mapped original word ROI.
        let unique = !text.isEmpty && prose.text.components(separatedBy: text).count == 2
        if unique {
            let crop = try before.wordImage(text, in: prose)
            let margin = try before.paperMarginImage(near: prose)
            let paper = try backgroundColour(margin), word = try backgroundColour(crop)
            // Compare segments too, rejecting localized background changes
            // that a single whole-word modal colour could conceal.
            let partCount = min(4, crop.width)
            var partBackgrounds: [[Int]] = []
            for part in 0..<partCount {
                let left = part * crop.width / partCount, right = (part + 1) * crop.width / partCount
                let image = try XCTUnwrap(crop.cropping(to: CGRect(x: CGFloat(left), y: 0,
                    width: CGFloat(right - left), height: CGFloat(crop.height))))
                partBackgrounds.append(try backgroundColour(image))
            }
            let eligible = word == paper && !partBackgrounds.isEmpty && partBackgrounds.allSatisfy { $0 == paper }
            let facts = XCTAttachment(string: "candidate=\(offset + 1)\nselected=\(text)\noriginalLine=\(prose.text)\nwordBackground=\(word)\nwordPartBackgrounds=\(partBackgrounds)\nblankMarginBackground=\(paper)\nunpainted=\(eligible)")
            facts.name = "tools-native-candidate-\(offset + 1)-actual-baseline"; facts.lifetime = .keepAlways; add(facts)
            for (name, image) in [("word-before-selection", crop), ("adjacent-blank-paper-margin", margin)] {
                let attachment = XCTAttachment(image: UIImage(cgImage: image))
                attachment.name = "tools-native-candidate-\(offset + 1)-" + name; attachment.lifetime = .keepAlways; add(attachment)
            }
            if eligible {
                let original = XCTAttachment(image: UIImage(cgImage: before.image))
                original.name = "tools-accepted-unpainted-original-before-selection"; original.lifetime = .keepAlways; add(original)
                return UnpaintedNativeSelection(before: before, line: prose, text: text, crop: crop, background: word)
            }
        } else {
            let facts = XCTAttachment(string: "candidate=\(offset + 1)\nselected=\(text)\noriginalLine=\(prose.text)\nrejected=Native selection has no unique original OCR word ROI")
            facts.name = "tools-native-candidate-\(offset + 1)-ambiguous-original-ROI"; facts.lifetime = .keepAlways; add(facts)
        }

        // Nothing was typed or saved. Close only this empty new editor, then
        // use the same actual outside tap that cleared selection in Tools 4.
        XCTAssertTrue(isEmpty(note))
        hideControls(app)
        body(app).coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.88)).tap()
        if app.buttons["control-grabber"].isHittable { hideControls(app) }
    }
    XCTFail("No uniquely mapped, unhighlighted word among the finite real visible prose candidates; preserve every existing note")
    throw JourneyError.prerequisite
}

func previewAndRemoveOwnedRule(_ preferredLiteral: String?, app: XCUIApplication) throws {
    openTool("替换、字典与目录规则", app: app)
    let kind = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '规则类型'")).firstMatch
    XCTAssertTrue(kind.waitForExistence(timeout: 10)); kind.tap()
    XCTAssertTrue(app.buttons["替换"].waitForExistence(timeout: 5)); app.buttons["替换"].tap()
    try tapSavedReplacementPreviewOnce(app, evidenceName: "tools-existing-preview-single-touch")
    let before = app.staticTexts["replacement-preview-before"]
    let after = app.staticTexts["replacement-preview-after"]
    waitUntil("Read the actual existing Core preview before adding an owned rule", timeout: 25) {
        before.exists && after.exists && !before.label.isEmpty && !after.label.isEmpty
    }
    reveal(before, towardBottom: true, app: app)
    evidence(app, "tools-existing-preview-original-visible")
    reveal(after, towardBottom: true, app: app)
    evidence(app, "tools-existing-preview-processed-visible")
    let originalRaw = before.label, originalProcessed = after.label
    let literal: String
    if let preferredLiteral {
        // The original copy/note journey keeps its same-selection contract.
        literal = preferredLiteral
    } else {
        let scalars = Array(originalProcessed.unicodeScalars)
        literal = try XCTUnwrap(zip(scalars, scalars.dropFirst()).compactMap { first, second -> String? in
            guard (0x4E00...0x9FFF).contains(first.value), (0x4E00...0x9FFF).contains(second.value) else { return nil }
            let candidate = String(first) + String(second)
            return originalRaw.contains(candidate) ? candidate : nil
        }.first, "Require an actual nonempty common original/processed Core preview sample; never generate chapter text")
        let sample = XCTAttachment(string: "inputOrigin=actual visible Core preview UI\nliteral=\(literal)\noriginalUTF8Bytes=\(originalRaw.utf8.count)\nprocessedUTF8Bytes=\(originalProcessed.utf8.count)\nNo appended native chapter title, generated prose or request beyond the Core bound.")
        sample.name = "tools-rule-input-from-real-bounded-preview"; sample.lifetime = .keepAlways; add(sample)
    }
    XCTAssertTrue(originalProcessed.contains(literal), "The real displayed copied text must be in the bounded actual chapter preview")
    let create = app.buttons["新建"]
    try beginEmptyReplacementDraft(app)
    let ownedName = "原生预览-" + UUID().uuidString
    let replacement = "ReaderPreview" + String(UUID().uuidString.prefix(8))
    let draftIdentity = XCTAttachment(string: "phase=before-any-form-fill\nownedDraftName=\(ownedName)\nbook=\(bookID)\nscopeBookName=\(title)\nliteral=\(literal)\nreplacement=\(replacement)\nNo rule save has been requested. This complete UUID identifies only this method's draft, not a Core receipt.")
    draftIdentity.name = "tools-owned-unsaved-draft-identity-before-fill"; draftIdentity.lifetime = .keepAlways; add(draftIdentity)
    var saveRequested = false
    var ownedDraftCleared = false
    addTeardownBlock {
        guard !ownedDraftCleared else { return }
        guard !saveRequested else {
            let preserved = XCTAttachment(string: "ownedDraftName=\(ownedName)\nSave was requested. Do not infer an absent receipt or discard a possibly committed/pending write from its draft alone.")
            preserved.name = "tools-owned-draft-preserved-after-save-request"; preserved.lifetime = .keepAlways; self.add(preserved)
            return
        }
        try self.discardExactUnsavedReplacementDraft(ownedName, app: app)
    }
    try fill("规则名称", ownedName, towardBottom: false, app: app)
    try fill("匹配内容", literal, app: app)
    try fill("替换为", replacement, app: app)
    try fill("作用范围，留空为全部", title, app: app)
    setToggle("正则表达式", value: "0", app: app)
    setToggle("作用于正文", value: "1", app: app)
    setToggle("作用于标题", value: "0", app: app)
    setToggle("作用于书源", value: "0", app: app)
    setToggle("启用此规则", value: "1", app: app)
    let save = app.buttons["保存规则"]; reveal(save, towardBottom: true, app: app)
    XCTAssertTrue(save.isEnabled); saveRequested = true; save.tap()
    let owned = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'replace-rule-' AND label == %@", ownedName)).firstMatch
    reveal(owned, towardBottom: false, app: app)
    XCTAssertTrue(owned.waitForExistence(timeout: 25), app.debugDescription)
    let ruleID = String(owned.identifier.dropFirst("replace-rule-".count))
    guard !ruleID.isEmpty, Int64(ruleID) != nil else { throw JourneyError.missingOwnedRule }
    let ownership = XCTAttachment(string: "ownedRuleID=\(ruleID)\nname=\(ownedName)\nscopeBookName=\(title)\nliteral=\(literal)\nreplacement=\(replacement)\nOnly this exact newly created rule may be deleted.")
    ownership.name = "tools-owned-rule-ui-identity-for-cleanup"; ownership.lifetime = .keepAlways; add(ownership)
    // Keep cleanup armed even if a later throwing image/OCR operation fails.
    // Assertions remain failures; a successful cleanup never changes that.
    var deleted = false
    defer { if !deleted { removeOwnedRule(ruleID, name: ownedName, app: app) } }
    try tapSavedReplacementPreviewOnce(app, evidenceName: "tools-owned-rule-preview-single-touch")
    waitUntil("Real Core preview must consume the owned saved rule", timeout: 25) {
        before.exists && after.exists && before.label.contains(literal) && after.label.contains(replacement)
    }
    reveal(after, towardBottom: true, app: app)
    XCTAssertEqual(before.label, originalRaw, "Previewing a rule cannot rewrite the original chapter")
    XCTAssertNotEqual(before.label, after.label)
    let previewText = XCTAttachment(string: "BEFORE:\n" + before.label + "\nAFTER:\n" + after.label)
    previewText.name = "tools-real-core-owned-replacement-preview"; previewText.lifetime = .keepAlways; add(previewText)
    evidence(app, "tools-real-rule-preview-consumer")
    removeOwnedRule(ruleID, name: ownedName, app: app); deleted = true
    try tapSavedReplacementPreviewOnce(app, evidenceName: "tools-removed-owned-rule-preview-single-touch")
    waitUntil("Deleting the exact owned rule must remove its real preview effect", timeout: 25) {
        before.exists && before.label == originalRaw && after.exists && !after.label.contains(replacement) && after.label == originalProcessed
    }
    reveal(after, towardBottom: true, app: app)
    evidence(app, "tools-removed-owned-rule-effect-no-longer-visible")
    // The only discarded draft is this method's exact UUID-owned draft.
    let name = textInput("规则名称", app: app)
    reveal(name, towardBottom: false, app: app)
    XCTAssertEqual(name.value as? String, ownedName)
    reveal(create, towardBottom: true, app: app); create.tap()
    let discardOwned = app.alerts["替换当前草稿？"]
    if discardOwned.waitForExistence(timeout: 1) { discardOwned.buttons["替换"].tap() }
    reveal(name, towardBottom: false, app: app)
    XCTAssertTrue(isEmpty(name), "The owned rule draft must also be cleared after cleanup")
    ownedDraftCleared = true
    hideControls(app)
}

func beginEmptyReplacementDraft(_ app: XCUIApplication) throws {
    let prior = ProcessInfo.processInfo.environment["READER_TOOLS_PRIOR_OWNED_DRAFT_NAME"]
    if let prior {
        // Root's Runner-only gate binds Source24's failed native input,
        // complete archived name, raw draft SHA, and absence of a save.
        guard prior == "原生预览-721ED1D3-4DC1-4F6C-9349-9A08DE1B465F" else {
            XCTFail("No ownership proof authorizes discarding another prior draft")
            throw JourneyError.prerequisite
        }
        let name = textInput("规则名称", app: app)
        reveal(name, towardBottom: false, app: app)
        guard name.value as? String == prior,
              app.staticTexts["新替换规则"].exists, !app.staticTexts["编辑替换规则"].exists,
              app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'replace-rule-' AND label == %@", prior)).count == 0 else {
            XCTFail("The prior name or new-unsaved-draft identity changed; preserve it")
            throw JourneyError.prerequisite
        }
        for placeholder in ["匹配内容", "替换为", "规则分组", "排除范围", "作用范围，留空为全部"] {
            let field = textInput(placeholder, app: app)
            guard field.exists, field.value is String, isEmpty(field) else {
                XCTFail("The proven prior draft acquired content in " + placeholder + "; preserve it")
                throw JourneyError.prerequisite
            }
        }
        let order = textInput("执行顺序", app: app).value as? String
        let timeout = (textInput("匹配超时（毫秒）", app: app).value as? String)?.replacingOccurrences(of: ",", with: "")
        guard order == "0", timeout == "3000",
              app.switches["正则表达式"].value as? String == "1",
              app.switches["作用于正文"].value as? String == "1",
              app.switches["作用于标题"].value as? String == "0",
              app.switches["作用于书源"].value as? String == "0",
              app.switches["启用此规则"].value as? String == "1" else {
            XCTFail("The prior draft's observed default configuration changed; preserve it")
            throw JourneyError.prerequisite
        }
        let identity = XCTAttachment(string: "priorOwnedDraftName=\(prior)\nactualNameExactlyMatches=true\notherTextFieldsEmpty=true\nnewUnsavedDraft=true\ndefaultConfigurationMatches=true\nRecovery uses only normal New and its native confirmation; no saved rule is deleted.")
        identity.name = "tools-prior-source24-owned-draft-ui-preconditions"; identity.lifetime = .keepAlways; add(identity)
    }
    let create = app.buttons["新建"]
    reveal(create, towardBottom: false, app: app)
    if let prior {
        guard textInput("规则名称", app: app).value as? String == prior else {
            XCTFail("Preserve a prior draft whose name changed before normal New")
            throw JourneyError.prerequisite
        }
    }
    XCTAssertTrue(create.isEnabled); create.tap()
    let alert = app.alerts["替换当前草稿？"]
    if prior != nil {
        guard alert.waitForExistence(timeout: 3) else {
            XCTFail("The exact prior owned draft must require its normal discard confirmation")
            throw JourneyError.prerequisite
        }
        // Identity was checked immediately before New. Do not query the
        // obscured form through a modal native alert's accessibility tree.
        alert.buttons["替换"].tap()
    } else if alert.waitForExistence(timeout: 1) {
        alert.buttons["取消"].tap()
        XCTFail("An existing unowned rule draft is preserved; a clean owned test draft is required")
        throw JourneyError.prerequisite
    }
    let name = textInput("规则名称", app: app)
    reveal(name, towardBottom: false, app: app)
    XCTAssertTrue(isEmpty(name), "Normal New must establish the empty draft before any owned input")
}

func discardExactUnsavedReplacementDraft(_ name: String, app: XCUIApplication) throws {
    // This cleanup is armed before filling, and retired before any save.
    // Never navigate through an unknown alert or infer a write outcome.
    guard app.state == .runningForeground, app.alerts.count == 0 else { return }
    let field = textInput("规则名称", app: app)
    guard field.exists, field.value as? String == name,
          app.staticTexts["新替换规则"].exists, !app.staticTexts["编辑替换规则"].exists,
          app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'replace-rule-' AND label == %@", name)).count == 0 else { return }
    dismissKeyboardByScrolling(app, field: field)
    reveal(field, towardBottom: false, app: app)
    guard field.value as? String == name else { return }
    let create = app.buttons["新建"]
    reveal(create, towardBottom: true, app: app)
    guard create.isEnabled, field.value as? String == name else { return }
    create.tap()
    let alert = app.alerts["替换当前草稿？"]
    guard alert.waitForExistence(timeout: 3) else {
        XCTFail("The exact owned unsaved draft was not confirmed for cleanup")
        throw JourneyError.prerequisite
    }
    alert.buttons["替换"].tap()
    reveal(field, towardBottom: false, app: app)
    XCTAssertTrue(isEmpty(field), "Only this method's exact unsaved draft is cleared")
    evidence(app, "tools-exact-owned-unsaved-draft-cleared-through-native-new")
}

func removeOwnedRule(_ id: String, name: String, app: XCUIApplication) {
    let row = app.buttons["replace-rule-" + id]
    reveal(row, towardBottom: false, app: app)
    XCTAssertEqual(row.label, name, "Never delete an unowned rule")
    let remove = app.buttons["delete-replace-rule-" + id]
    XCTAssertTrue(remove.isHittable); remove.tap()
    let alert = app.alerts["删除规则"]
    XCTAssertTrue(alert.waitForExistence(timeout: 5))
    XCTAssertTrue(alert.staticTexts[name].exists, "Native confirmation must name the same owned rule")
    alert.buttons["删除"].tap()
    waitUntil("Only the exact owned Core rule is removed", timeout: 25) { !row.exists }
}

final class AutomaticSpeedRestoration {
    let original: Int
    var ownedValues: Set<Int>
    var requested = false
    var restored = false
    init(original: Int) { self.original = original; ownedValues = [original] }
}
final class AutomaticPageRestoration {
    let minute: String
    let second: String
    let speed: AutomaticSpeedRestoration
    var minuteRequested = false
    var secondRequested = false
    var minuteRestored = false
    var secondRestored = false
    var runRequested = false
    var runRetired = false
    init(minute: String, second: String, speed: Int) {
        self.minute = minute; self.second = second; self.speed = AutomaticSpeedRestoration(original: speed)
    }
}
enum AutomaticPagePreference: Equatable { case minute, second, speed }
struct AutomaticPageObservation {
    let capture: Screen
    let anchor: String
    let progress: String
}
func automaticPageObservation(_ app: XCUIApplication) throws -> AutomaticPageObservation? {
    let footer = app.staticTexts["reading-progress"]
    guard body(app).exists, footer.exists else { return nil }
    let before = footer.label
    let capture = try screen(app)
    guard body(app).exists, footer.exists, footer.label == before,
          !before.isEmpty, capture.lines.count >= 4 else { return nil }
    // Actual pages can begin with ellipses and a two-character dialogue.
    // Accumulate the same consecutive visible OCR lines; neither a fixed
    // two-line assumption nor a later screenshot owns this observation.
    let quote = String(normalized(capture.lines.dropFirst().map(\.text).joined()).prefix(24))
    guard quote.count >= 18 else { return nil }
    return AutomaticPageObservation(capture: capture, anchor: quote, progress: before)
}
@discardableResult
func recordAutomaticPage(_ observation: AutomaticPageObservation, name: String) -> String {
    XCTAssertGreaterThanOrEqual(observation.capture.lines.count, 4)
    XCTAssertGreaterThanOrEqual(observation.anchor.count, 18)
    let text = XCTAttachment(string: observation.capture.lines.map(\.text).joined(separator: "\n")
        + "\nANCHOR=" + observation.anchor + "\nPROGRESS=" + observation.progress
        + "\nprogressUnchangedAcrossScreenshot=true")
    text.name = name + "-actual-viewport-OCR"; text.lifetime = .keepAlways; add(text)
    let screenshot = XCTAttachment(image: UIImage(cgImage: observation.capture.image))
    screenshot.name = name; screenshot.lifetime = .keepAlways; add(screenshot)
    return observation.anchor
}
func automaticPageConsumers(_ app: XCUIApplication, verifyBackgroundPause: Bool = false) throws {
    let originalPage = try XCTUnwrap(try automaticPageObservation(app), "Require a stable actual page with at least four OCR lines and eighteen anchor characters")
    let baseline = recordAutomaticPage(originalPage, name: "tools-before-actual-auto-consumer")
    // The real footer exists only while the reading controls are hidden.
    // Capture the same visible passage's progress before opening Full.
    let initialProgress = originalPage.progress
    openTool("自动翻页", app: app)
    let stop = app.buttons["auto-page-stop"]
    let toggle = app.buttons["auto-page-toggle"]
    guard toggle.label == "开始自动翻页", !stop.isEnabled else {
        XCTFail("Preserve an automatic owner that this method did not start")
        throw JourneyError.prerequisite
    }
    let wheels = app.pickerWheels
    XCTAssertEqual(wheels.count, 2)
    let minute = wheels.element(boundBy: 0), second = wheels.element(boundBy: 1)
    reveal(minute, towardBottom: false, app: app)
    let oldMinute = try XCTUnwrap(minute.value as? String), oldSecond = try XCTUnwrap(second.value as? String)
    try quickAutomaticPage(app)
    let oldSpeed = try XCTUnwrap(observedQuickAutomaticSpeed(app))
    try fullAutomaticPage(app)
    try assertFullAutomaticSpeed(oldSpeed, app: app)
    let restoration = AutomaticPageRestoration(minute: oldMinute, second: oldSecond, speed: oldSpeed)
    // XCTest tears these stages down in reverse order: stop only this
    // method's run, then restore speed/seconds/minutes independently. Each
    // stage is armed before any preference mutation; a failed stage cannot
    // make another known original value lose its own restoration owner.
    addTeardownBlock { try self.restoreAutomaticPreference(.minute, owner: restoration, app: app) }
    addTeardownBlock { try self.restoreAutomaticPreference(.second, owner: restoration, app: app) }
    addTeardownBlock { try self.restoreAutomaticPreference(.speed, owner: restoration, app: app) }
    addTeardownBlock { try self.stopOwnedAutomaticPage(restoration, app: app) }
    reveal(minute, towardBottom: false, app: app)
    if oldMinute != "00 分" {
        restoration.minuteRequested = true; minute.adjust(toPickerWheelValue: "00 分")
    }
    if oldSecond != "45 秒" {
        restoration.secondRequested = true; second.adjust(toPickerWheelValue: "45 秒")
    }
    XCTAssertEqual(minute.value as? String, "00 分"); XCTAssertEqual(second.value as? String, "45 秒")
    try quickAutomaticPage(app)
    try stepAutomaticSpeed(to: 3, owner: restoration.speed, app: app)
    try fullAutomaticPage(app)
    try assertFullAutomaticSpeed(3, app: app)
    reveal(toggle, towardBottom: false, app: app)
    XCTAssertEqual(toggle.label, "开始自动翻页")
    restoration.runRequested = true; toggle.tap()
    var firstObservation: AutomaticPageObservation?
    waitUntil("First actual automatic page must change visible text", timeout: 18) {
        guard let observed = try? self.automaticPageObservation(app),
              !self.normalized(observed.capture.text).contains(baseline), observed.progress != initialProgress else { return false }
        firstObservation = observed
        return true
    }
    let firstPage = try XCTUnwrap(firstObservation)
    let first = recordAutomaticPage(firstPage, name: "tools-first-real-auto-native-commit")
    let firstProgress = firstPage.progress
    var secondObservation: AutomaticPageObservation?
    waitUntil("A second actual page requires the first native ACK to be consumed", timeout: 18) {
        guard let observed = try? self.automaticPageObservation(app),
              !self.normalized(observed.capture.text).contains(first), observed.progress != firstProgress else { return false }
        secondObservation = observed
        return true
    }
    let secondPage = try XCTUnwrap(secondObservation)
    let secondPassage = recordAutomaticPage(secondPage, name: "tools-second-real-auto-native-commit")
    if verifyBackgroundPause {
        let secondProgress = secondPage.progress
        XCUIDevice.shared.press(.home)
        waitUntil("The real App must enter the background without termination", timeout: 5) {
            app.state == .runningBackground || app.state == .runningBackgroundSuspended
        }
        app.activate()
        XCTAssertTrue(body(app).waitForExistence(timeout: 10))
        try assertVisible(secondPassage, app: app, name: "tools-auto-background-retains-actual-passage")
        XCTAssertEqual(app.staticTexts["reading-progress"].label, secondProgress)
        try assertStable(secondPassage, interval: 4.5, app: app, name: "tools-auto-background-pause-outlasts-selected-speed")
        openTool("自动翻页", app: app)
        reveal(toggle, towardBottom: false, app: app)
        XCTAssertEqual(toggle.label, "继续自动翻页", "Background pause retains this owner's resumable session")
        toggle.tap()
        var resumedObservation: AutomaticPageObservation?
        waitUntil("Normal Continue after background must consume a new native page", timeout: 18) {
            guard let observed = try? self.automaticPageObservation(app),
                  !self.normalized(observed.capture.text).contains(secondPassage), observed.progress != secondProgress else { return false }
            resumedObservation = observed
            return true
        }
        recordAutomaticPage(try XCTUnwrap(resumedObservation), name: "tools-auto-background-normal-resume-native-commit")
    }
    // Real centre tap pauses the owner. No Runtime phase is injected.
    body(app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
    if app.buttons["control-grabber"].isHittable { hideControls(app) }
    let paused = recordAutomaticPage(try XCTUnwrap(try automaticPageObservation(app)), name: "tools-manually-paused-visible-passage")
    try assertStable(paused, interval: 4.5, app: app, name: "tools-pause-consumed-beyond-selected-speed")
    openTool("自动翻页", app: app)
    XCTAssertEqual(toggle.label, "继续自动翻页")
    stop.tap()
    waitUntil("The real stop action must reset the auto owner", timeout: 5) { toggle.label == "开始自动翻页" }
    hideControls(app)
    let stopped = recordAutomaticPage(try XCTUnwrap(try automaticPageObservation(app)), name: "tools-stopped-visible-passage")
    try assertStable(stopped, interval: 4.5, app: app, name: "tools-stop-rejects-future-page-consumer")
    try stopOwnedAutomaticPage(restoration, app: app)
    try restoreAutomaticPreference(.speed, owner: restoration, app: app)
    try restoreAutomaticPreference(.second, owner: restoration, app: app)
    try restoreAutomaticPreference(.minute, owner: restoration, app: app)
    reveal(minute, towardBottom: false, app: app)
    XCTAssertEqual(minute.value as? String, oldMinute); XCTAssertEqual(second.value as? String, oldSecond)
    try assertFullAutomaticSpeed(oldSpeed, app: app)
    evidence(app, "tools-original-auto-configuration-restored")
    hideControls(app)
}

func openAutomaticRestorationPanel(_ app: XCUIApplication) throws {
    if app.state != .runningForeground { app.activate() }
    guard body(app).exists else {
        XCTFail("Do not navigate another book to restore an absent reading session")
        throw JourneyError.prerequisite
    }
    openTool("自动翻页", app: app)
    let header = app.staticTexts["reading-book:local|" + String(bookID.dropFirst("book-".count))]
    guard header.exists, header.label == title else {
        XCTFail("Preserve automatic preferences in another book's reading session")
        throw JourneyError.prerequisite
    }
}
func stopOwnedAutomaticPage(_ owner: AutomaticPageRestoration, app: XCUIApplication) throws {
    guard owner.runRequested, !owner.runRetired else { return }
    try openAutomaticRestorationPanel(app)
    let toggle = app.buttons["auto-page-toggle"], stop = app.buttons["auto-page-stop"]
    guard ["开始自动翻页", "继续自动翻页", "暂停自动翻页"].contains(toggle.label) else {
        XCTFail("Preserve an automatic owner whose actual phase is unknown")
        throw JourneyError.prerequisite
    }
    if stop.isEnabled {
        reveal(stop, towardBottom: false, app: app); stop.tap()
    }
    waitUntil("The method's automatic owner is stopped before preference restoration", timeout: 5) {
        toggle.label == "开始自动翻页" && !stop.isEnabled
    }
    owner.runRetired = true
}
func restoreAutomaticPreference(_ preference: AutomaticPagePreference, owner: AutomaticPageRestoration,
                                        app: XCUIApplication) throws {
    switch preference {
    case .minute: guard owner.minuteRequested, !owner.minuteRestored else { return }
    case .second: guard owner.secondRequested, !owner.secondRestored else { return }
    case .speed: guard owner.speed.requested, !owner.speed.restored else { return }
    }
    if preference == .speed {
        try restoreAutomaticSpeed(owner.speed, app: app)
        return
    }
    try openAutomaticRestorationPanel(app)
    guard app.buttons["auto-page-toggle"].label == "开始自动翻页", !app.buttons["auto-page-stop"].isEnabled else {
        XCTFail("Do not restore settings beneath a live or unowned automatic session")
        throw JourneyError.prerequisite
    }
    let wheel = app.pickerWheels.element(boundBy: preference == .minute ? 0 : 1)
    let original = preference == .minute ? owner.minute : owner.second
    let requested = preference == .minute ? "00 分" : "45 秒"
    reveal(wheel, towardBottom: false, app: app)
    let actual = try XCTUnwrap(wheel.value as? String)
    guard actual == original || actual == requested else {
        XCTFail("Preserve a timer value other than the captured original or this method's request")
        throw JourneyError.prerequisite
    }
    if actual != original { wheel.adjust(toPickerWheelValue: original) }
    XCTAssertEqual(wheel.value as? String, original)
    if preference == .minute { owner.minuteRestored = true } else { owner.secondRestored = true }
}

struct AutomaticSpeedRecoveryProof {
    let originalSeconds: Int
    let changedSeconds: Int
    let sha256: String
}
func originalAutomaticSpeedRecoveryProof() throws -> AutomaticSpeedRecoveryProof? {
    let environment = ProcessInfo.processInfo.environment
    let original = environment["READER_AUTO_PRIOR_ORIGINAL_SECONDS"]
    let changed = environment["READER_AUTO_PRIOR_OWNED_SECONDS"]
    let sha = environment["READER_AUTO_PRIOR_RECOVERY_PROOF_SHA256"]
    if original == nil, changed == nil, sha == nil { return nil }
    guard original == "8", changed == "2", let sha,
          sha.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil else {
        XCTFail("All three Runner-only recovery values must bind Root's exact Auto1 proof; incomplete or unknown prior ownership must not change a preference")
        throw JourneyError.prerequisite
    }
    // Root's private preflight binds this digest to the failed sealed29
    // run, exact target/library/book, preserved rejected draft and original
    // rejection ACK. Nothing is passed into the App or assigned to prefs.
    let attachment = XCTAttachment(string: "proofSHA256=\(sha)\noriginalRun=compact-automatic-page-1 (exit 65 preserved)\nbook=\(bookID)\noriginalSeconds=8 (original video UI; no fabricated prefs-before)\nchangedSeconds=2 (actual read-only post prefs)")
    attachment.name = "auto1-original-owned-speed-recovery-proof"; attachment.lifetime = .keepAlways; add(attachment)
    return AutomaticSpeedRecoveryProof(originalSeconds: 8, changedSeconds: 2, sha256: sha)
}
func restorePriorAutomaticSpeed(_ proof: AutomaticSpeedRecoveryProof, app: XCUIApplication) throws {
    try openAutomaticRestorationPanel(app)
    guard app.buttons["auto-page-toggle"].label == "开始自动翻页", !app.buttons["auto-page-stop"].isEnabled else {
        XCTFail("Do not change speed beneath an unowned live automatic session")
        throw JourneyError.prerequisite
    }
    try quickAutomaticPage(app)
    guard observedQuickAutomaticSpeed(app) == proof.changedSeconds else {
        XCTFail("The exact old Auto1-owned 2-second result is required; another value is preserved without guessing")
        throw JourneyError.prerequisite
    }
    let restoration = AutomaticSpeedRestoration(original: proof.originalSeconds)
    restoration.ownedValues.insert(proof.changedSeconds); restoration.requested = true
    // The historical ownership proof and teardown are armed before the
    // first real UI step. A partial recovery still has only owned values.
    addTeardownBlock {
        guard !restoration.restored else { return }
        try self.restoreAutomaticSpeed(restoration, app: app)
    }
    try stepAutomaticSpeed(to: proof.originalSeconds, owner: restoration, app: app)
    try fullAutomaticPage(app)
    try assertFullAutomaticSpeed(proof.originalSeconds, app: app)
    restoration.restored = true
    evidence(app, "auto1-owned-two-to-original-eight-restored-through-normal-ui")
    hideControls(app)
}
}
