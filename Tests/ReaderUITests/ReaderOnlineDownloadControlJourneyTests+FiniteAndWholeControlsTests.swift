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
    func testActualFiniteDownloadPauseResumeCancelAndColdRetention() throws {
        struct Preproof: Decodable {
            let schemaVersion: Int
            let policy: String
            let selector: String
            let capturedAtUTC: String
            let targetUDID: String
            let bundleID: String
            let runnerBundleID: String
            let sourceId: String
            let bookId: String
            let bookTitle: String
            let sourceVersion: String
            let firstIndex: UInt32
            let chapterCount: UInt32
            let splitIndex: UInt32
            let existingCompletedIndexes: [UInt32]
            let currentChapter: UInt32
            let selectedLeafSHA256: String
            let originalUnknownAddSHA256: String
            let originalPendingOperationIDs: [String]
            let originalHostCommandCount: Int
            let prelaunchHostCommandCount: Int
            let baseline588SHA256: String
            let artifactBindingSHA256: String
            let sourceFreezeSHA256: String
            let signedAppTreeSHA256: String
            let signedRunnerTreeSHA256: String
            let signedTestBinarySHA256: String
            let runnerExecutableSHA256: String
            let runnerInstalledPath: String
            let runnerBundleVersion: String
            let snapshotSHA256: String
            let physical: Bool
            let wired: Bool
            let bothProcessesAbsentBeforeCopy: Bool
            let historicalAudit: Bool
        }
        #if targetEnvironment(simulator)
        XCTFail("This finite selector requires the externally bound original physical iPhone library")
        throw Prerequisite.invalid("physical finite download target")
        #endif
        let raw = try required("READER_FINITE_DOWNLOAD_PREPROOF_JSON")
        let proofSHA = try required("READER_FINITE_DOWNLOAD_PREPROOF_SHA256")
        let artifactSHA = try required("READER_FINITE_DOWNLOAD_ARTIFACT_BINDING_SHA256")
        let target = try required("READER_PHYSICAL_TARGET_UDID")
        let proofBytes = Data(raw.utf8)
        func digest(_ bytes: Data) -> String { SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() }
        func isSHA(_ value: String) -> Bool { value.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil }
        guard proofBytes.count <= 64 * 1024, isSHA(proofSHA), digest(proofBytes) == proofSHA else {
            XCTFail("Require the exact fresh external r11 finite preproof bytes before launching the App")
            throw Prerequisite.invalid("finite preproof digest")
        }
        let proof = try JSONDecoder().decode(Preproof.self, from: proofBytes)
        let timestamp = ISO8601DateFormatter()
        timestamp.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let captured = timestamp.date(from: proof.capturedAtUTC) ?? ISO8601DateFormatter().date(from: proof.capturedAtUTC)
        let age = captured.map { Date().timeIntervalSince($0) }
        let book = Book(source: try required("READER_ONLINE_SOURCE_ID"), id: try required("READER_ONLINE_BOOK_ID"),
                        title: try required("READER_ONLINE_BOOK_TITLE"))
        let first = try unsigned("READER_ONLINE_CONTROL_FIRST_INDEX")
        let count = try unsigned("READER_ONLINE_CONTROL_CHAPTER_COUNT")
        let originalPendingID = "0ad35be2-67cd-43a0-b4b4-34e98814e40d"
        guard proof.schemaVersion == 5, proof.policy == "physical-real-finite-download-r11-627-v5",
              proof.selector == "ReaderOnlineDownloadControlJourneyTests/testActualFiniteDownloadPauseResumeCancelAndColdRetention",
              let age, (0...1800).contains(age), proof.physical, proof.wired,
              proof.bothProcessesAbsentBeforeCopy, !proof.historicalAudit,
              ProcessInfo.processInfo.environment["SIMULATOR_UDID"] == nil,
              UIDevice.current.userInterfaceIdiom == .phone,
              target.range(of: #"^(?:[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}|[0-9A-Fa-f]{40})$"#, options: .regularExpression) != nil,
              proof.targetUDID == target, proof.bundleID == "io.reader.minliny.free",
              proof.runnerBundleID == "io.reader.minliny.free.xctrunner",
              proof.sourceId == "https://dushu.baidu.com/", proof.sourceId == book.source,
              proof.bookId == book.id, proof.bookTitle == book.title,
              proof.sourceVersion == "47ff0e3312f354175e488ce582fcf699d0dc7a486a6f69903a0bb2b7f5894ce3",
              proof.firstIndex == first, proof.chapterCount == count, first == 14, count == 12,
              proof.splitIndex == 22,
              proof.currentChapter == 0, proof.existingCompletedIndexes == Array(UInt32(3)...UInt32(13)),
              proof.originalHostCommandCount == 588, proof.prelaunchHostCommandCount == 627,
              proof.originalPendingOperationIDs == [originalPendingID],
              proof.originalUnknownAddSHA256 == "b8da0dd291ca82d63ba2afb88a9e371a280cfd130317c6d7e5e167f0e93a8f82",
              proof.baseline588SHA256 == "fefbc0ec559976e660778954d0bda0311fb37f257a3a19809aa628628449c4fd",
              isSHA(artifactSHA), proof.artifactBindingSHA256 == artifactSHA,
              [proof.selectedLeafSHA256, proof.sourceFreezeSHA256, proof.snapshotSHA256,
               proof.signedAppTreeSHA256, proof.signedRunnerTreeSHA256,
               proof.signedTestBinarySHA256, proof.runnerExecutableSHA256].allSatisfy(isSHA) else {
            XCTFail("Require this fresh physical free-bundle installation, original 588 commands, sole historical unknown add and exact real missing selection")
            throw Prerequisite.invalid("finite physical installation and selection identity")
        }
        let runnerBundle = Bundle.main
        let testBundle = Bundle(for: ReaderOnlineDownloadControlJourneyTests.self)
        guard runnerBundle.bundleIdentifier == proof.runnerBundleID,
              runnerBundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String == proof.runnerBundleVersion,
              runnerBundle.bundleURL.resolvingSymlinksInPath().standardizedFileURL.path
                == URL(fileURLWithPath: proof.runnerInstalledPath).resolvingSymlinksInPath().standardizedFileURL.path,
              let runnerExecutable = runnerBundle.executableURL, let testExecutable = testBundle.executableURL,
              digest(try Data(contentsOf: runnerExecutable)) == proof.runnerExecutableSHA256,
              digest(try Data(contentsOf: testExecutable)) == proof.signedTestBinarySHA256 else {
            XCTFail("The executing installed Runner and selected XCTest bytes must match the externally verified same-source App/Runner pair")
            throw Prerequisite.invalid("finite executing signed Runner identity")
        }
        guard (8...12).contains(count), UInt64(first) + UInt64(count) <= UInt64(UInt32.max) else {
            XCTFail("Select only 8–12 actual missing readable canonical chapters, not a whole-book timing workaround")
            throw Prerequisite.invalid("finite original range")
        }
        let chosenRange = first..<(first + count)
        let oldCompleted = try existingCompletedIndexes()
        guard oldCompleted == Set(proof.existingCompletedIndexes) else {
            XCTFail("Existing completed indexes must match the exact prelaunch selection proof")
            throw Prerequisite.invalid("finite completed selection identity")
        }
        guard oldCompleted.allSatisfy({ !chosenRange.contains($0) }), !oldCompleted.isEmpty || count >= 9 else {
            XCTFail("Existing completed chapters must be outside the new batch; without one, reserve one of 9–12 new chapters as a completed baseline and leave at least eight for controls")
            throw Prerequisite.invalid("completed protection prerequisite")
        }

        let app = XCUIApplication(bundleIdentifier: proof.bundleID)
        // Register before any possible launch, including a later failure or
        // natural-completion XCTSkip. Only this exact free App is stopped.
        addTeardownBlock {
            if app.state != .notRunning { app.terminate() }
            XCTAssertTrue(app.wait(for: .notRunning, timeout: 10),
                          "Stop the exact finite-download App for independent postproof after every outcome")
        }
        // External stopped-copy proof remains mandatory. XCTest can itself
        // observe a suspended startup App after that capture, as in r6. Use
        // state-only diagnostics (the r6 app:nil boundary), never AX/screenshot
        // diagnostics that could launch or activate the App before this stop.
        let startupState = app.state
        let startupNormalizationAttempted = startupState != .notRunning
        if startupNormalizationAttempted { app.terminate() }
        guard app.wait(for: .notRunning, timeout: 10) else {
            XCTFail("Stop only XCTest's exact startup App before the explicit finite cold launch")
            throw Prerequisite.invalid("finite cold launch prerequisite")
        }
        facts(["preproofSHA256": proofSHA, "artifactBindingSHA256": artifactSHA,
               "sourceFreezeSHA256": proof.sourceFreezeSHA256, "snapshotSHA256": proof.snapshotSHA256,
               "originalHostCommandCount": String(proof.originalHostCommandCount),
               "originalPendingCount": String(proof.originalPendingOperationIDs.count),
               "firstIndex": String(first), "chapterCount": String(count), "splitIndex": String(proof.splitIndex),
               "startupAppState": String(describing: startupState),
               "startupNormalizationAttempted": String(startupNormalizationAttempted),
               "boundary": "External installation receipts and metadata bind the App; this Runner independently hashes its own executable and XCTest bytes. Installed App binary readback is unavailable. Exact post-run original data and ACK attribution remain required."],
              name: "physical-finite-download-prelaunch-preproof")
        app.launch(); openEntry(book, app: app)
        let originalChapter = try currentChapter(book, app: app)
        XCTAssertEqual(originalChapter, proof.currentChapter)
        for index in chosenRange {
            XCTAssertGreaterThan(abs(Int64(index) - Int64(originalChapter)), 2,
                                 "Every selected chapter must be outside the actual current +/-2 reading cache window")
        }
        hideControls(app)
        let originalProgress = app.staticTexts["reading-progress"].label
        let originalAnchor = try anchor(app)
        downloads(app)
        var protected: [UInt32: Observation] = [:]
        for index in oldCompleted.sorted() {
            let value = try observe(index, book: book, app: app)
            XCTAssertEqual(value.state, "已完成", "The optional original completed indexes must be actual completed tasks in this exact source")
            protected[index] = value
        }
        for index in chosenRange {
            let value = try observe(index, book: book, app: app)
            XCTAssertEqual(value.state, "未下载", "Do not clear, reuse or reclassify an existing cached/task chapter to create a missing prerequisite")
            XCTAssertEqual(value.attempts, 0)
        }
        facts(["sourceID": book.source, "bookID": book.id, "bookTitle": book.title,
               "currentChapter": String(originalChapter), "firstIndex": String(first), "count": String(count),
               "existingCompletedIndexes": oldCompleted.sorted().map(String.init).joined(separator: ",")],
              name: "actual-finite-download-original-selection")

        var controlStart = first
        if oldCompleted.isEmpty {
            dispatch(first..<(first + 1), app: app)
            waitState("已完成", index: first, book: book, app: app)
            waitForBatchOwner(app)
            let baseline = try observe(first, book: book, app: app)
            XCTAssertGreaterThan(baseline.attempts, 0)
            protected[first] = baseline
            controlStart += 1
        }
        let split = proof.splitIndex
        guard split > controlStart, split < chosenRange.upperBound else {
            XCTFail("The fresh r11 proof must bind both exact genuine missing chapter batches")
            throw Prerequisite.invalid("finite split identity")
        }
        let firstBatch = controlStart..<split
        let secondBatch = split..<chosenRange.upperBound
        XCTAssertGreaterThanOrEqual(firstBatch.count, 4); XCTAssertGreaterThanOrEqual(secondBatch.count, 4)
        let pauseIndex = firstBatch.upperBound - 1
        let cancelIndex = secondBatch.upperBound - 1

        dispatch(firstBatch, app: app)
        let pausedState = state(pauseIndex, book: book, app: app)
        let beforePause = try tapLiveFiniteControlOrSkip("pause", index: pauseIndex,
                                                        batch: firstBatch, book: book, app: app)
        let resume = control("resume", index: pauseIndex, book: book, app: app)
        wait("The original pause must actually reach paused and release its action owner, not remain pending", timeout: 90) {
            pausedState.exists && pausedState.label == "已暂停" && resume.exists && resume.isEnabled
        }
        let paused = try observe(pauseIndex, book: book, app: app)
        // Core returns the active attempt charge on pause(inProgress). This is
        // its actual task counter, not a physical HTTP-attempt or lease ID.
        let returnedCharge = Int64(beforePause.attempts) - Int64(paused.attempts)
        XCTAssertTrue((0...1).contains(returnedCharge))
        facts(["chapterIndex": String(pauseIndex), "observedLiveState": beforePause.state,
               "observedLiveAttempts": String(beforePause.attempts), "pausedAttempts": String(paused.attempts)],
              name: "actual-download-pause-original-task")
        keep(app, name: "actual-finite-download-paused")
        for index in firstBatch where index != pauseIndex { waitState("已完成", index: index, book: book, app: app) }
        waitForBatchOwner(app)
        XCTAssertEqual(try observe(pauseIndex, book: book, app: app), paused,
                       "Finishing the original batch must not overwrite its paused task")
        revealChapter(pauseIndex, book: book, app: app)
        XCTAssertTrue(resume.exists && resume.isEnabled && resume.isHittable); resume.tap()
        waitState("已完成", index: pauseIndex, book: book, app: app)
        let resumed = try observe(pauseIndex, book: book, app: app)
        XCTAssertEqual(resumed.attempts, paused.attempts + 1, "The same resumed Core task must acquire its real next attempt")
        // The task row can become Completed before its :acquire and resume
        // parent release their action owners. Observe the existing canClear
        // binding; never tap it or launch the next batch against that window.
        let resumedRow = exact("online-download-attempt:" + book.identity + ":" + String(pauseIndex) + ":" + String(resumed.attempts), app: app)
        let clearResumed = resumedRow.buttons["清除此章下载"]
        wait("The original Continue acquisition must release its action owner before the next finite batch", timeout: 300) {
            clearResumed.exists && clearResumed.isEnabled
        }
        keep(app, name: "actual-finite-download-resumed-and-completed")

        dispatch(secondBatch, app: app)
        let cancelledState = state(cancelIndex, book: book, app: app)
        let beforeCancel = try tapLiveFiniteControlOrSkip("cancel", index: cancelIndex,
                                                         batch: secondBatch, book: book, app: app)
        let continueCancelled = control("resume", index: cancelIndex, book: book, app: app)
        wait("The exact cancel must actually reach cancelled and release its original action owner", timeout: 90) {
            cancelledState.exists && cancelledState.label == "已取消" && continueCancelled.exists && continueCancelled.isEnabled
        }
        facts(["chapterIndex": String(cancelIndex), "observedLiveState": beforeCancel.state,
               "observedLiveAttempts": String(beforeCancel.attempts)], name: "actual-download-cancel-original-task")
        keep(app, name: "actual-finite-download-cancelled")
        for index in secondBatch where index != cancelIndex { waitState("已完成", index: index, book: book, app: app) }
        waitForBatchOwner(app)

        var settled = protected
        for index in chosenRange {
            let value = try observe(index, book: book, app: app)
            XCTAssertEqual(value.state, index == cancelIndex ? "已取消" : "已完成")
            settled[index] = value
        }
        for (index, value) in protected { XCTAssertEqual(try observe(index, book: book, app: app), value) }
        XCTAssertEqual(settled[pauseIndex], resumed)
        app.buttons["online-download-close"].tap()
        XCTAssertEqual(try currentChapter(book, app: app), originalChapter)
        hideControls(app)
        try visible(originalAnchor, app: app, name: "actual-download-controls-preserved-visible-body")
        XCTAssertEqual(app.staticTexts["reading-progress"].label, originalProgress)
        leave(app)
        app.terminate(); app.launch(); openEntry(book, app: app)
        XCTAssertEqual(try currentChapter(book, app: app), originalChapter)
        hideControls(app)
        try visible(originalAnchor, app: app, name: "actual-download-controls-cold-body-and-position")
        XCTAssertEqual(app.staticTexts["reading-progress"].label, originalProgress)
        downloads(app)
        for index in settled.keys.sorted() {
            XCTAssertEqual(try observe(index, book: book, app: app), settled[index],
                           "Cold startup must preserve the actual completed/cancelled task and its Core attempt counter")
        }
        facts(Dictionary(uniqueKeysWithValues: settled.keys.sorted().map { index in
            (String(index), settled[index].map { $0.state + ":" + String($0.attempts) } ?? "missing")
        }), name: "actual-finite-download-cold-task-projection")
        app.buttons["online-download-close"].tap(); leave(app)
        // No queue/cache cleanup and no whole-book request. Root may add exact
        // original operation/lease evidence from the read-only retained ledger;
        // these native observations never manufacture receipt identities.
    }

    /// r12 consumes a new stopped physical snapshot. Existing completed rows
    /// and the full new batch are compared externally, never replayed in UI.
    func testActualFiniteDownloadCancelAndColdRetention() throws {
        struct Preproof: Decodable {
            let schemaVersion: Int
            let policy: String
            let selector: String
            let runID: String
            let capturedAtUTC: String
            let targetUDID: String
            let bundleID: String
            let runnerBundleID: String
            let sourceId: String
            let bookId: String
            let bookTitle: String
            let sourceVersion: String
            let firstIndex: UInt32
            let chapterCount: UInt32
            let cancelIndex: UInt32
            let existingCompletedIndexes: [UInt32]
            let currentChapter: UInt32
            let selectedLeafSHA256: String
            let originalUnknownAddSHA256: String
            let originalPendingOperationIDs: [String]
            let originalHostCommandCount: Int
            let prelaunchHostCommandCount: Int
            let baseline588SHA256: String
            let baseline667SHA256: String
            let artifactBindingSHA256: String
            let sourceFreezeSHA256: String
            let signedAppTreeSHA256: String
            let signedRunnerTreeSHA256: String
            let signedTestBinarySHA256: String
            let runnerExecutableSHA256: String
            let runnerInstalledPath: String
            let runnerBundleVersion: String
            let snapshotSHA256: String
            let physical: Bool
            let wired: Bool
            let bothProcessesAbsentBeforeCopy: Bool
            let historicalAudit: Bool
        }
        #if targetEnvironment(simulator)
        XCTFail("This cancel selector requires the externally bound original physical iPhone library")
        throw Prerequisite.invalid("physical finite cancel target")
        #endif
        let raw = try required("READER_FINITE_DOWNLOAD_PREPROOF_JSON")
        let proofSHA = try required("READER_FINITE_DOWNLOAD_PREPROOF_SHA256")
        let artifactSHA = try required("READER_FINITE_DOWNLOAD_ARTIFACT_BINDING_SHA256")
        let target = try required("READER_PHYSICAL_TARGET_UDID")
        let proofBytes = Data(raw.utf8)
        func digest(_ bytes: Data) -> String { SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() }
        func isSHA(_ value: String) -> Bool { value.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil }
        guard proofBytes.count <= 64 * 1024, isSHA(proofSHA), digest(proofBytes) == proofSHA else {
            XCTFail("Require exact fresh external r12 cancel preproof bytes before launching the App")
            throw Prerequisite.invalid("finite cancel preproof digest")
        }
        let proof = try JSONDecoder().decode(Preproof.self, from: proofBytes)
        let timestamp = ISO8601DateFormatter()
        timestamp.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let captured = timestamp.date(from: proof.capturedAtUTC) ?? ISO8601DateFormatter().date(from: proof.capturedAtUTC)
        let age = captured.map { Date().timeIntervalSince($0) }
        let book = Book(source: try required("READER_ONLINE_SOURCE_ID"), id: try required("READER_ONLINE_BOOK_ID"),
                        title: try required("READER_ONLINE_BOOK_TITLE"))
        let first = try unsigned("READER_ONLINE_CONTROL_FIRST_INDEX")
        let count = try unsigned("READER_ONLINE_CONTROL_CHAPTER_COUNT")
        let oldCompleted = try existingCompletedIndexes()
        guard proof.schemaVersion == 6, proof.policy == "physical-real-finite-cancel-r12-667-v6",
              proof.selector == "ReaderOnlineDownloadControlJourneyTests/testActualFiniteDownloadCancelAndColdRetention",
              UUID(uuidString: proof.runID)?.uuidString.lowercased() == proof.runID,
              let age, (0...1800).contains(age), proof.physical, proof.wired,
              proof.bothProcessesAbsentBeforeCopy, !proof.historicalAudit,
              ProcessInfo.processInfo.environment["SIMULATOR_UDID"] == nil,
              UIDevice.current.userInterfaceIdiom == .phone,
              target.range(of: #"^(?:[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}|[0-9A-Fa-f]{40})$"#, options: .regularExpression) != nil,
              proof.targetUDID == target, proof.bundleID == "io.reader.minliny.free",
              proof.runnerBundleID == "io.reader.minliny.free.xctrunner",
              proof.sourceId == "https://dushu.baidu.com/", proof.sourceId == book.source,
              proof.bookId == book.id, proof.bookTitle == book.title,
              proof.sourceVersion == "47ff0e3312f354175e488ce582fcf699d0dc7a486a6f69903a0bb2b7f5894ce3",
              proof.firstIndex == first, first == 26, proof.chapterCount == count, count == 12,
              proof.cancelIndex == 37, proof.currentChapter == 0,
              proof.existingCompletedIndexes == Array(UInt32(3)...UInt32(25)),
              oldCompleted == Set(proof.existingCompletedIndexes),
              proof.originalHostCommandCount == 588, proof.prelaunchHostCommandCount == 667,
              proof.originalPendingOperationIDs == ["0ad35be2-67cd-43a0-b4b4-34e98814e40d"],
              proof.originalUnknownAddSHA256 == "b8da0dd291ca82d63ba2afb88a9e371a280cfd130317c6d7e5e167f0e93a8f82",
              proof.baseline588SHA256 == "fefbc0ec559976e660778954d0bda0311fb37f257a3a19809aa628628449c4fd",
              proof.baseline667SHA256 == "575532f73d5b68fde335695eb389412336e67bc8d57c940e44d3fcc7c46a1f55",
              isSHA(artifactSHA), proof.artifactBindingSHA256 == artifactSHA,
              [proof.selectedLeafSHA256, proof.sourceFreezeSHA256, proof.snapshotSHA256,
               proof.signedAppTreeSHA256, proof.signedRunnerTreeSHA256,
               proof.signedTestBinarySHA256, proof.runnerExecutableSHA256].allSatisfy(isSHA) else {
            XCTFail("Require fresh physical r12 installation, exact 667 original commands, sole historical unknown add and genuinely missing [26,38)")
            throw Prerequisite.invalid("finite cancel physical installation and selection identity")
        }
        let runnerBundle = Bundle.main
        let testBundle = Bundle(for: ReaderOnlineDownloadControlJourneyTests.self)
        guard runnerBundle.bundleIdentifier == proof.runnerBundleID,
              runnerBundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String == proof.runnerBundleVersion,
              runnerBundle.bundleURL.resolvingSymlinksInPath().standardizedFileURL.path
                == URL(fileURLWithPath: proof.runnerInstalledPath).resolvingSymlinksInPath().standardizedFileURL.path,
              let runnerExecutable = runnerBundle.executableURL, let testExecutable = testBundle.executableURL,
              digest(try Data(contentsOf: runnerExecutable)) == proof.runnerExecutableSHA256,
              digest(try Data(contentsOf: testExecutable)) == proof.signedTestBinarySHA256 else {
            XCTFail("The executing installed Runner and selected XCTest bytes must match the externally verified r12 artifact")
            throw Prerequisite.invalid("finite cancel executing signed Runner identity")
        }
        let app = XCUIApplication(bundleIdentifier: proof.bundleID)
        addTeardownBlock {
            if app.state != .notRunning { app.terminate() }
            XCTAssertTrue(app.wait(for: .notRunning, timeout: 10),
                          "Stop the exact r12 App for independent stopped-copy postproof after every outcome")
        }
        let startupState = app.state
        if startupState != .notRunning { app.terminate() }
        guard app.wait(for: .notRunning, timeout: 10) else {
            XCTFail("Stop only XCTest's exact startup App before the explicit r12 cold launch")
            throw Prerequisite.invalid("finite cancel cold launch prerequisite")
        }
        facts(["runID": proof.runID, "preproofSHA256": proofSHA, "artifactBindingSHA256": artifactSHA,
               "sourceFreezeSHA256": proof.sourceFreezeSHA256, "snapshotSHA256": proof.snapshotSHA256,
               "prelaunchHostCommandCount": String(proof.prelaunchHostCommandCount),
               "baseline667SHA256": proof.baseline667SHA256, "firstIndex": String(first),
               "chapterCount": String(count), "cancelIndex": String(proof.cancelIndex),
               "startupAppState": String(describing: startupState),
               "boundary": "Fresh external capture proves missing chapters and all retained original rows; no per-chapter UI preflight. Exact postproof and original ACK attribution remain required."],
              name: "physical-finite-cancel-r12-prelaunch-preproof")
        app.launch(); open(book, app: app)
        let originalChapter = try currentChapter(book, app: app)
        XCTAssertEqual(originalChapter, proof.currentChapter)
        hideControls(app)
        let originalProgress = app.staticTexts["reading-progress"].label
        let originalAnchor = try anchor(app)
        downloads(app)
        let batch = first..<(first + count)
        let cancelIndex = proof.cancelIndex
        dispatch(batch, app: app)

        func waitForOriginalBatchOwner() throws {
            // Read the original model.actions binding without scrolling or
            // invoking another operation; bound this r12 opportunity to 120s.
            let barrier = app.buttons["整本下载"]
            let released = { barrier.exists && barrier.isEnabled }
            if released() { return }
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in released() }, object: nil)
            guard XCTWaiter.wait(for: [expectation], timeout: 120) == .completed else {
                XCTFail("The original r12 finite batch owner did not settle within 120 seconds")
                throw Prerequisite.invalid("finite cancel original batch owner")
            }
        }
        // This dedicated branch never invokes the old natural-completion
        // helper, whose whole-batch row scan is irrelevant to this attempt.
        func skipIfCompletedBeforeCancel(_ observed: Observation) throws {
            guard observed.state == "已完成", observed.attempts > 0 else { return }
            facts(["chapterIndex": String(cancelIndex), "observedState": observed.state,
                   "attempts": String(observed.attempts), "issued": "false", "confirmed": "false",
                   "range": "26..<38", "externalPostproofRequired": "Confirm the entire genuine batch completed and every new original owner settled; no cancel ACK is expected"],
                  name: "actual-finite-cancel-r12-natural-completion")
            try waitForOriginalBatchOwner()
            keep(app, name: "actual-finite-cancel-r12-not-issued")
            throw XCTSkip("The genuine r12 endpoint completed before cancel was issued; cancellation remains unvalidated.")
        }
        revealFiniteControlAfterDispatch("cancel", index: cancelIndex, book: book, app: app)
        let states = app.staticTexts.matching(NSPredicate(format: "identifier == %@",
            "online-download-state:" + book.identity + ":" + String(cancelIndex)))
        let buttons = app.buttons.matching(NSPredicate(format: "identifier == %@",
            "online-download-cancel:" + book.identity + ":" + String(cancelIndex)))
        let rowState = states.firstMatch, cancel = buttons.firstMatch
        let live = ["排队中", "下载中"]
        let ready = {
            rowState.exists && (["已完成", "失败", "已暂停", "已取消"].contains(rowState.label)
                || live.contains(rowState.label) && cancel.exists && cancel.isEnabled)
        }
        if !ready() {
            wait("The original r12 endpoint must expose its actual live or terminal state", timeout: 30, ready)
        }
        if rowState.exists, live.contains(rowState.label), cancel.exists, cancel.isEnabled, !cancel.isHittable {
            revealFiniteControlAfterDispatch("cancel", index: cancelIndex, book: book, app: app)
        }
        let beforeCancel = try readObservation(cancelIndex, book: book, app: app)
        try skipIfCompletedBeforeCancel(beforeCancel)
        guard live.contains(beforeCancel.state), states.count == 1, buttons.count == 1,
              rowState.isHittable, cancel.exists, cancel.isEnabled, cancel.isHittable,
              live.contains(rowState.label) else {
            let latest = try readObservation(cancelIndex, book: book, app: app)
            try skipIfCompletedBeforeCancel(latest)
            facts(["chapterIndex": String(cancelIndex), "observedState": latest.state,
                   "attempts": String(latest.attempts), "issued": "false", "confirmed": "false"],
                  name: "actual-finite-cancel-r12-prerequisite-failed")
            XCTFail("The exact r12 endpoint did not expose a unique live enabled hittable cancel control")
            throw Prerequisite.invalid("finite cancel live opportunity")
        }
        cancel.tap()
        let continueCancelled = control("resume", index: cancelIndex, book: book, app: app)
        wait("The exact r12 task must reach cancelled and release its original control owner", timeout: 90) {
            rowState.exists && rowState.label == "已取消" && continueCancelled.exists && continueCancelled.isEnabled
        }
        let cancelled = try readObservation(cancelIndex, book: book, app: app)
        facts(["chapterIndex": String(cancelIndex), "observedLiveState": beforeCancel.state,
               "observedLiveAttempts": String(beforeCancel.attempts), "cancelledAttempts": String(cancelled.attempts),
               "issued": "true", "controlOwnerReleasedInUI": "true",
               "boundary": "UI observations require independent matching original cache.download.cancel ACK; they do not prove transport cancellation"],
              name: "actual-finite-cancel-r12-original-task")
        try waitForOriginalBatchOwner()
        XCTAssertEqual(try observe(cancelIndex, book: book, app: app), cancelled,
                       "The original batch's later completion must retain its cancelled endpoint")
        keep(app, name: "actual-finite-cancel-r12-original-owners-settled")
        app.buttons["online-download-close"].tap()
        XCTAssertEqual(try currentChapter(book, app: app), originalChapter)
        hideControls(app)
        try visible(originalAnchor, app: app, name: "actual-finite-cancel-r12-preserved-body")
        XCTAssertEqual(app.staticTexts["reading-progress"].label, originalProgress)
        leave(app)
        app.terminate()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10), "Cold retention must start a new App process")
        app.launch(); open(book, app: app)
        XCTAssertEqual(try currentChapter(book, app: app), originalChapter)
        hideControls(app)
        try visible(originalAnchor, app: app, name: "actual-finite-cancel-r12-cold-body")
        XCTAssertEqual(app.staticTexts["reading-progress"].label, originalProgress)
        downloads(app)
        let cold = try observe(cancelIndex, book: book, app: app)
        XCTAssertEqual(cold, cancelled, "Cold startup must retain this exact cancelled task and its Core attempt counter")
        facts(["runID": proof.runID, "chapterIndex": String(cancelIndex), "state": cold.state,
               "attempts": String(cold.attempts), "originalChapter": String(originalChapter),
               "externalPostproofRequired": "All 667 original raw Host commands, sole historical unknown pending, original progress/bodies/tasks and unrelated books; exact [26,38) prefetch, chapter37 cancel ACK, original materialization/settle lineage and released leases. No per-row UI claims for the other chapters.",
               "openBoundaries": "Transport cancellation, whole V4-05, production Keychain and user acceptance"],
              name: "actual-finite-cancel-r12-cold-retention-boundary")
        keep(app, name: "actual-finite-cancel-r12-cold-target")
        app.buttons["online-download-close"].tap(); leave(app)
    }

    func testActualCurrentCanonicalWholeBookControlsAndColdCompletion() throws {
        let book = Book(source: try required("READER_ONLINE_SOURCE_ID"), id: try required("READER_ONLINE_BOOK_ID"),
                        title: try required("READER_ONLINE_BOOK_TITLE"))
        let canonicalCount = try unsigned("READER_ONLINE_WHOLE_CHAPTER_COUNT")
        let pauseIndex = try unsigned("READER_ONLINE_WHOLE_PAUSE_INDEX")
        let cancelIndex = try unsigned("READER_ONLINE_WHOLE_CANCEL_INDEX")
        let snapshot = try required("READER_ONLINE_WHOLE_INPUT_SNAPSHOT_SHA256")
        let pieces = try required("READER_ONLINE_WHOLE_READABLE_INDEXES").split(separator: ",", omittingEmptySubsequences: false)
        let indexes = pieces.compactMap { UInt32($0.trimmingCharacters(in: .whitespaces)) }
        let readable = Set(indexes), oldCompleted = try existingCompletedIndexes()
        // This is the real currently admitted Baidu catalog extent, not the
        // historical 1,279-chapter other source or a larger finite delay batch.
        guard book.source == "https://dushu.baidu.com/", canonicalCount == 50,
              indexes.count == pieces.count, readable == Set(UInt32(0)..<canonicalCount),
              indexes.count == readable.count, readable.contains(pauseIndex), readable.contains(cancelIndex),
              pauseIndex != cancelIndex, !oldCompleted.isEmpty, oldCompleted.isSubset(of: readable),
              !oldCompleted.contains(pauseIndex), !oldCompleted.contains(cancelIndex),
              snapshot.count == 64, snapshot.allSatisfy({ $0.isHexDigit }) else {
            XCTFail("Use Root's fresh exact current Baidu 50-readable-chapter snapshot and two distinct genuinely missing control targets; preserve every original completed task")
            throw Prerequisite.invalid("actual whole-book selection")
        }
        let app = XCUIApplication(); app.launch(); openEntry(book, app: app)
        let originalChapter = try currentChapter(book, app: app)
        for index in [pauseIndex, cancelIndex] {
            XCTAssertGreaterThan(abs(Int64(index) - Int64(originalChapter)), 2,
                                 "Control targets must be outside the actual current +/-2 reading cache window")
        }
        hideControls(app)
        let originalProgress = app.staticTexts["reading-progress"].label
        let originalAnchor = try anchor(app)
        downloads(app)
        for index in oldCompleted.sorted() {
            XCTAssertEqual(try observe(index, book: book, app: app).state, "已完成")
        }
        for index in [pauseIndex, cancelIndex] {
            let original = try observe(index, book: book, app: app)
            XCTAssertEqual(original.state, "未下载", "Never clear/reclassify cached or existing work to create control timing")
            XCTAssertEqual(original.attempts, 0)
        }
        let whole = app.buttons["整本下载"]
        revealTop(whole, app: app)
        XCTAssertEqual(app.textFields["末章"].value as? String, String(canonicalCount),
                       "The actual initial catalog extent must equal the exact read-only snapshot")
        XCTAssertTrue(whole.exists && whole.isEnabled && whole.isHittable,
                      "An unresolved original parent is a failed prerequisite, not permission to create another intent")
        facts(["sourceID": book.source, "bookID": book.id, "currentCanonicalCount": String(canonicalCount),
               "readableIndexes": readable.sorted().map(String.init).joined(separator: ","),
               "pauseIndex": String(pauseIndex), "cancelIndex": String(cancelIndex),
               "originalCompletedIndexes": oldCompleted.sorted().map(String.init).joined(separator: ","),
               "inputSnapshotSHA256": snapshot,
               "scope": "Current complete Baidu catalog only; original other-source catalog is protected separately by Root"],
              name: "actual-whole-book-original-selection")
        // Exactly one real whole-book intent. Do not edit range fields, press
        // Refresh/Update Catalog, clear caches or repeat to obtain a slow run.
        whole.tap()
        let paused = try attemptWholeControl("pause", terminal: "已暂停", index: pauseIndex, book: book, app: app)
        let cancelled = try attemptWholeControl("cancel", terminal: "已取消", index: cancelIndex, book: book, app: app)
        // Finish consuming the ORIGINAL whole-book parent and its leases
        // before any resume creates its existing original-ID :acquire child.
        waitForBatchOwner(app)
        var settled: [UInt32: Observation] = [:]
        for index in readable.sorted() {
            let expected = index == pauseIndex && paused != nil ? "已暂停"
                : index == cancelIndex && cancelled != nil ? "已取消" : "已完成"
            waitState(expected, index: index, book: book, app: app)
            let value = try observe(index, book: book, app: app)
            if expected == "已完成" { XCTAssertGreaterThan(value.attempts, 0) }
            settled[index] = value
        }
        if let paused { XCTAssertEqual(settled[pauseIndex], paused) }
        if let cancelled { XCTAssertEqual(settled[cancelIndex], cancelled) }
        facts(Dictionary(uniqueKeysWithValues: settled.keys.sorted().map { index in
            (String(index), settled[index].map { $0.state + ":" + String($0.attempts) } ?? "missing")
        }), name: "actual-whole-original-parent-terminal-task-projection")
        keep(app, name: "actual-whole-original-parent-consumed")
        app.buttons["online-download-close"].tap()
        XCTAssertEqual(try currentChapter(book, app: app), originalChapter)
        hideControls(app)
        try visible(originalAnchor, app: app, name: "actual-whole-parent-preserved-original-body")
        XCTAssertEqual(app.staticTexts["reading-progress"].label, originalProgress)
        leave(app); app.terminate(); app.launch(); openEntry(book, app: app)
        XCTAssertEqual(try currentChapter(book, app: app), originalChapter)
        hideControls(app)
        try visible(originalAnchor, app: app, name: "actual-whole-parent-cold-original-body")
        XCTAssertEqual(app.staticTexts["reading-progress"].label, originalProgress)
        downloads(app)
        for index in readable.sorted() {
            XCTAssertEqual(try observe(index, book: book, app: app), settled[index],
                           "Cold startup must preserve each actual original task outcome and attempt counter")
        }
        keep(app, name: "actual-whole-parent-cold-task-retention")
        for (index, stopped) in [(pauseIndex, paused), (cancelIndex, cancelled)] {
            guard let stopped else { continue }
            revealChapter(index, book: book, app: app)
            let resume = control("resume", index: index, book: book, app: app)
            wait("The preceding original resume/control owner must settle before another Continue", timeout: 300) {
                resume.exists && resume.isEnabled && resume.isHittable
            }
            XCTAssertTrue(resume.exists && resume.isEnabled && resume.isHittable)
            resume.tap()
            waitState("已完成", index: index, book: book, app: app)
            let resumed = try observe(index, book: book, app: app)
            XCTAssertEqual(resumed.attempts, stopped.attempts + 1,
                           "The real existing task must acquire its next attempt through normal Continue")
            // This existing button consumes the separate canClear binding of
            // BOTH task action owners. Observe it, never tap or clear anything.
            // Fresh completed state alone cannot release the resume parent.
            let row = exact("online-download-attempt:" + book.identity + ":" + String(index) + ":" + String(resumed.attempts), app: app)
            let clear = row.buttons["清除此章下载"]
            wait("The original Continue acquisition must release its real action owner after completion", timeout: 300) {
                clear.exists && clear.isEnabled
            }
        }
        var completed: [UInt32: Observation] = [:]
        for index in readable.sorted() {
            let value = try observe(index, book: book, app: app)
            XCTAssertEqual(value.state, "已完成"); XCTAssertGreaterThan(value.attempts, 0)
            completed[index] = value
        }
        // These are mutually exclusive Core state buckets. A chapter with a
        // completed explicit task belongs to completedCount, while cachedCount
        // describes a reading-cache-only chapter. Root separately verifies
        // all 50 physical cached bodies and the original lease/report ACKs.
        let summary = "已完成 \(readable.count) · 缓存 0 · 失败 0 · 暂停 0"
        revealTop(whole, app: app)
        wait("All CURRENT readable canonical chapters must occupy the actual completed-task bucket", timeout: 30) {
            app.staticTexts[summary].exists
        }
        keep(app, name: "actual-current-whole-book-completed-and-cached")
        app.buttons["online-download-close"].tap(); leave(app)
        app.terminate(); app.launch(); open(book, app: app)
        XCTAssertEqual(try currentChapter(book, app: app), originalChapter)
        hideControls(app)
        try visible(originalAnchor, app: app, name: "actual-current-whole-completed-cold-original-body")
        XCTAssertEqual(app.staticTexts["reading-progress"].label, originalProgress)
        downloads(app)
        for index in readable.sorted() { XCTAssertEqual(try observe(index, book: book, app: app), completed[index]) }
        revealTop(whole, app: app); XCTAssertTrue(app.staticTexts[summary].exists)
        facts(["currentReadableCount": String(readable.count), "allCurrentTaskStatesCompleted": "true",
               "physicalCacheProof": "Root must separately verify all physical bodies and original lease/report ACKs; the UI buckets do not count a chapter twice",
               "coldTaskAndAttemptRetention": "true", "pauseActuallyConfirmed": String(paused != nil),
               "cancelActuallyConfirmed": String(cancelled != nil),
               "receiptEvidence": "Original operation IDs/outcomes come only from Root's retained read-only ledger, not fresh task rows",
               "protectedCompletedBoundary": "Whole-book readmission may update current task generation/timestamps; prior bodies/resources and other-source full-row SHAs are protected by Root"],
              name: "actual-current-whole-completion-separate-from-control-prerequisite")
        keep(app, name: "actual-current-whole-completed-cold-retention")
        app.buttons["online-download-close"].tap(); leave(app)
        // Keep genuine whole completion evidence even if nature left no live
        // control opportunity. An unissued pause/cancel is still a FAIL here.
        XCTAssertTrue(paused != nil, "Pause was not confirmed against a live original whole-book task; completion alone cannot pass the control prerequisite")
        XCTAssertTrue(cancelled != nil, "Cancel was not confirmed against a different live original whole-book task; never slow, clear or repeat the batch to manufacture this prerequisite")
    }

    /// Consumes only the already completed original 0..<50 request. Root must
    /// verify a fresh same-library preproof before this method can launch App.
    /// Normal reading may add acknowledged reading-time/history receipts.
    /// Neither this method nor a zero cache miss proves OS network unavailability.
    func testExistingOriginalWholeCompletionSummaryAndSecondColdRetentionWithoutRedispatch() throws {
        struct TaskProof: Decodable {
            let chapterIndex: UInt32
            let state: String
            let attempts: UInt32
        }
        struct PositionProof: Decodable {
            let chapterIndex: UInt32
            let chapterOffset: UInt64
            let chapterProgress: Double
            let locationRevision: String
        }
        struct RootChecks: Decodable {
            let readOnlySnapshot: Bool
            let capturedAfterInstallBeforeLaunch: Bool
            let sameOriginalLibrary: Bool
            let exactOriginalWholeAnd50ReportACKsSettled: Bool
            let all50OriginalTasksUnchanged: Bool
            let all50CachedBodiesAndResourcesMatchOriginal: Bool
            let originalCanonicalCatalogUnchanged: Bool
            let originalPositionUnchanged: Bool
            let rawFilesAndOtherSourcesPreserved: Bool
            let noPendingOperationsOrLeases: Bool
        }
        struct Preproof: Decodable {
            let schemaVersion: Int
            let policy: String
            let capturedAtUTC: String
            let targetUDID: String
            let bundleID: String
            let originalAuditSHA256: String
            let originalAfterSnapshotSHA256: String
            let originalWholeHostID: String
            let originalWholeCoreID: String
            let libraryIdentitySHA256: String
            let sourceId: String
            let bookId: String
            let title: String
            let expectedChapterCount: UInt32
            let canonicalRowsSHA256: String
            let originalTaskRowsSHA256: String
            let currentTaskRowsSHA256: String
            let taskProjectionSHA256: String
            let originalMaterializationReportCount: Int
            let physicalCachedBodyCount: Int
            let position: PositionProof
            let tasks: [TaskProof]
            let checks: RootChecks
        }
        let raw = try required("READER_WHOLE_COMPLETION_PREPROOF_JSON")
        let rawSHA = try required("READER_WHOLE_COMPLETION_PREPROOF_SHA256")
        let bytes = Data(raw.utf8)
        guard bytes.count <= 32 * 1024,
              rawSHA.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil,
              SHA256.hash(data: bytes).map({ String(format: "%02x", $0) }).joined() == rawSHA else {
            XCTFail("The exact Root-verified preproof bytes and digest are required before launching App")
            throw Prerequisite.invalid("original whole-completion preproof binding")
        }
        let proof = try JSONDecoder().decode(Preproof.self, from: bytes)
        let book = Book(source: try required("READER_ONLINE_SOURCE_ID"), id: try required("READER_ONLINE_BOOK_ID"),
                        title: try required("READER_ONLINE_BOOK_TITLE"))
        let originalBookID = "https://boxnovel.baidu.com/boxnovel/wiseapi/chapterList?bookid=4305547728&pageNum=1&order=asc&site="
        let expectedLocation = "reader-location-v1:" + originalBookID + ":3:0"
        let checks = proof.checks
        guard proof.schemaVersion == 1, proof.policy == "existing-original-whole-completion-readonly-v1",
              !proof.capturedAtUTC.isEmpty,
              proof.targetUDID == "EEA74BB1-5DFA-479A-ACAA-460503AD0F6B", proof.bundleID == "io.reader.minliny",
              proof.originalAuditSHA256 == "a0e6f3439eb461ae72abad29badcc694cd8a6c78708a1cf2476caff7681c42d0",
              proof.originalAfterSnapshotSHA256 == "bb69fa45431ef3c764982ca26b5d0830390a04350dad8fd952398599ff15f9b2",
              proof.originalWholeHostID == "5991536b-f56a-438a-a217-379026cf43ca",
              proof.originalWholeCoreID == "47d385db-48a3-f4a0-db34-8c118e47cd2d/3",
              proof.libraryIdentitySHA256 == "5d64bdadcf224edbb8287c1867e2b1d0efd565232dc17286d29dca47d9f8cba2",
              proof.sourceId == "https://dushu.baidu.com/", proof.bookId == originalBookID, proof.title == "剑来",
              book.source == proof.sourceId, book.id == proof.bookId, book.title == proof.title,
              proof.expectedChapterCount == 50, proof.originalMaterializationReportCount == 50, proof.physicalCachedBodyCount == 50,
              proof.canonicalRowsSHA256 == "56eebfc67199ba0fa856091b63e5517e291d2a0dbc6635414947a2e5aec5b7dc",
              proof.originalTaskRowsSHA256 == "bc18833bcba77080d201d7038be86f98c6326c4f41b3c28e7ee2ef69329487e1",
              proof.currentTaskRowsSHA256 == proof.originalTaskRowsSHA256,
              proof.taskProjectionSHA256 == "9aff8d8ae9c5e5e9013561e792f9b135827cd4552894e786da5346ef130e2834",
              proof.position.chapterIndex == 3, proof.position.chapterOffset == 0, proof.position.chapterProgress == 0,
              proof.position.locationRevision == expectedLocation,
              proof.tasks.map(\.chapterIndex) == Array(UInt32(0)..<UInt32(50)),
              proof.tasks.allSatisfy({ $0.state == "completed" && $0.attempts > 0 }),
              checks.readOnlySnapshot, checks.capturedAfterInstallBeforeLaunch, checks.sameOriginalLibrary,
              checks.exactOriginalWholeAnd50ReportACKsSettled, checks.all50OriginalTasksUnchanged,
              checks.all50CachedBodiesAndResourcesMatchOriginal, checks.originalCanonicalCatalogUnchanged,
              checks.originalPositionUnchanged, checks.rawFilesAndOtherSourcesPreserved, checks.noPendingOperationsOrLeases else {
            XCTFail("Require the exact original whole request, all 50 settled tasks and original chapter-3 scalar-0 location; a current read never substitutes for an ACK")
            throw Prerequisite.invalid("original whole-completion proof identity")
        }
        let projection: [[String: Any]] = proof.tasks.map {
            ["chapterIndex": $0.chapterIndex, "state": $0.state, "attempts": $0.attempts]
        }
        let projectionBytes = try JSONSerialization.data(withJSONObject: projection, options: [.sortedKeys])
        guard SHA256.hash(data: projectionBytes).map({ String(format: "%02x", $0) }).joined() == proof.taskProjectionSHA256 else {
            XCTFail("Every original task index/state/attempt must match the byte-bound original mapping")
            throw Prerequisite.invalid("original task projection")
        }
        facts(["preproofSHA256": rawSHA, "capturedAtUTC": proof.capturedAtUTC,
               "originalWholeHostID": proof.originalWholeHostID, "originalWholeCoreID": proof.originalWholeCoreID,
               "scope": "Existing original completion only; no original download intent is replayed",
               "scalarBoundary": "Root's actual preproof establishes chapter 3/scalar 0; the footer is a percentage, not a scalar measurement",
               "networkBoundary": "OS network availability is not changed or accepted by this method"], name: "existing-whole-completion-original-proof-binding")

        let app = XCUIApplication(); app.launch(); open(book, app: app)
        XCTAssertEqual(try currentChapter(book, app: app), proof.position.chapterIndex)
        hideControls(app)
        let warmProgress = app.staticTexts["reading-progress"]
        XCTAssertTrue(warmProgress.waitForExistence(timeout: 5))
        let originalProgress = warmProgress.label
        XCTAssertEqual(originalProgress, "0%")
        // This anchor is captured from the real body just opened by this
        // method. It is never synthesized from an old snapshot or cache text.
        let originalAnchor = try anchor(app)
        let summary = "已完成 50 · 缓存 0 · 失败 0 · 暂停 0"
        for cold in [false, true] {
            if cold {
                app.terminate(); app.launch(); open(book, app: app)
                XCTAssertEqual(try currentChapter(book, app: app), proof.position.chapterIndex)
                hideControls(app)
                try visible(originalAnchor, app: app, name: "existing-whole-second-cold-original-visible-body")
                let coldProgress = app.staticTexts["reading-progress"]
                XCTAssertTrue(coldProgress.waitForExistence(timeout: 5))
                XCTAssertEqual(coldProgress.label, originalProgress)
            }
            downloads(app)
            let summaryLabel = app.staticTexts[summary]
            revealTop(summaryLabel, app: app)
            wait("The original 50 completed tasks must remain in their mutually exclusive completed bucket", timeout: 30) { summaryLabel.exists }
            XCTAssertEqual(app.textFields["末章"].value as? String, String(proof.expectedChapterCount),
                           "Read the original canonical extent without editing a range or refreshing its catalog")
            for expected in proof.tasks {
                let actual = try observe(expected.chapterIndex, book: book, app: app)
                XCTAssertEqual(actual.state, "已完成")
                XCTAssertEqual(actual.attempts, expected.attempts, "Retain this exact original task's Core counter, not a new request")
            }
            revealTop(summaryLabel, app: app); XCTAssertTrue(summaryLabel.exists)
            keep(app, name: cold ? "existing-whole-second-cold-original-task-retention" : "existing-whole-original-completion-summary")
            app.buttons["online-download-close"].tap()
            XCTAssertEqual(try currentChapter(book, app: app), proof.position.chapterIndex)
            hideControls(app)
            try visible(originalAnchor, app: app, name: cold ? "existing-whole-second-cold-returned-original-body" : "existing-whole-summary-returned-original-body")
            let returnedProgress = app.staticTexts["reading-progress"]
            XCTAssertTrue(returnedProgress.waitForExistence(timeout: 5))
            XCTAssertEqual(returnedProgress.label, originalProgress)
            leave(app) // Existing normal reader exit and save barrier.
        }
        facts(["originalTasksAndAttemptsRetained": "50", "summary": summary,
               "newDownloadOrControlIntentRequested": "false", "originalOCRAnchorSource": "actual visible body opened in this method",
               "allowedNewRecords": "Normal acknowledged reading-time/progress/history receipts; never claim whole-DB byte equality",
               "openBoundaries": "OS offline, original whole version-origin, pause/continue/cancel remain OPEN"],
              name: "existing-whole-completion-tail-boundary")
    }

}
