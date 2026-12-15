import Foundation
import ReaderCoreBridge
@testable import ReaderHost
@testable import ReaderApp
import XCTest

private actor OversizedMetadataHttpHost: CoreHost {
    nonisolated let capabilities: [ReaderHostCapability] = [.httpExecute]

    func execute(_ request: ReaderHostRequestEvent) async -> CoreHostReply {
        .failure(.init(
            operationId: request.operationId,
            error: .init(code: .unknownMethod, message: "Unsupported", retryable: false)
        ))
    }

    func executeNetwork(_ request: CoreNetworkHostRequest, operationId: Int64) async -> CoreHostReply {
        let oversized = String(repeating: "a", count: 16 * 1024 * 1024 + 1_024)
        return .httpBytes(CoreRawHttpResponse(
            metadata: CoreRawHttpMetadata(status: 200, headers: ["X-Oversized": .string(oversized)]),
            body: Data("ok".utf8)
        ))
    }
}

@MainActor
final class Wave3AHttpClientTests: XCTestCase {
    private let base = "http://127.0.0.1:18765"

    private enum RawResponseVariant: String {
        case binary
        case nonutf8
    }

    private struct SourceFetchHarness {
        let runtime: CoreRuntimeActor
        let online: OnlineReadingCoordinator
        let source: M2BusinessFixture.Source
    }

    private struct InspectedBody: Decodable {
        let method: String
        let contentType: String
        let contentLength: Int
        let bodyHex: String
    }

