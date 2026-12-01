import XCTest
import UIKit
import CryptoKit

extension ReaderOnlineJourneyTests {
func testRealSourceFileSearchAdmissionReadingReturnAndColdShelfReopen() throws {
    let app = XCUIApplication()
    app.launch()
    let shelfMenu = app.buttons["更多书架操作"]
    XCTAssertTrue(shelfMenu.waitForExistence(timeout: 20), app.debugDescription)
    shelfMenu.tap()
    let online = app.buttons["搜索与书源"]
    XCTAssertTrue(online.waitForExistence(timeout: 5), app.debugDescription)
    online.tap()
    let openSources = app.buttons["online-open-sources"]
    XCTAssertTrue(openSources.waitForExistence(timeout: 10), app.debugDescription)
    openSources.tap()
    let sourceFile = app.buttons["online-source-file"]
    XCTAssertTrue(sourceFile.waitForExistence(timeout: 10), app.debugDescription)
    sourceFile.tap()
    selectProvisionedSourcePackage(in: app)

    let save = app.buttons["online-source-save"]
    XCTAssertTrue(save.waitForExistence(timeout: 15), app.debugDescription)
    let draft = app.textViews["online-source-draft"]
    XCTAssertTrue(draft.waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertFalse((draft.value as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   "The actual system-picked source package must populate the editor")
    waitFor(save, timeout: 10, message: "The imported package must be saveable") { $0.exists && $0.isEnabled && $0.isHittable }
    save.tap()
    waitFor(save, timeout: 90, message: "Actual Core source import must finish; an open editor is not a saved source") { !$0.exists }
    let storedSource = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "online-source:")).firstMatch
    XCTAssertTrue(storedSource.waitForExistence(timeout: 15), app.debugDescription)
    let closeSources = app.buttons["online-close-sources"]
    XCTAssertTrue(closeSources.waitForExistence(timeout: 5), app.debugDescription)
    closeSources.tap()

    let query = app.textFields["online-search-query"]
    XCTAssertTrue(query.waitForExistence(timeout: 10), app.debugDescription)
    query.tap()
    query.typeText("剑来")
    let search = app.buttons["online-search-submit"]
    XCTAssertTrue(search.waitForExistence(timeout: 5), app.debugDescription)
    search.tap()
    let candidate = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "online-result:")).firstMatch
    XCTAssertTrue(candidate.waitForExistence(timeout: 180), "A real source must return a candidate. No generated result is accepted.\n" + app.debugDescription)
    let candidateID = String(candidate.identifier.dropFirst("online-result:".count))
    XCTAssertFalse(candidateID.isEmpty)
    let originalResultIdentifier = candidate.identifier
    candidate.tap()
    let selected = app.staticTexts["online-selected:" + candidateID]
    XCTAssertTrue(selected.waitForExistence(timeout: 10), app.debugDescription)
    let detailBook = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "online-detail-book:")).firstMatch
    XCTAssertTrue(detailBook.waitForExistence(timeout: 120), "The selected real source must provide the actual detail and catalog.\n" + app.debugDescription)
    let bookID = String(detailBook.identifier.dropFirst("online-detail-book:".count))
    XCTAssertFalse(bookID.isEmpty)
    XCTAssertTrue(candidateID.hasSuffix("|" + bookID), "Detail must remain bound to the selected candidate's exact book")
    let shelfIdentifier = "book-" + bookID
    let identity = XCTAttachment(string: "source package: Reader-real-sources.json\nquery: 剑来\ncandidate: \(candidateID)\nshelf identifier: \(shelfIdentifier)")
    identity.name = "real-online-selected-identity"; identity.lifetime = .keepAlways; add(identity)

    let addAndRead = app.buttons["online-add-and-read"]
    XCTAssertTrue(addAndRead.waitForExistence(timeout: 10), app.debugDescription)
    waitFor(addAndRead, timeout: 15, message: "The real detail must permit its original admission") { $0.exists && $0.isEnabled }
    for _ in 0..<8 {
        if addAndRead.isHittable { break }
        // The admission action is above the chapter list. If the native
        // scroll view restores a prior offset, reveal that action by
        // moving toward the top instead of pushing it farther away.
        app.scrollViews["online-detail-scroll"].swipeDown()
    }
    if addAndRead.isHittable {
        addAndRead.tap()
    } else {
        // A long native catalog can make XCTest report a visible enabled
        // control as not hittable even though its screen coordinate still
        // receives the real touch. Exercise that same visible control
        // instead of turning a UIAutomation hit-test quirk into a false
        // online-flow failure.
        addAndRead.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }
    let body = app.textViews["reading-body"]
    assertNativeBody(body, in: app, timeout: 180)
    keepScreenshot(app, name: "real-online-first-reading")
    leaveReader(body, in: app)
    XCTAssertTrue(selected.waitForExistence(timeout: 20), "Leaving reading must restore the same selected detail.\n" + app.debugDescription)
    XCTAssertEqual(selected.identifier, "online-selected:" + candidateID)
    XCTAssertTrue(app.staticTexts["online-detail-book:" + bookID].exists)
    let backSearch = app.buttons["online-back-search"]
    XCTAssertTrue(backSearch.waitForExistence(timeout: 10), app.debugDescription)
    backSearch.tap()
    XCTAssertTrue(query.waitForExistence(timeout: 10), app.debugDescription)
    XCTAssertEqual(query.value as? String, "剑来")
    let retainedCandidate = app.buttons[originalResultIdentifier]
    XCTAssertTrue(retainedCandidate.waitForExistence(timeout: 15), "The same real candidate identity must remain in the original search")
    XCTAssertEqual(retainedCandidate.identifier, originalResultIdentifier)
    keepScreenshot(app, name: "real-online-returned-search")

    let closeOnline = app.buttons["online-close-workspace"]
    XCTAssertTrue(closeOnline.waitForExistence(timeout: 5), app.debugDescription)
    closeOnline.tap()
    let shelfBook = app.buttons[shelfIdentifier]
    XCTAssertTrue(shelfBook.waitForExistence(timeout: 20), app.debugDescription)
    XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier == %@", shelfIdentifier)).count, 1,
                   "The exact shelf identifier must be unambiguous")
    // Termination follows the normal reader exit/save barrier above.
    // No app data, sources, cache, or shelf entries are cleared here.
    app.terminate()
    app.launch()
    XCTAssertTrue(shelfBook.waitForExistence(timeout: 25), "Cold startup must retain the actual admitted shelf book.\n" + app.debugDescription)
    XCTAssertEqual(shelfBook.identifier, shelfIdentifier)
    shelfBook.tap()
    assertNativeBody(body, in: app, timeout: 120)
    keepScreenshot(app, name: "real-online-cold-shelf-reading")
    leaveReader(body, in: app)
    XCTAssertTrue(shelfBook.waitForExistence(timeout: 20), app.debugDescription)
}

