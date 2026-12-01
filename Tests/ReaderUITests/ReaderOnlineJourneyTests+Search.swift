import XCTest
import UIKit
import CryptoKit

extension ReaderOnlineJourneyTests {
func testExistingRealSearchCanStopBeforeCompletionAndRetainsActualResults() throws {
    let app = XCUIApplication()
    app.launch()
    let shelfMenu = app.buttons["更多书架操作"]
    XCTAssertTrue(shelfMenu.waitForExistence(timeout: 20), app.debugDescription)
    shelfMenu.tap()
    let online = app.buttons["搜索与书源"]
    XCTAssertTrue(online.waitForExistence(timeout: 5), app.debugDescription)
    online.tap()
    let query = app.textFields["online-search-query"]
    XCTAssertTrue(query.waitForExistence(timeout: 10), app.debugDescription)
    let queryValue = query.value as? String
    XCTAssertTrue(queryValue == "书名或作者" || queryValue == "" || queryValue == nil)
    let keyword = ProcessInfo.processInfo.environment["READER_REAL_SEARCH_STOP_KEYWORD"] ?? "剑来"
    query.tap(); query.typeText(keyword)
    app.buttons["online-search-submit"].tap()
    let stop = app.buttons["online-search-stop"]
    guard stop.waitForExistence(timeout: 15), stop.isHittable, stop.isEnabled else {
        let prerequisite = XCTAttachment(string: "The real search completed before its stop control became available; no artificial delay is allowed")
        prerequisite.name = "real-search-stop-prerequisite-unavailable"; prerequisite.lifetime = .keepAlways; add(prerequisite)
        throw XCTSkip("The real search completed before its stop control became available; no artificial delay is allowed")
    }
    stop.tap()
    try sourceToolsWait("The actual search must settle after the one real stop action", timeout: 20) {
        !app.buttons["online-search-stop"].exists
    }
    let candidates = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "online-result:"))
    func visibleCandidateIDs() -> Set<String> {
        Set(candidates.allElementsBoundByIndex.map(\.identifier))
    }
    let stoppedIDs = visibleCandidateIDs()
    let emptyStopped = app.staticTexts["搜索已停止"]
    let partialStopped = app.staticTexts["搜索已停止，可保留已有结果并重新搜索"]
    let stoppedStateVisible = stoppedIDs.isEmpty ? emptyStopped.exists : partialStopped.exists
    XCTAssertTrue(stoppedStateVisible, "The actual stopped state must match whether real candidates arrived before cancellation")
    XCTAssertEqual(query.value as? String, keyword)
    let retry = stoppedIDs.isEmpty ? app.buttons["重新搜索"] : app.buttons["online-research-failed"]
    XCTAssertTrue(retry.exists && retry.isEnabled, "Stopped results need a usable re-search action")
    let facts: [String: Any] = [
        "keyword": keyword,
        "stopTapCount": 1,
        "stoppedStateVisible": stoppedStateVisible,
        "candidateCountAfterStop": stoppedIDs.count,
        "presentation": stoppedIDs.isEmpty ? "empty" : "partial",
        "boundary": "This is one real stop action against the existing enabled source set. Candidate identities are visible UI projections, not a fabricated network response or a claim that every late callback was observed."
    ]
    let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: facts, options: [.prettyPrinted, .sortedKeys]), uniformTypeIdentifier: "public.json")
    attachment.name = "real-search-stop-actual-outcome"; attachment.lifetime = .keepAlways; add(attachment)
    app.buttons["online-open-sources"].tap()
    let backToSearch = app.buttons["online-close-sources"]
    XCTAssertTrue(backToSearch.waitForExistence(timeout: 10))
    backToSearch.tap()
    XCTAssertEqual(visibleCandidateIDs(), stoppedIDs, "Source management must preserve the stopped candidate viewport identities")
    XCTAssertEqual(query.value as? String, keyword)
    XCTAssertTrue(retry.exists && retry.isEnabled)
    retry.tap()
    try sourceToolsWait("The explicit real re-search must settle", timeout: 45) {
        app.buttons["online-search-submit"].exists && !app.buttons["online-search-stop"].exists
    }
    XCTAssertTrue(visibleCandidateIDs().isSuperset(of: stoppedIDs),
                  "Re-search of the same keyword must retain candidates obtained before Stop")
    XCTAssertEqual(query.value as? String, keyword)
    app.buttons["online-close-workspace"].tap()
    XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 10), app.debugDescription)
}

