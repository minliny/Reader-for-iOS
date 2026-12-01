import XCTest
import UIKit
import CryptoKit

extension ReaderOnlineJourneyTests {
func testPhysicalCompletedRealBaiduAdmissionColdTwoBookReadingPreservesOriginalPosition() throws {
    struct Source: Decodable { let id: String; let name: String; let enabled: Bool }
    struct Book: Decodable {
        let sourceId: String; let bookId: String; let title: String
        let chapterIndex: UInt32; let chapterTitle: String; let chapterURL: String; let scalarOffset: UInt64
        let cachedIndexes: [UInt32]; let taskCount: Int; let hasReadingProgress: Bool
        let bodyRowSHA256: String; let contentSHA256: String; let catalogSHA256: String
    }
    struct Host: Decodable {
        let count: Int; let rawMapSHA256: String; let all584BaselineCommandsRawExact: Bool
        let historicalCount: Int; let historicalSHA256: String; let pendingOperationIDs: [String]
        let originalOperationID: String; let originalCommandSHA256: String; let originalStillUnknown: Bool
        let childOperationID: String; let childCommandSHA256: String; let childCompleted: Bool
        let childCreated: Bool; let childOriginalParameterBytesExact: Bool; let onlyOneContinuationChild: Bool
        let descriptorSHA256: String; let descriptorCompletionKind: String
        let candidateIntentRevision: Int; let candidateIntentReason: String; let candidateIntentState: String
        let candidateIntentPendingAddAbsent: Bool; let candidateIntentSourceVersion: String
        let originalIntentRevision: Int; let originalIntentReason: String; let originalIntentState: String
    }
    struct Preproof: Decodable {
        let schemaVersion: Int; let policy: String; let historicalDraft: Bool; let capturedAtUTC: String
        let targetUDID: String; let bundleID: String; let snapshotSHA256: String
        let captureFactsSHA256: String; let artifactBindingSHA256: String; let artifactSchemaVersion: Int
        let appSignedTreeSHA256: String; let runnerSignedTreeSHA256: String; let sourceManifestSHA256: String
        let sameSourceAppAndRunner: Bool; let newAppInstalled: Bool; let newRunnerInstalled: Bool
        let r5BaselineSnapshotSHA256: String; let r5CaptureFactsSHA256: String
        let r5TestExitSHA256: String; let r5CaptureResultSHA256: String; let r5TestExitCode: Int
        let stoppedPhysicalApp: Bool; let preserveDataUpdateVerified: Bool; let allBaselineProtectedDataExact: Bool
        let protectedSHA256: [String: String]; let sourcePackageSHA256: String; let sourcePackageBytes: Int
        let sources: [Source]; let expectedShelfBookIds: [String]; let candidate: Book; let original: Book; let host: Host
        let originalCompletedTaskCount: Int; let originalFailedTaskCount: Int; let physicalBodyCount: Int
        let independentFullPostproofRequired: Bool
    }
#if targetEnvironment(simulator)
    XCTFail("This completed-admission follow-up requires the original physical iPhone library")
    throw SourceToolsFailure.prerequisite
#endif
    let environment = ProcessInfo.processInfo.environment
    let raw = try XCTUnwrap(environment["READER_PHYSICAL_COLD_TWO_BOOK_PREPROOF_JSON"])
    let expectedSHA = try XCTUnwrap(environment["READER_PHYSICAL_COLD_TWO_BOOK_PREPROOF_SHA256"])
    let snapshotSHA = try XCTUnwrap(environment["READER_PHYSICAL_COLD_TWO_BOOK_SNAPSHOT_SHA256"])
    let artifactSHA = try XCTUnwrap(environment["READER_PHYSICAL_COLD_TWO_BOOK_ARTIFACT_BINDING_SHA256"])
    let target = try XCTUnwrap(environment["READER_PHYSICAL_TARGET_UDID"])
    let operationID = "0ad35be2-67cd-43a0-b4b4-34e98814e40d"
    let sourceID = "https://dushu.baidu.com/"
    let bookID = "https://boxnovel.baidu.com/boxnovel/wiseapi/chapterList?bookid=4345127024&pageNum=1&order=asc&site="
    let originalBookID = "https://boxnovel.baidu.com/boxnovel/wiseapi/chapterList?bookid=4305547728&pageNum=1&order=asc&site="
    let expectedShelf = [originalBookID, bookID].sorted()
    func isSHA(_ value: String) -> Bool { value.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil }
    let bytes = Data(raw.utf8)
    try sourceToolsRequire(bytes.count <= 24 * 1024 && isSHA(expectedSHA)
        && SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() == expectedSHA,
        "Require exact external completed-admission preproof bytes before any target App launch", app: nil)
    let proof = try JSONDecoder().decode(Preproof.self, from: bytes)
    let timestamp = ISO8601DateFormatter(); timestamp.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let captured = timestamp.date(from: proof.capturedAtUTC) ?? ISO8601DateFormatter().date(from: proof.capturedAtUTC)
    let protectedKeys: Set<String> = ["library", "files", "sources", "ledger", "originalBook", "originalProgress",
        "originalTasks", "originalBodies", "hostCommands", "candidate", "completedAdmission", "r5Lineage", "pairInstallation"]
    try sourceToolsRequire(UIDevice.current.userInterfaceIdiom == .phone && environment["SIMULATOR_UDID"] == nil
        && target.range(of: #"^(?:[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}|[0-9A-Fa-f]{40})$"#, options: .regularExpression) != nil
        && proof.targetUDID == target && proof.bundleID == "io.reader.minliny.free"
        && proof.schemaVersion == 1 && proof.policy == "physical-completed-baidu-admission-cold-two-book-v1"
        && !proof.historicalDraft && captured.map { (0...1800).contains(Date().timeIntervalSince($0)) } == true
        && proof.stoppedPhysicalApp && proof.preserveDataUpdateVerified && proof.allBaselineProtectedDataExact
        && isSHA(snapshotSHA) && proof.snapshotSHA256 == snapshotSHA && isSHA(artifactSHA) && proof.artifactBindingSHA256 == artifactSHA
        && isSHA(proof.captureFactsSHA256) && proof.independentFullPostproofRequired
        && protectedKeys.isSubset(of: Set(proof.protectedSHA256.keys)) && proof.protectedSHA256.values.allSatisfy(isSHA)
        && proof.artifactSchemaVersion == 3 && proof.sameSourceAppAndRunner && proof.newAppInstalled && proof.newRunnerInstalled
        && isSHA(proof.appSignedTreeSHA256) && isSHA(proof.runnerSignedTreeSHA256) && isSHA(proof.sourceManifestSHA256)
        && proof.r5BaselineSnapshotSHA256 == "6623f54988af533df45a9174a02da98996e1ae34178f5ef25de4f32b018a39e0"
        && proof.r5CaptureFactsSHA256 == "00823198b858c9b1cb5991648a659f8948596f24702ad2cc7ea928ab089b1de9"
        && proof.r5TestExitSHA256 == "e9ab066082c77a4fbcd4ea7b0d9c0deee63d550bf134af8a3d6a8bdaff75d187"
        && proof.r5CaptureResultSHA256 == "25c5e84c12fa530de1fc4ff7e30852974443e68894b627ca6d095b98bdf6a3f4"
        && proof.r5TestExitCode == 65,
        "Bind this same wired iPhone, newly installed same-source signed r6 App and Runner, exact fresh r5-success data baseline and immutable r5 FAIL receipt", app: nil)
    let knownSources: [String: String] = [sourceID: "百度小说", "https://m.idejian.com": "得间小说", "http://199.33.126.51": "👍 同人圈"]
    let candidate = proof.candidate, original = proof.original, host = proof.host
    try sourceToolsRequire(proof.sourcePackageSHA256 == "f26fa3bd2c9928f8a40a374e5af09dd747a484ff5094f8baf19b880c6f8ea322"
        && proof.sourcePackageBytes == 5606 && proof.sources.count == 3 && Set(proof.sources.map(\.id)).count == 3
        && proof.sources.allSatisfy { knownSources[$0.id] == $0.name && $0.enabled == ($0.id != "http://199.33.126.51") }
        && proof.expectedShelfBookIds.sorted() == expectedShelf
        && candidate.sourceId == sourceID && candidate.bookId == bookID && candidate.title == "等到鸢尾纯白"
        && candidate.chapterIndex == 0 && candidate.chapterTitle == "第一章 年少惊鸿" && candidate.scalarOffset == 0
        && candidate.chapterURL.hasPrefix("https://dushu.baidu.com/api/pc/getChapterContent?")
        && candidate.cachedIndexes == [0] && candidate.taskCount == 0 && !candidate.hasReadingProgress
        && candidate.bodyRowSHA256 == "a64a2a5e720f77fcd99ceb8da4ed6d5c6803763c91085da07e0b84738224c1c6"
        && candidate.contentSHA256 == "b4aa9f3c6a4c4c1f1674d28281c3e00b442eb33973096ef03f209bb133a08443" && isSHA(candidate.catalogSHA256)
        && original.sourceId == sourceID && original.bookId == originalBookID && original.title == "剑来"
        && original.chapterIndex == 40 && original.chapterTitle == "第四十一章 练拳" && original.scalarOffset == 0
        && original.chapterURL.hasPrefix("https://dushu.baidu.com/api/pc/getChapterContent?")
        && original.cachedIndexes == Array(UInt32(0)..<UInt32(50)) && original.taskCount == 50 && original.hasReadingProgress
        && original.bodyRowSHA256 == "652a8d869068ce253c72ec14d62c606d0bd7fc58e5f3186bccde74483e46c6eb"
        && original.contentSHA256 == "36e66ec921e42e5c639bf92ea29ceed557781d567b059f3443c782b6fb78d0c1" && isSHA(original.catalogSHA256)
        && proof.originalCompletedTaskCount == 50 && proof.originalFailedTaskCount == 1 && proof.physicalBodyCount == 57,
        "Require the two actual Baidu books, original exact stored 40/0 position, candidate chapter0 cache and all protected source/task/body facts", app: nil)
    try sourceToolsRequire(host.count == 584 && host.rawMapSHA256 == "be2b42d752204aaf9a441de43aa720b26ee7cfc6298ff0ce8a7f2b42d85e4031"
        && host.all584BaselineCommandsRawExact && host.historicalCount == 581
        && host.historicalSHA256 == "90c64359624b004e9b5ca0f09c5c585a1f700eb01df21cad899e59518814c3a1"
        && host.pendingOperationIDs == [operationID] && host.originalOperationID == operationID && host.originalStillUnknown
        && host.originalCommandSHA256 == "b8da0dd291ca82d63ba2afb88a9e371a280cfd130317c6d7e5e167f0e93a8f82"
        && host.childOperationID == operationID + ":continuation:v1" && host.childCompleted && host.childCreated
        && host.childCommandSHA256 == "7a29f2a81e74a04fb7e7d83e121baf0f213e01db77c6e0ef013381a2fbb87199"
        && host.childOriginalParameterBytesExact && host.onlyOneContinuationChild
        && host.descriptorSHA256 == "b00559c3fda92b5515e69a4a577e0a50a2c0f3062ced7b1eaa2d92d72ec91e83"
        && host.descriptorCompletionKind == "continued" && host.candidateIntentRevision == 2
        && host.candidateIntentReason == "read" && host.candidateIntentState == "active" && host.candidateIntentPendingAddAbsent
        && host.candidateIntentSourceVersion == "47ff0e3312f354175e488ce582fcf699d0dc7a486a6f69903a0bb2b7f5894ce3"
        && host.originalIntentRevision == 17 && host.originalIntentReason == "suppressed" && host.originalIntentState == "cancelled",
        "Require the completed child ACK and descriptor beside the unchanged original unknown; no continuation, reconciliation or admission is selected", app: nil)
    let preproof = XCTAttachment(data: bytes, uniformTypeIdentifier: "public.json")
    preproof.name = "physical-completed-admission-cold-two-book-external-preproof"; preproof.lifetime = .keepAlways; add(preproof)
    let app = XCUIApplication(bundleIdentifier: proof.bundleID)
    var startupAppState = "unobserved", startupNormalizationAttempted = false
    var coldLaunchCount = 0, candidateEntryTapCount = 0, originalEntryTapCount = 0
    var candidateBodyObserved = false, originalBodyObserved = false
    var originalShelfLabel: String?
    func buttons(_ identifier: String) -> XCUIElementQuery { app.buttons.matching(NSPredicate(format: "identifier == %@", identifier)) }
    func tap(_ identifier: String) throws {
        let values = buttons(identifier)
        try sourceToolsRequire(values.count == 1 && values.element.isEnabled && values.element.isHittable,
            "Require one exact native read action without coordinate or alternate-action fallback: " + identifier, app: app)
        values.element.tap()
    }
    func shelfBookIds() -> [String] {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "book-"))
            .allElementsBoundByIndex.map { String($0.identifier.dropFirst("book-".count)) }.sorted()
    }
    func requireShelf(_ name: String) throws {
        try sourceToolsWait("Require the complete original and admitted shelf entries without opening a reader", timeout: 30) {
            app.buttons["更多书架操作"].exists && !app.textFields["shelf-filter"].exists
                && shelfBookIds() == expectedShelf && !app.textViews["reading-body"].exists
                && !app.staticTexts["原操作待核对"].exists
                && buttons("continue-admission-" + operationID).count == 0
                && buttons("resume-feature-" + operationID).count == 0
        }
        let first = buttons("book-" + originalBookID), second = buttons("book-" + bookID)
        try sourceToolsRequire(first.count == 1 && second.count == 1 && first.element.label.contains(original.title)
            && second.element.label.contains(candidate.title), "Both original Baidu identities must have their real titles", app: app)
        if let originalShelfLabel {
            try sourceToolsRequire(first.element.label == originalShelfLabel, "The original shelf projection must remain exact", app: app)
        } else { originalShelfLabel = first.element.label }
        keepScreenshot(app, name: name)
    }
    func coldLaunch() throws {
        try sourceToolsRequire(app.wait(for: .notRunning, timeout: 10), "The target App must be stopped before each explicit cold launch", app: nil)
        app.launch(); coldLaunchCount += 1
        try sourceToolsRequire(app.wait(for: .runningForeground, timeout: 20), "The newly installed same-source r6 App must reach the foreground", app: nil)
    }
    func read(_ book: Book, name: String) throws {
        try tap("book-" + book.bookId)
        if book.bookId == bookID { candidateEntryTapCount += 1 } else { originalEntryTapCount += 1 }
        let body = app.textViews["reading-body"]
        assertNativeBody(body, in: app, timeout: 180)
        // Capture the visible body before opening controls hides its AX.
        keepScreenshot(app, name: name + "-visible-body")
        let leaveRows = buttons("leave-reader")
        if leaveRows.count != 1 || !leaveRows.element.isHittable {
            body.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        }
        let bookRows = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "reading-book:" + book.sourceId + "|" + book.bookId))
        let chapters = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "reading-chapter:"))
        try sourceToolsWait("The native controls must identify this exact real source, book and retained chapter", timeout: 15) {
            bookRows.count == 1 && bookRows.element.label == book.title && chapters.count == 1
                && chapters.element.identifier == "reading-chapter:" + String(book.chapterIndex)
                && chapters.element.label.hasPrefix(book.chapterTitle + " · ") && leaveRows.count == 1 && leaveRows.element.isHittable
        }
        keepScreenshot(app, name: name + "-exact-reading-identity")
        try tap("leave-reader")
        try requireShelf(name + "-normal-returned-two-book-shelf")
    }
    addTeardownBlock {
        defer {
            if app.state != .notRunning { app.terminate() }
            XCTAssertTrue(app.wait(for: .notRunning, timeout: 10), "Stop the original App for independent full postproof after every outcome")
        }
        let facts: [String: Any] = ["preproofSHA256": expectedSHA, "snapshotSHA256": snapshotSHA, "artifactBindingSHA256": artifactSHA,
            "r5TestExitCode": 65, "r5ResultRewritten": false, "targetUDID": target, "bundleID": proof.bundleID,
            "originalOperationID": operationID, "childOperationID": host.childOperationID,
            "startupAppState": startupAppState, "startupNormalizationAttempted": startupNormalizationAttempted,
            "coldLaunchCount": coldLaunchCount, "candidateEntryTapCount": candidateEntryTapCount, "originalEntryTapCount": originalEntryTapCount,
            "candidateChapter0BodyObserved": candidateBodyObserved, "originalChapter40BodyObserved": originalBodyObserved,
            "continuationTapCount": 0, "originalResumeTapCount": 0, "newAdmissionTapCount": 0,
            "independentFullPostproofRequired": true,
            "boundary": "Two cold launches, one candidate chapter0 entry, one original chapter40 entry and normal exits only. No page turn, scroll, seek, source change, admission/reconciliation, download, cleanup or state injection. Exact original scalar0 and original/candidate body, source, task, file and all584 retained Host bytes require independent stopped App+Runner postproof. Candidate chapter0/scalar0 progress may be created by its first normal exit; normal reading preparations/window cache and completed reading-time ACKs must be attributed separately. Opening the original may update its preparation from suppressed/cancelled; this must not be mistaken for replaying the original pending add. Container evidence does not measure production Keychain bytes or replace user acceptance."]
        let data = try JSONSerialization.data(withJSONObject: facts, options: [.sortedKeys])
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = "physical-completed-admission-cold-two-book-attempt-and-postproof-boundary"
        attachment.lifetime = .keepAlways; self.add(attachment)
    }
    let startup = app.state; startupAppState = String(describing: startup)
    if startup != .notRunning { startupNormalizationAttempted = true; app.terminate() }
    try coldLaunch()
    try requireShelf("physical-completed-admission-first-cold-two-book-shelf")
    try read(candidate, name: "physical-completed-admission-cold-candidate-chapter0")
    candidateBodyObserved = true
    app.terminate()
    try coldLaunch()
    try requireShelf("physical-completed-admission-second-cold-two-book-shelf")
    try read(original, name: "physical-completed-admission-cold-original-chapter40")
    originalBodyObserved = true
    try sourceToolsRequire(coldLaunchCount == 2 && candidateEntryTapCount == 1 && originalEntryTapCount == 1,
        "Only the two explicitly selected cold reader entries may occur", app: app)
    app.terminate()
    try sourceToolsRequire(app.wait(for: .notRunning, timeout: 10), "Leave the original App stopped for exact independent postproof", app: nil)
}

