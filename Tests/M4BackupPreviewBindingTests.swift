import Foundation
import ReaderCoreBridge
import ReaderHost
import XCTest

@MainActor
final class M4BackupPreviewBindingTests: XCTestCase {
    func testRestoreRejectsPackageChangedAfterPreviewAndInvalidFingerprintsWithoutSideEffects() async throws {
        let donorRoot = try isolatedRoot()
        let donor = try await LibraryHost.open(
            directory: donorRoot.appendingPathComponent("library", isDirectory: true)
        )
        let targetRoot = try isolatedRoot()
        let target = try await LibraryHost.open(
            directory: targetRoot.appendingPathComponent("library", isDirectory: true)
        )
        let service = M4BackupService(dataDirectory: target.dataDirectory, runtime: target.runtime)
        var capturedError: Error?
        do {
            let source = try fixture("local-reading", "txt")
            _ = try await importFixture(source, runtime: donor.runtime, root: donorRoot)
            let donorService = M4BackupService(dataDirectory: donor.dataDirectory, runtime: donor.runtime)
            let password = "ios-s04-preview-binding-password"
            let packageA = try await donorService.export(password: password)

            _ = try await donor.runtime.request(
                ReaderM1.bookmarkCreate,
                .init(bookName: "added-after-A", content: "second-package")
            ).value
            let packageB = try await donorService.export(password: password)
            XCTAssertNotEqual(packageA.packageSha256, packageB.packageSha256)

            let selectedURL = targetRoot.appendingPathComponent("selected.readerbackup")
            try Data(contentsOf: packageA.file).write(to: selectedURL, options: .atomic)

            let previewA = try await service.inspectPackage(package: selectedURL, password: password)
            XCTAssertEqual(previewA.inspection.packageSha256, packageA.packageSha256)
            XCTAssertEqual(previewA.originals.count, 1)

            // Replace selected file with another valid package sealed under the same password.
            try Data(contentsOf: packageB.file).write(to: selectedURL, options: .atomic)
            let dbBefore = try await service.observeLiveDatabase()

            do {
                _ = try await service.restore(
                    package: selectedURL,
                    password: password,
                    expectedPackageSha256: previewA.inspection.packageSha256
                )
                XCTFail("Expected M4BackupFailure.previewMismatch")
            } catch let failure as M4BackupFailure {
                XCTAssertEqual(failure, .previewMismatch)
                XCTAssertFalse((failure.errorDescription ?? "").isEmpty)
            }
            try await assertZeroSideEffects(
                service: service, dataDirectory: target.dataDirectory,
                unexpectedCachedSha: packageB.packageSha256, expectedDb: dbBefore
            )

            // Invalid expected fingerprints must also be rejected before any cache, backup, or journal write.
            for invalid in ["", "not-a-sha256", String(repeating: "A", count: 64), String(repeating: "a", count: 63)] {
                do {
                    _ = try await service.restore(
                        package: selectedURL,
                        password: password,
                        expectedPackageSha256: invalid
                    )
                    XCTFail("Expected M4BackupFailure.previewMismatch for invalid fingerprint '\(invalid)'")
                } catch let failure as M4BackupFailure {
                    XCTAssertEqual(failure, .previewMismatch)
                }
                try await assertZeroSideEffects(
                    service: service, dataDirectory: target.dataDirectory,
                    unexpectedCachedSha: packageB.packageSha256, expectedDb: dbBefore
                )
            }

            // Re-previewing B binds B's SHA-256 and restores cleanly.
            let previewB = try await service.inspectPackage(package: selectedURL, password: password)
            XCTAssertEqual(previewB.inspection.packageSha256, packageB.packageSha256)
            let receipt = try await service.restore(
                package: selectedURL,
                password: password,
                expectedPackageSha256: previewB.inspection.packageSha256
            )
            XCTAssertEqual(receipt.status, .committedCurrent)
            XCTAssertEqual(receipt.packageSha256, packageB.packageSha256)
            let dbAfter = try await service.observeLiveDatabase()
            XCTAssertNotEqual(dbAfter, dbBefore)
        } catch {
            capturedError = error
        }
        await donor.runtime.close()
        await target.runtime.close()
        if let capturedError {
            throw capturedError
        }
    }

    private func assertZeroSideEffects(
        service: M4BackupService,
        dataDirectory: URL,
        unexpectedCachedSha: String,
        expectedDb: M4LiveDatabaseProof
    ) async throws {
        let pending = try await service.pendingJournal()
        XCTAssertNil(pending)
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: dataDirectory.appendingPathComponent("m4-restore-journal.json").path
        ))
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: dataDirectory
                .appendingPathComponent("m4-backups", isDirectory: true)
                .appendingPathComponent(unexpectedCachedSha + ".readerbackup")
                .path
        ))
        let backupsDir = dataDirectory.appendingPathComponent("backups", isDirectory: true)
        let backups = FileManager.default.fileExists(atPath: backupsDir.path)
            ? try FileManager.default.contentsOfDirectory(atPath: backupsDir.path)
            : []
        XCTAssertTrue(backups.isEmpty, "Unexpected physical backup files: \(backups)")
        let observedDb = try await service.observeLiveDatabase()
        XCTAssertEqual(observedDb, expectedDb)
    }
}
