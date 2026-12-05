import XCTest
@testable import ScooterCheck

/// Regression gates for FULL AUDIT / Core Diagnostics Stabilization (P0).
final class FullAuditCoreStabilizeTests: XCTestCase {

    // MARK: - Navigation / chrome source contracts

    func testContentViewHasTrennenAndNoSideMenu() throws {
        let src = try contents("ContentView.swift")
        XCTAssertTrue(src.contains("performIntentionalDisconnect"))
        XCTAssertTrue(src.contains("Trennen"))
        XCTAssertFalse(src.contains("sideMenuOverlay"))
        XCTAssertFalse(src.contains("Hamburger"))
        // Diagnoseablauf (Start/Suche/Auslese) bleibt auf Tab Prüfen.
        XCTAssertTrue(src.contains("case .home, .investigate, .result:"))
        XCTAssertTrue(src.contains("return .pruefen"))
        // Classic shell uses General tabs (not VehicleChromeTabBar while suppressVehicleHost).
        XCTAssertTrue(src.contains("ui50Nav.suppressVehicleHost"))
        XCTAssertTrue(src.contains("GeneralChromeTabBar("))
        // Untere Hauptnavigation bleibt immer im safeAreaInset — keine EmptyView-Lücke im Fahrzeugmodus.
        XCTAssertTrue(src.contains("persistentChromeOverlays"))
        XCTAssertTrue(src.contains("dismissPersistentChromeOverlays"))
        XCTAssertFalse(src.contains("VehicleChromeHost owns its own tab bar"))
        XCTAssertFalse(src.contains("AnimatedSignalWaves("))
        XCTAssertFalse(src.contains("RotatingSonarIcon("))
        XCTAssertTrue(src.contains("homeRecentVehicleEntries"))
        XCTAssertTrue(src.contains("Alle anzeigen"))
        // Persist failures must announce / block leave.
        XCTAssertTrue(src.contains("persistCurrentSession(announce: true)"))
        XCTAssertTrue(src.contains("guard persistCurrentSession(announce: true) else { return }"))
    }

    func testVehicleChromeHostExposesDisconnect() throws {
        let src = try contents("VehicleIntelligence/VehicleChromeHost.swift")
        XCTAssertTrue(src.contains("onDisconnect"))
        XCTAssertTrue(src.contains("Trennen"))
        XCTAssertTrue(src.contains("confirmationDialog"))
    }

    func testAdminViewsRequireAdminGate() throws {
        let src = try contents("Auth/AdminViews.swift")
        XCTAssertTrue(src.contains("auth.requireAdmin()"))
        XCTAssertTrue(src.contains("requireServerAuth()"))
    }

    // MARK: - Evidence / Tracks

    func testWebappFwRegexDoesNotMatchLoneXSuffix() {
        // "1.2.3_X" previously matched via lone X — must not inflate evidence.
        XCTAssertFalse(
            TrackClassifier.matchesFwRegex("1.2.3_X", regex: TrackClassifier.webappFwRegex)
        )
        XCTAssertTrue(
            TrackClassifier.matchesFwRegex("1.2.3_XFW", regex: TrackClassifier.webappFwRegex)
        )
        XCTAssertTrue(
            TrackClassifier.matchesFwRegex("1.2.3_WEB", regex: TrackClassifier.webappFwRegex)
        )
    }

    func testStockRegionSuffixDoesNotTriggerTuningMarkers() {
        // EVID-03: Stock `_[A-Z]{2}` darf nicht als WA/SH-Tuning gelten.
        XCTAssertTrue(TrackClassifier.matchesFwRegex("1.2.3_DE", regex: TrackClassifier.stockFwRegex))
        XCTAssertFalse(TrackClassifier.matchesFwRegex("1.2.3_WA", regex: TrackClassifier.webappFwRegex))
        XCTAssertFalse(TrackClassifier.matchesFwRegex("1.2.3_SH", regex: TrackClassifier.shuFwRegex))
        XCTAssertTrue(TrackClassifier.matchesFwRegex("1.2.3_SHU", regex: TrackClassifier.shuFwRegex))
    }

