import XCTest
@testable import ScooterCheck

/// Regression gates — globale UI-Verdichtung (ScooterCheck 5.1).
final class GlobalUICompactionTests: XCTestCase {

    func testTabBarTokensMatchDesignBand() {
        XCTAssertGreaterThanOrEqual(Theme.Chrome.TabBar.contentHeight, 54)
        XCTAssertLessThanOrEqual(Theme.Chrome.TabBar.contentHeight, 58)
        XCTAssertGreaterThanOrEqual(Theme.Chrome.TabBar.iconSize, 21)
        XCTAssertLessThanOrEqual(Theme.Chrome.TabBar.iconSize, 23)
        XCTAssertEqual(Theme.Chrome.TabBar.iconLabelSpacing, 3)
        XCTAssertGreaterThanOrEqual(Theme.Control.buttonMinHeight, 44)
    }

    func testHeaderTokensCompact() {
        XCTAssertEqual(Theme.Chrome.headerHeight, 46)
        XCTAssertEqual(Theme.Chrome.navHeaderHeight, 46)
        XCTAssertEqual(Theme.Icon.headerAction, 18)
        XCTAssertEqual(Theme.Icon.nav, 18)
        XCTAssertEqual(Theme.Icon.tab, 22)
        XCTAssertEqual(Theme.Control.toolbarIconHit, 44)
        XCTAssertEqual(Theme.Control.compactRowVertical, 8)
    }

    func testAdaptiveTabBarUsesCentralTokens() throws {
        let src = try contents("VehicleIntelligence/AdaptiveTabBar.swift")
        XCTAssertTrue(src.contains("Theme.Chrome.TabBar.contentHeight"))
        XCTAssertTrue(src.contains("Theme.Chrome.TabBar.iconSize"))
        XCTAssertTrue(src.contains("Theme.tabLabel"))
        XCTAssertTrue(src.contains("Theme.Chrome.TabBar.inactive"))
        XCTAssertTrue(src.contains("Theme.accent"))
        // Kein doppeltes Bottom-Padding neben Safe-Area-Inset
        XCTAssertFalse(src.contains("padding(.bottom, Theme.Space.sm)"))
        XCTAssertFalse(src.contains("padding(.vertical, Theme.Space.sm)"))
    }

    func testAdminUsersUsesCardsNotClippingListRows() throws {
        let src = try contents("Auth/AdminViews.swift")
        XCTAssertTrue(src.contains("struct AdminUsersView"))
        XCTAssertTrue(src.contains("userCard("))
        XCTAssertTrue(src.contains("LazyVStack"))
        XCTAssertTrue(src.contains("Theme.Radius.medium"))
        // Ursache Clipping: List-Row-Background — darf in Users-View nicht mehr die Karten clippen
        let usersSlice = usersViewSlice(src)
        XCTAssertFalse(usersSlice.contains("listRowBackground(Theme.card)"))
        XCTAssertFalse(usersSlice.contains("userRow("))
        // Ein Aktions-Menü; Zeile tippbar via NavigationLink (kein List-Disclosure)
        XCTAssertTrue(usersSlice.contains("Image(systemName: \"ellipsis\")"))
        XCTAssertTrue(usersSlice.contains("NavigationLink"))
        XCTAssertTrue(usersSlice.contains("ScrollView"))
    }

    func testVehicleChromeTabBarViaSafeAreaInset() throws {
        let src = try contents("VehicleIntelligence/VehicleChromeHost.swift")
        XCTAssertTrue(src.contains("safeAreaInset(edge: .bottom"))
        XCTAssertTrue(src.contains("VehicleChromeTabBar("))
    }

    func testFindSubpageHeaderDefaultsToPageTitle() throws {
        let src = try contents("Theme.swift")
        XCTAssertTrue(src.contains("var titleFont: Font = Theme.pageTitle"))
        XCTAssertTrue(src.contains("titleFont: Font = Theme.pageTitle"))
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

    private func usersViewSlice(_ src: String) -> String {
        guard let start = src.range(of: "struct AdminUsersView") else { return "" }
        let rest = String(src[start.lowerBound...])
        if let end = rest.range(of: "struct AdminDomainsView") {
            return String(rest[..<end.lowerBound])
        }
        return rest
    }
}
