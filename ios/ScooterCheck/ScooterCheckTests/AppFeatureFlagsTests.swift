import XCTest
@testable import ScooterCheck

final class AppFeatureFlagsTests: XCTestCase {
    func testPedelecAuslesenHiddenForPresentation() {
        XCTAssertFalse(AppFeatureFlags.pedelecAuslesenVisible)
    }

    func testCoreDiagnosticsRefocusHidesFindAndFirmwareLab() {
        XCTAssertTrue(AppFeatureFlags.coreDiagnosticsFocus)
        XCTAssertFalse(AppFeatureFlags.findenTabVisible)
        XCTAssertFalse(AppFeatureFlags.scooterRadarEnabled)
        XCTAssertFalse(AppFeatureFlags.geraetewaechterEnabled)
        XCTAssertFalse(AppFeatureFlags.signalFinderEnabled)
        XCTAssertFalse(AppFeatureFlags.radarMapEnabled)
        XCTAssertFalse(AppFeatureFlags.firmwareLabVisible)
        XCTAssertFalse(AppFeatureFlags.firmwareServerAnalysisEnabled)
        XCTAssertFalse(AppFeatureFlags.firmwareServerDiagnosticsVisible)
        XCTAssertFalse(AppFeatureFlags.anyFindModuleEnabled)
    }

    func testVisibleGeneralTabsArePruefenFahrzeugeAktenMehr() {
        let ids = AppFeatureFlags.visibleGeneralTabs.map(\.rawValue)
        XCTAssertEqual(ids, ["pruefen", "fahrzeuge", "akten", "mehr"])
        XCTAssertFalse(ids.contains("finden"))
        XCTAssertFalse(ids.contains("home"))
    }
}
