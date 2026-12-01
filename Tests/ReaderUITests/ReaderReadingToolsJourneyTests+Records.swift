import XCTest
import UIKit
import CryptoKit

extension ReaderReadingToolsJourneyTests {
func testExistingRealReadingRecordsShowFourBooksAndCancelClearPreservesOriginalRows() throws {
    let app = XCUIApplication()
    var normalExit = false
    defer {
        if !normalExit {
            let retained = XCTAttachment(string: app.debugDescription)
            retained.name = "reading-records-failure-preserve-original-state"
            retained.lifetime = .keepAlways; add(retained)
            evidence(app, "reading-records-failure-current-interface")
        }
    }
    guard bookID == "book-local:aac01dbeb5e10710ee802466f077889f5b83d27db70a69e68a33af9ac51658a5" else {
        XCTFail("This independent method requires its default real TXT identity, not another journey's mode")
        throw JourneyError.prerequisite
    }
    app.launch()
    try openExistingRuleRoundtripBook(app)
    openTool("阅读记录", app: app)
    let total = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^累计阅读 [0-9]+ 分钟$"))
    waitUntil("Actual Core-backed reading summary is visible", timeout: 20) { total.count == 1 }
    let before = try readingRecordsUISnapshot(app, stage: "before-cancel")
    guard before.clearForTXT.isEnabled, before.clearForTXT.isHittable else {
        XCTFail("Only the actual Clear button paired with the existing TXT record may open the confirmation")
        throw JourneyError.prerequisite
    }
    before.clearForTXT.tap()
    let alert = app.alerts["清除阅读记录"]
    guard alert.waitForExistence(timeout: 5), app.alerts.count == 1,
          alert.staticTexts.matching(NSPredicate(format: "label == %@", "清除《仙子请听我解释》的阅读时长，书籍和位置保留。")).count == 1,
          alert.buttons["清除"].exists, alert.buttons["清除"].isEnabled,
          alert.buttons["取消"].exists, alert.buttons["取消"].isEnabled, alert.buttons["取消"].isHittable else {
        XCTFail("Require the confirmation for the exact observed TXT record; never tap a destructive action")
        throw JourneyError.prerequisite
    }
    evidence(app, "reading-records-exact-clear-confirmation-before-cancel")
    alert.buttons["取消"].tap()
    waitUntil("Cancel dismisses only the reading-record confirmation", timeout: 5) { !alert.exists }
    let after = try readingRecordsUISnapshot(app, stage: "after-cancel")
    XCTAssertEqual(after.minutesByName, before.minutesByName,
        "Cancel must preserve all four observed record values in the same loaded summary")
    XCTAssertEqual(after.totalMinutes, before.totalMinutes,
        "Cancel must preserve the actual loaded aggregate, independently of time accrued before this panel loaded")
    leaveReader(app)
    evidence(app, "reading-records-normal-bookshelf-exit")
    normalExit = true
    // The delivery account separately checks all original records and every
    // original time ACK and progress coordinates. Ordinary progress has no Host journal; a fresh read is not ACK.
}

struct ReadingRecordsUISnapshot {
    let minutesByName: [String: Int]
    let totalMinutes: Int
    let clearForTXT: XCUIElement
}
func readingRecordsUISnapshot(_ app: XCUIApplication, stage: String) throws -> ReadingRecordsUISnapshot {
    let names = ["仙子请听我解释", "终宋_怪诞的表哥_牧云斋_z_library_sk,_1lib_sk,_z_lib_sk",
                 "覆汉_校对版全本_榴弹怕水_z_library_sk,_1lib_sk,_z_lib_sk", "剑来"]
    for failure in ["正在读取记录", "暂无阅读记录", "阅读时长尚未入账", "阅读记录刷新失败，保留原列表", "原操作待核对"] {
        guard !app.staticTexts.matching(NSPredicate(format: "label == %@", failure)).allElementsBoundByIndex.contains(where: { $0.isHittable }) else {
            XCTFail("The original record state must be settled before this read-only consumer: \(failure)")
            throw JourneyError.prerequisite
        }
    }
    let totalQuery = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^累计阅读 [0-9]+ 分钟$"))
    guard totalQuery.count == 1, totalQuery.element.isHittable else { throw JourneyError.prerequisite }
    let totalLabel = totalQuery.element.label
    guard let totalMinutes = Int(totalLabel.replacingOccurrences(of: "累计阅读 ", with: "").replacingOccurrences(of: " 分钟", with: "")), totalMinutes > 0 else {
        throw JourneyError.prerequisite
    }
    let candidates = app.scrollViews.allElementsBoundByIndex.filter {
        $0.frame.width > 0 && $0.frame.height > 0 &&
        $0.staticTexts.matching(NSPredicate(format: "label == %@", totalLabel)).count == 1
    }.sorted { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
    guard let viewport = candidates.first,
          candidates.count == 1 || candidates[1].frame.width * candidates[1].frame.height > viewport.frame.width * viewport.frame.height else {
        XCTFail("Require one smallest real ScrollView containing the loaded reading-record summary")
        throw JourneyError.prerequisite
    }
    let titles = try names.map { name -> XCUIElement in
        let query = viewport.staticTexts.matching(NSPredicate(format: "label == %@", name))
        guard query.count == 1, query.element.isHittable,
              query.element.frame.minY >= viewport.frame.minY - 1,
              query.element.frame.maxY <= viewport.frame.maxY + 1 else {
            XCTFail("All four original record titles must be uniquely visible in their real viewport: \(name)")
            throw JourneyError.prerequisite
        }
        return query.element
    }.sorted { $0.frame.minY < $1.frame.minY }
    let minutes = viewport.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]+ 分钟$")).allElementsBoundByIndex
    let clear = viewport.buttons.matching(NSPredicate(format: "label == %@", "清除")).allElementsBoundByIndex
    guard minutes.count == 4, clear.count == 4 else {
        XCTFail("Require exactly four actual minute labels and four real Clear controls, without selecting an arbitrary action")
        throw JourneyError.prerequisite
    }
    var values: [String: Int] = [:]
    var clearForTXT: XCUIElement?
    var rows: [[String: Any]] = []
    for (index, heading) in titles.enumerated() {
        let upper = index + 1 < titles.count ? titles[index + 1].frame.minY : viewport.frame.maxY
        let rowMinutes = minutes.filter { $0.frame.midY >= heading.frame.maxY - 1 && $0.frame.midY < upper }
        let rowClear = clear.filter { $0.frame.midY >= heading.frame.minY && $0.frame.midY < upper }
        guard rowMinutes.count == 1, rowClear.count == 1,
              rowMinutes[0].isHittable, rowClear[0].isHittable,
              rowMinutes[0].frame.maxY <= viewport.frame.maxY + 1,
              let value = Int(rowMinutes[0].label.replacingOccurrences(of: " 分钟", with: "")), value > 0 else {
            XCTFail("Pair the actual title, minutes and Clear only within the same visible row band")
            throw JourneyError.prerequisite
        }
        values[heading.label] = value
        if heading.label == title { clearForTXT = rowClear[0] }
        rows.append(["bookName": heading.label, "minutesLabel": rowMinutes[0].label,
                     "titleFrame": NSCoder.string(for: heading.frame), "minutesFrame": NSCoder.string(for: rowMinutes[0].frame),
                     "clearFrame": NSCoder.string(for: rowClear[0].frame)])
    }
    guard values.count == 4, let clearForTXT else { throw JourneyError.prerequisite }
    let sum = values.values.reduce(0, +)
    XCTAssertGreaterThanOrEqual(totalMinutes, sum,
        "Core floors the total after summing milliseconds, separately from each book's displayed floor")
    XCTAssertLessThanOrEqual(totalMinutes, sum + names.count - 1,
        "Four per-book minute floors can differ from the real aggregate by at most three minutes")
    let facts: [String: Any] = ["stage": stage, "totalLabel": totalLabel, "minutesByName": values,
                              "viewportFrame": NSCoder.string(for: viewport.frame), "rows": rows]
    let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: facts, options: [.prettyPrinted, .sortedKeys]), uniformTypeIdentifier: "public.json")
    attachment.name = "reading-records-\(stage)-actual-ui-values"
    attachment.lifetime = .keepAlways; add(attachment)
    evidence(app, "reading-records-\(stage)-actual-four-rows")
    return ReadingRecordsUISnapshot(minutesByName: values, totalMinutes: totalMinutes, clearForTXT: clearForTXT)
}

