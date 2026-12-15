import XCTest
@testable import ScooterCheck

/// UX Redesign 3.0 — M1/M2 Guardrails (keine Snapshot-/Device-Tests).
@MainActor
final class UXRedesign3Tests: XCTestCase {

    func testActionBarIdleBudgetIsCompact() {
        XCTAssertLessThanOrEqual(
            ScootResultActionBarMetrics.idleContentHeightBudget,
            72,
            "M2: idle Inhaltsbudget ≤ 72 pt (+ Safe Area)"
        )
        XCTAssertEqual(Theme.Control.buttonMinHeight, 44)
    }

    func testRadarScanTitlesAreDistinct() {
        let states: [BLERadarScanState] = [
            .radarActive, .bleScanActive, .backgroundScanLimited,
            .restoring, .bluetoothOff, .radarPaused, .radarEnded
        ]
        let titles = Set(states.map(\.compactTitle))
        XCTAssertGreaterThanOrEqual(titles.count, 5)
        XCTAssertEqual(BLERadarScanState.bleScanActive.compactTitle, "Aktiv suchend")
        XCTAssertEqual(BLERadarScanState.radarActive.compactTitle, "Session aktiv")
        XCTAssertEqual(BLERadarScanState.backgroundScanLimited.compactTitle, "Hintergrund eingeschränkt")
        XCTAssertEqual(BLERadarScanState.radarEnded.compactTitle, "Keine aktuelle Suche")
        // „Radar aktiv“ darf nicht mehr alle Zustände verdichten (UX 3.0 / VUX-50).
        XCTAssertFalse(states.contains { $0.compactTitle == "Radar aktiv" })
    }

    func testVerdictBadgeTitlesExist() {
        XCTAssertEqual(Theme.verdictBadgeTitle(.stock), "Keine Veränderung gefunden")
        XCTAssertEqual(Theme.verdictBadgeTitle(.hinweise), "Manipulationshinweis")
        XCTAssertEqual(Theme.verdictBadgeTitle(.eindeutig), "Eindeutige Abweichung")
    }

    func testExportKindsStillAvailable() {
        let kinds: [InvestigationExportKind] = [.rawData, .pdfReport, .jsonEvaluation, .fullPackage]
        XCTAssertEqual(kinds.count, 4)
    }

    func testReportSchemaVersionRemainsV2() {
        let result = IntegrityAnalyzer.demoResult(.stock, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "UX-3-PARITY"
        let doc = ProtocolReportBuilder.build(session: session, result: result)
        XCTAssertEqual(doc.schemaVersion, 2)
        XCTAssertFalse(doc.methodology.stepsPerformed.isEmpty)
    }
}
