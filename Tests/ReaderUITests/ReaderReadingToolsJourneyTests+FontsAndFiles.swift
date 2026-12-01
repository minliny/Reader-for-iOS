import XCTest
import UIKit
import CryptoKit

extension ReaderReadingToolsJourneyTests {
func testExistingRealTXTRegisteredFontSelectionOrderAndColdAnchorWithOriginalPreferencesRestored() throws {
    guard !realEpubJourney,
          bookID == "book-local:aac01dbeb5e10710ee802466f077889f5b83d27db70a69e68a33af9ac51658a5" else {
        XCTFail("Only the existing original TXT identity is allowed; never import or substitute a book")
        throw JourneyError.prerequisite
    }
    let app = XCUIApplication()
    guard app.state == .notRunning else {
        XCTFail("Root must establish the fresh no-App premise; do not terminate a live reading session to create it")
        throw JourneyError.prerequisite
    }
    let labels = ["系统（iOS）", "宋体", "黑体", "楷体", "仿宋", "等宽", "思源宋体", "霞鹜文楷"]
    let systemLabel = "系统（iOS）", serifLabel = "宋体"
    var fontMayHaveChanged = false, orderMayHaveChanged = false
    var returnedNormally = false
    var originalAnchor = ""
    var originalChapterIdentifier: String?
    var originalBookIdentifier: String?
    var fontObservations: [String: String] = [:]
    var visibleOrderObservations: [String: Bool] = [:]
    func existingBook() throws {
        try openExistingRuleRoundtripBook(app) // Existing exact-identity/no-filter-mutation harness.
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "reading-ebook-body").firstMatch.exists)
        openModule("home", app: app)
        let chapter = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH 'reading-chapter:'"))
        guard chapter.count == 1,
              UInt32(chapter.element.identifier.dropFirst("reading-chapter:".count)) != nil else {
            XCTFail("Read one actual canonical chapter identity from the current original reader")
            throw JourneyError.prerequisite
        }
        let currentChapter = chapter.element.identifier
        if let originalChapterIdentifier {
            XCTAssertEqual(currentChapter, originalChapterIdentifier, "Every normal/cold reopen must retain the first actual UI chapter; never seek to manufacture it")
        } else { originalChapterIdentifier = currentChapter }
        let identity = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "reading-book:local|" + String(bookID.dropFirst(5))))
        XCTAssertEqual(identity.count, 1); XCTAssertEqual(identity.element.label, title)
        originalBookIdentifier = identity.element.identifier
        hideControls(app)
    }
    func fontPicker() throws -> XCUIElement {
        openModule("appearance", app: app)
        let query = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "正文字体"))
        XCTAssertTrue(query.firstMatch.waitForExistence(timeout: 5)); XCTAssertEqual(query.count, 1)
        let picker = query.element
        reveal(picker, towardBottom: false, app: app)
        guard picker.isHittable && picker.isEnabled else { throw JourneyError.prerequisite }
        return picker
    }
    func selectedFont(_ picker: XCUIElement) throws -> String {
        let values = [picker.value as? String, picker.label].compactMap { $0 }
        // The longer same-face alias must not be mistaken for 宋体.
        let found = labels.sorted { $0.count > $1.count }.first { label in
            values.contains { $0 == label || $0.hasSuffix(", " + label) || $0.hasSuffix("," + label) || $0.hasSuffix("，" + label) || $0.hasSuffix("、" + label) }
        }
        guard let found else {
            XCTFail("Read the actual native font Picker value before any change: " + picker.debugDescription)
            throw JourneyError.prerequisite
        }
        return found
    }
    func editor(_ editing: Bool) throws {
        let name = editing ? "编辑" : "完成"
        let english = editing ? "Edit" : "Done"
        let candidates = app.buttons.matching(NSPredicate(format: "label == %@ OR label == %@", name, english))
        if candidates.count == 1, !candidates.element.isHittable {
            reveal(candidates.element, towardBottom: true, app: app)
        }
        let controls = candidates.allElementsBoundByIndex.filter(\.isHittable)
        if controls.isEmpty {
            let currentName = editing ? "完成" : "编辑"
            let currentEnglish = editing ? "Done" : "Edit"
            let current = app.buttons.matching(NSPredicate(format: "label == %@ OR label == %@", currentName, currentEnglish))
                .allElementsBoundByIndex.filter(\.isHittable)
            if current.count == 1 { return } // Already at the requested actual native state.
        }
        guard controls.count == 1, let button = controls.first, button.isEnabled else {
            XCTFail("One real native font Edit/Done control is required; do not inject edit mode")
            throw JourneyError.prerequisite
        }
        button.tap()
    }
    func fontSectionOwner() throws -> (scroll: XCUIElement, viewport: CGRect, preview: XCUIElement) {
        let previewLabel = "天地玄黄，宇宙洪荒。Reader 123"
        // The List is a nested CollectionView. Bind its real outer owner
        // by all existing font-section facts, never by an unlabeled Cell.
        let owners = app.scrollViews.allElementsBoundByIndex.filter { scroll in
            scroll.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "正文字体")).count == 1
                && scroll.staticTexts.matching(NSPredicate(format: "label == %@", previewLabel)).count == 1
                && scroll.cells.containing(.staticText, identifier: systemLabel).count == 1
                && scroll.cells.containing(.staticText, identifier: serifLabel).count == 1
        }
        guard owners.count == 1, let scroll = owners.first,
              app.buttons["control-grabber"].label.hasPrefix("完整控制栏"),
              app.keyboards.count == 0 else {
            XCTFail("Require one actual Full font-section ScrollView containing its Picker, preview and both existing List rows")
            throw JourneyError.prerequisite
        }
        // Full has no Quick module-bar overlay. Use the actual owner and
        // window intersection; no retained Quick-frame or screen guess.
        let viewport = scroll.frame.intersection(app.frame).insetBy(dx: 10, dy: 10)
        guard !viewport.isNull, viewport.width > 180, viewport.height > 180,
              scroll.isHittable else { throw JourneyError.prerequisite }
        return (scroll, viewport, scroll.staticTexts.matching(NSPredicate(format: "label == %@", previewLabel)).element)
    }
    func reorderPair() throws -> (system: XCUIElement, serif: XCUIElement, handle: XCUIElement, viewport: CGRect) {
        for step in 0..<6 {
            let owner = try fontSectionOwner()
            let systems = owner.scroll.cells.containing(.staticText, identifier: systemLabel)
            let serifs = owner.scroll.cells.containing(.staticText, identifier: serifLabel)
            guard systems.count == 1, serifs.count == 1 else { throw JourneyError.prerequisite }
            let system = systems.element, serif = serifs.element
            let predicate = NSPredicate(format: "label CONTAINS %@ OR label CONTAINS %@", "重新排序", "Reorder")
            let systemHandles = system.buttons.matching(predicate), serifHandles = serif.buttons.matching(predicate)
            guard systemHandles.count == 1, serifHandles.count == 1 else {
                XCTFail("Require each real native onMove handle; never invent a reorder touch target")
                throw JourneyError.prerequisite
            }
            let handle = systemHandles.element, otherHandle = serifHandles.element
            let systemFrame = system.frame, serifFrame = serif.frame
            let frames = [systemFrame, serifFrame, handle.frame, otherHandle.frame]
            guard frames.allSatisfy({ !$0.isNull && $0.width > 0 && $0.height > 0
                && $0.minX.isFinite && $0.minY.isFinite && $0.maxX.isFinite && $0.maxY.isFinite }),
                  !systemFrame.intersects(serifFrame) else { throw JourneyError.prerequisite }
            let dropX = serifFrame.minX + serifFrame.width * 0.75
            let dropBefore = CGPoint(x: dropX, y: serifFrame.minY + serifFrame.height * 0.15)
            let dropAfter = CGPoint(x: dropX, y: serifFrame.minY + serifFrame.height * 0.85)
            let fullyVisible = frames.allSatisfy { owner.viewport.contains($0) }
                && owner.viewport.contains(dropBefore) && owner.viewport.contains(dropAfter)
            if fullyVisible {
                guard system.isHittable, serif.isHittable, handle.isHittable, otherHandle.isHittable,
                      handle.isEnabled, otherHandle.isEnabled else {
                    XCTFail("Fully contained native font rows and handles must also be genuinely hittable")
                    throw JourneyError.prerequisite
                }
                let facts: [String: Any] = ["step":step,"owner":NSCoder.string(for: owner.scroll.frame),
                    "safeViewport":NSCoder.string(for: owner.viewport),
                    "systemRow":NSCoder.string(for: systemFrame),"serifRow":NSCoder.string(for: serifFrame),
                    "systemHandle":NSCoder.string(for: handle.frame),"serifHandle":NSCoder.string(for: otherHandle.frame),
                    "beforeDrop":NSCoder.string(for: CGRect(origin: dropBefore, size: .zero)),
                    "afterDrop":NSCoder.string(for: CGRect(origin: dropAfter, size: .zero)),
                    "wholeRowsAndHandlesAndBothDropsContained":true]
                let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: facts,
                    options: [.sortedKeys]), uniformTypeIdentifier: "public.json")
                attachment.name = "real-font-reorder-actual-owner-and-safe-points"
                attachment.lifetime = .keepAlways; add(attachment)
                return (system, serif, handle, owner.viewport)
            }
            let rows = systemFrame.union(serifFrame)
            guard rows.height <= owner.viewport.height,
                  rows.minX >= owner.viewport.minX, rows.maxX <= owner.viewport.maxX else {
                XCTFail("The two whole real font rows must fit this active font-section viewport")
                throw JourneyError.prerequisite
            }
            let towardBottom = rows.maxY > owner.viewport.maxY
            let missing = towardBottom ? rows.maxY - owner.viewport.maxY : owner.viewport.minY - rows.minY
            let preview = owner.preview.frame.intersection(owner.viewport)
            guard missing > 0, owner.preview.isHittable, !preview.isNull,
                  preview.width > 60, preview.height > 16 else {
                XCTFail("Only an actual visible noninteractive font preview may drive the required outer scroll")
                throw JourneyError.prerequisite
            }
            let start = CGPoint(x: preview.midX, y: preview.midY)
            let available = towardBottom ? start.y - owner.viewport.minY - 12 : owner.viewport.maxY - start.y - 12
            let travel = min(max(missing + 12, 36), min(140, available))
            guard travel >= 24 else { throw JourneyError.prerequisite }
            let end = CGPoint(x: start.x, y: start.y + (towardBottom ? -travel : travel))
            guard owner.viewport.contains(start), owner.viewport.contains(end) else { throw JourneyError.prerequisite }
            coordinate(start, app: app).press(forDuration: 0.05,
                thenDragTo: coordinate(end, app: app), withVelocity: .slow, thenHoldForDuration: 0.15)
        }
        evidence(app, "real-font-reorder-safe-viewport-prerequisite-failed")
        XCTFail("Both actual font rows, native handles and drop points must become fully visible before any persistent change")
        throw JourneyError.prerequisite
    }
    func orderSystemBeforeSerif() throws -> Bool {
        let pair = try reorderPair()
        guard pair.system.frame.intersects(app.frame), pair.serif.frame.intersects(app.frame),
              !pair.system.frame.intersects(pair.serif.frame) else { throw JourneyError.prerequisite }
        return pair.system.frame.midY < pair.serif.frame.midY
    }
    // Poll only actual row order. Native onMove may temporarily expose
    // overlapping/missing AX frames; no prerequisite assertion or scroll
    // is allowed to run inside the post-drop observation predicate.
    func observedSystemBeforeSerif() -> Bool? {
        let systems = app.cells.containing(.staticText, identifier: systemLabel)
        let serifs = app.cells.containing(.staticText, identifier: serifLabel)
        guard systems.count == 1, serifs.count == 1 else { return nil }
        let system = systems.element, serif = serifs.element
        let a = system.frame, b = serif.frame
        guard [a,b].allSatisfy({ !$0.isNull && $0.width > 0 && $0.height > 0
            && $0.minX.isFinite && $0.minY.isFinite && $0.maxX.isFinite && $0.maxY.isFinite }),
              !a.intersects(b), system.isHittable, serif.isHittable else { return nil }
        return a.midY < b.midY
    }
    func moveSystem(beforeSerif: Bool) throws {
        let pair = try reorderPair()
        let dy: CGFloat = beforeSerif ? 0.15 : 0.85
        let source = CGPoint(x: pair.handle.frame.midX, y: pair.handle.frame.midY)
        let target = CGPoint(x: pair.serif.frame.minX + pair.serif.frame.width * 0.75,
            y: pair.serif.frame.minY + pair.serif.frame.height * dy)
        guard pair.viewport.contains(source), pair.viewport.contains(target) else { throw JourneyError.prerequisite }
        pair.handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.6,
            thenDragTo: pair.serif.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: dy)),
            withVelocity: .slow, thenHoldForDuration: 0.2)
        let settledOrder = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            observedSystemBeforeSerif() == beforeSerif
        }, object: nil)
        guard XCTWaiter.wait(for: [settledOrder], timeout: 5) == .completed else {
            let detail = XCTAttachment(string: app.debugDescription)
            detail.name = "real-font-postdrop-order-not-observed"
            detail.lifetime = .keepAlways; add(detail)
            evidence(app, "real-font-postdrop-order-not-observed")
            XCTFail("The one actual onMove did not expose the expected settled native row order")
            throw JourneyError.prerequisite
        }
        XCTAssertEqual(try orderSystemBeforeSerif(), beforeSerif)
    }
    func bodyPixels(_ capture: Screen) throws -> String {
        let crop = try XCTUnwrap(capture.image.cropping(to: capture.pixelCrop))
        return SHA256.hash(data: Data(try rgba(crop))).map { String(format: "%02x", $0) }.joined()
    }
    func restoreOwnedFontChanges() throws {
        if app.state == .notRunning { app.launch(); try existingBook() }
        let picker = try fontPicker()
        if fontMayHaveChanged {
            if try selectedFont(picker) != serifLabel { choose(serifLabel, picker: picker, app: app) }
            let restored = try selectedFont(picker)
            XCTAssertEqual(restored, serifLabel); fontObservations["normal-restored"] = restored
            fontMayHaveChanged = false // Root independently checks the product setter restored both raw keys absent.
        }
        if orderMayHaveChanged {
            try editor(true)
            if try !orderSystemBeforeSerif() { try moveSystem(beforeSerif: true) }
            let restoredOrder = try orderSystemBeforeSerif()
            XCTAssertTrue(restoredOrder); visibleOrderObservations["normal-restored-system-before-serif"] = restoredOrder
            try editor(false); orderMayHaveChanged = false
        }
        hideControls(app)
    }
    addTeardownBlock {
        if fontMayHaveChanged || orderMayHaveChanged {
            // Recover only these actual UI choices. Never clear defaults,
            // select another book, repeat import, or reset all settings.
            try restoreOwnedFontChanges()
        }
        if !returnedNormally { self.evidence(app, "real-font-failed-original-state-and-recovery-boundary") }
    }
    app.launch(); try existingBook()
    originalAnchor = try anchor(app, name: "real-font-original-txt-visible-anchor")
    let before = try screen(app)
    let originalPixels = try bodyPixels(before)
    var picker = try fontPicker()
    let initialFont = try selectedFont(picker)
    XCTAssertEqual(initialFont, serifLabel); fontObservations["initial"] = initialFont
    // Reachability is checked before the first persisted choice. Edit mode
    // itself is transient; an absent handle leaves this method unexecuted.
    try editor(true)
    let initialPair = try reorderPair() // Explicit complete owner/rows/handles/drop preflight before the first font write.
    let initialOrder = initialPair.system.frame.midY < initialPair.serif.frame.midY
    XCTAssertTrue(initialOrder); visibleOrderObservations["initial-system-before-serif"] = initialOrder
    try editor(false)
    picker = try fontPicker()
    picker.tap()
    let sans = app.buttons.matching(NSPredicate(format: "label == %@", "黑体"))
    guard sans.count == 1, sans.element.isHittable, sans.element.isEnabled else {
        XCTFail("Require the actually available registered bundled 黑体 menu item; never import or substitute a font")
        throw JourneyError.prerequisite
    }
    fontMayHaveChanged = true; sans.element.tap()
    XCTAssertEqual(try selectedFont(picker), "黑体")
    try editor(true)
    orderMayHaveChanged = true; try moveSystem(beforeSerif: false)
    try editor(false)
    let changedFont = try selectedFont(picker)
    XCTAssertEqual(changedFont, "黑体"); fontObservations["after-selection-and-move"] = changedFont
    evidence(app, "real-font-actual-sans-choice-and-one-normal-onMove")
    hideControls(app)
    try assertVisible(originalAnchor, app: app, name: "real-font-registered-sans-keeps-original-passage")
    let after = try screen(app)
    XCTAssertEqual(after.viewport, before.viewport)
    let bodyPixelsDiffer = try bodyPixels(after) != originalPixels
    XCTAssertTrue(bodyPixelsDiffer,
        "The same actual paper viewport must render differently after only the real font choice; no exact line-wrap or 2pt paragraph equality is required")
    leaveReader(app); app.terminate(); app.launch(); try existingBook()
    try assertVisible(originalAnchor, app: app, name: "real-font-cold-sans-keeps-original-passage")
    picker = try fontPicker()
    let coldChangedFont = try selectedFont(picker)
    XCTAssertEqual(coldChangedFont, "黑体"); fontObservations["first-cold"] = coldChangedFont
    try editor(true)
    let coldChangedOrder = try orderSystemBeforeSerif()
    XCTAssertFalse(coldChangedOrder); visibleOrderObservations["first-cold-system-before-serif"] = coldChangedOrder
    try editor(false)
    try restoreOwnedFontChanges()
    try assertVisible(originalAnchor, app: app, name: "real-font-normal-ui-restored-default-keeps-original-passage")
    leaveReader(app); app.terminate(); app.launch(); try existingBook()
    try assertVisible(originalAnchor, app: app, name: "real-font-second-cold-original-default-anchor")
    picker = try fontPicker()
    let coldRestoredFont = try selectedFont(picker)
    XCTAssertEqual(coldRestoredFont, serifLabel); fontObservations["second-cold-restored"] = coldRestoredFont
    try editor(true)
    let coldRestoredOrder = try orderSystemBeforeSerif()
    XCTAssertTrue(coldRestoredOrder); visibleOrderObservations["second-cold-restored-system-before-serif"] = coldRestoredOrder
    try editor(false)
    hideControls(app); leaveReader(app); returnedNormally = true
    let facts: [String: Any] = ["bookAXID":try XCTUnwrap(originalBookIdentifier),
        "chapterAXID":try XCTUnwrap(originalChapterIdentifier),"originalVisibleAnchor":originalAnchor,
        "observedFontPickerValues":fontObservations,"observedSystemBeforeSerif":visibleOrderObservations,
        "sameViewportBodyPixelsDifferAfterFontChoice":bodyPixelsDiffer,"normalReturnToShelfObserved":returnedNormally,
        "boundary":"Only actual public UI observations are recorded here. Root independently binds the current original TXT/Core scope, initial absent font keys, exact full order, complete raw preferences, original assets and source/products; those are not observable as UI facts. Body pixel inequality is bounded to the same visible viewport after the font-only choice; it does not identify a physical font table or establish full typography/motion acceptance."]
    let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: facts, options: [.sortedKeys]), uniformTypeIdentifier: "public.json")
    attachment.name = "real-font-original-txt-selection-order-cold-and-restoration-facts.json"
    attachment.lifetime = .keepAlways; add(attachment)
}

