import Combine
import Foundation
import UIKit
import XCTest
@testable import Reader

@MainActor
final class ReaderApplicationModelTests: XCTestCase {
    let book = ApplicationModelServiceFake.sampleBook

    /// Draft ownership at the production ACK consumer only. This makes no
    /// Core-write or native sheet lifecycle acceptance claim.
    func testGroupDraftOriginalSaveACKClearsOnlyItsSubmissionAcrossEditsAndPresentationReopen() {
        for boundary in 0..<7 {
            let shelf = ReaderShelfPresentation()
            let draft = shelf.groupDraft
            let presentation = UUID()
            draft.activate(presentation)
            let original = ReaderBookGroup(groupId: 1, groupName: "First group")
            let other = ReaderBookGroup(groupId: 2, groupName: "Other group")
            draft.editing = original
            draft.name = original.groupName
            let submitted = draft.submission()
            var nextSubmission: ReaderGroupDraftOwner.Submission?
            switch boundary {
            case 1:
                draft.name = "  " + original.groupName + "  "
                XCTAssertEqual(draft.name.trimmingCharacters(in: .whitespacesAndNewlines), submitted.title)
            case 2:
                draft.name = "New input"
                draft.name = original.groupName
            case 3:
                draft.editing = other
            case 4:
                draft.editing = other
                draft.editing = original
            case 5, 6:
                draft.retire(presentation)
                let reopened = shelf.groupDraft
                XCTAssertTrue(reopened === draft, "Closing and reopening must retain the shelf's one draft owner")
                reopened.activate(UUID())
                if boundary == 6 { reopened.name = "Input after reopening" }
                nextSubmission = reopened.submission()
                draft.retire(presentation) // A late old dismissal cannot retire the new presentation.
            default: break
            }
            let currentSubmission = nextSubmission ?? draft.submission()
            let retainedName = draft.name, retainedEditing = draft.editing
            let consumed = draft.consumeSaved(submitted)
            XCTAssertEqual(consumed, boundary == 0, "boundary \(boundary)")
            if boundary == 0 {
                XCTAssertEqual(draft.name, "")
                XCTAssertNil(draft.editing)
            } else {
                XCTAssertEqual(draft.name, retainedName, "boundary \(boundary)")
                XCTAssertEqual(draft.editing, retainedEditing, "boundary \(boundary)")
                // A later explicit save can own this still-present input.
                XCTAssertTrue(draft.consumeSaved(currentSubmission), "boundary \(boundary)")
            }
            draft.name = "A later draft"
            XCTAssertFalse(draft.consumeSaved(submitted), "An old completion cannot clear a later draft")
            XCTAssertEqual(draft.name, "A later draft")
        }
    }

    func testOnlineReadingFailureMessagesKeepCacheAndNetworkOutcomesDistinct() {
        XCTAssertEqual(
            ReaderApplicationModel.readingFailureMessage(
                ReaderLibraryError.core(code: "INVALID_PARAMS", message: "cache", retryable: false, reason: "CACHE_MISSING"),
                opening: true),
            "本章尚未缓存，请联网后重试")
        XCTAssertEqual(
            ReaderApplicationModel.readingFailureMessage(
                ReaderLibraryError.core(code: "INTERNAL", message: "network", retryable: true, reason: "NETWORK_ENVIRONMENT"),
                opening: false),
            "网络未完成，已保留当前正文")
        XCTAssertEqual(
            ReaderApplicationModel.readingFailureMessage(
                ReaderLibraryError.core(code: "INTERNAL", message: "retry", retryable: true, reason: nil),
                opening: true),
            "网络请求未完成，请联网后重试")
    }