func openExistingRuleRoundtripBook(_ app: XCUIApplication) throws {
    guard app.buttons["更多书架操作"].waitForExistence(timeout: 20) else { throw JourneyError.prerequisite }
    let book = app.buttons.matching(NSPredicate(format: "identifier == %@", bookID))
    guard book.count == 1, book.element.isEnabled, book.element.isHittable else {
        XCTFail("The existing exact book must already be visible; do not change filters, import, seek or reset to construct the premise")
        throw JourneyError.prerequisite
    }
    book.element.tap()
    guard body(app).waitForExistence(timeout: 30) else { throw JourneyError.prerequisite }
}
func requireEmptyRuleRoundtripDraft(_ app: XCUIApplication) throws {
    for semantic in ["规则名称", "匹配内容", "替换为", "规则分组", "排除范围", "作用范围，留空为全部"] {
        let field = textInput(semantic, app: app); reveal(field, towardBottom: true, app: app)
        guard field.exists, isEmpty(field) else {
            XCTFail("An existing nonempty draft is preserved; no save, new-draft replacement or replay is authorized")
            throw JourneyError.prerequisite
        }
    }
    let first = textInput("规则名称", app: app); reveal(first, towardBottom: false, app: app)
    guard app.staticTexts["新替换规则"].exists, !app.staticTexts["编辑替换规则"].exists,
          textInput("执行顺序", app: app).value as? String == "0",
          (textInput("匹配超时（毫秒）", app: app).value as? String)?.replacingOccurrences(of: ",", with: "") == "3000" else {
        throw JourneyError.prerequisite
    }
    for (name, value) in [("正则表达式", "1"), ("作用于正文", "1"), ("作用于标题", "0"), ("作用于书源", "0"), ("启用此规则", "1")] {
        let control = app.switches[name]; reveal(control, towardBottom: true, app: app)
        guard control.value as? String == value else { throw JourneyError.prerequisite }
    }
}
func recordRuleRoundtripIntent(_ stage: String, name: String, ruleID: String?, app: XCUIApplication) {
    let value = XCTAttachment(string: "stage=\(stage)\nat=\(Date().timeIntervalSince1970)\nownedName=\(name)\nactualCoreRuleID=\(ruleID ?? "not-yet-returned")\nbookAX=\(bookID)\nExternal original ACK/journal audit is mandatory. This stage/name is not an operation UUID. No fresh list or enabled button proves an original write terminal.")
    value.name = "real-rule-roundtrip-intent-" + stage; value.lifetime = .keepAlways; add(value)
    evidence(app, "real-rule-roundtrip-" + stage)
}
func explicitRuleRoundtripReprocess(_ app: XCUIApplication, stage: String, name: String, ruleID: String) throws {
    let action = app.buttons["按已保存规则重新处理本书"]
    reveal(action, towardBottom: false, app: app)
    guard action.isEnabled, action.isHittable else { throw JourneyError.prerequisite }
    recordRuleRoundtripIntent(stage, name: name, ruleID: ruleID, app: app)
    action.tap()
    let alert = app.alerts["按已保存规则重新处理？"]
    guard alert.waitForExistence(timeout: 5), alert.buttons["重新处理"].isHittable else { throw JourneyError.prerequisite }
    alert.buttons["重新处理"].tap() // One original action; no retry.
    waitUntil("Explicit reprocess must replace the old reader controls through its completed new-session adoption", timeout: 180) {
        self.body(app).exists && !app.buttons["control-grabber"].exists && !alert.exists
    }
    guard body(app).exists, !app.buttons["control-grabber"].exists, !alert.exists else {
        XCTFail("Reprocess did not complete; preserve the original UUID and journal")
        throw JourneyError.prerequisite
    }
}
func recordRuleRoundtripHeader(_ app: XCUIApplication, stage: String, expectedChapter: UInt32? = nil) throws {
    // A fresh query after every successful reprocess; never reuse an old
    // session's XCUIElement, chapter index, body/version or footer assertion.
    openModule("home", app: app)
    let header = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "reading-book:local|" + String(bookID.dropFirst("book-".count))))
    let chapter = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH 'reading-chapter:'"))
    guard header.count == 1, header.element.label == title, chapter.count == 1,
          let actualIndex = UInt32(chapter.element.identifier.dropFirst("reading-chapter:".count)) else {
        throw JourneyError.prerequisite
    }
    if let expectedChapter { guard actualIndex == expectedChapter else { throw JourneyError.prerequisite } }
    let value = XCTAttachment(string: "stage=\(stage)\nbookAX=\(header.element.identifier)\nchapterAX=\(chapter.element.identifier)\nchapterLabel=\(chapter.element.label)\nActual public identity only; Root binds the resulting Core progress/body/processing scope and original terminal separately.")
    value.name = "real-rule-roundtrip-actual-session-" + stage; value.lifetime = .keepAlways; add(value)
    evidence(app, "real-rule-roundtrip-actual-session-" + stage)
}
func captureRuleRoundtripPaper(_ app: XCUIApplication, present: String, absent: String, stage: String) throws {
    var accepted: Screen?
    var observedFooter: String?
    waitUntil("The actual current paper consumes the exact original/changed literal: " + stage, timeout: 30) {
        let paper = app.textViews.matching(NSPredicate(format: "identifier == 'reading-body'"))
        let footer = app.staticTexts.matching(NSPredicate(format: "identifier == 'reading-progress'"))
        guard paper.count == 1, paper.element.isHittable, footer.count == 1 else { return false }
        let before = footer.element.label
        guard let capture = try? self.screen(app), footer.element.label == before else { return false }
        let text = self.normalized(capture.text)
        guard text.contains(self.normalized(present)), !text.contains(self.normalized(absent)) else { return false }
        accepted = capture; observedFooter = before
        return true
    }
    let capture = try XCTUnwrap(accepted)
    let text = normalized(capture.text)
    XCTAssertTrue(text.contains(normalized(present))); XCTAssertFalse(text.contains(normalized(absent)))
    let image = XCTAttachment(image: UIImage(cgImage: capture.image))
    image.name = "real-rule-roundtrip-paper-" + stage; image.lifetime = .keepAlways; add(image)
    let lines = XCTAttachment(string: "stage=\(stage)\nactualStableFooter=\(observedFooter ?? "missing")\n" + capture.lines.map(\.text).joined(separator: "\n"))
    lines.name = "real-rule-roundtrip-OCR-" + stage; lines.lifetime = .keepAlways; add(lines)
}
struct RealRuleRoundtripProof: Decodable {
    let version: Int; let purpose: String; let targetUDID: String
    let bookId: String; let chapterIndex: UInt32; let retainedOriginalSHA256: String
    let hostLibraryIdentitySHA256: String; let draftSHA256: String
    let editingReplaceID: Int64?; let cleanReplacementDraftConfirmed: Bool
    let pattern: String; let replacement: String; let includeScope: String; let excludeScope: String
    let isRegex: Bool; let enabled: Bool
    let scopeContent: Bool; let scopeTitle: Bool; let scopeSource: Bool
    let allScopeOccurrencesAudited: Bool; let allAffectedProtectedBodiesAudited: Bool
    let matchedBookIdentities: [String]
    let eligibilityAuditSHA256: String; let coreCloneAuditSHA256: String
    let visibleCaptureOCRSHA256: String; let visibleCaptureImageSHA256: String
    let rootFinalSaveAdmissionConfirmed: Bool
}
func realRuleRoundtripProof() throws -> RealRuleRoundtripProof {
    let env = ProcessInfo.processInfo.environment
    guard let raw = env["READER_RULE_SLICE_PROOF_JSON"], raw.utf8.count <= 32 * 1024,
          let expected = env["READER_RULE_SLICE_PROOF_SHA256"],
          expected.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil,
          ruleRoundtripSHA(Data(raw.utf8)) == expected else {
        XCTFail("Root must first review the fresh full-scope clone and protected-position gate, then bind the exact approved new intent in the Runner only")
        throw JourneyError.prerequisite
    }
    let proof = try JSONDecoder().decode(RealRuleRoundtripProof.self, from: Data(raw.utf8))
    guard proof.version == 3, proof.purpose == "root-reviewed-new-real-txt-rule-roundtrip",
          proof.targetUDID == "EEA74BB1-5DFA-479A-ACAA-460503AD0F6B",
          env["SIMULATOR_UDID"] == proof.targetUDID,
          env["READER_TOOLS_PRIOR_OWNED_DRAFT_NAME"] == nil,
          proof.bookId == String(bookID.dropFirst("book-".count)),
          proof.retainedOriginalSHA256 == "aac01dbeb5e10710ee802466f077889f5b83d27db70a69e68a33af9ac51658a5",
          proof.pattern == "斟酌用词", proof.replacement == "推敲用词",
          proof.pattern.unicodeScalars.count == 4, proof.replacement.unicodeScalars.count == 4,
          proof.includeScope == title, proof.excludeScope.isEmpty, !proof.isRegex, proof.enabled,
          proof.scopeContent, !proof.scopeTitle, !proof.scopeSource,
          proof.editingReplaceID == nil, proof.cleanReplacementDraftConfirmed,
          proof.allScopeOccurrencesAudited, proof.allAffectedProtectedBodiesAudited,
          proof.rootFinalSaveAdmissionConfirmed,
          proof.matchedBookIdentities == ["local|" + proof.bookId],
          [proof.hostLibraryIdentitySHA256, proof.draftSHA256, proof.eligibilityAuditSHA256,
           proof.coreCloneAuditSHA256, proof.visibleCaptureOCRSHA256, proof.visibleCaptureImageSHA256]
            .allSatisfy({ $0.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil }) else {
        throw JourneyError.prerequisite
    }
    let binding = XCTAttachment(string: raw + "\nPROOF_SHA256=" + expected)
    binding.name = "real-rule-roundtrip-root-final-admission-not-original-write-ack"
    binding.lifetime = .keepAlways; add(binding)
    return proof
}
func ruleRoundtripSHA(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}