/// Read only the restored outcome after the preserved Font69 failure.
/// Root binds its final nil font keys/full order before this fresh launch.
func testExistingRestoredFont69ColdReadOnlyTailPreservesOriginalTextAndDefaultOrder() throws {
    let app = XCUIApplication()
    guard !realEpubJourney, app.state == .notRunning else {
        XCTFail("Require the original TXT and Root's actual fresh no-App premise; never terminate a live session")
        throw JourneyError.prerequisite
    }
    let expectedAnchor = "而头颅上那一双和善的双眸正目泛幽光的盯着他"
    let systemLabel = "系统（iOS）", serifLabel = "宋体"
    let previewLabel = "天地玄黄，宇宙洪荒。Reader 123"
    // Exact OCR from Font69's original visible-anchor attachment. This
    // tail never selects a chapter, seeks or restores a preference.
    app.launch()
    try openExistingRuleRoundtripBook(app)
    openModule("home", app: app)
    let chapter = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH 'reading-chapter:'"))
    XCTAssertEqual(chapter.count, 1)
    XCTAssertEqual(chapter.element.identifier, "reading-chapter:1")
    let identity = app.staticTexts.matching(NSPredicate(format: "identifier == %@",
        "reading-book:local|" + String(bookID.dropFirst(5))))
    XCTAssertEqual(identity.count, 1); XCTAssertEqual(identity.element.label, title)
    let actualBookID = identity.element.identifier
    hideControls(app)
    try assertVisible(expectedAnchor, app: app, name: "font69-restored-cold-readonly-original-anchor")
    openModule("appearance", app: app)
    let pickers = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "正文字体"))
    XCTAssertTrue(pickers.firstMatch.waitForExistence(timeout: 5)); XCTAssertEqual(pickers.count, 1)
    let picker = pickers.element
    reveal(picker, towardBottom: false, app: app)
    let choices = ["系统（iOS）", "宋体", "黑体", "楷体", "仿宋", "等宽", "思源宋体", "霞鹜文楷"]
    func currentFont() throws -> String {
        let values = [picker.value as? String, picker.label].compactMap { $0 }
        let match = choices.sorted { $0.count > $1.count }.first { name in
            values.contains { $0 == name || $0.hasSuffix(", " + name) || $0.hasSuffix("," + name)
                || $0.hasSuffix("，" + name) || $0.hasSuffix("、" + name) }
        }
        return try XCTUnwrap(match, "Read the exact actual native font label; do not choose a font")
    }
    let actualFont = try currentFont()
    XCTAssertEqual(actualFont, serifLabel)
    let edit = app.buttons.matching(NSPredicate(format: "label == '编辑' OR label == 'Edit'"))
    XCTAssertEqual(edit.count, 1)
    if !edit.element.isHittable { reveal(edit.element, towardBottom: true, app: app) }
    XCTAssertTrue(edit.element.isHittable && edit.element.isEnabled); edit.element.tap()
    var orderFacts: [String: Any]?
    for step in 0...6 {
        let owners = app.scrollViews.allElementsBoundByIndex.filter { scroll in
            scroll.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "正文字体")).count == 1
                && scroll.staticTexts.matching(NSPredicate(format: "label == %@", previewLabel)).count == 1
                && scroll.cells.containing(.staticText, identifier: systemLabel).count == 1
                && scroll.cells.containing(.staticText, identifier: serifLabel).count == 1
        }
        guard owners.count == 1, let owner = owners.first,
              app.buttons["control-grabber"].label.hasPrefix("完整控制栏"),
              app.keyboards.count == 0 else { throw JourneyError.prerequisite }
        let viewport = owner.frame.intersection(app.frame).insetBy(dx: 10, dy: 10)
        let system = owner.cells.containing(.staticText, identifier: systemLabel).element
        let serif = owner.cells.containing(.staticText, identifier: serifLabel).element
        let systemFrame = system.frame, serifFrame = serif.frame
        guard !viewport.isNull, viewport.width > 180, viewport.height > 180,
              systemFrame.width > 0, systemFrame.height > 0, serifFrame.width > 0, serifFrame.height > 0,
              !systemFrame.intersects(serifFrame) else { throw JourneyError.prerequisite }
        if viewport.contains(systemFrame), viewport.contains(serifFrame) {
            XCTAssertTrue(system.isHittable && serif.isHittable)
            XCTAssertLessThan(systemFrame.midY, serifFrame.midY, "Read the actual restored order; never perform onMove")
            orderFacts = ["safeViewport":NSCoder.string(for: viewport),
                "systemRow":NSCoder.string(for: systemFrame),"serifRow":NSCoder.string(for: serifFrame),
                "completeRowsVisible":true,"observedSystemBeforeSerif":true]
            break
        }
        guard step < 6 else { break }
        let rows = systemFrame.union(serifFrame)
        let preview = owner.staticTexts.matching(NSPredicate(format: "label == %@", previewLabel)).element
        let visible = preview.frame.intersection(viewport)
        let towardBottom = rows.maxY > viewport.maxY
        let missing = towardBottom ? rows.maxY - viewport.maxY : viewport.minY - rows.minY
        guard rows.height <= viewport.height, rows.minX >= viewport.minX, rows.maxX <= viewport.maxX,
              missing > 0, preview.isHittable, !visible.isNull, visible.width > 60, visible.height > 16 else {
            throw JourneyError.prerequisite
        }
        let start = CGPoint(x: visible.midX, y: visible.midY)
        let available = towardBottom ? start.y - viewport.minY - 12 : viewport.maxY - start.y - 12
        let travel = min(max(missing + 12, 36), min(140, available))
        let end = CGPoint(x: start.x, y: start.y + (towardBottom ? -travel : travel))
        guard travel >= 24, viewport.contains(start), viewport.contains(end) else { throw JourneyError.prerequisite }
        // A short real scroll on noninteractive preview text only. Native
        // reorder handles, font menu items and import controls are untouched.
        coordinate(start, app: app).press(forDuration: 0.05,
            thenDragTo: coordinate(end, app: app), withVelocity: .slow, thenHoldForDuration: 0.15)
    }
    let actualOrder = try XCTUnwrap(orderFacts, "Both original font rows must be completely visible in their real owner")
    let done = app.buttons.matching(NSPredicate(format: "label == '完成' OR label == 'Done'"))
    XCTAssertEqual(done.count, 1); XCTAssertTrue(done.element.isHittable && done.element.isEnabled)
    done.element.tap()
    XCTAssertEqual(try currentFont(), serifLabel)
    hideControls(app)
    try assertVisible(expectedAnchor, app: app, name: "font69-restored-readonly-settings-return-original-anchor")
    assertChapter(1, app: app)
    try assertVisible(expectedAnchor, app: app, name: "font69-restored-readonly-final-original-anchor")
    leaveReader(app)
    let facts: [String: Any] = ["originalRun":"large-font-selection-order-native69-1",
        "bookAXID":actualBookID,"chapterAXID":"reading-chapter:1",
        "originalVisibleAnchor":expectedAnchor,"observedFontPickerValue":actualFont,
        "observedSystemBeforeSerif":true,"normalReturnToShelfObserved":true,"actualOrderGeometry":actualOrder,
        "fontChoicesRequested":0,"reorderDragsRequested":0,"annotationWritesRequested":0,
        "boundary":"This is only a new cold read-only tail. Font69 remains failed. Full raw nine-item order, absent font keys, original user preferences/positions/files and exact timing ACKs require the external account; UI observations do not replace them."]
    let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: facts,
        options: [.sortedKeys,.prettyPrinted]), uniformTypeIdentifier: "public.json")
    attachment.name = "real-font69-restored-cold-readonly-tail-facts.json"
    attachment.lifetime = .keepAlways; add(attachment)
}

