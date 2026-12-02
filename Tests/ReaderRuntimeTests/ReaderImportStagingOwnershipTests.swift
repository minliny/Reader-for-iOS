import Foundation
import CryptoKit
import Darwin
import XCTest
import SQLite3
#if canImport(ReaderCoreClient)
import ReaderCoreClient
#endif
#if canImport(ReaderRuntime)
@testable import ReaderRuntime
#else
@testable import Reader
#endif

/// Private, unapplied candidate. Requires the unmodified Downloads original to
/// be provisioned into test-host Documents, as existing real-original methods do.
/// Mutations below touch only newly created test-owned copies, never that input.
@MainActor
final class ReaderImportStagingOwnershipTests: XCTestCase {
    func testRealOriginalOversizeCopyIsRejectedBeforeOwnerPayloadOrCoreParse() async throws {
        let fixture = try StagingFixture()
        defer { fixture.cleanUp() }
        let copy = try fixture.copyInput("oversize.txt")
        let handle = try FileHandle(forWritingTo: copy)
        try handle.truncate(atOffset: UInt64(ReaderImportStagingLease.maximumInputBytes + 1))
        try handle.close()
        do {
            _ = try await fixture.service.importBook(at: copy)
            XCTFail("Sparse extension is a size-admission fault, not a valid substitute book")
        } catch let error as CocoaError { XCTAssertEqual(error.code, .fileReadTooLarge) }
        XCTAssertEqual(try fixture.stagePayloads(), [])
        XCTAssertEqual(try fixture.ownerReceipts(), [])
        XCTAssertEqual(fixture.client.count("import.parse"), 0)
        XCTAssertEqual(fixture.client.count("import.local.persist.v2"), 0)
        XCTAssertEqual(fixture.client.count("import.local.publish.v2"), 0)
        try fixture.assertOriginalPreserved()
        try await fixture.service.close()
    }

    func testRealOriginalGrowthAfterFDAdmissionCannotCopyOrParseTheExtraBytes() async throws {
        let fault = StagingFault()
        let fixture = try StagingFixture(observer: { point, input in
            guard point == .admitted else { return }
            fault.didRun()
            let writer = try FileHandle(forWritingTo: input)
            defer { try? writer.close() }
            try writer.truncate(atOffset: UInt64(ReaderImportStagingLease.maximumInputBytes + 1))
        })
        defer { fixture.cleanUp() }
        let copy = try fixture.copyInput("growing.txt")
        do { _ = try await fixture.service.importBook(at: copy); XCTFail("The admitted FD changed before EOF") }
        catch ReaderLibraryError.invalidResponse(_) {}
        XCTAssertEqual(fault.count, 1)
        XCTAssertEqual(try fixture.stagePayloads(), [])
        XCTAssertEqual(try fixture.ownerReceipts(), [])
        XCTAssertEqual(fixture.client.count("import.parse"), 0)
        XCTAssertEqual(fixture.client.count("import.local.persist.v2"), 0)
        try fixture.assertOriginalPreserved()
        try await fixture.service.close()
    }

    func testRealOriginalPathSwapBeforeOpenIsRejectedByNoFollowWithoutTouchingTheTarget() async throws {
        let fault = StagingFault()
        let fixture = try StagingFixture(observer: { point, input in
            guard point == .sourceWillOpen else { return }
            fault.didRun()
            let untouched = input.deletingLastPathComponent().appendingPathComponent("unchanged-original-copy.txt")
            try FileManager.default.copyItem(at: input, to: untouched)
            try FileManager.default.removeItem(at: input) // Only this test-owned selection path.
            try FileManager.default.createSymbolicLink(at: input, withDestinationURL: untouched)
        })
        defer { fixture.cleanUp() }
        let copy = try fixture.copyInput("swapped.txt")
        do { _ = try await fixture.service.importBook(at: copy); XCTFail("Opening the raced symlink must fail") }
        catch let error as NSError { XCTAssertEqual(error.domain, NSPOSIXErrorDomain); XCTAssertEqual(error.code, Int(ELOOP)) }
        XCTAssertEqual(fault.count, 1)
        XCTAssertEqual(try Data(contentsOf: copy.deletingLastPathComponent().appendingPathComponent("unchanged-original-copy.txt")), fixture.original)
        XCTAssertEqual(try fixture.stagePayloads(), [])
        XCTAssertEqual(try fixture.ownerReceipts(), [])
        XCTAssertEqual(fixture.client.count("import.parse"), 0)
        XCTAssertEqual(fixture.client.count("import.local.persist.v2"), 0)
        try fixture.assertOriginalPreserved()
        try await fixture.service.close()
    }

    func testRealOriginalSameBytesPathReplacementAfterAdmissionCannotMasqueradeAsTheOpenedFD() async throws {
        let fault = StagingFault()
        let fixture = try StagingFixture(observer: { point, input in
            guard point == .admitted else { return }
            fault.didRun()
            let replacement = input.deletingLastPathComponent().appendingPathComponent("same-bytes-new-inode.txt")
            try FileManager.default.copyItem(at: input, to: replacement)
            try FileManager.default.removeItem(at: input) // Only the newly created test-owned selection.
            try FileManager.default.moveItem(at: replacement, to: input)
        })
        defer { fixture.cleanUp() }
        let copy = try fixture.copyInput("same-bytes-replaced.txt")
        do { _ = try await fixture.service.importBook(at: copy); XCTFail("Matching SHA cannot disguise a path/FD identity change") }
        catch ReaderLibraryError.invalidResponse(_) {}
        XCTAssertEqual(fault.count, 1)
        XCTAssertEqual(try Data(contentsOf: copy), fixture.original)
        XCTAssertEqual(try fixture.stagePayloads(), [])
        XCTAssertEqual(try fixture.ownerReceipts(), [])
        XCTAssertEqual(fixture.client.count("import.parse"), 0)
        XCTAssertEqual(fixture.client.count("import.local.persist.v2"), 0)
        try fixture.assertOriginalPreserved()
        try await fixture.service.close()
    }