/// Uses only the phone's three saved sources. Both enabled sources must
/// return real candidates while the temporarily enabled third source is
/// still the sole unfinished request; a missed natural window is a skip.
func testExistingRealThreeSourcePartialSearchStopRestoresDisabledSourceAndRetainsCandidates() throws {
#if targetEnvironment(simulator)
    XCTFail("This journey requires the original physical iPhone")
    throw SourceToolsFailure.prerequisite
#endif
#if !DEBUG
    XCTFail("This exact Stop witness requires the opt-in DEBUG search trace")
    throw SourceToolsFailure.prerequisite
#endif
    try sourceToolsRequire(UIDevice.current.userInterfaceIdiom == .phone,
        "Require the original physical phone and its existing source library", app: nil)
    struct Preproof: Decodable {
        let schemaVersion: Int
        let policy: String
        let capturedAtUTC: String
        let targetUDID: String
        let bundleID: String
        let snapshotSHA256: String
        let sourcePackageSHA256: String
        let sourcePackageBytes: Int
        let hostCommandCount: Int
        let hostCommandManifestSHA256: String
        let captureReceiptsSHA256: String
        let coreCommit: String
        let pendingOperationCount: Int
        let pendingOperationIDs: [String]
        let pendingOperations: [PendingOperation]
        let descriptorSHA256: String
        let preparationCommandSHA256: String
        let corePreparationPayloadSHA256: String
        let taskCount: Int
        let completedTaskCount: Int
        let failedTaskCount: Int
        let cancelledTaskCount: Int
        let pausedTaskCount: Int
        let pendingTaskCount: Int
        let inProgressTaskCount: Int
        let physicalBodyCount: Int
        let protectedOriginalHostCommandCount: Int
        let protectedOriginalCompletedTaskCount: Int
        let protectedOriginalFailedTaskCount: Int
        let protectedOriginalPhysicalBodyCount: Int
        let protectedOriginalManifestSHA256: String
        let originalChapterIndex: UInt32
        let originalScalarOffset: UInt32
        let sourceNames: [String: String]
        let sourceValues: [String: String]
        let stoppedPhysicalApp: Bool
        let preserveDataUpdateVerified: Bool
    }
    let environment = ProcessInfo.processInfo.environment
    let rawPreproof = try XCTUnwrap(environment["READER_V4_STOP_PREPROOF_JSON"])
    let expectedPreproofSHA = try XCTUnwrap(environment["READER_V4_STOP_PREPROOF_SHA256"])
    let expectedCoreCommit = try XCTUnwrap(environment["READER_V4_STOP_EXPECTED_CORE_COMMIT"])
    let targetUDID = try XCTUnwrap(environment["READER_PHYSICAL_TARGET_UDID"])
    let preproofBytes = Data(rawPreproof.utf8)
    let actualPreproofSHA = SHA256.hash(data: preproofBytes).map { String(format: "%02x", $0) }.joined()
    try sourceToolsRequire(preproofBytes.count <= 16 * 1024 && actualPreproofSHA == expectedPreproofSHA,
        "Require exact fresh stopped-App external preproof bytes before any source toggle", app: nil)
    let proof = try JSONDecoder().decode(Preproof.self, from: preproofBytes)
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let captured = formatter.date(from: proof.capturedAtUTC) ?? ISO8601DateFormatter().date(from: proof.capturedAtUTC)
    let age = captured.map { Date().timeIntervalSince($0) }
    let originalPendingID = "0ad35be2-67cd-43a0-b4b4-34e98814e40d"
    let pendingSourceID = "https://dushu.baidu.com/"
    let pendingBookID = "https://boxnovel.baidu.com/boxnovel/wiseapi/chapterList?bookid=4345127024&pageNum=1&order=asc&site="
    let originalSourceValues = ["http://199.33.126.51": "0", "https://m.idejian.com": "1", pendingSourceID: "1"]
    let originalSourceNames = ["http://199.33.126.51": "👍 同人圈", "https://m.idejian.com": "得间小说", pendingSourceID: "百度小说"]
    func isLowerHex(_ value: String, length: Int) -> Bool {
        value.utf8.count == length && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }
    let currentCounts = [proof.hostCommandCount, proof.taskCount, proof.completedTaskCount, proof.failedTaskCount,
        proof.cancelledTaskCount, proof.pausedTaskCount, proof.pendingTaskCount, proof.inProgressTaskCount, proof.physicalBodyCount]
    let taskClasses = [proof.completedTaskCount, proof.failedTaskCount, proof.cancelledTaskCount,
        proof.pausedTaskCount, proof.pendingTaskCount, proof.inProgressTaskCount]
    // Bound before summing untrusted decoded integers; the six classes
    // describe the complete fresh task table, not the original subset.
    let currentCountsConsistent = currentCounts.allSatisfy { (0...1_000_000).contains($0) }
        && taskClasses.reduce(0, +) == proof.taskCount
    try sourceToolsRequire(proof.schemaVersion == 3 && proof.policy == "physical-real-three-source-stop-v3"
        && age.map({ (0...600).contains($0) }) == true
        && proof.targetUDID == targetUDID && proof.bundleID == "io.reader.minliny.free"
        && environment["SIMULATOR_UDID"] == nil
        && isLowerHex(proof.snapshotSHA256, length: 64)
        && isLowerHex(proof.hostCommandManifestSHA256, length: 64)
        && isLowerHex(proof.captureReceiptsSHA256, length: 64)
        && isLowerHex(proof.coreCommit, length: 40) && proof.coreCommit == expectedCoreCommit
        && currentCountsConsistent && proof.pendingTaskCount == 0 && proof.inProgressTaskCount == 0,
        "Require the fresh complete-current manifest, capture receipts, exact Runner-expected Core and exhaustive bounded task classifications", app: nil)
    try sourceToolsRequire(proof.protectedOriginalHostCommandCount == 581
        && proof.protectedOriginalCompletedTaskCount == 50 && proof.protectedOriginalFailedTaskCount == 1
        && proof.protectedOriginalPhysicalBodyCount == 57
        && proof.protectedOriginalManifestSHA256 == "566c856f78ae1d7d00dadd050bc9cb1d4c5349e82a4af7e43eb2f9863a92d635"
        && proof.hostCommandCount >= proof.protectedOriginalHostCommandCount
        && proof.completedTaskCount >= proof.protectedOriginalCompletedTaskCount
        && proof.failedTaskCount >= proof.protectedOriginalFailedTaskCount
        && proof.physicalBodyCount >= proof.protectedOriginalPhysicalBodyCount,
        "The complete fresh totals must include the exact independently preserved original 581 Host/50 completed/1 failed/57 body subset", app: nil)
    try sourceToolsRequire(proof.sourcePackageSHA256 == "f26fa3bd2c9928f8a40a374e5af09dd747a484ff5094f8baf19b880c6f8ea322"
        && proof.sourcePackageBytes == 5606
        && proof.pendingOperationCount == 1 && proof.pendingOperationIDs == [originalPendingID]
        && proof.pendingOperations.count == 1
        && proof.pendingOperations.allSatisfy({ pending in
            pending.operationID == originalPendingID && pending.method == "bookshelf.add"
                && pending.scope == "shelf-add:" + pendingSourceID + "|" + pendingBookID
                && pending.commandSHA256 == "b8da0dd291ca82d63ba2afb88a9e371a280cfd130317c6d7e5e167f0e93a8f82"
                && !pending.completed && !pending.resultPresent && !pending.failurePresent
                && pending.sourceId == pendingSourceID && pending.bookId == pendingBookID && pending.title == "等到鸢尾纯白"
        })
        && proof.descriptorSHA256 == "b00559c3fda92b5515e69a4a577e0a50a2c0f3062ced7b1eaa2d92d72ec91e83"
        && proof.preparationCommandSHA256 == "c3feb8f93a79776d5402763d8187b8730ff04b269272339d27fef810f08d8c67"
        && proof.corePreparationPayloadSHA256 == "63b45965e8295bb40ad0a2b649d8d1756e6c65c834c3157563fab2586c0aac58"
        && proof.originalChapterIndex == 40 && proof.originalScalarOffset == 0
        && proof.sourceNames == originalSourceNames && proof.sourceValues == originalSourceValues
        && proof.stoppedPhysicalApp && proof.preserveDataUpdateVerified,
        "Require exact original pending owner, source definitions and protected reader facts before Stop", app: nil)
    let preproofFacts: [String: Any] = [
        "schemaVersion": proof.schemaVersion, "policy": proof.policy,
        "preproofSHA256": expectedPreproofSHA, "snapshotSHA256": proof.snapshotSHA256,
        "currentComplete": ["hostCommandCount": proof.hostCommandCount,
            "hostCommandManifestSHA256": proof.hostCommandManifestSHA256,
            "captureReceiptsSHA256": proof.captureReceiptsSHA256, "coreCommit": proof.coreCommit,
            "taskCount": proof.taskCount, "completedTaskCount": proof.completedTaskCount,
            "failedTaskCount": proof.failedTaskCount, "cancelledTaskCount": proof.cancelledTaskCount,
            "pausedTaskCount": proof.pausedTaskCount, "pendingTaskCount": proof.pendingTaskCount,
            "inProgressTaskCount": proof.inProgressTaskCount, "physicalBodyCount": proof.physicalBodyCount,
            "descriptorSHA256": proof.descriptorSHA256, "preparationCommandSHA256": proof.preparationCommandSHA256,
            "corePreparationPayloadSHA256": proof.corePreparationPayloadSHA256] as [String: Any],
        "protectedOriginal": ["hostCommandCount": proof.protectedOriginalHostCommandCount,
            "completedTaskCount": proof.protectedOriginalCompletedTaskCount,
            "failedTaskCount": proof.protectedOriginalFailedTaskCount,
            "physicalBodyCount": proof.protectedOriginalPhysicalBodyCount,
            "manifestSHA256": proof.protectedOriginalManifestSHA256] as [String: Any],
        "originalPendingOperationID": originalPendingID,
        "originalPendingCommandSHA256": proof.pendingOperations[0].commandSHA256,
        "boundary": "The trusted full proof SHA binds actual current totals, complete Host manifest, capture receipts and the exact Runner-expected Core. Current totals are not the protected original subset. The original b8 add remains unknown; its current continued descriptor and read/revision2 Core intent are independently bound and do not acknowledge that add. External postproof must protect all complete-current Host records/tasks/bodies, both admission descriptors, current Core intent, original unknown command, original source bytes and reader facts, and attribute only authorized changes."
    ]
    let preproofAttachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: preproofFacts,
        options: [.prettyPrinted, .sortedKeys]), uniformTypeIdentifier: "public.json")
    preproofAttachment.name = "physical-real-three-source-stop-v3-external-preproof"
    preproofAttachment.lifetime = .keepAlways; add(preproofAttachment)
    let app = XCUIApplication()
    let traceMode = "physical-v4-02-search-trace-v1"
    let traceRunID = UUID().uuidString.lowercased()
    app.launchEnvironment["READER_V4_SEARCH_TRACE_MODE"] = traceMode
    app.launchEnvironment["READER_V4_SEARCH_TRACE_RUN_ID"] = traceRunID
    try sourceToolsRequire(app.state == .notRunning,
        "The fresh global trace run must use the stopped App from the external preproof", app: app)
    let disabledSourceID = "http://199.33.126.51"
    let enabledSourceIDs = ["https://m.idejian.com", "https://dushu.baidu.com/"]
    let originalLabels = ["online-source:" + disabledSourceID: "👍 同人圈",
        "online-source:https://m.idejian.com": "得间小说", "online-source:https://dushu.baidu.com/": "百度小说"]
    let originalValues = [disabledSourceID: "0", "https://m.idejian.com": "1", "https://dushu.baidu.com/": "1"]
    let keyword = "剑来"
    var sourceWriteReadRevision: Int?
    var sourceWriteOperationID: String?
    var sourceWriteExpectedValue = "1"
    var reconciledSourceOperationIDs = Set<String>()
    var disableTapCount = 0
    var stopTapCount = 0
    func attach(_ name: String, _ facts: [String: Any]) throws {
        let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: facts,
            options: [.prettyPrinted, .sortedKeys]), uniformTypeIdentifier: "public.json")
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    addTeardownBlock {
        try attach("physical-real-three-source-stop-global-trace-run-binding", [
            "mode": traceMode, "runID": traceRunID,
            "rawRelativePath": "tmp/ReaderOnlineSearchTrace-" + traceRunID + "/trace.json",
            "ownerRelativePath": "tmp/ReaderOnlineSearchTrace-" + traceRunID + "/owner.json",
            "boundary": "This identifies only the first launch's opt-in run, including a skipped natural Stop window. Files may be absent before an actual search; their existence is not retirement evidence. Recovery relaunches clear trace mode/run rather than reusing this directory. External raw SHA/version/mode correspondence remains required."
        ])
    }
    func exactToggle(_ sourceID: String) throws -> XCUIElement {
        let matches = app.switches.matching(identifier: "online-source-enabled:" + sourceID)
        try sourceToolsRequire(matches.count == 1, "Require one exact existing source toggle: \(sourceID)", app: app)
        return matches.element
    }
    func sourceValues() throws -> [String: String] {
        try sourceToolsSourceValues(app, sourceIDs: Set(originalValues.keys))
    }
    func sourceState() -> SourceToolsSourceState? { sourceToolsSourceState(app) }
    @discardableResult
    func settleOriginalSourceWrite(_ stage: String) throws -> Int {
        let previousRead = try XCTUnwrap(sourceWriteReadRevision)
        var observedOperation = sourceWriteOperationID != nil
        var changedOperationID: String?
        func persistedValueMatchesWrite() -> Bool {
            let source = app.switches.matching(identifier: "online-source-enabled:" + disabledSourceID)
            return source.count == 1 && source.element.value as? String == sourceWriteExpectedValue
        }
        // rulesMutation may take 120 seconds. A stale, idle 0 immediately
        // after tap cannot finish this wait without a newer persisted read.
        try sourceToolsWait("\(stage): observe the accepted original write, its terminal result or its recovery entry", timeout: 130) {
            guard let status = sourceState() else { return false }
            if !status.operationID.isEmpty {
                if let originalID = sourceWriteOperationID, originalID != status.operationID {
                    changedOperationID = status.operationID; return true
                }
                sourceWriteOperationID = status.operationID; observedOperation = true
            }
            return status.operation == "pending"
                || (status.operation == "terminal" && (observedOperation
                    || (status.revision > previousRead && persistedValueMatchesWrite())))
        }
        try sourceToolsRequire(changedOperationID == nil,
            "\(stage): a different operation must never be recovered or treated as this source write", app: app)
        let observed = try XCTUnwrap(sourceState())
        if observed.operation == "pending" {
            try attach("real-three-source-write-needs-original-recovery", ["stage": stage,
                "operationID": observed.operationID, "sourceReadRevision": observed.revision,
                "boundary": "An unresolved source write is not restoration; only its existing original recovery action may be used once."])
            try sourceToolsRequire(!reconciledSourceOperationIDs.contains(observed.operationID),
                "\(stage): the original write remains unresolved after its one recovery; stop without another source toggle", app: app)
            let notice = app.descendants(matching: .any).matching(identifier: "online-original-operation").firstMatch
            let retry = notice.buttons.matching(identifier: "重试")
            try sourceToolsRequire(notice.exists && notice.staticTexts["原操作待核对"].exists
                && retry.count == 1 && retry.element.isEnabled && retry.element.isHittable
                && sourceState()?.operationID == observed.operationID && sourceState()?.operation == "pending",
                "\(stage): reconcile only this source owner's original pending operation through its existing recovery UI", app: app)
            reconciledSourceOperationIDs.insert(observed.operationID)
            retry.element.tap()
            try sourceToolsWait("\(stage): the one original recovery must reach terminal status; unresolved means stop", timeout: 130) {
                guard let status = sourceState() else { return false }
                if !status.operationID.isEmpty && status.operationID != observed.operationID {
                    changedOperationID = status.operationID; return true
                }
                return status.operation == "terminal"
            }
            try sourceToolsRequire(changedOperationID == nil,
                "\(stage): recovery must retain the original operation identity", app: app)
        }
        try sourceToolsWait("\(stage): require a successful fresh persisted source read after the terminal original write", timeout: 30) {
            guard let status = sourceState() else { return false }
            return status.operation == "terminal" && status.read == "ready" && status.revision > previousRead
                && persistedValueMatchesWrite()
        }
        let confirmed = try XCTUnwrap(sourceState())
        try sourceToolsRequire(confirmed.operation == "terminal" && confirmed.operationID.isEmpty
            && confirmed.read == "ready" && confirmed.revision > previousRead && persistedValueMatchesWrite(),
            "\(stage): neither busy/pending state nor a cached source value proves completion", app: app)
        return confirmed.revision
    }
    func enterSources() throws {
        if app.state == .notRunning {
            // Recovery may reopen source management, never reuse a trace
            // run directory or restart the observed search generation.
            app.launchEnvironment["READER_V4_SEARCH_TRACE_MODE"] = ""
            app.launchEnvironment["READER_V4_SEARCH_TRACE_RUN_ID"] = ""
            app.launch()
        }
        else if app.state != .runningForeground { app.activate() }
        if !app.buttons["online-close-sources"].exists {
            if !app.buttons["online-open-sources"].exists {
                let online = app.buttons["搜索与书源"]
                if !online.exists {
                    let menu = app.buttons["更多书架操作"]
                    try sourceToolsRequire(menu.waitForExistence(timeout: 20) && menu.isHittable,
                        "Restore sources only through the existing shelf menu", app: app)
                    menu.tap()
                }
                try sourceToolsRequire(online.waitForExistence(timeout: 5) && online.isHittable,
                    "The original online workspace must remain reachable", app: app)
                online.tap()
            }
            let sources = app.buttons["online-open-sources"]
            try sourceToolsRequire(sources.waitForExistence(timeout: 10) && sources.isHittable,
                "The original source management entry must remain reachable", app: app)
            sources.tap()
        }
        try sourceToolsRequire(app.buttons["online-close-sources"].waitForExistence(timeout: 10),
            "Require the actual source management page", app: app)
        try sourceToolsWait("The original three source toggles must load", timeout: 15) {
            app.switches.matching(identifier: "online-source-enabled:" + disabledSourceID).count == 1
        }
    }
    func returnToSearch() throws {
        let close = app.buttons["online-close-sources"]
        try sourceToolsRequire(close.exists && close.isHittable, "Return through the existing source-page control", app: app)
        close.tap()
        try sourceToolsRequire(app.textFields["online-search-query"].waitForExistence(timeout: 10),
            "Return to the same real search workspace", app: app)
    }
    func restoreOriginalSources(returnToShelf: Bool) throws {
        // No source mutation can precede the captured pre-enable read.
        // Leave the UI untouched when a prerequisite failed before it.
        guard sourceWriteReadRevision != nil else { return }
        try enterSources()
        let settledRead = try settleOriginalSourceWrite("Before restoration")
        let bad = try exactToggle(disabledSourceID)
        let value = bad.value as? String
        try sourceToolsRequire(value == "0" || value == "1", "The exact temporary source must remain readable for restoration", app: app)
        if value == "1" {
            let scroll = app.scrollViews["online-source-scroll"]
            for _ in 0..<3 {
                if sourceToolsVisibleSourceToggle(app, sourceID: disabledSourceID, sourceIDs: Set(originalValues.keys)) != nil { break }
                try sourceToolsRequire(scroll.exists && scroll.isHittable, "Use only the real source list to reveal its original toggle", app: app)
                scroll.swipeDown()
            }
            for _ in 0..<3 {
                if sourceToolsVisibleSourceToggle(app, sourceID: disabledSourceID, sourceIDs: Set(originalValues.keys)) != nil { break }
                try sourceToolsRequire(scroll.exists && scroll.isHittable, "Use only the real source list to reveal its original toggle", app: app)
                scroll.swipeUp()
            }
            try sourceToolsRequire(disableTapCount == 0 && sourceState()?.operation == "terminal"
                && sourceState()?.revision == settledRead,
                "A new disable may follow only the terminal original write and its fresh read; never repeat an unresolved disable", app: app)
            var enabledValues = originalValues; enabledValues[disabledSourceID] = "1"
            try sourceToolsDisableExactVisibleSource(app, sourceID: disabledSourceID, labels: originalLabels,
                values: enabledValues, readRevision: settledRead, tapCount: &disableTapCount) {
                sourceWriteReadRevision = settledRead; sourceWriteOperationID = nil; sourceWriteExpectedValue = "0"
            }
        }
        let restoredRead = try settleOriginalSourceWrite("Confirm disabled restoration")
        try sourceToolsRequire((bad.value as? String) == "0" && bad.isEnabled,
            "Only a terminal write and its fresh persisted disabled value confirm this source restoration", app: app)
        try sourceToolsRequire(try sourceToolsSourceLabels(app) == originalLabels && sourceValues() == originalValues,
            "Restoration must keep the exact three names/identities, disable only the original bad source and retain both enabled good sources", app: app)
        try attach("real-three-source-stop-restored-original-source-state", ["sourceValues": try sourceValues(),
            "returnToShelf": returnToShelf, "scenarioStopTapCount": stopTapCount,
            "disableTapCount": disableTapCount, "sourceReadRevision": restoredRead,
            "originalRecoveryOperationIDs": reconciledSourceOperationIDs.sorted(),
            "boundary": "Only the original disabled source may be toggled, after terminal original-operation status and a newer successful source.list projection. Full source definitions, database integrity and all 50 downloads require the runner's independent persisted snapshots."])
        try returnToSearch()
        if returnToShelf {
            let close = app.buttons["online-close-workspace"]
            try sourceToolsRequire(close.exists && close.isHittable, "Close the real workspace after exact source restoration", app: app)
            close.tap()
            try sourceToolsRequire(app.buttons["更多书架操作"].waitForExistence(timeout: 15),
                "Restoration must return to the original shelf", app: app)
        }
    }
    // XCTest executes this throwing teardown on both failure and XCTSkip.
    // It never treats an unavailable page or failed restore as success.
    addTeardownBlock {
        try restoreOriginalSources(returnToShelf: true)
    }

    app.launch()
    try enterSources()
    try sourceToolsRequire(app.staticTexts.matching(identifier: "online-search-trace-owner").count == 1,
        "Require the global workspace's one opt-in trace owner before changing the original source", app: app)
    try sourceToolsWait("Require a successful persisted initial source read with no unresolved source operation", timeout: 15) {
        guard let status = sourceState() else { return false }
        return status.revision > 0 && status.read == "ready" && status.operation == "terminal"
    }
    try sourceToolsRequire(try sourceToolsSourceLabels(app) == originalLabels && sourceValues() == originalValues,
        "Require the phone's exact original disabled/enabled three-source state before any change", app: app)
    try sourceToolsRequire(!app.textViews["online-source-draft"].exists,
        "An existing source draft must remain untouched", app: app)
    let bad = try exactToggle(disabledSourceID)
    try sourceToolsRequire(bad.isHittable && bad.isEnabled, "The original disabled source must be reachable without a substitute", app: app)
    sourceWriteReadRevision = try XCTUnwrap(sourceState()).revision
    bad.tap()
    try settleOriginalSourceWrite("Temporarily enable the original disabled source")
    try sourceToolsRequire((bad.value as? String) == "1" && bad.isEnabled,
        "The temporary enable must have a terminal original write and a fresh persisted enabled value", app: app)
    var mixedValues = originalValues; mixedValues[disabledSourceID] = "1"
    try sourceToolsRequire(try sourceValues() == mixedValues, "Only the existing disabled source may change for this search", app: app)
    try returnToSearch()
    let query = app.textFields["online-search-query"]
    let queryValue = query.value as? String
    let candidates = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "online-result:"))
    func candidateIDs() -> Set<String> { Set(candidates.allElementsBoundByIndex.map(\.identifier)) }
    func bothGoodSourcesReturned(_ ids: Set<String>) -> Bool {
        enabledSourceIDs.allSatisfy { sourceID in ids.contains { $0.hasPrefix("online-result:" + sourceID + "|") } }
    }
    try sourceToolsRequire((queryValue == nil || queryValue == "" || queryValue == "书名或作者") && candidateIDs().isEmpty,
        "The one real search must start with an empty query and no retained candidates from another generation", app: app)
    query.tap(); query.typeText(keyword)
    let submit = app.buttons["online-search-submit"]
    try sourceToolsRequire(submit.exists && submit.isHittable && submit.isEnabled, "Submit this one real mixed-source search", app: app)
    let stop = app.buttons["online-search-stop"]
    let progressLabel = "正在搜索 · 已返回 2/3 个书源"
    struct StopSnapshotNode {
        let element: any XCUIElementSnapshot
        let path: String
        let windows: [String]
    }
    typealias StopObservation = (ids: Set<String>, ready: Bool, settled: Bool, keyboardAbsent: Bool, facts: [String: Any])
    func valid(_ rect: CGRect) -> Bool {
        !rect.isNull && !rect.isInfinite && rect.width > 0 && rect.height > 0
            && [rect.minX, rect.minY, rect.maxX, rect.maxY].allSatisfy(\.isFinite)
    }
    func rectFacts(_ rect: CGRect) -> [String: Any] {
        var facts: [String: Any] = ["description": String(describing: rect), "valid": valid(rect)]
        if valid(rect) { facts["x"] = rect.minX; facts["y"] = rect.minY; facts["width"] = rect.width; facts["height"] = rect.height }
        return facts
    }
    func captureStopObservation() throws -> StopObservation {
        let foreground = app.state == .runningForeground
        let began = ProcessInfo.processInfo.systemUptime
        let tree = try app.snapshot()
        let returned = ProcessInfo.processInfo.systemUptime
        var nodes = [StopSnapshotNode]()
        func collect(_ element: any XCUIElementSnapshot, path: String, windows: [String]) {
            let ancestors = element.elementType == .window ? windows + [path] : windows
            nodes.append(StopSnapshotNode(element: element, path: path, windows: ancestors))
            for (index, child) in element.children.enumerated() {
                collect(child, path: path + "/" + String(index), windows: ancestors)
            }
        }
        collect(tree, path: "root", windows: [])
        let stops = nodes.filter { $0.element.elementType == .button && $0.element.identifier == "online-search-stop" }
        let queries = nodes.filter { $0.element.elementType == .textField && $0.element.identifier == "online-search-query" }
        let stopNode = stops.count == 1 ? stops.first : nil
        let queryNode = queries.count == 1 ? queries.first : nil
        let windows = nodes.filter { $0.element.elementType == .window && queryNode?.windows.contains($0.path) == true }
        let mainWindow = windows.count == 1 ? windows.first : nil
        let frame = stopNode?.element.frame ?? .null, queryFrame = queryNode?.element.frame ?? .null
        let appFrame = tree.frame, windowFrame = mainWindow?.element.frame ?? .null
        let viewport = appFrame.intersection(windowFrame)
        let ids = Set(nodes.filter { $0.element.elementType == .button && $0.element.identifier.hasPrefix("online-result:") }.map { $0.element.identifier })
        var witnesses = [String: String]()
        for sourceID in enabledSourceIDs {
            witnesses[sourceID] = ids.sorted().first { $0.hasPrefix("online-result:" + sourceID + "|") }
        }
        let keyboardAbsent = !nodes.contains { $0.element.elementType == .keyboard }
        let conditions: [String: Bool] = [
            "runningForegroundBeforeSnapshot": foreground,
            "noAlert": !nodes.contains { $0.element.elementType == .alert },
            "noSheet": !nodes.contains { $0.element.elementType == .sheet },
            "keyboardAbsent": keyboardAbsent, "uniqueStop": stops.count == 1, "uniqueQuery": queries.count == 1,
            "exactStopLabel": stopNode?.element.label == "停止", "uniqueQueryWindow": windows.count == 1,
            "sameUniqueWindow": mainWindow != nil && stopNode?.windows == queryNode?.windows,
            "stopEnabled": stopNode?.element.isEnabled == true, "queryEnabled": queryNode?.element.isEnabled == true,
            "sameKeyword": queryNode?.element.value as? String == keyword,
            "exactPublicProgressInWindow": mainWindow.map { window in nodes.contains { $0.windows.contains(window.path) && $0.element.label == progressLabel } } ?? false,
            "bothActualSourceWitnesses": witnesses.count == enabledSourceIDs.count,
            "finiteFrames": [frame, queryFrame, appFrame, windowFrame, viewport].allSatisfy(valid),
            "stopFullyVisible": valid(viewport) && viewport.insetBy(dx: 1, dy: 1).contains(frame),
            "queryFullyVisible": valid(viewport) && viewport.contains(queryFrame),
            "sameRow": valid(frame) && valid(queryFrame) && abs(frame.midY - queryFrame.midY) <= 2,
            "stopRightOfQuery": valid(frame) && valid(queryFrame) && frame.minX > queryFrame.maxX
        ]
        func identity(_ node: StopSnapshotNode) -> [String: Any] {
            ["path": node.path, "windowPaths": node.windows, "identifier": node.element.identifier,
             "label": node.element.label, "enabled": node.element.isEnabled, "frame": rectFacts(node.element.frame)]
        }
        let ready = conditions.values.allSatisfy { $0 }
        let settled = stops.isEmpty && nodes.contains { $0.element.elementType == .button && $0.element.identifier == "online-search-submit" }
        return (ids, ready, settled, keyboardAbsent, ["snapshotBeganUptime": began, "snapshotReturnedUptime": returned,
            "evaluatedUptime": ProcessInfo.processInfo.systemUptime, "conditions": conditions,
            "candidateIDs": ids.sorted(), "actualSourceWitnesses": witnesses,
            "stops": stops.map(identity), "queries": queries.map(identity), "queryWindows": windows.map(identity),
            "queryValue": queryNode?.element.value as? String ?? "<unavailable>",
            "appFrame": rectFacts(appFrame), "viewport": rectFacts(viewport), "ready": ready, "searchSettled": settled])
    }
    var observations = [[String: Any]]()
    var acceptedObservation: StopObservation?
    var lastObservedIDs = Set<String>()
    var observationError: String?
    var keyboardDismissed = false
    var observationFinished = false
    var submitReturnedUptime = 0.0
    var stopDispatchAttemptUptime: TimeInterval?
    var stopDispatchReturnedUptime: TimeInterval?
    var observationAttached = false
    var observationMode = "immediate"
    var windowResult: XCTWaiter.Result = .completed
    func observeStopWindow() -> Bool {
        if observationFinished { return true }
        do {
            let observed = try captureStopObservation()
            observations.append(observed.facts)
            lastObservedIDs = observed.ids
            let elapsed = ProcessInfo.processInfo.systemUptime - submitReturnedUptime
            keyboardDismissed = keyboardDismissed || (observed.keyboardAbsent && elapsed <= 5)
            if observed.ready { acceptedObservation = observed }
            observationFinished = observed.ready || observed.settled
                || (!keyboardDismissed && elapsed >= 5)
        } catch {
            observationError = String(describing: error); observationFinished = true
        }
        return observationFinished
    }
    func keepStopObservation(_ name: String) throws {
        var facts: [String: Any] = ["keyword": keyword, "requiredPublicProgress": progressLabel,
            "observedCandidateIDs": acceptedObservation?.ids.sorted() ?? lastObservedIDs.sorted(),
            "stopTapCount": stopTapCount, "observation": String(describing: windowResult),
            "stopDispatchAttempted": stopDispatchAttemptUptime != nil, "stopTapCallReturned": stopDispatchReturnedUptime != nil,
            "observationMode": observationMode, "submitReturnedUptime": submitReturnedUptime,
            "keyboardDismissedWithinFiveSeconds": keyboardDismissed, "observations": observations,
            "boundary": "One snapshot tree per observation; paths and semantic identifiers are not opaque AX identities. stopTapCount counts returned Stop-relative tap calls; a dispatch attempt or returned call is not Stop acceptance, which requires the separate stopped partial-state message. Public XCTest does not make snapshot and tap atomic; no cached app coordinate, manufactured response, delay, source or retry is used."]
        if let observationError { facts["snapshotError"] = observationError }
        if let stopDispatchAttemptUptime { facts["stopDispatchAttemptUptime"] = stopDispatchAttemptUptime }
        if let stopDispatchReturnedUptime { facts["stopDispatchReturnedUptime"] = stopDispatchReturnedUptime }
        try attach(name, facts); observationAttached = true
    }
    addTeardownBlock {
        if !observationAttached { try keepStopObservation("real-three-source-partial-stop-snapshot-observation-teardown") }
    }
    submit.tap()
    submitReturnedUptime = ProcessInfo.processInfo.systemUptime
    if !observeStopWindow() {
        observationMode = "bounded-wait-after-immediate-observation"
        let window = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in observeStopWindow() }, object: nil)
        windowResult = XCTWaiter.wait(for: [window], timeout: 30)
    }
    try sourceToolsRequire(windowResult == .completed || windowResult == .timedOut,
        "The one bounded observation must finish normally; no search retry is allowed", app: app)
    try sourceToolsRequire(observationError == nil, "A snapshot failure cannot establish the natural Stop window", app: app)
    try sourceToolsRequire(keyboardDismissed, "Submitting the one real search must dismiss the keyboard within five seconds", app: app)
    guard let selection = acceptedObservation else {
        try keepStopObservation("real-three-source-partial-stop-prerequisite-unavailable")
        throw XCTSkip("The real two-good-source partial-result Stop window was not available; restore the original source state in teardown")
    }
    let beforeStopIDs = selection.ids
    stopDispatchAttemptUptime = ProcessInfo.processInfo.systemUptime
    // Resolve the exact current Stop at dispatch. If it has disappeared or
    // is ambiguous, fail closed; never tap its old app-relative position.
    let liveStop = app.windows.containing(.textField, identifier: "online-search-query").buttons
        .matching(NSPredicate(format: "identifier == %@ AND label == %@", "online-search-stop", "停止")).element
    liveStop.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    stopTapCount = 1
    stopDispatchReturnedUptime = ProcessInfo.processInfo.systemUptime
    try keepStopObservation("real-three-source-partial-stop-snapshot-observation")
    try sourceToolsWait("The one real Stop action must settle", timeout: 20) { !stop.exists }
    let partial = app.staticTexts["搜索已停止，可保留已有结果并重新搜索"]
    guard partial.exists else {
        try attach("real-three-source-partial-stop-natural-window-closed", ["stopTapCount": stopTapCount,
            "candidateIDsBeforeTap": beforeStopIDs.sorted(), "candidateIDsAfterTap": candidateIDs().sorted()])
        throw XCTSkip("The real search settled before Stop acceptance could be established; no second Stop or search retry is allowed")
    }
    let stoppedIDs = candidateIDs()
    try sourceToolsRequire(bothGoodSourcesReturned(stoppedIDs) && stoppedIDs.isSuperset(of: beforeStopIDs)
        && query.value as? String == keyword, "A successful partial Stop must retain the actual good-source candidates and keyword", app: app)
    try restoreOriginalSources(returnToShelf: false)
    try sourceToolsRequire(candidateIDs() == stoppedIDs && partial.exists && query.value as? String == keyword,
        "Restoring the source page must preserve the stopped candidates, partial-state message and keyword", app: app)
    let research = app.buttons["online-research-failed"]
    try sourceToolsRequire(research.exists && research.isEnabled && research.isHittable,
        "Explicitly re-search the same keyword after restoring the original two enabled sources", app: app)
    research.tap()
    try sourceToolsWait("The explicit real two-source re-search must settle", timeout: 45) {
        app.buttons["online-search-submit"].exists && !app.buttons["online-search-stop"].exists
    }
    let researchedIDs = candidateIDs()
    try sourceToolsRequire(researchedIDs.isSuperset(of: stoppedIDs) && query.value as? String == keyword,
        "The explicit two-source re-search must retain every observed stopped candidate and the same keyword", app: app)
    try attach("real-three-source-partial-stop-and-two-source-research-outcome", ["keyword": keyword,
        "temporarilyEnabledExistingSourceID": disabledSourceID, "goodSourceIDs": enabledSourceIDs,
        "publicProgressBeforeStop": progressLabel, "stopTapCount": stopTapCount,
        "candidateIDsBeforeStop": beforeStopIDs.sorted(), "candidateIDsAfterStop": stoppedIDs.sorted(),
        "candidateIDsAfterResearch": researchedIDs.sorted(), "originalSourceStateRestoredBeforeResearch": true,
        "boundary": "One natural three-source partial Stop, exact restoration through source management, then one explicit search of the original two enabled sources. UI identities do not claim raw transport callback or universal source coverage."])

    struct StopSearchTraceProof: Decodable {
        let r: String; let g: String; let n: Int; let e: Int; let f: Int; let c: Int
        let s: String; let h: String; let v: Int
        var fields: [String: Any] {
            ["r": r, "g": g, "n": n, "e": e, "f": f, "c": c, "s": s, "h": h, "v": v]
        }
    }
    var finalTraceProof: StopSearchTraceProof?
    var finalTraceBytes: Data?
    func completeTraceProof() -> Bool {
        let owners = app.staticTexts.matching(identifier: "online-search-trace-owner")
        guard owners.count == 1, let raw = owners.element.value as? String,
              let bytes = raw.data(using: .utf8), bytes.count <= 256,
              let object = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any],
              Set(object.keys) == Set(["r", "g", "n", "e", "f", "c", "s", "h", "v"]),
              let value = try? JSONDecoder().decode(StopSearchTraceProof.self, from: bytes),
              value.r == traceRunID, UUID(uuidString: value.g)?.uuidString.lowercased() == value.g,
              (1...2).contains(value.n), (0...value.n).contains(value.f), (0...value.n).contains(value.c),
              (1...4096).contains(value.e), value.v > 0,
              ["captured", "incomplete"].contains(value.s),
              value.h.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil else { return false }
        finalTraceProof = value; finalTraceBytes = bytes
        return value.n == 2 && value.f == 2 && value.c == 2
    }
    let traceWaitBegan = ProcessInfo.processInfo.systemUptime
    let traceReady = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in completeTraceProof() }, object: nil)
    let traceWait = XCTWaiter.wait(for: [traceReady], timeout: 5)
    let traceComplete = traceWait == .completed && finalTraceProof?.n == 2
        && finalTraceProof?.f == 2 && finalTraceProof?.c == 2
    try attach("physical-real-three-source-stop-global-trace-boundary", [
        "mode": traceMode, "runID": traceRunID, "configuredWaitLimitSeconds": 5,
        "observedWaitSeconds": ProcessInfo.processInfo.systemUptime - traceWaitBegan,
        "waitResult": String(describing: traceWait), "twoGenerationCountsComplete": traceComplete,
        "traceProof": finalTraceProof.map { $0.fields as Any } ?? NSNull(),
        "rawRelativePath": "tmp/ReaderOnlineSearchTrace-" + traceRunID + "/trace.json",
        "ownerRelativePath": "tmp/ReaderOnlineSearchTrace-" + traceRunID + "/owner.json",
        "transportQuiescenceProven": false,
        "boundary": "The method does not cold-relaunch its observed search. Both generations must be recorded, observer-finished and strictly Core-retired in this same run (n=f=c=2). Stop may leave the overall trace incomplete; these counters do not establish Host/HTTP closure or OS socket closure. Export the original raw files without relaunching into this run directory; owner.json and snapshot mode/run must match, and raw bytes must match this exact compact h/v and final g. A later SHA revision cannot substitute. Missing counts fail this witness; missing raw/hash correspondence remains INCOMPLETE externally. No extra search, Stop, source mutation, transport delay or automatic retry is authorized by this wait."
    ])
    if let finalTraceBytes {
        let receipt = XCTAttachment(data: finalTraceBytes, uniformTypeIdentifier: "public.json")
        receipt.name = "physical-real-three-source-stop-global-compact-proof"; receipt.lifetime = .keepAlways; add(receipt)
    }
    try sourceToolsRequire(traceComplete,
        "Require this same global trace run's n=f=c=2 within the one five-second wait; incomplete counts cannot pass", app: app)
}

