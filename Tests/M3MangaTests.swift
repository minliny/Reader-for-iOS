import CoreGraphics
import Foundation
import ReaderCoreBridge
import ReaderHost
import SQLite3
import XCTest
@testable import ReaderApp

@MainActor
final class M3MangaTests: XCTestCase {
    private struct Checkpoint: Codable {
        let rootName: String
        let pid: Int32
        let originalPage: String
        let manifest: String
        let revision: Int64
        let epoch: Int64
    }

    private struct BookCheckpoint: Codable {
        let sourceId: String
        let bookId: String
        let title: String
        let sourceName: String?
    }

    private struct DownloadKillCheckpoint: Codable {
        let rootName: String
        let pid: Int32
        let book: BookCheckpoint
        let heldPath: String
        let requestCounts: [String: Int]
        let initialAttempts: Int64
    }

    private struct SwitchKillCheckpoint: Codable {
        let rootName: String
        let pid: Int32
        let from: BookCheckpoint
        let target: BookCheckpoint
        let intent: M3MangaSourceSwitchOperationParams
    }

    func test01LoopbackTransferRetryTilesBudgetAndSave() async throws {
        let input = try (decodeFixture("manga-and-speech") as M3Fixture).manga
        let root = try isolatedRoot()
        let caches = root.appending(path: "host/manga", directoryHint: .isDirectory)
        let stale = caches.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: stale, withIntermediateDirectories: true)
        let sentinel = caches.appending(path: "keep.txt")
        try Data("not a transfer directory".utf8).write(to: sentinel)
        let library = try await LibraryHost.open(directory: root)
        let network = try XCTUnwrap(library.network)
        XCTAssertTrue(network.capabilities.contains(.mangaResourceTransfer))
        assertLibrary47(library, fresh: true)
        let runtime = library.runtime
        try await M3Fixture.install(root: "/m3/manga", sourceId: input.sourceId, bookId: input.bookId,
                                    manga: true, runtime: runtime)
        let coordinator = MangaReadingCoordinator(runtime: runtime, host: network)
        try await coordinator.open(sourceId: input.sourceId, bookId: input.bookId)
        XCTAssertNil(coordinator.progress?.location)
        let current = try XCTUnwrap(coordinator.chapter)
        XCTAssertEqual(current.totalPages, 3)
        let window = try await coordinator.readWindow(start: input.targetOrdinal, limit: 1)
        let page = try XCTUnwrap(window.manifest.pages.first)
        XCTAssertEqual(window.pageStart, 1)
        XCTAssertEqual(window.manifest.pages.map(\.ordinal), [1])
        XCTAssertEqual(current.manifest.pages.first { $0.ordinal == page.ordinal }?.pageId, page.pageId)
        let longPath = "/m3/manga/long.png"
        try await M2BusinessFixture.configure(longPath, "offline")
        let unavailable = try await coordinator.page(page, in: window, width: 384)
        try await M2BusinessFixture.release(longPath)
        guard case .unavailable(let failure) = unavailable.content,
              let hostError = failure as? CoreRequestFailure else {
            XCTFail("Offline page did not keep a retryable placeholder")
            await library.runtime.close()
            return
        }
        XCTAssertEqual(hostError.m2Value.details?.host?.capability, .mangaResourceTransfer)
        XCTAssertEqual(unavailable.page.pageId, page.pageId)
        XCTAssertEqual(unavailable.aspectRatio, 0.5)

