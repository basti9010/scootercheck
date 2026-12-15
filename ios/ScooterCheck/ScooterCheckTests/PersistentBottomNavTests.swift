import XCTest
@testable import ScooterCheck

/// Die untere Hauptnavigation darf nie hinter Sheets/FullScreenCovers verschwinden.
final class PersistentBottomNavTests: XCTestCase {
    private func contents(_ relative: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck")
            .appendingPathComponent(relative)
        return try String(contentsOf: root, encoding: .utf8)
    }

    func testContentViewKeepsGeneralTabBarWithoutSystemCovers() throws {
        let src = try contents("ContentView.swift")
        XCTAssertTrue(src.contains("safeAreaInset(edge: .bottom, spacing: 0) { ui50BottomChrome }"))
        XCTAssertTrue(src.contains("GeneralChromeTabBar("))
        XCTAssertTrue(src.contains("persistentChromeOverlays"))
        // Keine systemweiten Covers, die die Tab-Bar verdecken würden.
        XCTAssertFalse(src.contains(".fullScreenCover("))
        XCTAssertFalse(src.contains(".sheet(isPresented: $showFAQ)"))
        XCTAssertFalse(src.contains(".sheet(isPresented: $showSettings)"))
        XCTAssertFalse(src.contains(".sheet(item: $aktenDetailEntry)"))
    }

    func testDesignBriefRequiresPersistentBottomBar() throws {
        // Contract: AdaptiveTabBar dokumentiert safeAreaInset-Einbettung.
        let src = try contents("VehicleIntelligence/AdaptiveTabBar.swift")
        XCTAssertTrue(src.contains("safeAreaInset"))
        XCTAssertTrue(src.contains("GeneralChromeTabBar"))
    }
}
