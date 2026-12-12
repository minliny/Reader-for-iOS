import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import ReaderCoreBridge
@testable import ReaderHost
import UniformTypeIdentifiers
import XCTest

@MainActor
final class MangaImageDecoderPolicyTests: XCTestCase {
    func testWebPAndFullFrameRespectConservativePixelBudget() async throws {
        XCTAssertEqual(
            MangaImageDecoder.sourcePixelLimit(
                for: .init(format: .png, allocationClass: .scanline)
            ),
            20_000_000
        )
        XCTAssertEqual(
            MangaImageDecoder.sourcePixelLimit(
                for: .init(format: .jpeg, allocationClass: .scanline)
            ),
            20_000_000
        )
        XCTAssertEqual(
            MangaImageDecoder.sourcePixelLimit(
                for: .init(format: .png, allocationClass: .pngInterlaced)
            ),
            8_388_608
        )
        XCTAssertEqual(
            MangaImageDecoder.sourcePixelLimit(
                for: .init(format: .jpeg, allocationClass: .fullFrame)
            ),
            8_388_608
        )
        XCTAssertEqual(
            MangaImageDecoder.sourcePixelLimit(
                for: .init(format: .webp, allocationClass: .scanline)
            ),
            8_388_608
        )
        XCTAssertEqual(
            MangaImageDecoder.sourcePixelLimit(
                for: .init(format: .webp, allocationClass: .fullFrame)
            ),
            8_388_608
        )

        // 2896 * 2897 = 8_389_712 (> 8_388_608 fullFrame limit, < 20_000_000 scanline limit)
        let overBudget = try makeSyntheticImage(width: 2_896, height: 2_897)
        defer { try? FileManager.default.removeItem(at: overBudget.url) }
        let overInspection: M3MangaResourceInspectData = .absent(.init(
            transferId: "webp-over-budget",
            sha256: overBudget.sha256,
            bytes: Int64(overBudget.bytes),
            orientation: .init(),
            decodeProfile: .init(
                format: .webp,
                encodedWidth: 2_896,
                encodedHeight: 2_897,
                allocationClass: .scanline
            )
        ))
        do {
            _ = try await MangaImageDecoder.shared.decode(
                overBudget, inspection: overInspection, preferredWidth: 384
            )
            XCTFail("Expected WebP over 8_388_608 pixels to fail pixelBudget even when Core reports scanline")
        } catch let failure as MangaImageFailure {
            XCTAssertEqual(failure, .pixelBudget)
        }

        // 2048 * 4096 = 8_388_608 (exact fullFrame boundary -> succeeds)
        let atBoundary = try makeSyntheticImage(width: 2_048, height: 4_096)
        defer { try? FileManager.default.removeItem(at: atBoundary.url) }
        let boundaryInspection: M3MangaResourceInspectData = .absent(.init(
            transferId: "webp-at-boundary",
            sha256: atBoundary.sha256,
            bytes: Int64(atBoundary.bytes),
            orientation: .init(),
            decodeProfile: .init(
                format: .webp,
                encodedWidth: 2_048,
                encodedHeight: 4_096,
                allocationClass: .fullFrame
            )
        ))
        let decoded = try await MangaImageDecoder.shared.decode(
            atBoundary, inspection: boundaryInspection, preferredWidth: 384
        )
        XCTAssertEqual(decoded.encodedSize, CGSize(width: 2_048, height: 4_096))
    }

    private func makeSyntheticImage(width: Int, height: Int) throws -> MangaResourceFile {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let cgImage = context.makeImage() else {
            throw MangaImageFailure.decode
        }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data, UTType.png.identifier as CFString, 1, nil
        ) else {
            throw MangaImageFailure.decode
        }
        CGImageDestinationAddImage(destination, cgImage, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw MangaImageFailure.decode
        }
        let fileData = data as Data
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("manga-policy-\(UUID().uuidString.lowercased()).img")
        try fileData.write(to: url, options: .atomic)
        let digest = SHA256.hash(data: fileData).map { String(format: "%02x", $0) }.joined()
        return MangaResourceFile(url: url, bytes: fileData.count, sha256: digest, chunks: 1)
    }
}
