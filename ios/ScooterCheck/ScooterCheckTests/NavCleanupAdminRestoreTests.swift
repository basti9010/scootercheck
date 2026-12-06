import XCTest
@testable import ScooterCheck

final class NavCleanupAdminRestoreTests: XCTestCase {
    func testWordmarkColorsScooterWhiteCheckMint() throws {
        let src = try String(
            contentsOf: sourceURL("ScootDesign.swift"),
            encoding: .utf8
        )
        // Scooter = textPrimary (weiß), Check = accent (mint)
        XCTAssertTrue(src.contains("Text(\"Scooter\").foregroundStyle(Theme.textPrimary)"))
        XCTAssertTrue(src.contains("Text(\"Check\").foregroundStyle(Theme.accent)"))
    }

    func testVisibleTabsArePruefenFahrzeugeAktenMehr() {
        XCTAssertEqual(
            AppFeatureFlags.visibleGeneralTabs.map(\.rawValue),
            ["pruefen", "fahrzeuge", "akten", "mehr"]
        )
    }

    func testAdminRoleDecodingIsCaseInsensitive() throws {
        let json = Data("""
        {"id":"1","email":"a@b.de","display_name":null,"role":"Admin","status":"active","created_at":"t","updated_at":"t","approved_at":null}
        """.utf8)
        let user = try JSONDecoder().decode(AuthUser.self, from: json)
        XCTAssertTrue(user.isAdmin)
    }

    private func sourceURL(_ relative: String) -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck")
            .appendingPathComponent(relative)
    }
}