    func testSerialRegionRequiresKnownF3Prefixes() {
        XCTAssertEqual(TrackClassifier.serialRegion(for: "1EFHE2515C0440"), .de)
        XCTAssertEqual(TrackClassifier.serialRegion(for: "1EFCE2515C0440"), .de)
        // Generic 1EF… without H/C must stay unknown (no speculative DE).
        XCTAssertEqual(TrackClassifier.serialRegion(for: "1EFZZ2515C0440"), .unknown)
    }

    func testFeatureFlagsKeepFindenAndFirmwareOff() {
        XCTAssertFalse(AppFeatureFlags.findenTabVisible)
        XCTAssertFalse(AppFeatureFlags.firmwareLabVisible)
        XCTAssertFalse(AppFeatureFlags.radarMapEnabled)
        XCTAssertEqual(
            AppFeatureFlags.visibleGeneralTabs.map(\.rawValue),
            ["pruefen", "fahrzeuge", "akten", "mehr"]
        )
    }

    func testScooterThumbSizesCentralized() {
        XCTAssertGreaterThanOrEqual(Theme.ScooterThumb.listWidth, 80)
        XCTAssertLessThanOrEqual(Theme.ScooterThumb.listWidth, 100)
        XCTAssertGreaterThanOrEqual(Theme.ScooterThumb.aktenWidth, 100)
        XCTAssertLessThanOrEqual(Theme.ScooterThumb.aktenWidth, 115)
        XCTAssertGreaterThanOrEqual(Theme.ScooterThumb.overviewWidth, 110)
        XCTAssertLessThanOrEqual(Theme.ScooterThumb.overviewWidth, 160)
    }

    func testScooterAssetsCatalogComplete() {
        XCTAssertEqual(ScooterThumbnailAsset.allCatalogNames.count, 12)
        XCTAssertEqual(ScooterThumbnailAsset.name(for: .ninebotF3), "scooter_f3pro")
        XCTAssertEqual(ScooterThumbnailAsset.name(fromModelText: "Unknown"), ScooterThumbnailAsset.generic)
    }

    func testAktenHierarchyUsesModelNotProtocolAsPrimary() throws {
        let src = try contents("History/ProtocolHistoryOverviewView.swift")
        XCTAssertTrue(src.contains("entry.profile.family.title"))
        XCTAssertTrue(src.contains("ScooterModelThumbnail("))
        // Protocol number remains secondary meta, not cardTitle headline.
        XCTAssertTrue(src.contains("// Untersuchungsnummer sekundär"))
    }

    func testSearchUsesCompactBluetoothIndicator() throws {
        let src = try contents("ContentView.swift")
        // Sonar vollständig durch kompakten BLE-Indikator ersetzt (5.1 Transfer-Animation).
        XCTAssertTrue(src.contains("CompactBluetoothSearchIndicator("))
        XCTAssertFalse(src.contains("PulsingSearchGraphic("))
        XCTAssertFalse(src.contains("SonarRadarView("))
        XCTAssertFalse(src.contains("size: count == 0 ? 220"))
    }

    func testBluetoothUsageStringsAreDiagnosticsOnly() throws {
        let plistURL = sourceRoot()
            .appendingPathComponent("Info.plist")
        let data = try Data(contentsOf: plistURL)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        let always = plist?["NSBluetoothAlwaysUsageDescription"] as? String ?? ""
        XCTAssertTrue(always.localizedCaseInsensitiveContains("Diagnosedaten")
            || always.localizedCaseInsensitiveContains("auszulesen"))
        XCTAssertFalse(always.localizedCaseInsensitiveContains("Wächter"))
        XCTAssertFalse(always.localizedCaseInsensitiveContains("Radar"))
        // Disabled Finden APIs may remain linked — keys must still exist.
        XCTAssertNotNil(plist?["NSLocationWhenInUseUsageDescription"])
        XCTAssertNotNil(plist?["NSCameraUsageDescription"])
    }

    // MARK: - Helpers

    private func contents(_ relative: String) throws -> String {
        try String(contentsOf: sourceRoot().appendingPathComponent(relative), encoding: .utf8)
    }

    private func sourceRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck")
    }
}
