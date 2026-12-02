import XCTest
import UIKit
import Vision
import CryptoKit
import CoreFoundation

/// Select only after a read-only snapshot of the actual admitted library.
/// Original-library selectors keep environment in the runner. The isolated
/// native cleanup selector forwards only its fixed DEBUG mode and fresh UUID;
/// no URL, body, queue, delay, clock or original file is injected or replaced.
final class ReaderOnlineDownloadControlJourneyTests: XCTestCase {
    enum Prerequisite: Error { case invalid(String) }
    struct Book {
        let source: String
        let id: String
        let title: String
        var identity: String { source + "|" + id }
    }
    struct Observation: Equatable {
        let state: String
        let attempts: UInt32
    }

    override func setUpWithError() throws { continueAfterFailure = false }

    /// A single ordinary product-route retry of the retained real orphan task.
    /// The stopped preproof and independent Host/Core postproof own admission,
    /// receipt and preservation facts; a returned tap is not an accepted ACK.
    func testExistingOffShelfFailedDownloadIsReachableFromGlobalManagementAndSingleRetryUsesOriginalTask() throws {
        struct Preproof: Decodable {
            let schemaVersion: Int
            let policy: String
            let capturedAtUTC: String
            let targetUDID: String
            let bundleID: String
            let coreCommit: String
            let snapshotSHA256: String
            let captureReceiptsSHA256: String
            let hostCommandCount: Int
            let taskCount: Int
            let physicalBodyCount: Int
            let sourceId: String
            let bookId: String
            let chapterIndex: UInt32
            let state: String
            let attempts: UInt32
            let maxAttempts: UInt32
            let lastError: String
            let queueRowSHA256: String
            let onShelf: Bool
            let readingProgressPresent: Bool
            let cachedBodyPresent: Bool
            let sourceConfigured: Bool
            let originalUnknownOperationID: String
            let originalUnknownCommandSHA256: String
        }
        #if targetEnvironment(simulator)
        XCTFail("This selector requires the retained real task on the original physical iPhone")
        throw Prerequisite.invalid("global download physical target")
        #endif
        let raw = try required("READER_GLOBAL_DOWNLOAD_RETRY_PREPROOF_JSON")
        let expectedSHA = try required("READER_GLOBAL_DOWNLOAD_RETRY_PREPROOF_SHA256")
        let expectedCore = try required("READER_GLOBAL_DOWNLOAD_RETRY_EXPECTED_CORE_COMMIT")
        let target = try required("READER_PHYSICAL_TARGET_UDID")
        func hex(_ text: String, count: Int) -> Bool {
            text.utf8.count == count && text.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
        }
        let bytes = Data(raw.utf8)
        let actualSHA = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        guard bytes.count <= 16 * 1024, hex(expectedSHA, count: 64), actualSHA == expectedSHA else {
            XCTFail("Require the exact fresh external stopped-library retry proof before launching the App")
            throw Prerequisite.invalid("global retry preproof SHA")
        }
        let proof = try JSONDecoder().decode(Preproof.self, from: bytes)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let captured = formatter.date(from: proof.capturedAtUTC) ?? ISO8601DateFormatter().date(from: proof.capturedAtUTC)
        let age = captured.map { Date().timeIntervalSince($0) }
        guard proof.schemaVersion == 1, proof.policy == "physical-global-orphan-download-retry-v1",
              let age, (0...600).contains(age), proof.bundleID == "io.reader.minliny.free",
              proof.targetUDID == target,
              target.range(of: #"^(?:[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}|[0-9A-Fa-f]{40})$"#, options: .regularExpression) != nil,
              ProcessInfo.processInfo.environment["SIMULATOR_UDID"] == nil,
              hex(expectedCore, count: 40), proof.coreCommit == expectedCore,
              [proof.snapshotSHA256, proof.captureReceiptsSHA256, proof.queueRowSHA256].allSatisfy({ hex($0, count: 64) }),
              (581...1_000_000).contains(proof.hostCommandCount),
              (51...1_000_000).contains(proof.taskCount), (57...1_000_000).contains(proof.physicalBodyCount),
              proof.sourceId == "https://m.idejian.com", proof.bookId == "https://m.idejian.com/book/13256174",
              proof.chapterIndex == 100, proof.state == "failed", proof.attempts == 3, proof.maxAttempts == 3,
              proof.lastError == "source returned empty chapter content",
              proof.queueRowSHA256 == "79b87ddf8017fceb992ce6a211068603207c0c64377cda0fc9b5e122fa96fa19",
              !proof.onShelf, !proof.readingProgressPresent, !proof.cachedBodyPresent, proof.sourceConfigured,
              proof.originalUnknownOperationID == "0ad35be2-67cd-43a0-b4b4-34e98814e40d",
              proof.originalUnknownCommandSHA256 == "b8da0dd291ca82d63ba2afb88a9e371a280cfd130317c6d7e5e167f0e93a8f82" else {
            XCTFail("Require this exact untouched genuine off-shelf failed task; never admit another book or invent a failure")
            throw Prerequisite.invalid("global retry original task")
        }
        let book = Book(source: proof.sourceId, id: proof.bookId, title: "")
        let app = XCUIApplication(bundleIdentifier: proof.bundleID)
        guard app.state == .notRunning else {
            XCTFail("Root must bind an actually stopped copy before this ordinary cold launch")
            throw Prerequisite.invalid("global retry stopped App")
        }
        app.launchEnvironment = [:]
        app.launchArguments = []
        app.launch()
        func one(_ id: String, type: XCUIElement.ElementType) throws -> XCUIElement {
            let matches = app.descendants(matching: type).matching(NSPredicate(format: "identifier == %@", id))
            guard matches.firstMatch.waitForExistence(timeout: 15), matches.count == 1 else {
                keep(app, name: "global-download-retry-missing-exact-element")
                XCTFail("Require exactly one ordinary product element: " + id)
                throw Prerequisite.invalid(id)
            }
            return matches.firstMatch
        }
        let more = app.buttons["更多书架操作"]
        guard more.waitForExistence(timeout: 25), more.isHittable else {
            XCTFail("The normal cold App must show its bookshelf without a fake reader or test host")
            throw Prerequisite.invalid("global retry bookshelf")
        }
        XCTAssertFalse(app.textViews["reading-body"].exists)
        more.tap()
        let entry = try one("bookshelf-download-management", type: .button)
        guard entry.isEnabled && entry.isHittable else { throw Prerequisite.invalid("global download ordinary entry") }
        entry.tap()
        let failed = try one("download-management-filter-failed", type: .button)
        guard failed.isEnabled && failed.isHittable else { throw Prerequisite.invalid("global failed filter") }
        failed.tap()
        let rowID = "download-management-book:" + String(proof.sourceId.utf8.count) + ":" + proof.sourceId
            + String(proof.bookId.utf8.count) + ":" + proof.bookId
        let row = try one(rowID, type: .button)
        guard row.isEnabled && row.isHittable else {
            XCTFail("The one real failed off-shelf book must be directly reachable in the failed-task list")
            throw Prerequisite.invalid("global orphan row")
        }
        keep(app, name: "global-download-real-off-shelf-failed-book")
        row.tap()
        let detailID = "online-download-book-identity:" + String(proof.sourceId.utf8.count) + ":" + proof.sourceId
            + String(proof.bookId.utf8.count) + ":" + proof.bookId
        _ = try one(detailID, type: .staticText)
        XCTAssertFalse(app.textViews["reading-body"].exists)
        let before = try readObservation(proof.chapterIndex, book: book, app: app)
        XCTAssertEqual(before, Observation(state: "失败", attempts: proof.attempts))
        let error = try one("online-download-error:" + book.identity + ":100", type: .staticText)
        XCTAssertEqual(error.label, proof.lastError)
        let retry = control("resume", index: proof.chapterIndex, book: book, app: app)
        guard retry.exists && retry.label == "重试" && retry.isEnabled && retry.isHittable else {
            XCTFail("Only this exact existing failed task's original Retry is authorized")
            throw Prerequisite.invalid("global original retry")
        }
        facts(["preproofSHA256": expectedSHA, "snapshotSHA256": proof.snapshotSHA256,
               "coreCommit": proof.coreCommit, "sourceId": proof.sourceId, "bookId": proof.bookId,
               "chapterIndex": "100", "queueRowSHA256": proof.queueRowSHA256,
               "beforeHostCount": String(proof.hostCommandCount), "beforeTaskCount": String(proof.taskCount),
               "beforeBodyCount": String(proof.physicalBodyCount), "retryTapCount": "0",
               "boundary": "Actual ordinary off-shelf route and original row only. No re-add, reader, catalog update or fabricated source/body. Root must bind the final original resume/acquire receipt and preserve every other queue/body/Host/source/progress fact."],
              name: "global-download-original-failed-task-before-single-retry")
        retry.tap() // Exactly one native action; no retry loop or replacement intent.
        let taskState = state(proof.chapterIndex, book: book, app: app)
        // This existing action is never tapped. Its enabled binding is the
        // shared original resume/control owner's pending barrier in this page.
        let clear = app.buttons.matching(NSPredicate(format: "label == %@", "清除此章下载"))
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            taskState.exists && ["失败", "已完成"].contains(taskState.label)
                && clear.count == 1 && clear.firstMatch.isEnabled
        }, object: nil)
        guard XCTWaiter.wait(for: [settled], timeout: 150) == .completed else {
            keep(app, name: "global-download-single-retry-unresolved")
            XCTFail("The one real retry remained unresolved; preserve its original operation and do not start another")
            throw Prerequisite.invalid("global original retry unresolved")
        }
        let after = try readObservation(proof.chapterIndex, book: book, app: app)
        let actualError = exact("online-download-error:" + book.identity + ":100", type: .staticText, app: app)
        if after.state == "失败" { XCTAssertTrue(actualError.exists && !actualError.label.isEmpty) }
        keep(app, name: "global-download-single-retry-actual-terminal-projection")
        facts(["preproofSHA256": expectedSHA, "retryTapCount": "1", "state": after.state,
               "attempts": String(after.attempts), "lastError": actualError.exists ? actualError.label : "",
               "boundary": "Native route/tap and terminal task projection only. Failure remains failure. Returned tap, idle UI and this method result do not prove resume ACK, child acquisition, body completeness or data preservation; the external original-lineage postproof is mandatory."],
              name: "global-download-single-retry-ui-observation")
        app.terminate()
    }

    /// Root binds a fresh stopped physical App snapshot before selecting this
    /// method, then independently compares the retained ledger after it. The
    /// runner reads the summary and first/middle/last task rows only; all 50
    /// task rows remain an external ledger comparison, never a UI-count claim.
    /// It never opens a reader session.
    func testPhysicalRetainedWholeDownloadSummaryAndSecondColdLaunchWithoutRedispatch() throws {
        struct Position: Decodable {
            let chapterIndex: UInt32
            let chapterOffset: UInt64
            let chapterProgress: Double
            let locationRevision: String?
        }
        struct Counts: Decodable {
            let completed: UInt32
            let cached: UInt32
            let failed: UInt32
            let paused: UInt32
        }
        struct Task: Decodable {
            let chapterIndex: UInt32
            let state: String
            let attempts: UInt32
            let maxAttempts: UInt32
        }
        struct Preproof: Decodable {
            let schemaVersion: Int
            let policy: String
            let capturedAtUTC: String
            let targetUDID: String
            let bundleID: String
            let sourceId: String
            let bookId: String
            let title: String
            let ledgerSHA256: String
            let progressSHA256: String
            let currentPosition: Position
            let chapterCount: UInt32
            let summaryCounts: Counts
            let tasks: [Task]
            let taskProjectionSHA256: String
            let physicalBodyCount: UInt32
            let pendingOperationCount: Int
            let otherBookFailedTaskCount: Int
        }
        #if targetEnvironment(simulator)
        XCTFail("This selector requires the original physical iPhone library")
        throw Prerequisite.invalid("physical download-summary target")
        #endif
        let raw = try required("READER_PHYSICAL_DOWNLOAD_SUMMARY_PREPROOF_JSON")
        let expectedSHA = try required("READER_PHYSICAL_DOWNLOAD_SUMMARY_PREPROOF_SHA256")
        let target = try required("READER_PHYSICAL_TARGET_UDID")
        let ledgerSHA = try required("READER_PHYSICAL_DOWNLOAD_LEDGER_SHA256")
        let progressSHA = try required("READER_PHYSICAL_DOWNLOAD_PROGRESS_SHA256")
        let book = Book(source: try required("READER_ONLINE_SOURCE_ID"), id: try required("READER_ONLINE_BOOK_ID"),
                        title: try required("READER_ONLINE_BOOK_TITLE"))
        let bytes = Data(raw.utf8)
        func digest(_ bytes: Data) -> String { SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() }
        func isSHA(_ value: String) -> Bool { value.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil }
        guard bytes.count <= 32 * 1024, isSHA(expectedSHA), digest(bytes) == expectedSHA else {
            XCTFail("Bind the exact external physical snapshot preproof bytes before any App launch")
            throw Prerequisite.invalid("physical download-summary proof digest")
        }
        let proof = try JSONDecoder().decode(Preproof.self, from: bytes)
        let timestamp = ISO8601DateFormatter()
        timestamp.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let captured = timestamp.date(from: proof.capturedAtUTC) ?? ISO8601DateFormatter().date(from: proof.capturedAtUTC)
        let age = captured.map { Date().timeIntervalSince($0) }
        let counts = proof.summaryCounts
        guard proof.schemaVersion == 1, proof.policy == "physical-shelf-download-summary-readonly-v1",
              let age, (0...1800).contains(age),
              target.range(of: #"^(?:[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}|[0-9A-Fa-f]{40})$"#, options: .regularExpression) != nil,
              proof.targetUDID == target, proof.bundleID == "io.reader.minliny.free",
              ProcessInfo.processInfo.environment["SIMULATOR_UDID"] == nil,
              proof.sourceId == "https://dushu.baidu.com/", proof.sourceId == book.source,
              proof.bookId == book.id, proof.title == book.title,
              isSHA(ledgerSHA), proof.ledgerSHA256 == ledgerSHA,
              isSHA(progressSHA), proof.progressSHA256 == progressSHA,
              proof.currentPosition.chapterIndex < proof.chapterCount,
              proof.currentPosition.chapterProgress.isFinite,
              (0...1).contains(proof.currentPosition.chapterProgress),
              proof.chapterCount == 50, counts.completed == 50, counts.cached == 0,
              counts.failed == 0, counts.paused == 0,
              proof.tasks.map(\.chapterIndex) == Array(UInt32(0)..<UInt32(50)),
              proof.tasks.allSatisfy({ $0.state == "completed" && $0.attempts > 0 && $0.maxAttempts > 0 }),
              proof.physicalBodyCount >= counts.completed, proof.pendingOperationCount == 0,
              proof.otherBookFailedTaskCount > 0, isSHA(proof.taskProjectionSHA256) else {
            XCTFail("Require this fresh physical free-bundle library's exact Baidu completion, current progress and settled ledger; another book's failed task must remain separate")
            throw Prerequisite.invalid("physical download-summary snapshot identity")
        }
        let projection: [[String: Any]] = proof.tasks.map {
            ["chapterIndex": $0.chapterIndex, "state": $0.state, "attempts": $0.attempts, "maxAttempts": $0.maxAttempts]
        }
        guard digest(try JSONSerialization.data(withJSONObject: projection, options: [.sortedKeys])) == proof.taskProjectionSHA256 else {
            XCTFail("Every expected row must belong to the externally bound current task projection")
            throw Prerequisite.invalid("physical download-summary task projection")
        }
        facts(["preproofSHA256": expectedSHA, "capturedAtUTC": proof.capturedAtUTC, "targetUDID": target,
               "bundleID": proof.bundleID, "bookIdentity": book.identity,
               "ledgerSHA256": ledgerSHA, "progressSHA256": progressSHA,
               "currentChapter": String(proof.currentPosition.chapterIndex),
               "currentScalarOffset": String(proof.currentPosition.chapterOffset),
               "currentChapterProgress": String(proof.currentPosition.chapterProgress),
               "currentLocationRevision": proof.currentPosition.locationRevision ?? "null",
               "otherBookFailedTaskCount": String(proof.otherBookFailedTaskCount),
               "boundary": "These are external prelaunch facts; UI reading never substitutes for postlaunch ledger/progress comparison"],
              name: "physical-retained-download-summary-preproof")

        let app = XCUIApplication(bundleIdentifier: proof.bundleID)
        guard app.state == .notRunning else {
            XCTFail("Root must stop the original App before its fresh snapshot and this first cold launch")
            throw Prerequisite.invalid("physical download-summary cold prerequisite")
        }
        let summaryID = "online-download-summary:" + book.identity
        let expectedSummary = "已完成 50 · 缓存 0 · 失败 0 · 暂停 0"
        let sampledIndexes: [UInt32] = [0, 24, 49]
        func assertNoReaderOrDownloadControls() {
            XCTAssertFalse(app.textViews["reading-body"].exists, "Shelf status must never open the original reading session")
            let ids = ["reader-more", "online-download-selected", "online-update-catalog", "online-download-close"]
            let labels = ["整本下载", "下载所选", "清理自动缓存", "清除此章下载"]
            XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier IN %@ OR label IN %@", ids, labels)).count, 0,
                           "Only the read-only shelf status is permitted")
        }
        func reveal(_ element: XCUIElement, in scroll: XCUIElement, towardTop: Bool = false) throws {
            func finiteVisibleFrame(_ frame: CGRect) -> Bool {
                !frame.isNull && !frame.isInfinite && frame.minX.isFinite && frame.minY.isFinite
                    && frame.width.isFinite && frame.height.isFinite && frame.width > 0 && frame.height > 0
            }
            guard scroll.exists else {
                XCTFail("The exact read-only summary scroll must be visible before scrolling")
                throw Prerequisite.invalid("physical download-summary viewport")
            }
            let viewport = scroll.frame.intersection(app.frame)
            guard finiteVisibleFrame(viewport) else {
                XCTFail("The exact summary scroll must intersect the visible App window with finite bounds")
                throw Prerequisite.invalid("physical download-summary visible viewport")
            }
            for _ in 0..<60 {
                if element.exists {
                    let frame = element.frame
                    if finiteVisibleFrame(frame), viewport.contains(frame),
                       finiteVisibleFrame(frame.intersection(viewport)) { return }
                }
                if towardTop { scroll.swipeDown() } else { scroll.swipeUp() }
            }
            XCTFail("The exact original summary row was not reachable through its native scroll view")
            throw Prerequisite.invalid("physical download-summary row")
        }
        for launch in 1...2 {
            app.launch()
            guard app.buttons["更多书架操作"].waitForExistence(timeout: 25) else {
                XCTFail("Cold launch must return directly to the original shelf without opening a reader")
                throw Prerequisite.invalid("physical download-summary shelf")
            }
            assertNoReaderOrDownloadControls()
            // Production shelf AX uses raw ReaderBook.bookId; the test's
            // Book.id is that raw value, while Book.identity is source|bookId.
            // Duplicate raw IDs fail here rather than choosing an ambiguous
            // row. The menu entry must then prove the exact source identity.
            // Do not tap the book or use a coordinate fallback.
            let rows = app.descendants(matching: .button).matching(NSPredicate(format: "identifier == %@", "book-" + book.id))
            guard rows.firstMatch.waitForExistence(timeout: 15), rows.count == 1, rows.firstMatch.isHittable else {
                XCTFail("The exact original shelf book must already be uniquely visible")
                throw Prerequisite.invalid("physical download-summary original shelf row")
            }
            rows.firstMatch.press(forDuration: 1)
            let entry = exact("shelf-download-status:" + book.identity, type: .button, app: app)
            guard entry.waitForExistence(timeout: 10), entry.label == "下载状态", entry.isEnabled, entry.isHittable else {
                XCTFail("Require the native read-only entry for this exact source/book; never fall back to opening its body")
                throw Prerequisite.invalid("physical download-summary native entry")
            }
            entry.tap()
            let summary = exact(summaryID, type: .staticText, app: app)
            guard summary.waitForExistence(timeout: 30) else {
                XCTFail("The source-qualified summary must load from the retained real library")
                throw Prerequisite.invalid("physical download-summary response")
            }
            XCTAssertEqual(summary.label, expectedSummary, "Do not merge the other book's retained failed task into this book")
            XCTAssertEqual(exact("online-download-summary-title:" + book.identity, type: .staticText, app: app).label, book.title)
            XCTAssertTrue(exact("online-download-summary-source:" + book.identity, type: .staticText, app: app).exists)
            assertNoReaderOrDownloadControls()
            let scroll = app.scrollViews["online-download-summary-scroll"]
            var observed: [String: String] = [:]
            for index in sampledIndexes {
                let expected = proof.tasks[Int(index)]
                let suffix = book.identity + ":" + String(expected.chapterIndex)
                let row = exact("online-download-summary-chapter:" + suffix, app: app)
                try reveal(row, in: scroll)
                let state = exact("online-download-summary-state:" + suffix, type: .staticText, app: app)
                let observedState = state.label
                XCTAssertEqual(observedState, "已完成")
                let attempts = exact("online-download-summary-attempts:" + suffix, type: .staticText, app: app)
                let expectedAttempts = "尝试 \(expected.attempts) / \(expected.maxAttempts)"
                XCTAssertEqual(attempts.label, expectedAttempts, "Keep the externally observed original task counter")
                observed[String(expected.chapterIndex)] = observedState + ":" + attempts.label
            }
            try reveal(summary, in: scroll, towardTop: true)
            XCTAssertEqual(summary.label, expectedSummary)
            assertNoReaderOrDownloadControls()
            facts(observed, name: "physical-retained-download-summary-launch-" + String(launch) + "-sampled-rows")
            keep(app, name: "physical-retained-download-summary-launch-" + String(launch))
            let close = exact("online-download-summary-close", type: .button, app: app)
            guard close.exists, close.isEnabled, close.isHittable else {
                XCTFail("Close only this read-only summary through its native header")
                throw Prerequisite.invalid("physical download-summary close")
            }
            close.tap()
            wait("Return to the same shelf without a reader save barrier", timeout: 10) {
                !summary.exists && app.buttons["更多书架操作"].isHittable
            }
            assertNoReaderOrDownloadControls()
            if launch == 1 {
                app.terminate()
                XCTAssertTrue(app.wait(for: .notRunning, timeout: 10), "The second launch must start a new App process")
            }
        }
        facts(["summary": expectedSummary, "sampledTaskRowsObservedOnEachLaunch": String(sampledIndexes.count),
               "sampledChapterIndexes": sampledIndexes.map(String.init).joined(separator: ","),
               "downloadOrControlIntentRequested": "false", "readerSessionOpened": "false",
               "externalPostproofRequired": "All 50 original full queue rows, bodies, progress, raw files and ledger must remain exact after both cold launches; UI rows are samples only",
               "openBoundaries": "Pause, continue, cancel and OS offline are not exercised or accepted"],
              name: "physical-retained-download-summary-evidence-boundary")
    }

    /// Select only with a fresh external stopped-App preproof and a reviewed
    /// DEBUG artifact containing ReaderNativeCleanupHarness. The App prepares
    /// genuine data in a UUID library; the runner alone taps the production
    /// native confirmation. This is not permission to clean the original data.
    func testPhysicalIsolatedRealNativeCleanupConfirmExecutionAndResult() throws {
        struct Preproof: Decodable {
            let schemaVersion: Int
            let policy: String
            let capturedAtUTC: String
            let targetUDID: String
            let bundleID: String
            let runID: String
            let originalSnapshotSHA256: String
            let originalLibraryIdentitySHA256: String
            let sourcePackageSHA256: String
            let sourcePackageBytes: Int
            let completedTaskCount: Int
            let failedTaskCount: Int
            let physicalBodyCount: Int
            let oldHostCommandCount: Int
            let pendingOperationCount: Int
            let pendingOperationIDs: [String]
            let pendingOperations: [PendingOperation]
            let descriptorSHA256: String
            let preparationCommandSHA256: String
            let corePreparationPayloadSHA256: String
            let stoppedPhysicalApp: Bool
            let preserveDataUpdateVerified: Bool
            let originalFilesReadOnlySnapshot: Bool
        }
        #if !DEBUG || targetEnvironment(simulator)
        XCTFail("This selector requires the reviewed DEBUG App on the physical iPhone")
        throw Prerequisite.invalid("isolated physical native cleanup target")
        #endif
        let raw = try required("READER_NATIVE_CLEANUP_PREPROOF_JSON")
        let expectedSHA = try required("READER_NATIVE_CLEANUP_PREPROOF_SHA256")
        let target = try required("READER_PHYSICAL_TARGET_UDID")
        let runID = try required("READER_NATIVE_CLEANUP_RUN_ID")
        func digest(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
        func isSHA(_ value: String) -> Bool { value.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil }
        let bytes = Data(raw.utf8)
        guard bytes.count <= 16 * 1024, isSHA(expectedSHA), digest(bytes) == expectedSHA else {
            XCTFail("Require exact fresh external original-library preproof bytes before launching App")
            throw Prerequisite.invalid("isolated native cleanup preproof digest")
        }
        let proof = try JSONDecoder().decode(Preproof.self, from: bytes)
        let formatter = ISO8601DateFormatter(); formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let captured = formatter.date(from: proof.capturedAtUTC) ?? ISO8601DateFormatter().date(from: proof.capturedAtUTC)
        let age = captured.map { Date().timeIntervalSince($0) }
        let sourceSHA = "f26fa3bd2c9928f8a40a374e5af09dd747a484ff5094f8baf19b880c6f8ea322"
        let pendingOperationID = "0ad35be2-67cd-43a0-b4b4-34e98814e40d"
        let pendingSourceID = "https://dushu.baidu.com/"
        let pendingBookID = "https://boxnovel.baidu.com/boxnovel/wiseapi/chapterList?bookid=4345127024&pageNum=1&order=asc&site="
        let pendingCommandSHA = "b8da0dd291ca82d63ba2afb88a9e371a280cfd130317c6d7e5e167f0e93a8f82"
        let descriptorSHA = "f8eb6db590458d31ac5a60cbccdc2ef43b703867fc055d61acdd306701f61855"
        let preparationCommandSHA = "c3feb8f93a79776d5402763d8187b8730ff04b269272339d27fef810f08d8c67"
        // The external preproof policy changes independently of the unchanged
        // DEBUG harness protocol; this launch still opens only its UUID library.
        let harnessMode = "physical-isolated-native-cleanup-v1"
        guard proof.schemaVersion == 2, proof.policy == "physical-isolated-native-cleanup-v2",
              let age, (0...1800).contains(age),
              let run = UUID(uuidString: runID), run.uuidString.lowercased() == runID, proof.runID == runID,
              target.range(of: #"^(?:[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}|[0-9A-Fa-f]{40})$"#, options: .regularExpression) != nil,
              proof.targetUDID == target, proof.bundleID == "io.reader.minliny.free",
              ProcessInfo.processInfo.environment["SIMULATOR_UDID"] == nil,
              isSHA(proof.originalSnapshotSHA256), isSHA(proof.originalLibraryIdentitySHA256),
              proof.sourcePackageSHA256 == sourceSHA, proof.sourcePackageBytes == 5606,
              proof.completedTaskCount == 50, proof.failedTaskCount == 1, proof.physicalBodyCount == 57,
              proof.oldHostCommandCount == 581,
              proof.pendingOperationCount == 1, proof.pendingOperationIDs == [pendingOperationID],
              proof.descriptorSHA256 == descriptorSHA,
              proof.preparationCommandSHA256 == preparationCommandSHA,
              proof.corePreparationPayloadSHA256 == "ab54a2fef0655eecb8209bb023159e984597fd3258ca423a6b3fe63bfaa93f00",
              proof.pendingOperations.count == 1, proof.pendingOperations.allSatisfy({ pending in
                  pending.operationID == pendingOperationID && pending.method == "bookshelf.add"
                      && pending.scope == "shelf-add:" + pendingSourceID + "|" + pendingBookID
                      && pending.commandSHA256 == pendingCommandSHA
                      && !pending.completed && !pending.resultPresent && !pending.failurePresent
                      && pending.sourceId == pendingSourceID && pending.bookId == pendingBookID
                      && pending.title == "等到鸢尾纯白"
              }),
              proof.stoppedPhysicalApp, proof.preserveDataUpdateVerified, proof.originalFilesReadOnlySnapshot else {
            XCTFail("Require the exact preserved physical free-bundle library and its fresh external snapshot retaining only the original unknown add and its raw command bytes")
            throw Prerequisite.invalid("isolated native cleanup external identity")
        }
        facts(["preproofSHA256": expectedSHA, "runID": runID, "bundleID": proof.bundleID,
               "originalSnapshotSHA256": proof.originalSnapshotSHA256,
               "originalLibraryIdentitySHA256": proof.originalLibraryIdentitySHA256,
               "protectedCompletedTasks": String(proof.completedTaskCount), "protectedFailedTasks": String(proof.failedTaskCount),
               "protectedBodies": String(proof.physicalBodyCount), "protectedHostCommands": String(proof.oldHostCommandCount),
               "protectedPendingOperationID": pendingOperationID, "protectedPendingCommandSHA256": pendingCommandSHA,
               "protectedDescriptorSHA256": descriptorSHA,
               "protectedPreparationCommandSHA256": preparationCommandSHA,
               "protectedCorePreparationPayloadSHA256": proof.corePreparationPayloadSHA256,
               "boundary": "Root must independently compare the original full library after termination; this selector never opens it"],
              name: "physical-isolated-native-cleanup-external-preproof")
        let app = XCUIApplication(bundleIdentifier: proof.bundleID)
        guard app.state == .notRunning else {
            XCTFail("The original App must remain stopped after its external snapshot")
            throw Prerequisite.invalid("isolated native cleanup cold prerequisite")
        }
        app.launchEnvironment = ["READER_NATIVE_CLEANUP_MODE": harnessMode,
                                 "READER_NATIVE_CLEANUP_RUN_ID": runID]
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } } // Retain failed UUID data for inspection.
        let readyIDs = ["native-cleanup-ready-identity", "native-cleanup-ready-source", "native-cleanup-ready-inventory"]
        let finalIDs = ["native-cleanup-finished-result", "native-cleanup-finished-isolation"]
        func compactProof(_ ids: [String], keys: Set<String>) -> [String: Any]? {
            var combined: [String: Any] = [:]
            for id in ids {
                let element = exact(id, app: app)
                guard element.exists, let data = element.label.data(using: .utf8), data.count <= 256,
                      let fields = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
                for (key, value) in fields {
                    guard combined.updateValue(value, forKey: key) == nil else { return nil }
                }
            }
            return Set(combined.keys) == keys ? combined : nil
        }
        let readyKeys: Set<String> = ["r", "m", "bundle", "e", "o", "d", "s", "n", "src", "t", "b", "summary", "title", "detail"]
        let finalKeys: Set<String> = ["r", "n", "b", "a", "c", "p", "e", "h", "z", "x", "o", "removed"]
        func proofDiagnostics(_ ids: [String], stage: String) {
            let details = ids.map { id -> String in
                let element = exact(id, app: app)
                return id + ": exists=" + String(element.exists) + "; label=" + (element.exists ? element.label : "<missing>")
            }.joined(separator: "\n")
            let attachment = XCTAttachment(string: "stage=" + stage + "\n" + details + "\n" + app.debugDescription)
            attachment.name = "physical-isolated-native-cleanup-" + stage + "-compact-proof-diagnostic"
            attachment.lifetime = .keepAlways; add(attachment)
        }
        func unsignedInteger(_ value: Any?) -> UInt64? {
            guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
                  number.stringValue.range(of: #"^[0-9]+$"#, options: .regularExpression) != nil else { return nil }
            return UInt64(number.stringValue)
        }
        func attachProof(_ proof: [String: Any], _ name: String) throws {
            let data = try JSONSerialization.data(withJSONObject: proof, options: [.sortedKeys])
            let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
            attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
        }
        let stopped = app.staticTexts["隔离取证已停止"]
        let phaseElement = app.staticTexts["native-cleanup-harness-phase"]
        func harnessPhase() -> String? { phaseElement.exists ? phaseElement.label : nil }
        func hasStopped() -> Bool { harnessPhase() == "failed" || stopped.exists }
        func requireNotStopped(_ stage: String) throws {
            guard hasStopped() else { return }
            keep(app, name: "physical-isolated-native-cleanup-" + stage + "-failed")
            proofDiagnostics(readyIDs + finalIDs, stage: stage + "-failed")
            XCTFail("The isolated harness stopped during " + stage)
            throw Prerequisite.invalid("isolated native cleanup stopped during " + stage)
        }
        let open = app.buttons["native-cleanup-harness-open"]
        wait("Real source/catalog/body/download preparation must settle without a fixture fallback", timeout: 240) {
            let phase = harnessPhase()
            return phase == "ready" || phase == "failed" || stopped.exists
        }
        try requireNotStopped("preparation")
        var readyProof: [String: Any]?
        wait("Read a complete compact proof from this ready UUID before opening the production panel", timeout: 10) {
            guard harnessPhase() == "ready", open.exists && open.isHittable else { return false }
            readyProof = compactProof(readyIDs, keys: readyKeys)
            return readyProof != nil
        }
        guard let before = readyProof else {
            keep(app, name: "physical-isolated-native-cleanup-ready-proof-unavailable")
            proofDiagnostics(readyIDs, stage: "ready")
            throw Prerequisite.invalid("isolated native cleanup compact ready proof unavailable")
        }
        try attachProof(before, "physical-isolated-native-cleanup-ready-proof")
        guard before["r"] as? String == runID, before["m"] as? String == harnessMode,
              before["bundle"] as? String == proof.bundleID, isSHA(before["e"] as? String ?? ""),
              before["o"] as? String == proof.originalLibraryIdentitySHA256,
              before["d"] as? Bool == true,
              before["s"] as? String == sourceSHA, before["n"] as? Int == 5606,
              before["src"] as? String == "https://dushu.baidu.com/", before["t"] as? String == "剑来",
              let cleanableBytes = unsignedInteger(before["b"]), cleanableBytes > 0,
              let expectedSummary = before["summary"] as? String,
              let expectedTitle = before["title"] as? String,
              let expectedDetail = before["detail"] as? String else {
            XCTFail("The genuine isolated prerequisites failed; keep its evidence and do not fall back to the original library")
            throw Prerequisite.invalid("isolated native cleanup real admission")
        }
        XCTAssertFalse(app.buttons["更多书架操作"].exists)
        XCTAssertFalse(app.textViews["reading-body"].exists)
        XCTAssertTrue(open.isHittable); open.tap()
        let cleanup = app.buttons["清理自动缓存"]
        XCTAssertTrue(cleanup.waitForExistence(timeout: 20))
        let scroll = app.scrollViews["online-download-scroll"]
        for _ in 0..<6 {
            if cleanup.isHittable { break }
            scroll.swipeDown()
        }
        guard cleanup.isHittable, cleanup.isEnabled, app.staticTexts[expectedSummary].exists,
              !exact("online-cache-cleanup-result", app: app).exists else {
            XCTFail("Require the actual enabled production cleanup button and complete real inventory")
            throw Prerequisite.invalid("isolated native cleanup production inventory")
        }
        cleanup.tap()
        let alert = app.alerts["清理自动缓存？"]
        guard alert.waitForExistence(timeout: 10), app.alerts.count == 1,
              alert.staticTexts["保留当前章和已完成下载；书架、阅读位置及原书不变。"].exists,
              alert.buttons["清理"].isHittable, alert.buttons["取消"].exists else {
            XCTFail("Require the exact production native confirmation before its only confirm tap")
            throw Prerequisite.invalid("isolated native cleanup native alert")
        }
        keep(app, name: "physical-isolated-native-cleanup-before-confirm")
        alert.buttons["清理"].tap() // Exactly one real native confirm; no retry.
        let result = exact("online-cache-cleanup-result", app: app)
        wait("The production owner must show the original cleanup ACK result", timeout: 45) {
            !alert.exists && result.exists && app.staticTexts[expectedTitle].exists && app.staticTexts[expectedDetail].exists
        }
        XCTAssertEqual(expectedTitle, "自动缓存清理完成")
        func visibleResultText(_ element: XCUIElement) -> Bool {
            let frame = element.frame, visible = frame.intersection(app.frame)
            return element.exists && !frame.isNull && !frame.isInfinite && frame.width > 0 && frame.height > 0 &&
                !visible.isNull && visible.width > 0 && visible.height >= min(frame.height, 14)
        }
        for _ in 0..<6 {
            if visibleResultText(app.staticTexts[expectedTitle]) && visibleResultText(app.staticTexts[expectedDetail]) { break }
            scroll.swipeUp()
        }
        guard visibleResultText(app.staticTexts[expectedTitle]), visibleResultText(app.staticTexts[expectedDetail]) else {
            XCTFail("Require the actual result title and original-ACK detail on screen before the screenshot")
            throw Prerequisite.invalid("isolated native cleanup visible result")
        }
        keep(app, name: "physical-isolated-native-cleanup-native-result")
        let close = app.buttons["online-download-close"]
        XCTAssertTrue(close.isHittable); close.tap()
        let finish = app.buttons["native-cleanup-harness-finish"]
        XCTAssertTrue(finish.waitForExistence(timeout: 10)); XCTAssertTrue(finish.isHittable); finish.tap()
        wait("Read the exact original command, verify preservation, close, and remove only this UUID library", timeout: 45) {
            let phase = harnessPhase()
            return phase == "finished" || phase == "failed" || app.staticTexts["隔离原生清理取证已核对"].exists || stopped.exists
        }
        try requireNotStopped("finish")
        var finalProof: [String: Any]?
        wait("Read the complete compact final proof for this UUID", timeout: 10) {
            guard harnessPhase() == "finished" else { return false }
            finalProof = compactProof(finalIDs, keys: finalKeys)
            return finalProof != nil
        }
        guard let after = finalProof else {
            keep(app, name: "physical-isolated-native-cleanup-final-proof-unavailable")
            proofDiagnostics(finalIDs, stage: "finished")
            throw Prerequisite.invalid("isolated native cleanup compact final proof unavailable")
        }
        try attachProof(after, "physical-isolated-native-cleanup-finished-proof")
        guard after["r"] as? String == runID, isSHA(after["e"] as? String ?? ""),
              after["n"] as? Int == 1, unsignedInteger(after["b"]) == cleanableBytes,
              after["a"] as? Bool == true, after["c"] as? Bool == true,
              after["p"] as? Bool == true,
              after["h"] as? Bool == true,
              after["z"] as? Bool == true, after["removed"] as? Bool == true,
              after["x"] as? Int == 2,
              after["o"] as? Bool == true else {
            XCTFail("Native result alone cannot pass original ACK, isolation or exact temporary teardown checks")
            throw Prerequisite.invalid("isolated native cleanup postconditions")
        }
        keep(app, name: "physical-isolated-native-cleanup-finished")
        app.terminate()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
        facts(["runID": runID, "nativeConfirmTapCount": "1", "nativeResultScreenshotCaptured": "true",
               "externalPostproofRequired": "All original bodies/tasks/progress/source bytes/Host commands/ledger/preferences and the entire exact original unknown pending set with its raw command bytes must be compared after App termination; no new original-library Host command is permitted",
               "boundary": "Production native confirm execution and result only in a real isolated library; not original-library cleanup or complete V4 acceptance"],
              name: "physical-isolated-native-cleanup-evidence-boundary")
    }

    /// Opens the production native cleanup confirmation, then cancels it.
    /// Root must bind a fresh original-library preproof and compare every
    /// protected cache/body/task/source/progress row after the App stops.
    /// This method never confirms the global cleanup against that library.
    func testPhysicalOriginalLibraryNativeCleanupConfirmationCancelWithoutDispatch() throws {
        struct Preproof: Decodable {
            let schemaVersion: Int
            let policy: String
            let capturedAtUTC: String
            let targetUDID: String
            let bundleID: String
            let sourceId: String
            let bookId: String
            let title: String
            let ledgerSHA256: String
            let progressSHA256: String
            let completedTaskCount: Int
            let failedTaskCount: Int
            let physicalBodyCount: Int
            let oldHostCommandCount: Int
            let pendingOperationCount: Int
            let originalChapterIndex: UInt32
        }
        #if targetEnvironment(simulator)
        XCTFail("This selector requires the original physical iPhone library")
        throw Prerequisite.invalid("physical cleanup confirmation target")
        #endif
        let raw = try required("READER_PHYSICAL_CLEANUP_CANCEL_PREPROOF_JSON")
        let expectedSHA = try required("READER_PHYSICAL_CLEANUP_CANCEL_PREPROOF_SHA256")
        let target = try required("READER_PHYSICAL_TARGET_UDID")
        let book = Book(source: try required("READER_ONLINE_SOURCE_ID"), id: try required("READER_ONLINE_BOOK_ID"),
                        title: try required("READER_ONLINE_BOOK_TITLE"))
        let bytes = Data(raw.utf8)
        func digest(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
        func isSHA(_ value: String) -> Bool { value.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil }
        guard bytes.count <= 16 * 1024, isSHA(expectedSHA), digest(bytes) == expectedSHA else {
            XCTFail("Bind the exact fresh external original-library preproof bytes before any App launch")
            throw Prerequisite.invalid("physical cleanup preproof digest")
        }
        let proof = try JSONDecoder().decode(Preproof.self, from: bytes)
        let timestamp = ISO8601DateFormatter()
        timestamp.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let captured = timestamp.date(from: proof.capturedAtUTC) ?? ISO8601DateFormatter().date(from: proof.capturedAtUTC)
        let age = captured.map { Date().timeIntervalSince($0) }
        guard proof.schemaVersion == 1, proof.policy == "physical-original-cleanup-confirmation-cancel-v1",
              let age, (0...1800).contains(age),
              target.range(of: #"^(?:[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}|[0-9A-Fa-f]{40})$"#, options: .regularExpression) != nil,
              proof.targetUDID == target, proof.bundleID == "io.reader.minliny.free",
              ProcessInfo.processInfo.environment["SIMULATOR_UDID"] == nil,
              proof.sourceId == "https://dushu.baidu.com/", proof.sourceId == book.source,
              proof.bookId == book.id, proof.title == book.title,
              isSHA(proof.ledgerSHA256), isSHA(proof.progressSHA256),
              proof.completedTaskCount == 50, proof.failedTaskCount == 1,
              proof.physicalBodyCount == 57, proof.oldHostCommandCount == 569,
              proof.pendingOperationCount == 0, proof.originalChapterIndex == 40 else {
            XCTFail("Require the fresh exact original physical free-bundle library and settled protected inventory")
            throw Prerequisite.invalid("physical cleanup original-library identity")
        }
        facts(["preproofSHA256": expectedSHA, "targetUDID": target, "bundleID": proof.bundleID,
               "bookIdentity": book.identity, "ledgerSHA256": proof.ledgerSHA256,
               "progressSHA256": proof.progressSHA256,
               "protectedCompletedTasks": String(proof.completedTaskCount),
               "protectedFailedTasks": String(proof.failedTaskCount),
               "protectedPhysicalBodies": String(proof.physicalBodyCount),
               "protectedOldHostCommands": String(proof.oldHostCommandCount),
               "boundary": "The native confirmation will be cancelled; Root compares the original data and absence of a new cache.storage.cleanup command externally"],
              name: "physical-original-cleanup-cancel-preproof")

        let app = XCUIApplication(bundleIdentifier: proof.bundleID)
        guard app.state == .notRunning else {
            XCTFail("Root must stop the original App before its fresh snapshot and this cold launch")
            throw Prerequisite.invalid("physical cleanup cold prerequisite")
        }
        app.launch()
        openEntry(book, app: app)
        XCTAssertEqual(try currentChapter(book, app: app), proof.originalChapterIndex)
        downloads(app)
        let expectedSummary = "已完成 50 · 缓存 0 · 失败 0 · 暂停 0"
        let cleanup = app.buttons["清理自动缓存"]
        revealTop(cleanup, app: app)
        guard app.staticTexts[expectedSummary].exists, cleanup.isEnabled, cleanup.isHittable,
              !exact("online-cache-cleanup-result", app: app).exists else {
            XCTFail("The retained real download status must be settled with no prior cleanup result")
            throw Prerequisite.invalid("physical cleanup native inventory")
        }
        cleanup.tap()
        let alert = app.alerts["清理自动缓存？"]
        guard alert.waitForExistence(timeout: 10), app.alerts.count == 1,
              alert.staticTexts["保留当前章和已完成下载；书架、阅读位置及原书不变。"].exists,
              alert.buttons["清理"].exists, alert.buttons["取消"].isHittable else {
            XCTFail("Require the exact native cleanup confirmation and its non-destructive cancel action")
            throw Prerequisite.invalid("physical cleanup native confirmation")
        }
        keep(app, name: "physical-original-cleanup-native-confirmation-before-cancel")
        alert.buttons["取消"].tap()
        wait("Cancel the exact native cleanup confirmation without dispatch", timeout: 10) { !alert.exists }
        XCTAssertFalse(exact("online-cache-cleanup-result", app: app).exists)
        XCTAssertTrue(app.staticTexts[expectedSummary].exists)
        keep(app, name: "physical-original-cleanup-native-confirmation-cancelled")
        app.buttons["online-download-close"].tap()
        XCTAssertEqual(try currentChapter(book, app: app), proof.originalChapterIndex)
        leave(app)
        app.terminate()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
        facts(["confirmationOpened": "true", "nativeCancelTapped": "true", "cleanupConfirmTapped": "false",
               "cleanupResultShown": "false", "originalChapterAfterCancel": String(proof.originalChapterIndex),
               "externalPostproofRequired": "No new cache.storage.cleanup original Host command; all 57 original physical bodies, 50+1 task rows, source JSON bytes, old 569 commands and progress must remain exact",
               "openBoundary": "The production native confirmation execution and result are not exercised on the original library"],
              name: "physical-original-cleanup-cancel-evidence-boundary")
    }

}
