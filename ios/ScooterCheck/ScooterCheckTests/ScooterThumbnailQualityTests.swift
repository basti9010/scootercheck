import XCTest
import UIKit
@testable import ScooterCheck

/// Pixel-level gates for normalized scooter thumbnails (not just name mapping).
final class ScooterThumbnailQualityTests: XCTestCase {

    private let canvas = 900
    private let alphaThr: UInt8 = 32

    func testCatalogAssetsExistAt900Square() {
        for name in ScooterThumbnailAsset.allCatalogNames {
            let img = UIImage(named: name)
            XCTAssertNotNil(img, name)
            guard let cg = img?.cgImage else { continue }
            XCTAssertEqual(cg.width, canvas, name)
            XCTAssertEqual(cg.height, canvas, name)
        }
    }

    func testNormalizedFillAndGroundLine() {
        for name in ScooterThumbnailAsset.allCatalogNames {
            guard let metrics = alphaMetrics(assetName: name) else {
                XCTFail("metrics nil \(name)")
                continue
            }
            XCTAssertGreaterThanOrEqual(max(metrics.fillW, metrics.fillH), 0.84, name)
            XCTAssertGreaterThanOrEqual(metrics.fillW * metrics.fillH, 0.42, name)
            // Ground line ≈ 5% from bottom
            XCTAssertGreaterThanOrEqual(metrics.marginBottom, 0.035, name)
            XCTAssertLessThanOrEqual(metrics.marginBottom, 0.085, name)
            // Horizontal centering
            XCTAssertLessThan(abs(metrics.marginLeft - metrics.marginRight), 0.04, name)
        }
    }

    func testOpaqueMeanLuminanceReadableOnDarkUI() {
        for name in ScooterThumbnailAsset.allCatalogNames {
            guard let lum = meanOpaqueLuminance(assetName: name) else {
                XCTFail("lum nil \(name)")
                continue
            }
            // After shadow-lift: readable on #12171C / #1D232A without neon edges.
            XCTAssertGreaterThanOrEqual(lum, 110, "\(name) lum=\(lum)")
            XCTAssertLessThanOrEqual(lum, 210, "\(name) lum=\(lum)")
        }
    }

    func testThumbnailViewHasNoInsetPadding() throws {
        let src = try String(
            contentsOf: URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("ScooterCheck/ScooterThumbnail.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(src.contains("scaledToFit()"))
        XCTAssertFalse(src.contains(".padding(6)"))
    }

    func testAktenThumbSizeBand() {
        XCTAssertGreaterThanOrEqual(Theme.ScooterThumb.aktenWidth, 100)
        XCTAssertLessThanOrEqual(Theme.ScooterThumb.aktenWidth, 115)
        XCTAssertGreaterThanOrEqual(Theme.ScooterThumb.aktenHeight, 80)
        XCTAssertLessThanOrEqual(Theme.ScooterThumb.aktenHeight, 100)
    }

    // MARK: - Pixel helpers

    private struct AlphaMetrics {
        var fillW: CGFloat
        var fillH: CGFloat
        var marginLeft: CGFloat
        var marginRight: CGFloat
        var marginTop: CGFloat
        var marginBottom: CGFloat
    }

    private func alphaMetrics(assetName: String) -> AlphaMetrics? {
        guard let cg = UIImage(named: assetName)?.cgImage else { return nil }
        let w = cg.width
        let h = cg.height
        guard let data = cg.dataProvider?.data, let ptr = CFDataGetBytePtr(data) else { return nil }
        let bpp = cg.bitsPerPixel / 8
        let bpr = cg.bytesPerRow
        let alphaInfo = cg.alphaInfo
        func alphaAt(x: Int, y: Int) -> UInt8 {
            let row = ptr + y * bpr + x * bpp
            switch alphaInfo {
            case .premultipliedLast, .last, .premultipliedFirst, .first:
                // Prefer last-byte alpha for RGBA; first for ARGB.
                if alphaInfo == .premultipliedFirst || alphaInfo == .first {
                    return row.pointee
                }
                return (row + (bpp - 1)).pointee
            default:
                return 255
            }
        }
        var minX = w, minY = h, maxX = -1, maxY = -1
        for y in 0..<h {
            for x in 0..<w {
                if alphaAt(x: x, y: y) >= alphaThr {
                    minX = min(minX, x)
                    maxX = max(maxX, x)
                    minY = min(minY, y)
                    maxY = max(maxY, y)
                }
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        let bw = CGFloat(maxX - minX + 1)
        let bh = CGFloat(maxY - minY + 1)
        let wf = CGFloat(w), hf = CGFloat(h)
        return AlphaMetrics(
            fillW: bw / wf,
            fillH: bh / hf,
            marginLeft: CGFloat(minX) / wf,
            marginRight: CGFloat(w - 1 - maxX) / wf,
            marginTop: CGFloat(minY) / hf,
            marginBottom: CGFloat(h - 1 - maxY) / hf
        )
    }

    private func meanOpaqueLuminance(assetName: String) -> CGFloat? {
        guard let cg = UIImage(named: assetName)?.cgImage else { return nil }
        let w = cg.width
        let h = cg.height
        // Draw into RGBA buffer for stable channel layout.
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(
            data: &buf,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var sum: CGFloat = 0
        var count: CGFloat = 0
        for i in stride(from: 0, to: buf.count, by: 4) {
            let a = buf[i + 3]
            guard a >= alphaThr else { continue }
            let r = CGFloat(buf[i])
            let g = CGFloat(buf[i + 1])
            let b = CGFloat(buf[i + 2])
            sum += 0.2126 * r + 0.7152 * g + 0.0722 * b
            count += 1
        }
        guard count > 0 else { return nil }
        return sum / count
    }
}