    /// Exercises the production dispatch boundary with protocol DTO replies.
    /// This does not establish real file, source, transport, or device behavior.
    func testAutomaticChapterDispatchRejectsRetiredAndReboundIntentsAndRequestsValidTurnOnce() async throws {
        enum Boundary: CaseIterable, Equatable { case paused, stopped, resumed, restored, closed, replaced, backgrounded, selected, valid }
        var scenarios: [(boundary: Boundary, model: ReaderApplicationModel, service: ApplicationModelServiceFake,
                         owner: ReaderAutoPageOwner, original: ReaderActiveSession)] = []
        var observations: [AnyCancellable] = []
        var ready: [XCTestExpectation] = []
        defer {
            observations.forEach { $0.cancel() }
            scenarios.forEach { $0.owner.stop(); $0.service.releasePendingRequests() }
        }
        // Let the real owners reach their minimum deadline together; do not
        // introduce a second timer/state machine or sleep once per boundary.
        for boundary in Boundary.allCases {
            let service = ApplicationModelServiceFake()
            let model = try await openedModel(service)
            let owner = ReaderAutoPageOwner()
            let pending = expectation(description: "Native turn ready for \(boundary)")
            observations.append(owner.$turnID.compactMap { $0 }.first().sink { _ in pending.fulfill() })
            ready.append(pending)
            scenarios.append((boundary, model, service, owner, try XCTUnwrap(model.reader)))
            owner.start(seconds: 2)
        }
        await fulfillment(of: ready, timeout: 4)

        for scenario in scenarios {
            let (boundary, model, service, owner, original) = scenario
            let turn = try XCTUnwrap(owner.turnID)
            let next: UInt32 = 1
            owner.waitingForChapter(next, turn: turn)
            XCTAssertTrue(owner.isWaitingForChapter(next, turn: turn))
            // This is the same frozen tuple captured before the View's Task.
            // Mutate the live owner/model before that async entry first runs.
            switch boundary {
            case .paused: owner.pause()
            case .stopped: owner.stop()
            case .resumed: owner.pause(); owner.start(seconds: 2)
            case .restored: model.seek(toScalar: 17)
            case .closed: await model.closeReader()
            case .replaced:
                await model.closeReader()
                let reopened = expectation(description: "A new reader owns the model")
                let observation = model.$reader.compactMap { $0 }.first().sink { _ in reopened.fulfill() }
                // Reopening the same book must still revoke the old session.
                model.open(book)
                await fulfillment(of: [reopened], timeout: 2)
                observation.cancel()
                XCTAssertNotEqual(model.reader?.id, original.id)
            case .backgrounded: model.setForeground(false)
            case .selected:
                model.updateSelection(start: 1, end: 3, text: "文文", sessionID: original.id,
                                      restorationID: original.restorationID)
            case .valid: break
            }
            let readsBeforeDispatch = service.contentReadCount
            let liveSession = model.reader
            let phaseBeforeDispatch = owner.phase
            var flushing: XCTestExpectation?
            if boundary == .valid {
                service.holdFlushes = true
                let pendingFlush = expectation(description: "Valid turn reached its original flush")
                flushing = pendingFlush
                service.onFlush = { _ in pendingFlush.fulfill() }
            }
            let dispatch = Task {
                await model.changeChapterAutomatically(to: next, fromChapter: original.content.chapterIndex,
                    sessionID: original.id, restorationID: original.restorationID, turnID: turn, owner: owner)
            }
            if let flushing {
                await fulfillment(of: [flushing], timeout: 2)
                guard service.flushCount == 1, model.chapterLoading else {
                    service.holdFlushes = false
                    service.releasePendingRequests()
                    await dispatch.value
                    XCTFail("The valid intent did not reach its one suspended flush")
                    continue
                }
                XCTAssertTrue(model.chapterLoading)
                // A duplicate callback while the first request is suspended
                // cannot issue a second request or retire the pending turn.
                await model.changeChapterAutomatically(to: next, fromChapter: original.content.chapterIndex,
                    sessionID: original.id, restorationID: original.restorationID, turnID: turn, owner: owner)
                XCTAssertTrue(owner.isWaitingForChapter(next, turn: turn))
                service.completeFlush(0)
            }
            await dispatch.value
            if boundary == .valid {
                XCTAssertEqual(service.contentReadCount, readsBeforeDispatch + 1)
                XCTAssertEqual(model.reader?.content.chapterIndex, next)
                XCTAssertNotEqual(model.reader?.restorationID, original.restorationID)
                XCTAssertTrue(owner.isWaitingForChapter(next, turn: turn), "Success may replace restorationID without retiring its turn")
                await model.changeChapterAutomatically(to: next, fromChapter: original.content.chapterIndex,
                    sessionID: original.id, restorationID: original.restorationID, turnID: turn, owner: owner)
                XCTAssertEqual(service.contentReadCount, readsBeforeDispatch + 1, "The completed intent cannot request again")
                owner.layoutReady(chapterIndex: next)
                XCTAssertEqual(owner.phase, .running)
                XCTAssertFalse(owner.isWaitingForChapter(next, turn: turn))
            } else {
                XCTAssertEqual(service.contentReadCount, readsBeforeDispatch, "Rejected boundary: \(boundary)")
                XCTAssertEqual(model.reader?.id, liveSession?.id)
                XCTAssertEqual(model.reader?.content, liveSession?.content)
                XCTAssertEqual(model.reader?.scalarOffset, liveSession?.scalarOffset)
                XCTAssertEqual(model.reader?.restorationID, liveSession?.restorationID)
                XCTAssertEqual(owner.phase, phaseBeforeDispatch, "A retired intent cannot pause the successor owner")
            }
        }
    }

