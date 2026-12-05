import XCTest
@testable import ScooterCheck

/// Regression gates for freigegebene Datenübertragungs-Animation (ScooterCheck 5.1).
final class ScooterDataTransferViewTests: XCTestCase {

    // MARK: - Progress mapper (keine erfundenen Werte)

    func testMapperConnectingShowsIndeterminate() {
        let bars = ScooterTransferProgressMapper.bars(
            phase: .connecting,
            dumpCurrent: nil,
            dumpTotal: nil
        )
        XCTAssertNil(bars.ecu)
        XCTAssertNil(bars.vehicle)
        XCTAssertNil(bars.battery)
    }

    func testMapperDumpingWithoutCountersIsIndeterminateVehicleBattery() {
        let bars = ScooterTransferProgressMapper.bars(
            phase: .dumping,
            dumpCurrent: nil,
            dumpTotal: nil
        )
        XCTAssertEqual(bars.ecu, 1)
        XCTAssertNil(bars.vehicle)
        XCTAssertNil(bars.battery)
    }

    func testMapperDumpingEarlyFillsVehicleOnly() {
        let bars = ScooterTransferProgressMapper.bars(
            phase: .dumping,
            dumpCurrent: 10,
            dumpTotal: 100
        )
        XCTAssertEqual(bars.ecu, 1)
        XCTAssertEqual(bars.vehicle!, 10.0 / 55.0, accuracy: 0.001)
        XCTAssertEqual(bars.battery, 0)
    }

    func testMapperDumpingLateFillsBattery() {
        let bars = ScooterTransferProgressMapper.bars(
            phase: .dumping,
            dumpCurrent: 80,
            dumpTotal: 100
        )
        XCTAssertEqual(bars.ecu, 1)
        XCTAssertEqual(bars.vehicle, 1)
        XCTAssertEqual(bars.battery!, (0.80 - 0.55) / 0.45, accuracy: 0.001)
    }

    func testMapperDoneIsComplete() {
        let bars = ScooterTransferProgressMapper.bars(
            phase: .done,
            dumpCurrent: 100,
            dumpTotal: 100
        )
        XCTAssertEqual(bars.ecu, 1)
        XCTAssertEqual(bars.vehicle, 1)
        XCTAssertEqual(bars.battery, 1)
    }

    func testMapperNeverFabricatesPartialWithoutDumpCounters() {
        for phase in [BleClient.Phase.idle, .scanning, .failed] {
            let bars = ScooterTransferProgressMapper.bars(
                phase: phase,
                dumpCurrent: nil,
                dumpTotal: nil
            )
            XCTAssertNil(bars.ecu, "\(phase)")
            XCTAssertNil(bars.vehicle, "\(phase)")
            XCTAssertNil(bars.battery, "\(phase)")
        }
    }

    // MARK: - Integration contracts (source)

    func testTransferViewFileExistsAndUsesNativeCanvas() throws {
        let src = try contents("ScooterDataTransferView.swift")
        XCTAssertTrue(src.contains("struct ScooterDataTransferView"))
        XCTAssertTrue(src.contains("TimelineView"))
        XCTAssertTrue(src.contains("Canvas"))
        XCTAssertTrue(src.contains("accessibilityReduceMotion"))
        XCTAssertTrue(src.contains("scenePhase"))
        XCTAssertFalse(src.contains("WKWebView"))
        XCTAssertFalse(src.lowercased().contains(".gif"))
        // Freigegebene Labels / Farben
        XCTAssertTrue(src.contains("Steuergeräte"))
        XCTAssertTrue(src.contains("Fahrzeugdaten"))
        XCTAssertTrue(src.contains("Batteriedaten"))
        XCTAssertTrue(src.contains("0x12171C"))
        XCTAssertTrue(src.contains("0x6BDBC2"))
        XCTAssertTrue(src.contains("0x1D232A"))
        XCTAssertTrue(src.contains("CompactBluetoothSearchIndicator"))
    }

    func testContentViewReplacesSonarWithTransferDuringDump() throws {
        let src = try contents("ContentView.swift")
        XCTAssertTrue(src.contains("ScooterDataTransferView("))
        XCTAssertTrue(src.contains("CompactBluetoothSearchIndicator("))
        XCTAssertTrue(src.contains("isVehicleDumpTransfer"))
        XCTAssertTrue(src.contains("dumpProgressTotal"))
        // Sonar nicht mehr im Connecting-/Such-Pfad
        XCTAssertFalse(src.contains("SonarRadarView("))
        XCTAssertFalse(src.contains("PulsingSearchGraphic("))
        XCTAssertFalse(src.contains("StartHeroGraphic("))
        XCTAssertFalse(src.contains("sonarDiscoveryFlash"))
    }

    func testBleClientPublishesDumpProgress() throws {
        let src = try contents("Ninebot/BleClient.swift")
        XCTAssertTrue(src.contains("dumpProgressCurrent"))
        XCTAssertTrue(src.contains("dumpProgressTotal"))
        XCTAssertTrue(src.contains("dumpProgressCurrent = index + 1"))
    }

    // MARK: - Helpers

    private func contents(_ relative: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ScooterCheckTests
            .deletingLastPathComponent() // ScooterCheck
            .appendingPathComponent("ScooterCheck")
            .appendingPathComponent(relative)
        return try String(contentsOf: root, encoding: .utf8)
    }
}