    func testRealOriginalPrecommitCrashCheckpointsRetireOnlyTheirActualOwnedInodeWithoutReplay() async throws {
        // Hard-link only a newly created staging inode into the crash snapshot.
        // It preserves the real durable receipt's dev/inode after normal error
        // cleanup unlinks the live name. This models process-crash state, not a
        // power-loss/fsync test and not a hand-written receipt or fake parse.
        for point in [ReaderImportStagingCheckpoint.payloadBound, .firstChunkWritten, .sealed, .parsed] {
            let snapshot = StagingCrashSnapshot(point: point)
            let fixture = try StagingFixture(observer: { try snapshot.capture($0, payload: $1) })
            defer { fixture.cleanUp(); snapshot.cleanUp() }
            do { _ = try await fixture.service.importBook(at: fixture.input); XCTFail("Checkpoint must stop before persist") }
            catch StagingCrashSnapshot.Captured.stop {}
            let sourceRoot = try XCTUnwrap(snapshot.sources)
            let capturedPayload = try XCTUnwrap(snapshot.payload)
            let capturedReceipt = try XCTUnwrap(snapshot.receipt)
            let owner = try JSONDecoder().decode(ReaderImportStagingOwner.self, from: Data(contentsOf: capturedReceipt))
            var inode = stat()
            XCTAssertEqual(lstat(capturedPayload.path, &inode), 0)
            XCTAssertEqual(owner.payloadIdentity, ReaderImportStagingOwner.FileIdentity(inode))
            let captured = try Data(contentsOf: capturedPayload)
            if point == .payloadBound { XCTAssertTrue(captured.isEmpty, "The durable inode binding precedes the first copied byte") }
            else if point == .firstChunkWritten {
                XCTAssertEqual(captured, Data(fixture.original.prefix(1024 * 1024)))
            } else { XCTAssertEqual(captured, fixture.original) }
            XCTAssertEqual(fixture.client.count("import.parse"), point == .parsed ? 1 : 0)
            XCTAssertEqual(fixture.client.count("import.local.persist.v2"), 0)
            let unrelated = sourceRoot.appendingPathComponent(".staging/legacy-unowned.source")
            try fixture.original.write(to: unrelated, options: .atomic)
            let originalReceipt = try Data(contentsOf: capturedReceipt)
            XCTAssertFalse(originalReceipt.isEmpty)
            let reopenedCore = fixture.root.appendingPathComponent("Recovery-" + UUID().uuidString)
            let gate = try StagingCoreGate(storage: reopenedCore)
            defer { gate.destroy() }
            let reopened = try ReaderLibraryService(storageURL: reopenedCore, sourceURL: sourceRoot, client: gate, timing: gate.timing)
            let remaining = try await reopened.recoverPendingImports()
            XCTAssertTrue(remaining.isEmpty)
            XCTAssertFalse(FileManager.default.fileExists(atPath: capturedPayload.path))
            XCTAssertFalse(FileManager.default.fileExists(atPath: capturedReceipt.path))
            XCTAssertEqual(try Data(contentsOf: unrelated), fixture.original)
            for method in ["import.parse", "import.local.persist.v2", "import.local.publish.v2", "import.local.finalize.v2", "import.local.rollback.v2"] {
                XCTAssertEqual(gate.count(method), 0, "Resource recovery cannot replay \(method)")
            }
            try fixture.assertOriginalPreserved()
            try await reopened.close()
            try await fixture.service.close()
        }
    }

