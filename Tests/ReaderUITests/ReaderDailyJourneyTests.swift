import XCTest
import UIKit
import Vision
import CryptoKit

/// Select explicitly after the required original books have been imported by
/// the real system picker. These methods never call Runtime or inject book data.
final class ReaderDailyJourneyTests: XCTestCase {
    let firstID = "book-local:aac01dbeb5e10710ee802466f077889f5b83d27db70a69e68a33af9ac51658a5"
    let secondID = "book-local:ebe4b6535def1853e2d4d039f14981035fbfba8dcd6864fa6d0ecb2174e23952"
    let firstTitle = "仙子请听我解释"
    let secondTitle = "湛蓝权杖"
    enum Prerequisite: Error { case removalOwnershipMissing, twoRealTXT(String) }

    override func setUpWithError() throws { continueAfterFailure = false }

    /// Real native text selection and one owned annotation; never change an
    /// existing note, inject a range or manufacture an empty original list.
    func testExistingRealTXTAnnotationDraftBlocksDeletionAndOwnedNoteCanBeRemoved() throws {
        executionTimeAllowance = 180
        let app = XCUIApplication()
        let initialFailures = testRun?.failureCount ?? 0
        defer {
            if (testRun?.failureCount ?? 0) > initialFailures {
                let screen = XCTAttachment(screenshot: app.screenshot())
                screen.name = "annotation-guard-failure-current-screen"; screen.lifetime = .keepAlways; self.add(screen)
                let ax = XCTAttachment(string: app.debugDescription)
                ax.name = "annotation-guard-failure-current-AX"; ax.lifetime = .keepAlways; self.add(ax)
            }
        }
        app.launch()
        openContinuationBook(firstID, title: firstTitle, ebook: false, app: app)
        openModule("settings", app: app)
        app.buttons["高亮与笔记"].tap()
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'annotation-'"))
        waitUntil("The original note list has actually loaded", timeout: 10) {
            !app.staticTexts["正在读取笔记"].exists && (app.staticTexts["暂无笔记"].exists || rows.count > 0)
        }
        guard app.staticTexts["暂无笔记"].exists, rows.count == 0 else {
            XCTFail("Require an actually empty original note list; never remove existing user annotations")
            return
        }
        hideControls(app)
        app.textViews["reading-body"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).press(forDuration: 0.8)
        var action: XCUIElement?, observedArrowUsed = false
        for _ in 0..<4 {
            action = [app.buttons["高亮与笔记"], app.menuItems["高亮与笔记"]].first {
                $0.waitForExistence(timeout: 0.5) && $0.isHittable
            }
            if action != nil { break }
            let more = ["前进", "显示更多项目", "Show more items", "更多", "More"]
                .map { app.buttons[$0] }.first { $0.exists && $0.isHittable }
            if let more { more.tap(); continue }
            // The original phone's retained screen exposes an unlabelled
            // right arrow beside the actual Copy row. Limit this consumer to
            // that observed portrait geometry; do not guess on other targets.
            guard !observedArrowUsed else { break }
            let copy = [app.buttons["拷贝"], app.menuItems["拷贝"]].first {
                $0.exists && $0.isHittable
            }
            guard let copy else { break }
            let window = app.frame, frame = copy.frame
            guard abs(window.width - 430) < 1, abs(window.height - 932) < 1,
                  frame.width > 0, frame.height > 0, window.contains(frame) else { break }
            let screenshot = XCTAttachment(screenshot: app.screenshot())
            screenshot.name = "actual-native-Copy-row-before-observed-right-arrow"; screenshot.lifetime = .keepAlways; self.add(screenshot)
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.9185,
                dy: (frame.midY - window.minY) / window.height)).tap()
            observedArrowUsed = true
        }
        try XCTUnwrap(action, "Require the actual native selection menu; never inject selected text").tap()
        let selected = app.staticTexts["annotation-selected-text"]
        XCTAssertTrue(selected.waitForExistence(timeout: 10)); XCTAssertFalse(selected.label.isEmpty)
        let selectedText = selected.label
        func input() -> XCUIElement {
            app.textFields["annotation-note"].exists ? app.textFields["annotation-note"] : app.textViews["annotation-note"]
        }
        let field = input()
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        let original = field.value as? String ?? ""
        XCTAssertTrue(original.isEmpty || original == field.placeholderValue)
        let marker = "原书笔记验证-" + String(UUID().uuidString.prefix(8))
        field.tap(); field.typeText(marker)
        XCTAssertEqual(field.value as? String, marker)
        let save = app.buttons["save-annotation"]
        XCTAssertEqual(save.label, "高亮并保存笔记"); XCTAssertTrue(save.isEnabled); save.tap()
        waitUntil("One real owned annotation has actually been saved", timeout: 15) {
            rows.count == 1 && rows.element.label.contains(marker)
        }
        let ownedID = rows.element.identifier
        let ownership = XCTAttachment(string: "originalBook=\(firstID)\ninitialNotes=0\nownedAnnotation=\(ownedID)\nmarker=\(marker)\nactualSelectedText=\(selectedText)")
        ownership.name = "actual-created-annotation-ownership-before-editor"; ownership.lifetime = .keepAlways; self.add(ownership)
        let edit = app.buttons.matching(NSPredicate(format: "label == '编辑'"))
        XCTAssertEqual(edit.count, 1); XCTAssertTrue(edit.element.isEnabled); edit.element.tap()
        let editing = input(), draft = marker + "-未保存"
        XCTAssertEqual(editing.value as? String, marker)
        editing.tap(); editing.typeText("-未保存")
        XCTAssertEqual(editing.value as? String, draft)
        let remove = app.buttons.matching(NSPredicate(format: "label == '删除'"))
        XCTAssertEqual(remove.count, 1); XCTAssertTrue(remove.element.isEnabled); remove.element.tap()
        XCTAssertTrue(app.staticTexts["请先保存或取消当前笔记编辑"].exists)
        XCTAssertFalse(app.alerts["删除笔记"].exists)
        XCTAssertTrue(app.buttons[ownedID].exists); XCTAssertEqual(editing.value as? String, draft)
        app.buttons["取消编辑"].tap()
        XCTAssertEqual(save.label, "高亮并保存笔记")
        XCTAssertTrue(app.buttons[ownedID].exists); XCTAssertEqual(rows.count, 1)
        remove.element.tap()
        let confirmation = app.alerts["删除笔记"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5)); confirmation.buttons["删除"].tap()
        waitUntil("Only the one owned real annotation is removed", timeout: 15) {
            !app.buttons[ownedID].exists && rows.count == 0 && app.staticTexts["暂无笔记"].exists
        }
        let facts = XCTAttachment(string: "originalBook=\(firstID)\nownedAnnotationRemoved=\(ownedID)\nblockedDeleteRetainedUnsavedDraft=true\noriginalUserNotesRemoved=0\nNative owned ID and actual UI effect are not fabricated Core ACKs")
        facts.name = "actual-annotation-draft-delete-guard-and-owned-cleanup"; facts.lifetime = .keepAlways; self.add(facts)
        hideControls(app)
        leaveContinuation(ebook: false, app: app)
    }

    /// Continue only the actual annotation created by retained run 3e42a2198e.
    /// The exact native ID, original book and marker bind this cleanup owner.
    func testExistingOwnedRealTXTAnnotationDraftDeleteTailAndCleanup() throws {
        executionTimeAllowance = 150
        let app = XCUIApplication(), ownedID = "annotation-1", marker = "原书笔记验证-011B4987"
        app.launch()
        openContinuationBook(firstID, title: firstTitle, ebook: false, app: app)
        openModule("settings", app: app); app.buttons["高亮与笔记"].tap()
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'annotation-'"))
        waitUntil("The exact retained owned note is loaded", timeout: 15) {
            !app.staticTexts["正在读取笔记"].exists && rows.count == 1 && app.buttons[ownedID].exists
        }
        XCTAssertTrue(app.buttons[ownedID].label.contains(marker), "Never substitute another note for the actual native ownership attachment")
        func input() -> XCUIElement {
            app.textFields["annotation-note"].exists ? app.textFields["annotation-note"] : app.textViews["annotation-note"]
        }
        let edit = app.buttons.matching(NSPredicate(format: "label == '编辑'"))
        XCTAssertEqual(edit.count, 1); XCTAssertTrue(edit.element.isEnabled); edit.element.tap()
        let field = input()
        XCTAssertEqual(field.value as? String, marker)
        field.tap(); field.typeText("-未保存")
        let draft = try XCTUnwrap(input().value as? String)
        XCTAssertEqual(draft.replacingOccurrences(of: "-未保存", with: ""), marker)
        XCTAssertEqual(draft.components(separatedBy: "-未保存").count, 2)
        XCTAssertEqual(app.buttons["save-annotation"].label, "保存笔记")
        let remove = app.buttons.matching(NSPredicate(format: "label == '删除'"))
        XCTAssertEqual(remove.count, 1)
        func clearOfModuleBar() -> Bool {
            let frame = remove.element.frame.insetBy(dx: -4, dy: -4)
            return !app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'control-module-'"))
                .allElementsBoundByIndex.contains { $0.frame.intersects(frame) }
        }
        if !clearOfModuleBar() {
            // Use the ordinary Full/Quick handle to dismiss the keyboard and
            // reveal the entire row, preserving this same unsaved draft.
            let grabber = app.buttons["control-grabber"]
            XCTAssertTrue(grabber.label.hasPrefix("完整控制栏")); grabber.tap()
            waitUntil("Actual Quick endpoint", timeout: 5) { grabber.label.hasPrefix("快捷控制栏") }
            grabber.tap()
            waitUntil("Actual Full endpoint", timeout: 5) { grabber.label.hasPrefix("完整控制栏") }
            XCTAssertEqual(input().value as? String, draft)
        }
        XCTAssertTrue(clearOfModuleBar(), "The actual Delete control must clear the later-drawn module bar")
        let list = app.scrollViews.containing(.button, identifier: ownedID)
        XCTAssertEqual(list.count, 1)
        XCTAssertTrue(list.element.frame.contains(remove.element.frame))
        XCTAssertTrue(remove.element.isEnabled && remove.element.isHittable); remove.element.tap()
        let feedbackSeen = app.staticTexts["请先保存或取消当前笔记编辑"].exists
        let unexpectedConfirmation = app.alerts["删除笔记"]
        let noConfirmation = !unexpectedConfirmation.exists
        if !noConfirmation { unexpectedConfirmation.buttons["取消"].tap() }
        let draftRetained = input().value as? String == draft
        let savedRowRetained = app.buttons[ownedID].exists && app.buttons[ownedID].label.contains(marker)
        // Finish only this already-owned test entity before reporting the
        // observations; a transient-message assertion must not strand it.
        app.buttons["取消编辑"].tap()
        XCTAssertEqual(app.buttons["save-annotation"].label, "高亮并保存笔记")
        XCTAssertEqual(rows.count, 1); XCTAssertTrue(app.buttons[ownedID].label.contains(marker))
        remove.element.tap()
        let confirmation = app.alerts["删除笔记"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5)); confirmation.buttons["删除"].tap()
        waitUntil("Only the original run's owned annotation is removed", timeout: 15) {
            !app.buttons[ownedID].exists && rows.count == 0 && app.staticTexts["暂无笔记"].exists
        }
        let facts = XCTAttachment(string: "ownedCreateRun=3e42a2198e\nbook=\(firstID)\nownedID=\(ownedID)\nmarker=\(marker)\nnewCreates=0\noriginalUserNotesRemoved=0\nfeedbackSeen=\(feedbackSeen)\nnoDeleteConfirmationWhileEditing=\(noConfirmation)\nunsavedDraftRetained=\(draftRetained)\nsavedRowRetained=\(savedRowRetained)\nownedNoteRemoved=true")
        facts.name = "actual-owned-note-delete-tail-and-cleanup"; facts.lifetime = .keepAlways; self.add(facts)
        hideControls(app); leaveContinuation(ebook: false, app: app)
        XCTAssertTrue(feedbackSeen); XCTAssertTrue(noConfirmation)
        XCTAssertTrue(draftRetained); XCTAssertTrue(savedRowRetained)
    }

    /// One existing original TXT. Only an actually empty bookmark list permits
    /// creation and removal of this method's one new native bookmark.
    func testExistingRealTXTBookmarkDraftBlocksDeletionAndOwnedBookmarkCanBeRemoved() throws {
        executionTimeAllowance = 180
        let app = XCUIApplication()
        app.launch()
        openContinuationBook(firstID, title: firstTitle, ebook: false, app: app)
        openModule("directory", app: app)
        app.buttons["directory-bookmarks"].tap()
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'bookmark-'"))
        let addButton = app.buttons["add-bookmark"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))
        waitUntil("The original bookmark list has finished loading", timeout: 10) {
            !app.staticTexts["正在读取书签"].exists &&
                (app.staticTexts["暂无书签"].exists || rows.count > 0)
        }
        guard app.staticTexts["暂无书签"].exists, rows.count == 0 else {
            XCTFail("Require an actually empty original-book list; never remove existing user bookmarks")
            return
        }
        addButton.tap()
        waitUntil("One actual newly created bookmark is visible", timeout: 15) { rows.count == 1 }
        let ownedID = try XCTUnwrap(rows.allElementsBoundByIndex.first?.identifier)
        XCTAssertTrue(ownedID.hasPrefix("bookmark-"))
        let ownership = XCTAttachment(string: "originalBook=\(firstID)\ninitialBookmarks=0\nownedNativeBookmark=\(ownedID)")
        ownership.name = "actual-created-bookmark-ownership-before-editor"; ownership.lifetime = .keepAlways; add(ownership)
        let edit = app.buttons.matching(NSPredicate(format: "label == '备注'"))
        XCTAssertEqual(edit.count, 1); XCTAssertTrue(edit.element.isEnabled); edit.element.tap()
        let note = app.textFields["书签备注"]
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        let marker = "书签备注保留-" + String(UUID().uuidString.prefix(8))
        note.tap(); note.typeText(marker + "\n")
        XCTAssertEqual(note.value as? String, marker)
        let remove = app.buttons.matching(NSPredicate(format: "label == '删除'"))
        XCTAssertEqual(remove.count, 1); XCTAssertTrue(remove.element.isEnabled); remove.element.tap()
        XCTAssertTrue(app.staticTexts["请先保存或取消当前书签备注"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.alerts["删除书签"].exists)
        XCTAssertTrue(app.buttons[ownedID].exists)
        XCTAssertEqual(note.value as? String, marker, "Blocking deletion must retain the exact unsaved draft")
        let cancel = app.buttons.matching(NSPredicate(format: "label == '取消'"))
        XCTAssertEqual(cancel.count, 1); cancel.element.tap()
        XCTAssertFalse(note.exists)
        XCTAssertTrue(app.buttons[ownedID].exists); XCTAssertEqual(rows.count, 1)
        remove.element.tap()
        let confirmation = app.alerts["删除书签"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        confirmation.buttons["删除"].tap()
        waitUntil("The one owned bookmark is removed through the normal confirmation", timeout: 15) {
            !app.buttons[ownedID].exists && rows.count == 0 && app.staticTexts["暂无书签"].exists
        }
        let facts = XCTAttachment(string: "originalBook=\(firstID)\ninitialBookmarks=0\ncreatedAndRemovedNativeBookmark=\(ownedID)\nunsavedDraftRetainedAfterBlockedDeletion=true\noriginalUserBookmarksRemoved=0\nCore ACK details require their actual receipt; AX ownership is not a fabricated ACK")
        facts.name = "actual-bookmark-draft-deletion-and-owned-cleanup"; facts.lifetime = .keepAlways; add(facts)
        hideControls(app)
        leaveContinuation(ebook: false, app: app)
    }

    /// Existing-book continuation only. This does not complete the two-TXT
    /// journey, create bookmarks, change preferences or move either position.
    func testExistingRealTXTAndEPUBAlternateAndColdReopenPreserveIndependentVisibleAnchors() throws {
        executionTimeAllowance = 240
        let app = XCUIApplication()
        let epubID = "book-local:5d6d9dd26bbea9ed0db4e4f7a127a538dfe439f5694c3370a30ac33503db9d67"
        app.launch()
        assertContinuationShelf(app)

        openContinuationBook(firstID, title: firstTitle, ebook: false, app: app)
        let txt = try captureContinuation(firstID, ebook: false, app: app, name: "txt-original-position")
        leaveContinuation(ebook: false, app: app)
        openContinuationBook(epubID, title: "终宋", ebook: true, app: app)
        let epub = try captureContinuation(epubID, ebook: true, app: app, name: "epub-original-position")
        XCTAssertNotEqual(txt.passage, epub.passage, "The two original books require independent visible prose anchors")
        leaveContinuation(ebook: true, app: app)

        openContinuationBook(firstID, title: firstTitle, ebook: false, app: app)
        try assertContinuation(txt, ebook: false, app: app, name: "txt-after-alternating")
        leaveContinuation(ebook: false, app: app)
        app.terminate()
        app.launch()
        assertContinuationShelf(app)
        openContinuationBook(epubID, title: "终宋", ebook: true, app: app)
        try assertContinuation(epub, ebook: true, app: app, name: "epub-after-one-cold-reopen")
        leaveContinuation(ebook: true, app: app)
        openContinuationBook(firstID, title: firstTitle, ebook: false, app: app)
        try assertContinuation(txt, ebook: false, app: app, name: "txt-after-one-cold-reopen")
        leaveContinuation(ebook: false, app: app)
        assertContinuationShelf(app)
    }

    /// The Gutenberg original keeps its downloaded basename and bytes. This
    /// physical journey retains both books; it is not the missing 湛蓝 fixture.
    func testPhysicalTwoRealTXTFirstImportIndependentColdPositionsAndDuplicatePreservation() throws {
        try physicalTwoRealTXTJourney(continuingObservedFirstImport: false)
    }

    /// The original failed batch already admitted B. Consume its exact A
    /// observation and continue reading; never repeat that first import.
    func testPhysicalTwoRealTXTContinuationAfterObservedFirstImportPreservesPositionsAndDuplicate() throws {
        try physicalTwoRealTXTJourney(continuingObservedFirstImport: true)
    }

    func physicalTwoRealTXTJourney(continuingObservedFirstImport: Bool) throws {
        executionTimeAllowance = 360
        let app = XCUIApplication()
        let pgID = "book-local:997442c1d041cc731d57bd164078a1dd6e98a5fe0eb9b6ec8b202edc3d0a5a38"
        let firstProseTitle = "第一章　序"
        let deadline = ProcessInfo.processInfo.systemUptime + 340
        var stage = "entry", completed = false
        addTeardownBlock {
            if !completed {
                let screen = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                screen.name = "two-real-TXT-failure-" + stage; screen.lifetime = .keepAlways; self.add(screen)
                let ax = XCTAttachment(string: app.debugDescription)
                ax.name = "two-real-TXT-failure-actual-AX"; ax.lifetime = .keepAlways; self.add(ax)
            }
        }
        func require(_ condition: Bool, _ fact: String) throws {
            guard condition, ProcessInfo.processInfo.systemUptime < deadline else {
                throw Prerequisite.twoRealTXT(stage + ": " + fact)
            }
        }
        func observe(_ fact: String, timeout: TimeInterval = 15, _ condition: @escaping () -> Bool) throws {
            let remaining = min(timeout, deadline - ProcessInfo.processInfo.systemUptime)
            try require(remaining > 0, "method deadline")
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
            try require(XCTWaiter.wait(for: [expectation], timeout: remaining) == .completed, fact)
        }
        func shelf() throws {
            try observe("normal original shelf") { app.buttons["更多书架操作"].isHittable }
            // Never clear or overwrite an existing user's query. A different
            // initial presentation is a prerequisite failure before import.
            try require(!app.textFields["shelf-filter"].exists && app.buttons["全部分组"].exists,
                        "retain original closed shelf query and all-groups presentation")
        }
        func open(_ id: String) throws {
            try shelf()
            let books = app.buttons.matching(identifier: id)
            try observe("one exact SHA shelf row") { books.count == 1 }
            let scrolls = app.scrollViews.containing(.button, identifier: id)
            try require(scrolls.count == 1, "one actual shelf scroll containing the exact row")
            let revealDeadline = ProcessInfo.processInfo.systemUptime + 10
            func fullyReached() -> Bool {
                guard books.count == 1, scrolls.count == 1 else { return false }
                let row = books.element, viewport = scrolls.element.frame
                return row.frame.width > 0 && row.frame.height > 0 && viewport.width > 0 && viewport.height > 0
                    && app.frame.contains(viewport) && viewport.contains(row.frame) && app.frame.contains(row.frame)
                    && row.isEnabled && row.isHittable
            }
            for step in 0...4 {
                if fullyReached() { break }
                try require(books.count == 1 && scrolls.count == 1, "retain exact shelf row and scroll owner")
                let row = books.element.frame, viewport = scrolls.element.frame
                try require(row.width > 0 && row.height > 0 && viewport.width > 0 && viewport.height > 0
                            && app.frame.contains(viewport), "actual shelf row and viewport geometry")
                if step == 4 || ProcessInfo.processInfo.systemUptime >= revealDeadline { break }
                let geometry = XCTAttachment(string: "book=\(id); nativeSwipe=\(step + 1); row=\(row); viewport=\(viewport)")
                geometry.name = stage + "-actual-shelf-reveal"; geometry.lifetime = .keepAlways; add(geometry)
                if row.maxY > viewport.maxY { scrolls.element.swipeUp() }
                else if row.minY < viewport.minY { scrolls.element.swipeDown() }
                else { break }
            }
            try require(ProcessInfo.processInfo.systemUptime < revealDeadline && fullyReached(),
                        "exact row fully contained and hittable within four native swipes/ten seconds")
            books.element.tap()
            try observe("unobscured native TXT body", timeout: 20) {
                app.textViews["reading-body"].isHittable && !app.buttons["control-grabber"].isHittable
            }
        }
        func leave() throws {
            continuationHome(ebook: false, app: app)
            let back = app.buttons["leave-reader"]
            try require(back.isEnabled && back.isHittable, "normal reader Back"); back.tap()
            try shelf()
        }
        struct NativePosition {
            let book: String, chapter: String, label: String, progress: String, anchor: String
        }
        func frozenOriginalA() throws -> NativePosition {
            let environment = ProcessInfo.processInfo.environment
            guard let proof = environment["READER_TWO_REAL_TXT_ORIGINAL_A_PROOF_UTF8"],
                  let expectedSHA = environment["READER_TWO_REAL_TXT_ORIGINAL_A_PROOF_SHA256"] else {
                throw Prerequisite.twoRealTXT("exact original A UTF8 observation and SHA256 are required")
            }
            let bytes = Data(proof.utf8)
            let actualSHA = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
            try require(expectedSHA.range(of: "^[0-9a-f]{64}$", options: .regularExpression) != nil
                        && actualSHA == expectedSHA, "original A proof exact UTF8 SHA256")
            let keys = Set(["book", "chapter", "label", "nativeProgress", "actualVisibleAnchor"])
            var fields = [String: String]()
            for line in proof.components(separatedBy: .newlines) {
                let pair = line.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                guard pair.count == 2, keys.contains(String(pair[0])) else { continue }
                let key = String(pair[0])
                try require(fields[key] == nil && !pair[1].isEmpty, "one actual original A field " + key)
                fields[key] = String(pair[1])
            }
            guard let book = fields["book"], let chapter = fields["chapter"], let label = fields["label"],
                  let progress = fields["nativeProgress"], let anchor = fields["actualVisibleAnchor"] else {
                throw Prerequisite.twoRealTXT("original A native observation fields missing")
            }
            try require(book == firstID && chapter.hasPrefix("reading-chapter:")
                        && UInt32(chapter.dropFirst("reading-chapter:".count)) != nil
                        && progress.range(of: "^(100|[0-9]{1,2})%$", options: .regularExpression) != nil
                        && (18...24).contains(anchor.count) && normalized(anchor) == anchor,
                        "original A proof bound to exact AAC book/chapter/native position")
            let original = XCTAttachment(data: bytes, uniformTypeIdentifier: "public.plain-text")
            original.name = "two-real-TXT-frozen-original-A-proof-exact-UTF8"; original.lifetime = .keepAlways; add(original)
            let binding = XCTAttachment(string: "actualSHA256=\(actualSHA); originalFirstImport=REUSED_NATIVE_SLICE_FROM_PRIOR_FAIL; firstImportDispatchesInThisMethod=0; CoreImportACK=NOT_CAPTURED")
            binding.name = "two-real-TXT-continuation-proof-binding"; binding.lifetime = .keepAlways; add(binding)
            return NativePosition(book: book, chapter: chapter, label: label, progress: progress, anchor: anchor)
        }
        func capture(_ id: String, name: String) throws -> NativePosition {
            let chapter = continuationChapter(id, ebook: false, app: app, name: name)
            let progress = app.staticTexts["reading-progress"]
            try require(progress.exists && !progress.label.isEmpty, "actual native progress")
            let lines = try ocr(app: app, wholeAppScreenshot: true).map(normalized)
            let anchor = try XCTUnwrap(lines.map { String($0.prefix(24)) }.first {
                $0.count >= 18 && $0.unicodeScalars.filter { (0x3400...0x9FFF).contains($0.value) }.count >= 18
            }, "Require real visible Chinese prose, not Gutenberg publication text")
            let facts = XCTAttachment(string: "book=\(id)\nchapter=\(chapter.0)\nlabel=\(chapter.1)\nnativeProgress=\(progress.label)\nactualVisibleAnchor=\(anchor)\nscalar/bodyVersion/processingVersion=NOT_CAPTURED_BY_NATIVE_AX")
            facts.name = name + "-native-position"; facts.lifetime = .keepAlways; add(facts)
            let image = XCTAttachment(screenshot: app.screenshot())
            image.name = name; image.lifetime = .keepAlways; add(image)
            return NativePosition(book: id, chapter: chapter.0, label: chapter.1, progress: progress.label, anchor: anchor)
        }
        func verify(_ position: NativePosition, name: String) throws {
            let chapter = continuationChapter(position.book, ebook: false, app: app, name: name)
            try require(chapter.0 == position.chapter && chapter.1 == position.label, "same original book/chapter")
            try observe("same visible prose and native progress") {
                guard app.staticTexts["reading-progress"].label == position.progress,
                      let lines = try? self.ocr(app: app, wholeAppScreenshot: true) else { return false }
                return self.normalized(lines.joined()).contains(position.anchor)
            }
            let image = XCTAttachment(screenshot: app.screenshot())
            image.name = name; image.lifetime = .keepAlways; add(image)
        }
        func pickerImport(created: Bool) throws {
            try shelf()
            app.buttons["更多书架操作"].tap()
            let action = app.buttons["import-book"]
            try require(action.waitForExistence(timeout: 5) && action.isHittable, "normal local picker entry"); action.tap()
            let files = app.cells.containing(NSPredicate(format: "label == 'pg25332.txt' OR label == 'pg25332'"))
            if !files.firstMatch.waitForExistence(timeout: 3) {
                let folders = app.cells.matching(NSPredicate(format: "identifier == 'Reader, Container' OR label BEGINSWITH 'Reader,'"))
                let backID = "DOC.navBarButton.backInHistory"
                let navigationDeadline = ProcessInfo.processInfo.systemUptime + 8
                func navigationSignature() -> String? {
                    let bars = app.navigationBars.containing(.button, identifier: backID)
                    guard bars.count == 1, let snapshot = try? bars.element.snapshot() else { return nil }
                    var nodes = [snapshot], fields = [String]()
                    while let node = nodes.popLast() {
                        fields.append("\(node.elementType.rawValue)|\(node.identifier)|\(node.label)")
                        nodes.append(contentsOf: node.children)
                    }
                    return fields.joined(separator: "\n")
                }
                for _ in 0..<3 {
                    if files.firstMatch.exists || (folders.count == 1 && folders.element.isEnabled && folders.element.isHittable) { break }
                    try require(folders.count <= 1 && ProcessInfo.processInfo.systemUptime < navigationDeadline,
                                "bounded original picker route to Reader Documents")
                    let backs = app.navigationBars.buttons.matching(identifier: backID).allElementsBoundByIndex.filter {
                        $0.isEnabled && $0.isHittable && $0.frame.width > 0 && $0.frame.height > 0 && app.frame.contains($0.frame)
                    }
                    try require(backs.count == 1, "one actual visible enabled picker Back; no unknown provider fallback")
                    guard let before = navigationSignature() else { throw Prerequisite.twoRealTXT(stage + ": native picker navigation owner unreadable") }
                    try require(ProcessInfo.processInfo.systemUptime < navigationDeadline, "picker Back deadline before native tap")
                    backs[0].tap()
                    try observe("native picker Back transition", timeout: max(0, navigationDeadline - ProcessInfo.processInfo.systemUptime)) {
                        if (files.firstMatch.exists && files.firstMatch.isHittable)
                            || (folders.count == 1 && folders.element.isEnabled && folders.element.isHittable) { return true }
                        guard let after = navigationSignature(), after != before else { return false }
                        return app.navigationBars.buttons.matching(identifier: backID).allElementsBoundByIndex.contains { $0.isEnabled && $0.isHittable }
                    }
                }
                if !files.firstMatch.exists {
                    try require(folders.count == 1 && folders.element.isEnabled && folders.element.isHittable,
                                "actual Reader Documents folder after bounded native history")
                    folders.element.tap()
                }
            }
            try observe("one actual untouched pg25332.txt", timeout: 15) { files.count == 1 && files.element.isHittable }
            let picker = XCTAttachment(string: app.debugDescription)
            picker.name = stage + "-actual-system-picker"; picker.lifetime = .keepAlways; add(picker)
            files.element.tap()
            let select = app.buttons["打开"]
            if select.waitForExistence(timeout: 2) {
                try require(select.isEnabled && select.isHittable, "single original selection Open"); select.tap()
            }
            let close = app.buttons["关闭导入结果"]
            try require(close.waitForExistence(timeout: 20), "actual local import result")
            let expected = created ? "已导入书架" : "这本书已在书架中"
            let wrong = created ? "这本书已在书架中" : "已导入书架"
            let failed = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^已完成 [0-9]+ 项，失败 [1-9][0-9]* 项，未执行 [0-9]+ 项$"))
            try observe("original import terminal, no reconcile or retry", timeout: 120) {
                app.staticTexts[expected].exists || app.staticTexts[wrong].exists || failed.count > 0
                    || app.staticTexts["原导入结果待核对"].exists || app.staticTexts["导入结果仍在确认，请保留文件"].exists
            }
            try require(app.staticTexts[expected].exists && !app.staticTexts[wrong].exists && failed.count == 0
                        && !app.staticTexts["原导入结果待核对"].exists
                        && !app.staticTexts["导入结果仍在确认，请保留文件"].exists, "require exact " + expected)
            let result = XCTAttachment(screenshot: app.screenshot())
            result.name = stage + "-exact-import-result"; result.lifetime = .keepAlways; add(result)
            try require(close.isHittable, "normal import result close"); close.tap()
            try shelf()
            try observe("one retained SHA shelf row") { app.buttons.matching(identifier: pgID).count == 1 }
        }
        #if targetEnvironment(simulator)
        throw Prerequisite.twoRealTXT("physical iPhone required")
        #else
        try require(UIDevice.current.userInterfaceIdiom == .phone
                    && ProcessInfo.processInfo.environment["READER_PHYSICAL_TWO_REAL_TXT_AUTHORIZED"] == "1",
                    "physical phone and explicit Runner-only authorization required")
        #endif
        let priorA = continuingObservedFirstImport ? try frozenOriginalA() : nil
        app.launch(); try shelf()
        let a: NativePosition
        if let priorA {
            try require(app.buttons.matching(identifier: pgID).count == 1, "retain B from the observed first import")
            stage = "A-original-proof-verification"; try open(firstID)
            try verify(priorA, name: stage); a = priorA; try leave()
            stage = "B-existing-after-observed-first-import"
        } else {
            try require(app.buttons.matching(identifier: pgID).count == 0, "B must not already be on the original shelf")
            stage = "A-original"; try open(firstID)
            a = try capture(firstID, name: stage); try leave()
            stage = "B-first-import"; try pickerImport(created: true)
        }
        try open(pgID); openModule("directory", app: app)
        let directory = app.buttons.matching(NSPredicate(format: "label == '目录' AND identifier != 'control-module-directory'"))
        try require(directory.count == 1 && directory.element.isHittable, "actual chapter directory tab"); directory.element.tap()
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'chapter-' AND label == %@", firstProseTitle))
        try observe("real first prose title, not a hardcoded chapter index") { first.count == 1 && first.element.isHittable }
        let index = String(first.element.identifier.dropFirst("chapter-".count))
        try require(UInt32(index) != nil && first.element.isEnabled, "actual canonical chapter identity"); first.element.tap()
        try observe("actual selected first prose") { first.count == 1 && first.element.isSelected }
        hideControls(app)
        let b = try capture(pgID, name: "B-first-real-prose")
        try require(b.chapter == "reading-chapter:" + index && b.label.hasPrefix(firstProseTitle + " · ")
                    && b.anchor != a.anchor, "distinct real prose bound to the actual directory row")
        try leave()
        stage = "A-after-B"; try open(firstID); try verify(a, name: stage); try leave()
        stage = "one-cold-reopen"; app.terminate(); app.launch(); try shelf()
        stage = "B-after-cold"; try open(pgID); try verify(b, name: stage); try leave()
        stage = "A-after-cold"; try open(firstID); try verify(a, name: stage); try leave()
        stage = "B-same-original-duplicate"; try pickerImport(created: false)
        stage = "B-after-duplicate"; try open(pgID); try verify(b, name: stage); try leave()
        stage = "A-after-duplicate"; try open(firstID); try verify(a, name: stage); try leave()
        completed = true
    }

    func testPhysicalRealTXTUnchangedPositionsUpdateRecentCardAndSurviveColdLaunch() throws {
        executionTimeAllowance = 240
        struct Observation: Decodable {
            let shelfID: String, title: String, chapterID: String, chapterLabel: String
            let passage: String, progress: String
        }
        let app = XCUIApplication()
        var completed = false
        addTeardownBlock {
            guard !completed else { return }
            let screen = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            screen.name = "real-TXT-recency-failure-screen"; screen.lifetime = .keepAlways; self.add(screen)
            let ax = XCTAttachment(string: app.debugDescription)
            ax.name = "real-TXT-recency-failure-AX"; ax.lifetime = .keepAlways; self.add(ax)
        }
        func require(_ fact: Bool, _ description: String) throws {
            guard fact else { throw Prerequisite.twoRealTXT("recent visit: " + description) }
        }
        #if targetEnvironment(simulator)
        throw Prerequisite.twoRealTXT("physical iPhone required")
        #endif
        let environment = ProcessInfo.processInfo.environment
        try require(UIDevice.current.userInterfaceIdiom == .phone && environment["READER_PHYSICAL_RECENT_VISIT_AUTHORIZED"] == "1",
                    "physical target and explicit Runner authorization")
        let raw = try XCTUnwrap(environment["READER_PHYSICAL_RECENT_VISIT_OBSERVATIONS_JSON"])
        let data = Data(raw.utf8)
        let sha = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        try require(sha == environment["READER_PHYSICAL_RECENT_VISIT_OBSERVATIONS_SHA256"], "exact retained native observations")
        let positions = try JSONDecoder().decode([Observation].self, from: data)
        let pgID = "book-local:997442c1d041cc731d57bd164078a1dd6e98a5fe0eb9b6ec8b202edc3d0a5a38"
        try require(positions.count == 2 && positions[0].shelfID == firstID && positions[1].shelfID == pgID
                    && positions.allSatisfy { (18...24).contains($0.passage.count) && !$0.progress.isEmpty },
                    "two existing exact originals and retained visible positions")
        let binding = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        binding.name = "real-TXT-recency-retained-native-observations"; binding.lifetime = .keepAlways; add(binding)
        func recentCard(_ observation: Observation, name: String) throws {
            let card = app.buttons["shelf-continue-card"]
            let expected = "继续阅读，" + observation.title
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                card.exists && card.label == expected && card.isHittable
            }, object: nil)
            try require(XCTWaiter.wait(for: [ready], timeout: 10) == .completed, "Core-backed recent card " + name)
            let text = XCTAttachment(string: "expectedBook=\(observation.shelfID); actualCard=\(card.label); no Core timestamp/scalar inferred")
            text.name = name + "-actual-recent-card"; text.lifetime = .keepAlways; add(text)
            let screen = XCTAttachment(screenshot: app.screenshot())
            screen.name = name; screen.lifetime = .keepAlways; add(screen)
        }
        app.launch(); assertContinuationShelf(app)
        for (step, index) in [0, 1, 0].enumerated() {
            let position = positions[index], name = "real-TXT-recency-\(step)"
            openContinuationBook(position.shelfID, title: position.title, ebook: false, app: app)
            try require(app.textViews["reading-body"].isHittable, "actual original body ready")
            let anchor = ContinuationAnchor(shelfID: position.shelfID, chapterID: position.chapterID,
                chapterLabel: position.chapterLabel, passage: position.passage)
            try assertContinuation(anchor, ebook: false, app: app, name: name + "-original-position")
            try require(app.staticTexts["reading-progress"].label == position.progress, "retained native progress")
            leaveContinuation(ebook: false, app: app)
            try recentCard(position, name: name)
        }
        app.terminate(); app.launch(); assertContinuationShelf(app)
        try recentCard(positions[0], name: "real-TXT-recency-after-one-cold-launch")
        completed = true
    }

    func testPhysicalOriginalTXTAndEbookFormatBadgesUseParserFactsAcrossFilterAndColdLaunch() throws {
        executionTimeAllowance = 150
        let app = XCUIApplication()
        let originals = [
            (firstID, firstTitle, "TXT"),
            ("book-local:997442c1d041cc731d57bd164078a1dd6e98a5fe0eb9b6ec8b202edc3d0a5a38", "pg25332", "TXT"),
            ("book-local:a25dcde710240f9c2c03d7b7b98aa09277d83392f3dc0da9779f6bc78e7c0cef", "覆汉", "MOBI"),
            ("book-local:5d6d9dd26bbea9ed0db4e4f7a127a538dfe439f5694c3370a30ac33503db9d67", "终宋", "EPUB")
        ]
        var completed = false
        addTeardownBlock {
            guard !completed else { return }
            let screen = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            screen.name = "real-format-badge-failure-screen"; screen.lifetime = .keepAlways; self.add(screen)
            let ax = XCTAttachment(string: app.debugDescription)
            ax.name = "real-format-badge-failure-AX"; ax.lifetime = .keepAlways; self.add(ax)
        }
        func require(_ fact: Bool, _ message: String) throws {
            guard fact else { throw Prerequisite.twoRealTXT("original format badge: " + message) }
        }
        func observe(_ message: String, timeout: TimeInterval = 10, _ condition: @escaping () -> Bool) throws {
            let expected = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
            try require(XCTWaiter.wait(for: [expected], timeout: timeout) == .completed, message)
        }
        #if targetEnvironment(simulator)
        throw Prerequisite.twoRealTXT("physical iPhone required")
        #endif
        try require(UIDevice.current.userInterfaceIdiom == .phone
                    && ProcessInfo.processInfo.environment["READER_PHYSICAL_FORMAT_BADGES_AUTHORIZED"] == "1",
                    "physical target and explicit Runner authorization")
        func shelf() throws {
            try observe("normal original shelf", timeout: 20) { app.buttons["更多书架操作"].isHittable }
            try require(!app.textFields["shelf-filter"].exists && app.buttons["全部分组"].exists,
                        "retain original closed query and all-groups presentation")
            try require(app.buttons["使用封面布局"].exists, "retain actual list layout; no preference changes")
        }
        func badge(_ original: (String, String, String), name: String, filter: Bool = false) throws {
            try shelf()
            let row = app.buttons[original.0]
            let value = app.staticTexts["shelf-format:local|" + String(original.0.dropFirst("book-".count))]
            var ownsQuery = filter
            if !row.exists || !value.exists || !app.frame.contains(value.frame) { ownsQuery = true }
            if ownsQuery {
                filterShelf(original.1, app: app)
                try require((app.textFields["shelf-filter"].value as? String) == original.1, "own exact original title query")
            }
            try require(row.waitForExistence(timeout: 10), "retained exact original SHA row")
            try observe("actual original format " + original.2) {
                row.exists && value.exists && value.label == original.2 && value.frame.width > 0 && value.frame.height > 0
                    && app.frame.contains(value.frame) && row.frame.contains(value.frame)
            }
            let text = XCTAttachment(string: "book=\(original.0); actualFormat=\(value.label); actualFrame=\(value.frame); no book mutation or import")
            text.name = name + "-actual-format"; text.lifetime = .keepAlways; add(text)
            if ownsQuery {
                clearShelfFilter(app)
                try observe("close only this method's query") { !app.textFields["shelf-filter"].exists }
            }
        }
        app.launch(); try shelf()
        for (index, original) in originals.enumerated() { try badge(original, name: "real-format-initial-\(index)") }
        try badge(originals[0], name: "real-format-confirmed-filter", filter: true)
        let initial = XCTAttachment(screenshot: app.screenshot())
        initial.name = "real-original-format-badges"; initial.lifetime = .keepAlways; add(initial)
        app.terminate(); app.launch(); try shelf()
        for (index, original) in originals.enumerated() { try badge(original, name: "real-format-after-cold-\(index)") }
        let final = XCTAttachment(screenshot: app.screenshot())
        final.name = "real-original-format-badges-after-cold"; final.lifetime = .keepAlways; add(final)
        completed = true
    }

    struct ContinuationAnchor {
        let shelfID: String
        let chapterID: String
        let chapterLabel: String
        let passage: String
    }

}
