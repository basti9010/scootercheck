import XCTest
import SwiftUI
import UIKit
@testable import ScooterCheck

/// Regression gates for Premium Diagnostic Animation 2.1.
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

    // MARK: - Animation state mapping

    func testAnimationStateFromBlePhases() {
        XCTAssertEqual(DiagnosticAnimationState.from(phase: .idle, isVehicleDump: false), .idle)
        XCTAssertEqual(DiagnosticAnimationState.from(phase: .scanning, isVehicleDump: false), .scanning)
        XCTAssertEqual(DiagnosticAnimationState.from(phase: .connecting, isVehicleDump: false), .connecting)
        XCTAssertEqual(DiagnosticAnimationState.from(phase: .dumping, isVehicleDump: true), .reading)
        XCTAssertEqual(DiagnosticAnimationState.from(phase: .dumping, isVehicleDump: false), .connecting)
        XCTAssertEqual(DiagnosticAnimationState.from(phase: .done, isVehicleDump: true), .completed)
        XCTAssertEqual(DiagnosticAnimationState.from(phase: .failed, isVehicleDump: false), .error)
    }

    func testDesignPreviewRampTiming() {
        XCTAssertEqual(DesignPreviewProgress.ecu(0), 0, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.ecu(2.5), 0.5, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.ecu(5), 1, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.vehicle(3), 0, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.vehicle(6), 0.5, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.battery(7), 0, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.battery(12), 1, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.battery(14), 1, accuracy: 0.001)
    }

    // MARK: - Integration contracts (source)

    func testTransferViewUsesPhotorealLayersNotGif() throws {
        let src = try contents("ScooterDataTransferView.swift")
        XCTAssertTrue(src.contains("struct ScooterDataTransferView"))
        XCTAssertTrue(src.contains("TimelineView"))
        XCTAssertTrue(src.contains("Canvas"))
        XCTAssertTrue(src.contains("accessibilityReduceMotion"))
        XCTAssertTrue(src.contains("scenePhase"))
        XCTAssertTrue(src.contains("diag_unified_scene"))
        XCTAssertTrue(src.contains("diag_pcb_glow_mask"))
        XCTAssertTrue(src.contains("PCBChipGlowLayer"))
        XCTAssertTrue(src.contains("DiagnosticAnimationState"))
        XCTAssertTrue(src.contains("designPreviewLoop"))
        XCTAssertTrue(src.contains("DEMO 15s"))
        XCTAssertFalse(src.contains("WKWebView"))
        XCTAssertFalse(src.lowercased().contains(".gif"))
        XCTAssertFalse(src.contains("stylizedScooter"))
        // Keine großen freischwebenden Glow-Kreise mehr als Primärtechnik
        XCTAssertFalse(src.contains("PCBGlowOverlay"))
        XCTAssertTrue(src.contains("Steuergeräte"))
        XCTAssertTrue(src.contains("Fahrzeugdaten"))
        XCTAssertTrue(src.contains("Batteriedaten"))
        XCTAssertTrue(src.contains("0x12171C"))
        XCTAssertTrue(src.contains("0x6BDBC2"))
        XCTAssertTrue(src.contains("0x2A323A")) // dunkle Balkenspur
        XCTAssertTrue(src.contains("CompactBluetoothSearchIndicator"))
    }

    func testPhotorealAssetsExistInCatalog() throws {
        let assets = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck/Assets.xcassets")
        for name in ["diag_unified_scene", "diag_pcb_glow_mask", "diag_phone_bezel", "diag_scooter_f3_cutaway"] {
            let png = assets
                .appendingPathComponent("\(name).imageset")
                .appendingPathComponent("\(name).png")
            XCTAssertTrue(FileManager.default.fileExists(atPath: png.path), name)
        }
    }

    func testContentViewWiresAnimationStates() throws {
        let src = try contents("ContentView.swift")
        XCTAssertTrue(src.contains("ScooterDataTransferView("))
        XCTAssertTrue(src.contains("animationState:"))
        XCTAssertTrue(src.contains("DiagnosticAnimationState.from"))
        XCTAssertTrue(src.contains("CompactBluetoothSearchIndicator("))
        XCTAssertTrue(src.contains("isVehicleDumpTransfer"))
        XCTAssertTrue(src.contains("dumpProgressTotal"))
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

    /// Echter Simulator-Render der Diagnosekarte (ImageRenderer) für CI-Artefakte.
    @MainActor
    func testRenderDiagnosticCardSnapshotsForCI() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("scootercheck-diag-snapshots", isDirectory: true)
        try? FileManager.default.removeItem(at: dir)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let specs: [(String, DiagnosticAnimationState, Bool, Double?, Double?, Double?)] = [
            ("idle", .idle, false, nil, nil, nil),
            ("reading", .reading, false, 1.0, 0.55, 0.25),
            ("demo", .reading, true, nil, nil, nil)
        ]

        for (name, state, demo, ecu, veh, bat) in specs {
            let view = ScooterDataTransferView(
                ecuProgress: ecu,
                vehicleProgress: veh,
                batteryProgress: bat,
                isTransferring: state == .reading,
                animationState: state,
                statusText: demo ? "DEMO 15s Auslesevorschau" : "",
                height: 220,
                designPreviewLoop: demo
            )
            .frame(width: 390, height: 260)
            .background(Color.black)

            let renderer = ImageRenderer(content: view)
            renderer.scale = 3
            guard let image = renderer.uiImage, let data = image.pngData() else {
                XCTFail("ImageRenderer failed for \(name)")
                continue
            }
            let url = dir.appendingPathComponent("diag_snapshot_\(name).png")
            try data.write(to: url)
            XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), name)
            print("DIAG_SNAPSHOT \(url.path)")
        }

        // Marker für CI-Find
        let marker = dir.appendingPathComponent("READY.txt")
        try "ok".write(to: marker, atomically: true, encoding: .utf8)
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