/// Probe only the existing real Files item. An unavailable or ambiguous
/// Reader activity remains an observed prerequisite failure, never a fake
/// external-open success or an App picker/URL-injection substitute.
func testExistingRealTXTExternalFilesReaderActivityRecognizesDuplicateWithoutLibraryMutation() throws {
    let app = XCUIApplication()
    let filename = "仙子请听我解释.txt"
    guard !realEpubJourney, app.state == .notRunning else {
        XCTFail("Require Root's actual original TXT/no-Reader premise; never stop a live session")
        throw JourneyError.prerequisite
    }
    let handoff = try handOffExternalTXTFromFiles(app, filename: filename, fileTitle: title) {
        $0 == "文本文稿 · 8.9 MB"
    }
    let close = externalTXTImportResult(in: app, filename: filename)
    let duplicate = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "这本书已在书架中")).firstMatch
    XCTAssertTrue(duplicate.waitForExistence(timeout: 120),
        "Require the real existing-SHA duplicate result; pending/error/new import cannot pass")
    evidence(app, "external-TXT-actual-existing-SHA-duplicate-result")
    close.tap()
    XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 20))
    XCTAssertFalse(app.textFields["shelf-filter"].exists, "Preserve any original shelf filter")
    XCTAssertTrue(app.buttons["全部分组"].exists, "Preserve the original group selection")
    let existingBook = app.buttons.matching(NSPredicate(format: "identifier == %@", bookID))
    XCTAssertEqual(existingBook.count, 1)
    XCTAssertTrue(existingBook.element.isHittable && existingBook.element.isEnabled)
    evidence(app, "external-TXT-duplicate-dismissed-original-bookshelf")
    var facts = handoff
    facts["duplicateResultObserved"] = true
    facts["bookAXID"] = bookID
    facts["normalReturnToShelfObserved"] = true
    facts["AppLaunchesRequested"] = 0
    facts["boundary"] = "Root must bind actual Documents original8871723B/aac01d… and preserve all64tables/cache/heads/history/read_records/ledger/oldcommands/files/prefs plus complete .staging manifest. UI batch UUIDs are not Core ACKs; existing-SHA created:false returns before import.parse/persist. Only actual cold bootstrap and an exact new OS Inbox copy, if present, are separately reviewed. No reading session is opened."
    try attachExternalTXTHandoff(facts, name: "external-real-TXT-Files-Reader-duplicate-and-shelf-facts.json")
}

