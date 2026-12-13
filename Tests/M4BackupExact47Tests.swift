import Foundation
import ReaderCoreBridge
@testable import ReaderHost
import XCTest
@testable import ReaderApp

private struct M4Exact47SuccessCheckpoint: Codable {
    let writerPID: Int32
    let rootName: String
    let bookId: String
    let missingOriginalBookId: String
    let derivedSourceId: String
    let derivedGroupName: String
    let originalSHA256: String
    let originalByteLength: Int64
    let operationId: String
    let rollbackBackupId: String
    let rollbackSha256: String
    let originalState: M4BackupTests.LibrarySnapshot
    let restoredState: M4BackupTests.LibrarySnapshot
}

private struct M4Exact47RollbackCheckpoint: Codable {
    let writerPID: Int32
    let rootName: String
    let originalState: M4BackupTests.LibrarySnapshot
}

private struct M4Exact47LostAckCheckpoint: Codable {
    let writerPID: Int32
    let rootName: String
    let operationId: String
    let packageSha256: String
    let bookId: String
    let original: M4LocalBookOriginalData
}

private struct M4Exact47RejectedCheckpoint: Codable {
    let writerPID: Int32
    let rootName: String
    let originalState: M4BackupTests.LibrarySnapshot
    let originalError: String
}

@MainActor
extension M4BackupTests {
    @objc func test10ExactLibrary47RestoreCompletesFourStages() async throws {
        let checkpointURL = try exactCheckpointURL("M4-exact47-success.json")
        try? FileManager.default.removeItem(at: checkpointURL)

        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("library", isDirectory: true)
        )
        try requireExactLibrary(donor)
        let derivedGroupName = "Derived Alpha"
        let derivedSourceId = try await importDerivedGroupSource(
            donor.runtime, groupName: derivedGroupName
        )
        let source = try fixture("local-reading", "txt")
        let imported = try await importFixture(
            source, runtime: donor.runtime, root: donorRoot
        )
        _ = try await seedProgress(
            donor.runtime, bookId: imported.bookId, chapterOffset: 17
        )
        let missingOriginalBookId = try await addDescriptorlessLocalBook(
            donor.runtime
        )
        let password = "M4 exact47 success password"
        let exported = try await M4BackupService(
            dataDirectory: donor.dataDirectory, runtime: donor.runtime
        ).export(password: password)
        XCTAssertEqual(exported.localOriginals.count, 2)
        XCTAssertEqual(
            exported.localOriginals.first {
                $0.bookId == imported.bookId
            }?.state,
            .verified
        )
        XCTAssertEqual(
            exported.localOriginals.first {
                $0.bookId == missingOriginalBookId
            }?.state,
            .missingDescriptor
        )