    func testRealOriginalDurableHandoffProtectsTheUnknownOriginalJournalUntilItsExactACK() async throws {
        let receipt = StagingHandoffCapture()
        let fixture = try StagingFixture(observer: { try receipt.capture($0, payload: $1) })
        defer { fixture.cleanUp() }
        fixture.client.hold("import.local.persist.v2", advanceObserverDeadline: true)
        do { _ = try await fixture.service.importBook(at: fixture.input); XCTFail("The original persist envelope is held") }
        catch ReaderLibraryError.operationPending(_) {}
        let journalURL = try fixture.onlyBusinessJournal()
        let journal = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: journalURL)) as? [String: Any])
        XCTAssertEqual(journal["phase"] as? String, "v2PersistAwaiting")
        XCTAssertEqual(journal["protocolGeneration"] as? Int, 2)
        XCTAssertEqual(journal["requiredCapability"] as? String, "import.local.receipts.v2")
        XCTAssertNil(journal["rollbackToken"]); XCTAssertNil(journal["shelfParameters"])
        let owner = try JSONDecoder().decode(ReaderImportStagingOwner.self, from: try XCTUnwrap(receipt.bytes))
        XCTAssertEqual(journal["id"] as? String, owner.transactionID)
        XCTAssertEqual(journal["hash"] as? String, owner.sha256)
        XCTAssertEqual(try Data(contentsOf: fixture.sources.appendingPathComponent(".staging/" + owner.stagedName)), fixture.original)
        // Query obtains the actual stored original ACK in a new envelope. It
        // need not wait for the lost transport, nor redispatch materialization.
        let completed = try await fixture.service.recoverPendingImports()
        XCTAssertTrue(completed.isEmpty)
        XCTAssertEqual(fixture.client.count("import.local.persist.v2"), 1)
        XCTAssertEqual(fixture.client.count("import.local.publish.v2"), 1)
        XCTAssertEqual(fixture.client.count("import.local.finalize.v2"), 1)
        XCTAssertEqual(fixture.client.count("import.local.settle.v2"), 1)
        XCTAssertEqual(try fixture.ownerReceipts(), []); XCTAssertEqual(try fixture.businessJournals(), [])
        let late = await fixture.service.unresolvedWrites.count
        XCTAssertEqual(late, 1, "The unobserved original transport keeps its durable-confirmed RAM proof")
        fixture.client.release()
        do { let pending = try await fixture.service.recoverPendingImports(); XCTAssertTrue(pending.isEmpty) }
        let afterLate = await fixture.service.unresolvedWrites.count
        XCTAssertEqual(afterLate, 0)
        XCTAssertEqual(fixture.client.count("import.local.persist.v2"), 1)
        let stable = fixture.sources.appendingPathComponent(StagingFixture.sha(fixture.original) + ".source")
        XCTAssertEqual(try Data(contentsOf: stable), fixture.original)
        try fixture.assertOriginalPreserved(); try await fixture.service.close()
    }

    func testRealOriginalFreshV2NonAdmissionRetiresItsExactStageEvenWithoutOwnerMetadata() async throws {
        let capture = StagingHandoffCapture()
        let fixture = try StagingFixture(observer: { try capture.capture($0, payload: $1) })
        defer { fixture.cleanUp() }
        fixture.client.beforeFirstSend("import.local.persist.v2") {
            let owner = try JSONDecoder().decode(ReaderImportStagingOwner.self, from: try XCTUnwrap(capture.bytes))
            let payload = fixture.sources.appendingPathComponent(".staging/" + owner.stagedName)
            let writer = try FileHandle(forUpdating: payload)
            defer { try? writer.close() }
            let first = try XCTUnwrap(try writer.read(upToCount: 1)?.first)
            try writer.seek(toOffset: 0); try writer.write(contentsOf: Data([first ^ 0xff])); try writer.synchronize()
            try FileManager.default.removeItem(at: try XCTUnwrap(capture.url))
        }
        do { _ = try await fixture.service.importBook(at: fixture.input); XCTFail("A first transport preflight refusal is not an import") }
        catch let completion as ReaderImportRollbackCompletion { XCTAssertFalse(completion.operationId.isEmpty) }
        let sent = try XCTUnwrap(fixture.client.originalRequest("import.local.persist.v2"))
        let terminal = try XCTUnwrap(fixture.client.originalTerminal("import.local.persist.v2"))
        XCTAssertEqual(terminal.requestId, sent.requestID); XCTAssertEqual(terminal.type, "error")
        XCTAssertEqual(try stagingErrorDetails(terminal)["localImportDisposition"] as? String, "nonAdmitted")
        XCTAssertEqual(fixture.client.count("import.local.persist.v2"), 1)
        XCTAssertEqual(fixture.client.count("import.local.settle.v2"), 0)
        XCTAssertEqual(fixture.client.count("import.local.publish.v2"), 0)
        XCTAssertEqual(try fixture.stagePayloads(), []); XCTAssertEqual(try fixture.ownerReceipts(), [])
        XCTAssertEqual(try fixture.businessJournals(), [])
        try fixture.assertOriginalPreserved(); try await fixture.service.close()
    }

    func testRealOriginalColdV2PersistLossQueriesFrozenPreviewWithoutReparseOrRedispatch() async throws {
        let fixture = try StagingFixture()
        defer { fixture.cleanUp() }
        fixture.client.hold("import.local.persist.v2", advanceObserverDeadline: true)
        do { _ = try await fixture.service.importBook(at: fixture.input); XCTFail("Original persist envelope is lost") }
        catch ReaderLibraryError.operationPending(_) {}
        let journal = try stagingObject(Data(contentsOf: fixture.onlyBusinessJournal()))
        let state = try XCTUnwrap(journal["localV2"] as? [String: Any])
        let preview = try XCTUnwrap(Data(base64Encoded: try XCTUnwrap(state["preview"] as? String)))
        let binding = try stagingBinding(journal)
        let summary = try XCTUnwrap(stagingObject(preview)["summary"] as? [String: Any])
        XCTAssertEqual(binding["format"] as? String, summary["format"] as? String)
        XCTAssertEqual((binding["sourceBytes"] as? NSNumber)?.uint64Value, UInt64(fixture.original.count))
        let staged = fixture.sources.appendingPathComponent(".staging/" + (try XCTUnwrap(journal["stagedName"] as? String)))
        let identity = try stagingFileIdentity(staged)
        fixture.client.destroy() // The only lost fact is this process's wire envelope.
        let (gate, reopened) = try fixture.reopen()
        defer { gate.destroy() }
        let remaining = try await reopened.recoverPendingImports()
        XCTAssertTrue(remaining.isEmpty, "One cold pass consumes Core's original persist ACK and finishes")
        let query = try stagingObject(XCTUnwrap(gate.originalRequest("import.local.query.v2")).parameters)
        XCTAssertEqual(query["stage"] as? String, "persist")
        XCTAssertEqual(try stagingJSON(XCTUnwrap(query["parsed"] as? [String: Any])), preview)
        XCTAssertEqual(try stagingJSON(XCTUnwrap(query["binding"] as? [String: Any])), try stagingJSON(stagingBinding(journal)))
        for method in ["import.parse", "import.local.persist.v2", "bookshelf.add", "import.persist"] { XCTAssertEqual(gate.count(method), 0) }
        for method in ["import.local.publish.v2", "import.local.finalize.v2", "import.local.settle.v2"] { XCTAssertEqual(gate.count(method), 1) }
        let stable = fixture.stableSource
        XCTAssertEqual(try stagingFileIdentity(stable), identity); XCTAssertEqual(try Data(contentsOf: stable), fixture.original)
        XCTAssertEqual(try fixture.ownerReceipts(), []); XCTAssertEqual(try fixture.businessJournals(), [])
        try fixture.assertOriginalPreserved(); try await reopened.close()
    }

    func testRealOriginalColdV2LostPublishRefusalRollsBackInOnePassAfterExactMetadataRestore() async throws {
        try await verifyColdV2LostPublishRefusal(original: .xianzi)
    }

    func testRealGutenbergColdV2LostPublishRefusalRollsBackInOnePassAfterExactMetadataRestore() async throws {
        try await verifyColdV2LostPublishRefusal(original: .gutenberg)
    }

    func verifyColdV2LostPublishRefusal(original: StagingFixture.Original) async throws {
        let terminalCapture = StagingJournalCapture(point: .localV2TerminalDurable)
        let fixture = try StagingFixture(original: original)
        defer { fixture.cleanUp() }
        let fault = StagingMetadataCapture()
        fixture.client.beforeFirstSend("import.local.publish.v2") { try fault.change(fixture) }
        fixture.client.hold("import.local.publish.v2", advanceObserverDeadline: true)
        do { _ = try await fixture.service.importBook(at: fixture.input); XCTFail("Original business refusal envelope is lost") }
        catch ReaderLibraryError.operationPending(_) {}
        let negative = try stagingReceipt(XCTUnwrap(fixture.client.originalTerminal("import.local.publish.v2")), stage: "publish")
        XCTAssertEqual(negative["outcome"] as? String, "rejected")
        XCTAssertTrue(negative["data"] is NSNull); XCTAssertNotNil(negative["error"] as? [String: Any])
        try fault.restore(fixture) // Restore exact original bytes before opening a new runtime.
        fixture.client.destroy()
        let (gate, reopened) = try fixture.reopen(observer: { try terminalCapture.observe($0, url: $1) })
        defer { gate.destroy() }
        do { _ = try await reopened.recoverPendingImports(); XCTFail("Original rollback must report the original rejected import") }
        catch let completion as ReaderImportRollbackCompletion { XCTAssertFalse(completion.operationId.isEmpty) }
        let terminalJournal = try stagingObject(XCTUnwrap(terminalCapture.bytes))
        XCTAssertEqual(try stagingStoredReceipt(terminalJournal, stage: "publish"), try stagingJSON(negative))
        XCTAssertEqual(try stagingObject(stagingStoredReceipt(terminalJournal, stage: "rollback"))["outcome"] as? String, "applied")
        XCTAssertEqual(gate.count("import.local.rollback.v2"), 1); XCTAssertEqual(gate.count("import.local.settle.v2"), 1)
        for method in ["import.parse", "import.local.persist.v2", "import.local.publish.v2", "import.local.finalize.v2", "bookshelf.add"] { XCTAssertEqual(gate.count(method), 0) }
        XCTAssertEqual(try fixture.businessJournals(), []); XCTAssertEqual(try fixture.ownerReceipts(), [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: fixture.stableSource.path))
        try fixture.assertOriginalPreserved(); try await reopened.close()
    }

    func testRealOriginalV2TerminalDurableColdRecoveryUsesRetiredSettleWithoutReplayingBusiness() async throws {
        try await verifyV2TerminalDurableColdRecovery(original: .xianzi)
    }

    func testRealGutenbergV2TerminalDurableColdRecoveryUsesRetiredSettleWithoutReplayingBusiness() async throws {
        try await verifyV2TerminalDurableColdRecovery(original: .gutenberg)
    }

    func verifyV2TerminalDurableColdRecovery(original: StagingFixture.Original) async throws {
        let capture = StagingJournalCapture(point: .localV2TerminalDurable, stopOnce: true)
        let fixture = try StagingFixture(original: original, observer: { try capture.observe($0, url: $1) })
        defer { fixture.cleanUp() }
        let imported = try await fixture.service.importBook(at: fixture.input)
        XCTAssertTrue(imported.finalizationPending)
        let journal = try stagingObject(XCTUnwrap(capture.bytes))
        let terminal = try stagingObject(stagingStoredReceipt(journal, stage: "finalize"))
        let identity = try stagingFileIdentity(fixture.stableSource)
        let actual = try fixture.client.directRequest("import.local.settle.v2", params: ["binding": try stagingBinding(journal),
            "terminalStage": "finalize", "terminalReceiptFingerprint": try XCTUnwrap(terminal["ackFingerprint"] as? String)])
        XCTAssertEqual(actual.type, "result"); XCTAssertEqual(actual.data?["state"] as? String, "settled")
        fixture.client.destroy()
        let (gate, reopened) = try fixture.reopen()
        defer { gate.destroy() }
        let remaining = try await reopened.recoverPendingImports()
        XCTAssertTrue(remaining.isEmpty)
        XCTAssertEqual(try gate.originalTerminal("import.local.settle.v2")?.data?["state"] as? String, "retired")
        XCTAssertEqual(gate.count("import.local.settle.v2"), 1)
        for method in ["import.parse", "import.local.persist.v2", "import.local.publish.v2", "import.local.finalize.v2", "import.local.rollback.v2"] { XCTAssertEqual(gate.count(method), 0) }
        XCTAssertEqual(try stagingFileIdentity(fixture.stableSource), identity)
        XCTAssertEqual(try Data(contentsOf: fixture.stableSource), fixture.original)
        XCTAssertEqual(try fixture.ownerReceipts(), []); XCTAssertEqual(try fixture.businessJournals(), [])
        try fixture.assertOriginalPreserved(); try await reopened.close()
    }

    func testRealOriginalV2FreshNonAdmissionDurableCrashRetiresOnlyItsOwnerOnColdReentry() async throws {
        let handoff = StagingHandoffCapture()
        let capture = StagingJournalCapture(point: .localV2NonAdmissionDurable, stopOnce: true)
        let fixture = try StagingFixture(observer: { point, url in
            try handoff.capture(point, payload: url); try capture.observe(point, url: url)
        })
        defer { fixture.cleanUp() }
        fixture.client.beforeFirstSend("import.local.persist.v2") { try stagingCorruptOwnedPayload(handoff, sources: fixture.sources) }
        do { _ = try await fixture.service.importBook(at: fixture.input); XCTFail("Stop after durable original non-admission proof") }
        catch ReaderLibraryError.operationPending(_) {}
        let journal = try stagingObject(XCTUnwrap(capture.bytes))
        XCTAssertEqual(journal["phase"] as? String, "v2NotAdmitted")
        let state = try XCTUnwrap(journal["localV2"] as? [String: Any])
        XCTAssertNotNil(state["nonAdmission"] as? [String: Any])
        XCTAssertEqual(try fixture.ownerReceipts().count, 1)
        fixture.client.destroy()
        let (gate, reopened) = try fixture.reopen()
        defer { gate.destroy() }
        do { _ = try await reopened.recoverPendingImports(); XCTFail("Known original refusal is reported after exact resource retirement") }
        catch is ReaderImportRollbackCompletion {}
        for method in ["import.parse", "import.local.query.v2", "import.local.persist.v2", "import.local.settle.v2"] { XCTAssertEqual(gate.count(method), 0) }
        XCTAssertEqual(try fixture.stagePayloads(), []); XCTAssertEqual(try fixture.ownerReceipts(), [])
        XCTAssertEqual(try fixture.businessJournals(), [])
        try fixture.assertOriginalPreserved(); try await reopened.close()
    }

    func testRealOriginalV2SameTupleReplayRetiresLateOriginalErrorAfterJournalRemoval() async throws {
        let fixture = try StagingFixture()
        defer { fixture.cleanUp() }
        fixture.client.deferFirstNativeSend("import.local.persist.v2")
        do { _ = try await fixture.service.importBook(at: fixture.input); XCTFail("Original transport delivery is deferred") }
        catch ReaderLibraryError.operationPending(_) {}
        let originalRequest = try XCTUnwrap(fixture.client.originalRequest("import.local.persist.v2"))
        let original = try stagingObject(originalRequest.parameters)
        XCTAssertEqual(fixture.client.nativeCount("import.local.persist.v2"), 0)
        let recovered = try await fixture.service.recoverPendingImports()
        XCTAssertTrue(recovered.isEmpty)
        XCTAssertEqual(fixture.client.count("import.local.persist.v2"), 2)
        XCTAssertEqual(fixture.client.nativeCount("import.local.persist.v2"), 1)
        let replay = try stagingObject(XCTUnwrap(fixture.client.lastRequest("import.local.persist.v2")).parameters)
        XCTAssertEqual(try stagingJSON(original), try stagingJSON(replay), "Replay keeps the original binding, semantic preview and locator")
        XCTAssertEqual(try fixture.businessJournals(), [])
        let pendingTransport = await fixture.service.unresolvedWrites.count
        XCTAssertEqual(pendingTransport, 1)
        let identity = try stagingFileIdentity(fixture.stableSource)
        let methods = ["import.parse", "import.local.authority.v2", "import.local.query.v2", "import.local.persist.v2",
            "import.local.publish.v2", "import.local.finalize.v2", "import.local.rollback.v2", "import.local.settle.v2"]
        let beforeLate = methods.map { fixture.client.count($0) }
        try fixture.client.deliverDeferredOriginal() // Real Core now returns retired, not a synthesized ACK.
        let deadline = ProcessInfo.processInfo.systemUptime + 10
        var late: ReaderCoreEvent?
        repeat {
            // No business journal remains. Observe only the original transport;
            // this does not recover/query/replay any business phase.
            try await fixture.service.drainUnresolvedReplies(importsOnly: true)
            late = try fixture.client.terminal(requestID: originalRequest.requestID)
            if late != nil || ProcessInfo.processInfo.systemUptime >= deadline { break }
            try await Task.sleep(nanoseconds: 10_000_000)
        } while true
        let originalTerminal = try XCTUnwrap(late, "The actual original request must terminate within ten seconds")
        XCTAssertEqual(originalTerminal.requestId, originalRequest.requestID)
        XCTAssertEqual(originalTerminal.type, "error")
        let evidence = XCTAttachment(data: originalTerminal.rawData, uniformTypeIdentifier: "public.json")
        evidence.name = "local-import-v2-late-original-terminal.private"; evidence.lifetime = .keepAlways; add(evidence)
        let remainingTransport = await fixture.service.unresolvedWrites.count
        XCTAssertEqual(remainingTransport, 0)
        XCTAssertEqual(methods.map { fixture.client.count($0) }, beforeLate, "Late observation cannot dispatch any new business phase or query")
        XCTAssertEqual(fixture.client.nativeCount("import.local.persist.v2"), 2)
        XCTAssertEqual(fixture.client.count("import.parse"), 1)
        XCTAssertEqual(try fixture.businessJournals(), []); XCTAssertEqual(try fixture.ownerReceipts(), [])
        XCTAssertEqual(try stagingFileIdentity(fixture.stableSource), identity)
        XCTAssertEqual(try Data(contentsOf: fixture.stableSource), fixture.original)
        try fixture.assertOriginalPreserved(); try await fixture.service.close()
    }

    func testRealOriginalV2ColdReplayNonAdmissionCannotEraseTheUnknownOriginalIntent() async throws {
        let handoff = StagingHandoffCapture()
        let fixture = try StagingFixture(observer: { try handoff.capture($0, payload: $1) })
        defer { fixture.cleanUp() }
        fixture.client.deferFirstNativeSend("import.local.persist.v2")
        do { _ = try await fixture.service.importBook(at: fixture.input); XCTFail("Original delivery is unknown") }
        catch ReaderLibraryError.operationPending(_) {}
        let journalURL = try fixture.onlyBusinessJournal()
        let originalJournal = try stagingObject(Data(contentsOf: journalURL))
        fixture.client.destroy()
        let (gate, reopened) = try fixture.reopen()
        defer { gate.destroy() }
        gate.beforeFirstSend("import.local.persist.v2") {
            let owner = try JSONDecoder().decode(ReaderImportStagingOwner.self, from: try XCTUnwrap(handoff.bytes))
            let payload = fixture.sources.appendingPathComponent(".staging/" + owner.stagedName)
            let writer = try FileHandle(forWritingTo: payload)
            defer { try? writer.close() }
            XCTAssertEqual(try writer.seekToEnd(), UInt64(fixture.original.count))
            try writer.write(contentsOf: Data([0])); try writer.synchronize()
        }
        let pending = try await reopened.recoverPendingImports()
        XCTAssertEqual(pending.count, 1); XCTAssertEqual(pending.first?.requiresReconciliation, true)
        let event = try XCTUnwrap(gate.originalTerminal("import.local.persist.v2"))
        XCTAssertEqual(event.requestId, try XCTUnwrap(gate.originalRequest("import.local.persist.v2")).requestID)
        XCTAssertEqual(event.type, "error"); XCTAssertEqual(try stagingErrorDetails(event)["localImportDisposition"] as? String, "nonAdmitted")
        XCTAssertEqual(try stagingErrorDetails(event)["reason"] as? String, "transportPreflight")
        let evidence = XCTAttachment(data: event.rawData, uniformTypeIdentifier: "public.json")
        evidence.name = "local-import-v2-cold-non-admission-terminal.private"; evidence.lifetime = .keepAlways; add(evidence)
        let after = try stagingObject(Data(contentsOf: journalURL))
        XCTAssertEqual(after["phase"] as? String, "v2PersistAwaiting")
        XCTAssertEqual(try stagingJSON(stagingBinding(after)), try stagingJSON(stagingBinding(originalJournal)))
        let state = try XCTUnwrap(after["localV2"] as? [String: Any])
        XCTAssertEqual(state["persistOutcomeWasUnknown"] as? Bool, true); XCTAssertNil(state["nonAdmission"])
        XCTAssertEqual(try fixture.ownerReceipts().count, 1); XCTAssertEqual(try fixture.stagePayloads().count, 1)
        XCTAssertEqual(gate.count("import.parse"), 0); XCTAssertEqual(gate.count("import.local.persist.v2"), 1)
        XCTAssertEqual(gate.count("import.local.settle.v2"), 0)
        try fixture.assertOriginalPreserved()
        // Teardown destroys only the private runtime; UNKNOWN is not business completion.
    }

    func testRealOriginalV2RejectedRollbackRemainsPendingWithoutStageRedispatch() async throws {
        let fault = StagingMetadataCapture(), sync = StagingDirectorySyncFault()
        let fixture = try StagingFixture(observer: { try sync.observe($0, url: $1) }, directorySync: { try sync.synchronize($0) })
        defer { fixture.cleanUp() }
        sync.failOnce(in: fixture.sources)
        fixture.client.beforeFirstSend("import.local.rollback.v2") { try fault.change(fixture) }
        do { _ = try await fixture.service.importBook(at: fixture.input); XCTFail("Original rejected rollback is unresolved") }
        catch ReaderLibraryError.operationPending(_) {}
        let original = try stagingReceipt(XCTUnwrap(fixture.client.originalTerminal("import.local.rollback.v2")), stage: "rollback")
        XCTAssertEqual(original["outcome"] as? String, "rejected")
        try fault.restore(fixture)
        let journalURL = try fixture.onlyBusinessJournal()
        let ownerNames = try fixture.ownerReceipts(), identity = try stagingFileIdentity(fixture.stableSource)
        let pending = try await fixture.service.recoverPendingImports()
        XCTAssertEqual(pending.count, 1); XCTAssertEqual(pending.first?.requiresReconciliation, true)
        XCTAssertEqual(try stagingStoredReceipt(stagingObject(Data(contentsOf: journalURL)), stage: "rollback"), try stagingJSON(original))
        XCTAssertEqual(fixture.client.count("import.local.rollback.v2"), 1)
        XCTAssertEqual(fixture.client.count("import.local.settle.v2"), 0)
        XCTAssertEqual(try fixture.ownerReceipts(), ownerNames)
        XCTAssertEqual(try stagingFileIdentity(fixture.stableSource), identity)
        XCTAssertEqual(try Data(contentsOf: fixture.stableSource), fixture.original)
        try fixture.assertOriginalPreserved()
    }

    func testRealOriginalV2ColdRejectedFinalizeKeepsOriginalNegativeAfterExactTOCRestore() async throws {
        let fault = StagingTOCCapture()
        let fixture = try StagingFixture()
        defer { fixture.cleanUp() }
        fixture.client.beforeFirstSend("import.local.finalize.v2") { try fault.change(fixture) }
        do { _ = try await fixture.service.importBook(at: fixture.input); XCTFail("Original finalize afterimage refusal remains unresolved") }
        catch ReaderLibraryError.operationPending(_) {}
        let original = try stagingReceipt(XCTUnwrap(fixture.client.originalTerminal("import.local.finalize.v2")), stage: "finalize")
        XCTAssertEqual(original["outcome"] as? String, "rejected")
        XCTAssertTrue(original["data"] is NSNull); XCTAssertNotNil(original["error"] as? [String: Any])
        try fault.restore(fixture) // Restore exact canonical TOC bytes before the cold query.
        let journalURL = try fixture.onlyBusinessJournal()
        let journal = try stagingObject(Data(contentsOf: journalURL))
        let identity = try stagingFileIdentity(fixture.stableSource), owners = try fixture.ownerReceipts()
        fixture.client.destroy()
        let (gate, reopened) = try fixture.reopen()
        defer { gate.destroy() }
        let pending = try await reopened.recoverPendingImports()
        XCTAssertEqual(pending.count, 1); XCTAssertEqual(pending.first?.requiresReconciliation, true)
        let after = try stagingObject(Data(contentsOf: journalURL))
        XCTAssertEqual(after["phase"] as? String, "v2FinalizeAwaiting")
        XCTAssertEqual(try stagingJSON(stagingBinding(after)), try stagingJSON(stagingBinding(journal)))
        XCTAssertEqual(try stagingStoredReceipt(after, stage: "finalize"), try stagingJSON(original))
        XCTAssertGreaterThan(gate.count("import.local.query.v2"), 0)
        for method in ["import.parse", "import.local.persist.v2", "import.local.publish.v2", "import.local.finalize.v2", "import.local.rollback.v2", "import.local.settle.v2"] { XCTAssertEqual(gate.count(method), 0) }
        XCTAssertEqual(try fixture.ownerReceipts(), owners)
        XCTAssertEqual(try stagingFileIdentity(fixture.stableSource), identity)
        XCTAssertEqual(try Data(contentsOf: fixture.stableSource), fixture.original)
        try fault.assertRestored(fixture); try fixture.assertOriginalPreserved()
    }

    func testRealOriginalV2MoveThenDirectorySyncFailureWaitsForOriginalRollbackAndProtectsPreexistingSameSHA() async throws {
        for preexisting in [false, true] {
            let fault = StagingDirectorySyncFault()
            let fixture = try StagingFixture(observer: { try fault.observe($0, url: $1) },
                directorySync: { try fault.synchronize($0) })
            defer { fixture.cleanUp() }
            let copy = try fixture.copyInput("actual-original-fsync-fault.txt")
            let hash = StagingFixture.sha(fixture.original)
            let stable = fixture.sources.appendingPathComponent(hash + ".source")
            if preexisting { try fixture.original.write(to: stable, options: .atomic) }
            let oldIdentity = preexisting ? try stagingFileIdentity(stable) : nil
            fault.failOnce(in: preexisting ? fixture.sources.appendingPathComponent(".staging") : fixture.sources)
            fixture.client.hold("import.local.rollback.v2", advanceObserverDeadline: true)
            do { _ = try await fixture.service.importBook(at: copy); XCTFail("The original rollback ACK is withheld") }
            catch ReaderLibraryError.operationPending(_) {}
            XCTAssertEqual(fault.failureCount, 1, "Fault is at commitSource's actual directory-sync boundary")
            let journalURL = try fixture.onlyBusinessJournal()
            let journalBytes = try Data(contentsOf: journalURL)
            let journal = try XCTUnwrap(JSONSerialization.jsonObject(with: journalBytes) as? [String: Any])
            let id = try XCTUnwrap(journal["id"] as? String)
            XCTAssertEqual(journal["phase"] as? String, "v2RollbackAwaiting")
            let sourceIdentity = try stagingFileIdentity(stable)
            let ownerName = try XCTUnwrap(try fixture.ownerReceipts().first)
            let ownerURL = fixture.sources.appendingPathComponent(".staging/.owners/" + ownerName)
            let owner = try JSONDecoder().decode(ReaderImportStagingOwner.self, from: Data(contentsOf: ownerURL))
            XCTAssertEqual(owner.transactionID, id)
            if preexisting {
                XCTAssertNil(owner.createdSource)
                XCTAssertEqual(sourceIdentity, oldIdentity)
                XCTAssertEqual(fault.registeredCount, 0)
            } else {
                let created = try XCTUnwrap(owner.createdSource)
                XCTAssertEqual(created.identity, sourceIdentity)
                XCTAssertEqual(created.name, stable.lastPathComponent)
                XCTAssertEqual(fault.registeredCount, 1, "Creation proof is published before failing directory synchronization")
            }
            let sent = try XCTUnwrap(fixture.client.originalRequest("import.local.rollback.v2"))
            let terminal = try XCTUnwrap(fixture.client.originalTerminal("import.local.rollback.v2"))
            XCTAssertEqual(terminal.requestId, sent.requestID)
            let result = try XCTUnwrap(terminal.data)
            let receipts = try XCTUnwrap(result["receipts"] as? [[String: Any]])
            let receipt = try XCTUnwrap(receipts.first { $0["stage"] as? String == "rollback" })
            XCTAssertEqual(receipt["outcome"] as? String, "applied")
            let rollback = try XCTUnwrap(receipt["data"] as? [String: Any])
            XCTAssertEqual(rollback["bookId"] as? String, "local:" + hash)
            XCTAssertEqual(rollback["transactionId"] as? String, id)
            XCTAssertEqual(try Data(contentsOf: stable), fixture.original)
            do { _ = try await fixture.service.recoverPendingImports(); XCTFail("Query must project the actual original rollback failure completion") }
            catch let completion as ReaderImportRollbackCompletion {
                XCTAssertEqual(completion.operationId, id)
                XCTAssertTrue(completion.originalFailure?.contains(NSPOSIXErrorDomain) == true, "The original sync failure is preserved")
            }
            fixture.client.release()
            do { let pending = try await fixture.service.recoverPendingImports(); XCTAssertTrue(pending.isEmpty) }
            XCTAssertEqual(fixture.client.count("import.local.rollback.v2"), 1)
            XCTAssertEqual(fixture.client.count("import.local.persist.v2"), 1)
            XCTAssertEqual(fixture.client.count("import.local.publish.v2"), 0)
            XCTAssertEqual(try fixture.stagePayloads(), [])
            XCTAssertEqual(try fixture.ownerReceipts(), [])
            XCTAssertEqual(try fixture.businessJournals(), [])
            if preexisting {
                XCTAssertEqual(try stagingFileIdentity(stable), oldIdentity)
                XCTAssertEqual(try Data(contentsOf: stable), fixture.original)
            } else { XCTAssertFalse(FileManager.default.fileExists(atPath: stable.path)) }
            XCTAssertEqual(try Data(contentsOf: copy), fixture.original)
            try fixture.assertOriginalPreserved()
            try await fixture.service.close()
        }
    }

    func testRealOriginalHandoffObserverIOFailureBeforePersistSendRetiresOnlyThisUndispatchedIntent() async throws {
        let capture = StagingHandoffCapture()
        let fixture = try StagingFixture(observer: { point, payload in
            try capture.capture(point, payload: payload)
            if point == .handedOff { throw NSError(domain: NSPOSIXErrorDomain, code: Int(EIO)) }
        })
        defer { fixture.cleanUp() }
        let copy = try fixture.copyInput("actual-original-handoff-io-fault.txt")
        do { _ = try await fixture.service.importBook(at: copy); XCTFail("The durable handoff observer injects the exact pre-send failure") }
        catch let error as NSError { XCTAssertEqual(error.domain, NSPOSIXErrorDomain); XCTAssertEqual(error.code, Int(EIO)) }
        let owner = try JSONDecoder().decode(ReaderImportStagingOwner.self, from: try XCTUnwrap(capture.bytes))
        XCTAssertEqual(owner.phase, .handedOff, "Production persisted the resource handoff before this observer fault")
        XCTAssertEqual(fixture.client.count("import.parse"), 1)
        XCTAssertEqual(fixture.client.count("import.local.persist.v2"), 0)
        XCTAssertEqual(fixture.client.count("import.local.rollback.v2"), 0)
        XCTAssertEqual(fixture.client.count("import.local.publish.v2"), 0)
        XCTAssertEqual(try fixture.stagePayloads(), [])
        XCTAssertEqual(try fixture.ownerReceipts(), [])
        XCTAssertEqual(try fixture.businessJournals(), [])
        let pending = try await fixture.service.recoverPendingImports()
        XCTAssertTrue(pending.isEmpty, "This proven pre-send failure cannot become a permanent unknown operation")
        XCTAssertEqual(fixture.client.count("import.local.persist.v2"), 0)
        XCTAssertEqual(try Data(contentsOf: copy), fixture.original)
        try fixture.assertOriginalPreserved()
        try await fixture.service.close()
    }

    func testActualTaskCancellationBeforeFirstCopiedByteReleasesOwnedStageLeaseAndBothFDs() async throws {
        try await verifyCancellationBeforeFirstCopiedByte(original: .xianzi)
    }

    func testGutenbergCancellationBeforeFirstCopiedByteReleasesOwnedStageLeaseAndBothFDs() async throws {
        try await verifyCancellationBeforeFirstCopiedByte(original: .gutenberg)
    }

    func verifyCancellationBeforeFirstCopiedByte(original: StagingFixture.Original) async throws {
        let reached = expectation(description: "Actual durable owner and payload inode exist before byte one")
        let gate = StagingCopyCancellationGate(reached: { reached.fulfill() })
        let fixture = try StagingFixture(original: original, observer: { try gate.observe($0, url: $1) })
        defer { gate.release(); fixture.cleanUp() }
        let copy = try fixture.copyInput("actual-original-task-cancellation.txt")
        let importing = Task { try await fixture.service.importBook(at: copy) }
        await fulfillment(of: [reached], timeout: 30)
        guard gate.didReach else {
            importing.cancel(); gate.release(); _ = try? await importing.value
            throw StagingTestFailure.missingOriginalTerminal
        }
        importing.cancel() // This is the tested action, not teardown cleanup.
        gate.release()
        do { _ = try await importing.value; XCTFail("Actual Task.cancel must be observed before copying any byte") }
        catch is CancellationError {}
        XCTAssertEqual(gate.firstChunkCount, 0)
        XCTAssertEqual(gate.closedSourceResults, [true], "Observer reports the actual Darwin.close return")
        XCTAssertEqual(gate.closedPayloadResults, [true])
        XCTAssertEqual(try fixture.stagePayloads(), [])
        XCTAssertEqual(try fixture.ownerReceipts(), [])
        let nextLease = try ReaderImportStagingLease(stagingURL: fixture.sources.appendingPathComponent(".staging"))
        nextLease.release()
        let recovered = try await fixture.service.recoverPendingImports()
        XCTAssertTrue(recovered.isEmpty, "The actor's active-import reservation is released too")
        XCTAssertEqual(fixture.client.count("import.parse"), 0)
        XCTAssertEqual(fixture.client.count("import.local.persist.v2"), 0)
        XCTAssertEqual(fixture.client.count("import.local.publish.v2"), 0)
        XCTAssertEqual(try Data(contentsOf: copy), fixture.original)
        try fixture.assertOriginalPreserved()
        try await fixture.service.close()
    }

    func testRealOriginalLateV2PublishACKKeepsSourceOwnershipUntilTheOriginalFinalize() async throws {
        let fixture = try StagingFixture()
        defer { fixture.cleanUp() }
        fixture.client.hold("import.local.publish.v2", advanceObserverDeadline: true)
        do { _ = try await fixture.service.importBook(at: fixture.input); XCTFail("Original publish envelope is held") }
        catch ReaderLibraryError.operationPending(_) {}
        let journalURL = try fixture.onlyBusinessJournal()
        let journal = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: journalURL)) as? [String: Any])
        XCTAssertEqual(journal["phase"] as? String, "v2PublishAwaiting")
        let stable = fixture.sources.appendingPathComponent(StagingFixture.sha(fixture.original) + ".source")
        let identity = try stagingFileIdentity(stable)
        do { let pending = try await fixture.service.recoverPendingImports(); XCTAssertTrue(pending.isEmpty) }
        XCTAssertEqual(fixture.client.count("import.local.publish.v2"), 1)
        XCTAssertEqual(fixture.client.count("import.local.finalize.v2"), 1)
        XCTAssertEqual(try fixture.businessJournals(), [])
        fixture.client.release()
        do { let pending = try await fixture.service.recoverPendingImports(); XCTAssertTrue(pending.isEmpty) }
        XCTAssertEqual(fixture.client.count("import.local.publish.v2"), 1)
        XCTAssertEqual(fixture.client.count("import.local.rollback.v2"), 0)
        XCTAssertEqual(try stagingFileIdentity(stable), identity)
        XCTAssertEqual(try Data(contentsOf: stable), fixture.original)
        XCTAssertEqual(try fixture.ownerReceipts(), [])
        try fixture.assertOriginalPreserved(); try await fixture.service.close()
    }

    func testLegacyRealOriginalColdShelfAwaitingKeepsUnknownOutcomeWithoutRedispatch() async throws {
        let fixture = try StagingFixture()
        defer { fixture.cleanUp() }
        fixture.client.hold("bookshelf.add", advanceObserverDeadline: true)
        do { _ = try await fixture.produceLegacyShelfAwaiting(); XCTFail("Original shelf ACK is held") }
        catch ReaderLibraryError.operationPending(_) {}
        XCTAssertEqual(try fixture.client.originalTerminal("bookshelf.add")?.type, "result")
        let journalURL = try fixture.onlyBusinessJournal()
        let journalBytes = try Data(contentsOf: journalURL)
        let journal = try XCTUnwrap(JSONSerialization.jsonObject(with: journalBytes) as? [String: Any])
        XCTAssertEqual(journal["phase"] as? String, "shelfAwaiting")
        let originalPending = try await fixture.service.pendingImports()
        XCTAssertEqual(originalPending.count, 1)
        XCTAssertEqual(originalPending.first?.requiresReconciliation, true)
        let stable = fixture.sources.appendingPathComponent(StagingFixture.sha(fixture.original) + ".source")
        let stableIdentity = try stagingFileIdentity(stable)
        let ownerNames = try fixture.ownerReceipts()
        XCTAssertEqual(ownerNames.count, 1)
        let ownerURL = fixture.sources.appendingPathComponent(".staging/.owners")
            .appendingPathComponent(try XCTUnwrap(ownerNames.first))
        let ownerBytes = try Data(contentsOf: ownerURL)
        let ownerIdentity = try stagingFileIdentity(ownerURL)

        // Lose only this private process's in-memory original reply. Reopen the
        // same real Core storage and retained source, never a fabricated record.
        fixture.client.destroy()
        let core = fixture.root.appendingPathComponent("Core")
        let reopenedClient = try StagingCoreGate(storage: core)
        defer { reopenedClient.destroy() }
        let reopened = try ReaderLibraryService(storageURL: core, sourceURL: fixture.sources,
            client: reopenedClient, timing: reopenedClient.timing)
        let remaining = try await reopened.recoverPendingImports()
        XCTAssertEqual(remaining, originalPending)
        for method in ["bookshelf.add", "import.persist", "import.rollback", "import.finalize"] {
            XCTAssertEqual(reopenedClient.count(method), 0, "Cold recovery cannot dispatch \(method) to resolve an unknown shelf ACK")
        }
        XCTAssertEqual(try Data(contentsOf: journalURL), journalBytes)
        XCTAssertEqual(try stagingFileIdentity(stable), stableIdentity)
        XCTAssertEqual(try Data(contentsOf: stable), fixture.original)
        XCTAssertEqual(try fixture.ownerReceipts(), ownerNames)
        XCTAssertEqual(try Data(contentsOf: ownerURL), ownerBytes)
        XCTAssertEqual(try stagingFileIdentity(ownerURL), ownerIdentity)
        try fixture.assertOriginalPreserved()
        try await reopened.close()
    }

    func testRealOriginalLateV2FinalizeACKRetiresOnlyOwnerAndKeepsTheReadableSource() async throws {
        let fixture = try StagingFixture()
        defer { fixture.cleanUp() }
        fixture.client.hold("import.local.finalize.v2", advanceObserverDeadline: true)
        let result = try await fixture.service.importBook(at: fixture.input)
        XCTAssertTrue(result.finalizationPending)
        let stable = try await fixture.service.retainedSourceURL(for: result.book)
        let identity = try stagingFileIdentity(stable)
        let journal = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: fixture.onlyBusinessJournal())) as? [String: Any])
        XCTAssertEqual(journal["phase"] as? String, "v2FinalizeAwaiting")
        do { let pending = try await fixture.service.recoverPendingImports(); XCTAssertTrue(pending.isEmpty) }
        XCTAssertEqual(fixture.client.count("import.local.finalize.v2"), 1)
        XCTAssertEqual(fixture.client.count("import.local.settle.v2"), 1)
        fixture.client.release()
        do { let pending = try await fixture.service.recoverPendingImports(); XCTAssertTrue(pending.isEmpty) }
        XCTAssertEqual(fixture.client.count("import.local.finalize.v2"), 1)
        XCTAssertEqual(try stagingFileIdentity(stable), identity)
        XCTAssertEqual(try Data(contentsOf: stable), fixture.original)
        XCTAssertEqual(try fixture.ownerReceipts(), [])
        try fixture.assertOriginalPreserved(); try await fixture.service.close()
    }

    func testRealOriginalLiveImportLeaseBlocksAnotherActorRecoveryUntilTheReadFinishes() async throws {
        let fixture = try StagingFixture()
        defer { fixture.cleanUp() }
        fixture.client.hold("import.parse", advanceObserverDeadline: false)
        let held = expectation(description: "Real Core parse terminal reached the original owner")
        fixture.client.onHeld = { held.fulfill() }
        let importing = Task { try await fixture.service.importBook(at: fixture.input) }
        defer { fixture.client.release() }
        await fulfillment(of: [held], timeout: 30)
        do {
            guard fixture.client.hasHeldTerminal else { throw StagingTestFailure.missingOriginalTerminal }
            let otherCore = fixture.root.appendingPathComponent("OtherCore")
            let otherGate = try StagingCoreGate(storage: otherCore)
            defer { otherGate.destroy() }
            // Separate Core storage: this tests the common resource lease without
            // opening a second runtime against the first runtime's database.
            let other = try ReaderLibraryService(storageURL: otherCore, sourceURL: fixture.sources, client: otherGate, timing: otherGate.timing)
            let names = try fixture.stagePayloads()
            XCTAssertEqual(names.count, 1)
            let name = try XCTUnwrap(names.first)
            let payload = fixture.sources.appendingPathComponent(".staging/" + name)
            let before = try Data(contentsOf: payload)
            do { _ = try await other.recoverPendingImports(); XCTFail("The live process owns the lease across await") }
            catch ReaderLibraryError.busy {}
            XCTAssertEqual(try Data(contentsOf: payload), before)
            XCTAssertEqual(otherGate.count("import.parse"), 0)
            XCTAssertEqual(otherGate.count("import.local.persist.v2"), 0)
            fixture.client.release()
            let imported = try await importing.value
            let retained = try await fixture.service.retainedSourceURL(for: imported.book)
            XCTAssertEqual(try Data(contentsOf: retained), fixture.original)
            try fixture.assertOriginalPreserved()
            try await other.close()
            try await fixture.service.close()
        } catch {
            fixture.client.release()
            importing.cancel()
            _ = try? await importing.value // Do not destroy the client under an in-flight test task.
            throw error
        }
    }

    func testMalformedOriginalBusinessJournalPreventsOwnedStageRetirementAndAnyReplay() async throws {
        let snapshot = StagingCrashSnapshot(point: .payloadBound)
        let fixture = try StagingFixture(observer: { try snapshot.capture($0, payload: $1) })
        defer { fixture.cleanUp(); snapshot.cleanUp() }
        do { _ = try await fixture.service.importBook(at: fixture.input); XCTFail("Capture the actual owned precommit stage") }
        catch StagingCrashSnapshot.Captured.stop {}
        let sourceRoot = try XCTUnwrap(snapshot.sources)
        let receipt = try XCTUnwrap(snapshot.receipt)
        let payload = try XCTUnwrap(snapshot.payload)
        let receiptBefore = try Data(contentsOf: receipt)
        let payloadBefore = try Data(contentsOf: payload)
        let operations = sourceRoot.appendingPathComponent(".operations")
        try FileManager.default.createDirectory(at: operations, withIntermediateDirectories: true)
        let journal = operations.appendingPathComponent("legacy-unknown.json")
        let originalJournalBytes = Data("{incomplete original journal".utf8)
        try originalJournalBytes.write(to: journal)
        let core = fixture.root.appendingPathComponent("MalformedJournalRecoveryCore")
        let gate = try StagingCoreGate(storage: core)
        defer { gate.destroy() }
        let service = try ReaderLibraryService(storageURL: core, sourceURL: sourceRoot, client: gate, timing: gate.timing)
        do { _ = try await service.recoverPendingImports(); XCTFail("An unreadable original journal is never absence of ownership") }
        catch is DecodingError {}
        XCTAssertEqual(try Data(contentsOf: receipt), receiptBefore)
        XCTAssertEqual(try Data(contentsOf: payload), payloadBefore)
        XCTAssertEqual(try Data(contentsOf: journal), originalJournalBytes)
        XCTAssertEqual(gate.count("import.parse"), 0)
        XCTAssertEqual(gate.count("import.local.persist.v2"), 0)
        try fixture.assertOriginalPreserved()
        // close() also consults original journals; direct fixture-client destroy
        // is test teardown, never a claim that the business owner was resolved.
    }

    func testRecoveryPreservesLegacyBareStagingMalformedOwnersAndUnboundPayloadIdentity() async throws {
        let snapshot = StagingCrashSnapshot(point: .payloadBound)
        let fixture = try StagingFixture(observer: { try snapshot.capture($0, payload: $1) })
        defer { fixture.cleanUp(); snapshot.cleanUp() }
        do { _ = try await fixture.service.importBook(at: fixture.input); XCTFail("Capture an actual empty bound payload") }
        catch StagingCrashSnapshot.Captured.stop {}
        let sourceRoot = try XCTUnwrap(snapshot.sources)
        let ownerURL = try XCTUnwrap(snapshot.receipt)
        let payload = try XCTUnwrap(snapshot.payload)
        let actualOwner = try Data(contentsOf: ownerURL)
        var unbound = try XCTUnwrap(JSONSerialization.jsonObject(with: actualOwner) as? [String: Any])
        unbound.removeValue(forKey: "payloadIdentity") // Crash in create-before-binding gap must be conservative.
        try JSONSerialization.data(withJSONObject: unbound).write(to: ownerURL, options: .atomic)
        let owners = ownerURL.deletingLastPathComponent()
        let malformed = owners.appendingPathComponent(UUID().uuidString.lowercased() + ".json")
        let malformedBytes = Data("{not a receipt".utf8)
        try malformedBytes.write(to: malformed)
        var unknownVersion = unbound
        let unknownID = UUID().uuidString.lowercased()
        unknownVersion["id"] = unknownID
        unknownVersion["stagedName"] = "../must-not-traverse.source"
        unknownVersion["version"] = 99
        let unknown = owners.appendingPathComponent(unknownID + ".json")
        let unknownBytes = try JSONSerialization.data(withJSONObject: unknownVersion)
        try unknownBytes.write(to: unknown)
        let linked = owners.appendingPathComponent(UUID().uuidString.lowercased() + ".json")
        try FileManager.default.createSymbolicLink(at: linked, withDestinationURL: fixture.input)
        let legacy = sourceRoot.appendingPathComponent(".staging/legacy-no-owner.source")
        try fixture.original.write(to: legacy)
        let gate = try StagingCoreGate(storage: fixture.root.appendingPathComponent("UnknownRecoveryCore"))
        defer { gate.destroy() }
        let service = try ReaderLibraryService(storageURL: fixture.root.appendingPathComponent("UnknownRecoveryCore"),
            sourceURL: sourceRoot, client: gate, timing: gate.timing)
        _ = try await service.recoverPendingImports()
        XCTAssertTrue(FileManager.default.fileExists(atPath: payload.path))
        XCTAssertEqual(try Data(contentsOf: legacy), fixture.original)
        XCTAssertEqual(try Data(contentsOf: malformed), malformedBytes)
        XCTAssertEqual(try Data(contentsOf: unknown), unknownBytes)
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: linked.path), fixture.input.path)
        XCTAssertEqual(gate.count("import.parse"), 0)
        XCTAssertEqual(gate.count("import.local.persist.v2"), 0)
        try fixture.assertOriginalPreserved()
        try await service.close()
        try await fixture.service.close()
    }
}