    func testScopedOnlineJumpClassifiesCoreFailuresAndPreservesBodyAndPosition() async throws {
        // These protocol replies exercise the production model only. They do
        // not establish real source, transport, or OS-offline behavior.
        let onlineBook = ReaderBook(sourceId: "online-model-test", bookId: "model-book", title: "Model jump", chapterCount: 2)
        let failures: [(ReaderLibraryError, String)] = [
            (.core(code: "INVALID_PARAMS", message: "cache unavailable", retryable: false, reason: "CACHE_MISSING"),
             "本章尚未缓存，已保留当前正文"),
            (.core(code: "INTERNAL", message: "request failed", retryable: true, reason: "NETWORK_ENVIRONMENT"),
             "网络未完成，已保留当前正文")
        ]
        for selectedBook in [onlineBook, book] {
            let service = ApplicationModelServiceFake()
            service.openingProgress = ReaderProgressSnapshot(found: true, progressRevision: "original-position", progress:
                ReaderProgress(sourceId: selectedBook.sourceId, bookId: selectedBook.bookId, chapterIndex: 0,
                               chapterOffset: 37, chapterProgress: 0.37, bodyVersion: "body-0", processingVersion: "processing-1"))
            let model = try await openedModel(service, book: selectedBook)
            let original = try XCTUnwrap(model.reader)
            let scope = ReaderContentPositionScope(sourceId: selectedBook.sourceId, bookId: selectedBook.bookId,
                chapterIndex: 1, bodyVersion: "body-1", processingVersion: "processing-1")
            for (failure, onlineMessage) in failures {
                service.contentError = failure
                await model.jump(scope: scope, scalarOffset: 12)
                XCTAssertEqual(model.feedback, selectedBook.sourceId == "local" ? failure.localizedDescription : onlineMessage)
                XCTAssertEqual(model.reader?.id, original.id)
                XCTAssertEqual(model.reader?.book, original.book)
                XCTAssertEqual(model.reader?.content, original.content)
                XCTAssertEqual(model.reader?.scalarOffset, 37)
                XCTAssertEqual(model.reader?.progressRevision, original.progressRevision)
                XCTAssertEqual(model.reader?.restorationID, original.restorationID)
                XCTAssertFalse(model.chapterLoading)
                XCTAssertTrue(service.saves.isEmpty)
                XCTAssertEqual(service.flushCount, 0, "A failed body read must not flush or publish the target position")
            }
            service.contentError = nil
            let staleScope = ReaderContentPositionScope(sourceId: selectedBook.sourceId, bookId: selectedBook.bookId,
                chapterIndex: 1, bodyVersion: "stale-body", processingVersion: "processing-1")
            await model.jump(scope: staleScope, scalarOffset: 12)
            XCTAssertEqual(model.feedback, ReaderLibraryError.invalidPosition.localizedDescription)
            XCTAssertEqual(model.reader?.content, original.content)
            XCTAssertEqual(model.reader?.scalarOffset, 37)
            XCTAssertEqual(model.reader?.restorationID, original.restorationID)
            let readsBeforeInvalidIdentity = service.contentReadCount
            let foreignScope = ReaderContentPositionScope(sourceId: "another-model-source", bookId: selectedBook.bookId,
                chapterIndex: 1, bodyVersion: "body-1", processingVersion: "processing-1")
            await model.jump(scope: foreignScope, scalarOffset: 12)
            XCTAssertEqual(service.contentReadCount, readsBeforeInvalidIdentity)
            XCTAssertEqual(model.feedback, ReaderLibraryError.invalidPosition.localizedDescription)
            XCTAssertEqual(model.reader?.content, original.content)
            XCTAssertEqual(model.reader?.scalarOffset, 37)
            XCTAssertEqual(model.reader?.restorationID, original.restorationID)
            XCTAssertFalse(model.chapterLoading)
            XCTAssertTrue(service.saves.isEmpty)
            XCTAssertEqual(service.flushCount, 0)
        }
    }