/// A separately selected recovery for a sealed failed Stop run. The runner
/// binds both SHA values to its immutable failure receipt and fresh persisted
/// source proof. This method only disables the exact original source once;
/// it performs no search, Stop, import, download or mutating teardown.
func testRestoreOriginalRealDisabledSourceAfterSealedStopFailure() throws {
#if targetEnvironment(simulator)
    XCTFail("This recovery requires the original physical iPhone")
    throw SourceToolsFailure.prerequisite
#endif
    let environment = ProcessInfo.processInfo.environment
    let receiptSHA = environment["READER_STOP_RECOVERY_FAILED_RECEIPT_SHA256"] ?? ""
    let proofSHA = environment["READER_STOP_RECOVERY_SOURCE_PROOF_SHA256"] ?? ""
    func isSHA256(_ value: String) -> Bool {
        value.utf8.count == 64 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }
    try sourceToolsRequire(UIDevice.current.userInterfaceIdiom == .phone && isSHA256(receiptSHA) && isSHA256(proofSHA),
        "Require runner-bound sealed Stop failure and fresh persisted source proof SHA256 values", app: nil)
    let sourceID = "http://199.33.126.51"
    let labels = ["online-source:" + sourceID: "👍 同人圈", "online-source:https://m.idejian.com": "得间小说",
        "online-source:https://dushu.baidu.com/": "百度小说"]
    let enabledValues = [sourceID: "1", "https://m.idejian.com": "1", "https://dushu.baidu.com/": "1"]
    var restoredValues = enabledValues; restoredValues[sourceID] = "0"
    let sourceIDs = Set(enabledValues.keys)
    let app = XCUIApplication()
    app.launch()
    openExistingSourceManagement(app)
    try sourceToolsWait("Recovery requires a successful current source read with no unresolved source operation", timeout: 15) {
        guard let state = self.sourceToolsSourceState(app) else { return false }
        return state.revision > 0 && state.read == "ready" && state.operation == "terminal" && state.operationID.isEmpty
    }
    try sourceToolsRequire(try sourceToolsSourceLabels(app) == labels && sourceToolsSourceValues(app, sourceIDs: sourceIDs) == enabledValues,
        "Recover only the exact three original sources while all three are enabled", app: app)
    let initial = try XCTUnwrap(sourceToolsSourceState(app))
    let provenance = XCTAttachment(string: "failedStopReceiptSHA256=\(receiptSHA)\ncurrentPersistedSourceProofSHA256=\(proofSHA)\nsourceId=\(sourceID)\nsourceReadRevision=\(initial.revision)\nRunner validates the receipt bindings; this recovery never reruns search or Stop and never retries a source toggle.")
    provenance.name = "sealed-stop-failure-one-time-source-recovery-inputs"; provenance.lifetime = .keepAlways; add(provenance)
    var disableTapCount = 0
    try sourceToolsDisableExactVisibleSource(app, sourceID: sourceID, labels: labels, values: enabledValues,
        readRevision: initial.revision, tapCount: &disableTapCount) {}
    var operationID: String?
    var changedOperationID: String?
    var pending = false
    try sourceToolsWait("The sole recovery disable must reach terminal status and a newer successful persisted disabled read", timeout: 130) {
        guard let state = self.sourceToolsSourceState(app) else { return false }
        if !state.operationID.isEmpty {
            if let original = operationID, original != state.operationID {
                changedOperationID = state.operationID; return true
            }
            operationID = state.operationID
        }
        if state.operation == "pending" { pending = true; return true }
        return state.operation == "terminal" && state.operationID.isEmpty && state.read == "ready"
            && state.revision > initial.revision && self.sourceToolsObservedSourceValues(app, sourceIDs: sourceIDs) == restoredValues
    }
    let final = try XCTUnwrap(sourceToolsSourceState(app))
    try sourceToolsRequire(!pending && changedOperationID == nil && disableTapCount == 1
        && final.operation == "terminal" && final.operationID.isEmpty && final.read == "ready" && final.revision > initial.revision
        && sourceToolsSourceLabels(app) == labels && sourceToolsSourceValues(app, sourceIDs: sourceIDs) == restoredValues,
        "Only the sole source disable and its fresh terminal read confirm recovery; pending or another operation must stop without another mutation", app: app)
    let result = XCTAttachment(string: "sourceId=\(sourceID)\ndisableTapCount=\(disableTapCount)\nsourceReadRevisionBefore=\(initial.revision)\nsourceReadRevisionAfter=\(final.revision)\nobservedOperationID=\(operationID ?? "not-observed-before-terminal-read")\nUI source values are 0/1/1. Runner must independently compare persisted source definitions, Host operations and protected downloads; the sealed original Stop result remains FAIL.")
    result.name = "sealed-stop-failure-one-time-source-recovery-terminal-read"; result.lifetime = .keepAlways; add(result)
    keepScreenshot(app, name: "sealed-stop-failure-original-disabled-source-restored")
    leaveExistingSourceManagement(app)
}

