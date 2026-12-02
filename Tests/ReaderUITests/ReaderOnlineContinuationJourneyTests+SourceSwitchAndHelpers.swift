import XCTest
import UIKit
import Vision
import Network

/// Prerequisite: the existing real package/search/admission native journey has
/// succeeded in this same App library. Process environment selects those exact
/// observed identities; it is never sent to the App or used to inject data.
extension ReaderOnlineContinuationJourneyTests {
    func testActualSelectableSourceSwitchConfirmsTheSelectedOutcomeAndRetainsOriginalIdentityOnFailure() throws {
        try verifySelectedSourceSwitch(checkMatchedPosition: false)
    }

    func testActualSelectedSourceSwitchPersistsTheMatchedChapterAndVisiblePosition() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("Use the dedicated online iPhone simulator")
        #endif
        guard ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] == "Reader-iPhone-Daily-External-20261123",
              UIDevice.current.userInterfaceIdiom == .phone else {
            XCTFail("The real online closeout needs its dedicated iPhone simulator")
            throw Prerequisite.invalid("source-switch simulator")
        }
        executionTimeAllowance = 540
        try verifySelectedSourceSwitch(checkMatchedPosition: true)
    }

    func verifySelectedSourceSwitch(checkMatchedPosition: Bool) throws {
        let original = try originalBook()
        let target = Book(source: try required("READER_ONLINE_SWITCH_TARGET_SOURCE_ID"),
                          id: try required("READER_ONLINE_SWITCH_TARGET_BOOK_ID"),
                          title: original.title)
        let expected = try required("READER_ONLINE_SWITCH_EXPECTATION")
        guard target.identity != original.identity, ["success", "failure"].contains(expected) else {
            XCTFail("Choose a real alternate candidate and explicitly select its observed success or failure branch")
            throw Prerequisite.invalid("source-switch prerequisites")
        }
        let app = XCUIApplication(); app.launch(); open(original, app: app)
        let originalChapter = try currentChapter(original, app: app)
        let originalTitle = checkMatchedPosition ? try switchChapterTitle(originalChapter, app: app) : nil
        hideControls(app)
        let progress = app.staticTexts["reading-progress"]
        let originalProgress = progress.label
        let originalAnchor = try anchor(app, name: "real-online-original-before-switch", completeVisibleBody: checkMatchedPosition)
        controls(app)
        app.buttons["reader-more"].tap(); app.buttons["切换书源"].tap()
        let owner = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "online-switch-owner:")).firstMatch
        XCTAssertTrue(owner.waitForExistence(timeout: 15))
        let candidateRows = app.buttons.matching(NSPredicate(format: "identifier == %@", "online-switch-candidate:" + target.identity))
        let candidate = candidateRows.firstMatch
        XCTAssertTrue(candidate.waitForExistence(timeout: 180),
                      "A real selectable candidate is required; no-candidate is an OPEN prerequisite, not a simulated rollback.\n" + app.debugDescription)
        if checkMatchedPosition {
            wait("The exact live candidate must be settled, enabled, and visibly selectable", timeout: 20) {
                owner.identifier.hasSuffix(":settled") && candidateRows.count == 1 && candidate.isEnabled && candidate.isHittable
            }
            keep(app, name: "real-online-exact-selectable-source-switch-target")
        }
        let evidence = XCTAttachment(string: "original=" + original.identity + "\ntarget=" + target.identity + "\nexpected=" + expected)
        evidence.name = "actual-source-switch-identity"; evidence.lifetime = .keepAlways; add(evidence)
        candidate.tap()
        if expected == "success" {
            wait("The original switch must finish and close its sheet", timeout: 300) { !owner.exists }
            XCTAssertTrue(app.textViews["reading-body"].waitForExistence(timeout: 20))
            let targetChapter = try currentChapter(target, app: app)
            let targetTitle = checkMatchedPosition ? try switchChapterTitle(targetChapter, app: app) : nil
            if let originalTitle, let targetTitle {
                XCTAssertEqual(normalize(targetTitle), normalize(originalTitle),
                               "The selected real source must open the same chapter title in its own catalog")
            }
            hideControls(app)
            let targetAnchor = try anchor(app, name: "real-online-target-body-after-direct-source-selection",
                                          completeVisibleBody: checkMatchedPosition)
            let targetProgress = checkMatchedPosition ? progress.label : nil
            if checkMatchedPosition {
                XCTAssertEqual(targetProgress, "0%", "Core opens the matched target chapter at its canonical start")
                let position = XCTAttachment(string: "originalChapter=\(originalChapter)\noriginalHeading=\(originalTitle ?? "")\noriginalProgress=\(originalProgress)\ntargetChapter=\(targetChapter)\ntargetHeading=\(targetTitle ?? "")\ntargetProgress=\(targetProgress ?? "")")
                position.name = "real-online-matched-chapter-and-native-position"
                position.lifetime = .keepAlways
                add(position)
            }
            leave(app)
            // A source switch changes the active source of the admitted shelf
            // book; it does not create a second shelf row for the alternate
            // source. Reopen the persisted continue card, then assert that the
            // selected target identity survived the cold launch.
            app.terminate()
            if checkMatchedPosition { XCTAssertEqual(app.state, .notRunning) }
            app.launch(); openContinue(app: app)
            let coldChapter = try currentChapter(target, app: app)
            if checkMatchedPosition {
                XCTAssertEqual(coldChapter, targetChapter)
                XCTAssertEqual(try switchChapterTitle(coldChapter, app: app), targetTitle)
            }
            hideControls(app)
            if checkMatchedPosition {
                try visible(targetAnchor, app: app, name: "real-online-target-body-position-after-cold-reopen")
                XCTAssertEqual(progress.label, targetProgress)
            } else {
                _ = try anchor(app, name: "real-online-selected-source-after-cold-reopen")
            }
            leave(app)
        } else {
            let outcome = element("online-switch-outcome", app: app)
            wait("The exact source-switch owner must report a definite failure, not pending", timeout: 300) {
                owner.exists && owner.identifier.hasSuffix(":settled") && outcome.exists && !outcome.label.isEmpty && candidate.isEnabled
            }
            keep(app, name: "actual-source-switch-definite-failure")
            app.buttons["online-switch-close"].tap()
            XCTAssertEqual(try currentChapter(original, app: app), originalChapter)
            hideControls(app)
            try visible(originalAnchor, app: app, name: "real-online-old-source-body-preserved-after-actual-switch-failure")
            XCTAssertEqual(progress.label, originalProgress)
            leave(app)
            app.terminate(); app.launch(); open(original, app: app)
            XCTAssertEqual(try currentChapter(original, app: app), originalChapter)
            hideControls(app)
            try visible(originalAnchor, app: app, name: "real-online-original-source-after-failed-switch-and-cold-reopen")
            if checkMatchedPosition { XCTAssertEqual(progress.label, originalProgress) }
            leave(app)
        }
    }

    func switchChapterTitle(_ index: UInt32, app: XCUIApplication) throws -> String {
        let heading = app.staticTexts.matching(identifier: "reading-chapter:\(index)")
        XCTAssertEqual(heading.count, 1)
        let label = heading.element.label
        let separator = try XCTUnwrap(label.range(of: " · ", options: .backwards),
                                     "Read the title before the source label in the actual chapter header")
        let title = String(label[..<separator.lowerBound])
        XCTAssertFalse(normalize(title).isEmpty)
        return title
    }

    /// Real discovery reads only. The same observed candidate identities,
    /// labels/timings and intra-row geometry must survive ordinary sheet closes.
    /// The Runner selects an already admitted real book; no candidate is tapped.
    func testExistingOnlineSourceSwitchSheetReopenPreservesActualScrolledCandidatesWithoutSwitching() throws {
        let book = try originalBook()
        let app = XCUIApplication(); app.launch(); open(book, app: app)
        let originalChapter = try currentChapter(book, app: app)
        hideControls(app)
        let originalProgress = app.staticTexts["reading-progress"].label
        let originalAnchor = try anchor(app, name: "real-switch-viewport-original-body")
        openReadOnlySwitchSheet(app)
        let initial = try stableSwitchSnapshot(app, timeout: 180, name: "initial-real-settled-candidates")
        try keepSwitchGeometry(initial, app: app, name: "initial-real-settled-candidates")

        var scrolled: SwitchSnapshot?
        for attempt in 0..<6 {
            let current = try stableSwitchSnapshot(app, timeout: settledGeometryTimeout, name: "before-owned-drag-\(attempt)")
            let distance = min(CGFloat(120), max(CGFloat(50), current.rows[0].frame.height * 0.45))
            let from = switchCoordinate(CGPoint(x: current.frame.midX, y: current.frame.minY + current.frame.height * 0.72), app: app)
            let to = switchCoordinate(CGPoint(x: current.frame.midX, y: current.frame.minY + current.frame.height * 0.72 - distance), app: app)
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.2)
            let now = try stableSwitchSnapshot(app, timeout: settledGeometryTimeout, name: "after-owned-drag-\(attempt)")
            try keepSwitchGeometry(now, app: app, name: "after-owned-drag-\(attempt)")
            let hasMoved = initial.rows.contains { old in
                guard let current = now.rows.first(where: { $0.id == old.id }) else { return true }
                return abs(current.frame.minY - old.frame.minY) >= min(CGFloat(40), old.frame.height / 3)
            }
            let hasIntraRowOffset = now.rows.contains { row in
                row.frame.minY <= now.frame.minY - 12 && row.frame.maxY >= now.frame.minY + 28
            }
            if hasMoved && hasIntraRowOffset { scrolled = now; break }
        }
        guard let baseline = scrolled else {
            XCTFail("Actual candidates must provide genuine scrolling with a clipped row's interior at the viewport edge; do not manufacture candidates or replace this prerequisite with a top-aligned row")
            throw Prerequisite.invalid("actual intra-row scroll unavailable")
        }
        try keepSwitchGeometry(baseline, app: app, name: "exact-intra-row-baseline")
        closeReadOnlySwitchSheet(app)
        XCTAssertEqual(try currentChapter(book, app: app), originalChapter)
        hideControls(app)
        try visible(originalAnchor, app: app, name: "real-body-preserved-after-first-sheet-close")
        XCTAssertEqual(app.staticTexts["reading-progress"].label, originalProgress)

        openReadOnlySwitchSheet(app)
        try assertSwitchRestored(baseline, query: baseline.query, app: app, name: "same-query-first-reopen")
        closeReadOnlySwitchSheet(app)
        XCTAssertEqual(try currentChapter(book, app: app), originalChapter)
        hideControls(app)
        try visible(originalAnchor, app: app, name: "real-switch-viewport-final-original-body")
        XCTAssertEqual(app.staticTexts["reading-progress"].label, originalProgress)
        leave(app)
    }

    struct SwitchRow {
        let id: String
        let label: String
        let timing: String
        let frame: CGRect
    }
    struct SwitchSnapshot {
        let query: String
        let frame: CGRect
        let rows: [SwitchRow]
        let observedUptime: TimeInterval
    }
    func openReadOnlySwitchSheet(_ app: XCUIApplication) {
        controls(app); app.buttons["reader-more"].tap()
        let route = app.buttons["切换书源"]
        XCTAssertTrue(route.waitForExistence(timeout: 5)); XCTAssertTrue(route.isHittable); route.tap()
        XCTAssertTrue(app.buttons["online-switch-close"].waitForExistence(timeout: 15))
    }
    func closeReadOnlySwitchSheet(_ app: XCUIApplication) {
        let close = app.buttons["online-switch-close"]
        XCTAssertTrue(close.isHittable); close.tap()
        wait("The real switch sheet and its keyboard must finish dismissing", timeout: 10) {
            !close.exists && !app.keyboards.firstMatch.exists
        }
    }
    func switchQueryValue(_ app: XCUIApplication) -> String? {
        let fields = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "书名或作者"))
            .allElementsBoundByIndex.filter(\.isHittable)
        guard fields.count == 1, let value = fields[0].value as? String else { return nil }
        return value == "书名或作者" ? "" : value
    }
    func observedSwitchSnapshot(_ app: XCUIApplication) -> SwitchSnapshot? {
        guard !app.keyboards.firstMatch.exists, app.buttons["online-switch-close"].isHittable,
              let query = switchQueryValue(app) else { return nil }
        let owner = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "online-switch-owner:settled"))
        let settled = app.buttons.matching(NSPredicate(format: "label == %@", "重新搜索"))
        guard owner.count == 1, owner.element.exists, settled.count == 1, settled.element.isHittable,
              !app.buttons.matching(NSPredicate(format: "label == %@", "停止")).firstMatch.exists,
              !app.staticTexts["正在查找其他来源"].exists else { return nil }
        let prefix = "online-switch-candidate:"
        let frames = app.scrollViews.allElementsBoundByIndex.compactMap { scroll -> CGRect? in
            let frame = scroll.frame.intersection(app.frame)
            guard !frame.isNull, frame.width > 100, frame.height > 100,
                  scroll.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
                    .allElementsBoundByIndex.contains(where: { $0.isHittable && frame.intersects($0.frame) }) else { return nil }
            return frame
        }
        guard let viewport = frames.min(by: { $0.height < $1.height }) else { return nil }
        let visible = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
            .allElementsBoundByIndex.filter { row in
                let frame = row.frame, intersection = frame.intersection(viewport)
                return row.isHittable && !intersection.isNull && intersection.height >= 12 && frame.width > 0 && frame.height > 0
            }
        // Do not silently drop a visible stale/untimed/disabled candidate from
        // the exact geometry group merely because other rows would qualify.
        var rows: [SwitchRow] = []
        for row in visible {
            guard row.isEnabled, let timingRange = row.label.range(of: #"[0-9]+ ms"#, options: .regularExpression),
                  !row.label.contains("上次候选") else { return nil }
            let identity = String(row.identifier.dropFirst(prefix.count))
            guard let split = identity.firstIndex(of: "|"), split != identity.startIndex,
                  identity.index(after: split) != identity.endIndex else { return nil }
            rows.append(SwitchRow(id: row.identifier, label: row.label,
                timing: String(row.label[timingRange]), frame: row.frame))
        }
        rows.sort { $0.frame.minY == $1.frame.minY ? $0.frame.minX < $1.frame.minX : $0.frame.minY < $1.frame.minY }
        guard rows.count >= 2, Set(rows.map(\.id)).count == rows.count else { return nil }
        return SwitchSnapshot(query: query, frame: viewport, rows: rows, observedUptime: ProcessInfo.processInfo.systemUptime)
    }

    func sameSwitchGeometry(_ a: SwitchSnapshot, _ b: SwitchSnapshot, tolerance: CGFloat, compareQuery: Bool) -> Bool {
        func equal(_ x: CGRect, _ y: CGRect) -> Bool {
            [abs(x.minX-y.minX), abs(x.minY-y.minY), abs(x.width-y.width), abs(x.height-y.height)].allSatisfy { $0 <= tolerance }
        }
        guard (!compareQuery || a.query == b.query), equal(a.frame, b.frame),
              a.rows.map(\.id) == b.rows.map(\.id) else { return false }
        return zip(a.rows,b.rows).allSatisfy { x,y in
            x.label == y.label && x.timing == y.timing &&
            equal(x.frame.offsetBy(dx: -a.frame.minX, dy: -a.frame.minY), y.frame.offsetBy(dx: -b.frame.minX, dy: -b.frame.minY))
        }
    }
    func stableSwitchSnapshot(_ app: XCUIApplication, timeout: TimeInterval, name: String) throws -> SwitchSnapshot {
        var reference: SwitchSnapshot?, since: TimeInterval?, captured: SwitchSnapshot?
        let condition = XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
            guard let now = self.observedSwitchSnapshot(app) else { reference=nil; since=nil; return false }
            let time = ProcessInfo.processInfo.systemUptime
            if let old = reference, self.sameSwitchGeometry(old, now, tolerance: 0.25, compareQuery: true) {
                if let began = since, time-began >= 0.5 { captured=now; return true }
            } else { reference=now; since=time }
            return false
        }, object: nil)
        let outcome = XCTWaiter.wait(for: [condition], timeout: timeout)
        if outcome == .completed, let result = captured {
            try keepSwitchGeometry(result, app: app, name: name+"-actual")
            return result
        }
        if let actual = observedSwitchSnapshot(app) { try keepSwitchGeometry(actual, app: app, name: name+"-actual") }
        keep(app, name: name+"-prerequisite-failure")
        let evidence = XCTAttachment(string: app.debugDescription); evidence.name=name+"-actual-AX"; evidence.lifetime = .keepAlways; add(evidence)
        XCTFail("Require settled real search, >=2 actual candidates with real timings, no keyboard and stable public geometry: "+name)
        throw Prerequisite.invalid("real switch viewport prerequisite")
    }
    func assertSwitchRestored(_ original: SwitchSnapshot, query: String, app: XCUIApplication, name: String) throws {
        let actual = try stableSwitchSnapshot(app, timeout: settledGeometryTimeout, name: name)
        try keepSwitchGeometry(original, app: app, name: name+"-original-reference", includeScreenshot: false)
        try keepSwitchGeometry(actual, app: app, name: name+"-reopened-actual")
        XCTAssertEqual(actual.query, query, "Preserve the exact visible query intent without starting a new search")
        guard actual.query == query, sameSwitchGeometry(original, actual, tolerance: 2, compareQuery: false) else {
            XCTFail("The same complete candidate IDs/order/labels/timings and each viewport-relative x/y/width/height must survive the real sheet reopen within the original2pt; do not snap to a row or scroll to repair the observation")
            throw Prerequisite.invalid("actual sheet viewport changed")
        }
    }
    func keepSwitchGeometry(_ snapshot: SwitchSnapshot, app: XCUIApplication, name: String, includeScreenshot: Bool = true) throws {
        func rect(_ value: CGRect) -> [String: Double] {
            ["x":Double(value.minX),"y":Double(value.minY),"width":Double(value.width),"height":Double(value.height)]
        }
        let value: [String: Any] = ["query":snapshot.query,"viewport":rect(snapshot.frame),
            "rows":snapshot.rows.map { row -> [String: Any] in
                ["identifier":row.id,"label":row.label,"timing":row.timing,"frame":rect(row.frame),
                 "viewportRelative":rect(row.frame.offsetBy(dx:-snapshot.frame.minX,dy:-snapshot.frame.minY))]
            },"keyboardVisibleAtAttachment":app.keyboards.firstMatch.exists,"observedUptime":snapshot.observedUptime,
            "attachmentAtUptime":ProcessInfo.processInfo.systemUptime]
        let attachment = XCTAttachment(data:try JSONSerialization.data(withJSONObject:value,options:[.sortedKeys]),uniformTypeIdentifier:"public.json")
        attachment.name=name+"-actual-source-book-geometry"; attachment.lifetime = .keepAlways; add(attachment)
        if includeScreenshot { keep(app,name:name) }
    }
    func switchCoordinate(_ point: CGPoint, app: XCUIApplication) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx:point.x-app.frame.minX,dy:point.y-app.frame.minY))
    }

    func required(_ key: String) throws -> String {
        guard let value = ProcessInfo.processInfo.environment[key], !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            XCTFail("Required actual-journey provenance is absent from the UITest process: " + key)
            throw Prerequisite.missing(key)
        }
        return value
    }
    func originalBook() throws -> Book {
        Book(source: try required("READER_ONLINE_SOURCE_ID"), id: try required("READER_ONLINE_BOOK_ID"),
             title: try required("READER_ONLINE_BOOK_TITLE"))
    }
    func element(_ id: String, app: XCUIApplication) -> XCUIElement {
        // Real source/book URLs can exceed XCTest's string-query limit.
        // A predicate retains exact original identity without truncation.
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@", id)).firstMatch
    }
    func open(_ book: Book, app: XCUIApplication) {
        XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 25))
        if app.textFields["shelf-filter"].exists { app.buttons["bookshelf-filter-close"].tap() }
        // SwiftUI can expose the exact shelf button under a nested accessibility
        // container after a cold launch. Direct identifier lookup traverses that
        // container reliably and keeps the original source identity exact.
        let row = app.buttons[book.shelfID]
        XCTAssertTrue(row.waitForExistence(timeout: 20), "Reuse the original real admitted shelf book.\n" + app.debugDescription)
        XCTAssertTrue(row.isHittable); row.tap()
        XCTAssertTrue(app.textViews["reading-body"].waitForExistence(timeout: 180))
        controls(app)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "identifier == %@", "reading-book:" + book.identity)).firstMatch.exists, "The opened reader must retain the exact real source and book identity")
    }
    func openContinue(app: XCUIApplication) {
        XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 25))
        let card = app.buttons["shelf-continue-card"]
        XCTAssertTrue(card.waitForExistence(timeout: 20), "The admitted shelf book must retain its continue card after a cold launch")
        XCTAssertTrue(card.isHittable); card.tap()
        XCTAssertTrue(app.textViews["reading-body"].waitForExistence(timeout: 180))
        controls(app)
    }
    func controls(_ app: XCUIApplication) {
        if !app.buttons["reader-more"].isHittable {
            app.textViews["reading-body"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        }
        wait("Normal native reading controls must appear", timeout: 10) { app.buttons["reader-more"].isHittable }
    }
    func hideControls(_ app: XCUIApplication) {
        let hide = app.buttons["收起阅读控制"]
        if hide.isHittable { hide.tap() }
        wait("Normal reading controls must hide", timeout: 10) { !hide.isHittable }
    }
    func currentChapter(_ book: Book, app: XCUIApplication) throws -> UInt32 {
        controls(app)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "identifier == %@", "reading-book:" + book.identity)).firstMatch.exists)
        let prefix = "reading-chapter:"
        let chapter = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).firstMatch
        XCTAssertTrue(chapter.waitForExistence(timeout: 10))
        return try XCTUnwrap(UInt32(chapter.identifier.dropFirst(prefix.count)), "Read the real canonical chapter identity without changing its spoken label")
    }
    func downloads(_ app: XCUIApplication) {
        controls(app); app.buttons["reader-more"].tap()
        XCTAssertTrue(app.buttons["下载管理"].waitForExistence(timeout: 5)); app.buttons["下载管理"].tap()
        XCTAssertTrue(app.buttons["online-update-catalog"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["online-download-selected"].waitForExistence(timeout: 30))
    }
    func filteredDirectoryTarget(_ index: UInt32, title: String, app: XCUIApplication) throws -> XCUIElement {
        let query = app.textFields["directory-query"]
        let rows = app.buttons.matching(NSPredicate(format: "identifier == %@", "chapter-\(index)"))
        guard query.exists, query.value as? String == title,
              rows.firstMatch.waitForExistence(timeout: 10), rows.count == 1 else {
            keep(app, name: "filtered-directory-target-identity-failure")
            XCTFail("The actual filtered directory must retain its exact query and one observed chapter index")
            throw Prerequisite.invalid("filtered chapter identity changed")
        }
        let row = rows.firstMatch
        let owners = app.scrollViews.allElementsBoundByIndex.filter { $0.buttons["chapter-\(index)"].exists }
        guard owners.count == 1, row.isEnabled, row.isHittable,
              owners[0].frame.intersection(app.frame).contains(row.frame) else {
            keep(app, name: "filtered-directory-target-geometry-failure")
            XCTFail("Require the filtered target fully visible in its actual owner; do not assume keyboard dismissal")
            throw Prerequisite.invalid("filtered chapter geometry unavailable")
        }
        return row
    }

    func choose(_ index: UInt32, app: XCUIApplication, requireSelection: Bool = true,
                        filteringTitle: String? = nil, prepareFilteredTargetOnly: Bool = false) throws {
        var trace: [String] = []
        func fail(_ reason: String) throws -> Never {
            keep(app, name: "directory-chapter-\(index)-navigation-failure")
            let evidence = XCTAttachment(string: reason + "\n" + trace.joined(separator: "\n") + "\n" + app.debugDescription)
            evidence.name = "directory-chapter-\(index)-navigation-failure-AX"
            evidence.lifetime = .keepAlways; add(evidence)
            XCTFail(reason)
            throw Prerequisite.invalid("exact directory chapter unavailable")
        }
        func finite(_ frame: CGRect) -> Bool {
            !frame.isNull && !frame.isInfinite && frame.width > 0 && frame.height > 0 &&
                [frame.minX, frame.minY, frame.maxX, frame.maxY].allSatisfy(\.isFinite)
        }
        controls(app)
        let prefix = "reading-chapter:"
        let readings = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).allElementsBoundByAccessibilityElement
        guard readings.count == 1, let current = UInt32(readings[0].identifier.dropFirst(prefix.count)) else {
            try fail("Require the unique actual current chapter before choosing a directory target")
        }
        app.buttons["control-module-directory"].tap()
        let grabber = app.buttons["control-grabber"]
        if !grabber.label.hasPrefix("完整控制栏") { grabber.tap() }
        wait("The existing full directory controls must open", timeout: 10) { grabber.label.hasPrefix("完整控制栏") }
        let directory = app.buttons.matching(NSPredicate(format: "label == '目录' AND identifier != 'control-module-directory'")).firstMatch
        XCTAssertTrue(directory.waitForExistence(timeout: 5)); directory.tap()
        if let filteringTitle {
            let query = app.textFields["directory-query"]
            let locate = app.buttons["locate-current-chapter"]
            guard !filteringTitle.isEmpty, query.waitForExistence(timeout: 5), query.isHittable,
                  locate.isHittable else {
                try fail("Require the actual directory query and its existing clear/locate action")
            }
            // SwiftUI can expose an empty field without an AX value. Use the
            // existing action that explicitly clears this temporary query;
            // never infer empty input from an absent accessibility attribute.
            locate.tap()
            query.tap(); query.typeText(filteringTitle)
            wait("The real title filter must retain its exact input", timeout: 10) {
                query.value as? String == filteringTitle
            }
            let row = try filteredDirectoryTarget(index, title: filteringTitle, app: app)
            if prepareFilteredTargetOnly { return }
            row.tap()
            if requireSelection {
                wait("The exact filtered chapter must become selected", timeout: 30) { row.isSelected }
            }
            return
        }
        let order = app.buttons.matching(NSPredicate(format: "label IN %@", ["正序", "倒序"] as NSArray)).allElementsBoundByAccessibilityElement
        let currentRowID = "chapter-\(current)"
        let owners = app.scrollViews.allElementsBoundByIndex.enumerated().filter {
            let selected = $0.element.buttons[currentRowID]
            return selected.exists && selected.isSelected
        }
        guard order.count == 1, owners.count == 1 else {
            try fail("Require the actual directory order and its unique scroll owner containing the selected current chapter")
        }
        // The action offers the other order: 正序 means the current list is descending.
        let descending = order[0].label == "正序"
        // Bind the observed owner by its unfiltered index. A query containing
        // chapter-current stops resolving when LazyVStack unloads that row.
        let scroll = app.scrollViews.element(boundBy: owners[0].offset)
        let ownerFrame = scroll.frame, row = scroll.buttons["chapter-\(index)"]
        guard finite(ownerFrame) else { try fail("Require finite actual directory owner geometry") }
        let deadline = ProcessInfo.processInfo.systemUptime + 30
        var swipes = 0
        var revealed = false
        while ProcessInfo.processInfo.systemUptime < deadline {
            guard directory.isSelected, app.textFields["directory-query"].isHittable,
                  order[0].label == (descending ? "正序" : "倒序"),
                  scroll.exists, scroll.isHittable, let snapshot = try? scroll.snapshot() else {
                try fail("The original full directory and its observed scroll owner must remain available")
            }
            let frame = snapshot.frame, viewport = frame.intersection(app.frame)
            guard finite(frame), finite(viewport),
                  [abs(frame.minX-ownerFrame.minX), abs(frame.minY-ownerFrame.minY),
                   abs(frame.width-ownerFrame.width), abs(frame.height-ownerFrame.height)].allSatisfy({ $0 <= 2 }) else {
                try fail("Stop when the observed directory scroll owner geometry changes")
            }
            // One frozen AX tree supplies both identity and geometry for this
            // step; lazy rows outside the viewport do not determine direction.
            var pending: [XCUIElementSnapshot] = [snapshot]
            var rows: [(index: UInt32, frame: CGRect)] = []
            while let node = pending.popLast() {
                pending.append(contentsOf: node.children.reversed())
                if node.elementType == .button, node.identifier.hasPrefix("chapter-"),
                   let value = UInt32(node.identifier.dropFirst("chapter-".count)), finite(node.frame) {
                    rows.append((value, node.frame))
                }
            }
            let visible = rows.filter { $0.frame.intersects(viewport) }.sorted { $0.frame.minY < $1.frame.minY }
            trace.append("step \(swipes): " + visible.map { "\($0.index)@\($0.frame.minY)...\($0.frame.maxY)" }.joined(separator: ", "))
            guard let first = visible.first, let last = visible.last,
                  Set(visible.map(\.index)).count == visible.count,
                  zip(visible, visible.dropFirst()).allSatisfy({ descending ? $0.0.index > $0.1.index : $0.0.index < $0.1.index }) else {
                try fail("Require actual visible chapter rows in the observed directory order")
            }
            let towardTop: Bool
            var distance: CGFloat
            if let actual = rows.first(where: { $0.index == index }) {
                if viewport.contains(actual.frame) {
                    guard row.isHittable else { try fail("The exact visible chapter is occluded; do not guess another scrolling direction") }
                    revealed = true
                    break
                } else if actual.frame.minY < viewport.minY {
                    towardTop = true; distance = viewport.minY - actual.frame.minY + actual.frame.height * 0.25
                } else if actual.frame.maxY > viewport.maxY {
                    towardTop = false; distance = actual.frame.maxY - viewport.maxY + actual.frame.height * 0.25
                } else { try fail("The exact chapter geometry supplies no vertical scrolling direction") }
            } else if descending ? index > first.index : index < first.index {
                towardTop = true; distance = first.frame.height * 1.25
            } else if descending ? index < last.index : index > last.index {
                towardTop = false; distance = last.frame.height * 1.25
            } else { try fail("The target is absent inside the actual visible chapter range; do not guess a gesture") }
            guard swipes < 32, ProcessInfo.processInfo.systemUptime < deadline else { break }
            // A slow, held drag moves at most two observed rows / 40% of this
            // viewport. Re-observe after each step so overshoot can reverse.
            distance = min(distance, min(viewport.height * 0.4, max(first.frame.height, last.frame.height) * 2))
            let startY = towardTop ? viewport.minY + viewport.height * 0.25 : viewport.maxY - viewport.height * 0.25
            let origin = scroll.coordinate(withNormalizedOffset: .zero)
            let start = origin.withOffset(CGVector(dx: viewport.midX-frame.minX, dy: startY-frame.minY))
            let end = origin.withOffset(CGVector(dx: viewport.midX-frame.minX, dy: startY-frame.minY + (towardTop ? distance : -distance)))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
            swipes += 1
        }
        guard revealed, ProcessInfo.processInfo.systemUptime < deadline else {
            try fail("The exact directory chapter was not fully visible within 30 seconds / 32 steps; stop without tapping or searching again")
        }
        row.tap()
        if !requireSelection { return }
        let selected = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in row.isSelected }, object: nil)
        guard XCTWaiter.wait(for: [selected], timeout: 30) == .completed, row.isSelected else {
            try fail("The exact actual Core directory target must become selected after its native tap")
        }
    }
    func reveal(_ target: XCUIElement, in scroll: XCUIElement, app: XCUIApplication, towardTop: Bool = false) throws {
        let deadline = ProcessInfo.processInfo.systemUptime + 30
        var swipes = 0
        while ProcessInfo.processInfo.systemUptime < deadline {
            guard scroll.exists else { break }
            if target.exists {
                let frame = target.frame, viewport = scroll.frame.intersection(app.frame)
                if !frame.isNull, !frame.isInfinite, frame.width > 0, frame.height > 0,
                   [frame.minX, frame.minY, frame.maxX, frame.maxY].allSatisfy(\.isFinite),
                   viewport.contains(frame), target.isHittable { return }
            }
            guard swipes < 32, ProcessInfo.processInfo.systemUptime < deadline else { break }
            if towardTop { scroll.swipeDown() } else { scroll.swipeUp() }
            swipes += 1
        }
        XCTFail("The exact target was not fully visible in its owned scroll surface within 30 seconds / 32 swipes; stop without tapping or searching again")
        throw Prerequisite.invalid("owned scroll target unavailable within bounds")
    }
    func leave(_ app: XCUIApplication) {
        controls(app); app.buttons["leave-reader"].tap()
        XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 30))
    }
    func wait(_ fact: String, timeout: TimeInterval, _ condition: @escaping () -> Bool) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: timeout), .completed, fact)
    }
    func anchor(_ app: XCUIApplication, name: String, completeVisibleBody: Bool = false) throws -> String {
        var lines: [String] = []
        wait("The actual reading viewport must contain visible body text", timeout: 30) {
            guard let actual = try? self.ocr(app), actual.count >= 4 else { return false }
            lines = actual; return true
        }
        // This original chapter begins with short paragraphs. Keep the same
        // 18–24-character requirement, taking consecutive visible body lines.
        let body = completeVisibleBody ? lines.dropFirst().joined() : lines.dropFirst().prefix(2).joined()
        let value = String(normalize(body).prefix(24))
        XCTAssertGreaterThanOrEqual(value.count, 18)
        keep(app, name: name)
        let evidence = XCTAttachment(string: value)
        evidence.name = name + "-visible-OCR"; evidence.lifetime = .keepAlways; add(evidence)
        return value
    }
    func visible(_ anchor: String, app: XCUIApplication, name: String) throws {
        wait("The original visible real-body anchor must remain: " + name, timeout: 30) {
            guard let text = try? self.ocr(app) else { return false }
            return self.normalize(text.joined()).contains(anchor)
        }
        keep(app, name: name)
    }
    func normalize(_ value: String) -> String {
        String(String.UnicodeScalarView(value.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }))
    }
    func ocr(_ app: XCUIApplication) throws -> [String] {
        let source = try XCTUnwrap(app.screenshot().image.cgImage)
        let window = app.frame
        let frame = app.textViews["reading-body"].frame.intersection(window).insetBy(dx: 6, dy: 6)
        let rect = CGRect(x: (frame.minX - window.minX) * CGFloat(source.width) / window.width,
            y: (frame.minY - window.minY) * CGFloat(source.height) / window.height,
            width: frame.width * CGFloat(source.width) / window.width,
            height: frame.height * CGFloat(source.height) / window.height).integral
        let image = try XCTUnwrap(source.cropping(to: rect))
        let request = VNRecognizeTextRequest(); request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "en-US"]; request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? []).sorted {
            abs($0.boundingBox.midY - $1.boundingBox.midY) > 0.01
                ? $0.boundingBox.midY > $1.boundingBox.midY : $0.boundingBox.minX < $1.boundingBox.minX
        }.compactMap { $0.topCandidates(1).first?.string }
    }
    func keep(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
}
