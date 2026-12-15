import XCTest
@testable import ScooterCheck

final class PowerCycleRestartCheckTests: XCTestCase {
    private func reading(limit: Double, start: Double) -> IntegrityReading {
        IntegrityReading(
            serialDisplay: "1K1DA2616P1917",
            speedLimitKmh: limit,
            startSpeedKmh: start,
            fwMcu: "1.5.2",
            fwVcu: "1.5.5"
        )
    }

    func testChangedLimitAfterRestartIsFlagged() {
        let a = reading(limit: 32, start: 0)
        let b = reading(limit: 22, start: 5)
        let report = PowerCycleAnalyzer.compare(scanA: a, scanB: b, profile: .zt3ProD)
        let changed = PowerCycleAnalyzer.settingsChangedAfterRestart(report.rows).map(\.markerID)
        XCTAssertTrue(changed.contains("speed.limit"))
        XCTAssertTrue(changed.contains("zero.start"))
        XCTAssertFalse(changed.contains("fw.mcu"))
        XCTAssertTrue(report.summary.hasPrefix("Nach Neustart geändert"))
    }

    func testUnchangedSettingsNotFlagged() {
        let a = reading(limit: 22, start: 5)
        let report = PowerCycleAnalyzer.compare(scanA: a, scanB: a, profile: .zt3ProD)
        XCTAssertTrue(PowerCycleAnalyzer.settingsChangedAfterRestart(report.rows).isEmpty)
        XCTAssertTrue(report.summary.hasPrefix("Power-Cycle:"))
    }
}
