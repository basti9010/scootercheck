import XCTest
@testable import ScooterCheck

final class ScooterThumbnailAssetTests: XCTestCase {
    func testEveryFamilyHasDedicatedAsset() {
        for family in ScooterFamily.allCases {
            let name = ScooterThumbnailAsset.name(for: family)
            XCTAssertNotEqual(name, "", family.rawValue)
            XCTAssertFalse(name.isEmpty)
            // Keine Familie darf stillschweigend auf ein falsches Max-G3-Bild fallen,
            // außer Max G3 selbst.
            if family != .maxG3 {
                XCTAssertNotEqual(name, "scooter_max_g3", family.rawValue)
            }
        }
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .zt3Pro), "scooter_zt3pro")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .maxG3), "scooter_max_g3")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .gt3), "scooter_gt3")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .maxG2), "scooter_max_g2")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .maxG30), "scooter_max_g30")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .ninebotF3), "scooter_f3pro")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .ninebotF), "scooter_f_series")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .ninebotE), "scooter_e_series")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .ninebotD), "scooter_d_series")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .xiaomiClassic), "scooter_xiaomi_classic")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .xiaomiRecent), "scooter_xiaomi_recent")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: nil as ScooterFamily?), ScooterThumbnailAsset.generic)
    }

    func testProfileMapping() {
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .maxG3D), "scooter_max_g3")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .zt3ProE), "scooter_zt3pro")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .maxG2D), "scooter_max_g2")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .gt3E), "scooter_gt3")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .ninebotF3D), "scooter_f3pro")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .xiaomiClassicD), "scooter_xiaomi_classic")
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .xiaomiRecentD), "scooter_xiaomi_recent")
    }

    func testLabelMapping() {
        XCTAssertEqual(
            ScooterThumbnailAsset.name(fromModelText: "Ninebot ZT3 Pro"),
            "scooter_zt3pro"
        )
        XCTAssertEqual(
            ScooterThumbnailAsset.name(fromModelText: "Ninebot Max G3 / MAX3"),
            "scooter_max_g3"
        )
        XCTAssertEqual(
            ScooterThumbnailAsset.name(fromModelText: "Segway SuperScooter GT3"),
            "scooter_gt3"
        )
        XCTAssertEqual(
            ScooterThumbnailAsset.name(fromModelText: "Ninebot Max G2"),
            "scooter_max_g2"
        )
        XCTAssertEqual(
            ScooterThumbnailAsset.name(fromModelText: "Ninebot F3 Pro"),
            "scooter_f3pro"
        )
        XCTAssertEqual(
            ScooterThumbnailAsset.name(fromModelText: "Unknown Scooter"),
            ScooterThumbnailAsset.generic
        )
    }

    func testCombinedResolverPrefersProfile() {
        XCTAssertEqual(
            ScooterThumbnailAsset.name(
                profile: .maxG3D,
                modelLabel: "Ninebot ZT3 Pro"
            ),
            "scooter_max_g3"
        )
    }

    func testReadoutSummariesPresent() {
        for family in ScooterFamily.allCases {
            XCTAssertFalse(family.readoutSummary.isEmpty, family.rawValue)
            XCTAssertFalse(family.supportNote.isEmpty, family.rawValue)
        }
    }
}