/// Runner-only preproof binds the stopped original phone library. This
/// selects one real re-search, never a candidate or source-definition edit.
/// UI PASS covers the returned tap and scrolled terminal projection only.
/// The optional same-snapshot trace witness binds the visible projection;
/// real acquisition and persisted source versions still require external proof.
func testPhysicalExistingRealBaiduSwitchSheetResearchPreservesScrolledCandidateTerminalProjection() throws {
    struct Source: Decodable { let id: String; let name: String; let enabled: Bool }
    struct Preproof: Decodable {
        let schemaVersion: Int
        let policy: String
        let capturedAtUTC: String
        let targetUDID: String
        let bundleID: String
        let snapshotSHA256: String
        let protectedSHA256: [String: String]
        let sourcePackageSHA256: String
        let sourcePackageBytes: Int
        let sources: [Source]
        let sourceId: String
        let bookId: String
        let title: String
        let originalChapterIndex: UInt32
        let originalScalarOffset: UInt64
        let originalProgressLabel: String
        let originalShelfBookIds: [String]
        let originalCompletedTaskCount: Int
        let originalFailedTaskCount: Int
        let originalPhysicalBodyCount: Int
        let pendingOperationCount: Int
        let pendingOperationIDs: [String]
        let pendingOperations: [PendingOperation]
        let independentFullPostproofRequired: Bool
    }
#if targetEnvironment(simulator)
    XCTFail("This re-search requires the original physical iPhone library")
    throw SourceToolsFailure.prerequisite
#endif
    let environment = ProcessInfo.processInfo.environment
    let raw = try XCTUnwrap(environment["READER_PHYSICAL_SWITCH_RESEARCH_PREPROOF_JSON"])
    let expectedSHA = try XCTUnwrap(environment["READER_PHYSICAL_SWITCH_RESEARCH_PREPROOF_SHA256"])
    let snapshotSHA = try XCTUnwrap(environment["READER_PHYSICAL_SWITCH_RESEARCH_SNAPSHOT_SHA256"])
    let target = try XCTUnwrap(environment["READER_PHYSICAL_TARGET_UDID"])
    let sourceID = "https://dushu.baidu.com/"
    let bookID = "https://boxnovel.baidu.com/boxnovel/wiseapi/chapterList?bookid=4305547728&pageNum=1&order=asc&site="
    let identity = sourceID + "|" + bookID
    let pendingOperationID = "0ad35be2-67cd-43a0-b4b4-34e98814e40d"
    let pendingBookID = "https://boxnovel.baidu.com/boxnovel/wiseapi/chapterList?bookid=4345127024&pageNum=1&order=asc&site="
    let bytes = Data(raw.utf8)
    func isSHA(_ value: String) -> Bool {
        value.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil
    }
    try sourceToolsRequire(bytes.count <= 32 * 1024 && isSHA(expectedSHA)
        && SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() == expectedSHA,
        "Require the exact fresh external re-search preproof before launching the original App", app: nil)
    let proof = try JSONDecoder().decode(Preproof.self, from: bytes)
    let timestamp = ISO8601DateFormatter()
    timestamp.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let captured = timestamp.date(from: proof.capturedAtUTC)
        ?? ISO8601DateFormatter().date(from: proof.capturedAtUTC)
    let protectedKeys: Set<String> = ["library", "files", "sources", "ledger", "originalBook",
        "originalProgress", "originalTasks", "originalBodies", "sourceBooks", "readingDocuments", "sourceSwitchTransactions"]
    let knownSources: [String: String] = [sourceID: "百度小说", "https://m.idejian.com": "得间小说", "http://199.33.126.51": "👍 同人圈"]
    let enabledSources = proof.sources.filter(\.enabled)
    let enabledSourceIDs = Set(enabledSources.map(\.id))
    try sourceToolsRequire(UIDevice.current.userInterfaceIdiom == .phone && environment["SIMULATOR_UDID"] == nil
        && proof.schemaVersion == 2 && proof.policy == "physical-real-baidu-switch-research-v2"
        && captured.map { (0...1800).contains(Date().timeIntervalSince($0)) } == true
        && target.range(of: #"^(?:[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}|[0-9A-Fa-f]{40})$"#, options: .regularExpression) != nil
        && proof.targetUDID == target && proof.bundleID == "io.reader.minliny.free"
        && isSHA(snapshotSHA) && proof.snapshotSHA256 == snapshotSHA
        && Set(proof.protectedSHA256.keys) == protectedKeys && proof.protectedSHA256.values.allSatisfy(isSHA)
        && proof.sourcePackageBytes == 5606
        && proof.sourcePackageSHA256 == "f26fa3bd2c9928f8a40a374e5af09dd747a484ff5094f8baf19b880c6f8ea322"
        && proof.sources.count == 3 && Set(proof.sources.map(\.id)).count == proof.sources.count
        && enabledSourceIDs == Set([sourceID, "https://m.idejian.com"])
        && enabledSources.allSatisfy({ !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
        && proof.sources.allSatisfy({ knownSources[$0.id] == $0.name && $0.enabled == ($0.id != "http://199.33.126.51") })
        && proof.sourceId == sourceID && proof.bookId == bookID && proof.title == "剑来"
        && proof.originalChapterIndex == 40 && proof.originalScalarOffset == 0
        && proof.originalProgressLabel.range(of: #"^(?:[0-9]{1,2}|100)%$"#, options: .regularExpression) != nil
        && proof.originalShelfBookIds.contains(bookID)
        && Set(proof.originalShelfBookIds).count == proof.originalShelfBookIds.count
        && proof.originalCompletedTaskCount == 50 && proof.originalFailedTaskCount == 1
        && proof.originalPhysicalBodyCount == 57
        && proof.pendingOperationCount == 1 && proof.pendingOperationIDs == [pendingOperationID]
        && proof.pendingOperations.count == 1 && proof.pendingOperations.allSatisfy({ pending in
            pending.operationID == pendingOperationID && pending.method == "bookshelf.add"
                && pending.scope == "shelf-add:" + sourceID + "|" + pendingBookID
                && pending.commandSHA256 == "b8da0dd291ca82d63ba2afb88a9e371a280cfd130317c6d7e5e167f0e93a8f82"
                && !pending.completed && !pending.resultPresent && !pending.failurePresent
                && pending.sourceId == sourceID && pending.bookId == pendingBookID && pending.title == "等到鸢尾纯白"
        })
        && proof.independentFullPostproofRequired,
        "Bind the fresh stopped original sources, admitted Baidu book, exact original position and all protected data, retaining only the exact original unknown Host add and its raw command SHA; never provision, settle, clear or repair these prerequisites", app: nil)
    let preproof = XCTAttachment(data: bytes, uniformTypeIdentifier: "public.json")
    preproof.name = "physical-real-switch-research-external-preproof"; preproof.lifetime = .keepAlways; add(preproof)
    let app = XCUIApplication(bundleIdentifier: proof.bundleID)
    #if DEBUG
    let traceRunID = UUID().uuidString.lowercased()
    app.launchEnvironment["READER_V4_SEARCH_TRACE_MODE"] = "physical-v4-04-search-trace-v1"
    app.launchEnvironment["READER_V4_SEARCH_TRACE_RUN_ID"] = traceRunID
    #endif
    try sourceToolsRequire(app.state == .notRunning, "Capture the external original-library proof with the App stopped", app: app)
    func button(_ identifier: String) throws -> XCUIElement {
        let matches = app.buttons.matching(NSPredicate(format: "identifier == %@", identifier))
        try sourceToolsRequire(matches.count == 1, "Require one exact native action: " + identifier, app: app)
        return matches.element
    }
    func tap(_ value: XCUIElement) throws {
        try sourceToolsRequire(value.isEnabled && value.isHittable,
            "The exact native action must be enabled and hittable; no alternate action or coordinate fallback", app: app)
        value.tap()
    }
    func controls() throws {
        if !app.buttons["reader-more"].isHittable {
            app.textViews["reading-body"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        }
        try sourceToolsWait("The original reading session must expose its normal controls", timeout: 10) { app.buttons["reader-more"].isHittable }
    }
    func shelfBookIds() -> [String] {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "book-"))
            .allElementsBoundByIndex.map { String($0.identifier.dropFirst("book-".count)) }.sorted()
    }
    func hideControls() throws {
        let hide = app.buttons["收起阅读控制"]
        if hide.exists { try tap(hide) }
        try sourceToolsWait("Hide reading controls before observing the actual body and progress footer", timeout: 10) {
            !hide.exists && !app.buttons["reader-more"].isHittable
        }
    }
    func requireOriginalReadingIdentity() throws {
        let book = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "reading-book:" + identity))
        let chapter = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "reading-chapter:"))
        try sourceToolsRequire(book.count == 1 && book.element.label == proof.title && chapter.count == 1
            && chapter.element.identifier == "reading-chapter:" + String(proof.originalChapterIndex),
            "Visible reading controls must expose the exact original source/book/chapter identity", app: app)
    }
    func originalVisibleBody() throws -> String {
        try hideControls()
        let body = app.textViews["reading-body"]
        assertNativeBody(body, in: app, timeout: 180)
        let footer = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "reading-progress"))
        try sourceToolsRequire(footer.count == 1 && footer.element.isHittable
            && footer.element.label == proof.originalProgressLabel,
            "With controls hidden, the exact visible original percentage must match the external baseline; scalar comparison remains external", app: app)
        return try XCTUnwrap(body.value as? String)
    }
    var observations = [[String: Any]]()
    var researchTapCount = 0
    var nativeScrollCount = 0
    var observationPhase = "before-native-scroll"
    var observedSearching = false
    var observedPreviousCandidateDuringSearch = false
    var researchReturnedUptime: TimeInterval?
    func attachObservations(_ name: String) throws {
        var facts: [String: Any] = ["preproofSHA256": expectedSHA, "snapshotSHA256": snapshotSHA,
            "originalIdentity": identity, "researchTapCount": researchTapCount, "nativeScrollCount": nativeScrollCount,
            "observations": observations, "uiPassScope": "USER_TAP_AND_TERMINAL_PROJECTION_ONLY",
            "observedSearching": observedSearching, "observedPreviousCandidateDuringSearch": observedPreviousCandidateDuringSearch,
            "instantaneousRetainedCandidateBoundary": observedPreviousCandidateDuringSearch ? "Observed in a public snapshot; not an atomic callback trace" : "OPEN: no intermediate previous-candidate state was naturally observed",
            "independentFullOriginalDataPostproofRequired": true,
            "boundary": "One real native candidate scroll followed by one explicit native re-search tap. UI PASS proves only the returned tap and scrolled terminal candidate/timing projection. Source search uses non-durable Core reads, so the durable Host journal cannot prove one new request per source or the generation of displayed milliseconds. Without a separately captured real transport/request trace, per-source fresh acquisition and timing generation remain OPEN; equal old/new ms cannot prove freshness. Native position checks cover chapter, percentage and visible body; exact scalar retention requires external snapshots. Reading lifecycle/time metadata and source_books discovery publications may change; every difference requires full external database/file attribution, retaining any strict-comparison FAIL. No candidate selection, source switch, source-definition mutation, delay, response injection or re-search retry."]
        if let researchReturnedUptime { facts["researchTapReturnedUptime"] = researchReturnedUptime }
        let value = try JSONSerialization.data(withJSONObject: facts, options: [.sortedKeys])
        let attachment = XCTAttachment(data: value, uniformTypeIdentifier: "public.json")
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    addTeardownBlock {
        try attachObservations("physical-real-switch-research-observation-and-postproof-boundary")
        // Close only known read hosts. A failed method never taps a candidate,
        // repeats a re-search or uses an uncertain pending action to recover.
        let close = app.buttons.matching(NSPredicate(format: "identifier == %@", "online-switch-close"))
        if app.state == .runningForeground, close.count == 1, close.element.isEnabled, close.element.isHittable { close.element.tap() }
        if app.state == .runningForeground, app.textViews["reading-body"].exists,
           !app.buttons["online-switch-close"].exists { self.leaveReader(app.textViews["reading-body"], in: app) }
        if app.state != .notRunning { app.terminate() }
    }
    app.launch()
    try sourceToolsWait("Require the complete original unfiltered shelf; never admit another book for this method", timeout: 25) {
        app.buttons["更多书架操作"].exists && !app.textFields["shelf-filter"].exists
            && shelfBookIds() == proof.originalShelfBookIds.sorted()
    }
    try tap(try button("book-" + bookID))
    let body = app.textViews["reading-body"]
    try sourceToolsWait("The original reading route must appear before observing its two accessibility states", timeout: 180) {
        body.exists || app.buttons["reader-more"].isHittable
    }
    let originalBody = try originalVisibleBody()
    try controls(); try requireOriginalReadingIdentity()
    try tap(try button("reader-more"))
    let route = app.buttons.matching(NSPredicate(format: "label == %@", "切换书源"))
    try sourceToolsRequire(route.count == 1, "Open only the original reading session's source-switch sheet", app: app)
    try tap(route.element)

    struct SearchTraceProof: Decodable {
        let r: String; let g: String; let n: Int; let e: Int; let f: Int
        let s: String; let h: String; let v: Int
        var fields: [String: Any] {
            ["r": r, "g": g, "n": n, "e": e, "f": f, "s": s, "h": h, "v": v]
        }
    }
    struct Row {
        let identifier: String
        let sourceID: String
        let label: String
        let milliseconds: Int?
        let previous: Bool
        let frame: CGRect
    }
    struct Observation {
        let snapshotOrdinal: Int
        let snapshotBeganUptime: TimeInterval
        let snapshotReturnedUptime: TimeInterval
        let rows: [Row]
        let viewport: CGRect
        let searching: Bool
        let settled: Bool
        let traceProof: SearchTraceProof?
        let traceProofBytes: Data?
        var anchor: Row? { rows.first { $0.frame.intersection(viewport).height >= 12 } }
    }
    let timingPattern = try NSRegularExpression(pattern: #"[0-9]+ ms"#)
    func capture() throws -> Observation? {
        let began = ProcessInfo.processInfo.systemUptime
        let tree = try app.snapshot()
        var nodes: [(snapshot: any XCUIElementSnapshot, path: String)] = []
        func collect(_ snapshot: any XCUIElementSnapshot, path: String) {
            nodes.append((snapshot, path))
            for (index, child) in snapshot.children.enumerated() { collect(child, path: path + "/" + String(index)) }
        }
        collect(tree, path: "root")
        let prefix = "online-switch-candidate:"
        let candidates = nodes.filter { $0.snapshot.elementType == .button && $0.snapshot.identifier.hasPrefix(prefix) }
        let scrolls = nodes.filter { node in
            node.snapshot.elementType == .scrollView && node.snapshot.frame.width > 100 && node.snapshot.frame.height > 100
                && candidates.contains { $0.path.hasPrefix(node.path + "/") }
        }
        guard let viewport = scrolls.map({ $0.snapshot.frame.intersection(tree.frame) }).filter({ !$0.isNull && !$0.isInfinite && $0.width > 100 && $0.height > 100 }).min(by: { $0.height < $1.height }) else { return nil }
        let fields = nodes.filter { $0.snapshot.elementType == .textField }
        let close = nodes.filter { $0.snapshot.elementType == .button && $0.snapshot.identifier == "online-switch-close" }
        let owners = nodes.filter { $0.snapshot.identifier.hasPrefix("online-switch-owner:") }
        var traceProof: SearchTraceProof?
        var traceProofBytes: Data?
        #if DEBUG
        // Read only this tree's owner value. A later AX query cannot bind
        // the candidate milliseconds or anchor captured by this snapshot.
        if owners.count == 1, let raw = owners[0].snapshot.value as? String,
           let data = raw.data(using: .utf8), data.count <= 256,
           let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           Set(object.keys) == Set(["r", "g", "n", "e", "f", "s", "h", "v"]),
           let value = try? JSONDecoder().decode(SearchTraceProof.self, from: data),
           value.r == traceRunID, UUID(uuidString: value.g)?.uuidString.lowercased() == value.g,
           (1...2).contains(value.n), (0...value.n).contains(value.f),
           (1...4096).contains(value.e), value.v > 0,
           ["captured", "incomplete"].contains(value.s), isSHA(value.h) {
            traceProof = value; traceProofBytes = data
        }
        #endif
        let stopCount = nodes.filter { $0.snapshot.elementType == .button && $0.snapshot.label == "停止" }.count
        let researchCount = nodes.filter { $0.snapshot.elementType == .button && $0.snapshot.label == "重新搜索" }.count
        let searching = stopCount == 1 && researchCount == 0
        let settled = stopCount == 0 && researchCount == 1
            && !nodes.contains { $0.snapshot.label == "正在查找其他来源" }
        var rows: [Row] = []
        for node in candidates {
            let candidate = node.snapshot
            let candidateIdentity = String(candidate.identifier.dropFirst(prefix.count))
            guard let separator = candidateIdentity.firstIndex(of: "|") else { return nil }
            let candidateSource = String(candidateIdentity[..<separator])
            let candidateBook = String(candidateIdentity[candidateIdentity.index(after: separator)...])
            guard let source = enabledSources.first(where: { $0.id == candidateSource }),
                  let url = URL(string: candidateBook), ["http", "https"].contains(url.scheme?.lowercased() ?? ""), url.host != nil,
                  candidateIdentity != identity, candidate.isEnabled, candidate.label.contains(source.name),
                  candidate.frame.width > 0, candidate.frame.height > 0 else { return nil }
            let matches = timingPattern.matches(in: candidate.label, range: NSRange(candidate.label.startIndex..., in: candidate.label))
            let previous = candidate.label.contains("上次候选")
            let milliseconds: Int?
            if previous {
                guard matches.isEmpty && candidate.label.contains(searching ? "上次候选 · 本次搜索中" : "上次候选 · 本次未确认") else { return nil }
                milliseconds = nil
            } else {
                guard matches.count == 1, let range = Range(matches[0].range, in: candidate.label),
                      let elapsed = Int(candidate.label[range].dropLast(3)) else { return nil }
                milliseconds = elapsed
            }
            rows.append(Row(identifier: candidate.identifier, sourceID: candidateSource, label: candidate.label,
                milliseconds: milliseconds, previous: previous, frame: candidate.frame))
        }
        rows.sort { $0.frame.minY == $1.frame.minY ? $0.frame.minX < $1.frame.minX : $0.frame.minY < $1.frame.minY }
        let valid = app.state == .runningForeground && fields.count == 1 && fields[0].snapshot.value as? String == proof.title
            && close.count == 1 && close[0].snapshot.isEnabled && owners.count == 1
            && owners[0].snapshot.identifier == "online-switch-owner:settled"
            && !nodes.contains { $0.snapshot.elementType == .keyboard || $0.snapshot.elementType == .alert }
            && rows.count >= 2 && Set(rows.map(\.identifier)).count == rows.count && (searching || settled)
        let ordinal = observations.count + 1
        let returned = ProcessInfo.processInfo.systemUptime
        let observation = Observation(snapshotOrdinal: ordinal, snapshotBeganUptime: began, snapshotReturnedUptime: returned,
            rows: rows, viewport: viewport, searching: searching, settled: settled,
            traceProof: traceProof, traceProofBytes: traceProofBytes)
        var observationFacts: [String: Any] = ["snapshotOrdinal": ordinal,
            "snapshotBeganUptime": began, "snapshotReturnedUptime": returned,
            "phase": observationPhase, "valid": valid, "searching": searching, "settled": settled,
            "viewport": String(describing: viewport), "anchorIdentifier": observation.anchor?.identifier ?? "<absent>",
            "anchorViewportOffsetY": observation.anchor.map { $0.frame.minY - viewport.minY } ?? 0,
            "rows": rows.map { row -> [String: Any] in ["identifier": row.identifier, "sourceId": row.sourceID,
                "label": row.label, "currentMilliseconds": row.milliseconds.map { $0 as Any } ?? NSNull(), "previousCandidate": row.previous,
                "viewportRelativeFrame": String(describing: row.frame.offsetBy(dx: -viewport.minX, dy: -viewport.minY))] }]
        observationFacts["traceProofSameSnapshot"] = traceProof.map { $0.fields as Any } ?? NSNull()
        observations.append(observationFacts)
        if researchTapCount == 1 && valid && searching {
            observedSearching = true
            observedPreviousCandidateDuringSearch = observedPreviousCandidateDuringSearch || rows.contains(where: \.previous)
        }
        return valid ? observation : nil
    }
    func settled(_ name: String) throws -> Observation {
        observationPhase = name
        var result: Observation?
        var observationFailure: String?
        func observe() -> Bool {
            do {
                if let current = try capture(), current.settled { result = current; return true }
            } catch { observationFailure = String(describing: error); return true }
            return false
        }
        if !observe() {
            let condition = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in observe() }, object: nil)
            try sourceToolsRequire(XCTWaiter.wait(for: [condition], timeout: 180) == .completed,
                "Require the actual real-source re-search terminal: " + name, app: app)
        }
        try sourceToolsRequire(observationFailure == nil && result != nil,
            "The public AX observation must finish without substituting malformed or missing candidates: " + name, app: app)
        keepScreenshot(app, name: name)
        return try XCTUnwrap(result)
    }
    func requireCurrentSourceTimings(_ value: Observation, name: String) throws {
        let current = value.rows.filter { !$0.previous }
        try sourceToolsRequire(Set(current.map(\.sourceID)) == enabledSourceIDs,
            name + ": require actual currently confirmed candidates from both original enabled sources", app: app)
        for source in enabledSources {
            let sourceRows = current.filter { $0.sourceID == source.id }
            try sourceToolsRequire(!sourceRows.isEmpty && sourceRows.allSatisfy { $0.milliseconds != nil }
                && Set(sourceRows.compactMap(\.milliseconds)).count == 1,
                name + ": require one consistent displayed elapsed-time projection for exact current candidate/source identities; freshness is external", app: app)
        }
    }
    let initial = try settled("physical-real-switch-before-native-scroll")
    try sourceToolsRequire(initial.rows.allSatisfy { !$0.previous },
        "Require a complete current baseline before selecting the one explicit real re-search", app: app)
    try requireCurrentSourceTimings(initial, name: "before-scroll")
    let initialAnchor = try XCTUnwrap(initial.anchor)
    let nativeScrolls = app.scrollViews.allElementsBoundByIndex.filter { scroll in
        let frame = scroll.frame.intersection(app.frame)
        return !frame.isNull && scroll.isHittable
            && abs(frame.minX - initial.viewport.minX) <= 2 && abs(frame.minY - initial.viewport.minY) <= 2
            && abs(frame.width - initial.viewport.width) <= 2 && abs(frame.height - initial.viewport.height) <= 2
            && scroll.buttons.matching(NSPredicate(format: "identifier == %@", initialAnchor.identifier)).count == 1
    }
    try sourceToolsRequire(nativeScrolls.count == 1,
        "Require the exact visible native candidate scroll host before one bounded real scroll", app: app)
    let nativeScroll = nativeScrolls[0]
    let scrollHeight = nativeScroll.frame.height
    let distance = min(CGFloat(120), max(CGFloat(50), initialAnchor.frame.height * 0.45))
    try sourceToolsRequire(scrollHeight > 100 && distance < scrollHeight * 0.5,
        "The live candidate viewport must contain the complete bounded native drag", app: app)
    let start = nativeScroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72))
    let end = nativeScroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72 - distance / scrollHeight))
    start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
    nativeScrollCount = 1
    let scrolled = try settled("physical-real-switch-after-one-native-scroll")
    let scrolledAnchor = try XCTUnwrap(scrolled.anchor)
    let before = try settled("physical-real-switch-stable-scrolled-before-explicit-research")
    try sourceToolsRequire(before.rows.allSatisfy { !$0.previous },
        "The same real search must remain settled after the one candidate scroll", app: app)
    try requireCurrentSourceTimings(before, name: "scrolled-before-research")
    let beforeAnchor = try XCTUnwrap(before.anchor)
    try sourceToolsRequire(beforeAnchor.identifier == scrolledAnchor.identifier
        && abs((beforeAnchor.frame.minY - before.viewport.minY) - (scrolledAnchor.frame.minY - scrolled.viewport.minY)) <= 0.25,
        "Two independent public snapshots must show the same settled scrolled anchor within 0.25pt before re-search; a moving or bouncing viewport is insufficient", app: app)
    let movedOriginalRow = initial.rows.contains { old in
        guard let current = before.rows.first(where: { $0.identifier == old.identifier }) else { return false }
        return (old.frame.minY - initial.viewport.minY) - (current.frame.minY - before.viewport.minY) >= 12
    }
    let movedAnchor = beforeAnchor.identifier != initialAnchor.identifier
        || abs((beforeAnchor.frame.minY - before.viewport.minY) - (initialAnchor.frame.minY - initial.viewport.minY)) >= 12
    try sourceToolsRequire(movedOriginalRow && movedAnchor,
        "Real results must produce a genuine nonzero native scroll and moved candidate anchor; short lists or an unmoved viewport fail the prerequisite, with no second drag or manufactured geometry", app: app)
    let research = app.buttons.matching(NSPredicate(format: "label == %@", "重新搜索"))
    try sourceToolsRequire(research.count == 1, "Only one exact native re-search action may be selected", app: app)
    try tap(research.element)
    researchTapCount = 1
    researchReturnedUptime = ProcessInfo.processInfo.systemUptime
    let after = try settled("physical-real-switch-after-one-explicit-research")
    let beforeIDs = before.rows.map(\.identifier)
    let beforeIDSet = Set(beforeIDs)
    try sourceToolsRequire(after.rows.filter { beforeIDSet.contains($0.identifier) }.map(\.identifier) == beforeIDs,
        "Every observed original candidate must retain its complete exact source/book identity and relative order after real re-search", app: app)
    try requireCurrentSourceTimings(after, name: "after")
    let afterAnchor = try XCTUnwrap(after.anchor)
    try sourceToolsRequire(afterAnchor.identifier == beforeAnchor.identifier
        && abs((afterAnchor.frame.minY - after.viewport.minY) - (beforeAnchor.frame.minY - before.viewport.minY)) <= 2,
        "The same actual viewport anchor and intra-row offset must survive explicit re-search within 2pt; never scroll to repair it", app: app)
    for identifier in beforeIDs {
        let matches = app.buttons.matching(NSPredicate(format: "identifier == %@", identifier))
        try sourceToolsRequire(matches.count == 1 && matches.element.isEnabled,
            "Repeated exact selector lookup must resolve one retained candidate without tapping it: " + identifier, app: app)
    }
    #if DEBUG
    func digest(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }
    func frameFields(_ frame: CGRect) -> [String: Double] {
        ["x": Double(frame.minX), "y": Double(frame.minY), "width": Double(frame.width), "height": Double(frame.height)]
    }
    let baseline = [before, scrolled, initial].first { value in
        value.traceProof.map { $0.n == 1 && $0.f == 1 } ?? false
    }
    let generationBound = after.traceProof.map { current in
        guard let original = baseline?.traceProof else { return false }
        return current.n == 2 && current.f == 2 && current.g != original.g && current.v > original.v
    } ?? false
    let sourceTimings = enabledSourceIDs.sorted().compactMap { source -> [String: Any]? in
        guard let milliseconds = after.rows.first(where: { $0.sourceID == source && !$0.previous })?.milliseconds else { return nil }
        return ["sourceIDUTF8SHA256": digest(source), "milliseconds": milliseconds]
    }
    let candidateRows = after.rows.map { row -> [String: Any] in
        ["candidateIdentifierUTF8SHA256": digest(row.identifier), "sourceIDUTF8SHA256": digest(row.sourceID),
         "milliseconds": row.milliseconds.map { $0 as Any } ?? NSNull(), "previousCandidate": row.previous,
         "viewportRelativeFrame": frameFields(row.frame.offsetBy(dx: -after.viewport.minX, dy: -after.viewport.minY))]
    }
    var witness: [String: Any] = ["schemaVersion": 1, "policy": "physical-v4-04-ui-snapshot-timing-witness-v1",
        "timingGenerationBinding": generationBound ? "BOUND" : "INCOMPLETE", "runID": traceRunID,
        "snapshotOrdinal": after.snapshotOrdinal, "snapshotBeganUptime": after.snapshotBeganUptime,
        "snapshotReturnedUptime": after.snapshotReturnedUptime, "researchTapCount": researchTapCount,
        "traceProof": after.traceProof.map { $0.fields as Any } ?? NSNull(),
        "sourceTimings": sourceTimings, "candidateRows": candidateRows, "viewport": frameFields(after.viewport),
        "anchor": ["candidateIdentifierUTF8SHA256": digest(afterAnchor.identifier),
                   "sourceIDUTF8SHA256": digest(afterAnchor.sourceID),
                   "milliseconds": afterAnchor.milliseconds.map { $0 as Any } ?? NSNull(),
                   "previousCandidate": afterAnchor.previous,
                   "viewportOffsetY": Double(afterAnchor.frame.minY - after.viewport.minY)],
        "independentExactTraceSHARequired": true,
        "boundary": "One AX tree supplies the final owner compact, visible source milliseconds, candidate identities and anchor. BOUND requires an earlier same-run n=f=1 compact and this tree's n=f=2 compact with a different g and increasing v. Missing or late compact evidence is INCOMPLETE without changing the candidate/anchor UI result. External trace bytes must match this exact h and v and contain g as the final generation; a later metrics revision with a different SHA cannot substitute. Real network acquisition and Core's persisted source version remain external requirements."]
    if let baseline, let baselineProof = baseline.traceProof {
        witness["baseline"] = ["snapshotOrdinal": baseline.snapshotOrdinal, "traceProof": baselineProof.fields]
    } else { witness["baseline"] = NSNull() }
    let witnessBytes = try JSONSerialization.data(withJSONObject: witness, options: [.sortedKeys])
    let timingWitness = XCTAttachment(data: witnessBytes, uniformTypeIdentifier: "public.json")
    timingWitness.name = "physical-real-switch-research-same-snapshot-timing-witness"
    timingWitness.lifetime = .keepAlways; add(timingWitness)
    if let traceProofBytes = after.traceProofBytes {
        let traceReceipt = XCTAttachment(data: traceProofBytes, uniformTypeIdentifier: "public.json")
        traceReceipt.name = "physical-real-switch-research-private-snapshot-proof"; traceReceipt.lifetime = .keepAlways; add(traceReceipt)
    }
    let traceBoundary = XCTAttachment(string: "Export tmp/ReaderSwitchSearchTrace-" + traceRunID + "/trace.json from the App container after stopping it. A timing-generation witness is accepted only when BOUND and the exported bytes exactly match its same-snapshot h and v, with g as the final generation. Missing compact evidence, a later metrics revision/SHA mismatch, incomplete trace, source-ordinal attribution, fresh acquisition or Core persisted source-version gaps remain INCOMPLETE externally; they do not change this method's candidate/anchor UI result. Fresh v2 preproof must bind the exact retained original unknown bookshelf.add pending operation and every protected identity.")
    traceBoundary.name = "physical-real-switch-research-trace-export-boundary"; traceBoundary.lifetime = .keepAlways; add(traceBoundary)
    #endif
    try tap(try button("online-switch-close"))
    try sourceToolsWait("Close only the read-only candidate sheet", timeout: 10) { !app.buttons["online-switch-close"].exists }
    let returnedBody = try originalVisibleBody()
    try sourceToolsRequire(returnedBody == originalBody,
        "Returning from discovery must retain the original visible body without source admission or chapter navigation", app: app)
    keepScreenshot(app, name: "physical-real-switch-research-returned-original-baidu-body")
    try controls(); try requireOriginalReadingIdentity()
    leaveReader(body, in: app)
    try sourceToolsWait("Return to the complete original shelf without adding or switching any book", timeout: 20) {
        app.buttons["更多书架操作"].exists && !app.textFields["shelf-filter"].exists
            && shelfBookIds() == proof.originalShelfBookIds.sorted()
    }
    app.terminate()
    try sourceToolsRequire(app.wait(for: .notRunning, timeout: 10),
        "Leave the original App stopped for the required independent full-data postproof", app: app)
}

