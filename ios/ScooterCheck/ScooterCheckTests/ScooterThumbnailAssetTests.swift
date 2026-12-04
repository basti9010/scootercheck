import XCTest
@testable import ScooterCheck

final class ScooterThumbnailAssetTests: XCTestCase {
    func testPendingAssetsAlwaysResolveGeneric() {
        XCTAssertTrue(ScooterThumbnailAsset.vehicleAssetsPending)
        for family in ScooterFamily.allCases {
            XCTAssertEqual(
                ScooterThumbnailAsset.name(for: family),
                ScooterThumbnailAsset.generic,
                family.rawValue
            )
        }
        XCTAssertEqual(ScooterThumbnailAsset.name(for: nil as ScooterFamily?), ScooterThumbnailAsset.generic)
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .maxG3D), ScooterThumbnailAsset.generic)
        XCTAssertEqual(
            ScooterThumbnailAsset.name(fromModelText: "Ninebot ZT3 Pro"),
            ScooterThumbnailAsset.generic
        )
        XCTAssertEqual(
            ScooterThumbnailAsset.name(profile: .maxG3D, modelLabel: "Ninebot ZT3 Pro"),
            ScooterThumbnailAsset.generic
        )
    }

    func testFamilyMapsRetainedForFutureActivation() {
        XCTAssertEqual(ScooterThumbnailAsset.resolvedFamilyAsset(for: .zt3Pro), "scooter_zt3pro")
        XCTAssertEqual(ScooterThumbnailAsset.resolvedFamilyAsset(for: .maxG3), "scooter_max_g3")
        XCTAssertEqual(ScooterThumbnailAsset.resolvedFamilyAsset(for: .gt3), "scooter_gt3")
        XCTAssertEqual(ScooterThumbnailAsset.resolvedFamilyAsset(for: .maxG2), "scooter_max_g2")
        XCTAssertEqual(ScooterThumbnailAsset.resolvedFamilyAsset(for: .maxG30), "scooter_max_g30")
        XCTAssertEqual(ScooterThumbnailAsset.resolvedFamilyAsset(for: .ninebotF3), "scooter_f3pro")
        XCTAssertEqual(ScooterThumbnailAsset.resolvedFamilyAsset(for: .ninebotF), "scooter_f_series")
        XCTAssertEqual(ScooterThumbnailAsset.resolvedFamilyAsset(for: .ninebotE), "scooter_e_series")
        XCTAssertEqual(ScooterThumbnailAsset.resolvedFamilyAsset(for: .ninebotD), "scooter_d_series")
        XCTAssertEqual(ScooterThumbnailAsset.resolvedFamilyAsset(for: .xiaomiClassic), "scooter_xiaomi_classic")
        XCTAssertEqual(ScooterThumbnailAsset.resolvedFamilyAsset(for: .xiaomiRecent), "scooter_xiaomi_recent")
        XCTAssertEqual(ScooterThumbnailAsset.resolvedFamilyAsset(for: nil), ScooterThumbnailAsset.generic)
        XCTAssertFalse(ScooterThumbnailAsset.familyAssetNames.isEmpty)
        XCTAssertFalse(ScooterThumbnailAsset.labelMatchers.isEmpty)
    }

    func testReadoutSummariesPresent() {
        for family in ScooterFamily.allCases {
            XCTAssertFalse(family.readoutSummary.isEmpty, family.rawValue)
            XCTAssertFalse(family.supportNote.isEmpty, family.rawValue)
        }
    }
}