/// Current native paper only. No import, rule/draft form, seek, chapter
/// action, display preference, Core injection or reprocess is requested.
func testExistingRealTXTVisibleLiteralCaptureAndNormalExitWithoutRuleMutation() throws {
    let environment = ProcessInfo.processInfo.environment
    guard let json = environment["READER_TXT_VISIBLE_CAPTURE_PREFLIGHT_JSON"],
          let expectedSHA = environment["READER_TXT_VISIBLE_CAPTURE_PREFLIGHT_SHA256"],
          expectedSHA.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil,
          SHA256.hash(data: Data(json.utf8)).map({ String(format: "%02x", $0) }).joined() == expectedSHA,
          let proof = try? JSONDecoder().decode(TXTVisibleCapturePrerequisite.self, from: Data(json.utf8)),
          proof.schemaVersion == 1, proof.purpose == "existing-real-txt-visible-literal-capture-only",
          proof.targetUDID == "EEA74BB1-5DFA-479A-ACAA-460503AD0F6B",
          proof.sourceId == "local", proof.bookId == String(bookID.dropFirst("book-".count)),
          proof.originalSHA256 == "aac01dbeb5e10710ee802466f077889f5b83d27db70a69e68a33af9ac51658a5",
          proof.capturedAfterInstallBeforeLaunch, UUID(uuidString: proof.captureID) != nil,
          !proof.capturedAt.isEmpty, proof.processedScalarCount > 0,
          proof.chapterOffset <= proof.processedScalarCount,
          [proof.bodyVersion, proof.processingVersion, proof.libraryIdentitySHA256, proof.basisSHA256]
            .allSatisfy({ $0.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil }) else {
        XCTFail("Root must bind fresh actual post-install/pre-launch original progress, persisted Core processed scalar count, versions, library and true TXT SHA; never reuse the old3752 observation")
        throw JourneyError.prerequisite
    }
    if let actualUDID = environment["SIMULATOR_UDID"] { XCTAssertEqual(actualUDID, proof.targetUDID) }
    let binding = XCTAttachment(string: json + "\nPREFLIGHT_SHA256=" + expectedSHA)
    binding.name = "real-txt-visible-capture-original-readonly-basis-not-write-ack"
    binding.lifetime = .keepAlways; add(binding)
    let app = XCUIApplication(); app.launch()
    var returnedToShelf = false
    var terminated = false
    defer {
        if !returnedToShelf {
            evidence(app, "real-txt-visible-capture-failed-before-normal-return")
            let failure = XCTAttachment(string: app.debugDescription)
            failure.name = "real-txt-visible-capture-failed-actual-AX"; failure.lifetime = .keepAlways; add(failure)
        }
        // Failure is retained. Do not retry a tap, navigate another book,
        // discard a draft, or assert that an unobserved close completed.
        if !terminated {
            if app.state == .runningForeground { XCUIDevice.shared.press(.home) }
            if app.state != .notRunning { app.terminate() }
        }
    }
    let shelf = app.buttons["更多书架操作"]
    XCTAssertTrue(shelf.waitForExistence(timeout: 20)); XCTAssertTrue(shelf.isHittable)
    let exactBook = app.buttons.matching(NSPredicate(format: "identifier == %@", bookID))
    XCTAssertTrue(exactBook.firstMatch.waitForExistence(timeout: 20)); XCTAssertEqual(exactBook.count, 1)
    guard exactBook.element.isHittable, exactBook.element.isEnabled else {
        XCTFail("The already present exact original must be normally visible under the actual shelf state; do not clear a filter/group, import a substitute, or force-tap")
        throw JourneyError.prerequisite
    }
    evidence(app, "real-txt-visible-capture-existing-original-before-open")
    exactBook.element.tap()
    XCTAssertTrue(body(app).waitForExistence(timeout: 30))
    openModule("home", app: app)
    let expectedBookAX = "reading-book:" + proof.sourceId + "|" + proof.bookId
    let header = app.staticTexts.matching(NSPredicate(format: "identifier == %@", expectedBookAX))
    let chapter = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH 'reading-chapter:'"))
    XCTAssertTrue(header.firstMatch.waitForExistence(timeout: 5)); XCTAssertEqual(header.count, 1)
    XCTAssertEqual(chapter.count, 1)
    XCTAssertEqual(chapter.element.identifier, "reading-chapter:\(proof.chapterIndex)")
    XCTAssertEqual(header.element.label, title)
    let rect: (CGRect) -> [String: Double] = { ["x": Double($0.minX), "y": Double($0.minY), "width": Double($0.width), "height": Double($0.height)] }
    let publicSession: [String: Any] = ["bookAX": header.element.identifier, "bookLabel": header.element.label,
        "bookFrame": rect(header.element.frame), "chapterAX": chapter.element.identifier,
        "chapterLabel": chapter.element.label, "chapterFrame": rect(chapter.element.frame),
        "modelSessionUUIDExposedByAX": false,
        "boundary": "Actual public book/chapter/body/progress identity tuple, not an invented ReaderActiveSession UUID or UI bodyVersion observation"]
    evidence(app, "real-txt-visible-capture-actual-public-session-header")
    hideControls(app)
    let paper = app.textViews.matching(NSPredicate(format: "identifier == 'reading-body'"))
    let progress = app.staticTexts.matching(NSPredicate(format: "identifier == 'reading-progress'"))
    waitUntil("Actual single current paper and footer after controls finish dismissing", timeout: 5) {
        paper.count == 1 && paper.element.isHittable && progress.count == 1 && progress.element.exists
    }
    XCTAssertEqual(paper.count, 1); XCTAssertTrue(paper.element.isHittable)
    XCTAssertEqual(progress.count, 1)
    let expectedPercent = Int(Double(proof.chapterOffset) / Double(proof.processedScalarCount) * 100)
    XCTAssertEqual(progress.element.label, "\(expectedPercent)%", "Bind the actual fresh processed scalar basis; never treat a percent as a scalar/second or guess from raw TXT length")
    let progressBefore = progress.element.label
    let capture = try screen(app)
    guard capture.lines.contains(where: { normalized($0.text).count >= 2 }) else {
        XCTFail("Current real paper has insufficient visible OCR text; preserve the capture premise and do not seek/turn to manufacture a literal")
        throw JourneyError.prerequisite
    }
    XCTAssertEqual(progress.element.label, progressBefore)
    let payload: [String: Any] = ["purpose": "visible-literal-capture-only-not-save-admission",
        "captureID": proof.captureID, "freshOriginalBasisSHA256": proof.basisSHA256,
        "preflightSHA256": expectedSHA, "publicReadingSession": publicSession,
        "bodyAX": paper.element.identifier, "bodyFrame": rect(paper.element.frame),
        "progressAX": progress.element.identifier, "progressLabel": progressBefore, "progressFrame": rect(progress.element.frame),
        "appFrame": rect(app.frame), "actualOCRViewport": rect(capture.viewport), "actualOCRPixelCrop": rect(capture.pixelCrop),
        "imagePixelWidth": capture.image.width, "imagePixelHeight": capture.image.height,
        "lines": capture.lines.map { ["text": $0.text, "normalizedBoxInActualCrop": rect($0.box)] as [String: Any] },
        "noRuleOrDraftOrSeekRequested": true]
    let data = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
    let observation = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
    observation.name = "real-txt-current-paper-original-native-OCR-and-public-session"; observation.lifetime = .keepAlways; add(observation)
    let actualImage = XCTAttachment(image: UIImage(cgImage: capture.image))
    actualImage.name = "real-txt-current-paper-same-OCR-capture"; actualImage.lifetime = .keepAlways; add(actualImage)
    let ax = XCTAttachment(string: app.debugDescription)
    ax.name = "real-txt-current-paper-original-AX"; ax.lifetime = .keepAlways; add(ax)
    leaveReader(app)
    XCTAssertTrue(shelf.isHittable)
    XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "identifier == %@", expectedBookAX)).firstMatch.exists)
    evidence(app, "real-txt-visible-capture-normal-return-to-original-shelf")
    returnedToShelf = true
    XCUIDevice.shared.press(.home)
    app.terminate(); terminated = true
    XCTAssertEqual(app.state, .notRunning)
}

