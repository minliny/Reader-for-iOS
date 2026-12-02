import XCTest
import UIKit
import Vision
import Network

/// Prerequisite: the existing real package/search/admission native journey has
/// succeeded in this same App library. Process environment selects those exact
/// observed identities; it is never sent to the App or used to inject data.
final class ReaderOnlineContinuationJourneyTests: XCTestCase {
    enum Prerequisite: Error { case missing(String), invalid(String) }
    // On the physical iPhone one complete public AX viewport observation took
    // about eight seconds. Stability requires two full observations plus the
    // polling interval; the old 10/15-second budgets expired mid-second read.
    let settledGeometryTimeout: TimeInterval = 20
    struct Book {
        let source: String
        let id: String
        let title: String
        var identity: String { source + "|" + id }
        var shelfID: String { "book-" + id }
    }

    override func setUpWithError() throws { continueAfterFailure = false }

    /// This proves a normal online cold reopen of an explicitly completed
    /// download. It does NOT claim the OS or source origin was offline.
    func testActualCatalogRefreshPreservesVisibleBodyThenDownloadsOneUncachedChapterAndColdReopens() throws {
        let book = try originalBook()
        let indexText = try required("READER_ONLINE_DOWNLOAD_CHAPTER_INDEX")
        guard let downloadIndex = UInt32(indexText) else {
            XCTFail("The selected real canonical download index must be an unsigned integer")
            throw Prerequisite.invalid("READER_ONLINE_DOWNLOAD_CHAPTER_INDEX")
        }
        let app = XCUIApplication(); app.launch()
        if ProcessInfo.processInfo.environment["READER_ONLINE_OPEN_CONTINUE_CARD"] == "1" {
            openContinue(app: app)
            XCTAssertTrue(element("reading-book:" + book.identity, app: app).waitForExistence(timeout: 20),
                          "The continue card must reopen the selected real source identity")
        } else {
            open(book, app: app)
        }
        let originalChapter = try currentChapter(book, app: app)
        guard abs(Int64(downloadIndex) - Int64(originalChapter)) > 2 else {
            XCTFail("Choose an actual missing chapter outside the current +/-2 reading cache window")
            throw Prerequisite.invalid("download chapter is inside the reading cache window")
        }
        hideControls(app)
        let progress = app.staticTexts["reading-progress"].label
        let originalAnchor = try anchor(app, name: "real-online-before-catalog-refresh")

        downloads(app)
        let update = app.buttons["online-update-catalog"]
        XCTAssertTrue(update.waitForExistence(timeout: 10)); XCTAssertTrue(update.isEnabled); update.tap()
        let feedback = app.staticTexts["online-catalog-feedback"]
        wait("The actual catalog request must finish", timeout: 180) {
            feedback.exists && feedback.label.hasPrefix("已取得目录，共 ") && update.isEnabled
        }
        keep(app, name: "real-online-updated-installed-catalog")
        app.buttons["online-download-close"].tap()
        XCTAssertEqual(try currentChapter(book, app: app), originalChapter)
        hideControls(app)
        try visible(originalAnchor, app: app, name: "real-online-current-body-preserved-after-catalog-refresh")
        XCTAssertEqual(app.staticTexts["reading-progress"].label, progress)

        downloads(app)
        let stateID = "online-download-state:" + book.identity + ":" + String(downloadIndex)
        let state = element(stateID, app: app)
        let select = element("online-download-select:" + book.identity + ":" + String(downloadIndex), app: app)
        try reveal(select, in: app.scrollViews["online-download-scroll"], app: app)
        XCTAssertTrue(state.exists, "The selected index must belong to the actual installed catalog")
        XCTAssertEqual(state.label, "未下载", "A cached/completed chapter cannot satisfy the uncached-download prerequisite")
        XCTAssertTrue(select.isHittable); select.tap()
        let download = app.buttons["online-download-selected"]
        try reveal(download, in: app.scrollViews["online-download-scroll"], app: app, towardTop: true)
        XCTAssertTrue(download.isEnabled); download.tap()
        // The download list is lazy. Observe the same exact chapter in the
        // visible list rather than treating an unbuilt offscreen row as absent.
        try reveal(select, in: app.scrollViews["online-download-scroll"], app: app)
        wait("This exact chapter must complete its original download and materialization", timeout: 300) {
            state.exists && state.label == "已完成"
        }
        keep(app, name: "real-online-exact-uncached-chapter-completed")
        app.buttons["online-download-close"].tap()
        try choose(downloadIndex, app: app)
        XCTAssertEqual(try currentChapter(book, app: app), downloadIndex)
        hideControls(app)
        let downloadedAnchor = try anchor(app, name: "real-online-downloaded-chapter-reading")
        XCTAssertNotEqual(downloadedAnchor, originalAnchor)
        leave(app)

        app.terminate(); app.launch()
        open(book, app: app)
        XCTAssertEqual(try currentChapter(book, app: app), downloadIndex)
        hideControls(app)
        try visible(downloadedAnchor, app: app, name: "real-online-downloaded-body-cold-reopen-NETWORK-NOT-DISABLED")
        downloads(app)
        let retainedState = element(stateID, app: app)
        try reveal(element("online-download-select:" + book.identity + ":" + String(downloadIndex), app: app),
               in: app.scrollViews["online-download-scroll"], app: app)
        XCTAssertEqual(retainedState.label, "已完成")
        keep(app, name: "real-online-completed-download-retained-after-cold-reopen")
        app.buttons["online-download-close"].tap()
        leave(app)
    }