    func testReadingWindowPartialFailureReportsOncePerSessionAndPreservesCurrentBodyAndPosition() async throws {
        // Controlled protocol results prove model ownership only, not genuine
        // source acquisition, transport failure, or OS-offline acceptance.
        let service = ApplicationModelServiceFake()
        service.holdCacheWindows = true
        defer { service.releasePendingRequests() }
        let onlineBook = ReaderBook(sourceId: "online-model-test", bookId: "window-model", title: "Model window", chapterCount: 2)
        service.openingProgress = ReaderProgressSnapshot(found: true, progressRevision: "original-window-position", progress:
            ReaderProgress(sourceId: onlineBook.sourceId, bookId: onlineBook.bookId, chapterIndex: 0,
                           chapterOffset: 37, chapterProgress: 0.37, bodyVersion: "body-0", processingVersion: "processing-1"))
        let firstRequest = expectation(description: "The original online window is awaiting its result")
        service.onCacheWindow = { count in if count == 1 { firstRequest.fulfill() } }
        let model = try await openedModel(service, book: onlineBook)
        await fulfillment(of: [firstRequest], timeout: 2)
        let original = try XCTUnwrap(model.reader)
        var messages: [String] = []
        let firstFeedback = expectation(description: "One confirmed adjacent failure is presented")
        let reopenedFeedback = expectation(description: "A later reader session may report its own failure")
        let observation = model.$feedback.compactMap { $0 }.sink { message in
            messages.append(message)
            if messages.count == 1 { firstFeedback.fulfill() }
            if messages.count == 2 { reopenedFeedback.fulfill() }
        }
        defer { observation.cancel() }
        let partial = ReaderReadingCacheWindow(requestedIndexes: [1], cachedIndexes: [], failedIndexes: [1])
        service.completeCacheWindow(0, result: .success(partial))
        await fulfillment(of: [firstFeedback], timeout: 2)
        XCTAssertEqual(messages, ["相邻章节缓存未完成"])
        XCTAssertEqual(model.reader?.id, original.id)
        XCTAssertEqual(model.reader?.book, original.book)
        XCTAssertEqual(model.reader?.content, original.content)
        XCTAssertEqual(model.reader?.scalarOffset, original.scalarOffset)
        XCTAssertEqual(model.reader?.progressRevision, original.progressRevision)
        XCTAssertEqual(model.reader?.restorationID, original.restorationID)
        XCTAssertNil(model.recoveryMessage)
        XCTAssertTrue(service.saves.isEmpty)
        XCTAssertEqual(service.flushCount, 0)

        let nextRequest = expectation(description: "Changing chapter schedules a fresh window in the same session")
        service.onCacheWindow = { count in if count == 2 { nextRequest.fulfill() } }
        await model.changeChapter(to: 1)
        await fulfillment(of: [nextRequest], timeout: 2)
        XCTAssertNil(model.feedback, "Retiring a window clears only its own displayed feedback")
        service.completeCacheWindow(1, result: .success(.init(requestedIndexes: [0], cachedIndexes: [], failedIndexes: [0])))
        await service.waitForCacheWindowReturn(1)
        XCTAssertNil(model.feedback)
        XCTAssertEqual(messages.count, 1, "Repeated adjacent failures must not notify again in this reading session")

        await model.closeReader()
        let reopenedRequest = expectation(description: "A newly opened reader owns a distinct cache window")
        service.onCacheWindow = { count in if count == 3 { reopenedRequest.fulfill() } }
        model.open(onlineBook)
        await fulfillment(of: [reopenedRequest], timeout: 2)
        XCTAssertNotEqual(model.reader?.id, original.id)
        service.completeCacheWindow(2, result: .success(partial))
        await fulfillment(of: [reopenedFeedback], timeout: 2)
        XCTAssertEqual(messages, ["相邻章节缓存未完成", "相邻章节缓存未完成"])
    }

    func testReadingWindowFeedbackDoesNotReplaceOrClearAnotherOperationFeedback() async throws {
        let service = ApplicationModelServiceFake()
        service.holdCacheWindows = true
        defer { service.releasePendingRequests() }
        let onlineBook = ReaderBook(sourceId: "online-model-test", bookId: "window-priority", title: "Model priority", chapterCount: 2)
        let firstRequest = expectation(description: "The online window has started")
        service.onCacheWindow = { count in if count == 1 { firstRequest.fulfill() } }
        let model = try await openedModel(service, book: onlineBook)
        await fulfillment(of: [firstRequest], timeout: 2)
        let partial = ReaderReadingCacheWindow(requestedIndexes: [1], cachedIndexes: [], failedIndexes: [1])
        model.showFeedback("书签已保存")
        service.completeCacheWindow(0, result: .success(partial))
        await service.waitForCacheWindowReturn(0)
        XCTAssertEqual(model.feedback, "书签已保存", "Opportunistic caching cannot replace an operation's feedback")

        model.setForeground(false)
        let secondRequest = expectation(description: "Foreground admission retries the same reader window owner")
        service.onCacheWindow = { count in if count == 2 { secondRequest.fulfill() } }
        model.setForeground(true)
        await fulfillment(of: [secondRequest], timeout: 2)
        let feedback = expectation(description: "Skipping a higher-priority message did not consume the session notification")
        let observation = model.$feedback.first(where: { $0 == "相邻章节缓存未完成" }).sink { _ in feedback.fulfill() }
        defer { observation.cancel() }
        service.completeCacheWindow(1, result: .success(partial))
        await fulfillment(of: [feedback], timeout: 2)
        model.showFeedback("其他操作已完成")
        let nextRequest = expectation(description: "A chapter change retires the cache-owned feedback token")
        service.onCacheWindow = { count in if count == 3 { nextRequest.fulfill() } }
        await model.changeChapter(to: 1)
        await fulfillment(of: [nextRequest], timeout: 2)
        XCTAssertEqual(model.feedback, "其他操作已完成", "Retiring the old cache token cannot clear its replacement")
        service.completeCacheWindow(2, result: .success(.init(requestedIndexes: [0], cachedIndexes: [0], failedIndexes: [])))
        await service.waitForCacheWindowReturn(2)
        XCTAssertEqual(model.feedback, "其他操作已完成")
    }