        let retried = try await coordinator.page(page, in: window, width: 384)
        guard case .image(let image, let file) = retried.content else { return XCTFail("Same-page retry failed: \(retried.content)") }
        XCTAssertEqual(retried.page.pageId, unavailable.page.pageId)
        XCTAssertEqual(image.encodedSize, CGSize(width: 96, height: 22_000))
        XCTAssertLessThan(image.pixelSize.height, image.encodedSize.height)
        XCTAssertGreaterThan(image.tiles.count, 2)
        XCTAssertEqual(image.tiles.first?.normalizedStart, 0)
        XCTAssertEqual(image.tiles.last?.normalizedEnd, 1)
        XCTAssertTrue(zip(image.tiles, image.tiles.dropFirst()).allSatisfy { $0.0.normalizedEnd == $0.1.normalizedStart })
        XCTAssertTrue(image.tiles.allSatisfy { $0.displayPixels.height <= 1024 })
        XCTAssertGreaterThan(file.bytes, CoreMangaAssets.chunkLimit)
        XCTAssertEqual(file.chunks, (file.bytes + CoreMangaAssets.chunkLimit - 1) / CoreMangaAssets.chunkLimit)
        XCTAssertEqual(try hash(file.url), file.sha256)
        try assertTilesDraw(image)
        XCTAssertFalse(FileManager.default.fileExists(atPath: stale.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: sentinel.path))
        let concurrentHost = try NetworkAndWebHost(directory: root.appending(path: "host", directoryHint: .isDirectory))
        let otherTransfer = UUID().uuidString
        try await concurrentHost.mangaTransfers.register(otherTransfer)
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.url.path), "A live owner must survive scratch admission")
        await concurrentHost.mangaTransfers.discard(otherTransfer)

        let tooLarge = try await coordinator.readWindow(start: 2, limit: 1)
        let tooLargePage = try XCTUnwrap(tooLarge.manifest.pages.first)
        let rejected = try await coordinator.page(tooLargePage, in: tooLarge, width: 384)
        guard case .unavailable(let error as MangaImageFailure) = rejected.content, case .pixelBudget = error else {
            return XCTFail("24M-pixel source must fail before decode: \(rejected.content)")
        }
        XCTAssertEqual(rejected.page.ordinal, 2)
        XCTAssertEqual(rejected.aspectRatio, 0.5)

        let point = image.originalPoint(forDisplay: CGPoint(x: input.normalizedX, y: input.normalizedY))
        let saved = try await coordinator.save(page: page, in: window, originalPoint: point)
        let location = try XCTUnwrap(saved.location)
        XCTAssertEqual(location.x, input.normalizedX)
        XCTAssertEqual(location.y, input.normalizedY)
        XCTAssertEqual(location.pageId, page.pageId)
        XCTAssertEqual(saved.token.revision, 1)
        let pid = ProcessInfo.processInfo.processIdentifier
        let checkpoint = Checkpoint(rootName: root.lastPathComponent, pid: pid, originalPage: page.pageId,
                                    manifest: window.manifest.manifestVersion,
                                    revision: saved.token.revision, epoch: saved.token.epoch)
        try JSONEncoder().encode(checkpoint).write(to: checkpointPath(), options: .atomic)
        print("M3_MANGA_WRITE pid=\(pid) window=[1,2) pageId=\(page.pageId) original=96x22000 downsample=\(image.pixelSize) tiles=\(image.tiles.count) bytes=\(file.bytes) chunks=\(file.chunks) sha256=\(file.sha256) retry=PASS draw=PASS sourcePixelBudget=PASS scratchReclaim=PASS x=\(location.x) y=\(location.y)")
        let prefetch = try await coordinator.prefetch(0..<1)
        XCTAssertEqual(prefetch.queuedIndexes, [0])
        XCTAssertEqual(prefetch.materializations.count, 1)
        let status = try await coordinator.downloadStatus()
        XCTAssertEqual(status.chapters.first?.chapterIndex, 0)
        print("M3_MANGA_DOWNLOAD prefetchQueue=\(prefetch.queuedIndexes) materializationGrant=\(prefetch.materializations.count) typedStatus=PASS")
        await coordinator.retire()
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.url.path))
        await runtime.close()
    }

    func test02IndependentProcessRestoresLogicalPageAndPoint() async throws {
        let checkpoint = try JSONDecoder().decode(Checkpoint.self, from: Data(contentsOf: checkpointPath()))
        let input = try (decodeFixture("manga-and-speech") as M3Fixture).manga
        let pid = ProcessInfo.processInfo.processIdentifier
        XCTAssertNotEqual(pid, checkpoint.pid)
        let before = try await M2BusinessFixture.state()
        _ = try XCTUnwrap(UUID(uuidString: checkpoint.rootName))
        let root = try testSupportDirectory.appending(path: checkpoint.rootName, directoryHint: .isDirectory)
        let library = try await LibraryHost.open(directory: root)
        assertLibrary47(library, fresh: false)
        let network = try XCTUnwrap(library.network)
        let coordinator = MangaReadingCoordinator(runtime: library.runtime, host: network)
        try await coordinator.open(sourceId: input.sourceId, bookId: input.bookId)
        let progress = try XCTUnwrap(coordinator.progress)
        let located = try XCTUnwrap(progress.location)
        XCTAssertFalse(coordinator.recoveryRequired)
        XCTAssertEqual(coordinator.targetOrdinal, input.targetOrdinal)
        XCTAssertEqual(located.pageId, checkpoint.originalPage)
        XCTAssertEqual(located.manifestVersion, checkpoint.manifest)
        XCTAssertEqual(located.x, input.normalizedX)
        XCTAssertEqual(located.y, input.normalizedY)
        XCTAssertEqual(progress.token.revision, checkpoint.revision)
        // Opening the durable store advances Core's write fence exactly once.
        // The durable location and progress revision survive that fence change.
        XCTAssertEqual(progress.token.epoch, checkpoint.epoch + 1)
        let staleLocation = M3MangaLocation(chapter: located.chapter, manifestVersion: located.manifestVersion,
            pageId: located.pageId, pageOrdinalFallback: located.pageOrdinalFallback, x: located.x, y: located.y,
            progressRevision: progress.token.revision + 1)
        do {
            _ = try await library.runtime.request(ReaderM3.readingProgressUpdateManga, .init(
                location: staleLocation, expectedEpoch: checkpoint.epoch, expectedRevision: checkpoint.revision
            ))
            XCTFail("The preceding process's epoch must not authorize a write")
        } catch let failure as CoreRequestFailure {
            XCTAssertEqual(failure.value.code, .internal)
        }
        let unchanged = try await library.runtime.request(ReaderM3.readingProgressGetManga,
            .init(sourceId: input.sourceId, bookId: input.bookId)).value
        XCTAssertEqual(unchanged.token.revision, checkpoint.revision)
        XCTAssertEqual(unchanged.location?.pageId, checkpoint.originalPage)
        let after = try await M2BusinessFixture.state()
        for path in ["/m3/manga/toc", "/m3/manga/chapter", "/m3/manga/long.png"] {
            XCTAssertEqual(before.count(path), after.count(path), "Prepared entry must not re-fetch \(path)")
        }
        print("M3_MANGA_COLD originalPID=\(checkpoint.pid) pid=\(pid) pageId=\(located.pageId) x=\(located.x) y=\(located.y) revision=\(progress.token.revision) epoch=\(checkpoint.epoch)->\(progress.token.epoch) staleWrite=REJECTED refetch=0")
        await library.runtime.close()
    }

    func test02aPauseRPCFailureLeavesReconstructibleRecoveryIntent() async throws {
        let root = try isolatedRoot()
        let library = try await LibraryHost.open(directory: root)
        let network = try XCTUnwrap(library.network)
        let pauseBook = OnlineBookReference(
            sourceId: "m3-recovery-pause-source", bookId: "m3-recovery-pause-book",
            title: "暂停恢复意图", sourceName: "恢复源", isManga: true
        )
        let cancelBook = OnlineBookReference(
            sourceId: "m3-recovery-cancel-source", bookId: "m3-recovery-cancel-book",
            title: "取消恢复意图", sourceName: "恢复源", isManga: true
        )
        let journalURL = try testSupportDirectory.appending(
            path: "M3-pause-recovery-\(UUID().uuidString).json"
        )
        let journal = M3MangaDownloadRecoveryJournal(url: journalURL)
        let downloads = MangaDownloadCoordinator(
            runtime: library.runtime, network: network, recoveryJournal: journal
        )
        await library.runtime.close()

        do {
            try await downloads.control(.pause, book: pauseBook, index: 0)
            XCTFail("A closed Core must not acknowledge the pause")
        } catch {}
        do {
            try await downloads.control(.cancel, book: cancelBook, index: 0)
            XCTFail("A closed Core must not acknowledge the cancel")
        } catch {}
        let paused = try XCTUnwrap(journal.entry(for: pauseBook, chapterIndex: 0))
        XCTAssertEqual(paused.recoveryIntent, .pause)
        XCTAssertEqual(try downloads.pendingRecovery(pauseBook), [0])
        let cancelled = try XCTUnwrap(journal.entry(for: cancelBook, chapterIndex: 0))
        XCTAssertEqual(cancelled.recoveryIntent, .cancel)
        XCTAssertEqual(try downloads.pendingRecovery(cancelBook), [0])

        let reopened = try await LibraryHost.open(directory: root)
        let reopenedNetwork = try XCTUnwrap(reopened.network)
        let recovered = MangaDownloadCoordinator(
            runtime: reopened.runtime, network: reopenedNetwork, recoveryJournal: journal
        )
        try await recovered.start(pauseBook, index: 0).value
        try await recovered.start(cancelBook, index: 0).value
        XCTAssertNil(try journal.entry(for: pauseBook, chapterIndex: 0))
        XCTAssertNil(try journal.entry(for: cancelBook, chapterIndex: 0))
        XCTAssertEqual(try recovered.pendingRecovery(pauseBook), [])
        XCTAssertEqual(try recovered.pendingRecovery(cancelBook), [])
        print("M3_DOWNLOAD_CONTROL_RECOVERY rpc=failed intents=pause,cancel coldRestart=true reconciled=true")
        await reopened.runtime.close()
    }

    func test02bMaterializeFailureKeepsJournalAndResumeHandoffIsDurable() async throws {
        let root = try isolatedRoot()
        let library = try await LibraryHost.open(directory: root)
        let network = try XCTUnwrap(library.network)
        let book = OnlineBookReference(
            sourceId: "m3-materialize-recovery-source", bookId: "m3-materialize-recovery-book",
            title: "物化恢复意图", sourceName: "恢复源", isManga: true
        )
        let journal = M3MangaDownloadRecoveryJournal(
            url: try testSupportDirectory.appending(
                path: "M3-materialize-recovery-\(UUID().uuidString).json"
            )
        )
        let entry = M3MangaDownloadRecoveryEntry(
            sourceId: book.sourceId, bookId: book.bookId, chapterIndex: 0,
            startedAt: Int64(Date().timeIntervalSince1970 * 1_000)
        )
        try journal.remember(entry)
        let downloads = MangaDownloadCoordinator(
            runtime: library.runtime, network: network, recoveryJournal: journal
        )
        await library.runtime.close()

        let task = try downloads.start(book, index: 0)
        do {
            try await task.value
            XCTFail("A closed Core must not complete materialization")
        } catch {}
        XCTAssertEqual(try journal.entry(for: book, chapterIndex: 0), entry)

        let resume = try journal.markControl(book: book, chapterIndex: 1, intent: .resume)
        let materialize = try journal.replaceWithMaterialize(resume)
        XCTAssertEqual(materialize.recoveryIntent, .materialize)
        XCTAssertEqual(materialize.startedAt, resume.startedAt)
        XCTAssertEqual(try journal.entry(for: book, chapterIndex: 1), materialize)
        print("M3_DOWNLOAD_JOURNAL materializeFailure=retained resumeHandoff=materialize durable=true")
    }

    func test03KillMidMangaDownloadWriter() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["READER_M3_KILL_DOWNLOAD_WRITER"] == "1",
                          "Run only from the external SIGKILL orchestration")
        let suite = "m3" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased().prefix(10)
        let root = try isolatedRoot()
        let library = try await LibraryHost.open(directory: root)
        let network = try XCTUnwrap(library.network)
        let book = try await importRecoveryManga(suite: String(suite), edition: "primary",
                                                 runtime: library.runtime, network: network)
        let pathRoot = "/m3/product/\(suite)/manga/primary"
        let heldPath = pathRoot + "/long.png"
        try await M2BusinessFixture.configure(heldPath, "hold")
        let journal = M3MangaDownloadRecoveryJournal(url: try downloadRecoveryJournalURL())
        let checkpointURL = try downloadKillCheckpointURL()
        try? FileManager.default.removeItem(at: checkpointURL)
        try? FileManager.default.removeItem(at: journal.url)
        let downloads = MangaDownloadCoordinator(runtime: library.runtime, network: network,
                                                 recoveryJournal: journal)
        let before = try await M2BusinessFixture.state()
        _ = try downloads.start(book, index: 0)
        _ = try await waitForChapterState(.inProgress, downloads: downloads, book: book, index: 0)
        try await M2BusinessFixture.waitForRequest(heldPath, after: before.count(heldPath))
        let status = try await downloads.status(book)
        guard let current = status.chapters.first(where: { $0.chapterIndex == 0 }),
              current.state == .inProgress else {
            return XCTFail("Kill checkpoint requires a durable in-progress row")
        }
        let state = try await M2BusinessFixture.state()
        let trackedPaths = ["/small.png", "/long.png", "/last.png"].map { pathRoot + $0 }
        let checkpoint = DownloadKillCheckpoint(
            rootName: root.lastPathComponent, pid: ProcessInfo.processInfo.processIdentifier,
            book: .init(sourceId: book.sourceId, bookId: book.bookId, title: book.title,
                        sourceName: book.sourceName),
            heldPath: heldPath,
            requestCounts: Dictionary(uniqueKeysWithValues: trackedPaths.map { ($0, state.count($0)) }),
            initialAttempts: current.attempts
        )
        try write(checkpoint, to: checkpointURL)
        print("M3_DOWNLOAD_KILL_WRITER pid=\(checkpoint.pid) state=inProgress attempts=\(current.attempts) small=\(state.count(trackedPaths[0])) long=\(state.count(heldPath)) last=\(state.count(trackedPaths[2])) journal=PASS")
        while !Task.isCancelled {
            try await Task.sleep(for: .seconds(1))
        }
    }

    func test04MangaDownloadRecoversAfterSIGKILL() async throws {
        let checkpointURL = try downloadKillCheckpointURL()
        let checkpoint = try read(DownloadKillCheckpoint.self, from: checkpointURL)
        let pid = ProcessInfo.processInfo.processIdentifier
        XCTAssertNotEqual(pid, checkpoint.pid)
        let root = try testSupportDirectory.appending(path: checkpoint.rootName, directoryHint: .isDirectory)
        let raw = try rawDownloadRow(
            root: root, sourceId: checkpoint.book.sourceId,
            bookId: checkpoint.book.bookId, chapterIndex: 0
        )
        XCTAssertEqual(raw.status, "in_progress")
        XCTAssertEqual(raw.attempts, checkpoint.initialAttempts)
        let library = try await LibraryHost.open(directory: root)
        assertLibrary47(library, fresh: false)
        let network = try XCTUnwrap(library.network)
        let book = OnlineBookReference(
            sourceId: checkpoint.book.sourceId, bookId: checkpoint.book.bookId, title: checkpoint.book.title,
            sourceName: checkpoint.book.sourceName, isManga: true
        )
        let journalURL = try downloadRecoveryJournalURL()
        let journal = M3MangaDownloadRecoveryJournal(url: journalURL)
        XCTAssertEqual(try journal.entries(for: book).map(\.chapterIndex), [0])
        let downloads = MangaDownloadCoordinator(runtime: library.runtime, network: network,
                                                 recoveryJournal: journal)
        let stale = try await downloads.status(book)
        guard let staleChapter = stale.chapters.first(where: { $0.chapterIndex == 0 }) else {
            return XCTFail("Missing chapter queue row")
        }
        XCTAssertEqual(staleChapter.state, .queued)
        XCTAssertEqual(staleChapter.attempts, checkpoint.initialAttempts)
        try await M2BusinessFixture.release(checkpoint.heldPath)
        let task = try downloads.start(book, index: 0)
        try await task.value
        let completed = try await downloads.status(book)
        guard let completedChapter = completed.chapters.first(where: { $0.chapterIndex == 0 }) else {
            return XCTFail("Missing completed chapter")
        }
        XCTAssertEqual(completedChapter.state, .completed)
        XCTAssertEqual(completedChapter.attempts, checkpoint.initialAttempts,
                       "pause must refund the interrupted claim before the new foreground claim")
        XCTAssertEqual(try downloads.pendingRecovery(book), [])
        let after = try await M2BusinessFixture.state()
        XCTAssertEqual(after.count(checkpoint.heldPath), checkpoint.requestCounts[checkpoint.heldPath, default: 0] + 1,
                       "Only the interrupted page should be fetched again")
        let firstPath = checkpoint.heldPath.replacingOccurrences(of: "/long.png", with: "/small.png")
        XCTAssertEqual(after.count(firstPath), checkpoint.requestCounts[firstPath, default: 0],
                       "Completed page bytes must be reused, not billed twice")
        let lastPath = checkpoint.heldPath.replacingOccurrences(of: "/long.png", with: "/last.png")
        XCTAssertEqual(after.count(lastPath), checkpoint.requestCounts[lastPath, default: 0] + 1,
                       "Every remaining page in the chapter must be materialized exactly once")

        let pathRoot = "/m3/product/" + checkpoint.book.sourceId.split(separator: "-")[1] + "/manga/primary"
        for suffix in ["/small.png", "/long.png", "/last.png"] {
            try await M2BusinessFixture.configure(pathRoot + suffix, "offline")
        }
        let reader = MangaReadingCoordinator(runtime: library.runtime, host: network)
        try await reader.open(sourceId: book.sourceId, bookId: book.bookId, chapterIndex: 0)
        let window = try await reader.readWindow(start: 0, limit: 1)
        let page = try XCTUnwrap(window.manifest.pages.first)
        let frame = try await reader.page(page, in: window, width: 384)
        guard case .image = frame.content else {
            return XCTFail("Recovered chapter did not materialize a readable page")
        }
        await reader.retire()
        print("M3_DOWNLOAD_KILL_RECOVER writer=\(checkpoint.pid) reader=\(pid) disk=in_progress coldState=queued attempts=\(completedChapter.attempts) state=completed page=PASS reusedFirstPage=true deduplicatedInterruptedPage=true chapterComplete=true journalCleared=true")
        await library.runtime.close()
    }

    func test05KillMidMangaSourceSwitchWriter() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["READER_M3_KILL_SWITCH_WRITER"] == "1",
                          "Run only from the external SIGKILL orchestration")
        let suite = "m3" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased().prefix(10)
        let root = try isolatedRoot()
        let library = try await LibraryHost.open(directory: root)
        let network = try XCTUnwrap(library.network)
        let primary = try await importRecoveryManga(suite: String(suite), edition: "primary",
                                                    runtime: library.runtime, network: network)
        let target = try await importRecoveryManga(suite: String(suite), edition: "other",
                                                   runtime: library.runtime, network: network)
        let online = OnlineReadingCoordinator(runtime: library.runtime)
        let detail = try await online.detail(primary.detailParams)
        try await MangaShelfAdmission.add(detail: detail, runtime: library.runtime, network: network)
        let from = OnlineBookReference(detail: detail, sourceName: primary.sourceName)
        let session = M2AppSession(library: library, root: root)
        let journalURL = try switchRecoveryJournalURL()
        let checkpointURL = try switchKillCheckpointURL()
        try? FileManager.default.removeItem(at: checkpointURL)
        try? FileManager.default.removeItem(at: journalURL)
        let model = MangaScreenModel(
            book: from, session: session,
            switchJournal: M3MangaSourceSwitchJournal(url: journalURL),
            afterSwitchCommit: { intent in
                let checkpoint = SwitchKillCheckpoint(
                    rootName: root.lastPathComponent, pid: ProcessInfo.processInfo.processIdentifier,
                    from: .init(sourceId: from.sourceId, bookId: from.bookId, title: from.title,
                                sourceName: from.sourceName),
                    target: .init(sourceId: target.sourceId, bookId: target.bookId, title: target.title,
                                  sourceName: target.sourceName),
                    intent: intent
                )
                try self.write(checkpoint, to: checkpointURL)
                print("M3_SWITCH_KILL_WRITER pid=\(checkpoint.pid) operation=\(intent.operationId) sequence=\(intent.sequence) journal=PASS ackPersisted=true")
                while !Task.isCancelled {
                    try await Task.sleep(for: .seconds(1))
                }
            }
        )
        await model.open(width: 384)
        XCTAssertNotNil(model.viewport)
        XCTAssertNotNil(model.chapter)
        _ = try await model.switchSource(target, width: 384)
        XCTFail("The writer must be SIGKILLed after the durable Core acknowledgement")
    }

    func test06MangaSourceSwitchRecoversAfterSIGKILL() async throws {
        let checkpoint = try read(SwitchKillCheckpoint.self, from: switchKillCheckpointURL())
        let pid = ProcessInfo.processInfo.processIdentifier
        XCTAssertNotEqual(pid, checkpoint.pid)
        let root = try testSupportDirectory.appending(path: checkpoint.rootName, directoryHint: .isDirectory)
        let library = try await LibraryHost.open(directory: root)
        assertLibrary47(library, fresh: false)
        let journalURL = try switchRecoveryJournalURL()
        let journal = M3MangaSourceSwitchJournal(url: journalURL)
        let target = OnlineBookReference(
            sourceId: checkpoint.target.sourceId, bookId: checkpoint.target.bookId,
            title: checkpoint.target.title, sourceName: checkpoint.target.sourceName, isManga: true
        )
        guard let entry = try journal.entry(for: target) else {
            return XCTFail("The exact source-switch intent was not durable across SIGKILL")
        }
        XCTAssertEqual(entry.original.operationId, checkpoint.intent.operationId)
        XCTAssertEqual(entry.original.sequence, checkpoint.intent.sequence)
        let receipt = try await library.runtime.request(
            ReaderM3.mangaSourceSwitchOperationQueryV1,
            .init(operationId: entry.original.operationId, expected: entry.original)
        ).value.receipt
        guard let receipt else { return XCTFail("Committed receipt was not recoverable from Core") }
        XCTAssertEqual(receipt.binding.operationId, entry.original.operationId)
        XCTAssertEqual(receipt.binding.sequence, entry.original.sequence)
        XCTAssertEqual(receipt.progress.location?.chapter.sourceId, target.sourceId)
        XCTAssertEqual(receipt.progress.location?.chapter.bookId, target.bookId)

        let session = M2AppSession(library: library, root: root)
        let model = MangaScreenModel(
            book: target, session: session,
            switchJournal: M3MangaSourceSwitchJournal(url: journalURL)
        )
        await model.open(width: 384)
        XCTAssertNil(model.pendingSwitch)
        XCTAssertEqual(model.book.id, target.id)
        XCTAssertEqual(model.book.sourceName, target.sourceName)
        XCTAssertEqual(model.chapter?.manifest.chapter.sourceId, target.sourceId)
        XCTAssertEqual(model.chapter?.manifest.chapter.bookId, target.bookId)
        XCTAssertNotNil(model.viewport)
        XCTAssertNil(try journal.entry(for: target))
        let oldShelf = try? await library.runtime.request(
            ReaderM1.bookshelfGet, .init(sourceId: checkpoint.from.sourceId, bookId: checkpoint.from.bookId)
        ).value.book
        XCTAssertNil(oldShelf)
        print("M3_SWITCH_KILL_RECOVER writer=\(checkpoint.pid) reader=\(pid) operation=\(receipt.binding.operationId) query=exact commitReplay=0 pendingCleared=true journalCleared=true targetOpened=true")
        await library.runtime.close()
    }

    private func checkpointPath() throws -> URL {
        try testSupportDirectory.appendingPathComponent("M3-manga-cold.json")
    }

    private func downloadRecoveryJournalURL() throws -> URL {
        try testSupportDirectory.appendingPathComponent("M3-download-recovery.json")
    }

    private func downloadKillCheckpointURL() throws -> URL {
        try testSupportDirectory.appendingPathComponent("M3-download-kill.json")
    }

    private func rawDownloadRow(
        root: URL, sourceId: String, bookId: String, chapterIndex: Int64
    ) throws -> (status: String, attempts: Int64) {
        var database: OpaquePointer?
        let path = root.appendingPathComponent("reader-core.sqlite3").path
        guard sqlite3_open_v2(path, &database, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK,
              let database else {
            throw CoreBridgeFailure.endpointMismatch
        }
        defer { sqlite3_close(database) }
        var statement: OpaquePointer?
        let sql = "SELECT status, attempts FROM chapter_download_queue "
            + "WHERE source_id=?1 AND book_id=?2 AND chapter_index=?3"
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK,
              let statement else {
            throw CoreBridgeFailure.endpointMismatch
        }
        defer { sqlite3_finalize(statement) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        guard sqlite3_bind_text(statement, 1, sourceId, -1, transient) == SQLITE_OK,
              sqlite3_bind_text(statement, 2, bookId, -1, transient) == SQLITE_OK,
              sqlite3_bind_int64(statement, 3, chapterIndex) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW,
              let text = sqlite3_column_text(statement, 0) else {
            throw CoreBridgeFailure.endpointMismatch
        }
        return (String(cString: text), sqlite3_column_int64(statement, 1))
    }

    private func switchRecoveryJournalURL() throws -> URL {
        try testSupportDirectory.appendingPathComponent("M3-source-switch.json")
    }

    private func switchKillCheckpointURL() throws -> URL {
        try testSupportDirectory.appendingPathComponent("M3-source-switch-kill.json")
    }

    private func write<T: Encodable>(_ value: T, to url: URL) throws {
        try JSONEncoder().encode(value).write(to: url, options: .atomic)
    }

    private func read<T: Decodable>(_ type: T.Type, from url: URL) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
    }

    private func importRecoveryManga(suite: String, edition: String, runtime: CoreRuntimeActor,
                                     network: NetworkAndWebHost) async throws -> OnlineBookReference {
        let root = "/m3/product/\(suite)/manga/\(edition)"
        let base = M2BusinessFixture.base + root
        let sourceId = "m3-\(suite)-\(edition)"
        let title = "回环漫画 \(suite)"
        let bookId = base + "/detail"
        let rules: [String: ReaderM1JSONValue] = [
            "bookSourceUrl": .string(base),
            "bookSourceName": .string("回环漫画 \(edition) \(suite)"),
            "bookSourceType": .integer(2),
            "enabled": .bool(true),
            "searchUrl": .string(base + "/search?q={{key}}"),
            "ruleSearch": .object([
                "bookList": .string("ul li"), "name": .string("span.name@text"),
                "author": .string("span.author@text"), "bookUrl": .string("a@href"),
            ]),
            "ruleBookInfo": .object([
                "name": .string("h1@text"), "author": .string("p.author@text"),
                "tocUrl": .string("a.toc@href"),
            ]),
            "ruleToc": .object([
                "chapterList": .string("ol li"), "chapterName": .string("a@text"),
                "chapterUrl": .string("a@href"),
            ]),
            "ruleContent": .object(["content": .string("tag.img@src")]),
        ]
        _ = try await runtime.request(ReaderM2.sourceImport, .init(
            sourceId: sourceId, name: "回环漫画 \(edition) \(suite)", baseUrl: base, bookSource: rules
        ))
        let online = OnlineReadingCoordinator(runtime: runtime)
        let detail = try await online.detail(.init(
            sourceId: sourceId,
            book: .init(bookId: bookId, title: title, author: "验证作者"),
            bookUrl: bookId
        ))
        _ = try await online.refreshDirectory(.init(
            sourceId: sourceId, bookId: bookId, tocUrl: detail.tocUrl, variables: detail.variables
        ))
        return OnlineBookReference(detail: detail, sourceName: "回环漫画 \(edition) \(suite)")
    }

    private func waitForChapterState(
        _ expected: M3CacheChapterState, downloads: MangaDownloadCoordinator,
        book: OnlineBookReference, index: Int64
    ) async throws -> M3CacheChapterStatusData {
        let deadline = ContinuousClock.now + .seconds(30)
        repeat {
            if let chapter = try await downloads.status(book).chapters.first(where: {
                $0.chapterIndex == index && $0.state == expected
            }) {
                return chapter
            }
            try await Task.sleep(for: .milliseconds(50))
        } while ContinuousClock.now < deadline
        throw CoreBridgeFailure.endpointMismatch
    }

    private func assertTilesDraw(_ image: MangaTileImage) throws {
        let width = 8
        let height = 64
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                              bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let frame = CGRect(x: 0, y: 0, width: width, height: height)
        image.draw(in: context, target: frame, clip: frame)
        let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        let samples: [[UInt8]] = [8, 55].map { y in
            let index = (width * y + width / 2) * 4
            return Array(UnsafeBufferPointer(start: bytes.advanced(by: index), count: 3))
        }
        XCTAssertTrue(samples.contains([32, 76, 158]))
        XCTAssertTrue(samples.contains([176, 39, 82]))
    }
}