struct TXTVisibleCapturePrerequisite: Decodable {
    let schemaVersion: Int
    let purpose: String
    let targetUDID: String
    let captureID: String
    let capturedAt: String
    let capturedAfterInstallBeforeLaunch: Bool
    let sourceId: String
    let bookId: String
    let originalSHA256: String
    let chapterIndex: UInt32
    let chapterOffset: UInt64
    let processedScalarCount: UInt64
    let bodyVersion: String
    let processingVersion: String
    let libraryIdentitySHA256: String
    let basisSHA256: String
}

/// Root admits the existing real TXT and stopped-library preproof separately.
/// One real TXT search: fixed More, actual appended hit, native body and
/// return. Cursor lifecycle reuses ReaderTextToolsLifecycleTests.
func testExistingRealTXTContentSearchMoreAppendsActualResultsAndRetainsFirstHit() throws {
    let app = XCUIApplication()
    guard !realEpubJourney, app.state == .notRunning,
          bookID == "book-local:aac01dbeb5e10710ee802466f077889f5b83d27db70a69e68a33af9ac51658a5" else {
        XCTFail("Require the existing exact original TXT and Root's stopped-App premise")
        throw JourneyError.prerequisite
    }
    var returnedNormally = false, failureRecorded = false
    var stage = "opening-existing-TXT"
    func recordFailure() {
        guard !failureRecorded else { return }
        failureRecorded = true
        let facts = XCTAttachment(string: "FAILURE_NOT_ACCEPTANCE\nstage=" + stage + "\nOne initial search and at most one More; no import, preference change or scroll-until-footer loop.")
        facts.name = "real-TXT-More-failure-buffered-facts"; facts.lifetime = .keepAlways; add(facts)
        evidence(app, "real-TXT-More-failure-current-screen")
        let ax = XCTAttachment(string: app.debugDescription)
        ax.name = "real-TXT-More-failure-AX"; ax.lifetime = .keepAlways; add(ax)
    }
    defer { if !returnedNormally { recordFailure() } }
    app.launch(); try openExistingRuleRoundtripBook(app)
    openModule("home", app: app)
    let chapter = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH 'reading-chapter:'"))
    XCTAssertEqual(chapter.count, 1)
    let originalChapterID = chapter.element.identifier
    hideControls(app)
    let originalAnchor = try anchor(app, name: "real-TXT-More-original-visible-anchor")
    openTool("正文搜索", app: app)
    let query = app.textFields["content-search-query"]
    replace(query, with: "2") // One actual Return; never tap Search/Stop again.
    let predicate = NSPredicate(format: "identifier BEGINSWITH %@", "content-hit-local|" + String(bookID.dropFirst(5)) + "|")
    let rows = app.scrollViews["content-search-results"].buttons.matching(predicate)
    let count = app.staticTexts["content-search-result-count"]
    func displayedCount() -> Int? { (count.value as? String).flatMap(Int.init) }
    stage = "initial-results"
    waitUntil("The initial real search returns hits and an actual displayed count", timeout: 45) {
        rows.count > 0 && (displayedCount() ?? 0) > 0
            && app.buttons["content-search-submit"].label == "搜索" && !app.keyboards.firstMatch.exists
    }
    XCTAssertEqual(query.value as? String, "2")
    let firstCount = try XCTUnwrap(displayedCount())
    XCTAssertGreaterThan(firstCount, 0); XCTAssertLessThanOrEqual(firstCount, 100)
    let initialIDs = rows.allElementsBoundByIndex.map(\.identifier) // Materialized AX rows only.
    let firstID = rows.element(boundBy: 0).identifier, firstLabel = rows.element(boundBy: 0).label
    evidence(app, "real-TXT-More-initial-results")
    let more = app.buttons["content-search-more"]
    XCTAssertTrue(more.waitForExistence(timeout: 5))
    guard more.isHittable, more.isEnabled, app.frame.contains(more.frame) else {
        recordFailure(); throw JourneyError.prerequisite
    }
    stage = "one-fixed-More"
    more.tap() // No result-list scroll is needed to reach this product action.
    waitUntil("One More appends actual results", timeout: 30) {
        (displayedCount() ?? 0) > firstCount && app.buttons["content-search-submit"].label == "搜索"
    }
    let appendedCount = try XCTUnwrap(displayedCount())
    XCTAssertLessThanOrEqual(appendedCount - firstCount, 100)
    let results = app.scrollViews["content-search-results"]
    func newlyVisibleHit() -> XCUIElement? {
        let viewport = results.frame.intersection(app.frame)
        return rows.allElementsBoundByIndex.first {
            !initialIDs.contains($0.identifier) && $0.isHittable && viewport.contains($0.frame)
        }
    }
    waitUntil("The appended batch exposes a real new hit without another scroll", timeout: 30) { newlyVisibleHit() != nil }
    let hit = try XCTUnwrap(newlyVisibleHit()), hitID = hit.identifier
    let identity = hitID.split(separator: "|", omittingEmptySubsequences: false)
    guard identity.count == 4, identity[0] == "content-hit-local", identity[1] == Substring(bookID.dropFirst(5)),
          let hitChapter = UInt32(identity[2]), let hitOffset = UInt64(identity[3]) else { throw JourneyError.prerequisite }
    let snippet = normalized(try XCTUnwrap(hit.staticTexts.allElementsBoundByIndex.last).label)
    XCTAssertGreaterThanOrEqual(snippet.count, 12)
    evidence(app, "real-TXT-More-appended-hit-visible")
    stage = "appended-hit-to-body"
    hit.tap()
    waitUntil("The actual hit's canonical chapter becomes current", timeout: 25) {
        chapter.count == 1 && chapter.element.identifier == "reading-chapter:\(hitChapter)"
    }
    hideControls(app)
    waitUntil("Native body displays context from that actual hit snippet", timeout: 25) {
        guard let capture = try? self.screen(app) else { return false }
        let visible = self.normalized(capture.text)
        return snippet.indices.contains { start in
            let fragment = String(snippet[start...].prefix(12))
            return fragment.count == 12 && visible.contains(fragment)
        }
    }
    XCTAssertFalse(normalized(try screen(app).text).contains(originalAnchor), "The new hit must leave the original visible passage")
    evidence(app, "real-TXT-More-actual-hit-body")
    // Reopen the existing search without submitting another query. Its
    // retained rows naturally start at the top of the new presentation.
    stage = "retained-first-hit-and-return"
    openTool("正文搜索", app: app)
    XCTAssertEqual(query.value as? String, "2"); XCTAssertEqual(displayedCount(), appendedCount)
    let first = app.buttons[firstID]
    XCTAssertTrue(first.waitForExistence(timeout: 5)); XCTAssertTrue(first.isHittable)
    XCTAssertEqual(first.label, firstLabel, "The original first hit survives More and the body visit")
    let back = app.buttons["返回搜索前的位置"]
    XCTAssertTrue(back.waitForExistence(timeout: 5)); XCTAssertTrue(back.isHittable); back.tap()
    waitUntil("Return restores the original canonical chapter", timeout: 25) {
        chapter.count == 1 && chapter.element.identifier == originalChapterID
    }
    hideControls(app)
    try assertVisible(originalAnchor, app: app, name: "real-TXT-More-returned-original-visible-position")
    let facts = XCTAttachment(string: "firstDisplayedCount=\(firstCount)\nafterMoreDisplayedCount=\(appendedCount)\nfirstHitID=\(firstID)\nappendedVisibleHitID=\(hitID)\nhitChapter=\(hitChapter)\nhitScalarOffset=\(hitOffset)\nMoreTaps=1\nInitial AX IDs are materialized rows only; no all-page unique-ID or durable-cursor claim. Original first hit and original visible reader passage were restored through the native UI.")
    facts.name = "real-TXT-More-observed-identity-boundary"; facts.lifetime = .keepAlways; add(facts)
    leaveReader(app); returnedNormally = true
}

