import XCTest
import SwiftUI
import UIKit
@testable import ScooterCheck

/// Regression gates for Premium Diagnostic Animation 2.6.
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

    func testDesignPreviewRampTiming20s() {
        // 2.4: 0–3 Chip, 3–9 ECU, 7–14 Fahrzeug, 12–18 Batterie, 18–20 Hold
        XCTAssertEqual(DesignPreviewProgress.ecu(2), 0, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.ecu(3), 0, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.ecu(6), 0.5, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.ecu(9), 1, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.vehicle(7), 0, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.vehicle(10.5), 0.5, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.battery(12), 0, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.battery(18), 1, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.battery(19), 1, accuracy: 0.001)
        XCTAssertEqual(DesignPreviewProgress.cycle, 20, accuracy: 0.001)
    }

    func testSceneSpaceAspectFitCentersContent() {
        let space = DiagnosticSceneSpace(container: CGSize(width: 400, height: 200), aspect: 2.0)
        // 400x200 matches 2:1 exactly
        XCTAssertEqual(space.content.height, 200, accuracy: 0.5)
        XCTAssertEqual(space.content.width, 400, accuracy: 0.5)
        XCTAssertEqual(space.origin.x, 0, accuracy: 0.5)
        XCTAssertEqual(space.origin.y, 0, accuracy: 0.5)
        let mapped = space.map(CGRect(x: 0.5, y: 0.5, width: 0.1, height: 0.1))
        XCTAssertEqual(mapped.midX, space.contentMidX + space.content.width * 0.05, accuracy: 1.0)
    }

    // MARK: - Integration contracts (source)

    func testTransferViewUsesSharedSceneSpaceNotScaledToFill() throws {
        let src = try contents("ScooterDataTransferView.swift")
        XCTAssertTrue(src.contains("struct ScooterDataTransferView"))
        XCTAssertTrue(src.contains("DiagnosticSceneSpace"))
        XCTAssertTrue(src.contains("scaledToFit"))
        XCTAssertFalse(src.contains("scaledToFill"))
        XCTAssertTrue(src.contains("TimelineView"))
        XCTAssertTrue(src.contains("Canvas"))
        XCTAssertTrue(src.contains("accessibilityReduceMotion"))
        XCTAssertTrue(src.contains("scenePhase"))
        XCTAssertTrue(src.contains("diag_unified_scene"))
        XCTAssertTrue(src.contains("diag_pcb_glow_mask"))
        XCTAssertTrue(src.contains("ComponentGlowLayer"))
        XCTAssertTrue(src.contains("DiagnosticAnimationState"))
        XCTAssertTrue(src.contains("designPreviewLoop"))
        XCTAssertTrue(src.contains("DEMO"))
        XCTAssertFalse(src.contains("WKWebView"))
        XCTAssertFalse(src.lowercased().contains(".gif"))
        XCTAssertFalse(src.contains("stylizedScooter"))
        XCTAssertFalse(src.contains("PCBGlowOverlay"))
        // True 0% — no forced min width of 5
        XCTAssertFalse(src.contains("max(5, g.size.width"))
        XCTAssertFalse(src.contains("max(4, g.size.width"))
        XCTAssertTrue(src.contains("0.000_1") || src.contains("clamped > 0"))
        XCTAssertTrue(src.contains("Steuergeräte"))
        XCTAssertTrue(src.contains("Fahrzeugdaten"))
        XCTAssertTrue(src.contains("Batteriedaten"))
        // Letterbox-Fill 0x12171C entfernt (2.9: reines 2:1 ohne dunkle Balken).
        XCTAssertFalse(src.contains("0x12171C"))
        XCTAssertTrue(src.contains("0x6BDBC2"))
        XCTAssertTrue(src.contains("0x2A323A"))
        XCTAssertTrue(src.contains("travelDuration: Double = 5.0"))
        XCTAssertTrue(src.contains("CompactBluetoothSearchIndicator"))
        // 2.9 — Micro-Polish auf Design-Lock Scene 2.6
        XCTAssertTrue(src.contains("sceneAspect: CGFloat = 2.0"))
        XCTAssertTrue(src.contains("HStack(spacing: 0)"))
        XCTAssertTrue(src.contains("Text(\"Scooter\")"))
        XCTAssertTrue(src.contains("Text(\"Check\")"))
        XCTAssertTrue(src.contains("Premium Diagnostic Animation 2.9"))
        XCTAssertTrue(src.contains("streamOrigin = CGPoint(x: 0.39177, y: 0.755355)"))
        XCTAssertTrue(src.contains("receive = CGPoint(x: 0.760992"))
        XCTAssertTrue(src.contains("phoneContent"))
        XCTAssertTrue(src.contains("diag_right_module_glow_mask"))
        XCTAssertTrue(src.contains("diag_phone_receive_mask"))
        XCTAssertTrue(src.contains("diag_phone_ui_clip_mask"))
        XCTAssertTrue(src.contains("arcLengthSamples"))
        XCTAssertTrue(src.contains("0.021"))
        XCTAssertTrue(src.contains("streamPathsLocal"))
        XCTAssertTrue(src.contains("aspectRatio(Layout.sceneAspect"))
        XCTAssertTrue(src.contains("qaGlowEnvelope"))
        XCTAssertTrue(src.contains("forcedEnvelope"))
        XCTAssertTrue(src.contains("colorMultiply"))
        XCTAssertTrue(src.contains("PhoneReceiveGlowLayer"))
        XCTAssertTrue(src.contains("PhoneDesign"))
        XCTAssertTrue(src.contains("phoneDisplayDesign"))
        XCTAssertTrue(src.contains("scaleEffect"))
        XCTAssertTrue(src.contains("cardHeight: CGFloat = size.height * 0.16"))
        XCTAssertTrue(src.contains("wordmarkWidthFactor: CGFloat = 0.88"))
        XCTAssertTrue(src.contains("symbolRenderingMode(.monochrome)"))
        XCTAssertTrue(src.contains("plusLighter"))
        XCTAssertTrue(src.contains(".shadow("))
        XCTAssertFalse(src.contains("ellipseIn"))
        XCTAssertTrue(src.contains("\"cpu\""))
        XCTAssertTrue(src.contains("cylinder.split.1x2"))
        XCTAssertTrue(src.contains("battery.100"))
        XCTAssertFalse(src.contains("studioAmbient"))
        XCTAssertFalse(src.contains("0.132"))
    }

    func testPhotorealAssetsExistInCatalog() throws {
        let assets = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck/Assets.xcassets")
        for name in [
            "diag_unified_scene",
            "diag_pcb_glow_mask",
            "diag_right_module_glow_mask",
            "diag_phone_receive_mask",
            "diag_phone_ui_clip_mask"
        ] {
            let png = assets
                .appendingPathComponent("\(name).imageset")
                .appendingPathComponent("\(name).png")
            XCTAssertTrue(FileManager.default.fileExists(atPath: png.path), name)
        }
    }

    func testUnifiedSceneMatchesDeliveredAssetSize() throws {
        // Byte-Größe der Owner-Lieferung 2.6 (diag_unified_scene.png) — keine Retusche.
        let catalog = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck/Assets.xcassets/diag_unified_scene.imageset/diag_unified_scene.png")
        XCTAssertTrue(FileManager.default.fileExists(atPath: catalog.path))
        let attrs = try FileManager.default.attributesOfItem(atPath: catalog.path)
        let size = attrs[.size] as? NSNumber
        XCTAssertEqual(size?.intValue, 1_808_428, "Scene must stay byte-identical to delivered 2.6 asset")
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
            ("reading_zero", .reading, false, 0.0, 0.0, 0.0),
            ("completed", .completed, false, 1.0, 1.0, 1.0),
            ("error", .error, false, 0.4, 0.2, nil),
            ("demo", .reading, true, nil, nil, nil)
        ]

        for (name, state, demo, ecu, veh, bat) in specs {
            let view = ScooterDataTransferView(
                ecuProgress: ecu,
                vehicleProgress: veh,
                batteryProgress: bat,
                isTransferring: state == .reading,
                animationState: state,
                statusText: demo ? "DEMO Auslesevorschau" : "",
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

        // Zusätzliche iPhone-Größen (compact / large)
        for (label, width) in [("iphone_se", CGFloat(320)), ("iphone_pro_max", CGFloat(430))] {
            let view = ScooterDataTransferView(
                ecuProgress: 0.8,
                vehicleProgress: 0.4,
                batteryProgress: 0.15,
                isTransferring: true,
                animationState: .reading,
                height: 200
            )
            .frame(width: width, height: 240)
            .background(Color.black)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            if let image = renderer.uiImage, let data = image.pngData() {
                try data.write(to: dir.appendingPathComponent("diag_snapshot_\(label).png"))
            }
        }

        // Modul-Glow min / max (native Detailaufnahmen)
        for (label, env) in [("glow_min", 0.05), ("glow_max", 1.0)] {
            let view = ScooterDataTransferView(
                ecuProgress: 1.0,
                vehicleProgress: 0.5,
                batteryProgress: 0.2,
                isTransferring: true,
                animationState: .reading,
                height: 220,
                qaGlowEnvelope: env
            )
            .frame(width: 390, height: 260)
            .background(Color.black)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 3
            if let image = renderer.uiImage, let data = image.pngData() {
                try data.write(to: dir.appendingPathComponent("diag_snapshot_\(label).png"))
            }
        }

        let marker = dir.appendingPathComponent("READY.txt")
        try "ok".write(to: marker, atomically: true, encoding: .utf8)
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
}