/// One explicit admission of the already observed real Baidu candidate.
/// Runner-only preproof binds the stopped physical library; it supplies no
/// App state, source definitions, response, URL override or task mutation.
func testPhysicalExistingRealBaiduCandidateAdmissionAndColdShelfRetentionPreservesOriginalBook() throws {
    struct Chapter: Decodable {
        let index: UInt32
        let title: String
        let url: String
    }
    struct Preproof: Decodable {
        let schemaVersion: Int
        let policy: String
        let capturedAtUTC: String
        let targetUDID: String
        let bundleID: String
        let snapshotSHA256: String
        let protectedSHA256: [String: String]
        let sourceId: String
        let sourceEnabled: Bool
        let bookId: String
        let title: String
        let chapters: [Chapter]
        let cachedIndexes: [UInt32]
        let taskCount: Int
        let inShelf: Bool
        let hasReadingProgress: Bool
        let originalSourceId: String
        let originalBookId: String
        let originalTitle: String
        let originalChapterIndex: UInt32
        let originalShelfBookIds: [String]
        let originalCompletedTaskCount: Int
        let originalFailedTaskCount: Int
        let originalPhysicalBodyCount: Int
        let pendingOperationCount: Int
    }
#if targetEnvironment(simulator)
    XCTFail("This admission requires the original physical iPhone free-bundle library")
    throw SourceToolsFailure.prerequisite
#endif
    let environment = ProcessInfo.processInfo.environment
    let raw = try XCTUnwrap(environment["READER_PHYSICAL_ADMISSION_PREPROOF_JSON"])
    let expectedSHA = try XCTUnwrap(environment["READER_PHYSICAL_ADMISSION_PREPROOF_SHA256"])
    let snapshotSHA = try XCTUnwrap(environment["READER_PHYSICAL_ADMISSION_SNAPSHOT_SHA256"])
    let target = try XCTUnwrap(environment["READER_PHYSICAL_TARGET_UDID"])
    let sourceID = "https://dushu.baidu.com/"
    let bookID = "https://boxnovel.baidu.com/boxnovel/wiseapi/chapterList?bookid=4345127024&pageNum=1&order=asc&site="
    let title = "等到鸢尾纯白"
    let originalBookID = "https://boxnovel.baidu.com/boxnovel/wiseapi/chapterList?bookid=4305547728&pageNum=1&order=asc&site="
    let bytes = Data(raw.utf8)
    func isSHA(_ value: String) -> Bool {
        value.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil
    }
    try sourceToolsRequire(bytes.count <= 32 * 1024 && isSHA(expectedSHA)
        && SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() == expectedSHA,
        "Bind the exact external physical admission preproof before launching the App", app: nil)
    let proof = try JSONDecoder().decode(Preproof.self, from: bytes)
    let timestamp = ISO8601DateFormatter()
    timestamp.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let captured = timestamp.date(from: proof.capturedAtUTC)
        ?? ISO8601DateFormatter().date(from: proof.capturedAtUTC)
    let age = captured.map { Date().timeIntervalSince($0) }
    let protectedKeys: Set<String> = ["library", "files", "sources", "ledger", "originalBook",
                                      "originalProgress", "originalTasks", "originalBodies"]
    try sourceToolsRequire(UIDevice.current.userInterfaceIdiom == .phone
        && environment["SIMULATOR_UDID"] == nil
        && proof.schemaVersion == 1 && proof.policy == "physical-real-baidu-candidate-admission-v1"
        && age.map { (0...1800).contains($0) } == true
        && target.range(of: #"^(?:[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}|[0-9A-Fa-f]{40})$"#, options: .regularExpression) != nil
        && proof.targetUDID == target && proof.bundleID == "io.reader.minliny.free"
        && isSHA(snapshotSHA) && proof.snapshotSHA256 == snapshotSHA
        && Set(proof.protectedSHA256.keys) == protectedKeys && proof.protectedSHA256.values.allSatisfy(isSHA)
        && proof.sourceId == sourceID && proof.sourceEnabled && proof.bookId == bookID && proof.title == title
        && proof.chapters.map(\.index) == Array(UInt32(0)..<UInt32(50))
        && proof.chapters.allSatisfy({ chapter in
            !chapter.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && chapter.url.hasPrefix("https://dushu.baidu.com/api/pc/getChapterContent?")
        })
        && proof.cachedIndexes == [0] && proof.taskCount == 0 && !proof.inShelf && !proof.hasReadingProgress
        && proof.originalSourceId == sourceID && proof.originalBookId == originalBookID
        && proof.originalTitle == "剑来" && proof.originalChapterIndex < 50
        && proof.originalShelfBookIds == [originalBookID]
        && proof.originalCompletedTaskCount == 50 && proof.originalFailedTaskCount == 1
        && proof.originalPhysicalBodyCount == 57 && proof.pendingOperationCount == 0,
        "Require the fresh stopped original library, protected 50 completed tasks and untouched real candidate directory/cache facts; no replacement library is accepted", app: nil)
    let preproof = XCTAttachment(data: bytes, uniformTypeIdentifier: "public.json")
    preproof.name = "physical-real-baidu-admission-external-preproof"; preproof.lifetime = .keepAlways; add(preproof)

    let app = XCUIApplication(bundleIdentifier: proof.bundleID)
    try sourceToolsRequire(app.state == .notRunning,
        "Root must stop the original App before capturing the preproof and selecting this cold journey", app: app)
    func button(_ identifier: String) throws -> XCUIElement {
        let matches = app.buttons.matching(NSPredicate(format: "identifier == %@", identifier))
        try sourceToolsRequire(matches.count == 1, "Require one exact native button: " + identifier, app: app)
        return matches.element
    }
    func tap(_ identifier: String) throws {
        let value = try button(identifier)
        try sourceToolsRequire(value.isEnabled && value.isHittable,
            "The exact native action must be enabled and hittable; no coordinate or alternate-result fallback: " + identifier, app: app)
        value.tap()
    }
    func tapLabel(_ label: String) throws {
        let matches = app.buttons.matching(NSPredicate(format: "label == %@", label))
        try sourceToolsWait("Require one exact visible native menu label: " + label, timeout: 10) {
            matches.count == 1 && matches.element.isEnabled && matches.element.isHittable
        }
        matches.element.tap()
    }
    func shelfBookIds() -> [String] {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "book-"))
            .allElementsBoundByIndex.map { String($0.identifier.dropFirst("book-".count)) }.sorted()
    }
    addTeardownBlock {
        // An assertion failure must leave the original library stopped for
        // postproof; an accepted admission is never rolled back or cleared.
        if app.state != .notRunning { app.terminate() }
        let attachment = XCTAttachment(string: "External full original-data postproof is required after every outcome. Teardown only stops the current original App; it never rolls back an admission, changes sources, clears data or replays an operation.")
        attachment.name = "physical-real-baidu-admission-failure-postproof-required"
        attachment.lifetime = .keepAlways; self.add(attachment)
    }
    app.launch()
    try sourceToolsWait("Require the complete original unfiltered shelf before one new admission", timeout: 25) {
        app.buttons["更多书架操作"].exists && !app.textFields["shelf-filter"].exists
            && shelfBookIds() == proof.originalShelfBookIds.sorted()
    }
    let originalShelfLabel = try button("book-" + originalBookID).label
    try sourceToolsRequire(originalShelfLabel.contains(proof.originalTitle), "The original shelf row must identify 剑来", app: app)
    try tapLabel("更多书架操作"); try tapLabel("搜索与书源")
    let queryMatches = app.textFields.matching(NSPredicate(format: "identifier == %@", "online-search-query"))
    try sourceToolsWait("The normal online workspace must expose one real search field", timeout: 15) { queryMatches.count == 1 }
    let query = queryMatches.element
    let oldQuery = query.value as? String
    try sourceToolsRequire(query.isHittable && (oldQuery == nil || oldQuery == "" || oldQuery == "书名或作者"),
        "Preserve any unexpected search owner instead of replacing its query", app: app)
    query.tap(); query.typeText(title)
    try sourceToolsRequire(query.value as? String == title, "Search only the exact observed real candidate title", app: app)
    try tap("online-search-submit")
    let identity = sourceID + "|" + bookID
    let candidateID = "online-result:" + identity
    let candidates = app.buttons.matching(NSPredicate(format: "identifier == %@", candidateID))
    try sourceToolsWait("The current real search must finish with this exact single Baidu candidate", timeout: 180) {
        !app.buttons["online-search-stop"].exists && candidates.count == 1
    }
    try sourceToolsRequire(candidates.element.label.contains(title), "The exact source/book result must carry its real title", app: app)
    try tap(candidateID)
    let selected = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "online-selected:" + identity))
    let detail = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "online-detail-book:" + bookID))
    try sourceToolsWait("The selected exact source/book must provide its real detail and directory", timeout: 120) {
        selected.count == 1 && detail.count == 1 && detail.element.label == title
            && app.staticTexts["目录 · 50 章"].exists
    }
    try sourceToolsRequire(selected.element.label == "百度小说", "The admission must remain bound to the original Baidu source", app: app)
    let admission = try button("online-add-and-read")
    try sourceToolsWait("The real detail must permit its one explicit admission", timeout: 15) { admission.isEnabled }
    for _ in 0..<8 {
        if admission.isHittable { break }
        let scrolls = app.scrollViews.matching(NSPredicate(format: "identifier == %@", "online-detail-scroll"))
        try sourceToolsRequire(scrolls.count == 1 && scrolls.element.isHittable,
            "Reveal the exact admission action only through its normal detail scroll", app: app)
        scrolls.element.swipeDown()
    }
    keepScreenshot(app, name: "physical-real-baidu-candidate-before-explicit-admission")
    try tap("online-add-and-read")
    let body = app.textViews["reading-body"]
    assertNativeBody(body, in: app, timeout: 180)
    if !app.buttons["leave-reader"].isHittable {
        body.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
    }
    let readingBook = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "reading-book:" + identity))
    try sourceToolsWait("The actual reading controls must identify only the admitted candidate at its first chapter", timeout: 15) {
        readingBook.count == 1 && readingBook.element.label == title
            && app.staticTexts["reading-chapter:0"].exists && app.buttons["leave-reader"].isHittable
    }
    keepScreenshot(app, name: "physical-real-baidu-candidate-admitted-reading-identity")
    try tap("leave-reader")
    try sourceToolsWait("Normal reader exit must return to this same selected detail", timeout: 20) {
        selected.count == 1 && detail.count == 1 && app.buttons["online-back-search"].isHittable
    }
    try tap("online-back-search"); try tap("online-close-workspace")
    let expectedShelf = [originalBookID, bookID].sorted()
    try sourceToolsWait("The shelf must contain the original book and exactly the one admitted candidate", timeout: 25) {
        shelfBookIds() == expectedShelf && !app.textViews["reading-body"].exists
    }
    try sourceToolsRequire(try button("book-" + originalBookID).label == originalShelfLabel,
        "The original 剑来 shelf projection must remain unchanged", app: app)
    try sourceToolsRequire(try button("book-" + bookID).label.contains(title), "The new shelf row must identify the admitted title", app: app)
    app.terminate()
    try sourceToolsRequire(app.wait(for: .notRunning, timeout: 10), "Normal exit must finish before the cold shelf check", app: app)
    app.launch()
    try sourceToolsWait("Cold startup must retain both exact shelf identities without opening either reader", timeout: 30) {
        app.buttons["更多书架操作"].exists && shelfBookIds() == expectedShelf && !app.textViews["reading-body"].exists
    }
    try sourceToolsRequire(try button("book-" + originalBookID).label == originalShelfLabel,
        "Cold startup must preserve the original shelf projection", app: app)
    try sourceToolsRequire(try button("book-" + bookID).label.contains(title), "Cold startup must retain the real candidate title", app: app)
    keepScreenshot(app, name: "physical-real-baidu-candidate-cold-two-book-shelf")
    app.terminate()
    try sourceToolsRequire(app.wait(for: .notRunning, timeout: 10), "Leave the App stopped for the independent postproof snapshot", app: app)
    let boundary = XCTAttachment(string: "preproofSHA256=\(expectedSHA)\nsnapshotSHA256=\(snapshotSHA)\ntargetUDID=\(target)\nbundleID=\(proof.bundleID)\nadmittedIdentity=\(identity)\noriginalIdentity=\(sourceID)|\(originalBookID)\nOne explicit real admission and first-chapter read only. New candidate shelf/progress, normal reading-window cache, admission/read-time commands and global continue-card attribution may change. Root must independently compare every original source, shelf row, 50 completed task rows, failed task, original body, progress and retained command after this method. No download control, whole/finite download dispatch, source management/import, cleanup or source switch is selected. Native pause/resume/cancel remain OPEN.")
    boundary.name = "physical-real-baidu-candidate-admission-postproof-required"; boundary.lifetime = .keepAlways; add(boundary)
}