func testOriginalTXTSearchNativeCopyHighlightPreviewAndAutomaticPageConsumer() throws {
    let app = XCUIApplication(); app.launch()
    try importAndOpenOriginal(app)
    let originalDisplay = try configureDisplay(app)
    displayRestored = false
    addTeardownBlock {
        guard !self.displayRestored else { return }
        if app.state != .runningForeground { app.activate() }
        try self.restoreDisplay(originalDisplay, app: app)
        self.displayRestored = true
    }
    selectDayPaperForPaint(app)

    // Derive a real search needle from a different Core-backed chapter.
    // No fixture phrase, guessed title offset or synthetic progress is used.
    chooseChapter(2, seekStart: true, app: app)
    let chapterTwo = try screen(app)
    let needleLine = try XCTUnwrap(chapterTwo.lines.dropFirst().first { $0.text.count >= 14 })
    let needle = String(needleLine.text.prefix(10))
    XCTAssertGreaterThanOrEqual(needle.unicodeScalars.count, 8)
    chooseChapter(1, seekStart: true, app: app)
    let first = try anchor(app, name: "tools-real-txt-original-chapter1-start")
    try turn(app, awayFrom: first)
    let searchOrigin = try anchor(app, name: "tools-search-original-visible-position")
    openTool("正文搜索", app: app)
    replace(app.textFields["content-search-query"], with: needle)
    // Return submits this real field via onSubmit. Tapping the same
    // submit/stop button again while it runs would cancel the search.
    let hits = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'content-hit-'"))
    waitUntil("A real Core text search must return the actual chapter-2 needle", timeout: 45) {
        hits.count > 0 && !app.staticTexts["正在搜索正文"].exists
    }
    let hit = hits.matching(NSPredicate(format: "label CONTAINS %@", needle)).firstMatch
    XCTAssertTrue(hit.waitForExistence(timeout: 10), app.debugDescription)
    evidence(app, "tools-real-core-search-hit"); hit.tap()
    hideControls(app)
    try assertVisible(normalized(needle), app: app, name: "tools-real-search-hit-visible-quote")
    XCTAssertFalse(normalized(try screen(app).text).contains(searchOrigin), "Hit navigation must actually leave the original passage")
    assertChapter(2, app: app)
    openTool("正文搜索", app: app)
    let back = app.buttons["返回搜索前的位置"]
    XCTAssertTrue(back.waitForExistence(timeout: 5)); back.tap()
    hideControls(app)
    try assertVisible(searchOrigin, app: app, name: "tools-search-return-original-visible-position")
    assertChapter(1, app: app)

    // Copy through the system menu, then paste through the App's own note
    // field. A second actual selection must equal that copied text exactly.
    chooseChapter(1, seekStart: true, app: app)
    let native = try unpaintedNativeSelection(app)
    let beforeSelection = native.before, prose = native.line
    let selectionText = native.text
    XCTAssertEqual(app.staticTexts["annotation-selected-text"].label, selectionText)
    let note = textInput("annotation-note", app: app)
    XCTAssertTrue(note.waitForExistence(timeout: 5))
    XCTAssertTrue(isEmpty(note), "An existing note draft is preserved; this test may not overwrite it")
    note.tap(); note.press(forDuration: 0.8)
    try menuAction(["粘贴", "Paste"], app: app).tap()
    waitUntil("The system clipboard must paste the same actual native selection", timeout: 5) {
        note.value as? String == selectionText
    }
    XCTAssertEqual(note.value as? String, selectionText)
    let ownedNote = "原生工具旅程-" + UUID().uuidString
    note.typeText(" · " + ownedNote)
    // The notes form itself is not a ScrollView. Use its existing
    // single-line search input's native Return to leave multiline editing.
    let noteQuery = app.textFields["搜索笔记"]
    XCTAssertTrue(noteQuery.isHittable); noteQuery.tap(); noteQuery.typeText("\n")
    waitUntil("Native multiline note keyboard dismissed", timeout: 5) { !app.keyboards.firstMatch.exists }
    let selectedCrop = native.crop
    let context = try beforeSelection.context(startingAt: selectionText, in: prose, count: 20)
    let beforeBackground = native.background
    let saveNote = app.buttons["save-annotation"]
    reveal(saveNote, towardBottom: false, app: app); saveNote.tap()
    XCTAssertTrue(noteQuery.waitForExistence(timeout: 5)); replace(noteQuery, with: ownedNote)
    let annotations = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'annotation-' AND label CONTAINS %@", ownedNote))
    waitUntil("Exactly one owned Core annotation must be saved", timeout: 25) { annotations.count == 1 }
    let annotationID = annotations.firstMatch.identifier
    XCTAssertTrue(annotations.firstMatch.label.contains(selectionText))
    evidence(app, "tools-original-native-copy-and-saved-core-note")
    let ownership = XCTAttachment(string: "book=\(bookID)\nannotation=\(annotationID)\nnote=\(ownedNote)\nselected=\(selectionText)")
    ownership.name = "tools-owned-annotation-receipt-visible-identity"; ownership.lifetime = .keepAlways; add(ownership)
    hideControls(app)
    // A plain tap lets UIKit dismiss its selection handles; the saved
    // attributed highlight must survive independently of native selection.
    body(app).coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.88)).tap()
    if app.buttons["control-grabber"].isHittable { hideControls(app) }
    let noteAnchor = try anchor(app, name: "tools-annotated-original-visible-passage")
    leaveReader(app); app.terminate(); app.launch(); openBook(app)
    try assertVisible(noteAnchor, app: app, name: "tools-note-cold-reopened-original-passage")
    let coldPaint = try screen(app)
    let coldLine = try XCTUnwrap(coldPaint.lines.first { normalized($0.text) == normalized(prose.text) })
    let highlightedCrop = try coldPaint.wordImage(selectionText, in: coldLine)
    try assertPaintedHighlight(highlightedCrop, baseline: selectedCrop, against: beforeBackground)
    let paint = XCTAttachment(image: UIImage(cgImage: highlightedCrop))
    paint.name = "tools-cold-native-attributed-highlight-with-no-active-selection"; paint.lifetime = .keepAlways; add(paint)
    openTool("高亮与笔记", app: app)
    replace(app.textFields["搜索笔记"], with: ownedNote)
    let restoredNote = app.buttons[annotationID]
    XCTAssertTrue(restoredNote.waitForExistence(timeout: 25))
    XCTAssertTrue(restoredNote.label.contains(ownedNote) && restoredNote.label.contains(selectionText))
    restoredNote.tap(); hideControls(app)
    try assertVisible(context, app: app, name: "tools-persisted-note-jump-real-original-context")

    // Preview an owned literal rule and remove that exact Core rule before
    // any further chapter navigation. No reprocess is requested. Core scope
    // tokens match book name / origin (not book ID), hence the real title.
    chooseChapter(1, seekStart: true, app: app)
    try previewAndRemoveOwnedRule(selectionText, app: app)

    // Two separately observed new passages require the first native page
    // completion to be consumed before another request can be scheduled.
    chooseChapter(1, seekStart: true, app: app)
    try automaticPageConsumers(app)
    try restoreDisplay(originalDisplay, app: app)
    displayRestored = true
    leaveReader(app)
}