    func testReadingWindowUnconfirmedErrorsAndRetiredResultsStaySilent() async throws {
        let service = ApplicationModelServiceFake()
        service.holdCacheWindows = true
        defer { service.releasePendingRequests() }
        let onlineBook = ReaderBook(sourceId: "online-model-test", bookId: "window-retired", title: "Model retired window", chapterCount: 2)
        let firstRequest = expectation(description: "The first window is awaiting a result")
        service.onCacheWindow = { count in if count == 1 { firstRequest.fulfill() } }
        let model = try await openedModel(service, book: onlineBook)
        await fulfillment(of: [firstRequest], timeout: 2)
        var messages: [String] = []
        let observation = model.$feedback.compactMap { $0 }.sink { messages.append($0) }
        defer { observation.cancel() }
        let unconfirmedErrors: [Error] = [CancellationError(), ReaderLibraryError.busy,
            ReaderLibraryError.invalidResponse("window status unavailable")]
        for (index, error) in unconfirmedErrors.enumerated() {
            service.completeCacheWindow(index, result: .failure(error))
            await service.waitForCacheWindowReturn(index)
            XCTAssertNil(model.feedback)
            model.setForeground(false)
            let requested = expectation(description: "The next active window is admitted after an unconfirmed result")
            service.onCacheWindow = { count in if count == index + 2 { requested.fulfill() } }
            model.setForeground(true)
            await fulfillment(of: [requested], timeout: 2)
        }
        let partial = ReaderReadingCacheWindow(requestedIndexes: [1], cachedIndexes: [], failedIndexes: [1])
        model.setForeground(false)
        service.completeCacheWindow(3, result: .success(partial))
        await service.waitForCacheWindowReturn(3)
        XCTAssertNil(model.feedback, "An inactive window cannot publish even when it later returns confirmed chapter failures")

        let oldRequest = expectation(description: "An active window is held while the chapter changes")
        service.onCacheWindow = { count in if count == 5 { oldRequest.fulfill() } }
        model.setForeground(true)
        await fulfillment(of: [oldRequest], timeout: 2)
        let currentRequest = expectation(description: "The new chapter owns a later window")
        service.onCacheWindow = { count in if count == 6 { currentRequest.fulfill() } }
        await model.changeChapter(to: 1)
        await fulfillment(of: [currentRequest], timeout: 2)
        let current = try XCTUnwrap(model.reader)
        service.completeCacheWindow(4, result: .success(partial))
        await service.waitForCacheWindowReturn(4)
        XCTAssertNil(model.feedback, "The prior chapter's callback has lost its window and content identity")
        service.completeCacheWindow(5, result: .success(.init(requestedIndexes: [0], cachedIndexes: [0], failedIndexes: [])))
        await service.waitForCacheWindowReturn(5)
        XCTAssertTrue(messages.isEmpty)
        XCTAssertEqual(model.reader?.content, current.content)
        XCTAssertEqual(model.reader?.scalarOffset, current.scalarOffset)
        XCTAssertEqual(model.reader?.restorationID, current.restorationID)
        XCTAssertNil(model.recoveryMessage)
    }

    func openedModel(_ service: ApplicationModelServiceFake,
                             book selectedBook: ReaderBook? = nil,
                             backgroundTasks: (any ReaderBackgroundTaskManaging)? = nil) async throws -> ReaderApplicationModel {
        let model = ReaderApplicationModel(service: service, backgroundTasks: backgroundTasks)
        let opened = expectation(description: "Core content was projected into a reader session")
        let observation = model.$reader.compactMap { $0 }.first().sink { _ in opened.fulfill() }
        defer { observation.cancel() }
        model.open(selectedBook ?? book)
        await fulfillment(of: [opened], timeout: 2)
        _ = try XCTUnwrap(model.reader)
        return model
    }

    func testOlderShelfResponseCannotReplaceNewerRefresh() async {
        let service = ApplicationModelServiceFake()
        service.holdLists = true
        defer { service.releasePendingRequests() }
        let firstRequested = expectation(description: "First refresh dispatched")
        let secondRequested = expectation(description: "Second refresh dispatched")
        service.onList = { count in
            if count == 1 { firstRequested.fulfill() }
            if count == 2 { secondRequested.fulfill() }
        }
        let model = ReaderApplicationModel(service: service)
        let first = Task { await model.reloadLibrary() }
        await fulfillment(of: [firstRequested], timeout: 2)
        let second = Task { await model.reloadLibrary() }
        await fulfillment(of: [secondRequested], timeout: 2)
        let newer = ReaderBook(bookId: "local:new", title: "Newer shelf")
        service.completeList(1, books: [newer])
        await second.value
        service.completeList(0, books: [book])
        await first.value
        XCTAssertEqual(model.books, [newer])
        XCTAssertEqual(model.libraryState, .ready)
    }