    /// The second original Baidu book was already admitted and cold-read in
    /// r6. Observe an actual missing chapter; never clear cache or add a book.
    @MainActor
    func testExistingRealAdmittedBaiduUncachedChapterOfflineFailurePreservesVisibleBody() throws {
        executionTimeAllowance = 240
        try requirePhysicalOfflinePhone()
        guard try required("READER_ONLINE_OS_NETWORK_CHANGE_AUTHORIZED") == "1",
              try required("READER_ONLINE_PHYSICAL_USB_CONFIRMED") == "1" else {
            XCTFail("Require the existing human network authorization and Root's live USB observation before changing Wi-Fi")
            throw Prerequisite.invalid("authorized wired physical route required")
        }
        let book = Book(source: "https://dushu.baidu.com/",
            id: "https://boxnovel.baidu.com/boxnovel/wiseapi/chapterList?bookid=4345127024&pageNum=1&order=asc&site=",
            title: "等到鸢尾纯白")
        let app = XCUIApplication(); app.launch()
        XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 20))
        guard !app.textFields["shelf-filter"].exists else {
            XCTFail("Preserve an already-open user shelf query instead of replacing it")
            throw Prerequisite.invalid("original closed shelf search required")
        }
        app.buttons["更多书架操作"].tap()
        let openFilter = app.buttons["bookshelf-filter-open"]
        XCTAssertTrue(openFilter.waitForExistence(timeout: 5)); openFilter.tap()
        let query = app.textFields["shelf-filter"]
        XCTAssertTrue(query.waitForExistence(timeout: 5)); query.tap(); query.typeText(book.title + "\n")
        let books = app.buttons.matching(NSPredicate(format: "identifier == %@", book.shelfID))
        XCTAssertTrue(books.firstMatch.waitForExistence(timeout: 15)); XCTAssertEqual(books.count, 1)
        XCTAssertTrue(books.firstMatch.isEnabled && books.firstMatch.isHittable); books.firstMatch.tap()
        XCTAssertTrue(app.textViews["reading-body"].waitForExistence(timeout: 30))
        let originalChapter = try currentChapter(book, app: app)
        hideControls(app)
        let originalProgress = app.staticTexts["reading-progress"].label
        let originalAnchor = try anchor(app, name: "real-existing-second-baidu-before-uncached-offline-attempt",
            completeVisibleBody: true)
        downloads(app)
        let missing = try observeExistingMissingChapter(book, outside: originalChapter, app: app)
        app.buttons["online-download-close"].tap()
        let missingTitle = try required("READER_ONLINE_UNCACHED_CHAPTER_TITLE")
        // Resolve the actual native target while still online. A locator or
        // keyboard precondition must fail before any system network change.
        try choose(missing, app: app, requireSelection: false, filteringTitle: missingTitle,
            prepareFilteredTargetOnly: true)

        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch(); try requireSettingsRoot(settings)
        let airplane = try XCTUnwrap(uniqueSettingsSwitch(airplaneLabels, settings: settings)).observation
        try openSettingsWiFi(settings)
        let wifi = try XCTUnwrap(uniqueSettingsSwitch(wifiLabels, settings: settings)).observation
        // Registered before the first network change. Restoration uses the
        // actual original values, including failures after a partial change.
        addTeardownBlock { [weak self] in
            guard let self else { throw Prerequisite.invalid("network restoration owner missing") }
            try await self.restoreObservedNetwork(airplane: airplane.value, wifi: wifi.value)
        }
        try requireSettingsRoot(settings); try setSettingsSwitch(airplaneLabels, to: 1, settings: settings)
        try openSettingsWiFi(settings); try setSettingsSwitch(wifiLabels, to: 0, settings: settings)
        XCTAssertEqual(try XCTUnwrap(uniqueSettingsSwitch(wifiLabels, settings: settings)).observation.value, 0)
        try requireSettingsRoot(settings)
        XCTAssertEqual(try XCTUnwrap(uniqueSettingsSwitch(airplaneLabels, settings: settings)).observation.value, 1)
        let path = try observeUnsatisfiedSystemPath(settings: settings)
        app.activate()
        try filteredDirectoryTarget(missing, title: missingTitle, app: app).tap()
        let error = app.staticTexts.matching(NSPredicate(format: "label IN %@", [
            "网络未完成，已保留当前正文", "网络请求未完成，已保留当前正文",
            "本章尚未缓存，已保留当前正文", "章节加载失败，已保留当前正文"
        ] as NSArray)).firstMatch
        let feedbackObserved = error.exists || error.waitForExistence(timeout: 15)
        let attemptedRow = app.buttons["chapter-\(missing)"]
        wait("The original directory must become usable after the failed request", timeout: 20) {
            attemptedRow.isEnabled && !attemptedRow.isSelected
        }
        let retainedChapter = try currentChapter(book, app: app)
        hideControls(app)
        try visible(originalAnchor, app: app, name: "real-uncached-offline-attempt-retains-original-visible-body")
        let retainedProgress = app.staticTexts["reading-progress"].label
        let facts: [String: Any] = ["sourceId": book.source, "bookId": book.id, "title": book.title,
            "originalChapter": originalChapter, "actualMissingChapter": missing, "missingStateObserved": "未下载",
            "originalProgress": originalProgress, "retainedProgress": retainedProgress,
            "retainedChapter": retainedChapter, "failureFeedbackObserved": feedbackObserved,
            "systemPath": path, "originalAirplane": airplane.json, "originalWiFi": wifi.json,
            "newAdmissions": 0, "cacheRemovals": 0,
            "exactScalarEvidence": "NOT_EXPOSED_BY_NATIVE_AX; no percentage-to-scalar inference",
            "writeBoundary": "Ordinary reading timing/progress flush may write; no zero-write claim"]
        let evidence = XCTAttachment(data: try JSONSerialization.data(withJSONObject: facts, options: [.sortedKeys]),
            uniformTypeIdentifier: "public.json")
        evidence.name = "actual-existing-uncached-offline-failure-and-visible-body-retention"; evidence.lifetime = .keepAlways; add(evidence)
        leave(app)
        if app.textFields["shelf-filter"].exists { app.buttons["bookshelf-filter-close"].tap() }
        XCTAssertTrue(app.buttons["更多书架操作"].waitForExistence(timeout: 10))
        XCTAssertEqual(retainedChapter, originalChapter); XCTAssertEqual(retainedProgress, originalProgress)
        XCTAssertTrue(feedbackObserved, "Actual failure feedback must be seen; unchanged body alone does not prove a failed tap/request")
    }

    func observeExistingMissingChapter(_ book: Book, outside current: UInt32, app: XCUIApplication) throws -> UInt32 {
        let scroll = app.scrollViews["online-download-scroll"]
        let observedIndex = try required("READER_ONLINE_UNCACHED_CHAPTER_INDEX")
        let auditSHA = try required("READER_ONLINE_UNCACHED_INPUT_AUDIT_SHA256")
        guard let index = UInt32(observedIndex), abs(Int64(index) - Int64(current)) > 2,
              auditSHA.count == 64, auditSHA.allSatisfy({ "0123456789abcdef".contains($0) }) else {
            throw Prerequisite.invalid("require an observed original missing chapter and its actual metadata audit")
        }
        // The audit selects an input, never supplies App data. Recheck the
        // actual visible state before changing the system network.
        let row = element("online-download-select:" + book.identity + ":" + observedIndex, app: app)
        try reveal(row, in: scroll, app: app)
        let state = element("online-download-state:" + book.identity + ":" + observedIndex, app: app)
        guard state.exists, state.label == "未下载",
              scroll.frame.intersection(app.frame).contains(state.frame) else {
            keep(app, name: "real-missing-chapter-precondition-changed-before-offline")
            throw Prerequisite.invalid("the observed original chapter is no longer visibly missing")
        }
        let evidence = XCTAttachment(data: try JSONSerialization.data(withJSONObject: [
            "sourceId": book.source, "bookId": book.id, "chapterIndex": index,
            "metadataAuditSHA256": auditSHA, "actualNativeState": state.label
        ], options: [.sortedKeys]), uniformTypeIdentifier: "public.json")
        evidence.name = "actual-original-uncached-chapter-input-rechecked"; evidence.lifetime = .keepAlways; add(evidence)
        return index
    }

    @MainActor
    func restoreObservedNetwork(airplane: Int, wifi: Int) throws {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.activate(); try requireSettingsRoot(settings)
        try setSettingsSwitch(airplaneLabels, to: airplane, settings: settings)
        try openSettingsWiFi(settings); try setSettingsSwitch(wifiLabels, to: wifi, settings: settings)
        let restoredWiFi = try XCTUnwrap(uniqueSettingsSwitch(wifiLabels, settings: settings)).observation
        try requireSettingsRoot(settings)
        let restoredAirplane = try XCTUnwrap(uniqueSettingsSwitch(airplaneLabels, settings: settings)).observation
        XCTAssertEqual(restoredAirplane.value, airplane); XCTAssertEqual(restoredWiFi.value, wifi)
        let evidence = XCTAttachment(data: try JSONSerialization.data(withJSONObject: [
            "restoredAirplane": restoredAirplane.json, "restoredWiFi": restoredWiFi.json
        ], options: [.sortedKeys]), uniformTypeIdentifier: "public.json")
        evidence.name = "actual-original-system-network-switches-restored"; evidence.lifetime = .keepAlways; add(evidence)
        XCUIApplication().activate()
    }

    /// Run only after the user has disabled the physical iPhone's network and
    /// Root has retained a fresh read-only snapshot of this original library.
    /// The environment records those observations in the UITest process only;
    /// it never changes App networking, content, cache, or reading position.
    /// This observes already cached bodies, not automatic-window acquisition
    /// or an uncached failure. Exact scalar retention needs the external
    /// pre/post snapshots; the native UI exposes percentage and visible text.
    func testExistingRealBaiduOSOfflineColdReopenAndCachedCurrentPlusMinusTwo() throws {
        try requirePhysicalOfflinePhone()
        let baseline = try offlineCachedBaseline(requireFreshStoppedCopy: false)
        let offlineEvidence = try required("READER_ONLINE_OS_OFFLINE_EVIDENCE")
        guard try required("READER_ONLINE_OS_OFFLINE_CONFIRMED") == "1" else {
            XCTFail("The manual entry requires the user's actual OS-offline confirmation")
            throw Prerequisite.invalid("manual actual OS-offline confirmation")
        }
        try runOfflineCachedColdRead(baseline, offlineEvidence: offlineEvidence)
    }

    /// The human explicitly authorized changing this physical iPhone's network.
    /// Environment binds that authorization and Root's fresh stopped copy only;
    /// actual Settings values and Network.framework supply the offline facts.
    @MainActor
    func testAuthorizedSettingsOfflineThenExistingRealBaiduCachedWindowColdReopen() throws {
        try requirePhysicalOfflinePhone()
        guard try required("READER_ONLINE_OS_NETWORK_CHANGE_AUTHORIZED") == "1" else {
            XCTFail("Require this run's explicit human authorization before any Settings action")
            throw Prerequisite.invalid("OS network change not authorized")
        }
        let baseline = try offlineCachedBaseline(requireFreshStoppedCopy: true)
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        try requireSettingsForeground(settings)
        let observations = try disableNetworkUsingActualSettings(settings)
        let path = try observeUnsatisfiedSystemPath(settings: settings)
        var actual = observations
        actual["systemPath"] = path
        actual["baselineBindingContract"] = "protected-state-summary-v1; Root retains the actual stopped copy"
        if let capturedAt = baseline.capturedAt { actual["baselineCapturedAtUnix"] = capturedAt }
        actual["authorizationEnvironment"] = "READER_ONLINE_OS_NETWORK_CHANGE_AUTHORIZED=1"
        actual["restoration"] = "NOT_PERFORMED: retain the authorized offline state; original switch values are recorded"
        let bytes = try JSONSerialization.data(withJSONObject: actual, options: [.prettyPrinted, .sortedKeys])
        let evidence = XCTAttachment(data: bytes, uniformTypeIdentifier: "public.json")
        evidence.name = "actual-settings-switches-and-unsatisfied-system-path"
        evidence.lifetime = .keepAlways; add(evidence)
        guard let capturedAt = baseline.capturedAt, (0...600).contains(Date().timeIntervalSince1970 - capturedAt) else {
            XCTFail("The original stopped-copy preproof expired before reading; preserve the current OS state")
            throw Prerequisite.invalid("offline baseline no longer fresh")
        }
        try runOfflineCachedColdRead(baseline, offlineEvidence: String(decoding: bytes, as: UTF8.self))
    }

    struct OfflineCachedBaseline {
        let book: Book
        let snapshotSHA: String
        let baselineChapter: String
        let baselineOffset: String
        let cachedIndexes: String
        let capturedAt: TimeInterval?
    }
    func requirePhysicalOfflinePhone() throws {
#if targetEnvironment(simulator)
        XCTFail("This journey requires the original physical iPhone; simulator results cannot satisfy it")
        throw Prerequisite.invalid("physical iPhone required")
#endif
        guard UIDevice.current.userInterfaceIdiom == .phone else {
            XCTFail("This journey requires the original physical iPhone")
            throw Prerequisite.invalid("iPhone required")
        }
    }
    func offlineCachedBaseline(requireFreshStoppedCopy: Bool) throws -> OfflineCachedBaseline {
        let book = try originalBook()
        let snapshotSHA = try required("READER_ONLINE_OFFLINE_BASELINE_SHA256")
        let baselineChapter = try required("READER_ONLINE_OFFLINE_BASELINE_CHAPTER")
        let baselineOffset = try required("READER_ONLINE_OFFLINE_BASELINE_SCALAR_OFFSET")
        let cachedIndexes = try required("READER_ONLINE_OFFLINE_CACHED_INDEXES")
        guard snapshotSHA.count == 64, snapshotSHA.allSatisfy({ "0123456789abcdef".contains($0) }),
              baselineChapter == "40", baselineOffset == "0", cachedIndexes == "38,39,40,41,42",
              book.source == "https://dushu.baidu.com/", book.title == "剑来",
              book.id == "https://boxnovel.baidu.com/boxnovel/wiseapi/chapterList?bookid=4305547728&pageNum=1&order=asc&site=" else {
            XCTFail("Require fresh original Baidu chapter-40/scalar-0 cached-window provenance; never clear cache or move the position to manufacture it")
            throw Prerequisite.invalid("actual OS-offline cached-window prerequisites")
        }
        var capturedAt: TimeInterval?
        if requireFreshStoppedCopy {
            let raw = try required("READER_ONLINE_OFFLINE_BASELINE_CAPTURED_AT_UNIX")
            guard try required("READER_ONLINE_OFFLINE_BASELINE_APP_STOPPED") == "1",
                  let observed = TimeInterval(raw), observed.isFinite,
                  (0...600).contains(Date().timeIntervalSince1970 - observed) else {
                XCTFail("Require Root's actual stopped-copy receipt completed within 600 seconds before Settings; no invented preproof")
                throw Prerequisite.invalid("fresh stopped-copy offline provenance")
            }
            capturedAt = observed
        }
        return OfflineCachedBaseline(book: book, snapshotSHA: snapshotSHA, baselineChapter: baselineChapter,
            baselineOffset: baselineOffset, cachedIndexes: cachedIndexes, capturedAt: capturedAt)
    }
    func runOfflineCachedColdRead(_ baseline: OfflineCachedBaseline, offlineEvidence: String) throws {
        let book = baseline.book, snapshotSHA = baseline.snapshotSHA
        let baselineChapter = baseline.baselineChapter, baselineOffset = baseline.baselineOffset
        let cachedIndexes = baseline.cachedIndexes
        let provenance = try JSONSerialization.data(withJSONObject: [
            "sourceId": book.source, "bookId": book.id, "title": book.title,
            "readOnlyBaselineSHA256": snapshotSHA, "observedOSOfflineEvidence": offlineEvidence,
            "observedChapterIndex": baselineChapter, "observedScalarOffset": baselineOffset,
            "observedCachedIndexes": cachedIndexes,
            "nativePositionEvidence": "Exact chapter plus unchanged percentage and visible OCR anchor; scalar comparison remains external",
            "uncachedFailureEvidence": "NOT_RUN: original Baidu 0...49 are cached; no content is removed to create a miss",
            "automaticWindowAcquisitionEvidence": "NOT_RUN: the five original bodies already exist"
        ], options: [.prettyPrinted, .sortedKeys])
        let evidence = XCTAttachment(data: provenance, uniformTypeIdentifier: "public.json")
        evidence.name = "actual-os-offline-cached-window-prerequisites-and-boundaries"
        evidence.lifetime = .keepAlways; add(evidence)

        let app = XCUIApplication(); app.launch(); open(book, app: app)
        guard try currentChapter(book, app: app) == 40 else {
            XCTFail("The original admitted book must already be at chapter 40; this method cannot prepare or repair the baseline")
            throw Prerequisite.invalid("original chapter is not 40")
        }
        hideControls(app)
        let footer = app.staticTexts["reading-progress"]
        XCTAssertTrue(footer.waitForExistence(timeout: 10))
        let originalProgress = footer.label
        guard originalProgress == "0%" else {
            XCTFail("The observed scalar-0 baseline must have its unchanged native 0% footer; do not reset a different original position")
            throw Prerequisite.invalid("original visible position differs from the retained baseline")
        }
        let originalAnchor = try anchor(app, name: "actual-os-offline-original-chapter40-before-cold-reopen")
        leave(app)

        app.terminate(); app.launch(); open(book, app: app)
        XCTAssertEqual(try currentChapter(book, app: app), 40)
        hideControls(app)
        try visible(originalAnchor, app: app, name: "actual-os-offline-original-body-first-cold-reopen")
        XCTAssertEqual(footer.label, originalProgress)

        for index in [UInt32(38), 39, 41, 42] {
            try choose(index, app: app)
            XCTAssertEqual(try currentChapter(book, app: app), index)
            hideControls(app)
            _ = try anchor(app, name: "actual-os-offline-cached-window-chapter-\(index)")
        }

        // Normal chapter navigation lands at scalar zero. The genuine retained
        // zero baseline above makes this return preserve the original position.
        try choose(40, app: app)
        XCTAssertEqual(try currentChapter(book, app: app), 40)
        hideControls(app)
        try visible(originalAnchor, app: app, name: "actual-os-offline-original-body-after-cached-window")
        XCTAssertEqual(footer.label, originalProgress)
        leave(app)

        app.terminate(); app.launch(); open(book, app: app)
        XCTAssertEqual(try currentChapter(book, app: app), 40)
        hideControls(app)
        try visible(originalAnchor, app: app, name: "actual-os-offline-original-body-and-position-final-cold-reopen")
        XCTAssertEqual(footer.label, originalProgress)
        leave(app)
    }

    let airplaneLabels = ["飞行模式", "Airplane Mode"]
    let wifiLabels = ["Wi-Fi", "无线局域网"]
    var settingsFallbackNavigationUsed = false
    struct SettingsSwitchTarget {
        let owner: XCUIElement
        let control: XCUIElement
        let observation: SettingsSwitchObservation
    }
    struct SettingsSwitchObservation {
        let label: String
        let ownerIdentifier: String
        let controlIdentifier: String
        let controlLabel: String
        let windowIdentifier: String
        let navigationIdentifier: String
        let navigationLabel: String
        let ownerFrame: CGRect
        let controlFrame: CGRect
        let windowFrame: CGRect
        let value: Int
        let uptime: TimeInterval
        var identity: [String] {
            [label, ownerIdentifier, controlIdentifier, controlLabel,
             windowIdentifier, navigationIdentifier, navigationLabel]
        }
        var json: [String: Any] {
            ["label": label, "ownerIdentifier": ownerIdentifier,
             "controlIdentifier": controlIdentifier, "controlLabel": controlLabel,
             "windowIdentifier": windowIdentifier, "navigationIdentifier": navigationIdentifier,
             "navigationLabel": navigationLabel, "value": value, "observedUptime": uptime,
             "ownerFrame": ["x": ownerFrame.minX, "y": ownerFrame.minY, "width": ownerFrame.width, "height": ownerFrame.height],
             "controlFrame": ["x": controlFrame.minX, "y": controlFrame.minY, "width": controlFrame.width, "height": controlFrame.height],
             "windowFrame": ["x": windowFrame.minX, "y": windowFrame.minY, "width": windowFrame.width, "height": windowFrame.height]]
        }
    }
    @MainActor
    func requireSettingsForeground(_ settings: XCUIApplication) throws {
        let foreground = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in settings.state == .runningForeground }, object: nil)
        guard XCTWaiter.wait(for: [foreground], timeout: 5) == .completed, settings.alerts.count == 0 else {
            captureSettings(settings, name: "settings-not-unobstructed-foreground")
            XCTFail("Require the actual Settings app foreground without an unknown alert; preserve the current OS state")
            throw Prerequisite.invalid("actual Settings foreground unavailable")
        }
    }
    @MainActor
    func uniqueSettingsSwitch(_ labels: [String], settings: XCUIApplication) -> SettingsSwitchTarget? {
        guard settings.state == .runningForeground,
              labels == airplaneLabels || labels == wifiLabels,
              let tree = try? settings.snapshot() else { return nil }
        func valid(_ frame: CGRect) -> Bool {
            !frame.isNull && !frame.isInfinite && frame.width > 0 && frame.height > 0
                && [frame.minX, frame.minY, frame.maxX, frame.maxY].allSatisfy(\.isFinite)
        }
        typealias Node = (element: any XCUIElementSnapshot, ancestors: [any XCUIElementSnapshot], path: String, windows: [String])
        var nodes = [Node]()
        func collect(_ element: any XCUIElementSnapshot, ancestors: [any XCUIElementSnapshot], path: String, windows: [String]) {
            let currentWindows = element.elementType == .window ? windows + [path] : windows
            nodes.append((element, ancestors, path, currentWindows))
            for (index, child) in element.children.enumerated() {
                collect(child, ancestors: ancestors + [element], path: path + "/" + String(index), windows: currentWindows)
            }
        }
        collect(tree, ancestors: [], path: "root", windows: [])
        let ownerID = labels == airplaneLabels ? "com.apple.settings.airplaneMode" : nil
        let pageLabels = labels == airplaneLabels ? ["设置", "Settings"] : wifiLabels
        let windows = nodes.filter { $0.element.elementType == .window && valid($0.element.frame) }
        let owners = nodes.filter {
            $0.element.elementType == .switch && labels.contains($0.element.label)
                && (ownerID == nil || $0.element.identifier == ownerID)
        }
        guard valid(tree.frame), windows.count == 1, owners.count == 1,
              let windowNode = windows.first, let row = owners.first,
              row.windows == [windowNode.path] else { return nil }
        let window = windowNode.element
        guard
              tree.frame.contains(window.frame), valid(row.element.frame),
              window.frame.contains(row.element.frame), row.element.isEnabled,
              let cell = row.ancestors.last(where: { $0.elementType == .cell }),
              valid(cell.frame), cell.frame.contains(row.element.frame) else { return nil }
        let bars = nodes.filter {
            $0.element.elementType == .navigationBar
                && $0.windows == [windowNode.path]
                && (pageLabels.contains($0.element.identifier) || pageLabels.contains($0.element.label))
        }
        var controls = [any XCUIElementSnapshot]()
        func collectControls(_ element: any XCUIElementSnapshot) {
            for child in element.children {
                if child.elementType == .switch { controls.append(child) }
                collectControls(child)
            }
        }
        collectControls(row.element)
        guard bars.count == 1, let bar = bars.first?.element,
              valid(bar.frame), window.frame.contains(bar.frame), controls.count == 1,
              let control = controls.first, control.isEnabled, valid(control.frame),
              row.element.frame.contains(control.frame), cell.frame.contains(control.frame),
              window.frame.contains(control.frame),
              let value = settingsSwitchValue(row.element.value),
              settingsSwitchValue(control.value) == value else { return nil }
        // The real iOS Settings AX exposes a labelled, whole-row switch and
        // one nested toggle. Resolve the native control through that owner;
        // geometry validates containment, never chooses a hard-coded size.
        let predicate = ownerID.map {
            NSPredicate(format: "identifier == %@ AND label IN %@", $0, labels as NSArray)
        } ?? NSPredicate(format: "label IN %@", labels as NSArray)
        let owner = settings.windows.containing(predicate).element.switches.matching(predicate).element
        let observation = SettingsSwitchObservation(label: row.element.label,
            ownerIdentifier: row.element.identifier, controlIdentifier: control.identifier,
            controlLabel: control.label, windowIdentifier: window.identifier,
            navigationIdentifier: bar.identifier, navigationLabel: bar.label,
            ownerFrame: row.element.frame, controlFrame: control.frame, windowFrame: window.frame,
            value: value, uptime: ProcessInfo.processInfo.systemUptime)
        return SettingsSwitchTarget(owner: owner, control: owner.descendants(matching: .switch).element,
                                    observation: observation)
    }
    func settingsSwitchValue(_ value: Any?) -> Int? {
        if let text = value as? String, text == "0" || text == "1" { return Int(text) }
        if let number = value as? NSNumber, number == 0 || number == 1 { return number.intValue }
        return nil
    }
    @MainActor
    func observeSettingsSwitch(_ labels: [String], settings: XCUIApplication, name: String) throws -> SettingsSwitchObservation {
        try requireSettingsForeground(settings)
        guard let actual = uniqueSettingsSwitch(labels, settings: settings) else {
            captureSettings(settings, name: name + "-unresolved-switch")
            XCTFail("Require one actual visible Settings switch with its observed 0/1 value: " + labels.joined(separator: "/"))
            throw Prerequisite.invalid("ambiguous or unreadable OS network switch")
        }
        let result = actual.observation
        captureSettings(settings, name: name)
        let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: result.json, options: [.sortedKeys]), uniformTypeIdentifier: "public.json")
        attachment.name = name + "-actual-switch-value"; attachment.lifetime = .keepAlways; add(attachment)
        return result
    }
    @MainActor
    func requireSettingsRoot(_ settings: XCUIApplication) throws {
        var backs = 0, rootScrolls = 0
        for _ in 0..<7 {
            try requireSettingsForeground(settings)
            if uniqueSettingsSwitch(airplaneLabels, settings: settings) != nil { return }
            let back = settings.navigationBars.buttons.matching(NSPredicate(format:
                "label IN %@ OR identifier == %@", ["设置", "Settings", "返回", "Back"] as NSArray, "BackButton"))
                .allElementsBoundByIndex.filter { $0.isHittable }
            if backs < 3, back.count == 1 { back[0].tap(); backs += 1; continue }
            let rootTitles = settings.navigationBars.matching(NSPredicate(format: "label IN %@", ["设置", "Settings"] as NSArray))
            let tables = settings.tables.allElementsBoundByIndex.filter(\.isHittable)
            if rootScrolls < 2, rootTitles.count == 1, tables.count == 1 {
                tables[0].swipeDown(); rootScrolls += 1; continue
            }
            if !settingsFallbackNavigationUsed {
                settingsFallbackNavigationUsed = true
                // Test navigation only. The URL has no success assertion;
                // the actual Settings app and exact switch must still match.
                let route = try XCTUnwrap(URL(string: "App-prefs:"))
                XCUIDevice.shared.system.open(route)
                continue
            }
            break
        }
        captureSettings(settings, name: "settings-root-bounded-navigation-failure")
        XCTFail("Cannot safely locate the actual Settings root with a unique Airplane Mode switch; no blind coordinates or retries")
        throw Prerequisite.invalid("Settings root not safely identifiable")
    }
    @MainActor
    func openSettingsWiFi(_ settings: XCUIApplication) throws {
        try requireSettingsRoot(settings)
        let routes = settings.staticTexts.matching(NSPredicate(format: "label IN %@", wifiLabels as NSArray))
            .allElementsBoundByIndex.filter { $0.isHittable }
        guard routes.count == 1 else {
            captureSettings(settings, name: "settings-wifi-route-not-unique")
            XCTFail("Require the unique actual Wi-Fi/无线局域网 row in Settings")
            throw Prerequisite.invalid("actual Wi-Fi route unavailable")
        }
        routes[0].tap()
        let visible = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            self.uniqueSettingsSwitch(self.wifiLabels, settings: settings) != nil
        }, object: nil)
        guard XCTWaiter.wait(for: [visible], timeout: 5) == .completed else {
            captureSettings(settings, name: "settings-wifi-switch-unavailable")
            XCTFail("The actual Wi-Fi settings page must expose one readable switch")
            throw Prerequisite.invalid("actual Wi-Fi switch unavailable")
        }
    }
    @MainActor
    func setSettingsSwitch(_ labels: [String], to wanted: Int, settings: XCUIApplication) throws {
        try requireSettingsForeground(settings)
        guard let actual = uniqueSettingsSwitch(labels, settings: settings) else {
            captureSettings(settings, name: "settings-switch-not-safe-to-change")
            XCTFail("Do not change a switch whose current identity and value are unknown")
            throw Prerequisite.invalid("OS network switch change not safe")
        }
        if actual.observation.value != wanted {
            guard let current = uniqueSettingsSwitch(labels, settings: settings),
                  current.observation.identity == actual.observation.identity,
                  current.observation.value == actual.observation.value else {
                captureSettings(settings, name: "settings-switch-owner-changed-before-tap")
                XCTFail("The exact Settings row/control and value must still match immediately before its one native tap")
                throw Prerequisite.invalid("OS network switch owner changed")
            }
            current.control.tap()
        }
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard let observed = self.uniqueSettingsSwitch(labels, settings: settings),
                  observed.observation.identity == actual.observation.identity else { return false }
            return observed.observation.value == wanted
        }, object: nil)
        guard XCTWaiter.wait(for: [changed], timeout: 5) == .completed else {
            captureSettings(settings, name: "settings-switch-change-not-observed")
            XCTFail("The actual Settings value did not reach the requested state; preserve the current OS state")
            throw Prerequisite.invalid("OS network switch outcome unconfirmed")
        }
    }
    @MainActor
    func disableNetworkUsingActualSettings(_ settings: XCUIApplication) throws -> [String: Any] {
        try requireSettingsRoot(settings)
        let originalAirplane = try observeSettingsSwitch(airplaneLabels, settings: settings, name: "settings-original-airplane")
        try openSettingsWiFi(settings)
        let originalWiFi = try observeSettingsSwitch(wifiLabels, settings: settings, name: "settings-original-wifi")
        try requireSettingsRoot(settings)
        try setSettingsSwitch(airplaneLabels, to: 1, settings: settings)
        let enabledAirplane = try observeSettingsSwitch(airplaneLabels, settings: settings, name: "settings-airplane-enabled")
        try openSettingsWiFi(settings)
        try setSettingsSwitch(wifiLabels, to: 0, settings: settings)
        let disabledWiFi = try observeSettingsSwitch(wifiLabels, settings: settings, name: "settings-wifi-disabled")
        try requireSettingsRoot(settings)
        let finalAirplane = try observeSettingsSwitch(airplaneLabels, settings: settings, name: "settings-final-airplane-after-wifi")
        guard enabledAirplane.value == 1, finalAirplane.value == 1, disabledWiFi.value == 0 else {
            XCTFail("Actual Airplane=1 and Wi-Fi=0 observations are required before checking the system network path")
            throw Prerequisite.invalid("OS network switches not confirmed")
        }
        return ["settingsBundleIdentifier": "com.apple.Preferences",
            "originalAirplane": originalAirplane.json, "originalWiFi": originalWiFi.json,
            "airplaneAfterEnable": enabledAirplane.json, "wifiAfterDisable": disabledWiFi.json,
            "airplaneAfterWiFiObservation": finalAirplane.json,
            "privateSettingsFallbackNavigationUsed": settingsFallbackNavigationUsed,
            "observationBoundary": "Exact Settings switch observations at recorded times; these switches alone do not prove system offline"]
    }
    @MainActor
    func captureSettings(_ settings: XCUIApplication, name: String) {
        keep(settings, name: name)
        let ax = XCTAttachment(string: settings.debugDescription)
        ax.name = name + "-actual-AX"; ax.lifetime = .keepAlways; add(ax)
    }
    final class OfflinePathCapture: @unchecked Sendable {
        let lock = NSLock()
        var observed: [[String: Any]] = []
        var limited = false
        func receive(_ path: NWPath) -> Bool {
            func interface(_ type: NWInterface.InterfaceType) -> String {
                switch type {
                case .wifi: return "wifi"
                case .cellular: return "cellular"
                case .wiredEthernet: return "wiredEthernet"
                case .loopback: return "loopback"
                case .other: return "other"
                @unknown default: return "unknown"
                }
            }
            let status: String
            switch path.status {
            case .satisfied: status = "satisfied"
            case .unsatisfied: status = "unsatisfied"
            case .requiresConnection: status = "requiresConnection"
            @unknown default: status = "unknown"
            }
            let sample: [String: Any] = ["status": status, "observedUptime": ProcessInfo.processInfo.systemUptime,
                "availableInterfaceTypes": Array(Set(path.availableInterfaces.map { interface($0.type) })).sorted(),
                "usedInterfaceTypes": [NWInterface.InterfaceType.wifi, .cellular, .wiredEthernet, .loopback, .other]
                    .filter { path.usesInterfaceType($0) }.map(interface)]
            lock.lock()
            if observed.count < 16 { observed.append(sample) } else { limited = true }
            lock.unlock()
            return path.status == .unsatisfied
        }
        var samples: [[String: Any]] { lock.lock(); defer { lock.unlock() }; return observed }
        var limitReached: Bool { lock.lock(); defer { lock.unlock() }; return limited }
    }
    @MainActor
    func observeUnsatisfiedSystemPath(settings: XCUIApplication) throws -> [String: Any] {
        let capture = OfflinePathCapture(), received = DispatchSemaphore(value: 0)
        let queue = DispatchQueue(label: "io.reader.minliny.uitest.offline-path", qos: .utility)
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { path in if capture.receive(path) { received.signal() } }
        monitor.start(queue: queue)
        let outcome = received.wait(timeout: .now() + 5)
        monitor.cancel()
        queue.sync {}
        let samples = capture.samples
        let result: [String: Any] = ["samples": samples, "waitLimitSeconds": 5,
            "unsatisfiedObservedWithinLimit": outcome == .success,
            "sampleLimitReached": capture.limitReached,
            "boundary": "Network.framework system default path observation only; no URL, IP, SSID, credentials or reachability probe"]
        let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: result, options: [.sortedKeys]), uniformTypeIdentifier: "public.json")
        attachment.name = "actual-system-network-path-before-offline-reader"; attachment.lifetime = .keepAlways; add(attachment)
        captureSettings(settings, name: "settings-at-system-path-observation")
        guard outcome == .success, !capture.limitReached, samples.last?["status"] as? String == "unsatisfied" else {
            XCTFail("The actual system default path must be unsatisfied before claiming OS-offline cached reading; keep the current OS switches unchanged")
            throw Prerequisite.invalid("system path not observed unsatisfied")
        }
        return result
    }

    /// Select this method only after an actual alternate candidate has been
    /// observed. Missing candidates or an unexpected outcome FAIL; a bad source
    /// is never manufactured to make the rollback branch run.
}