/// The earlier exact native journey already proved search/copy/notes and
/// cold painting. Exercise its remaining real consumers without repeating
/// those mutations or creating another annotation.
func testExistingRealTXTReplacementAndAutomaticPagingAfterPriorNoteJourney() throws {
    guard ProcessInfo.processInfo.environment["READER_TOOLS_PRIOR_ORIGINAL_PAPER"] == "夜间" else {
        XCTFail("Root must bind the prior failed cleanup's actual original Night choice in the Runner only")
        throw JourneyError.prerequisite
    }
    let app = XCUIApplication(); app.launch(); openBook(app)
    // Restore only the paper this owned earlier measurement changed. Do
    // not overwrite an intervening selection of a different paper.
    openModule("appearance", app: app)
    let day = app.buttons["日间"], night = app.buttons["夜间"]
    reveal(night, towardBottom: false, app: app)
    guard day.isSelected || night.isSelected else {
        XCTFail("Preserve any intervening unowned paper selection")
        throw JourneyError.prerequisite
    }
    night.tap(); XCTAssertTrue(night.isSelected)
    evidence(app, "tools-prior-original-night-restored-through-native-control")
    hideControls(app)
    let originalDisplay = try configureDisplay(app)
    displayRestored = false
    addTeardownBlock {
        guard !self.displayRestored else { return }
        if app.state != .runningForeground { app.activate() }
        try self.restoreDisplay(originalDisplay, app: app)
        self.displayRestored = true
    }
    chooseChapter(1, seekStart: true, app: app)
    // This remaining consumer previews Core's bounded body with its title
    // removed. Use that real displayed preview as the rule's input sample.
    try previewAndRemoveOwnedRule(nil, app: app)
    chooseChapter(1, seekStart: true, app: app)
    try automaticPageConsumers(app)
    try restoreDisplay(originalDisplay, app: app); displayRestored = true
    leaveReader(app)
}