        let targetRoot = try isolatedRoot()
        let targetDirectory = targetRoot.appendingPathComponent(
            "library", isDirectory: true
        )
        let target = try await LibraryHost.open(directory: targetDirectory)
        try requireExactLibrary(target)
        let targetSource = try fixture("m1-window", "epub")
        let targetBook = try await importFixture(
            targetSource, runtime: target.runtime, root: targetRoot
        )
        _ = try await seedProgress(
            target.runtime, bookId: targetBook.bookId, chapterOffset: 29
        )
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )
        let originalState = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )

        let inspection = try await service.inspect(
            package: exported.file, password: password
        )
        XCTAssertEqual(inspection.counts.books, 1)
        XCTAssertEqual(inspection.counts.shelfEntries, 2)
        XCTAssertEqual(inspection.counts.groups, 0)
        do {
            _ = try await service.inspect(
                package: exported.file, password: "wrong password"
            )
            XCTFail("Exact47 inspection accepted the wrong password")
        } catch {}
        let afterWrongPassword = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        XCTAssertEqual(afterWrongPassword, originalState)
        let pendingAfterWrongPassword = try await service.pendingJournal()
        XCTAssertNil(pendingAfterWrongPassword)
        XCTAssertEqual(try backupFiles(target.dataDirectory), [])

        let corrupt = try corruptPackage(exported.file, in: targetRoot)
        do {
            _ = try await service.inspect(package: corrupt, password: password)
            XCTFail("Exact47 inspection accepted a corrupt package")
        } catch {}
        let afterCorruption = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        XCTAssertEqual(afterCorruption, originalState)

        let receipt = try await service.restore(
            package: exported.file,
            password: password,
            originals: [.init(bookId: imported.bookId, file: source)]
        )
        XCTAssertTrue(receipt.operationId.hasPrefix("quarantined-v1-"))
        XCTAssertEqual(receipt.status, .committedCurrent)
        XCTAssertEqual(receipt.finalizedResourceCount, 1)
        XCTAssertEqual(receipt.unavailableResourceCount, 1)
        let receiptStatuses = Dictionary(
            uniqueKeysWithValues: receipt.resources.map {
                ($0.bookId, $0.status)
            }
        )
        XCTAssertEqual(receiptStatuses[imported.bookId], .finalized)
        XCTAssertEqual(
            receiptStatuses[missingOriginalBookId], .missingDescriptor
        )
        let rollbackBackupId = try XCTUnwrap(receipt.rollbackBackupId)
        XCTAssertEqual(rollbackBackupId.count, 32)

        let journalValue = try await service.readJournal()
        let journal = try XCTUnwrap(journalValue)
        XCTAssertEqual(journal.operationId, receipt.operationId)
        XCTAssertEqual(journal.parentPhase, .committedCurrent)
        XCTAssertFalse(journal.requiresResume)
        let journalResources = Dictionary(
            uniqueKeysWithValues: journal.resources.map {
                ($0.bookId, $0)
            }
        )
        XCTAssertEqual(journalResources[imported.bookId]?.phase, .finalized)
        XCTAssertEqual(
            journalResources[missingOriginalBookId]?.phase, .unavailable
        )
        XCTAssertEqual(
            journalResources[missingOriginalBookId]?.unavailableReason,
            .missingDescriptor
        )
        let pendingAfterSuccess = try await service.pendingJournal()
        XCTAssertNil(pendingAfterSuccess)
        XCTAssertGreaterThanOrEqual(
            try backupFiles(target.dataDirectory).count, 1
        )

        let restoredState = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        let restoredShelf = try await shelfIDs(target)
        XCTAssertEqual(
            Set(restoredShelf),
            Set(["local:\(imported.bookId)", "local:\(missingOriginalBookId)"])
        )
        let original = try XCTUnwrap(
            restoredState.originals.first {
                $0.key == "local:\(imported.bookId)"
            }
        )
        XCTAssertEqual(original.descriptorSHA256, try hash(source))
        XCTAssertEqual(original.physicalSHA256, try hash(source))
        XCTAssertEqual(
            original.physicalByteLength,
            Int64(try Data(contentsOf: source).count)
        )
        let progressKey = progressKey(bookId: imported.bookId)
        XCTAssertNil(restoredState.progress[progressKey])
        let pending = try XCTUnwrap(restoredState.pendingRestores[progressKey])
        XCTAssertTrue(pending.currentProgressUnverified)
        XCTAssertEqual(pending.progressEntries, 1)
        XCTAssertEqual(pending.archiveIds.count, 1)
        let missingOriginal = try XCTUnwrap(
            restoredState.originals.first {
                $0.key == "local:\(missingOriginalBookId)"
            }
        )
        XCTAssertNil(missingOriginal.descriptorSHA256)
        XCTAssertNil(missingOriginal.physicalSHA256)

        let resourceOriginal = try XCTUnwrap(
            inspectionOriginal(
                inspection, bookId: imported.bookId
            )
        )
        let binding = try M4ResourceRestoreWire.binding(
            parentOperationId: receipt.operationId,
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            bookId: imported.bookId,
            original: resourceOriginal
        )
        let status = try await target.runtime.request(
            ReaderM4.libraryResourceRestoreStatus, .init(binding: binding)
        ).value
        XCTAssertEqual(status.status, .finalized)
        XCTAssertEqual(status.parentStatus, "current")
        let restoredCatalog = try await target.runtime.request(
            ReaderM2.sourceGroupCatalog, M2SourceGroupCatalogParams()
        ).value
        XCTAssertEqual(restoredCatalog.groups.map(\.name), [derivedGroupName])
        XCTAssertEqual(
            restoredCatalog.memberships.map(\.sourceId), [derivedSourceId]
        )

        let checkpoint = M4Exact47SuccessCheckpoint(
            writerPID: ProcessInfo.processInfo.processIdentifier,
            rootName: targetRoot.lastPathComponent,
            bookId: imported.bookId,
            missingOriginalBookId: missingOriginalBookId,
            derivedSourceId: derivedSourceId,
            derivedGroupName: derivedGroupName,
            originalSHA256: original.physicalSHA256 ?? "-",
            originalByteLength: original.physicalByteLength ?? -1,
            operationId: receipt.operationId,
            rollbackBackupId: rollbackBackupId,
            rollbackSha256: journal.rollbackSha256,
            originalState: originalState,
            restoredState: restoredState
        )
        try writeCheckpoint(checkpoint, to: checkpointURL)
        print(
            "M4_EXACT47_WRITE pid=\(checkpoint.writerPID) "
                + "op=\(receipt.operationId) status=\(receipt.status.rawValue) "
                + "resources=2 finalized=1 missingOriginal=1 "
                + "groups=1 "
                + "layout=reader-sqlite-50-remote"
        )
        await donor.runtime.close()
        await target.runtime.close()
    }

    @objc func test11ExactLibrary47IndependentColdReadback() async throws {
        let checkpointURL = try exactCheckpointURL("M4-exact47-success.json")
        let checkpoint: M4Exact47SuccessCheckpoint = try readCheckpoint(
            from: checkpointURL
        )
        let currentPID = ProcessInfo.processInfo.processIdentifier
        XCTAssertNotEqual(currentPID, checkpoint.writerPID)
        let targetDirectory = try testSupportDirectory
            .appendingPathComponent(checkpoint.rootName, isDirectory: true)
            .appendingPathComponent("library", isDirectory: true)
        let target = try await LibraryHost.open(directory: targetDirectory)
        try requireExactLibrary(target)
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )
        let state = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        XCTAssertEqual(state, checkpoint.restoredState)
        let coldShelf = try await shelfIDs(target)
        XCTAssertEqual(
            Set(coldShelf),
            Set([
                "local:\(checkpoint.bookId)",
                "local:\(checkpoint.missingOriginalBookId)",
            ])
        )
        let original = try XCTUnwrap(
            state.originals.first {
                $0.key == "local:\(checkpoint.bookId)"
            }
        )
        XCTAssertEqual(original.physicalSHA256, checkpoint.originalSHA256)
        XCTAssertEqual(
            original.physicalByteLength, checkpoint.originalByteLength
        )
        let journalValue = try await service.readJournal()
        let journal = try XCTUnwrap(journalValue)
        XCTAssertEqual(journal.operationId, checkpoint.operationId)
        XCTAssertEqual(journal.parentPhase, .committedCurrent)
        let journalPhases = Dictionary(
            uniqueKeysWithValues: journal.resources.map {
                ($0.bookId, $0.phase)
            }
        )
        XCTAssertEqual(journalPhases[checkpoint.bookId], .finalized)
        XCTAssertEqual(
            journalPhases[checkpoint.missingOriginalBookId], .unavailable
        )
        XCTAssertFalse(journal.requiresResume)
        let pending = try await service.pendingJournal()
        XCTAssertNil(pending)
        let catalog = try await target.runtime.request(
            ReaderM2.sourceGroupCatalog, M2SourceGroupCatalogParams()
        ).value
        XCTAssertEqual(catalog.groups.map(\.name), [checkpoint.derivedGroupName])
        XCTAssertEqual(
            catalog.memberships.map(\.sourceId), [checkpoint.derivedSourceId]
        )
        print(
            "M4_EXACT47_COLD writerPID=\(checkpoint.writerPID) "
                + "readerPID=\(currentPID) status=committedCurrent "
                + "journal=finalized original=\(checkpoint.originalSHA256) "
                + "groups=1"
        )
        await target.runtime.close()
    }

    @objc func test12ExactLibrary47PhysicalRollbackWriter() async throws {
        let checkpointURL = try exactCheckpointURL("M4-exact47-rollback.json")
        try? FileManager.default.removeItem(at: checkpointURL)

        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("library", isDirectory: true)
        )
        try requireExactLibrary(donor)
        let source = try fixture("local-reading", "txt")
        let imported = try await importFixture(
            source, runtime: donor.runtime, root: donorRoot
        )
        _ = try await seedProgress(
            donor.runtime, bookId: imported.bookId, chapterOffset: 23
        )
        let password = "M4 exact47 rollback password"
        let exported = try await M4BackupService(
            dataDirectory: donor.dataDirectory, runtime: donor.runtime
        ).export(password: password)

        let targetRoot = try isolatedRoot()
        let target = try await LibraryHost.open(
            directory: targetRoot.appendingPathComponent("library", isDirectory: true)
        )
        try requireExactLibrary(target)
        let targetSource = try fixture("m1-window", "epub")
        let targetBook = try await importFixture(
            targetSource, runtime: target.runtime, root: targetRoot
        )
        _ = try await seedProgress(
            target.runtime, bookId: targetBook.bookId, chapterOffset: 37
        )
        let originalState = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        let backup = try await target.runtime.request(
            ReaderM4.runtimeStorageBackupCreate,
            M4RuntimeStorageBackupCreateParams()
        ).value
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )
        let receipt = try await service.restore(
            package: exported.file,
            password: password,
            originals: [.init(bookId: imported.bookId, file: source)]
        )
        XCTAssertEqual(receipt.status, .committedCurrent)
        let restoredShelf = try await shelfIDs(target)
        XCTAssertEqual(restoredShelf, ["local:\(imported.bookId)"])

        let restored = try await target.runtime.request(
            ReaderM4.runtimeStorageBackupRestore,
            .init(backupId: backup.backupId, expectedSha256: backup.sha256)
        ).value
        try M4PhysicalRollbackValidation.requireSuccess(
            restored, backupId: backup.backupId,
            expectedSha256: backup.sha256
        )
        XCTAssertTrue(restored.restored)
        let rolledBackState = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        XCTAssertEqual(rolledBackState, originalState)
        let rolledBackShelf = try await shelfIDs(target)
        XCTAssertEqual(rolledBackShelf, ["local:\(targetBook.bookId)"])
        let pending = try await service.pendingJournal()
        XCTAssertNil(pending)

        let checkpoint = M4Exact47RollbackCheckpoint(
            writerPID: ProcessInfo.processInfo.processIdentifier,
            rootName: targetRoot.lastPathComponent,
            originalState: originalState
        )
        try writeCheckpoint(checkpoint, to: checkpointURL)
        print(
            "M4_EXACT47_ROLLBACK_WRITE pid=\(checkpoint.writerPID) "
                + "backup=\(M4BackupService.isSHA256(backup.sha256)) "
                + "restored=\(restored.restored) journal=closed")
        await donor.runtime.close()
        await target.runtime.close()
    }

    @objc func test13ExactLibrary47RollbackColdOriginalReadback() async throws {
        let checkpointURL = try exactCheckpointURL("M4-exact47-rollback.json")
        let checkpoint: M4Exact47RollbackCheckpoint = try readCheckpoint(
            from: checkpointURL
        )
        let currentPID = ProcessInfo.processInfo.processIdentifier
        XCTAssertNotEqual(currentPID, checkpoint.writerPID)
        let targetDirectory = try testSupportDirectory
            .appendingPathComponent(checkpoint.rootName, isDirectory: true)
            .appendingPathComponent("library", isDirectory: true)
        let target = try await LibraryHost.open(directory: targetDirectory)
        try requireExactLibrary(target)
        let state = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        XCTAssertEqual(state, checkpoint.originalState)
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )
        let pending = try await service.pendingJournal()
        XCTAssertNil(pending)
        let journalValue = try await service.readJournal()
        let journal = try XCTUnwrap(journalValue)
        XCTAssertEqual(journal.parentPhase, .committedCurrent)
        XCTAssertFalse(journal.requiresResume)
        print(
            "M4_EXACT47_ROLLBACK_COLD writerPID=\(checkpoint.writerPID) "
                + "readerPID=\(currentPID) shelf=original progress=original "
                + "physicalOriginal=original")
        await target.runtime.close()
    }

    @objc func test14ExactLibrary47LostAckWriterCheckpoint() async throws {
        let checkpointURL = try exactCheckpointURL("M4-exact47-lostack.json")
        try? FileManager.default.removeItem(at: checkpointURL)

        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("library", isDirectory: true)
        )
        try requireExactLibrary(donor)
        let source = try fixture("local-reading", "txt")
        let imported = try await importFixture(
            source, runtime: donor.runtime, root: donorRoot
        )
        _ = try await seedProgress(
            donor.runtime, bookId: imported.bookId, chapterOffset: 19
        )
        let password = "M4 exact47 lost ACK password"
        let exported = try await M4BackupService(
            dataDirectory: donor.dataDirectory, runtime: donor.runtime
        ).export(password: password)

        let targetRoot = try isolatedRoot()
        let targetDirectory = targetRoot.appendingPathComponent(
            "library", isDirectory: true
        )
        let target = try await LibraryHost.open(directory: targetDirectory)
        try requireExactLibrary(target)
        let targetSource = try fixture("m1-window", "epub")
        _ = try await importFixture(
            targetSource, runtime: target.runtime, root: targetRoot
        )
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )
        let inspection = try await service.inspect(
            package: exported.file, password: password
        )
        let prepared = try await service.prepareResources(
            inspection: inspection,
            supplied: [.init(bookId: imported.bookId, file: source)]
        )
        let pendingResource = try XCTUnwrap(prepared.first)
        let original = try XCTUnwrap(pendingResource.original)
        XCTAssertEqual(pendingResource.phase, .pending)

        let rollback = try await target.runtime.request(
            ReaderM4.runtimeStorageBackupCreate,
            M4RuntimeStorageBackupCreateParams()
        ).value
        let operationId = "quarantined-v1-\(UUID().uuidString.lowercased())"
        let applied = try await directApply(
            package: exported.file,
            password: password,
            packageSha256: exported.packageSha256,
            operationId: operationId,
            runtime: target.runtime,
            quarantineRestoredRules: true
        )
        XCTAssertEqual(applied.status, .committedCurrent)
        try cachePackage(
            exported.file,
            sha256: exported.packageSha256,
            in: target.dataDirectory
        )
        let journal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: operationId,
            packageSha256: exported.packageSha256,
            bundleSha256: exported.packageSha256,
            rollbackBackupId: rollback.backupId,
            rollbackSha256: rollback.sha256,
            quarantineRestoredRules: true,
            parentPhase: .prepared,
            failure: nil,
            resources: [pendingResource]
        )
        try await service.writeJournal(journal)
        let stateBeforeResume = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        XCTAssertNil(
            stateBeforeResume.progress[progressKey(bookId: imported.bookId)]
        )
        XCTAssertNotNil(
            stateBeforeResume.pendingRestores[
                progressKey(bookId: imported.bookId)
            ]
        )
        let checkpoint = M4Exact47LostAckCheckpoint(
            writerPID: ProcessInfo.processInfo.processIdentifier,
            rootName: targetRoot.lastPathComponent,
            operationId: operationId,
            packageSha256: exported.packageSha256,
            bookId: imported.bookId,
            original: original
        )
        try writeCheckpoint(checkpoint, to: checkpointURL)
        print(
            "M4_EXACT47_LOSTACK_WRITE pid=\(checkpoint.writerPID) "
                + "op=\(operationId) parent=applied "
                + "status=missing parse=pending persist=pending"
        )
        await donor.runtime.close()
        await target.runtime.close()
    }

    @objc func test15ExactLibrary47IndependentColdResume() async throws {
        let checkpointURL = try exactCheckpointURL("M4-exact47-lostack.json")
        let checkpoint: M4Exact47LostAckCheckpoint = try readCheckpoint(
            from: checkpointURL
        )
        let currentPID = ProcessInfo.processInfo.processIdentifier
        XCTAssertNotEqual(currentPID, checkpoint.writerPID)
        let targetDirectory = try testSupportDirectory
            .appendingPathComponent(checkpoint.rootName, isDirectory: true)
            .appendingPathComponent("library", isDirectory: true)
        let target = try await LibraryHost.open(directory: targetDirectory)
        try requireExactLibrary(target)
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )
        let beforeValue = try await service.readJournal()
        let before = try XCTUnwrap(beforeValue)
        XCTAssertTrue(before.requiresResume)
        XCTAssertEqual(before.resources.map(\.phase), [.pending])

        let resumedValue = try await service.resumePending(
            password: "M4 exact47 lost ACK password"
        )
        let resumed = try XCTUnwrap(resumedValue)
        XCTAssertEqual(resumed.status, .committedCurrent)
        XCTAssertEqual(resumed.finalizedResourceCount, 1)
        XCTAssertEqual(resumed.resources.map(\.status), [.finalized])
        let state = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        let resumedShelf = try await shelfIDs(target)
        XCTAssertEqual(resumedShelf, ["local:\(checkpoint.bookId)"])
        let restoredOriginal = try XCTUnwrap(state.originals.first)
        XCTAssertEqual(
            restoredOriginal.descriptorSHA256, checkpoint.original.sha256
        )
        XCTAssertEqual(
            restoredOriginal.physicalSHA256, checkpoint.original.sha256
        )
        XCTAssertEqual(
            restoredOriginal.physicalByteLength, checkpoint.original.byteLength
        )
        XCTAssertNil(
            state.progress[progressKey(bookId: checkpoint.bookId)]
        )
        let pendingRestore = try XCTUnwrap(
            state.pendingRestores[progressKey(bookId: checkpoint.bookId)]
        )
        XCTAssertTrue(pendingRestore.currentProgressUnverified)
        XCTAssertEqual(pendingRestore.progressEntries, 1)
        let journalValue = try await service.readJournal()
        let journal = try XCTUnwrap(journalValue)
        XCTAssertEqual(journal.parentPhase, .committedCurrent)
        XCTAssertFalse(journal.requiresResume)
        XCTAssertEqual(journal.resources.map(\.phase), [.finalized])
        let pendingAfterResume = try await service.pendingJournal()
        XCTAssertNil(pendingAfterResume)

        let binding = try M4ResourceRestoreWire.binding(
            parentOperationId: checkpoint.operationId,
            packageSha256: checkpoint.packageSha256,
            bundleSha256: checkpoint.packageSha256,
            bookId: checkpoint.bookId,
            original: checkpoint.original
        )
        let status = try await target.runtime.request(
            ReaderM4.libraryResourceRestoreStatus, .init(binding: binding)
        ).value
        XCTAssertEqual(status.status, .finalized)
        XCTAssertEqual(status.parentStatus, "current")
        print(
            "M4_EXACT47_LOSTACK_COLD writerPID=\(checkpoint.writerPID) "
                + "readerPID=\(currentPID) resumed=finalized "
                + "journal=closed resources=1"
        )
        await target.runtime.close()
    }

    @objc func test16ExactLibrary47RejectsStandaloneGroupAndRollsBack() async throws {
        let checkpointURL = try exactCheckpointURL("M4-exact47-rejected.json")
        try? FileManager.default.removeItem(at: checkpointURL)

        let donorRoot = try isolatedRoot()
        let donorDirectory = donorRoot.appendingPathComponent(
            "dedicated-library", isDirectory: true
        )
        let donor = try await openLegacyRuntime(donorDirectory)
        XCTAssertEqual(
            try CoreFileABI.probe(donorDirectory).observation.layout?.layoutId,
            "reader-sqlite-44-v1"
        )
        let group = try await createStandaloneGroup(
            donor, name: "Standalone Empty"
        )
        let groupCatalog = try await donor.request(
            ReaderM2.sourceGroupCatalog, M2SourceGroupCatalogParams()
        ).value
        XCTAssertEqual(groupCatalog.groups.map(\.groupId), [group])
        XCTAssertTrue(groupCatalog.memberships.isEmpty)
        let password = "M4 exact47 rejected group password"
        let exported = try await M4BackupService(
            dataDirectory: donorDirectory, runtime: donor
        ).export(password: password)
        let inspection = try await M4BackupService(
            dataDirectory: donorDirectory, runtime: donor
        ).inspect(package: exported.file, password: password)
        XCTAssertEqual(inspection.counts.books, 0)

        let targetRoot = try isolatedRoot()
        let targetDirectory = targetRoot.appendingPathComponent(
            "library", isDirectory: true
        )
        let target = try await LibraryHost.open(directory: targetDirectory)
        try requireExactLibrary(target)
        let targetSource = try fixture("local-reading", "txt")
        let targetBook = try await importFixture(
            targetSource, runtime: target.runtime, root: targetRoot
        )
        _ = try await seedProgress(
            target.runtime, bookId: targetBook.bookId, chapterOffset: 31
        )
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )
        let originalState = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )

        do {
            _ = try await directApply(
                package: exported.file,
                password: password,
                packageSha256: exported.packageSha256,
                operationId:
                    "quarantined-v1-\(UUID().uuidString.lowercased())",
                runtime: target.runtime,
                quarantineRestoredRules: true
            )
            XCTFail("Remote library accepted a standalone empty source group")
        } catch let failure as CoreRequestFailure {
            XCTAssertEqual(
                failure.m2Value.details?.category, "STORAGE_FAILURE"
            )
            XCTAssertEqual(
                failure.storageReason,
                "SOURCE_GROUPS_UNSUPPORTED_BY_EXACT_LIBRARY47"
            )
        }
        let afterDirectRejection = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        XCTAssertEqual(afterDirectRejection, originalState)

        var failedWithoutRollback: M4RestoreFailedWithoutRollback?
        do {
            _ = try await service.restore(
                package: exported.file, password: password
            )
            XCTFail("Remote library service restore accepted an empty group")
        } catch let error as M4RestoreFailedWithoutRollback {
            failedWithoutRollback = error
        }
        let originalError = try XCTUnwrap(failedWithoutRollback).originalError
        XCTAssertTrue(originalError.contains("STORAGE_FAILURE"))
        XCTAssertTrue(originalError.contains("SOURCE_GROUPS_UNSUPPORTED_BY_EXACT_LIBRARY47"))
        let afterFailure = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        XCTAssertEqual(afterFailure, originalState)
        let journalValue = try await service.readJournal()
        let journal = try XCTUnwrap(journalValue)
        XCTAssertEqual(journal.parentPhase, .failed)
        XCTAssertFalse(journal.requiresResume)
        XCTAssertNotNil(journal.rollbackLiveDatabase)
        let pendingAfterFailure = try await service.pendingJournal()
        XCTAssertNil(pendingAfterFailure)
        let backups = try backupFiles(target.dataDirectory)
        print("M4_EXACT47_REJECT_BACKUPS count=\(backups.count) directory=\(target.dataDirectory.path)")
        XCTAssertGreaterThanOrEqual(backups.count, 1)
        XCTAssertFalse(journal.resources.contains {
            $0.phase == .persisted || $0.phase == .finalized
        })
        let checkpoint = M4Exact47RejectedCheckpoint(
            writerPID: ProcessInfo.processInfo.processIdentifier,
            rootName: targetRoot.lastPathComponent,
            originalState: originalState,
            originalError: originalError
        )
        try writeCheckpoint(checkpoint, to: checkpointURL)
        print(
            "M4_EXACT47_REJECT_WRITE pid=\(checkpoint.writerPID) "
                + "group=\(group) status=failedWithoutRollback "
                + "reason=SOURCE_GROUPS_UNSUPPORTED_BY_EXACT_LIBRARY47"
        )
        await donor.close()
        await target.runtime.close()
    }

    @objc func test17ExactLibrary47RejectedApplyColdOriginalReadback() async throws {
        let checkpointURL = try exactCheckpointURL("M4-exact47-rejected.json")
        let checkpoint: M4Exact47RejectedCheckpoint = try readCheckpoint(
            from: checkpointURL
        )
        let currentPID = ProcessInfo.processInfo.processIdentifier
        XCTAssertNotEqual(currentPID, checkpoint.writerPID)
        XCTAssertTrue(checkpoint.originalError.contains("STORAGE_FAILURE"))
        XCTAssertTrue(
            checkpoint.originalError.contains(
                "SOURCE_GROUPS_UNSUPPORTED_BY_EXACT_LIBRARY47"
            )
        )
        let targetDirectory = try testSupportDirectory
            .appendingPathComponent(checkpoint.rootName, isDirectory: true)
            .appendingPathComponent("library", isDirectory: true)
        let target = try await LibraryHost.open(directory: targetDirectory)
        try requireExactLibrary(target)
        let service = M4BackupService(
            dataDirectory: target.dataDirectory, runtime: target.runtime
        )
        let pending = try await service.pendingJournal()
        XCTAssertNil(pending)
        let journalValue = try await service.readJournal()
        let journal = try XCTUnwrap(journalValue)
        XCTAssertEqual(journal.parentPhase, .failed)
        XCTAssertFalse(journal.requiresResume)
        let coldOriginal = try await librarySnapshot(
            target.runtime, dataDirectory: target.dataDirectory
        )
        XCTAssertEqual(coldOriginal, checkpoint.originalState)
        print(
            "M4_EXACT47_REJECT_COLD writerPID=\(checkpoint.writerPID) "
                + "readerPID=\(currentPID) journal=failed original=unchanged"
        )
        await target.runtime.close()
    }

}