/// The delivery owner provides the untouched public original in Files and
/// an isolated simulator with an empty shelf. Files owns the sole import.
func testGutenbergTXTExternalFilesReaderActivityAddsOriginalToEmptyShelf() throws {
    #if !targetEnvironment(simulator)
    throw XCTSkip("This verification uses the dedicated external-import simulator")
    #else
    let simulator = "Reader-iPhone-Daily-External-20261123"
    let osVersion = UIDevice.current.systemVersion
    guard ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] == simulator,
          UIDevice.current.userInterfaceIdiom == .phone, osVersion == "26.5" else {
        XCTFail("Select the dedicated iOS 26.5 iPhone simulator \(simulator)")
        throw JourneyError.prerequisite
    }
    executionTimeAllowance = 300
    let app = XCUIApplication()
    guard app.state == .notRunning else {
        XCTFail("The fixture preflight must start with Reader stopped")
        throw JourneyError.prerequisite
    }
    let filename = "pg25332.txt"
    let originalSHA = "997442c1d041cc731d57bd164078a1dd6e98a5fe0eb9b6ec8b202edc3d0a5a38"
    let expectedBookID = "book-local:" + originalSHA
    let books = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'book-'"))
    app.launch()
    XCTAssertTrue(app.staticTexts["书架还是空的"].waitForExistence(timeout: 20),
                  "Require the actual empty bookshelf before starting the Files handoff")
    XCTAssertEqual(books.count, 0)
    evidence(app, "external-Gutenberg-confirmed-empty-bookshelf")
    app.terminate()
    XCTAssertEqual(app.state, .notRunning)

    var facts = try handOffExternalTXTFromFiles(app, filename: filename, fileTitle: "pg25332") { metadata in
        // Native file size formatting varies by locale. The source bytes
        // are verified separately and supply the exact admitted book ID.
        ["文本文稿", "纯文本", "Plain Text", "Text Document"].contains { metadata.hasPrefix($0) }
    }
    let close = externalTXTImportResult(in: app, filename: filename)
    XCTAssertTrue(app.staticTexts["已导入书架"].firstMatch.waitForExistence(timeout: 120),
                  "Require a first admission rather than duplicate, pending or failure")
    XCTAssertFalse(app.staticTexts["这本书已在书架中"].firstMatch.exists)
    evidence(app, "external-Gutenberg-real-first-admission-result")
    close.tap()
    let admittedBook = app.buttons[expectedBookID]
    XCTAssertTrue(admittedBook.waitForExistence(timeout: 20))
    XCTAssertEqual(books.allElementsBoundByIndex.map(\.identifier), [expectedBookID])
    XCTAssertTrue(admittedBook.isHittable && admittedBook.isEnabled)
    evidence(app, "external-Gutenberg-exact-SHA-bookshelf-entry")
    facts["simulator"] = simulator
    facts["osVersion"] = osVersion
    facts["emptyBookshelfObserved"] = true
    facts["newAdmissionObserved"] = true
    facts["bookAXID"] = expectedBookID
    facts["expectedOriginalSHA256"] = originalSHA
    facts["expectedOriginalBytes"] = 99_898
    facts["AppLaunchesRequested"] = 1
    facts["normalReturnToShelfObserved"] = true
    try attachExternalTXTHandoff(facts, name: "external-real-Gutenberg-TXT-Files-Reader-first-admission-facts.json")
    #endif
}