func selectProvisionedSourcePackage(in app: XCUIApplication) {
    // Use only the system browser's App Documents location. Locale aliases
    // below identify native controls, never alternative source inputs.
    let picker = app.navigationBars["FullDocumentManagerViewControllerNavigationBar"]
    let readerFolderTitle = picker.buttons.matching(NSPredicate(format: "label == 'Reader' OR label BEGINSWITH 'Reader,'")).firstMatch
    if !app.navigationBars["Reader"].waitForExistence(timeout: 3) && !readerFolderTitle.exists {
        let browse = firstExistingButton(in: app, labels: ["浏览", "Browse"], timeout: 3)
        if let browse { browse.tap() }
        let deviceNames = ["我的 iPhone", "我的iPhone", "On My iPhone", "我的 iPad", "我的iPad", "On My iPad"]
        if !deviceNames.contains(where: { app.navigationBars[$0].exists }) {
            let device = app.cells.containing(NSPredicate(format: "label IN %@", deviceNames)).firstMatch
            XCTAssertTrue(device.waitForExistence(timeout: 15), "Open the actual on-device Documents browser.\n" + app.debugDescription)
            device.tap()
        }
        let folder = app.cells.containing(.staticText, identifier: "Reader").firstMatch
        XCTAssertTrue(folder.waitForExistence(timeout: 10), "The provisioned Reader Documents folder is required.\n" + app.debugDescription)
        folder.tap()
    }
    let file = app.cells.containing(NSPredicate(format: "label == %@ OR label == %@", "Reader-real-sources.json", "Reader-real-sources")).firstMatch
    XCTAssertTrue(file.waitForExistence(timeout: 15), "Missing provisioned Reader-real-sources.json is FAIL; never paste or generate a replacement.\n" + app.debugDescription)
    file.tap()
    if let open = firstExistingButton(in: app, labels: ["打开", "Open"], timeout: 2) { open.tap() }
}