    func testDismissedImportWithUnknownWriteOutcomeRemainsUnresolved() async throws {
        let service = ApplicationModelServiceFake()
        service.holdImports = true
        defer { service.releasePendingRequests() }
        let dispatched = expectation(description: "Import dispatched")
        let unresolved = expectation(description: "Unknown mutation outcome stays unresolved")
        service.onImport = { _ in dispatched.fulfill() }
        let model = ReaderApplicationModel(service: service)
        let observation = model.$importOperation.compactMap { $0 }
            .first(where: { $0.phase == .unresolved }).sink { _ in unresolved.fulfill() }
        defer { observation.cancel() }
        model.importFile(URL(fileURLWithPath: "/selection/first.txt"))
        await fulfillment(of: [dispatched], timeout: 2)
        let operation = try XCTUnwrap(model.importOperation)
        model.importResultVisible = false
        service.pending = [ReaderPendingImport(id: "opaque-import-receipt", fileName: "first.txt", requiresReconciliation: true)]
        service.completeImport(.failure(ReaderLibraryError.operationPending("opaque-import-receipt")))
        await fulfillment(of: [unresolved], timeout: 2)
        XCTAssertEqual(model.importOperation?.id, operation.id)
        XCTAssertEqual(model.importOperation?.phase, .unresolved)
        XCTAssertTrue(model.importBusy)
        XCTAssertFalse(model.importResultVisible, "Finishing the task must not reopen a dismissed result surface")
        let unresolvedOperation = model.importOperation
        let originalPending = service.pending
        let recoverCount = service.recoverCount
        model.importFile(URL(fileURLWithPath: "/selection/second.txt"))
        XCTAssertEqual(service.importCount, 1, "An unresolved original mutation must not dispatch a replacement")
        XCTAssertFalse(model.importResultVisible, "Rejected external input must not reopen the dismissed original result")
        XCTAssertEqual(model.feedback, "正在处理其他导入，本次打开的文件尚未导入，请稍后重新打开")
        XCTAssertEqual(model.importOperation, unresolvedOperation)
        XCTAssertEqual(service.pending, originalPending)
        XCTAssertEqual(service.recoverCount, recoverCount)
        XCTAssertTrue(model.importBusy)

        // Exercise only the existing model presentation binding. Native More
        // menu delivery is a separate UI boundary, not proved by this assignment.
        model.importResultVisible = true
        XCTAssertTrue(model.importResultVisible)
        XCTAssertEqual(model.importOperation, unresolvedOperation)
        XCTAssertEqual(service.pending, originalPending)
        XCTAssertEqual(service.importCount, 1)
    }

    func testTypedRecoveryFailureIsConsumedByOriginalIDWithoutWaitingForCleanupOnlyRecords() async throws {
        let service = ApplicationModelServiceFake()
        service.holdImports = true
        let dispatched = expectation(description: "Import dispatched")
        service.onImport = { _ in dispatched.fulfill() }
        let model = ReaderApplicationModel(service: service)
        model.importFile(URL(fileURLWithPath: "/selection/failed.txt"))
        await fulfillment(of: [dispatched], timeout: 2)
        model.importResultVisible = false
        let originalID = "original-failed-import"
        service.pending = [
            ReaderPendingImport(id: originalID, fileName: "failed.txt", requiresReconciliation: true),
            ReaderPendingImport(id: "cleanup-only", fileName: "already-imported.txt", requiresReconciliation: false)
        ]
        let unresolved = expectation(description: "The original operation keeps its Core ID")
        let observe = model.$importOperation.compactMap { $0 }
            .first(where: { $0.items.contains { $0.originalOperationID == originalID && $0.phase == .unresolved } })
            .sink { _ in unresolved.fulfill() }
        defer { observe.cancel(); service.releasePendingRequests() }
        service.completeImport(.failure(ReaderLibraryError.operationPending(originalID)))
        await fulfillment(of: [unresolved], timeout: 2)
        service.pending = [ReaderPendingImport(id: "cleanup-only", fileName: "already-imported.txt", requiresReconciliation: false)]
        service.recoverError = ReaderImportRollbackCompletions(completions: [
            ReaderImportRollbackCompletion(operationId: originalID, originalFailure: "rejected")
        ])
        await model.reconcileImports()
        let item = try XCTUnwrap(model.importOperation?.items.first(where: { $0.originalOperationID == originalID }))
        XCTAssertEqual(item.phase, .failed)
        XCTAssertFalse(model.importBusy, "A cleanup-only record must not block a confirmed original failure")
        XCTAssertEqual(model.importOperation?.phase, .failed)
    }

