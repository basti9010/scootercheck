import XCTest
@testable import ScooterCheck

/// Gates for P1 global compact navigation header (ScooterCheck 5.1).
final class CompactNavigationHeaderTests: XCTestCase {

    func testHeaderHeightWithinCompactBand() {
        XCTAssertGreaterThanOrEqual(Theme.Chrome.headerHeight, 44)
        XCTAssertLessThanOrEqual(Theme.Chrome.headerHeight, 48)
        XCTAssertEqual(Theme.Chrome.navHeaderHeight, Theme.Chrome.headerHeight)
        XCTAssertEqual(Theme.Icon.nav, 18)
        XCTAssertEqual(Theme.Icon.headerAction, 18)
        XCTAssertEqual(Theme.Control.toolbarIconHit, 44)
        XCTAssertEqual(Theme.Control.backHit, 44)
    }

    func testCentralComponentsExist() throws {
        let design = try contents("ScootDesign.swift")
        XCTAssertTrue(design.contains("struct ScootNavIconButton"))
        XCTAssertTrue(design.contains("struct ScootCompactNavHeader"))
        XCTAssertTrue(design.contains("enum ScootNavigationChrome"))
        XCTAssertTrue(design.contains("func scootCompactNavigationBar"))
        XCTAssertTrue(design.contains("navigationBarTitleDisplayMode(.inline)"))
        XCTAssertTrue(design.contains("toolbarColorScheme(.dark, for: .navigationBar)"))
        // Kein iOS-17-only Back-Button-Mode — CI-SDK kennt die SwiftUI-API nicht zuverlässig.
        XCTAssertFalse(design.contains("navigationBarBackButtonDisplayMode("))
        XCTAssertTrue(design.contains("applyGlobalAppearance"))
        // Kein Kreis-/Schatten-Chrome am Nav-Icon
        let iconSlice = scootNavIconSlice(design)
        XCTAssertFalse(iconSlice.contains("clipShape(Circle"))
        XCTAssertFalse(iconSlice.contains("shadow("))
        XCTAssertTrue(iconSlice.contains("Theme.Icon.nav"))
        XCTAssertTrue(iconSlice.contains("Theme.accent"))
    }

    func testAppAppliesGlobalNavAppearance() throws {
        let src = try contents("ScooterCheckApp.swift")
        XCTAssertTrue(src.contains("ScootNavigationChrome.applyGlobalAppearance()"))
    }

    func testFindSubpageHeaderUsesCentralChrome() throws {
        let src = try contents("Theme.swift")
        XCTAssertTrue(src.contains("ScootCompactNavHeader("))
        XCTAssertTrue(src.contains("ScootNavIconButton("))
        XCTAssertTrue(src.contains("chevron.left"))
    }

    func testKeySurfacesUseCompactNavBar() throws {
        let settings = try contents("SettingsView.swift")
        XCTAssertTrue(settings.contains("scootCompactNavigationBar(\"Einstellungen\")"))
        let faq = try contents("FAQView.swift")
        XCTAssertTrue(faq.contains("scootCompactNavigationBar("))
        let admin = try contents("Auth/AdminViews.swift")
        XCTAssertTrue(admin.contains("scootCompactNavigationBar(\"Administration\")"))
        XCTAssertTrue(admin.contains("scootCompactNavigationBar(\"Benutzerverwaltung\")"))
        let privacy = try contents("PrivacyView.swift")
        XCTAssertTrue(privacy.contains("scootCompactNavigationBar(\"Datenschutz\")"))
    }

    // MARK: - Helpers

    private func contents(_ relative: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck")
            .appendingPathComponent(relative)
        return try String(contentsOf: root, encoding: .utf8)
    }

    private func scootNavIconSlice(_ src: String) -> String {
        guard let start = src.range(of: "struct ScootNavIconButton") else { return "" }
        let rest = String(src[start.lowerBound...])
        if let end = rest.range(of: "struct ScootCompactNavHeader") {
            return String(rest[..<end.lowerBound])
        }
        return String(rest.prefix(800))
    }
}