func assertNativeBody(_ body: XCUIElement, in app: XCUIApplication, timeout: TimeInterval) {
    XCTAssertTrue(body.waitForExistence(timeout: timeout), "Actual admitted native body is required.\n" + app.debugDescription)
    waitFor(body, timeout: 15, message: "The native reading body must be visible and contain actual nonempty text") { element in
        guard element.exists, element.isHittable, let value = element.value as? String else { return false }
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return !text.isEmpty && text != "小说正文"
    }
}

func leaveReader(_ body: XCUIElement, in app: XCUIApplication) {
    let leave = app.buttons["leave-reader"]
    if !leave.exists || !leave.isHittable { body.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap() }
    waitFor(leave, timeout: 10, message: "The existing native reading controls must expose the normal exit") { $0.exists && $0.isHittable }
    leave.tap()
}

func firstExistingButton(in app: XCUIApplication, labels: [String], timeout: TimeInterval) -> XCUIElement? {
    for label in labels {
        let button = app.buttons[label].firstMatch
        if button.waitForExistence(timeout: timeout) { return button }
    }
    return nil
}

func waitFor(_ element: XCUIElement, timeout: TimeInterval, message: String,
                     predicate: @escaping (XCUIElement) -> Bool) {
    let condition = NSPredicate { object, _ in
        guard let element = object as? XCUIElement else { return false }
        return predicate(element)
    }
    let expected = XCTNSPredicateExpectation(predicate: condition, object: element)
    XCTAssertEqual(XCTWaiter.wait(for: [expected], timeout: timeout), .completed, message)
}

func keepScreenshot(_ app: XCUIApplication, name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
}
}
