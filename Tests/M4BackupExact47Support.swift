import Foundation
import ReaderCoreBridge
@testable import ReaderHost
import XCTest
@testable import ReaderApp

struct M4Exact47SuccessCheckpoint: Codable {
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

struct M4Exact47RollbackCheckpoint: Codable {
    let writerPID: Int32
    let rootName: String
    let originalState: M4BackupTests.LibrarySnapshot
}

struct M4Exact47LostAckCheckpoint: Codable {
    let writerPID: Int32
    let rootName: String
    let operationId: String
    let packageSha256: String
    let bookId: String
    let original: M4LocalBookOriginalData
}

struct M4Exact47RejectedCheckpoint: Codable {
    let writerPID: Int32
    let rootName: String
    let originalState: M4BackupTests.LibrarySnapshot
    let originalError: String
}

private struct M4Exact47InspectionOriginal: Decodable {
    let bookId: String
    let original: M4LocalBookOriginalData?
}

private enum M4Exact47TestFailure: Error {
    case unexpectedGroupMutation
}

@MainActor
extension M4BackupTests {
    func requireExactLibrary(_ library: LibraryHost) throws {
        XCTAssertEqual(
            try CoreFileABI.probe(
                library.dataDirectory
            ).observation.layout?.layoutId,
            "reader-sqlite-50-remote"
        )
        XCTAssertFalse(library.supportsDedicatedSourceGroups)
    }

    func inspectionOriginal(
        _ inspection: M4LibraryPackageInspectData, bookId: String
    ) throws -> M4LocalBookOriginalData? {
        let data = try JSONEncoder().encode(
            try XCTUnwrap(inspection.localOriginals)
        )
        let rows = try JSONDecoder().decode(
            [M4Exact47InspectionOriginal].self, from: data
        )
        return rows.first { $0.bookId == bookId }?.original
    }

    func createStandaloneGroup(
        _ runtime: CoreRuntimeActor, name: String
    ) async throws -> String {
        let catalog = try await runtime.request(
            ReaderM2.sourceGroupCatalog, M2SourceGroupCatalogParams()
        ).value
        let head = try await runtime.request(
            ReaderM2.rulesMutationQuery, M2RulesMutationQueryParams()
        ).value.head
        let sequence = (head?.sequence ?? 0) + 1
        let receipt = try await runtime.request(
            ReaderM2.rulesMutationApply,
            M2RulesMutationApplyParams(
                operationId:
                    "\(UUID().uuidString.lowercased())/\(sequence)",
                sequence: sequence,
                mutation: .sourceGroupMutate(
                    M2RulesMutationSourceGroupMutate(
                        params: M2SourceGroupMutateParams(
                            expectedRevision: catalog.revision,
                            action: .create,
                            name: name
                        )
                    )
                )
            )
        ).value
        guard case .sourceGroupMutate(let applied) = receipt,
              applied.outcome == .applied else {
            throw M4Exact47TestFailure.unexpectedGroupMutation
        }
        return applied.data.groupId
    }

    func importDerivedGroupSource(
        _ runtime: CoreRuntimeActor, groupName: String
    ) async throws -> String {
        let sourceId = "m4-derived-\(UUID().uuidString.lowercased())"
        let baseURL = "https://reader.invalid/\(sourceId)"
        let rules: [String: ReaderM1JSONValue] = [
            "bookSourceUrl": .string(baseURL),
            "bookSourceName": .string("M4 Derived Source"),
            "bookSourceGroup": .string(groupName),
            "bookSourceType": .integer(0),
        ]
        _ = try await runtime.request(
            ReaderM2.sourceImport,
            .init(
                sourceId: sourceId,
                name: "M4 Derived Source",
                baseUrl: baseURL,
                bookSource: rules
            )
        )
        let catalog = try await runtime.request(
            ReaderM2.sourceGroupCatalog, M2SourceGroupCatalogParams()
        ).value
        XCTAssertEqual(catalog.groups.map(\.name), [groupName])
        XCTAssertEqual(catalog.memberships.map(\.sourceId), [sourceId])
        return sourceId
    }

    func addDescriptorlessLocalBook(
        _ runtime: CoreRuntimeActor
    ) async throws -> String {
        let bookId = "local:missing-\(UUID().uuidString.lowercased())"
        let added = try await runtime.request(
            ReaderM1.bookshelfAdd,
            BookshelfAddParams(
                sourceId: "local",
                bookId: bookId,
                title: "Missing Original",
                author: "M4"
            )
        ).value
        XCTAssertTrue(added.created)
        let detail = try await runtime.request(
            ReaderM1.bookshelfGet,
            .init(sourceId: "local", bookId: bookId)
        ).value
        XCTAssertNil(detail.original)
        return bookId
    }

    func exactCheckpointURL(_ name: String) throws -> URL {
        try testSupportDirectory.appendingPathComponent(name)
    }

    func writeCheckpoint<Value: Encodable>(
        _ value: Value, to url: URL
    ) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(value).write(to: url, options: .atomic)
    }

    func readCheckpoint<Value: Decodable>(
        from url: URL
    ) throws -> Value {
        try JSONDecoder().decode(
            Value.self, from: Data(contentsOf: url)
        )
    }
}
