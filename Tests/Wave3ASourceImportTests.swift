import Foundation
import ReaderCoreBridge
@testable import ReaderHost
@testable import ReaderApp
import UIKit
import XCTest

@MainActor
final class Wave3ASourceImportTests: XCTestCase {
    private let base = "http://127.0.0.1:18765"

    func testSourceImportURLAndSubscriptionCrossMatrix() async throws {
        try await withLibrary { library in
            let network = try XCTUnwrap(library.network)
            let coordinator = SourceManagementCoordinator(runtime: library.runtime, network: network)

            let validImportCases: [(String, Int)] = [
                ("status=200&ct=json&kind=valid", 2),
                ("status=200&ct=octet&kind=valid", 2),
                ("status=200&ct=octet&kind=valid-bom", 1),
                ("status=200&ct=none&kind=valid", 2),
            ]
            for (query, expectedCount) in validImportCases {
                let url = try XCTUnwrap(URL(string: "\(base)/host/import-doc?\(query)"))
                let preview = try await coordinator.previewImportURL(url)
                XCTAssertEqual(preview.candidates.count, expectedCount, "Failed import query: \(query)")
            }

            let rejectedStatusImportCases = [
                "status=503&ct=json&kind=valid",
                "status=503&ct=octet&kind=valid",
            ]
            for query in rejectedStatusImportCases {
                let url = try XCTUnwrap(URL(string: "\(base)/host/import-doc?\(query)"))
                await assertThrowsNetworkFailure(code: .httpError, status: 503) {
                    _ = try await coordinator.previewImportURL(url)
                }
            }

            let rejectedInvalidImportCases = [
                "status=200&ct=json&kind=empty",
                "status=200&ct=json&kind=bom-only",
                "status=200&ct=octet&kind=invalid-binary",
                "status=200&ct=png&kind=valid",
            ]
            for query in rejectedInvalidImportCases {
                let url = try XCTUnwrap(URL(string: "\(base)/host/import-doc?\(query)"))
                await assertThrowsNetworkFailure(code: .invalidResponse, status: nil) {
                    _ = try await coordinator.previewImportURL(url)
                }
            }

            let overBudgetURL = try XCTUnwrap(URL(string: "\(base)/host/body-over-budget"))
            await assertThrowsNetworkFailure(code: .invalidResponse, status: nil) {
                _ = try await coordinator.previewImportURL(overBudgetURL)
            }

            var nextSubId: Int64 = 9_100
            for query in ["status=200&ct=json&kind=sub", "status=200&ct=octet&kind=sub"] {
                nextSubId += 1
                let sub = try await saveSubscription(id: nextSubId, query: query, with: coordinator)
                let preview = try await coordinator.fetchSubscriptionPreview(sub)
                XCTAssertEqual(preview.subscriptionId, sub.id)
                XCTAssertEqual(preview.changes.map(\.kind), [.added], "Failed sub query: \(query)")
            }

            for query in ["status=503&ct=json&kind=sub", "status=503&ct=octet&kind=sub"] {
                nextSubId += 1
                let sub = try await saveSubscription(id: nextSubId, query: query, with: coordinator)
                await assertThrowsNetworkFailure(code: .httpError, status: 503) {
                    _ = try await coordinator.fetchSubscriptionPreview(sub)
                }
            }

            for query in [
                "status=200&ct=json&kind=empty",
                "status=200&ct=octet&kind=invalid-binary",
                "status=200&ct=png&kind=sub",
            ] {
                nextSubId += 1
                let sub = try await saveSubscription(id: nextSubId, query: query, with: coordinator)
                await assertThrowsNetworkFailure(code: .invalidResponse, status: nil) {
                    _ = try await coordinator.fetchSubscriptionPreview(sub)
                }
            }
        }
    }

    func testNetworkFetchRejectsNon2xxAndPreservesCoverBinaryAsset() async throws {
        try await withLibrary { library in
            let network = try XCTUnwrap(library.network)

            let coverReply = try await network.fetch(.init(
                timeoutMs: 5_000,
                url: base + "/host/binary-png",
                responseAsset: true
            ))
            XCTAssertEqual(coverReply.status, 200)
            XCTAssertEqual(coverReply.body, "")
            let coverData = try XCTUnwrap(coverReply.bodyBase64.flatMap { Data(base64Encoded: $0) })
            XCTAssertNotNil(UIImage(data: coverData))

            await assertThrowsNetworkFailure(code: .httpError, status: 404) {
                _ = try await network.fetch(.init(
                    timeoutMs: 5_000,
                    url: base + "/host/status-404",
                    responseAsset: true
                ))
            }

            await assertThrowsNetworkFailure(code: .httpError, status: 503) {
                _ = try await network.fetch(.init(
                    timeoutMs: 5_000,
                    url: base + "/host/unavailable",
                    responseAsset: true
                ))
            }
        }
    }

    private func saveSubscription(
        id: Int64,
        query: String,
        with coordinator: SourceManagementCoordinator
    ) async throws -> M2RuleSubData {
        let receipt = try await coordinator.putSubscription(.init(
            id: id,
            name: "Sub-\(id)",
            url: "\(base)/host/import-doc?\(query)",
            type: M2RuleSubData.bookSourceType
        ))
        guard case .ruleSubPut(let saved) = receipt else {
            XCTFail("Expected rule-sub.put receipt")
            throw M2BusinessFixture.Failure.incorrectProtocolVariant
        }
        return saved.data.sub
    }

    private func assertThrowsNetworkFailure(
        code: M2HostErrorCode,
        status: Int64?,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ operation: () async throws -> Void
    ) async {
        do {
            try await operation()
            XCTFail("Expected NetworkHostFailure(\(code.rawValue))", file: file, line: line)
        } catch let failure as NetworkHostFailure {
            XCTAssertEqual(failure.code, code, file: file, line: line)
            XCTAssertEqual(failure.status, status, file: file, line: line)
        } catch {
            XCTFail("Unexpected error \(error)", file: file, line: line)
        }
    }

    private func withLibrary(_ exercise: (LibraryHost) async throws -> Void) async throws {
        let directory = try isolatedRoot()
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = try await LibraryHost.open(directory: directory)
        do { try await exercise(library) }
        catch {
            await library.runtime.close()
            throw error
        }
        await library.runtime.close()
    }
}