func openExistingSourceManagement(_ app: XCUIApplication) {
    let shelfMenu = app.buttons["更多书架操作"]
    XCTAssertTrue(shelfMenu.waitForExistence(timeout: 20), app.debugDescription)
    shelfMenu.tap()
    let online = app.buttons["搜索与书源"]
    XCTAssertTrue(online.waitForExistence(timeout: 5), app.debugDescription)
    online.tap()
    let sources = app.buttons["online-open-sources"]
    XCTAssertTrue(sources.waitForExistence(timeout: 10), app.debugDescription)
    sources.tap()
    XCTAssertTrue(app.buttons["online-source-file"].waitForExistence(timeout: 10), app.debugDescription)
}

func assertPreservedSourceDraft(_ app: XCUIApplication, sha: String, bytes: Int) {
    let resume = app.buttons["导入 JSON"]
    XCTAssertTrue(resume.waitForExistence(timeout: 5), app.debugDescription)
    resume.tap()
    assertSourceDraftValue(app, sha: sha, bytes: bytes)
}

func assertSourceDraftValue(_ app: XCUIApplication, sha: String, bytes: Int) {
    let draft = app.textViews["online-source-draft"]
    XCTAssertTrue(draft.waitForExistence(timeout: 10), app.debugDescription)
    let value = draft.value as? String ?? ""
    XCTAssertEqual(value.utf8.count, bytes, "The entire real source draft must remain available, not only its first visible lines.")
    XCTAssertEqual(SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined(), sha,
                   "Closing, cancelling and cold startup must preserve the exact original UTF-8 draft.")
}

