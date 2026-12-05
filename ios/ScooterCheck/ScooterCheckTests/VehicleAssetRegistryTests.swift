import XCTest
@testable import ScooterCheck

final class VehicleAssetRegistryTests: XCTestCase {
    func testPendingAssetsForceGenericResolver() {
        XCTAssertTrue(ScooterThumbnailAsset.vehicleAssetsPending)
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .zt3Pro), ScooterThumbnailAsset.generic)
        XCTAssertEqual(ScooterThumbnailAsset.name(fromModelText: "Max G3 DE"), ScooterThumbnailAsset.generic)
    }

    func testVehicleAssetsJSONDocumentsPendingPolicy() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("design/ui-5.0/vehicle-assets.json")
        let data = try Data(contentsOf: url)
        let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        XCTAssertEqual(obj?["registryVersion"] as? String, "2.0")
        let policy = obj?["approvalPolicy"] as? [String: Any]
        XCTAssertEqual(policy?["shipApprovedOnly"] as? Bool, true)
        let counts = obj?["counts"] as? [String: Any]
        XCTAssertEqual(counts?["approved"] as? Int, 0)
        XCTAssertGreaterThan(counts?["pending"] as? Int ?? 0, 0)
        let fallback = obj?["fallback"] as? [String: Any]
        XCTAssertEqual(fallback?["existingAppAsset"] as? String, "scooter_generic")
    }
}