/// The existing rejected replacement draft is unrelated to the native
/// scheduler. Do not visit its form, replay its Save, or discard its data.
func testExistingRealTXTAutomaticPageConsumersAndBackgroundPauseWithoutRuleMutation() throws {
    let recovery = try originalAutomaticSpeedRecoveryProof()
    let app = XCUIApplication(); app.launch(); openBook(app)
    if let recovery { try restorePriorAutomaticSpeed(recovery, app: app) }
    let originalDisplay = try configureDisplay(app)
    displayRestored = false
    addTeardownBlock {
        guard !self.displayRestored else { return }
        if app.state != .runningForeground { app.activate() }
        try self.restoreDisplay(originalDisplay, app: app)
        self.displayRestored = true
    }
    chooseChapter(1, seekStart: true, app: app)
    try automaticPageConsumers(app, verifyBackgroundPause: true)
    try restoreDisplay(originalDisplay, app: app); displayRestored = true
    leaveReader(app)
}

/// Complete only Auto5's remaining display readback and normal exit. Its
/// original whole-method failure and completed automatic consumers remain
/// separate evidence; this method never starts another automatic session.
func testOriginalAuto5DisplayValuesAndNormalExitWithoutReplayingConsumers() throws {
    let environment = ProcessInfo.processInfo.environment
    guard let proofSHA = environment["READER_AUTO5_DISPLAY_RECOVERY_PROOF_SHA256"],
          proofSHA.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil,
          let json = environment["READER_AUTO5_ORIGINAL_DISPLAY_JSON"],
          let original = try? JSONDecoder().decode(AutomaticDisplayRecoveryTuple.self, from: Data(json.utf8)),
          original.mode == "分页", original.transition == "滑动", original.selectable == "1", original.paper == "夜间" else {
        XCTFail("Root must bind Auto5's original video/source/product/exit and exact original display tuple to the same owned library; never adopt current values as before")
        throw JourneyError.prerequisite
    }
    let proof = XCTAttachment(string: "externalEvidenceProofSHA256=\(proofSHA)\noriginalRun=compact-automatic-page-5\nbook=\(bookID)\noriginalMode=\(original.mode)\noriginalTransition=\(original.transition)\noriginalSelectable=\(original.selectable)\noriginalPaper=\(original.paper)\nproofRole=private evidence binding, not a Core operation UUID")
    proof.name = "auto5-original-display-evidence-binding"; proof.lifetime = .keepAlways; add(proof)
    let app = XCUIApplication(); app.launch(); openBook(app)
    openModule("appearance", app: app)
    let header = app.staticTexts["reading-book:local|" + String(bookID.dropFirst("book-".count))]
    guard header.exists, header.label == title else {
        XCTFail("Do not verify or restore another book's display")
        throw JourneyError.prerequisite
    }
    let paper = try originalPaperControl(original.paper, app: app)
    XCTAssertTrue(paper.isSelected, "Auto5 never changed paper; preserve any unowned different selection instead of overwriting it")
    evidence(app, "auto5-original-night-paper-selected-through-real-heading")
    let mode = app.buttons["reading-page-mode"]
    reveal(mode, towardBottom: true, app: app)
    XCTAssertEqual(try menuValue(mode, choices: ["滚动", "分页"]), original.mode)
    let transition = app.buttons["reading-page-transition"]
    reveal(transition, towardBottom: true, app: app)
    XCTAssertEqual(try menuValue(transition, choices: ["仿真", "覆盖", "滑动", "无动画"]), original.transition)
    evidence(app, "auto5-original-page-mode-and-transition-readback")
    let selectable = app.switches["长按选择文本"]
    reveal(selectable, towardBottom: true, app: app)
    XCTAssertEqual(selectable.value as? String, original.selectable)
    evidence(app, "auto5-original-text-selection-readback")
    hideControls(app); leaveReader(app)
    evidence(app, "auto5-original-display-readback-and-normal-exit-completed")
}

/// Diagnose physical input separately from XCTest's AX hittability.
/// Historical failures remain; consumers still require actual Core results.
/// This method makes one read-only preview touch and never creates a rule.
func testDiagnosticOriginalTXTVisiblePreviewSingleNativeTouchWithoutRuleMutation() throws {
    let app = XCUIApplication(); app.launch(); openBook(app)
    openTool("替换、字典与目录规则", app: app)
    let viewport = try tapSavedReplacementPreviewOnce(app, evidenceName: "tools-preview-single-physical-touch-diagnostic")
    let before = app.staticTexts["replacement-preview-before"]
    let deadline = Date().addingTimeInterval(30)
    while Date() < deadline && !(before.exists && before.isHittable) {
        let high = coordinate(CGPoint(x: viewport.midX, y: viewport.minY + 30), app: app)
        let low = coordinate(CGPoint(x: viewport.midX, y: viewport.maxY - 30), app: app)
        low.press(forDuration: 0.05, thenDragTo: high)
    }
    evidence(app, "tools-preview-after-one-diagnostic-touch")
    XCTAssertTrue(before.exists && before.isHittable && !before.label.isEmpty,
                  "Only an actual visible Core preview result can establish that this single physical touch reached its consumer")
    leaveReader(app)
}

}