func closePreservedSourceDraft(_ app: XCUIApplication) {
    let close = app.buttons["保留草稿并关闭"]
    XCTAssertTrue(close.waitForExistence(timeout: 5), app.debugDescription)
    close.tap()
    waitFor(app.textViews["online-source-draft"], timeout: 5, message: "Normal close must leave source management") { !$0.exists }
}

func revealSourceFile(_ file: XCUIElement, app: XCUIApplication) {
    let scroll = app.scrollViews["online-source-scroll"]
    XCTAssertTrue(scroll.exists, app.debugDescription)
    for _ in 0..<40 {
        let frame = file.frame
        if file.exists && file.isEnabled && frame.width > 0 && frame.height > 0 && app.frame.intersects(frame) { return }
        scroll.swipeDown()
    }
    let frame = file.frame
    XCTAssertTrue(file.exists && file.isEnabled && frame.width > 0 && frame.height > 0 && app.frame.intersects(frame),
                  "The real source file control must be reachable by normal scrolling\n" + app.debugDescription)
}

func leaveExistingSourceManagement(_ app: XCUIApplication) {
    let search = app.buttons["online-close-sources"]
    XCTAssertTrue(search.waitForExistence(timeout: 5), app.debugDescription)
    search.tap()
    let close = app.buttons["online-close-workspace"]
    XCTAssertTrue(close.waitForExistence(timeout: 5), app.debugDescription)
    close.tap()
    XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 10), app.debugDescription)
}

/// Requires the byte-bound, real Reader-real-sources.json package already
}
