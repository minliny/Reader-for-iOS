import Foundation
import ReaderCoreBridge
import XCTest
@testable import ReaderHost

@MainActor
final class M4BackupWireTests: XCTestCase {
    func testPhysicalRollbackRequiresRestoredTrueAndExactIdentity() throws {
        let operationId = "op-\(UUID().uuidString.lowercased())"
        let backupId = String(repeating: "a", count: 32)
        let sha256 = String(repeating: "b", count: 64)
        func result(
            operationId: String = operationId,
            restored: Bool = true,
            backupId: String,
            sha256: String,
            format: M4RuntimeStorageBackupRestoreDataFormat = .library50,
            schemaUserVersion: M4RuntimeStorageBackupRestoreDataSchemaUserVersion = .v50
        ) -> M4RuntimeStorageBackupRestoreData {
            .init(
                operationId: operationId,
                backupId: backupId,
                sha256: sha256,
                format: format,
                schemaUserVersion: schemaUserVersion,
                restored: restored,
                revokedResourceGrants: 0,
                resourceEvidenceRequiringValidation: 0
            )
        }
        XCTAssertNoThrow(try M4PhysicalRollbackValidation.requireSuccess(
            result(backupId: backupId, sha256: sha256),
            operationId: operationId,
            backupId: backupId,
            expectedSha256: sha256
        ))
        XCTAssertThrowsError(try M4PhysicalRollbackValidation.requireSuccess(
            result(operationId: "other-op", backupId: backupId, sha256: sha256),
            operationId: operationId,
            backupId: backupId,
            expectedSha256: sha256
        )) {
            XCTAssertEqual($0 as? M4BackupFailure, .physicalRollbackResultInvalid)
        }
        for (format, version) in [
            (M4RuntimeStorageBackupRestoreDataFormat.library47, M4RuntimeStorageBackupRestoreDataSchemaUserVersion.v47),
            (.library48, .v48),
            (.library49, .v49),
            (.library50, .v50),
        ] {
            XCTAssertNoThrow(try M4PhysicalRollbackValidation.requireSuccess(
                result(backupId: backupId, sha256: sha256, format: format, schemaUserVersion: version),
                backupId: backupId,
                expectedSha256: sha256
            ))
        }
        XCTAssertThrowsError(try M4PhysicalRollbackValidation.requireSuccess(
            result(backupId: backupId, sha256: sha256, format: .library50, schemaUserVersion: .v47),
            backupId: backupId,
            expectedSha256: sha256
        )) {
            XCTAssertEqual($0 as? M4BackupFailure, .physicalRollbackResultInvalid)
        }
        XCTAssertThrowsError(try M4PhysicalRollbackValidation.requireSuccess(
            result(restored: false, backupId: backupId, sha256: sha256),
            backupId: backupId,
            expectedSha256: sha256
        )) {
            XCTAssertEqual($0 as? M4BackupFailure, .physicalRollbackResultInvalid)
        }
        XCTAssertThrowsError(try M4PhysicalRollbackValidation.requireSuccess(
            result(backupId: String(repeating: "c", count: 32), sha256: sha256),
            backupId: backupId,
            expectedSha256: sha256
        ))
        XCTAssertThrowsError(try M4PhysicalRollbackValidation.requireSuccess(
            result(backupId: backupId, sha256: String(repeating: "c", count: 64)),
            backupId: backupId,
            expectedSha256: sha256
        ))
    }

    func testBindingWireCarriesExpectationAndTargetBasis() throws {
        let bookId = "local:e8909dde7e25a2c81b51629284a21ab82651e97c9c9f3416bc068fd9b347b63e"
        let sha256 = "e8909dde7e25a2c81b51629284a21ab82651e97c9c9f3416bc068fd9b347b63e"
        let basis = String(repeating: "b", count: 64)
        let bundle = String(repeating: "d", count: 64)
        let original = M4LocalBookOriginalData(
            schemaVersion: 1,
            provenance: "rawBytes",
            bookId: bookId,
            sha256: sha256,
            byteLength: 89,
            sourceFormat: "txt",
            fileName: "local-reading.txt"
        )
        XCTAssertEqual(
            try M4ResourceRestoreWire.childOperationId(
                parentOperationId: "resource-parent",
                bookId: bookId,
                originalSha256: sha256
            ),
            "resource-0e674328c40a8917c21d645fb4133a82f7ca55ba6ba285d318ed5e51a8334f69"
        )
        let expectation = M4LocalBookOriginalExpectationData(
            schemaVersion: 1, original: original, basis: basis
        )
        let binding = try M4ResourceRestoreWire.binding(
            parentOperationId: "resource-parent",
            packageSha256: String(repeating: "a", count: 64),
            bundleSha256: bundle,
            bookId: bookId,
            original: original,
            targetBasis: basis
        )
        let input = M4ResourceParseInput(
            bookId: bookId,
            originalExpectation: expectation,
            resourceRestoreBinding: binding,
            fileName: "local-reading.txt",
            filePath: "/tmp/local-reading.txt"
        )
        let parseJSON = try jsonObject(M4ResourceParseParams(input: input))
        let parseInput = try XCTUnwrap(
            parseJSON["input"] as? [String: Any]
        )
        let parseBinding = try XCTUnwrap(
            parseInput["resourceRestoreBinding"] as? [String: Any]
        )
        let parseExpectation = try XCTUnwrap(
            parseInput["originalExpectation"] as? [String: Any]
        )
        XCTAssertEqual(parseBinding["targetBasis"] as? String, basis)
        XCTAssertEqual(parseBinding["childOperationId"] as? String, binding.childOperationId)
        XCTAssertEqual(parseExpectation["basis"] as? String, basis)
        XCTAssertEqual(
            (parseExpectation["original"] as? [String: Any])?["sha256"] as? String,
            sha256
        )

        let summary = M4LocalBookImportData(
            book: .init(bookId: bookId, title: "local", author: ""),
            format: "txt",
            encoding: "utf-8",
            byteLen: 89,
            charLen: 89,
            chapterCount: 1,
            toc: []
        )
        let parsed = M4ResourceParseData(preview: .init(
            input: input, summary: summary, contentSha256: sha256
        ))
        let persistJSON = try jsonObject(
            M4ResourcePersistParams(binding: binding, parsed: parsed)
        )
        XCTAssertEqual(
            (persistJSON["binding"] as? [String: Any])?["targetBasis"] as? String,
            basis
        )
        let persistedInput = try XCTUnwrap(
            ((persistJSON["parsed"] as? [String: Any])?["preview"] as? [String: Any])?["input"]
                as? [String: Any]
        )
        XCTAssertNotNil(persistedInput["resourceRestoreBinding"])
        XCTAssertNotNil(persistedInput["originalExpectation"])
    }

    private func jsonObject<T: Encodable>(_ value: T) throws -> [String: Any] {
        try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(value))
                as? [String: Any]
        )
    }
}