/// Continues only the retained unknown admission, once, through its explicit
/// UI action. The external stopped-library proof supplies identities and
/// hashes, never App state, a body, a response or replacement source data.
func testPhysicalExistingRealBaiduUnknownAdmissionExplicitContinuationAndColdShelfRetentionPreservesOriginalBook() throws {
    struct Source: Decodable { let id: String; let name: String; let enabled: Bool }
    struct Chapter: Decodable { let index: UInt32; let title: String; let url: String }
    struct PendingAdd: Decodable {
        let sourceId: String; let bookId: String; let title: String; let requireReadable: Bool
    }
    struct CoreIntent: Decodable {
        let sha256: String; let sourceId: String; let bookId: String; let reason: String
        let state: String; let revision: Int; let sourceVersion: String
        let pendingAdd: PendingAdd; let pendingAddMatchesOriginalParameters: Bool
    }
    struct Preparation: Decodable {
        let operationID: String; let method: String; let scope: String; let commandSHA256: String
        let completed: Bool; let resultPresent: Bool; let failurePresent: Bool
        let action: String; let reason: String; let sourceId: String; let bookId: String
        let pendingAdd: PendingAdd; let pendingAddMatchesOriginalParameters: Bool
        let coreIntent: CoreIntent
    }
    struct UnknownAdmission: Decodable {
        let operationID: String; let method: String; let scope: String
        let commandSHA256: String; let descriptorSHA256: String
        let completed: Bool; let resultPresent: Bool; let failurePresent: Bool
        let sourceId: String; let bookId: String; let title: String
        let chapterIndex: UInt32; let chapterTitle: String; let chapterURL: String
        let preparation: Preparation
    }
    struct CompletedStopSourceUpdate: Decodable {
        let operationID: String; let commandSHA256: String; let method: String; let scope: String
        let mutationMethod: String; let sourceId: String; let enabled: Bool; let sequence: Int
        let completed: Bool; let resultPresent: Bool; let failurePresent: Bool
    }
    struct Preproof: Decodable {
        let schemaVersion: Int; let policy: String; let capturedAtUTC: String
        let historicalDraft: Bool; let captureFactsSHA256: String
        let stoppedPhysicalApp: Bool; let preserveDataUpdateVerified: Bool
        let targetUDID: String; let bundleID: String; let snapshotSHA256: String
        let protectedSHA256: [String: String]
        let sourcePackageSHA256: String; let sourcePackageBytes: Int; let sources: [Source]
        let sourceId: String; let bookId: String; let title: String; let chapters: [Chapter]
        let cachedIndexes: [UInt32]; let taskCount: Int; let inShelf: Bool; let hasReadingProgress: Bool
        let originalSourceId: String; let originalBookId: String; let originalTitle: String
        let originalChapterIndex: UInt32; let originalScalarOffset: UInt64; let originalShelfBookIds: [String]
        let originalCompletedTaskCount: Int; let originalFailedTaskCount: Int; let originalPhysicalBodyCount: Int
        let hostCommandCount: Int; let pendingOperationCount: Int; let pendingOperationIDs: [String]
        let originalHostCommandCount: Int; let originalHostCommandSHA256: String
        let allOriginalHostCommandBytesExact: Bool; let completedStopSourceUpdates: [CompletedStopSourceUpdate]
        let pendingAdmission: UnknownAdmission; let independentFullPostproofRequired: Bool
    }
#if targetEnvironment(simulator)
    XCTFail("This continuation requires the original physical iPhone free-bundle library")
    throw SourceToolsFailure.prerequisite
#endif
    let environment = ProcessInfo.processInfo.environment
    let raw = try XCTUnwrap(environment["READER_PHYSICAL_ADMISSION_CONTINUATION_PREPROOF_JSON"])
    let expectedSHA = try XCTUnwrap(environment["READER_PHYSICAL_ADMISSION_CONTINUATION_PREPROOF_SHA256"])
    let snapshotSHA = try XCTUnwrap(environment["READER_PHYSICAL_ADMISSION_CONTINUATION_SNAPSHOT_SHA256"])
    let target = try XCTUnwrap(environment["READER_PHYSICAL_TARGET_UDID"])
    let operationID = "0ad35be2-67cd-43a0-b4b4-34e98814e40d"
    let sourceID = "https://dushu.baidu.com/"
    let bookID = "https://boxnovel.baidu.com/boxnovel/wiseapi/chapterList?bookid=4345127024&pageNum=1&order=asc&site="
    let title = "等到鸢尾纯白"
    let originalBookID = "https://boxnovel.baidu.com/boxnovel/wiseapi/chapterList?bookid=4305547728&pageNum=1&order=asc&site="
    let identity = sourceID + "|" + bookID
    let originalIdentity = sourceID + "|" + originalBookID
    func isSHA(_ value: String) -> Bool { value.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil }
    let bytes = Data(raw.utf8)
    try sourceToolsRequire(bytes.count <= 48 * 1024 && isSHA(expectedSHA)
        && SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() == expectedSHA,
        "Bind the exact fresh external continuation preproof before launching the original App", app: nil)
    let proof = try JSONDecoder().decode(Preproof.self, from: bytes)
    let timestamp = ISO8601DateFormatter(); timestamp.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let captured = timestamp.date(from: proof.capturedAtUTC) ?? ISO8601DateFormatter().date(from: proof.capturedAtUTC)
    let requiredProtectedKeys: Set<String> = ["library", "files", "sources", "ledger", "originalBook",
        "originalProgress", "originalTasks", "originalBodies", "hostCommands", "historicalHostBaseline", "completedStopSourceUpdates"]
    try sourceToolsRequire(UIDevice.current.userInterfaceIdiom == .phone && environment["SIMULATOR_UDID"] == nil
        && proof.schemaVersion == 2 && proof.policy == "physical-real-baidu-admission-continuation-after-stop-v2"
        && !proof.historicalDraft && isSHA(proof.captureFactsSHA256)
        && proof.stoppedPhysicalApp && proof.preserveDataUpdateVerified
        && captured.map { (0...1800).contains(Date().timeIntervalSince($0)) } == true
        && target.range(of: #"^(?:[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}|[0-9A-Fa-f]{40})$"#, options: .regularExpression) != nil
        && proof.targetUDID == target && proof.bundleID == "io.reader.minliny.free"
        && environment["READER_PHYSICAL_ADMISSION_CONTINUATION_OPERATION_ID"] == operationID
        && environment["READER_PHYSICAL_ADMISSION_CONTINUATION_ATTEMPT"] == "1"
        && isSHA(snapshotSHA) && proof.snapshotSHA256 == snapshotSHA
        && requiredProtectedKeys.isSubset(of: Set(proof.protectedSHA256.keys))
        && proof.protectedSHA256.values.allSatisfy(isSHA) && proof.independentFullPostproofRequired,
        "Require one externally selected physical attempt, its exact stopped-library snapshot and complete original-data protection hashes", app: nil)
    let knownSources: [String: String] = [sourceID: "百度小说", "https://m.idejian.com": "得间小说", "http://199.33.126.51": "👍 同人圈"]
    try sourceToolsRequire(proof.sourcePackageSHA256 == "f26fa3bd2c9928f8a40a374e5af09dd747a484ff5094f8baf19b880c6f8ea322"
        && proof.sourcePackageBytes == 5606 && proof.sources.count == 3 && Set(proof.sources.map(\.id)).count == 3
        && proof.sources.allSatisfy { knownSources[$0.id] == $0.name && $0.enabled == ($0.id != "http://199.33.126.51") }
        && proof.sourceId == sourceID && proof.bookId == bookID && proof.title == title
        && proof.chapters.map(\.index) == Array(UInt32(0)..<UInt32(50))
        && proof.chapters.allSatisfy { !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && $0.url.hasPrefix("https://dushu.baidu.com/api/pc/getChapterContent?") }
        && proof.cachedIndexes == [0] && proof.taskCount == 0 && !proof.inShelf && !proof.hasReadingProgress
        && proof.originalSourceId == sourceID && proof.originalBookId == originalBookID && proof.originalTitle == "剑来"
        && proof.originalChapterIndex == 40 && proof.originalScalarOffset == 0 && proof.originalShelfBookIds == [originalBookID]
        && proof.originalCompletedTaskCount == 50 && proof.originalFailedTaskCount == 1 && proof.originalPhysicalBodyCount == 57
        && proof.hostCommandCount == 583 && proof.originalHostCommandCount == 581
        && proof.originalHostCommandSHA256 == "90c64359624b004e9b5ca0f09c5c585a1f700eb01df21cad899e59518814c3a1"
        && proof.allOriginalHostCommandBytesExact && proof.pendingOperationCount == 1 && proof.pendingOperationIDs == [operationID],
        "Require the original three sources, protected original book/progress/tasks/bodies and only the retained unknown candidate owner", app: nil)
    let expectedStopUpdates: [(operationID: String, sha: String, enabled: Bool, sequence: Int)] = [
        ("757453de-2016-46dd-bd32-af1073a83f7b", "fd5a63c1a77cdc1053d5692d3e9b093dca9ea3ee3eb0d127cb94daa3e543e8ea", true, 24),
        ("e4e09ddb-cabf-442b-a8d5-ac7b5acb12d6", "77ae6aee6933b8839556e0a48b87bf5c648bc16e91acd63b62575720cb8be047", false, 25)
    ]
    try sourceToolsRequire(proof.completedStopSourceUpdates.count == expectedStopUpdates.count
        && expectedStopUpdates.indices.allSatisfy { index in
            let actual = proof.completedStopSourceUpdates[index], expected = expectedStopUpdates[index]
            return actual.operationID == expected.operationID && actual.commandSHA256 == expected.sha
                && actual.method == "rules.mutation.apply" && actual.scope == "rules-mutation"
                && actual.mutationMethod == "source.update" && actual.sourceId == "http://199.33.126.51"
                && actual.enabled == expected.enabled && actual.sequence == expected.sequence
                && actual.completed && actual.resultPresent && !actual.failurePresent
        }, "Require only the two completed Stop source updates in addition to all 581 original command bytes", app: nil)
    let pending = proof.pendingAdmission, preparation = pending.preparation, intent = preparation.coreIntent
    func matchesCandidate(_ add: PendingAdd) -> Bool {
        add.sourceId == sourceID && add.bookId == bookID && add.title == title && add.requireReadable
    }
    try sourceToolsRequire(pending.operationID == operationID && pending.method == "bookshelf.add"
        && pending.scope == "shelf-add:" + identity
        && pending.commandSHA256 == "b8da0dd291ca82d63ba2afb88a9e371a280cfd130317c6d7e5e167f0e93a8f82"
        && pending.descriptorSHA256 == "f8eb6db590458d31ac5a60cbccdc2ef43b703867fc055d61acdd306701f61855"
        && !pending.completed && !pending.resultPresent && !pending.failurePresent
        && pending.sourceId == sourceID && pending.bookId == bookID && pending.title == title
        && pending.chapterIndex == 0 && pending.chapterTitle == proof.chapters[0].title && pending.chapterURL == proof.chapters[0].url
        && preparation.operationID == operationID + ":preparation" && preparation.method == "reading.preparation"
        && preparation.scope == "online-preparation:" + identity
        && preparation.commandSHA256 == "c3feb8f93a79776d5402763d8187b8730ff04b269272339d27fef810f08d8c67"
        && preparation.completed && preparation.resultPresent && !preparation.failurePresent
        && preparation.action == "begin" && preparation.reason == "add" && preparation.sourceId == sourceID && preparation.bookId == bookID
        && matchesCandidate(preparation.pendingAdd) && preparation.pendingAddMatchesOriginalParameters
        && isSHA(intent.sha256) && intent.sourceId == sourceID && intent.bookId == bookID && intent.reason == "add"
        && intent.state == "active" && intent.revision == 1
        && intent.sourceVersion == "47ff0e3312f354175e488ce582fcf699d0dc7a486a6f69903a0bb2b7f5894ce3"
        && matchesCandidate(intent.pendingAdd) && intent.pendingAddMatchesOriginalParameters,
        "Bind the original unknown Host bytes and descriptor to its completed preparation receipt and exact active Core intent; a Host completion alone is not a terminal intent", app: nil)
    let preproof = XCTAttachment(data: bytes, uniformTypeIdentifier: "public.json")
    preproof.name = "physical-real-baidu-admission-continuation-external-preproof"; preproof.lifetime = .keepAlways; add(preproof)
    let app = XCUIApplication(bundleIdentifier: proof.bundleID)
    var startupAppState = "unobserved"
    var startupNormalizationAttempted = false
    var continuationTapCount = 0
    let originalResumeTapCount = 0
    var resumeFeatureObserved = false, continuedMessageObserved = false, coldTwoBookShelfObserved = false
    func buttons(_ identifier: String) -> XCUIElementQuery { app.buttons.matching(NSPredicate(format: "identifier == %@", identifier)) }
    func tap(_ identifier: String) throws {
        let values = buttons(identifier)
        try sourceToolsRequire(values.count == 1 && values.element.isEnabled && values.element.isHittable,
            "Require one exact native action without coordinate or alternate-action fallback: " + identifier, app: app)
        values.element.tap()
    }
    func tapLabel(_ label: String) throws {
        let values = app.buttons.matching(NSPredicate(format: "label == %@", label))
        try sourceToolsRequire(values.count == 1 && values.element.isEnabled && values.element.isHittable,
            "Require one exact visible native label: " + label, app: app)
        values.element.tap()
    }
    func shelfBookIds() -> [String] {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "book-"))
            .allElementsBoundByIndex.map { String($0.identifier.dropFirst("book-".count)) }.sorted()
    }
    func showReadingIdentity(_ expectedIdentity: String, title: String, chapter: UInt32) throws {
        if !app.buttons["leave-reader"].isHittable {
            app.textViews["reading-body"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        }
        let book = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "reading-book:" + expectedIdentity))
        let chapters = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "reading-chapter:"))
        try sourceToolsWait("The native controls must identify the exact real source/book/chapter", timeout: 15) {
            book.count == 1 && book.element.label == title && chapters.count == 1
                && chapters.element.identifier == "reading-chapter:" + String(chapter) && app.buttons["leave-reader"].isHittable
        }
    }
    addTeardownBlock {
        // Save the attempt facts even if process shutdown later fails. A
        // failed attachment must still stop the App for external postproof.
        defer {
            if app.state != .notRunning { app.terminate() }
            XCTAssertTrue(app.wait(for: .notRunning, timeout: 10),
                "Stop the original App for independent preserve-data postproof")
        }
        let facts: [String: Any] = ["preproofSHA256": expectedSHA, "snapshotSHA256": snapshotSHA,
            "operationID": operationID, "candidateIdentity": identity, "originalIdentity": originalIdentity,
            "startupAppState": startupAppState, "startupNormalizationAttempted": startupNormalizationAttempted,
            "continuationTapCount": continuationTapCount, "originalResumeTapCount": originalResumeTapCount,
            "resumeFeatureObserved": resumeFeatureObserved, "continuedMessageObserved": continuedMessageObserved,
            "coldTwoBookShelfObserved": coldTwoBookShelfObserved, "independentFullOriginalDataPostproofRequired": true,
            "boundary": "One explicit continue-admission tap only. resume-feature is observed, never tapped. Unknown/failure stops without retry, replacement, rollback, cleanup or uninstall. UI reads prove real candidate chapter0 and original chapter40 visibility; exact original scalar/body/source/task/file/command retention requires Root's independent full postproof after App and Runner stop. Normal reading-time and reading-window cache changes must be attributed separately."]
        let data = try JSONSerialization.data(withJSONObject: facts, options: [.sortedKeys])
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = "physical-real-admission-continuation-one-attempt-and-postproof-boundary"
        attachment.lifetime = .keepAlways; self.add(attachment)
    }
    // XCTest may start the target in the background after the external
    // stopped preproof. Normalize that process before the explicit cold launch.
    let observedStartupState = app.state
    startupAppState = String(describing: observedStartupState)
    if observedStartupState != .notRunning {
        startupNormalizationAttempted = true
        app.terminate()
    }
    try sourceToolsRequire(app.wait(for: .notRunning, timeout: 10),
        "Stop only XCTest's startup App before the explicit cold launch", app: nil)
    app.launch()
    try sourceToolsRequire(app.wait(for: .runningForeground, timeout: 20),
        "The original Reader App must reach the foreground after its cold launch", app: nil)
    try sourceToolsWait("Cold startup must retain the original single-book shelf before explicit continuation", timeout: 30) {
        app.buttons["更多书架操作"].exists && !app.textFields["shelf-filter"].exists
            && shelfBookIds() == proof.originalShelfBookIds.sorted() && !app.textViews["reading-body"].exists
            && app.staticTexts["原操作待核对"].exists
    }
    let originalRows = buttons("book-" + originalBookID)
    try sourceToolsRequire(originalRows.count == 1 && originalRows.element.label.contains(proof.originalTitle),
        "Require the original 剑来 shelf identity", app: app)
    let originalShelfLabel = originalRows.element.label
    try tapLabel("查看")
    let continuationID = "continue-admission-" + operationID
    let continuation = buttons(continuationID)
    let originalResume = buttons("resume-feature-" + operationID)
    try sourceToolsWait("Expose only the retained original admission's explicit continuation action", timeout: 20) {
        app.staticTexts["原操作核对"].exists && continuation.count == 1 && continuation.element.isEnabled && continuation.element.isHittable
    }
    let allContinuations = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "continue-admission-"))
    try sourceToolsRequire(allContinuations.count == 1 && app.staticTexts["在线书籍入库"].exists,
        "A second admission owner is a stop condition", app: app)
    resumeFeatureObserved = originalResume.count == 1
    keepScreenshot(app, name: "physical-real-admission-continuation-before-only-explicit-tap")
    try sourceToolsRequire(continuationTapCount == 0 && originalResumeTapCount == 0,
        "This method permits exactly one continuation tap and no original-resume or new-admission tap", app: app)
    continuationTapCount += 1
    try tap(continuationID)
    try sourceToolsWait("The one continuation must finish with the explicit continued result; pending/unknown never triggers another tap", timeout: 180) {
        app.staticTexts["已继续完成入库"].exists && continuation.count == 0 && originalResume.count == 0
    }
    continuedMessageObserved = true
    keepScreenshot(app, name: "physical-real-admission-continuation-explicit-continued-result")
    try tapLabel("关闭")
    let expectedShelf = [originalBookID, bookID].sorted()
    try sourceToolsWait("The continued result must correspond to exactly the original and actual admitted shelf entries", timeout: 30) {
        shelfBookIds() == expectedShelf && !app.textViews["reading-body"].exists
    }
    try sourceToolsRequire(buttons("book-" + originalBookID).element.label == originalShelfLabel
        && buttons("book-" + bookID).element.label.contains(title), "Retain the original shelf projection alongside the actual candidate", app: app)
    try tap("book-" + bookID)
    let body = app.textViews["reading-body"]
    assertNativeBody(body, in: app, timeout: 180)
    try showReadingIdentity(identity, title: title, chapter: 0)
    keepScreenshot(app, name: "physical-real-admission-continuation-real-candidate-first-chapter")
    try tap("leave-reader")
    try sourceToolsWait("Normal candidate exit must return to the two real shelf entries", timeout: 25) { shelfBookIds() == expectedShelf && !body.exists }
    app.terminate()
    try sourceToolsRequire(app.wait(for: .notRunning, timeout: 10), "Finish the normal stop before cold double-shelf retention", app: nil)
    app.launch()
    try sourceToolsWait("Cold startup must retain both exact books before opening the original reader", timeout: 30) {
        app.buttons["更多书架操作"].exists && shelfBookIds() == expectedShelf && !body.exists
    }
    coldTwoBookShelfObserved = true
    try sourceToolsRequire(buttons("book-" + originalBookID).element.label == originalShelfLabel
        && buttons("book-" + bookID).element.label.contains(title), "Cold startup must retain both titles and the original shelf projection", app: app)
    keepScreenshot(app, name: "physical-real-admission-continuation-cold-two-book-shelf")
    try tap("book-" + originalBookID)
    assertNativeBody(body, in: app, timeout: 180)
    try showReadingIdentity(originalIdentity, title: proof.originalTitle, chapter: proof.originalChapterIndex)
    keepScreenshot(app, name: "physical-real-admission-continuation-original-book-retained-chapter")
    try tap("leave-reader")
    try sourceToolsWait("Return both books without chapter navigation or progress manipulation", timeout: 25) { shelfBookIds() == expectedShelf && !body.exists }
    try sourceToolsRequire(buttons("book-" + originalBookID).element.label == originalShelfLabel
        && continuationTapCount == 1 && originalResumeTapCount == 0,
        "The original shelf projection and one-tap continuation boundary must remain intact; exact progress is independently compared outside XCTest", app: app)
    app.terminate()
    try sourceToolsRequire(app.wait(for: .notRunning, timeout: 10), "Leave the original App stopped for Root's full independent postproof", app: nil)
}

/// Reads the already completed r5 admission through two ordinary cold
/// shelf entries. This selector never submits or resumes an admission.
/// Runner-only proof bytes bind real external stopped-phone evidence; no
/// proof, body, source or state is forwarded to the target application.
}
