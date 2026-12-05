import XCTest
import CryptoKit
import Foundation

/// D1 — `design/ui-5.0/screens/manifest.json` must match on-disk JPEG SHA-256.
final class DesignReferenceManifestTests: XCTestCase {
    func testScreenManifestSHA256MatchesOnDisk() throws {
        let screensDir = try Self.screensDirectory()
        let manifestURL = screensDir.appendingPathComponent("manifest.json")
        let data = try Data(contentsOf: manifestURL)
        let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        XCTAssertEqual(obj?["status"] as? String, "VALIDATED")
        guard let screens = obj?["screens"] as? [[String: Any]] else {
            return XCTFail("manifest.screens missing")
        }
        XCTAssertEqual(screens.count, 10, "expected 10 JPEG references")
        var seen = Set<String>()
        for entry in screens {
            guard let file = entry["file"] as? String,
                  let expected = entry["sha256"] as? String else {
                return XCTFail("screen entry incomplete: \(entry)")
            }
            XCTAssertFalse(seen.contains(file))
            seen.insert(file)
            let url = screensDir.appendingPathComponent(file)
            XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), "missing \(file)")
            let bytes = try Data(contentsOf: url)
            let digest = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
            XCTAssertEqual(
                digest,
                expected,
                "SHA mismatch for \(file). Update manifest with documented previousSha256 if re-encoded."
            )
            XCTAssertGreaterThan(bytes.count, 10_000)
            if let w = entry["width"] as? Int, let h = entry["height"] as? Int {
                XCTAssertGreaterThan(w, 0)
                XCTAssertGreaterThan(h, 0)
            }
        }
    }

    func testPreviousShaAuditTrailPresentForChangedFiles() throws {
        let screensDir = try Self.screensDirectory()
        let data = try Data(contentsOf: screensDir.appendingPathComponent("manifest.json"))
        let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let screens = obj?["screens"] as? [[String: Any]] else {
            return XCTFail("manifest.screens missing")
        }
        let changed = screens.filter { ($0["shaChanged"] as? Bool) == true }
        XCTAssertFalse(changed.isEmpty, "expected compression-related SHA updates to be documented")
        for entry in changed {
            XCTAssertNotNil(entry["previousSha256"] as? String, "\(entry["file"] ?? "?")")
            XCTAssertNotNil(entry["changeReason"] as? String, "\(entry["file"] ?? "?")")
        }
    }

    private static func screensDirectory() throws -> URL {
        // ScooterCheckTests → ScooterCheck → ios → repo root → design/ui-5.0/screens
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let screens = repoRoot
            .appendingPathComponent("design", isDirectory: true)
            .appendingPathComponent("ui-5.0", isDirectory: true)
            .appendingPathComponent("screens", isDirectory: true)
        guard FileManager.default.fileExists(atPath: screens.path) else {
            struct Missing: Error {}
            throw Missing()
        }
        return screens
    }
}
