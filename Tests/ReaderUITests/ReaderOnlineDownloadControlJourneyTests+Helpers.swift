import XCTest
import UIKit
import Vision
import CryptoKit
import CoreFoundation

/// Select only after a read-only snapshot of the actual admitted library.
/// Original-library selectors keep environment in the runner. The isolated
/// native cleanup selector forwards only its fixed DEBUG mode and fresh UUID;
/// no URL, body, queue, delay, clock or original file is injected or replaced.
extension ReaderOnlineDownloadControlJourneyTests {
    func attemptWholeControl(_ action: String, terminal: String, index: UInt32,
                                     book: Book, app: XCUIApplication) throws -> Observation? {
        revealChapter(index, book: book, app: app)
        let value = state(index, book: book, app: app), button = control(action, index: index, book: book, app: app)
        let live = ["排队中", "下载中"], stopped = ["已完成", "失败", "已暂停", "已取消"]
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            value.exists && (stopped.contains(value.label)
                || live.contains(value.label) && button.exists && button.isEnabled && button.isHittable)
        }, object: nil)
        let readyResult = XCTWaiter.wait(for: [ready], timeout: 30)
        let before = try observe(index, book: book, app: app)
        guard readyResult == .completed, live.contains(before.state), button.exists,
              button.isEnabled, button.isHittable, live.contains(value.label) else {
            facts(["action": action, "chapterIndex": String(index), "observedState": before.state,
                   "attempts": String(before.attempts), "issued": "false", "confirmed": "false",
                   "reason": "No actual live enabled control opportunity; retain whole completion evidence and fail the control prerequisite"],
                  name: "actual-whole-" + action + "-prerequisite-not-met")
            keep(app, name: "actual-whole-" + action + "-not-issued")
            return nil
        }
        button.tap()
        let resume = control("resume", index: index, book: book, app: app)
        let acknowledged = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            value.exists && (value.label == terminal && resume.exists && resume.isEnabled
                || stopped.contains(value.label) && value.label != terminal)
        }, object: nil)
        let result = XCTWaiter.wait(for: [acknowledged], timeout: 90)
        let after = try observe(index, book: book, app: app)
        let confirmed = result == .completed && after.state == terminal && resume.exists && resume.isEnabled
        facts(["action": action, "chapterIndex": String(index), "beforeState": before.state,
               "beforeAttempts": String(before.attempts), "afterState": after.state,
               "afterAttempts": String(after.attempts), "issued": "true", "confirmed": String(confirmed)],
              name: "actual-whole-" + action + "-original-task")
        keep(app, name: "actual-whole-" + action + "-original-task")
        if confirmed && action == "pause" {
            XCTAssertTrue((0...1).contains(Int64(before.attempts) - Int64(after.attempts)),
                          "Core may return exactly the active attempt charge on real pause")
        }
        return confirmed ? after : nil
    }

    func required(_ key: String) throws -> String {
        guard let value = ProcessInfo.processInfo.environment[key], !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            XCTFail("Missing actual-library UITest runner prerequisite: " + key)
            throw Prerequisite.invalid(key)
        }
        return value
    }
    func unsigned(_ key: String) throws -> UInt32 {
        let text = try required(key)
        guard let value = UInt32(text) else { XCTFail("Invalid canonical index/count: " + key); throw Prerequisite.invalid(key) }
        return value
    }
    func existingCompletedIndexes() throws -> Set<UInt32> {
        // Omit only when Root's current read-only source/book snapshot found
        // no completed tasks. Include every actual original completed index.
        guard let raw = ProcessInfo.processInfo.environment["READER_ONLINE_CONTROL_EXISTING_COMPLETED_INDEXES"],
              !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }
        let pieces = raw.split(separator: ",", omittingEmptySubsequences: false)
        let indexes = pieces.compactMap { UInt32($0.trimmingCharacters(in: .whitespaces)) }
        guard indexes.count == pieces.count, Set(indexes).count == indexes.count else {
            XCTFail("Existing completed prerequisites must be exact, unique canonical indexes")
            throw Prerequisite.invalid("READER_ONLINE_CONTROL_EXISTING_COMPLETED_INDEXES")
        }
        return Set(indexes)
    }
    func exact(_ id: String, type: XCUIElement.ElementType = .any, app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: type).matching(NSPredicate(format: "identifier == %@", id)).firstMatch
    }
    func state(_ index: UInt32, book: Book, app: XCUIApplication) -> XCUIElement {
        exact("online-download-state:" + book.identity + ":" + String(index), type: .staticText, app: app)
    }
    func control(_ action: String, index: UInt32, book: Book, app: XCUIApplication) -> XCUIElement {
        exact("online-download-" + action + ":" + book.identity + ":" + String(index), type: .button, app: app)
    }
    func observe(_ index: UInt32, book: Book, app: XCUIApplication) throws -> Observation {
        revealChapter(index, book: book, app: app)
        return try readObservation(index, book: book, app: app)
    }
    func readObservation(_ index: UInt32, book: Book, app: XCUIApplication) throws -> Observation {
        let state = state(index, book: book, app: app)
        XCTAssertTrue(state.exists)
        let prefix = "online-download-attempt:" + book.identity + ":" + String(index) + ":"
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
        XCTAssertEqual(row.count, 1, "Read only this exact source/book/chapter's public task projection")
        let value = row.firstMatch.identifier
        guard let attempts = UInt32(value.dropFirst(prefix.count)) else {
            XCTFail("The actual chapter row must expose its Core attempt counter without changing spoken text")
            throw Prerequisite.invalid("actual task attempt")
        }
        return Observation(state: state.label, attempts: attempts)
    }
    func waitState(_ expected: String, index: UInt32, book: Book, app: XCUIApplication) {
        revealChapter(index, book: book, app: app)
        let value = state(index, book: book, app: app)
        wait("The exact new chapter must actually become " + expected, timeout: 300) { value.exists && value.label == expected }
    }
    func dispatch(_ range: Range<UInt32>, app: XCUIApplication) {
        let start = app.textFields["起章"], end = app.textFields["末章"]
        revealTop(start, app: app)
        replace(start, with: String(range.lowerBound + 1))
        replace(end, with: String(range.upperBound))
        XCTAssertEqual(start.value as? String, String(range.lowerBound + 1))
        XCTAssertEqual(end.value as? String, String(range.upperBound))
        let download = app.buttons["下载"]
        XCTAssertTrue(download.exists && download.isEnabled && download.isHittable); download.tap()
    }
    func replace(_ field: XCUIElement, with value: String) {
        XCTAssertTrue(field.exists && field.isHittable)
        let previous = field.value as? String ?? ""
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: previous.count) + value)
    }
    func waitForBatchOwner(_ app: XCUIApplication) {
        // Never tap this button. Its existing hasPending disabled binding is
        // the original batch owner's UI barrier, separate from fresh status.
        let barrier = app.buttons["整本下载"]
        revealTop(barrier, app: app)
        wait("The original finite batch owner must settle before another batch/acquisition", timeout: 300) { barrier.exists && barrier.isEnabled }
    }
    func tapLiveFiniteControlOrSkip(_ action: String, index: UInt32,
                                            batch: Range<UInt32>, book: Book,
                                            app: XCUIApplication) throws -> Observation {
        // Production relocates this exact requested endpoint beside the range
        // controls and omits its old list position. Reach that original row
        // without scanning the canonical list during the real live window.
        revealFiniteControlAfterDispatch(action, index: index, book: book, app: app)
        let stateID = "online-download-state:" + book.identity + ":" + String(index)
        let buttonID = "online-download-" + action + ":" + book.identity + ":" + String(index)
        let states = app.staticTexts.matching(NSPredicate(format: "identifier == %@", stateID))
        let buttons = app.buttons.matching(NSPredicate(format: "identifier == %@", buttonID))
        let rowState = states.firstMatch
        let button = buttons.firstMatch
        let live = ["排队中", "下载中"]
        let terminal = ["已完成", "失败", "已暂停", "已取消"]
        let isReady = {
            rowState.exists && (terminal.contains(rowState.label)
                || live.contains(rowState.label) && button.exists && button.isEnabled)
        }
        // XCTest's predicate waiter can defer its first evaluation. A genuine
        // queued/in-progress control already present needs no polling interval.
        let result: XCTWaiter.Result
        if isReady() { result = .completed }
        else {
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in isReady() }, object: nil)
            result = XCTWaiter.wait(for: [ready], timeout: 30)
        }
        if result == .completed, rowState.exists, live.contains(rowState.label),
           button.exists, button.isEnabled, !button.isHittable {
            // A fresh queued row can gain its control below the prior state's
            // frame. Position the actual button before reading and issuing it.
            revealFiniteControlAfterDispatch(action, index: index, book: book, app: app)
        }
        // The row is already positioned. Do not repeat revealChapter and its
        // AX/scroll work between observing the original task and tapping it.
        let before = try readObservation(index, book: book, app: app)
        try skipNaturallyCompletedFiniteBatchIfNeeded(action, index: index, before: before,
                                                     batch: batch, book: book, app: app)
        guard result == .completed, live.contains(before.state), states.count == 1, buttons.count == 1,
              rowState.isHittable, button.exists, button.isEnabled, button.isHittable,
              live.contains(rowState.label) else {
            // The real task may finish between its counter read and the final
            // tappability check. Re-read only on this failed gate, before any
            // action, so a now-completed original task still takes strict SKIP.
            let latest = try readObservation(index, book: book, app: app)
            try skipNaturallyCompletedFiniteBatchIfNeeded(action, index: index, before: latest,
                                                         batch: batch, book: book, app: app)
            facts(["action": action, "chapterIndex": String(index), "observedState": latest.state,
                   "attempts": String(latest.attempts), "issued": "false", "confirmed": "false",
                   "reason": "No actual live enabled control opportunity; task did not naturally complete"],
                  name: "actual-finite-" + action + "-prerequisite-failed")
            keep(app, name: "actual-finite-" + action + "-not-issued")
            XCTFail("The exact finite task did not expose a live " + action + " control or naturally complete")
            throw Prerequisite.invalid("finite " + action + " control")
        }
        button.tap()
        return before
    }
    func skipNaturallyCompletedFiniteBatchIfNeeded(_ action: String, index: UInt32,
                                                           before: Observation, batch: Range<UInt32>,
                                                           book: Book, app: XCUIApplication) throws {
        if before.state == "已完成" && before.attempts > 0 {
            facts(["action": action, "chapterIndex": String(index), "observedState": before.state,
                   "attempts": String(before.attempts), "issued": "false", "confirmed": "false",
                   "reason": "The genuine task completed before a live control was issued"],
                  name: "actual-finite-" + action + "-natural-completion")
            keep(app, name: "actual-finite-" + action + "-not-issued")
            // A Completed row can precede release of the original finite
            // batch owner. Do not exit the UI method with this new operation
            // still pending merely because no live control was available.
            let barrier = app.buttons["整本下载"]
            revealTop(barrier, app: app)
            let released = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                barrier.exists && barrier.isEnabled
            }, object: nil)
            guard XCTWaiter.wait(for: [released], timeout: 300) == .completed else {
                XCTFail("The naturally completed finite task's original batch owner did not settle")
                throw Prerequisite.invalid("finite batch owner")
            }
            for member in batch {
                let observed = try observe(member, book: book, app: app)
                guard observed.state == "已完成" && observed.attempts > 0 else {
                    XCTFail("The naturally settled finite batch also has an incomplete or failed original task")
                    throw Prerequisite.invalid("finite batch task " + String(member))
                }
            }
            throw XCTSkip("The genuine finite download completed before the " + action
                          + " control could be issued; this run does not validate " + action + ".")
        }
    }
    func revealFiniteControlAfterDispatch(_ action: String, index: UInt32,
                                                  book: Book, app: XCUIApplication) {
        let scroll = app.scrollViews["online-download-scroll"]
        XCTAssertTrue(scroll.exists)
        let value = state(index, book: book, app: app)
        let button = control(action, index: index, book: book, app: app)
        let directlyReachable = {
            value.exists && value.isHittable && (!button.exists || button.isHittable)
        }
        if directlyReachable() { return }
        XCTAssertTrue(value.waitForExistence(timeout: 30), "Production must expose the exact requested endpoint")
        let deadline = Date().addingTimeInterval(30)
        while Date() < deadline {
            if directlyReachable() { return }
            let target = button.exists ? button : value
            let frame = target.frame
            let viewport = scroll.frame.intersection(app.frame)
            // A partially visible original row needs no gesture when its exact
            // state/control is hittable. Scroll only from this target's native
            // geometry; absence or an occluded in-viewport control is no reason
            // to guess a direction or issue a coordinate tap.
            if !frame.isNull, !frame.isInfinite, frame.width > 0, frame.height > 0,
               !viewport.isNull, viewport.width > 0, viewport.height > 0 {
                if frame.minY < viewport.minY { scroll.swipeDown(); continue }
                if frame.maxY > viewport.maxY { scroll.swipeUp(); continue }
            }
            wait("The exact directly presented finite control must become natively hittable", timeout: 30,
                 directlyReachable)
            return
        }
        XCTFail("Reach only the exact directly presented finite task and any present control.\n" + app.debugDescription)
    }
    func revealTop(_ target: XCUIElement, app: XCUIApplication) {
        let scroll = app.scrollViews["online-download-scroll"]
        guard scroll.exists else {
            XCTFail("The native download scroll view is missing")
            return
        }
        let deadline = Date().addingTimeInterval(30)
        for _ in 0..<32 where Date() < deadline {
            if target.exists && target.isHittable { return }
            scroll.swipeDown()
        }
        XCTAssertTrue(target.exists && target.isHittable,
                      "The exact top control was not reachable within 30 seconds or 32 swipes.\n" + app.debugDescription)
    }
    func revealChapter(_ index: UInt32, book: Book, app: XCUIApplication) {
        let target = state(index, book: book, app: app), scroll = app.scrollViews["online-download-scroll"]
        XCTAssertTrue(scroll.exists)
        let prefix = "online-download-state:" + book.identity + ":"
        let deadline = Date().addingTimeInterval(30)
        var visited = Set<String>()
        var trace: [String] = []
        for _ in 0..<32 where Date() < deadline {
            if target.exists && target.isHittable { return }
            let scrollFrame = scroll.frame
            let viewport = scrollFrame.intersection(app.frame).insetBy(dx: 4, dy: 8)
            guard !viewport.isNull, !viewport.isInfinite, viewport.width > 20, viewport.height > 40,
                  let snapshot = try? scroll.snapshot() else { break }
            // One frozen AX tree supplies both identity and geometry. Re-reading
            // every lazy row's live isHittable/identifier can race a refresh.
            var nodes: [XCUIElementSnapshot] = []
            var pending: [XCUIElementSnapshot] = [snapshot]
            while let node = pending.popLast() {
                nodes.append(node)
                pending.append(contentsOf: node.children.reversed())
            }
            let rows = nodes.compactMap { node -> (index: UInt32, frame: CGRect)? in
                guard node.elementType == .staticText, node.identifier.hasPrefix(prefix),
                      let value = UInt32(node.identifier.dropFirst(prefix.count)),
                      !node.frame.isNull, !node.frame.isInfinite,
                      node.frame.width > 0, node.frame.height > 0 else { return nil }
                return (value, node.frame)
            }
            let visibleRows = rows.filter { $0.frame.intersects(viewport) }
            let signature = visibleRows.map {
                String($0.index) + ":" + String(Int(($0.frame.minY / 4).rounded()))
            }.joined(separator: ",")
            trace.append(signature)
            guard visited.insert(signature).inserted else { break }

            let later: Bool
            var distance = viewport.height * 0.55
            if let actual = rows.first(where: { $0.index == index }) {
                // The endpoint can be presented above the canonical list.
                // Its actual frame takes priority over its chapter number.
                if actual.frame.minY < viewport.minY {
                    later = false
                    distance = viewport.minY - actual.frame.minY + actual.frame.height
                } else if actual.frame.maxY > viewport.maxY {
                    later = true
                    distance = actual.frame.maxY - viewport.maxY + actual.frame.height
                } else {
                    break // In-viewport occlusion is not a scrolling direction.
                }
            } else {
                // Production relocates one original endpoint ahead of chapter
                // zero. In r11 its index 25 was the sole hittable row at the top;
                // min(hittable indexes) sent chapter 22 upward forever. Remove
                // that out-of-order prefix before using canonical list order.
                var canonical = rows[...]
                if rows.count > 1,
                   let restart = (1..<rows.count).first(where: { rows[$0].index < rows[$0 - 1].index }) {
                    canonical = rows[restart...]
                }
                let inputVisible = nodes.contains {
                    $0.elementType == .textField && ($0.label == "起章" || $0.label == "末章"
                        || $0.placeholderValue == "起章" || $0.placeholderValue == "末章")
                        && $0.frame.intersects(viewport)
                }
                let visibleCanonical = canonical.filter { $0.frame.intersects(viewport) }
                let ordered = visibleCanonical.isEmpty ? Array(canonical) : visibleCanonical
                if inputVisible {
                    later = true // An absent canonical row is below the inputs.
                } else if let first = ordered.map(\.index).min(), index < first {
                    later = false
                } else if let last = ordered.map(\.index).max(), index > last {
                    later = true
                } else {
                    break // No native AX evidence supports a guessed gesture.
                }
            }
            // A bounded drag avoids flinging past a nearby row and oscillating
            // between two viewports. No coordinate tap selects a task/control.
            distance = min(viewport.height * 0.55, max(24, distance))
            let startY = later ? viewport.maxY - 8 : viewport.minY + 8
            let endY = startY + (later ? -distance : distance)
            let origin = scroll.coordinate(withNormalizedOffset: .zero)
            let start = origin.withOffset(CGVector(dx: viewport.midX - scrollFrame.minX,
                                                   dy: startY - scrollFrame.minY))
            let end = origin.withOffset(CGVector(dx: viewport.midX - scrollFrame.minX,
                                                 dy: endY - scrollFrame.minY))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(target.exists && target.isHittable,
                      "Reach exact chapter \(index) within 30 seconds/32 progressing viewports; stop on a repeated viewport.\n"
                        + trace.joined(separator: "\n") + "\n" + app.debugDescription)
    }
    func open(_ book: Book, app: XCUIApplication) {
        XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 25))
        if app.textFields["shelf-filter"].exists { app.buttons["bookshelf-filter-close"].tap() }
        let rows = app.buttons.matching(NSPredicate(format: "identifier == %@", "book-" + book.id))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 20)); XCTAssertEqual(rows.count, 1)
        XCTAssertTrue(rows.firstMatch.isHittable); rows.firstMatch.tap()
        XCTAssertTrue(app.textViews["reading-body"].waitForExistence(timeout: 180))
        controls(app)
        let title = exact("reading-book:" + book.identity, type: .staticText, app: app)
        XCTAssertTrue(title.exists); XCTAssertEqual(title.label, book.title)
    }
    func openEntry(_ book: Book, app: XCUIApplication) {
        if ProcessInfo.processInfo.environment["READER_ONLINE_OPEN_CONTINUE_CARD"] == "1" {
            XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 25))
            let card = app.buttons["shelf-continue-card"]
            XCTAssertTrue(card.waitForExistence(timeout: 20), "The admitted shelf book must retain its continue card")
            XCTAssertTrue(card.isHittable); card.tap()
            XCTAssertTrue(app.textViews["reading-body"].waitForExistence(timeout: 180))
            controls(app)
            let title = exact("reading-book:" + book.identity, type: .staticText, app: app)
            XCTAssertTrue(title.exists); XCTAssertEqual(title.label, book.title)
        } else {
            open(book, app: app)
        }
    }
    func currentChapter(_ book: Book, app: XCUIApplication) throws -> UInt32 {
        controls(app)
        XCTAssertTrue(exact("reading-book:" + book.identity, type: .staticText, app: app).exists)
        let prefix = "reading-chapter:"
        let row = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        return try XCTUnwrap(UInt32(row.identifier.dropFirst(prefix.count)))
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
        wait("Normal native reading controls must hide", timeout: 10) { !hide.isHittable }
    }
    func downloads(_ app: XCUIApplication) {
        controls(app); app.buttons["reader-more"].tap()
        XCTAssertTrue(app.buttons["下载管理"].waitForExistence(timeout: 5)); app.buttons["下载管理"].tap()
        XCTAssertTrue(app.buttons["online-download-selected"].waitForExistence(timeout: 30))
    }
    func leave(_ app: XCUIApplication) {
        controls(app); app.buttons["leave-reader"].tap()
        XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 30))
    }
    func wait(_ fact: String, timeout: TimeInterval, _ condition: @escaping () -> Bool) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: timeout), .completed, fact)
    }
    func anchor(_ app: XCUIApplication) throws -> String {
        var lines: [String] = []
        var anchor = ""
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard let actual = try? self.ocr(app), actual.count >= 4 else { return false }
            lines = actual
            // Real chapters can begin with several short paragraphs. Ignore
            // the possibly clipped first row, then consume consecutive rows
            // from this same viewport without weakening the 18-character floor.
            anchor = String(self.normalize(actual.dropFirst().joined()).prefix(24))
            return anchor.count >= 18
        }, object: nil)
        let result = XCTWaiter.wait(for: [ready], timeout: 30)
        facts(["visibleOCRAnchor": anchor, "visibleOCRLines": lines.joined(separator: "\n"),
               "anchorCharacterCount": String(anchor.count)],
              name: "actual-download-original-visible-body")
        keep(app, name: "actual-download-original-visible-body")
        guard result == .completed, (18...24).contains(anchor.count) else {
            XCTFail("The real visible online body must supply an 18–24-character anchor before controlling unrelated downloads")
            throw Prerequisite.invalid("actual visible-body anchor")
        }
        return anchor
    }
    func visible(_ anchor: String, app: XCUIApplication, name: String) throws {
        wait("Preserve the actual original visible-body anchor", timeout: 30) {
            guard let lines = try? self.ocr(app) else { return false }
            return self.normalize(lines.joined()).contains(anchor)
        }
        keep(app, name: name)
    }
    func normalize(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }))
    }
    func ocr(_ app: XCUIApplication) throws -> [String] {
        let source = try XCTUnwrap(app.screenshot().image.cgImage), window = app.frame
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
    func facts(_ values: [String: String], name: String) {
        let attachment = XCTAttachment(string: values.keys.sorted().map { $0 + "=" + (values[$0] ?? "") }.joined(separator: "\n"))
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    func keep(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
}