func handOffExternalTXTFromFiles(_ app: XCUIApplication, filename: String, fileTitle: String,
                                         matchesShareMetadata: (String) -> Bool) throws -> [String: Any] {
    let files = XCUIApplication(bundleIdentifier: "com.apple.DocumentsApp")
    var readerActivityTaps = 0
    func systemEvidence(_ name: String) {
        let ax = XCTAttachment(string: files.debugDescription)
        ax.name = name + "-actual-Files-AX"; ax.lifetime = .keepAlways; add(ax)
        let image = XCTAttachment(screenshot: files.screenshot())
        image.name = name + "-actual-Files"; image.lifetime = .keepAlways; add(image)
    }
    func unavailable(_ detail: String, name: String) throws -> Never {
        systemEvidence(name)
        XCTFail(detail + ". Preserve this actual prerequisite failure; no alternate route or new file is authorized.")
        throw JourneyError.prerequisite
    }
    if files.state == .notRunning { files.launch() } else { files.activate() }
    let localNames = ["我的 iPhone", "我的iPhone", "On My iPhone"]
    let browseNames = ["浏览", "Browse"]
    var visited = Set<String>()
    var enteredLocal = false, enteredReader = false
    for _ in 0..<6 {
        let local = files.cells.containing(NSPredicate(format: "label IN %@", localNames))
            .allElementsBoundByIndex.filter(\.isHittable)
        if local.count == 1, let cell = local.first, visited.insert("local:" + cell.label).inserted {
            cell.tap(); enteredLocal = true; continue
        }
        if enteredLocal {
            let folders = files.cells.matching(NSPredicate(format:
                "identifier == 'Reader, Container' OR label == 'Reader' OR label BEGINSWITH 'Reader,'"))
                .allElementsBoundByIndex.filter(\.isHittable)
            if folders.count == 1, let cell = folders.first {
                cell.tap(); enteredReader = true; break
            }
        }
        let navigation = files.navigationBars.buttons.matching(NSPredicate(format: "label IN %@", browseNames))
            .allElementsBoundByIndex.filter(\.isHittable)
        if navigation.count == 1, let button = navigation.first,
           visited.insert("navigation-browse:" + button.identifier + button.label).inserted {
            button.tap(); continue
        }
        let tabs = files.tabBars.buttons.matching(NSPredicate(format: "label IN %@", browseNames))
            .allElementsBoundByIndex.filter(\.isHittable)
        if tabs.count == 1, let button = tabs.first,
           visited.insert("tab-browse:" + button.identifier + button.label).inserted {
            button.tap(); continue
        }
        let back = files.navigationBars.buttons.matching(NSPredicate(format: "label IN %@", localNames))
            .allElementsBoundByIndex.filter(\.isHittable)
        if back.count == 1, let button = back.first, visited.insert("back-local:" + button.label).inserted {
            button.tap(); enteredLocal = true; continue
        }
        break
    }
    guard enteredLocal && enteredReader else {
        try unavailable("The real Files Browse → On My iPhone → Reader path was not uniquely exposed",
            name: "external-TXT-native-Files-location-unavailable")
    }
    let names = [filename, fileTitle]
    let originals = files.cells.containing(NSPredicate(format: "label IN %@", names))
    guard originals.firstMatch.waitForExistence(timeout: 10) else {
        try unavailable("The original exact TXT item is not present in this actual Reader folder",
            name: "external-TXT-original-item-unavailable")
    }
    let visible = originals.allElementsBoundByIndex.filter(\.isHittable)
    guard visible.count == 1, let original = visible.first,
          original.staticTexts.matching(NSPredicate(format: "label IN %@", names)).count == 1 else {
        try unavailable("Require one exact original filename cell; no default file tap or blind scrolling",
            name: "external-TXT-original-item-ambiguous")
    }
    let originalCellLabel = original.label
    original.press(forDuration: 1.0)
    let activityNames = ["Reader", "Open in Reader", "Copy to Reader",
        "在 Reader 中打开", "在Reader中打开", "拷贝到 Reader", "拷贝到Reader"]
    var actualShareCaption: String?
    var actualShareMetadata: String?
    func actualReaderActivities() throws -> [XCUIElement] {
        let owners = files.otherElements.matching(identifier: "ActivityListView")
        if owners.count > 0 {
            guard owners.count == 1 else {
                try unavailable("The actual native sharing owner must be unique",
                    name: "external-TXT-native-share-owner-ambiguous")
            }
            let owner = owners.element
            let bars = owner.navigationBars.matching(identifier: "UIActivityContentView")
            guard bars.firstMatch.waitForExistence(timeout: 5), bars.count == 1 else {
                try unavailable("The actual native share owner must expose its content caption bar",
                    name: "external-TXT-native-share-caption-bar-unavailable")
            }
            // These are the original Files71 native Other captions, not
            // StaticText or the dimmed filename cell behind the sheet.
            let tops = bars.element.otherElements.matching(identifier: "LP.CaptionBar.TopCaption")
            let bottoms = bars.element.otherElements.matching(identifier: "LP.CaptionBar.BottomCaption")
            guard tops.firstMatch.waitForExistence(timeout: 5), bottoms.firstMatch.waitForExistence(timeout: 5),
                  tops.count == 1, bottoms.count == 1,
                  tops.element.label == fileTitle,
                  matchesShareMetadata(bottoms.element.label) else {
                try unavailable("The real share captions must identify this exact original TXT title, kind and observed size",
                    name: "external-TXT-native-share-file-identity-unconfirmed")
            }
            let viewport = owner.frame.intersection(files.frame)
            guard !viewport.isNull, viewport.width > 100, viewport.height > 100,
                  tops.element.frame.width > 0, tops.element.frame.height > 0,
                  bottoms.element.frame.width > 0, bottoms.element.frame.height > 0,
                  viewport.contains(tops.element.frame), viewport.contains(bottoms.element.frame) else {
                try unavailable("Both exact native share captions must be visibly inside this same actual owner",
                    name: "external-TXT-native-share-captions-not-visible")
            }
            actualShareCaption = tops.element.label
            actualShareMetadata = bottoms.element.label
            let collections = owner.collectionViews.matching(identifier: "activityCollectionView")
            guard collections.count == 1 else {
                try unavailable("Require this owner's actual native activity collection",
                    name: "external-TXT-native-share-collection-unavailable")
            }
            let collection = collections.element
            let readers = collection.cells.matching(NSPredicate(format:
                "identifier == 'shareCell' AND label == 'Reader'"))
            let deadline = ProcessInfo.processInfo.systemUptime + 35
            var priorVisible: [String]?, activityRows: [[String]] = []
            for step in 0...6 {
                let readerCount = readers.count
                guard readerCount <= 1 else { break }
                let visible = readers.allElementsBoundByIndex.filter {
                    $0.isHittable && $0.isEnabled && $0.frame.width > 0 && $0.frame.height > 0
                        && viewport.contains($0.frame)
                }
                if readerCount == 1, visible.count == 1 { return visible }
                let appMore = collection.cells.matching(NSPredicate(format:
                    "identifier == 'shareCell' AND label IN %@", ["更多", "More"]))
                if appMore.count == 1, appMore.element.isHittable,
                   viewport.contains(appMore.element.frame), ProcessInfo.processInfo.systemUptime < deadline {
                    appMore.element.tap()
                    let apps = files.otherElements.matching(identifier: "ShareSheet.EditAppsView")
                    guard apps.firstMatch.waitForExistence(timeout: 10), apps.count == 1 else {
                        try unavailable("Require the actual expanded native Apps owner",
                            name: "external-TXT-expanded-native-apps-owner-unavailable")
                    }
                    let tables = apps.element.tables.matching(identifier: "tableView")
                    guard tables.count == 1 else {
                        try unavailable("Require this Apps owner's native table",
                            name: "external-TXT-expanded-native-apps-table-unavailable")
                    }
                    let table = tables.element
                    let expanded = table.cells.containing(NSPredicate(format:
                        "identifier == 'activityTitleLabel' AND label == 'Reader'"))
                    guard expanded.firstMatch.waitForExistence(timeout: 10), expanded.count == 1 else {
                        try unavailable("Require one explicit Reader choice in the actual native expanded app list",
                            name: "external-TXT-expanded-native-Reader-choice-unavailable")
                    }
                    let revealDeadline = ProcessInfo.processInfo.systemUptime + 45
                    var previousY: CGFloat?
                    for reveal in 0...5 {
                        let window = files.frame
                        let safeTable = table.frame.intersection(window).insetBy(dx: 0, dy: 100)
                        let row = expanded.element
                        let frame = row.frame
                        if frame.width > 0, frame.height > 0, safeTable.contains(frame),
                           row.isHittable, row.isEnabled {
                            return [row]
                        }
                        guard reveal < 5, ProcessInfo.processInfo.systemUptime < revealDeadline,
                              safeTable.width > 100, safeTable.height > 100,
                              frame.maxY > safeTable.maxY,
                              previousY.map({ frame.minY < $0 - 1 }) ?? true else { break }
                        previousY = frame.minY
                        let distance = min(safeTable.height, max(80, frame.maxY - safeTable.maxY + 40))
                        let origin = files.coordinate(withNormalizedOffset: .zero)
                        origin.withOffset(CGVector(dx: safeTable.midX - window.minX,
                            dy: safeTable.maxY - window.minY))
                            .press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(
                                dx: safeTable.midX - window.minX, dy: safeTable.maxY - distance - window.minY)),
                                withVelocity: .slow, thenHoldForDuration: 0.05)
                    }
                    try unavailable("The explicit Reader row must become visible and actionable after bounded native table scrolling",
                        name: "external-TXT-expanded-native-Reader-not-actionable")
                }
                guard step < 6, ProcessInfo.processInfo.systemUptime < deadline else { break }
                let rowViewport = collection.frame.intersection(viewport)
                guard rowViewport.width > 100, rowViewport.height > 40 else { break }
                let labels = collection.cells.allElementsBoundByIndex.filter {
                    rowViewport.contains($0.frame)
                }.map(\.label)
                activityRows.append(labels)
                guard !labels.isEmpty, labels != priorVisible else { break }
                priorVisible = labels
                // Real phones may have more installed sharing apps than
                // the original native target. Stay in this exact app row.
                let window = files.frame
                let start = CGPoint(x: rowViewport.maxX - rowViewport.width * 0.15, y: rowViewport.midY)
                let end = CGPoint(x: rowViewport.minX + rowViewport.width * 0.15, y: rowViewport.midY)
                guard window.width > 100, window.height > 100, window.contains(start), window.contains(end) else { break }
                let origin = files.coordinate(withNormalizedOffset: .zero)
                origin.withOffset(CGVector(dx: start.x - window.minX, dy: start.y - window.minY))
                    .press(forDuration: 0.05,
                        thenDragTo: origin.withOffset(CGVector(dx: end.x - window.minX, dy: end.y - window.minY)),
                        withVelocity: .slow, thenHoldForDuration: 0.05)
            }
            let trace = XCTAttachment(string: activityRows.map { $0.joined(separator: " | ") }.joined(separator: "\n"))
            trace.name = "external-TXT-actual-native-activity-row-trace"; trace.lifetime = .keepAlways; add(trace)
            try unavailable("Require one explicitly named Reader shareCell in this exact native app row after bounded native scrolling",
                name: "external-TXT-native-Reader-shareCell-ambiguous-or-absent")
        }
        // Preserve the original direct context-menu path if the real
        // system exposes an explicit Reader menu item instead of a sheet.
        let bars = files.navigationBars.allElementsBoundByIndex.map(\.frame)
        let predicate = NSPredicate(format: "label IN %@", activityNames)
        let menuItems = files.menuItems.matching(predicate).allElementsBoundByIndex.filter(\.isHittable)
        let candidates = menuItems.isEmpty ? files.buttons.matching(predicate).allElementsBoundByIndex.filter(\.isHittable) : menuItems
        return candidates.filter { item in
            item.isEnabled && item.frame.intersects(files.frame)
                && !bars.contains(where: { $0.contains(CGPoint(x: item.frame.midX, y: item.frame.midY)) })
        }
    }
    var activities: [XCUIElement] = []
    var shareTapped = false
    let sharePredicate = NSPredicate(format: "label IN %@", ["共享", "分享", "Share"])
    let buttons = files.buttons.matching(sharePredicate).allElementsBoundByIndex.filter(\.isHittable)
    let shares = buttons.isEmpty ? files.menuItems.matching(sharePredicate).allElementsBoundByIndex.filter(\.isHittable) : []
    let actual = buttons.isEmpty ? shares : buttons
    if actual.count == 1, let share = actual.first, share.isEnabled {
        share.tap(); shareTapped = true
        let owner = files.otherElements.matching(identifier: "ActivityListView")
        guard owner.firstMatch.waitForExistence(timeout: 5), owner.count == 1 else {
            try unavailable("The normal Share action must produce one actual native ActivityListView",
                name: "external-TXT-native-share-owner-unavailable")
        }
        // The original item and native captions are checked below; retain
        // full Files AX/screenshots on failure rather than at every step.
        activities = try actualReaderActivities()
    } else {
        activities = try actualReaderActivities()
    }
    guard activities.count == 1, let activity = activities.first else {
        try unavailable("Reader is not a unique explicitly named activity in this actual original-file menu",
            name: "external-TXT-native-Reader-activity-ambiguous-or-absent")
    }
    let actualActivityLabel = activity.label
    activity.tap(); readerActivityTaps += 1 // Exactly one normal system handoff; never activate or launch Reader here.
    waitUntil("The one actual Files Reader activity foregrounds Reader", timeout: 30) {
        app.state == .runningForeground
    }
    XCTAssertEqual(readerActivityTaps, 1)
    return ["fileName": filename, "originalFilesCellLabel": originalCellLabel,
        "enteredActualLocalReaderFolder": enteredLocal && enteredReader, "shareActionTapped": shareTapped,
        "actualReaderActivityLabel": actualActivityLabel, "readerActivityTaps": readerActivityTaps,
        "actualShareCaption": actualShareCaption.map { $0 as Any } ?? NSNull(),
        "actualShareMetadata": actualShareMetadata.map { $0 as Any } ?? NSNull(),
        "URLInjectionsRequested": 0, "fileWritesRequested": 0, "bookOpensRequested": 0]
}

func externalTXTImportResult(in app: XCUIApplication, filename: String) -> XCUIElement {
    let close = app.buttons["关闭导入结果"]
    XCTAssertTrue(close.waitForExistence(timeout: 30))
    XCTAssertTrue(app.staticTexts["本地导入"].exists)
    XCTAssertGreaterThan(app.staticTexts.matching(NSPredicate(format: "label == %@", filename)).count, 0,
        "The actual import owner must identify the original filename; its header and item may both expose that same text")
    return close
}

func attachExternalTXTHandoff(_ facts: [String: Any], name: String) throws {
    let result = XCTAttachment(data: try JSONSerialization.data(withJSONObject: facts,
        options: [.sortedKeys,.prettyPrinted]), uniformTypeIdentifier: "public.json")
    result.name = name
    result.lifetime = .keepAlways; add(result)
}

/// Existing untouched Downloads EPUB only; no import or generated book.
/// Root binds fresh Large book/source/chapter20/scalar233/version facts and
/// all old notes/drafts before selecting this single native method.
}