    func testMultipleTypedRecoveryFailuresRemainAddressableIndependently() async {
        let service = ApplicationModelServiceFake()
        let model = ReaderApplicationModel(service: service)
        service.pending = [
            ReaderPendingImport(id: "failed-a", fileName: "a.txt", requiresReconciliation: true),
            ReaderPendingImport(id: "failed-b", fileName: "b.txt", requiresReconciliation: true),
            ReaderPendingImport(id: "cleanup", fileName: "done.txt", requiresReconciliation: false)
        ]
        service.recoverError = ReaderImportRollbackCompletions(completions: [
            ReaderImportRollbackCompletion(operationId: "failed-a", originalFailure: "a"),
            ReaderImportRollbackCompletion(operationId: "failed-b", originalFailure: "b")
        ])
        await model.start()
        XCTAssertEqual(model.importOperation?.items.filter { $0.phase == .failed }.compactMap(\.originalOperationID).sorted(), ["failed-a", "failed-b"])
        XCTAssertFalse(model.importBusy)
    }

    func testPendingReadFailureKeepsExistingUnknownImportUnresolved() async throws {
        let service = ApplicationModelServiceFake()
        service.holdImports = true
        let dispatched = expectation(description: "Import dispatched")
        service.onImport = { _ in dispatched.fulfill() }
        let model = ReaderApplicationModel(service: service)
        model.importFile(URL(fileURLWithPath: "/selection/unknown.txt"))
        await fulfillment(of: [dispatched], timeout: 2)
        let originalID = "unknown-import"
        let unresolved = expectation(description: "Unknown outcome is projected")
        let observe = model.$importOperation.compactMap { $0 }
            .first(where: { $0.items.contains { $0.originalOperationID == originalID && $0.phase == .unresolved } })
            .sink { _ in unresolved.fulfill() }
        defer { observe.cancel(); service.releasePendingRequests() }
        service.pending = [ReaderPendingImport(id: originalID, fileName: "unknown.txt", requiresReconciliation: true)]
        service.completeImport(.failure(ReaderLibraryError.operationPending(originalID)))
        await fulfillment(of: [unresolved], timeout: 2)
        let pendingFailure = NSError(domain: "ReaderApplicationModelTests", code: 1)
        service.pendingError = pendingFailure
        service.recoverError = pendingFailure
        await model.reconcileImports()
        XCTAssertEqual(model.importOperation?.phase, .unresolved)
        XCTAssertTrue(model.importBusy)
    }

    func testAcknowledgedImportWithCleanupPendingDoesNotBlockTheNextImport() async {
        let service = ApplicationModelServiceFake()
        service.importResult = ReaderImportResult(book: book, created: true, finalizationPending: true)
        let model = ReaderApplicationModel(service: service)
        let completed = expectation(description: "Shelf acknowledgement is presented as completed")
        let observation = model.$importOperation.compactMap { $0 }
            .first(where: { $0.phase == .completed }).sink { _ in completed.fulfill() }
        defer { observation.cancel() }
        model.importFile(URL(fileURLWithPath: "/selection/first.txt"))
        await fulfillment(of: [completed], timeout: 2)
        XCTAssertFalse(model.importBusy)
        service.holdImports = true
        defer { service.releasePendingRequests() }
        let nextDispatched = expectation(description: "Another import remains available")
        service.onImport = { count in if count == 2 { nextDispatched.fulfill() } }
        model.importFile(URL(fileURLWithPath: "/selection/second.txt"))
        await fulfillment(of: [nextDispatched], timeout: 2)
        XCTAssertEqual(service.importCount, 2)
    }

    func testStartupProjectsUnresolvedImportWithoutInventingAFailedWrite() async {
        let service = ApplicationModelServiceFake()
        service.pending = [ReaderPendingImport(id: "opaque-pending", fileName: "pending.txt", requiresReconciliation: true)]
        let model = ReaderApplicationModel(service: service)
        await model.start()
        XCTAssertEqual(service.recoverCount, 1)
        XCTAssertEqual(model.importOperation?.phase, .unresolved)
        XCTAssertTrue(model.importBusy)
        XCTAssertEqual(model.books, [book])
        XCTAssertEqual(model.libraryState, .ready)
    }

    func testCleanupOnlyStartupRecordDoesNotLockImport() async {
        let service = ApplicationModelServiceFake()
        service.pending = [ReaderPendingImport(id: "cleanup", fileName: "imported.txt", requiresReconciliation: false)]
        let model = ReaderApplicationModel(service: service)
        await model.start()
        XCTAssertEqual(service.recoverCount, 1)
        XCTAssertFalse(model.importBusy)
        XCTAssertNotEqual(model.importOperation?.phase, .unresolved)
    }

