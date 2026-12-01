import XCTest
import UIKit
import Vision
import CryptoKit

extension ReaderReadingToolsJourneyTests {
func quickAutomaticPage(_ app: XCUIApplication) throws {
    let matches = app.buttons.matching(identifier: "control-grabber")
    guard matches.count == 1 else { XCTFail("Use the unique actual reading grabber"); throw JourneyError.prerequisite }
    let grabber = matches.element
    if grabber.label.hasPrefix("完整控制栏") {
        guard grabber.isEnabled, grabber.isHittable else { XCTFail("The Full grabber must be a real visible touch target"); throw JourneyError.prerequisite }
        grabber.tap()
    }
    waitUntil("Actual Quick automatic endpoint", timeout: 5) { grabber.label.hasPrefix("快捷控制栏") }
    guard grabber.label.hasPrefix("快捷控制栏"), observedQuickAutomaticSpeed(app) != nil else {
        XCTFail("The real Quick speed buttons and readout must be unique and visible")
        throw JourneyError.prerequisite
    }
}
func fullAutomaticPage(_ app: XCUIApplication) throws {
    let matches = app.buttons.matching(identifier: "control-grabber")
    guard matches.count == 1 else { XCTFail("Use the unique actual reading grabber"); throw JourneyError.prerequisite }
    let grabber = matches.element
    guard grabber.label.hasPrefix("快捷控制栏"), grabber.isEnabled, grabber.isHittable else {
        XCTFail("Return from the actual Quick endpoint using its real grabber")
        throw JourneyError.prerequisite
    }
    grabber.tap()
    waitUntil("Actual Full automatic endpoint", timeout: 5) { grabber.label.hasPrefix("完整控制栏") }
    guard grabber.label.hasPrefix("完整控制栏"), app.buttons["auto-page-toggle"].exists else {
        XCTFail("Only the actual Full automatic panel exposes its native slider")
        throw JourneyError.prerequisite
    }
}
func observedQuickAutomaticSpeed(_ app: XCUIApplication) -> Int? {
    guard app.buttons["control-grabber"].label.hasPrefix("快捷控制栏") else { return nil }
    let slower = app.buttons.matching(NSPredicate(format: "label == %@", "减慢自动翻页"))
    let faster = app.buttons.matching(NSPredicate(format: "label == %@", "加快自动翻页"))
    guard slower.count == 1, faster.count == 1 else { return nil }
    let left = slower.element, right = faster.element
    guard left.isEnabled, right.isEnabled, left.isHittable, right.isHittable,
          app.frame.contains(left.frame), app.frame.contains(right.frame), right.frame.minX > left.frame.maxX else { return nil }
    let region = CGRect(x: left.frame.maxX, y: min(left.frame.minY, right.frame.minY),
        width: right.frame.minX - left.frame.maxX, height: max(left.frame.maxY, right.frame.maxY) - min(left.frame.minY, right.frame.minY))
    // Full's retained endpoint labels must not masquerade as the current
    // value. Read only the actual label between the two visible Quick keys.
    let values = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", #"^[0-9]{1,2} 秒$"#))
        .allElementsBoundByIndex.filter { $0.isHittable && region.contains($0.frame) }
    guard values.count == 1, let value = Int(values[0].label.replacingOccurrences(of: " 秒", with: "")), (2...20).contains(value) else { return nil }
    return value
}
func stepAutomaticSpeed(to target: Int, owner: AutomaticSpeedRestoration, app: XCUIApplication) throws {
    guard (2...20).contains(target), let current = observedQuickAutomaticSpeed(app), owner.ownedValues.contains(current) else {
        XCTFail("Preserve an automatic speed outside the original and this owner's requested/observed values")
        throw JourneyError.prerequisite
    }
    var value = current
    let count = abs(target - current)
    guard count <= 18 else { throw JourneyError.prerequisite }
    for _ in 0..<count {
        let next = value + (target > value ? 1 : -1)
        let label = next > value ? "减慢自动翻页" : "加快自动翻页"
        let matches = app.buttons.matching(NSPredicate(format: "label == %@", label))
        guard matches.count == 1, matches.element.isEnabled, matches.element.isHittable,
              observedQuickAutomaticSpeed(app) == value else {
            XCTFail("Only one actual one-second control may advance the same observed speed")
            throw JourneyError.prerequisite
        }
        owner.requested = true; owner.ownedValues.insert(next) // Arm before the real touch.
        matches.element.tap()
        waitUntil("Actual Quick speed becomes exactly \(next) seconds", timeout: 5) { self.observedQuickAutomaticSpeed(app) == next }
        guard observedQuickAutomaticSpeed(app) == next else { throw JourneyError.prerequisite }
        let observation = XCTAttachment(string: "beforeSeconds=\(value)\nrequestedSeconds=\(next)\nobservedSeconds=\(next)\ncontrol=\(label)")
        observation.name = "auto-speed-owned-native-one-second-step"; observation.lifetime = .keepAlways; add(observation)
        value = next
    }
    XCTAssertEqual(observedQuickAutomaticSpeed(app), target)
}
func assertFullAutomaticSpeed(_ seconds: Int, app: XCUIApplication) throws {
    let matches = app.sliders.matching(NSPredicate(format: "label == %@", "自动翻页速度"))
    guard matches.count == 1 else { XCTFail("Require one actual Full speed slider"); throw JourneyError.prerequisite }
    let control = matches.element
    reveal(control, towardBottom: true, app: app)
    guard control.isEnabled, control.isHittable else {
        XCTFail("The native Full slider must be visible before its value confirms the actual speed")
        throw JourneyError.prerequisite
    }
    let rawValue = control.value
    let rawType = rawValue.map { String(reflecting: type(of: $0)) } ?? "nil"
    let observation = XCTAttachment(string: "rawValue=\(String(describing: rawValue))\nrawType=\(rawType)\nexpectedSeconds=\(seconds)\ncontrolLabel=\(control.label)\nendpoint=\(app.buttons["control-grabber"].label)")
    observation.name = "auto-speed-actual-full-native-value-and-unit"; observation.lifetime = .keepAlways; add(observation)
    let text = try XCTUnwrap(rawValue as? String).trimmingCharacters(in: .whitespacesAndNewlines)
    XCTAssertTrue(app.staticTexts["\(seconds) 秒"].exists, "Read the actual selected UI speed before testing its consumer")
    if text.hasSuffix("%") {
        let percent = try XCTUnwrap(Double(String(text.dropLast()).trimmingCharacters(in: .whitespaces)))
        guard percent.isFinite, (0...100).contains(percent) else {
            XCTFail("Preserve an invalid native percentage instead of guessing its unit")
            throw JourneyError.prerequisite
        }
        XCTAssertEqual(CGFloat(percent / 100), CGFloat(seconds - 2) / 18, accuracy: 0.015)
    } else {
        guard text.range(of: #"^[0-9]+(?:\.[0-9]+)?$"#, options: .regularExpression) != nil,
              let actualSeconds = Double(text), (2...20).contains(actualSeconds) else {
            XCTFail("A non-percent native value must be an actual 2...20 second value; unknown units are preserved")
            throw JourneyError.prerequisite
        }
        XCTAssertEqual(actualSeconds, Double(seconds), "The native seconds value must exactly match the observed Full speed")
    }
}
func restoreAutomaticSpeed(_ owner: AutomaticSpeedRestoration, app: XCUIApplication) throws {
    guard owner.requested, !owner.restored else { return }
    try openAutomaticRestorationPanel(app)
    guard app.buttons["auto-page-toggle"].label == "开始自动翻页", !app.buttons["auto-page-stop"].isEnabled else {
        XCTFail("Stop this method's automatic session before restoring its speed")
        throw JourneyError.prerequisite
    }
    try quickAutomaticPage(app)
    try stepAutomaticSpeed(to: owner.original, owner: owner, app: app)
    try fullAutomaticPage(app)
    try assertFullAutomaticSpeed(owner.original, app: app)
    owner.restored = true
}

struct AutomaticDisplayRecoveryTuple: Decodable {
    let mode: String
    let transition: String
    let selectable: String
    let paper: String
}
struct Display { let mode: String; let transition: String; let selectable: String; let paper: String }
final class DisplaySetupRestoration {
    let paper: String
    let mode: String
    var modeChangeRequested = false
    var anyChangeRequested = false
    var handedOff = false
    init(paper: String, mode: String) { self.paper = paper; self.mode = mode }
}
func configureDisplay(_ app: XCUIApplication) throws -> Display {
    openModule("appearance", app: app)
    let papers = ["日间", "暖白", "夜间", "暖夜", "纸纹", "青叶纹", "靛夜", "林夜纹"] as NSArray
    let selectedPapers = app.buttons.matching(NSPredicate(format: "label IN %@", papers))
        .allElementsBoundByIndex.filter(\.isSelected)
    XCTAssertEqual(selectedPapers.count, 1, "Preserve the actual original paper before this contrast-specific paint measurement")
    let oldPaper = try XCTUnwrap(selectedPapers.first).label
    let mode = app.buttons["reading-page-mode"]
    reveal(mode, towardBottom: true, app: app)
    let oldMode = try menuValue(mode, choices: ["滚动", "分页"])
    let setup = DisplaySetupRestoration(paper: oldPaper, mode: oldMode)
    // Register mode first so XCTest restores it last, even when another
    // stage's teardown fails. Successful setup hands every stage off to
    // the caller's existing complete Display owner.
    addTeardownBlock {
        guard !setup.handedOff, setup.anyChangeRequested else { return }
        if app.state != .runningForeground { app.activate() }
        self.openModule("appearance", app: app)
        let picker = app.buttons["reading-page-mode"]
        self.reveal(picker, towardBottom: true, app: app)
        if setup.modeChangeRequested {
            try self.restoreSetupChoice(setup.mode, changedTo: "分页", picker: picker,
                choices: ["滚动", "分页"], app: app)
        } else {
            XCTAssertEqual(try self.menuValue(picker, choices: ["滚动", "分页"]), setup.mode,
                           "Setup never owned a change to the original mode")
        }
        self.evidence(app, "tools-setup-captured-display-changes-restored")
        self.hideControls(app)
    }
    if oldMode != "分页" {
        setup.modeChangeRequested = true; setup.anyChangeRequested = true
        choose("分页", picker: mode, app: app)
    }
    let transition = app.buttons["reading-page-transition"]
    reveal(transition, towardBottom: true, app: app)
    let oldTransition = try menuValue(transition, choices: ["仿真", "覆盖", "滑动", "无动画"])
    if oldTransition != "滑动" {
        setup.anyChangeRequested = true
        addTeardownBlock {
            guard !setup.handedOff else { return }
            if app.state != .runningForeground { app.activate() }
            self.openModule("appearance", app: app)
            let mode = app.buttons["reading-page-mode"]
            self.reveal(mode, towardBottom: true, app: app)
            guard try self.menuValue(mode, choices: ["滚动", "分页"]) == "分页" else {
                XCTFail("Preserve an unexpected mode; do not guess a hidden transition value")
                throw JourneyError.prerequisite
            }
            let picker = app.buttons["reading-page-transition"]
            self.reveal(picker, towardBottom: true, app: app)
            try self.restoreSetupChoice(oldTransition, changedTo: "滑动", picker: picker,
                choices: ["仿真", "覆盖", "滑动", "无动画"], app: app)
        }
        choose("滑动", picker: transition, app: app)
    }
    let selectable = app.switches["长按选择文本"]
    reveal(selectable, towardBottom: true, app: app)
    let oldSelectable = try XCTUnwrap(selectable.value as? String)
    if oldSelectable != "1" {
        guard oldSelectable == "0" else {
            XCTFail("Preserve an unrecognized original text-selection choice")
            throw JourneyError.prerequisite
        }
        setup.anyChangeRequested = true
        addTeardownBlock {
            guard !setup.handedOff else { return }
            if app.state != .runningForeground { app.activate() }
            self.openModule("appearance", app: app)
            let row = app.switches["长按选择文本"]
            self.reveal(row, towardBottom: true, app: app)
            let actual = try XCTUnwrap(row.value as? String)
            guard actual == oldSelectable || actual == "1" else {
                XCTFail("Preserve a selection setting not attributable to this setup")
                throw JourneyError.prerequisite
            }
            if actual != oldSelectable { self.setSwitch(row, to: oldSelectable) }
        }
        setSwitch(selectable, to: "1")
    }
    hideControls(app)
    let original = Display(mode: setup.mode, transition: oldTransition, selectable: oldSelectable, paper: setup.paper)
    setup.handedOff = true
    return original
}
func restoreSetupChoice(_ original: String, changedTo target: String, picker: XCUIElement,
                                choices: [String], app: XCUIApplication) throws {
    // Arming before a tap is not proof of a change. Restore only when the
    // current normal UI confirms this setup's requested value; an already
    // original value needs no write, and another value is preserved.
    let actual = try menuValue(picker, choices: choices)
    guard actual == original || actual == target else {
        XCTFail("Preserve a display choice not attributable to this setup")
        throw JourneyError.prerequisite
    }
    if actual != original { choose(original, picker: picker, app: app) }
}
func selectDayPaperForPaint(_ app: XCUIApplication) {
    // The frozen night selection composites to RGB(52,46,38) over paper
    // RGB(43,40,35), a real distance18. The unchanged >=36/.12 metric is
    // meaningful on the actual day paper; it cannot reject night painting
    // merely for using the approved subtle night colour. Teardown is
    // registered before this paper change, including for fail-fast asserts.
    openModule("appearance", app: app)
    let day = app.buttons["日间"]
    reveal(day, towardBottom: false, app: app); day.tap()
    XCTAssertTrue(day.isSelected)
    evidence(app, "tools-actual-day-paper-contrast-prerequisite")
    hideControls(app)
}
func restoreDisplay(_ old: Display, app: XCUIApplication) throws {
    openModule("appearance", app: app)
    let mode = app.buttons["reading-page-mode"]
    reveal(mode, towardBottom: true, app: app); choose("分页", picker: mode, app: app)
    let transition = app.buttons["reading-page-transition"]
    reveal(transition, towardBottom: true, app: app); choose(old.transition, picker: transition, app: app)
    let selectable = app.switches["长按选择文本"]
    reveal(selectable, towardBottom: true, app: app); setSwitch(selectable, to: old.selectable)
    reveal(mode, towardBottom: false, app: app); choose(old.mode, picker: mode, app: app)
    let paper = try originalPaperControl(old.paper, app: app)
    paper.tap()
    XCTAssertTrue(paper.isSelected, "Restore the original paper through its normal visible control even after a failed test")
    evidence(app, "tools-original-reader-display-restored"); hideControls(app)
}
func originalPaperControl(_ name: String, app: XCUIApplication) throws -> XCUIElement {
    // The paper buttons are in LazyVGrid and can be absent from AX while
    // offscreen. Its eager section heading still identifies the real Full
    // appearance ScrollView; reveal that before querying the original key.
    let headings = app.staticTexts.matching(NSPredicate(format: "label == %@", "阅读纸色"))
    guard headings.count == 1 else {
        XCTFail("Require the unique actual paper section heading")
        throw JourneyError.prerequisite
    }
    reveal(headings.element, towardBottom: false, app: app)
    guard headings.element.isHittable else { throw JourneyError.prerequisite }
    let papers = app.buttons.matching(NSPredicate(format: "label == %@", name))
    guard papers.count == 1 else {
        XCTFail("The exact original paper must materialize uniquely after revealing its real section")
        throw JourneyError.prerequisite
    }
    let paper = papers.element
    reveal(paper, towardBottom: false, app: app)
    guard paper.isEnabled, paper.isHittable else { throw JourneyError.prerequisite }
    return paper
}

func importAndOpenOriginal(_ app: XCUIApplication) throws {
    if app.buttons["书架"].waitForExistence(timeout: 10) { app.buttons["书架"].tap() }
    neutralShelf(app)
    app.buttons["更多书架操作"].tap(); app.buttons["import-book"].tap()
    let files = app.cells.containing(NSPredicate(format: "label == %@ OR label == %@", title, title + ".txt"))
    if !files.firstMatch.waitForExistence(timeout: 3) {
        let reader = app.cells.matching(NSPredicate(format: "identifier == 'Reader, Container' OR label BEGINSWITH 'Reader,'")).firstMatch
        XCTAssertTrue(reader.waitForExistence(timeout: 10), "Provision the real original TXT, not a generated substitute"); reader.tap()
    }
    XCTAssertTrue(files.firstMatch.waitForExistence(timeout: 15)); XCTAssertEqual(files.count, 1)
    evidence(app, "tools-real-original-system-picker"); files.firstMatch.tap()
    if app.buttons["打开"].waitForExistence(timeout: 2) { app.buttons["打开"].tap() }
    XCTAssertTrue(app.buttons["关闭导入结果"].waitForExistence(timeout: 20))
    let result = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '已导入书架' OR label CONTAINS '这本书已在书架中'")).firstMatch
    XCTAssertTrue(result.waitForExistence(timeout: 180), app.debugDescription)
    app.buttons["关闭导入结果"].tap(); openBook(app)
}
func neutralShelf(_ app: XCUIApplication) {
    XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 20))
    if app.textFields["shelf-filter"].exists { app.buttons["bookshelf-filter-close"].tap() }
    if !app.buttons["全部分组"].exists {
        let sorts = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '默认顺序' OR label BEGINSWITH '加入时间' OR label BEGINSWITH '最近阅读' OR label BEGINSWITH '书名' OR label BEGINSWITH '作者'"))
        let sort = sorts.allElementsBoundByIndex.filter(\.isHittable).sorted {
            abs($0.frame.midY - $1.frame.midY) < 10 ? $0.frame.maxX > $1.frame.maxX : $0.frame.midY < $1.frame.midY
        }.first
        guard let sort else { XCTFail("Actual shelf sort/group row missing"); return }
        let group = app.buttons.allElementsBoundByIndex.filter { $0.isHittable && $0.frame.maxX < sort.frame.minX && abs($0.frame.midY - sort.frame.midY) < 10 }
        XCTAssertEqual(group.count, 1); group.first?.tap()
        XCTAssertTrue(app.buttons["全部分组"].waitForExistence(timeout: 5)); app.buttons["全部分组"].tap()
    }
}
func openBook(_ app: XCUIApplication) {
    neutralShelf(app)
    let book = app.buttons[bookID]; XCTAssertTrue(book.waitForExistence(timeout: 20)); book.tap()
    XCTAssertTrue(body(app).waitForExistence(timeout: 30))
}
func body(_ app: XCUIApplication) -> XCUIElement {
    if realEpubJourney {
        return app.descendants(matching: .any).matching(identifier: "reading-ebook-body").firstMatch
    }
    return app.textViews["reading-body"]
}
func openModule(_ module: String, app: XCUIApplication) {
    let grabber = app.buttons["control-grabber"]
    if !grabber.exists {
        body(app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        XCTAssertTrue(grabber.waitForExistence(timeout: 5))
    }
    // Full's invisible module bar is not a navigation entry. Establish the
    // real Quick endpoint before asking for a visible module button.
    if grabber.label.hasPrefix("完整控制栏") {
        grabber.tap()
        waitUntil("Actual Quick endpoint before module navigation", timeout: 5) {
            grabber.label.hasPrefix("快捷控制栏")
        }
    }
    let button = app.buttons["control-module-" + module]
    XCTAssertTrue(button.waitForExistence(timeout: 5)); XCTAssertTrue(button.isHittable); button.tap()
    if module != "home" {
        if !grabber.label.hasPrefix("完整控制栏") { grabber.tap() }
        waitUntil("Actual full reading controls", timeout: 5) { grabber.label.hasPrefix("完整控制栏") }
    }
}
func openTool(_ name: String, app: XCUIApplication) {
    openModule("settings", app: app)
    let action = app.buttons[name]; XCTAssertTrue(action.waitForExistence(timeout: 5)); action.tap()
    waitUntil("Nested actual reading tool", timeout: 5) { app.buttons["control-grabber"].label.hasPrefix("完整控制栏") }
}
func hideControls(_ app: XCUIApplication) {
    let hide = app.buttons["收起阅读控制"]
    XCTAssertTrue(hide.waitForExistence(timeout: 5)); hide.tap()
    waitUntil("Reading controls dismissed", timeout: 5) { !app.buttons["control-grabber"].isHittable }
}
func chooseChapter(_ index: Int, seekStart: Bool, app: XCUIApplication) {
    openModule("directory", app: app)
    let directory = app.buttons.matching(NSPredicate(format: "label == '目录' AND identifier != 'control-module-directory'")).firstMatch
    XCTAssertTrue(directory.waitForExistence(timeout: 5)); directory.tap()
    let query = app.textFields["directory-query"]
    if query.exists && !isEmpty(query) { replace(query, with: "") }
    let chapter = app.buttons["chapter-\(index)"]; reveal(chapter, towardBottom: true, chapterIndex: index, app: app)
    XCTAssertTrue(chapter.isEnabled && chapter.isHittable); chapter.tap()
    waitUntil("Canonical chapter \(index) selected", timeout: 25) { chapter.isSelected }
    if seekStart { app.buttons["章首"].tap() }
    hideControls(app)
}
func assertChapter(_ index: Int, app: XCUIApplication) {
    openModule("directory", app: app)
    let chapter = app.buttons["chapter-\(index)"]
    reveal(chapter, towardBottom: true, chapterIndex: index, app: app)
    XCTAssertTrue(chapter.isSelected, "Check the actual jump without selecting a new chapter")
    hideControls(app)
}
func leaveReader(_ app: XCUIApplication) {
    openModule("home", app: app); app.buttons["leave-reader"].tap()
    XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 20))
}
func turn(_ app: XCUIApplication, awayFrom old: String) throws {
    body(app).swipeLeft()
    waitUntil("Real page must change", timeout: 20) {
        guard let text = try? self.screen(app).text else { return false }; return !self.normalized(text).contains(old)
    }
}
func menuAction(_ labels: [String], app: XCUIApplication) throws -> XCUIElement {
    for _ in 0..<4 {
        for label in labels {
            for item in [app.buttons[label], app.menuItems[label]] {
                if item.waitForExistence(timeout: 0.5) && item.isHittable { return item }
            }
        }
        // The retained native iOS menu exposes its next-page arrow as
        // “前进”; its Copy item is “拷贝” on this actual system locale.
        let more = ["前进", "显示更多项目", "Show more items", "更多", "More"].map { app.buttons[$0] }.first { $0.exists && $0.isHittable }
        if let more { more.tap() }
    }
    XCTFail("Actual native edit menu missing: " + labels.joined(separator: "/"))
    throw JourneyError.nativeSelection
}
func replace(_ field: XCUIElement, with value: String) {
    XCTAssertTrue(field.waitForExistence(timeout: 5)); field.tap()
    if !isEmpty(field) { field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: (field.value as? String ?? "").count)) }
    field.typeText(value + "\n")
}
func isEmpty(_ field: XCUIElement) -> Bool {
    let value = field.value as? String ?? ""; return value.isEmpty || value == field.placeholderValue
}
func fill(_ placeholder: String, _ text: String, towardBottom: Bool = true, app: XCUIApplication) throws {
    // Keyboard dismissal and long preview text can leave a zero-frame AX
    // field thousands of points above the viewport. Re-establish the real
    // form's name row before each input instead of guessing its direction.
    let anchor = textInput("规则名称", app: app)
    reveal(anchor, towardBottom: false, app: app)
    XCTAssertTrue(anchor.isHittable)
    let field = textInput(placeholder, app: app); reveal(field, towardBottom: towardBottom, app: app)
    XCTAssertTrue(field.exists && field.isHittable); field.tap()
    let focused = textInput(placeholder, app: app)
    XCTAssertTrue(focused.exists)
    if !isEmpty(focused) { focused.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: (focused.value as? String ?? "").count)) }
    // Axis.vertical text fields treat Return as content. Do not silently
    // append a newline to the real literal/replacement/scope definitions.
    focused.typeText(text)
    let updated = textInput(placeholder, app: app)
    XCTAssertEqual(updated.value as? String, text)
    dismissKeyboardByScrolling(app, field: updated)
}
func textInput(_ identifier: String, app: XCUIApplication) -> XCUIElement {
    // The same SwiftUI axis.vertical input can change its reported AX role
    // when focused, and its placeholder disappears after entering content.
    // Resolve the replacement form's semantic names to declared stable IDs;
    // every input stage keeps that identity without a role/value predicate.
    let stableID: String
    switch identifier {
    case "规则名称": stableID = "replacement-draft-name"
    case "匹配内容": stableID = "replacement-draft-pattern"
    case "替换为": stableID = "replacement-draft-replacement"
    case "规则分组": stableID = "replacement-draft-group"
    case "排除范围": stableID = "replacement-draft-exclude-scope"
    case "作用范围，留空为全部": stableID = "replacement-draft-scope"
    default: stableID = identifier
    }
    return app.descendants(matching: .any).matching(identifier: stableID).firstMatch
}
func dismissKeyboardByScrolling(_ app: XCUIApplication, field: XCUIElement) {
    guard app.keyboards.firstMatch.exists else { return }
    let hide = app.buttons.matching(NSPredicate(format: "label == '隐藏键盘' OR label == 'Hide keyboard' OR label == 'Dismiss keyboard'")).firstMatch
    if hide.exists && hide.isHittable { hide.tap(); return }
    // Native SwiftUI ScrollView keyboard dismissal, in the actual panel
    // viewport above the keyboard; no responder or App-state injection.
    guard let viewport = containingScrollViewport(field, app: app) else {
        XCTFail("The real editable field has no observed ScrollView viewport above the keyboard"); return
    }
    let inset = min(28, viewport.height * 0.15)
    let highY = viewport.minY + inset, lowY = viewport.maxY - inset
    XCTAssertGreaterThan(lowY, highY + 20, "The real panel must have room to dismiss its keyboard")
    coordinate(CGPoint(x: viewport.midX, y: lowY), app: app).press(forDuration: 0.05,
        thenDragTo: coordinate(CGPoint(x: viewport.midX, y: highY), app: app))
    waitUntil("Native keyboard dismissed by real panel scroll", timeout: 5) { !app.keyboards.firstMatch.exists }
}
func choose(_ value: String, picker: XCUIElement, app: XCUIApplication) {
    picker.tap(); XCTAssertTrue(app.buttons[value].waitForExistence(timeout: 5)); app.buttons[value].tap()
    waitUntil("Actual picker selected " + value, timeout: 5) { (picker.label + " " + (picker.value as? String ?? "")).contains(value) }
}
func menuValue(_ picker: XCUIElement, choices: [String]) throws -> String {
    let text = picker.label + " " + (picker.value as? String ?? "")
    let values = choices.filter { text.contains($0) }; XCTAssertEqual(values.count, 1)
    return try XCTUnwrap(values.first)
}
func setToggle(_ name: String, value: String, app: XCUIApplication) {
    let row = app.switches[name]; reveal(row, towardBottom: true, app: app); setSwitch(row, to: value)
}
func setSwitch(_ row: XCUIElement, to value: String) {
    if row.value as? String != value {
        let inner = row.switches.firstMatch, control = inner.exists ? inner : row
        XCTAssertTrue(control.isHittable && control.isEnabled); control.tap()
    }
    waitUntil("Native switch actually changed", timeout: 5) { row.value as? String == value }
}
func sliderFraction(_ slider: XCUIElement) throws -> CGFloat {
    let text = try XCTUnwrap(slider.value as? String).replacingOccurrences(of: "%", with: "").trimmingCharacters(in: .whitespaces)
    let value = try XCTUnwrap(Double(text)); XCTAssertTrue((0...100).contains(value)); return CGFloat(value / 100)
}
func reveal(_ target: XCUIElement, towardBottom: Bool, chapterIndex: Int? = nil, app: XCUIApplication) {
    for _ in 0..<24 {
        if target.exists && target.isHittable { return }
        var down = towardBottom
        if let wanted = chapterIndex {
            // Directory scrolling survives closing its controls. Choose
            // direction from the real visible canonical rows on every
            // step, including the search return from chapter 2 to 1.
            let visible = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'chapter-'"))
                .allElementsBoundByIndex.filter(\.isHittable).compactMap { Int($0.identifier.dropFirst("chapter-".count)) }
            if let first = visible.min(), wanted < first { down = false }
            else if let last = visible.max(), wanted > last { down = true }
            else if target.exists { down = target.frame.midY > app.frame.midY }
        }
        let viewport: CGRect
        if let chapterIndex {
            guard let actual = directoryViewport(chapterIndex: chapterIndex, app: app) else {
                XCTFail("No actual visible directory ScrollView contains canonical rows: " + app.debugDescription); return
            }
            viewport = actual
        } else {
            guard let actual = containingScrollViewport(target, app: app) else {
                XCTFail("No actual ScrollView contains the requested control: " + target.debugDescription); return
            }
            viewport = actual
        }
        let inset = min(36, viewport.height * 0.15)
        let top = viewport.minY + inset, bottom = viewport.maxY - inset
        XCTAssertGreaterThan(bottom, top + 30)
        if chapterIndex == nil {
            guard let frame = observedTargetFrame(target) else {
                XCTFail("No public geometry locates the requested control: " + target.debugDescription); return
            }
            let distance: CGFloat
            if frame.height > bottom - top {
                // Long Core preview text may exceed one viewport. Bring
                // its real centre into view without inventing a smaller
                // text frame or treating clipped text as a hit target.
                if frame.midY < top { down = false; distance = (top + bottom) / 2 - frame.midY }
                else if frame.midY > bottom { down = true; distance = frame.midY - (top + bottom) / 2 }
                else {
                    XCTFail("The control's centre is already inside its actual ScrollView but is not hittable: " + target.debugDescription); return
                }
            } else if frame.minY < top {
                down = false; distance = top - frame.minY
            } else if frame.maxY > bottom {
                down = true; distance = frame.maxY - bottom
            } else {
                XCTFail("The control is already inside its safe ScrollView viewport but is not hittable: " + target.debugDescription); return
            }
            // The old full-span gesture oscillated a control between the
            // two clipped edges. Move only its observed missing distance;
            // the short end hold releases a stationary finger, avoiding
            // an inertial fling past the opposite edge.
            let travel = min(max(distance, 24), (bottom - top) * 0.6)
            let startY = down ? bottom : top
            let endY = down ? startY - travel : startY + travel
            let start = coordinate(CGPoint(x: viewport.midX, y: startY), app: app)
            let end = coordinate(CGPoint(x: viewport.midX, y: endY), app: app)
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.15)
            continue
        }
        let high = coordinate(CGPoint(x: viewport.midX, y: top), app: app)
        let low = coordinate(CGPoint(x: viewport.midX, y: bottom), app: app)
        if down { low.press(forDuration: 0.05, thenDragTo: high) }
        else { high.press(forDuration: 0.05, thenDragTo: low) }
    }
    XCTFail("Actual control did not become hittable: " + target.debugDescription)
}
func observedTargetFrame(_ target: XCUIElement) -> CGRect? {
    func usable(_ rect: CGRect) -> Bool {
        rect.minX.isFinite && rect.minY.isFinite && rect.width.isFinite && rect.height.isFinite
            && rect.width > 0 && rect.height > 0
    }
    let frame = target.frame
    if usable(frame) { return frame }
    // Empty axis.vertical fields may expose a zero outer AX frame while
    // their public descendant geometry still locates the real input row.
    // This determines scroll direction only; tapping still requires the
    // original editable control to become natively hittable.
    for child in target.descendants(matching: .any).allElementsBoundByIndex.prefix(16) {
        let frame = child.frame
        if usable(frame) { return frame }
    }
    return nil
}
func containingScrollViewport(_ target: XCUIElement, app: XCUIApplication) -> CGRect? {
    guard target.exists else { return nil }
    let identifier = target.identifier, label = target.label
    let placeholder = target.placeholderValue ?? ""
    var selected: CGRect?
    for scroll in app.scrollViews.allElementsBoundByIndex {
        var viewport = scroll.frame.intersection(app.frame)
        guard !viewport.isNull, viewport.width > 80, viewport.height > 80 else { continue }
        let children = scroll.descendants(matching: .any)
        let containsTarget: Bool
        if !identifier.isEmpty { containsTarget = children.matching(identifier: identifier).count > 0 }
        else if !placeholder.isEmpty { containsTarget = children.matching(NSPredicate(format: "placeholderValue == %@", placeholder)).count > 0 }
        else if !label.isEmpty { containsTarget = children.matching(NSPredicate(format: "label == %@", label)).count > 0 }
        else { containsTarget = false }
        guard containsTarget else { continue }
        if app.keyboards.firstMatch.exists {
            let keyboard = app.keyboards.firstMatch.frame
            if viewport.intersects(keyboard) { viewport.size.height = max(0, keyboard.minY - 8 - viewport.minY) }
        }
        // At the actual Full endpoint, the Quick module bar is hidden.
        // Its retained AX frames cannot clip the real Full ScrollView.
        let grabber = app.buttons["control-grabber"]
        let full = grabber.exists && grabber.label.hasPrefix("完整控制栏")
        if !full {
            let modules = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'control-module-'"))
                .allElementsBoundByIndex.filter(\.isHittable)
            for module in modules where viewport.intersects(module.frame) && module.frame.minY > viewport.minY {
                viewport.size.height = min(viewport.maxY, module.frame.minY) - viewport.minY
            }
        }
        guard viewport.height > 80 else { continue }
        if let previous = selected, viewport.height >= previous.height { continue }
        selected = viewport
    }
    return selected
}
func directoryViewport(chapterIndex: Int, app: XCUIApplication) -> CGRect? {
    let ancestors = app.scrollViews.containing(.button, identifier: "chapter-\(chapterIndex)").allElementsBoundByIndex
    let candidates = ancestors + app.scrollViews.allElementsBoundByIndex
    var selected: CGRect?
    for scroll in candidates {
        var viewport = scroll.frame.intersection(app.frame)
        guard !viewport.isNull, viewport.width > 80, viewport.height > 80 else { continue }
        let rows = scroll.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'chapter-'"))
            .allElementsBoundByIndex
        guard rows.contains(where: { $0.isHittable && viewport.intersects($0.frame) }) else { continue }
        // The native module bar overlays the lower directory viewport.
        // Both ends of the gesture must stay in the real scroll area.
        let modules = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'control-module-'"))
            .allElementsBoundByIndex.filter(\.isHittable)
        for module in modules where module.frame.minY > viewport.minY {
            viewport.size.height = min(viewport.maxY, module.frame.minY) - viewport.minY
        }
        guard viewport.height > 80 else { continue }
        if let previous = selected, viewport.height >= previous.height { continue }
        selected = viewport
    }
    return selected
}
func coordinate(_ point: CGPoint, app: XCUIApplication) -> XCUICoordinate {
    app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: point.x - app.frame.minX, dy: point.y - app.frame.minY))
}