    func testN01Status404And503ReturnBodyWhileOversized503AndAssetEndpointsFail() async throws {
        try await withLibrary { library in
            let runtime = library.runtime

            let notFound = try await runtime.request(
                ReaderM2.runtimeHostSmokeHttpExecute,
                .init(params: .init(url: base + "/host/status-404"))
            )
            XCTAssertEqual(notFound.value.status, 404)
            XCTAssertEqual(notFound.value.body, "missing page body")

            let unavailable = try await runtime.request(
                ReaderM2.runtimeHostSmokeHttpExecute,
                .init(params: .init(url: base + "/host/unavailable"))
            )
            XCTAssertEqual(unavailable.value.status, 503)
            XCTAssertEqual(unavailable.value.body, "intentional fixture outage")

            do {
                _ = try await runtime.request(
                    ReaderM2.runtimeHostSmokeHttpExecute,
                    .init(params: .init(url: base + "/host/unavailable-over-budget"))
                )
                XCTFail("Oversized 503 response must fail budget enforcement")
            } catch let error as CoreRequestFailure {
                XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.code, .invalidResponse)
            }

            let network = try XCTUnwrap(library.network)
            let sources = SourceManagementCoordinator(runtime: runtime, network: network)
            let source = M2BusinessFixture.Source(suite: "wave3a", edition: "primary")
            _ = try await m2Import(source, with: sources)
            let chapterPath = source.chapterPath(1)
            try await M2BusinessFixture.configure(chapterPath, "offline")
            do {
                _ = try await OnlineReadingCoordinator(runtime: runtime).chapter(source.chapter(1))
                try? await M2BusinessFixture.release(chapterPath)
                XCTFail("Core must map source 503 response to SOURCE_HTTP_FAILED")
            } catch let error as CoreRequestFailure {
                try? await M2BusinessFixture.release(chapterPath)
                XCTAssertEqual(error.m2Value.details?.category, "SOURCE_HTTP_FAILED")
            }

            do {
                _ = try await runtime.request(
                    ReaderM2.runtimeHostSmokeMediaDownload,
                    .init(params: .init(url: base + "/host/unavailable", maxBytes: 65_536))
                )
                XCTFail("MediaDownload must still reject 503")
            } catch let error as CoreRequestFailure {
                assertHttp503HostError(error, capability: .mediaDownload)
            }

            let mangaInput = try (decodeFixture("manga-and-speech") as M3Fixture).manga
            try await M3Fixture.install(
                root: "/m3/manga", sourceId: mangaInput.sourceId, bookId: mangaInput.bookId,
                manga: true, runtime: runtime
            )
            let mangaCoordinator = MangaReadingCoordinator(runtime: runtime, host: network)
            try await mangaCoordinator.open(sourceId: mangaInput.sourceId, bookId: mangaInput.bookId)
            let window = try await mangaCoordinator.readWindow(start: mangaInput.targetOrdinal, limit: 1)
            let page = try XCTUnwrap(window.manifest.pages.first)
            try await M2BusinessFixture.configure("/m3/manga/long.png", "offline")
            let mangaResult = try await mangaCoordinator.page(page, in: window, width: 384)
            try await M2BusinessFixture.release("/m3/manga/long.png")
            guard case .unavailable(let mangaFailure) = mangaResult.content,
                  let mangaError = mangaFailure as? CoreRequestFailure else {
                XCTFail("MangaResourceTransfer must still reject 503")
                return
            }
            assertHttp503HostError(mangaError, capability: .mangaResourceTransfer)
        }
    }

    func testN02RawHttpCompletionDecodingBinaryAndOversizedMetadataRecovery() async throws {
        try await withLibrary { library in
            let runtime = library.runtime

            let gbkMeta = try await runtime.request(
                ReaderM2.runtimeHostSmokeHttpExecute,
                .init(params: .init(url: base + "/host/gbk-meta"))
            )
            XCTAssertEqual(gbkMeta.value.status, 200)
            XCTAssertEqual(gbkMeta.value.body, "<!doctype html><meta charset=gbk><p>中文</p>")
            XCTAssertEqual(gbkMeta.value.charsetHint, "gbk")

            let gbkHeader = try await runtime.request(
                ReaderM2.runtimeHostSmokeHttpExecute,
                .init(params: .init(url: base + "/host/gbk-header", charset: "utf-8"))
            )
            XCTAssertEqual(gbkHeader.value.status, 200)
            XCTAssertEqual(gbkHeader.value.body, "<p>中文</p>")
            XCTAssertEqual(gbkHeader.value.charsetHint, "gbk")

            let empty = try await runtime.request(
                ReaderM2.runtimeHostSmokeHttpExecute,
                .init(params: .init(url: base + "/host/empty"))
            )
            XCTAssertEqual(empty.value.status, 204)
            XCTAssertEqual(empty.value.body, "")
            XCTAssertNil(empty.value.bodyBase64)

            let png = try await runtime.request(
                ReaderM2.runtimeHostSmokeHttpExecute,
                .init(params: .init(url: base + "/host/binary-png"))
            )
            XCTAssertEqual(png.value.status, 200)
            XCTAssertEqual(png.value.body, "")
            let pngBytes = try XCTUnwrap(Data(base64Encoded: XCTUnwrap(png.value.bodyBase64)))
            XCTAssertEqual(Array(pngBytes.prefix(8)), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])

            let asset = try await runtime.request(
                ReaderM2.runtimeHostSmokeHttpExecute,
                .init(params: .init(url: base + "/host/document", responseAsset: true))
            )
            XCTAssertEqual(asset.value.status, 200)
            XCTAssertEqual(asset.value.body, "")
            let assetBytes = try XCTUnwrap(Data(base64Encoded: XCTUnwrap(asset.value.bodyBase64)))
            XCTAssertEqual(
                String(data: assetBytes, encoding: .utf8),
                "<!doctype html><meta charset=utf-8><title>M2 loopback document</title><p>Real WebKit loopback fixture.</p>"
            )
        }

        let directory = try isolatedRoot()
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = try await LibraryHost.open(directory: directory, host: OversizedMetadataHttpHost())
        do {
            do {
                _ = try await library.runtime.request(
                    ReaderM2.runtimeHostSmokeHttpExecute,
                    .init(params: .init(url: base + "/host/document"))
                )
                XCTFail("Oversized metadata must fail via networkFailure recovery")
            } catch let error as CoreRequestFailure {
                XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.code, .invalidResponse)
            }
            let info = try await library.runtime.request(ReaderM1.coreInfo, .init())
            XCTAssertEqual(info.value.sqliteUserVersion, 50)
            await library.runtime.close()
        } catch {
            await library.runtime.close()
            throw error
        }
    }

    func testN03RequestBodyFormMultipartValidationAndLimits() async throws {
        try await withLibrary { library in
            let runtime = library.runtime

            let utf8Form = try await inspectRequestBody(
                runtime: runtime,
                body: .object(["fields": .array([.array([.string("q"), .string("中文 test")]),
                                                .array([.string("empty"), .string("")])])]),
                charset: "UTF-8"
            )
            XCTAssertEqual(utf8Form.contentType, "application/x-www-form-urlencoded; charset=UTF-8")
            XCTAssertEqual(utf8Form.bodyHex, hexString(Data("q=%E4%B8%AD%E6%96%87+test&empty=".utf8)))

            let gbkForm = try await inspectRequestBody(
                runtime: runtime,
                body: .object(["fields": .array([.array([.string("q"), .string("中文 test")])])]),
                charset: "GBK"
            )
            XCTAssertEqual(gbkForm.contentType, "application/x-www-form-urlencoded; charset=GBK")
            XCTAssertEqual(gbkForm.bodyHex, hexString(Data("q=%D6%D0%CE%C4+test".utf8)))

            let pngBytes: [UInt8] = [0x89, 0x50, 0x4E, 0x47]
            let multipart = try await inspectRequestBody(
                runtime: runtime,
                body: .object([
                    "fields": .array([.array([.string("title"), .string("中文")])]),
                    "files": .array([.object([
                        "fieldName": .string("cover"),
                        "filename": .string("a.png"),
                        "contentType": .string("image/png"),
                        "data": .array(pngBytes.map { .integer(Int64($0)) }),
                    ])]),
                ]),
                charset: "UTF-8"
            )
            XCTAssertTrue(multipart.contentType.hasPrefix("multipart/form-data; boundary=ReaderBoundary-"))
            let boundary = String(multipart.contentType.dropFirst("multipart/form-data; boundary=".count))
            var expectedMultipart = Data()
            expectedMultipart.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"title\"\r\n\r\n中文\r\n".utf8))
            expectedMultipart.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"cover\"; filename=\"a.png\"\r\nContent-Type: image/png\r\n\r\n".utf8))
            expectedMultipart.append(contentsOf: pngBytes)
            expectedMultipart.append(Data("\r\n--\(boundary)--\r\n".utf8))
            XCTAssertEqual(multipart.bodyHex, hexString(expectedMultipart))

            try await expectRequestFailure(
                runtime: runtime,
                body: .object(["files": .array([.object([
                    "fieldName": .string("cover"),
                    "filename": .string("a.png"),
                    "contentType": .string("image/png"),
                    "filePath": .string("/tmp/secret"),
                    "data": .array([]),
                ])])]),
                expectedCode: .permissionDenied
            )

            let invalidBodies: [ReaderM1JSONValue] = [
                .object([:]),
                .object(["files": .array([.object([
                    "fieldName": .string("bad\rname"), "filename": .string("a.png"),
                    "contentType": .string("image/png"), "data": .array([]),
                ])])]),
                .object(["files": .array([.object([
                    "fieldName": .string("bad\r\nname"), "filename": .string("a.png"),
                    "contentType": .string("image/png"), "data": .array([]),
                ])])]),
                .object(["files": .array([.object([
                    "fieldName": .string("cover"), "filename": .string("a\n.png"),
                    "contentType": .string("image/png"), "data": .array([]),
                ])])]),
                .object(["files": .array([.object([
                    "fieldName": .string("cover"), "filename": .string("a\"b.png"),
                    "contentType": .string("image/png"), "data": .array([]),
                ])])]),
                .object(["files": .array([.object([
                    "fieldName": .string("cover"), "filename": .string("a.png"),
                    "contentType": .string("image/png\r\nX: y"), "data": .array([]),
                ])])]),
                .object(["files": .array([.object([
                    "fieldName": .string("cover"), "filename": .string("a.png"),
                    "contentType": .string("image/png"), "data": .array([.integer(-1)]),
                ])])]),
                .object(["files": .array([.object([
                    "fieldName": .string("cover"), "filename": .string("a.png"),
                    "contentType": .string("image/png"), "data": .array([.integer(256)]),
                ])])]),
                .object(["fields": .array([.array([.string("k"), .string(String(repeating: "!", count: 3_000_000))])])]),
            ]
            for invalidBody in invalidBodies {
                try await expectRequestFailure(runtime: runtime, body: invalidBody, expectedCode: .invalidResponse)
            }
        }

        let eightMiB = 8 * 1_024 * 1_024
        XCTAssertThrowsError(try HTTPRequestBody.encode(
            .object(["files": .array([.object([
                "fieldName": .string("big"),
                "filename": .string("big.bin"),
                "contentType": .string("application/octet-stream"),
                "data": .array(Array(repeating: .integer(1), count: eightMiB + 1)),
            ])])]),
            charset: "UTF-8",
            limit: eightMiB
        )) { error in
            XCTAssertEqual((error as? NetworkHostFailure)?.code, .invalidResponse)
        }

        XCTAssertThrowsError(try HTTPRequestBody.encode(
            .object(["files": .array([.object([
                "fieldName": .string("big"),
                "filename": .string("big.bin"),
                "contentType": .string("application/octet-stream"),
                "data": .array(Array(repeating: .integer(1), count: eightMiB)),
            ])])]),
            charset: "UTF-8",
            limit: eightMiB
        )) { error in
            XCTAssertEqual((error as? NetworkHostFailure)?.code, .invalidResponse)
        }
    }

    func testTransportCancellationTimeoutAndRetryOn503() async throws {
        try await withLibrary { library in
            let runtime = library.runtime

            try await M2BusinessFixture.configure("/host/hold", "hold")
            let preceding = try await M2BusinessFixture.state().count("/host/hold")
            let witness = AsyncStream<CoreOperationID>.makeStream()
            let cancelledTask = Task {
                try await runtime.request(
                    ReaderM2.runtimeHostSmokeHttpExecute,
                    .init(params: .init(timeoutMs: 20_000, url: base + "/host/hold"))
                ) { id in
                    witness.continuation.yield(id)
                    witness.continuation.finish()
                }
            }
            do {
                try await M2BusinessFixture.waitForRequest("/host/hold", after: preceding)
                var iterator = witness.stream.makeAsyncIterator()
                let nextOpId = await iterator.next()
                let opId = try XCTUnwrap(nextOpId)
                try await runtime.cancel(opId)
                do {
                    _ = try await cancelledTask.value
                    XCTFail("Held HTTP request must cancel")
                } catch let error as CoreRequestFailure {
                    XCTAssertEqual(error.m2Value.code, .cancelled)
                }
                try? await M2BusinessFixture.release("/host/hold")
            } catch {
                witness.continuation.finish()
                try? await M2BusinessFixture.release("/host/hold")
                cancelledTask.cancel()
                _ = await cancelledTask.result
                throw error
            }

            try await M2BusinessFixture.configure("/host/hold", "hold")
            do {
                _ = try await runtime.request(
                    ReaderM2.runtimeHostSmokeHttpExecute,
                    .init(params: .init(timeoutMs: 200, url: base + "/host/hold"))
                )
                try? await M2BusinessFixture.release("/host/hold")
                XCTFail("Held HTTP request must time out")
            } catch let error as CoreRequestFailure {
                try? await M2BusinessFixture.release("/host/hold")
                XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.code, .timeout)
            }

            try await M2BusinessFixture.configure("/host/document", "failOnce")
            let beforeRetry = try await M2BusinessFixture.state().count("/host/document")
            let recovered = try await runtime.request(
                ReaderM2.runtimeHostSmokeHttpExecute,
                .init(params: .init(
                    url: base + "/host/document",
                    retry: .init(maxAttempts: 2, backoffMillis: 10)
                ))
            )
            XCTAssertEqual(recovered.value.status, 200)
            XCTAssertTrue(recovered.value.body?.contains("M2 loopback document") == true)
            let afterRetry = try await M2BusinessFixture.state().count("/host/document")
            XCTAssertEqual(afterRetry - beforeRetry, 2)

            let beforeExhausted = try await M2BusinessFixture.state().count("/host/unavailable")
            let still503 = try await runtime.request(
                ReaderM2.runtimeHostSmokeHttpExecute,
                .init(params: .init(
                    url: base + "/host/unavailable",
                    retry: .init(maxAttempts: 2, backoffMillis: 10)
                ))
            )
            XCTAssertEqual(still503.value.status, 503)
            XCTAssertEqual(still503.value.body, "intentional fixture outage")
            let afterExhausted = try await M2BusinessFixture.state().count("/host/unavailable")
            XCTAssertEqual(afterExhausted - beforeExhausted, 2)
        }
    }

    func testStatusErrorRaw401403503BinaryAndNonUTF8InCoreHttpAndSourceFetch() async throws {
        try await withLibrary { library in
            let runtime = library.runtime
            let network = try XCTUnwrap(library.network)
            let sources = SourceManagementCoordinator(runtime: runtime, network: network)
            let source = M2BusinessFixture.Source(suite: "wave3araw", edition: "primary")
            _ = try await m2Import(source, with: sources)
            let online = OnlineReadingCoordinator(runtime: runtime)

            let harness = SourceFetchHarness(runtime: runtime, online: online, source: source)

            for status in [401, 403, 503] {
                for variant in [RawResponseVariant.binary, .nonutf8] {
                    try await verifySourceFetchRaw(
                        url: base + "/host/status-error-raw/\(status)/\(variant.rawValue)",
                        status: status,
                        variant: variant,
                        harness: harness
                    )
                }
            }

            for status in [200, 302] {
                try await verifySourceFetchRaw(
                    url: base + "/host/status-binary-raw/\(status)",
                    status: status,
                    variant: .binary,
                    harness: harness
                )
            }
        }
    }

    func testMultipartPreAllocationTotalBudgetAndFilePathRejection() throws {
        let first = Array(repeating: ReaderM1JSONValue.integer(0x41), count: 450)
        let second = Array(repeating: ReaderM1JSONValue.integer(0x42), count: 450)
        let twoFilesBody: ReaderM1JSONValue = .object([
            "fields": .array([.array([.string("title"), .string("cover")])]),
            "files": .array([
                .object([
                    "fieldName": .string("file1"),
                    "filename": .string("a.bin"),
                    "contentType": .string("application/octet-stream"),
                    "data": .array(first),
                ]),
                .object([
                    "fieldName": .string("file2"),
                    "filename": .string("b.bin"),
                    "contentType": .string("application/octet-stream"),
                    "data": .array(second),
                ]),
            ]),
        ])

        let encoded = try XCTUnwrap(HTTPRequestBody.encode(twoFilesBody, charset: "UTF-8", limit: 4_096))
        XCTAssertTrue(encoded.contentType?.hasPrefix("multipart/form-data; boundary=ReaderBoundary-") == true)

        let exact = try XCTUnwrap(HTTPRequestBody.encode(twoFilesBody, charset: "UTF-8", limit: encoded.data.count))
        XCTAssertEqual(exact.data.count, encoded.data.count)

        XCTAssertThrowsError(try HTTPRequestBody.encode(twoFilesBody, charset: "UTF-8", limit: encoded.data.count - 1)) { error in
            XCTAssertEqual((error as? NetworkHostFailure)?.code, .invalidResponse)
        }
        XCTAssertThrowsError(try HTTPRequestBody.encode(twoFilesBody, charset: "UTF-8", limit: 1_024)) { error in
            XCTAssertEqual((error as? NetworkHostFailure)?.code, .invalidResponse)
        }

        let eightMiB = 8 * 1_024 * 1_024
        let halfMiB4 = Array(repeating: ReaderM1JSONValue.integer(0x55), count: 4 * 1_024 * 1_024)
        let combinedOverEightMiB: ReaderM1JSONValue = .object([
            "files": .array([
                .object([
                    "fieldName": .string("part1"),
                    "filename": .string("part1.bin"),
                    "contentType": .string("application/octet-stream"),
                    "data": .array(halfMiB4),
                ]),
                .object([
                    "fieldName": .string("part2"),
                    "filename": .string("part2.bin"),
                    "contentType": .string("application/octet-stream"),
                    "data": .array(halfMiB4),
                ]),
            ]),
        ])
        XCTAssertThrowsError(try HTTPRequestBody.encode(combinedOverEightMiB, charset: "UTF-8", limit: eightMiB)) { error in
            XCTAssertEqual((error as? NetworkHostFailure)?.code, .invalidResponse)
        }

        let filePathBody: ReaderM1JSONValue = .object([
            "files": .array([
                .object([
                    "fieldName": .string("cover"),
                    "filename": .string("a.png"),
                    "contentType": .string("image/png"),
                    "filePath": .string("@/tmp/secret"),
                    "data": .array([]),
                ]),
            ]),
        ])
        XCTAssertThrowsError(try HTTPRequestBody.encode(filePathBody, charset: "UTF-8", limit: eightMiB)) { error in
            let failure = error as? NetworkHostFailure
            XCTAssertEqual(failure?.code, .permissionDenied)
            XCTAssertTrue(failure?.message.contains("filePath") == true)
            XCTAssertTrue(failure?.message.contains("inline data") == true)
        }
    }

    func testRetryBackoffBoundedByDeadlineAndCancelledDuringBackoff() async throws {
        try await withLibrary { library in
            let runtime = library.runtime

            let beforeTimeout = try await M2BusinessFixture.state().count("/host/unavailable")
            let timeoutStart = ContinuousClock.now
            do {
                _ = try await runtime.request(
                    ReaderM2.runtimeHostSmokeHttpExecute,
                    .init(params: .init(
                        timeoutMs: 200,
                        url: base + "/host/unavailable",
                        retry: .init(maxAttempts: 3, backoffMillis: 5_000)
                    ))
                )
                XCTFail("Retry backoff exceeding total deadline must time out")
            } catch let error as CoreRequestFailure {
                let elapsed = timeoutStart.duration(to: .now)
                XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.code, .timeout)
                XCTAssertLessThan(elapsed, .seconds(2))
            }
            let afterTimeout = try await M2BusinessFixture.state().count("/host/unavailable")
            XCTAssertEqual(afterTimeout - beforeTimeout, 1)

            let beforeCancel = try await M2BusinessFixture.state().count("/host/unavailable")
            let witness = AsyncStream<CoreOperationID>.makeStream()
            let cancelStart = ContinuousClock.now
            let task = Task {
                try await runtime.request(
                    ReaderM2.runtimeHostSmokeHttpExecute,
                    .init(params: .init(
                        timeoutMs: 10_000,
                        url: base + "/host/unavailable",
                        retry: .init(maxAttempts: 3, backoffMillis: 5_000)
                    ))
                ) { id in
                    witness.continuation.yield(id)
                    witness.continuation.finish()
                }
            }
            do {
                try await M2BusinessFixture.waitForRequest("/host/unavailable", after: beforeCancel)
                var iterator = witness.stream.makeAsyncIterator()
                let nextOpId = await iterator.next()
                let opId = try XCTUnwrap(nextOpId)
                try await Task.sleep(for: .milliseconds(30))
                try await runtime.cancel(opId)
                do {
                    _ = try await task.value
                    XCTFail("Request cancelled during retry backoff must fail with cancelled")
                } catch let error as CoreRequestFailure {
                    XCTAssertEqual(error.m2Value.code, .cancelled)
                    XCTAssertLessThan(cancelStart.duration(to: .now), .seconds(2))
                }
                let afterCancel = try await M2BusinessFixture.state().count("/host/unavailable")
                XCTAssertEqual(afterCancel - beforeCancel, 1)
            } catch {
                witness.continuation.finish()
                task.cancel()
                _ = await task.result
                throw error
            }
        }
    }

    func testEmpty200And204BinaryAssetsViaCoreAndNetworkFetch() async throws {
        try await withLibrary { library in
            let runtime = library.runtime
            let network = try XCTUnwrap(library.network)
            for (path, expectedStatus) in [("/host/binary-empty-200", Int64(200)), ("/host/binary-empty-204", Int64(204))] {
                for responseAsset in [false, true] {
                    let coreReply = try await runtime.request(
                        ReaderM2.runtimeHostSmokeHttpExecute,
                        .init(params: .init(url: base + path, responseAsset: responseAsset))
                    )
                    XCTAssertEqual(coreReply.value.status, expectedStatus)
                    XCTAssertEqual(coreReply.value.body, "")
                    XCTAssertNil(coreReply.value.bodyBase64)

                    let hostReply = try await network.fetch(.init(url: base + path, responseAsset: responseAsset))
                    XCTAssertEqual(hostReply.status, expectedStatus)
                    XCTAssertEqual(hostReply.body, "")
                    XCTAssertNil(hostReply.bodyBase64)
                }
            }
        }
    }

    private func verifySourceFetchRaw(
        url: String,
        status: Int,
        variant: RawResponseVariant,
        harness: SourceFetchHarness
    ) async throws {
        let raw = try await harness.runtime.request(
            ReaderM2.runtimeHostSmokeHttpExecute,
            .init(params: .init(url: url))
        )
        XCTAssertEqual(raw.value.status, Int64(status))
        switch variant {
        case .binary:
            XCTAssertEqual(raw.value.body, "")
            let bytes = try XCTUnwrap(Data(base64Encoded: XCTUnwrap(raw.value.bodyBase64)))
            XCTAssertEqual(Array(bytes.prefix(8)), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        case .nonutf8:
            XCTAssertNil(raw.value.bodyBase64)
            XCTAssertEqual(raw.value.body?.isEmpty, false)
        }

        do {
            _ = try await harness.online.chapter(.init(
                sourceId: harness.source.id,
                bookId: harness.source.bookID,
                chapterTitle: "raw-\(status)-\(variant.rawValue)",
                chapterIndex: 0,
                chapterUrl: url
            ))
            XCTFail("Core chapter fetch must reject \(status)/\(variant.rawValue)")
        } catch let error as CoreRequestFailure {
            assertSourceFetchRawError(error, status: status, variant: variant, stage: "chapter")
        }

        do {
            _ = try await harness.online.detail(.init(
                sourceId: harness.source.id,
                book: .init(bookId: url, title: "raw-\(status)-\(variant.rawValue)"),
                bookUrl: url
            ))
            XCTFail("Core detail fetch must reject \(status)/\(variant.rawValue)")
        } catch let error as CoreRequestFailure {
            assertSourceFetchRawError(error, status: status, variant: variant, stage: "detail")
        }
    }

    private func assertSourceFetchRawError(
        _ error: CoreRequestFailure,
        status: Int,
        variant: RawResponseVariant,
        stage: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let details = error.m2Value.details
        print(
            "WAVE3A_SOURCE_FETCH_ERROR stage=\(stage) status=\(status) variant=\(variant.rawValue) "
                + "code=\(error.m2Value.code.rawValue) category=\(details?.category ?? "-") "
                + "reason=\(details?.reason ?? "-") httpStatus=\(details?.httpStatus.map(String.init) ?? "-") "
                + "retryable=\(error.m2Value.retryable)"
        )
        if [200, 302].contains(status) {
            XCTAssertEqual(error.m2Value.code, .invalidParams, file: file, line: line)
            XCTAssertEqual(details?.reason, "SOURCE_HTTP_BINARY_REQUIRED", file: file, line: line)
        } else {
            XCTAssertEqual(error.m2Value.code, .internal, file: file, line: line)
            XCTAssertEqual(details?.category, "SOURCE_HTTP_FAILED", file: file, line: line)
            XCTAssertEqual(details?.httpStatus, Int64(status), file: file, line: line)
            XCTAssertEqual(error.m2Value.retryable, status == 503, file: file, line: line)
            XCTAssertNotEqual(details?.reason, "SOURCE_HTTP_BINARY_REQUIRED", file: file, line: line)
        }
    }

    private func inspectRequestBody(
        runtime: CoreRuntimeActor,
        body: ReaderM1JSONValue,
        charset: String
    ) async throws -> InspectedBody {
        let response = try await runtime.request(
            ReaderM2.runtimeHostSmokeHttpExecute,
            .init(params: .init(url: base + "/host/inspect-body", method: "POST", body: body, charset: charset))
        )
        XCTAssertEqual(response.value.status, 200)
        let data = try XCTUnwrap(response.value.body?.data(using: .utf8))
        return try JSONDecoder().decode(InspectedBody.self, from: data)
    }

    private func expectRequestFailure(
        runtime: CoreRuntimeActor,
        body: ReaderM1JSONValue,
        expectedCode: M2HostErrorCode
    ) async throws {
        do {
            _ = try await runtime.request(
                ReaderM2.runtimeHostSmokeHttpExecute,
                .init(params: .init(url: base + "/host/inspect-body", method: "POST", body: body))
            )
            XCTFail("Expected request validation failure \(expectedCode.rawValue)")
        } catch let error as CoreRequestFailure {
            XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.code, expectedCode)
        }
    }

    private func assertHttp503HostError(
        _ error: CoreRequestFailure,
        capability: ReaderHostCapability,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(error.m2Value.code, .internal, file: file, line: line)
        XCTAssertEqual(error.m2Value.details?.host?.capability, capability, file: file, line: line)
        XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.code, .httpError, file: file, line: line)
        XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.phase, .response, file: file, line: line)
        XCTAssertEqual(error.m2Value.details?.host?.diagnostics?.details?["status"], .integer(503), file: file, line: line)
        XCTAssertEqual(error.m2Value.details?.host?.requestId, error.id.requestId, file: file, line: line)
    }

    private func hexString(_ data: Data) -> String {
        data.map { String(format: "%02x", $0) }.joined()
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