    func testInFlightSaveCoalescesLatestLocationAndCarriesForwardTheAcknowledgedRevision() async throws {
        let service = ApplicationModelServiceFake()
        service.holdSaves = true
        defer { service.releasePendingRequests() }
        let model = try await openedModel(service)
        let firstDispatched = expectation(description: "First location dispatched")
        let latestDispatched = expectation(description: "Only the newest queued location dispatched next")
        service.onSave = { count in
            if count == 1 { firstDispatched.fulfill() }
            if count == 2 { latestDispatched.fulfill() }
        }
        model.seek(to: 0.2)
        await fulfillment(of: [firstDispatched], timeout: 2)
        model.seek(to: 0.5)
        model.seek(to: 0.8)
        XCTAssertEqual(service.saves.count, 1)
        service.completeSave(0, revision: "revision-1")
        await fulfillment(of: [latestDispatched], timeout: 2)
        XCTAssertEqual(service.saves.map(\.offset), [20, 80])
        XCTAssertEqual(service.saves[0].expectedRevision, "revision-0")
        XCTAssertEqual(service.saves[1].expectedRevision, "revision-1")
        let acknowledged = expectation(description: "Latest location acknowledged")
        let observation = model.$reader.compactMap { $0 }
            .first(where: { $0.progressRevision == "revision-2" }).sink { _ in acknowledged.fulfill() }
        defer { observation.cancel() }
        service.completeSave(1, revision: "revision-2")
        await fulfillment(of: [acknowledged], timeout: 2)
        let flushed = await model.flushReading()
        XCTAssertTrue(flushed)
        XCTAssertEqual(model.reader?.scalarOffset, 80)
        XCTAssertEqual(model.reader?.progressRevision, "revision-2")
        XCTAssertEqual(service.saves.count, 2)
    }

    func testChangedBodyRestoresAtStartAndKeepsTheCoreProgressObservationForTheNextWrite() async throws {
        let service = ApplicationModelServiceFake()
        service.openingProgress = ReaderProgressSnapshot(found: true, progressRevision: "previous-observation", progress:
            ReaderProgress(bookId: book.bookId, chapterIndex: 0, chapterOffset: 81, chapterProgress: 0.81,
                           bodyVersion: "older-body", processingVersion: "processing-1"))
        let model = try await openedModel(service)
        XCTAssertEqual(model.reader?.scalarOffset, 0, "An offset from another body version is not a valid restoration")
        XCTAssertEqual(model.reader?.progressRevision, "previous-observation")
        let flushed = await model.flushReading()
        XCTAssertTrue(flushed)
        XCTAssertEqual(service.saves.first?.offset, 0)
        XCTAssertEqual(service.saves.first?.expectedRevision, "previous-observation")
    }

    func testSaveRejectionRetainsReaderAndRetryUsesOriginalObservation() async throws {
        let service = ApplicationModelServiceFake()
        service.rejectSaves = true
        let model = try await openedModel(service)
        let session = try XCTUnwrap(model.reader)
        model.recordVisibleOffset(31, sessionID: session.id, restorationID: session.restorationID)
        await model.closeReader()
        XCTAssertEqual(model.reader?.id, session.id)
        XCTAssertEqual(model.reader?.scalarOffset, 31)
        XCTAssertNotNil(model.recoveryMessage)
        XCTAssertEqual(service.saves.last?.expectedRevision, "revision-0")
        service.rejectSaves = false
        await model.closeReader()
        XCTAssertNil(model.reader)
        XCTAssertNil(model.recoveryMessage)
        XCTAssertEqual(service.saves.last?.offset, 31)
        XCTAssertEqual(service.saves.last?.expectedRevision, "revision-0")
    }

    func testSuccessfulFlushRetryClearsOnlyTheOutstandingFlushFailureAndAllowsClose() async throws {
        let service = ApplicationModelServiceFake()
        service.flushFailuresRemaining = 1
        let model = try await openedModel(service)
        let session = try XCTUnwrap(model.reader)
        await model.closeReader()
        XCTAssertEqual(model.reader?.id, session.id)
        XCTAssertNotNil(model.recoveryMessage)
        XCTAssertTrue(service.saves.isEmpty, "An already confirmed position does not require another mutation")
        await model.closeReader()
        XCTAssertNil(model.reader)
        XCTAssertNil(model.recoveryMessage)
        XCTAssertEqual(service.flushCount, 2)
        XCTAssertTrue(service.saves.isEmpty)
    }

    func testSeekCannotCreateANewUnawaitedWriteWhileClosingFlushIsOutstanding() async throws {
        let service = ApplicationModelServiceFake()
        service.holdFlushes = true
        defer { service.releasePendingRequests() }
        let model = try await openedModel(service)
        let flushing = expectation(description: "Close is waiting for durable storage flush")
        service.onFlush = { count in if count == 1 { flushing.fulfill() } }
        let close = Task { await model.closeReader() }
        await fulfillment(of: [flushing], timeout: 2)
        XCTAssertTrue(model.closingReader)
        model.seek(to: 0.8)
        XCTAssertEqual(model.reader?.scalarOffset, 0)
        XCTAssertTrue(service.saves.isEmpty)
        service.completeFlush(0)
        await close.value
        XCTAssertNil(model.reader)
        XCTAssertFalse(model.closingReader)
        XCTAssertTrue(service.saves.isEmpty)
    }

}