struct Line {
    let candidate: VNRecognizedText
    let box: CGRect
    var text: String { candidate.string }
}
struct Screen {
    let image: CGImage
    let pixelCrop: CGRect
    let viewport: CGRect
    let lines: [Line]
    var text: String { lines.map(\.text).joined() }
    func point(in box: CGRect, xFraction: CGFloat) -> CGPoint {
        CGPoint(x: viewport.minX + (box.minX + box.width * xFraction) * viewport.width,
            y: viewport.minY + (1 - box.midY) * viewport.height)
    }
    func wordImage(_ word: String, in line: Line) throws -> CGImage {
        let range = try XCTUnwrap(line.text.range(of: word), "Native copied word must be found in actual preselection OCR")
        let observation = try XCTUnwrap(try line.candidate.boundingBox(for: range))
        let box = observation.boundingBox
        let rect = CGRect(x: pixelCrop.minX + box.minX * pixelCrop.width,
            y: pixelCrop.minY + (1 - box.maxY) * pixelCrop.height,
            width: box.width * pixelCrop.width, height: box.height * pixelCrop.height).integral
        return try XCTUnwrap(image.cropping(to: rect))
    }
    func paperMarginImage(near line: Line) throws -> CGImage {
        // This is the actual left paper margin beside the same OCR line,
        // outside all of its glyphs; no theme colour or App state is read.
        let left = pixelCrop.minX + 2
        let textLeft = pixelCrop.minX + line.box.minX * pixelCrop.width
        let width = min(6 * pixelCrop.width / viewport.width, textLeft - left - 2)
        guard width >= 4 else {
            XCTFail("The real prose line must expose a blank paper margin for its baseline")
            throw JourneyError.prerequisite
        }
        let rect = CGRect(x: left, y: pixelCrop.minY + (1 - line.box.maxY) * pixelCrop.height,
            width: width, height: line.box.height * pixelCrop.height).integral
        return try XCTUnwrap(image.cropping(to: rect))
    }
    func context(startingAt word: String, in line: Line, count: Int) throws -> String {
        let index = try XCTUnwrap(lines.firstIndex { $0.text == line.text })
        let text = lines.dropFirst(index).map(\.text).joined()
        let range = try XCTUnwrap(text.range(of: word))
        let raw = String(text[range.lowerBound...])
        let normal = String(String.UnicodeScalarView(raw.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }))
        XCTAssertGreaterThanOrEqual(normal.count, count)
        return String(normal.prefix(count))
    }
}
func screen(_ app: XCUIApplication, languages: [String] = ["zh-Hans", "en-US"]) throws -> Screen {
    XCTAssertTrue(body(app).exists)
    let image = try XCTUnwrap(app.screenshot().image.cgImage)
    let viewport = body(app).frame.intersection(app.frame).insetBy(dx: 6, dy: 6)
    XCTAssertGreaterThan(viewport.width, 100); XCTAssertGreaterThan(viewport.height, 100)
    let pixel = CGRect(x: (viewport.minX - app.frame.minX) * CGFloat(image.width) / app.frame.width,
        y: (viewport.minY - app.frame.minY) * CGFloat(image.height) / app.frame.height,
        width: viewport.width * CGFloat(image.width) / app.frame.width,
        height: viewport.height * CGFloat(image.height) / app.frame.height).integral
    let crop = try XCTUnwrap(image.cropping(to: pixel))
    let request = VNRecognizeTextRequest(); request.recognitionLevel = .accurate
    request.recognitionLanguages = languages; request.usesLanguageCorrection = false
    try VNImageRequestHandler(cgImage: crop).perform([request])
    let lines = (request.results ?? []).sorted {
        abs($0.boundingBox.midY - $1.boundingBox.midY) > 0.01 ? $0.boundingBox.midY > $1.boundingBox.midY : $0.boundingBox.minX < $1.boundingBox.minX
    }.compactMap { value -> Line? in value.topCandidates(1).first.map { Line(candidate: $0, box: value.boundingBox) } }
    return Screen(image: image, pixelCrop: pixel, viewport: viewport, lines: lines)
}
func anchor(_ app: XCUIApplication, name: String) throws -> String {
    let capture = try screen(app); XCTAssertGreaterThanOrEqual(capture.lines.count, 4)
    let value = String(normalized(capture.lines.dropFirst().prefix(2).map(\.text).joined()).prefix(24))
    XCTAssertGreaterThanOrEqual(value.count, 18)
    let text = XCTAttachment(string: capture.lines.map(\.text).joined(separator: "\n") + "\nANCHOR=" + value)
    text.name = name + "-actual-viewport-OCR"; text.lifetime = .keepAlways; add(text)
    let screenshot = XCTAttachment(image: UIImage(cgImage: capture.image))
    screenshot.name = name; screenshot.lifetime = .keepAlways; add(screenshot)
    return value
}
func assertVisible(_ quote: String, app: XCUIApplication, name: String) throws {
    waitUntil("Actual visible text: " + name, timeout: 25) {
        guard let text = try? self.screen(app).text else { return false }; return self.normalized(text).contains(quote)
    }
    XCTAssertTrue(normalized(try screen(app).text).contains(quote)); evidence(app, name)
}
func assertStable(_ quote: String, interval: TimeInterval, app: XCUIApplication, name: String) throws {
    let changed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
        guard let capture = try? self.screen(app) else { return true }
        return !self.normalized(capture.text).contains(quote)
    }, object: nil)
    changed.isInverted = true
    XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: interval), .completed,
        "The real page must remain unchanged for longer than the chosen three-second speed")
    try assertVisible(quote, app: app, name: name)
}
func normalized(_ value: String) -> String {
    String(String.UnicodeScalarView(value.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }))
}
func rgba(_ image: CGImage) throws -> [UInt8] {
    var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
    try pixels.withUnsafeMutableBytes { buffer in
        let context = try XCTUnwrap(CGContext(data: buffer.baseAddress, width: image.width, height: image.height,
            bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: CGFloat(image.width), height: CGFloat(image.height)))
    }
    return pixels
}
func backgroundColour(_ image: CGImage) throws -> [Int] {
    let pixels = try rgba(image)
    var bins: [Int: Int] = [:]
    for offset in stride(from: 0, to: pixels.count, by: 4) {
        let key = Int(pixels[offset] / 8) << 10 | Int(pixels[offset + 1] / 8) << 5 | Int(pixels[offset + 2] / 8)
        bins[key, default: 0] += 1
    }
    let key = try XCTUnwrap(bins.max { $0.value < $1.value }?.key)
    return [(key >> 10 & 31) * 8 + 4, (key >> 5 & 31) * 8 + 4, (key & 31) * 8 + 4]
}
func assertPaintedHighlight(_ image: CGImage, baseline: CGImage, against paper: [Int]) throws {
    func fraction(_ image: CGImage) throws -> Double {
        let pixels = try rgba(image), count = image.width * image.height
        var different = 0
        for offset in stride(from: 0, to: pixels.count, by: 4) {
            let colour = [Int(pixels[offset]), Int(pixels[offset + 1]), Int(pixels[offset + 2])]
            let distance = zip(colour, paper).reduce(0) { $0 + abs($1.0 - $1.1) }
            if distance >= 36 { different += 1 }
        }
        return Double(different) / Double(max(1, count))
    }
    // Subtract the same real word's original glyph/antialias coverage.
    // Grayscale highlights remain eligible; glyph ink alone cannot pass.
    XCTAssertGreaterThan(try fraction(image) - fraction(baseline), 0.12,
        "Saved Core highlight must actually paint the original word after cold reopen, independently of a note row or system selection")
}
func evidence(_ app: XCUIApplication, _ name: String) {
    let screenshot = XCTAttachment(screenshot: app.screenshot()); screenshot.name = name; screenshot.lifetime = .keepAlways; add(screenshot)
}
func waitUntil(_ fact: String, timeout: TimeInterval, _ condition: @escaping () -> Bool) {
    let expected = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
    XCTAssertEqual(XCTWaiter.wait(for: [expected], timeout: timeout), .completed, fact)
}
}
