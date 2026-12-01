import Foundation
import ReaderHost
import XCTest
@testable import ReaderApp

@MainActor
final class M4BackupOriginalVerificationTests: XCTestCase {
    func testExportReportsMissingUnavailableAndInvalidRetainedOriginals() async throws {
        let root = try isolatedRoot()
        let library = try await LibraryHost.open(
            directory: root.appendingPathComponent("library", isDirectory: true)
        )
        let source = try fixture("local-reading", "txt")
        _ = try await importFixture(source, runtime: library.runtime, root: root)
        let service = M4BackupService(
            dataDirectory: library.dataDirectory, runtime: library.runtime
        )
        let password = "M4 retained original states"
        let sha256 = try hash(source)
        let retained = root.appendingPathComponent("assets/originals", isDirectory: true)
            .appendingPathComponent(sha256 + ".source")

        let verified = try await service.export(password: password)
        let verifiedRow = try XCTUnwrap(verified.localOriginals.first)
        XCTAssertEqual(verifiedRow.state, .verified)
        XCTAssertEqual(verifiedRow.verifiedBytes?.sha256, sha256)
        XCTAssertEqual(
            verifiedRow.verifiedBytes?.byteLength,
            Int64(try Data(contentsOf: source).count)
        )

        try FileManager.default.removeItem(at: retained)
        let missing = try await service.export(password: password)
        let missingRow = try XCTUnwrap(missing.localOriginals.first)
        XCTAssertEqual(missingRow.state, .missing)
        XCTAssertNil(missingRow.verifiedBytes)
        XCTAssertEqual(missing.missingOriginalCount, 1)

        try FileManager.default.createDirectory(
            at: retained, withIntermediateDirectories: false
        )
        let unavailable = try await service.export(password: password)
        let unavailableRow = try XCTUnwrap(unavailable.localOriginals.first)
        XCTAssertEqual(unavailableRow.state, .unavailable)
        XCTAssertNil(unavailableRow.verifiedBytes)
        XCTAssertEqual(unavailable.unavailableOriginalCount, 1)

        try FileManager.default.removeItem(at: retained)
        let sourceBytes = try Data(contentsOf: source)
        XCTAssertFalse(sourceBytes.isEmpty)
        let truncated = Data(sourceBytes.dropLast())
        XCTAssertNotEqual(truncated.count, sourceBytes.count)
        try truncated.write(to: retained, options: [.atomic, .completeFileProtection])
        let wrongLength = try await service.export(password: password)
        let wrongLengthRow = try XCTUnwrap(
            wrongLength.localOriginals.first
        )
        XCTAssertEqual(wrongLengthRow.state, .invalid)
        XCTAssertNil(wrongLengthRow.verifiedBytes)

        var corrupt = sourceBytes
        corrupt[corrupt.startIndex] = corrupt[corrupt.startIndex] ^ 0x01
        try corrupt.write(to: retained, options: [.atomic, .completeFileProtection])
        let invalid = try await service.export(password: password)
        let invalidRow = try XCTUnwrap(invalid.localOriginals.first)
        XCTAssertEqual(invalidRow.state, .invalid)
        XCTAssertNil(invalidRow.verifiedBytes)
        XCTAssertEqual(invalid.invalidOriginalCount, 1)
        await library.runtime.close()
    }
}
