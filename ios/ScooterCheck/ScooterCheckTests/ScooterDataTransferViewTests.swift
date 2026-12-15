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

    func testPlainProgressUsesOnlyRealDumpCounters() {
        XCTAssertNil(DiagnosticPlainProgress.step(phase: .idle, dumpCurrent: nil, dumpTotal: nil))
        XCTAssertNil(DiagnosticPlainProgress.step(phase: .scanning, dumpCurrent: nil, dumpTotal: nil))
        XCTAssertNil(DiagnosticPlainProgress.step(phase: .connecting, dumpCurrent: nil, dumpTotal: nil)?.fraction)
        XCTAssertNil(DiagnosticPlainProgress.step(phase: .dumping, dumpCurrent: nil, dumpTotal: nil)?.fraction)
        let mid = DiagnosticPlainProgress.step(phase: .dumping, dumpCurrent: 33, dumpTotal: 66)
        XCTAssertEqual(mid?.fraction ?? -1, 0.5, accuracy: 0.001)
        XCTAssertEqual(DiagnosticPlainProgress.step(phase: .done, dumpCurrent: nil, dumpTotal: nil)?.fraction, 1)
    }

    func testPlainProgressHidesTechnicalTerms() {
        let phases: [BleClient.Phase] = [.connecting, .detecting, .handshake, .waitingButton, .dumping, .done]
        for phase in phases {
            let title = DiagnosticPlainProgress.step(phase: phase, dumpCurrent: 1, dumpTotal: 2)?.title ?? ""
            XCTAssertFalse(title.isEmpty, "\(phase)")
            for term in ["Enc2", "AUTH", "Register", "Stack", "0x", "Proto"] {
                XCTAssertFalse(title.contains(term), "\(phase): \(title)")
            }
        }
    }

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

    func testRegisterLineShowsCurrentRegisterOnlyWhileDumping() {
        XCTAssertEqual(
            DiagnosticPlainProgress.registerLine(phase: .dumping, statusMessage: "Lese vcu_g3_speed (41/66, u16)…"),
            "Register 41 von 66: vcu_g3_speed"
        )
        XCTAssertNil(DiagnosticPlainProgress.registerLine(phase: .dumping, statusMessage: "Lese Register…"))
        XCTAssertNil(DiagnosticPlainProgress.registerLine(phase: .done, statusMessage: "Lese vcu_g3_speed (41/66, u16)…"))
        XCTAssertNil(DiagnosticPlainProgress.registerLine(phase: .handshake, statusMessage: "Enc2 AUTH…"))
    }

    func testHomeShowsRegisterOnceAndPercentOnlyInPhone() throws {
        let src = try contents("ContentView.swift")
        XCTAssertTrue(src.contains("DiagnosticPlainProgress.registerLine("))
        XCTAssertFalse(src.contains("homePlainProgressBar"))
    }

    func testWordmarkIsWhiteScooterMintCheckEverywhere() throws {
        let pdf = try contents("Integrity/ProtocolPDF.swift")
        XCTAssertTrue(pdf.contains("drawText(\"Scooter\", at: brandY, font: titleFont(size: 22), color: Theme.UI.text)"))
        XCTAssertTrue(pdf.contains("drawText(\"Check\", at: brandY, font: titleFont(size: 22), color: Theme.UI.accent"))
        XCTAssertFalse(pdf.contains("drawText(\"Scooter\", at: brandY, font: titleFont(size: 26), color: Theme.UI.accent)"))
        XCTAssertTrue(try contents("Auth/AuthGateView.swift").contains("Wordmark(size: Theme.brandWordmark)"))
        XCTAssertTrue(try contents("SettingsView.swift").contains("Wordmark(size: Theme.cardTitle)"))
    }

    func testResultBarSavesPdfWithOneTapAndSharesReportOnlyByDefault() throws {
        let content = try contents("ContentView.swift")
        XCTAssertTrue(content.contains("title: \"PDF speichern\""))
        XCTAssertTrue(content.contains("savePDFToFiles()"))
        XCTAssertTrue(content.contains("FirmwareDocumentPickerPresenter.presentExport("))
        XCTAssertTrue(content.contains("Nur in der App speichern"))
        XCTAssertTrue(content.contains("includeAllFiles: shareAllFiles"))
        let picker = try contents("FirmwareForensics/FirmwareDocumentPicker.swift")
        XCTAssertTrue(picker.contains("UIDocumentPickerViewController(forExporting: [url], asCopy: true)"))
        let pdf = try contents("Integrity/ProtocolPDF.swift")
        XCTAssertTrue(pdf.contains("reportOnlyShareItems(from:"))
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
        // 5.2: Handy in der Szene zeigt eine große Prozentzahl statt drei ~4-pt-Balken.
        XCTAssertTrue(src.contains("overallProgress"))
        XCTAssertTrue(src.contains("percentSize"))
        XCTAssertFalse(src.contains("transferRow(title:"))
        // Letterbox-Fill 0x12171C entfernt (2.9: reines 2:1 ohne dunkle Balken).
        XCTAssertFalse(src.contains("0x12171C"))
        XCTAssertTrue(src.contains("0x6BDBC2"))
        XCTAssertTrue(src.contains("0x2A323A"))
        XCTAssertTrue(src.contains("travelDuration: Double = 5.0"))
        XCTAssertTrue(src.contains("CompactBluetoothSearchIndicator"))
        // 5.2 — neue Szene (KI-Standbild 1168×880), Anker aus dem Bild gemessen
        XCTAssertTrue(src.contains("sceneAspect: CGFloat = 1168.0 / 880.0"))
        XCTAssertTrue(src.contains("HStack(spacing: 0)"))
        XCTAssertTrue(src.contains("Text(\"Scooter\")"))
        XCTAssertTrue(src.contains("Text(\"Check\")"))
        XCTAssertTrue(src.contains("Premium Diagnostic Animation 2.9"))
        XCTAssertTrue(src.contains("streamOrigin = CGPoint(x: 0.43664, y: 0.72159)"))
        XCTAssertTrue(src.contains("receive = CGPoint(x: 0.6781"))
        XCTAssertTrue(src.contains("phoneContent"))
        XCTAssertTrue(src.contains("diag_right_module_glow_mask"))
        XCTAssertTrue(src.contains("diag_phone_receive_mask"))
        XCTAssertTrue(src.contains("diag_phone_ui_clip_mask"))
        XCTAssertTrue(src.contains("arcLengthSamples"))
        XCTAssertTrue(src.contains("0.032"))
        XCTAssertTrue(src.contains("streamPathsLocal"))
        XCTAssertTrue(src.contains("aspectRatio(Layout.sceneAspect"))
        XCTAssertTrue(src.contains("qaGlowEnvelope"))
        XCTAssertTrue(src.contains("forcedEnvelope"))
        XCTAssertTrue(src.contains("colorMultiply"))
        XCTAssertTrue(src.contains("PhoneReceiveGlowLayer"))
        XCTAssertTrue(src.contains("PhoneDesign"))
        XCTAssertTrue(src.contains("phoneDisplayDesign"))
        XCTAssertTrue(src.contains("scaleEffect"))
        XCTAssertTrue(src.contains("cardHeight: CGFloat = size.height * 0.175"))
        XCTAssertTrue(src.contains("wordmarkWidthFactor: CGFloat = 0.94"))
        XCTAssertTrue(src.contains("plusLighter"))
        XCTAssertTrue(src.contains(".shadow("))
        XCTAssertFalse(src.contains("ellipseIn"))
        // 5.2: Drei Symbol-Balken im Handy ersetzt durch eine große Prozentzahl.
        XCTAssertTrue(src.contains("design: .rounded"))
        XCTAssertTrue(src.contains("monospacedDigit()"))
        XCTAssertFalse(src.contains("cylinder.split.1x2"))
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
        // 5.2: neue, vom Owner gewählte Szene (diag_unified_scene.png) — keine Retusche.
        let catalog = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck/Assets.xcassets/diag_unified_scene.imageset/diag_unified_scene.png")
        XCTAssertTrue(FileManager.default.fileExists(atPath: catalog.path))
        let attrs = try FileManager.default.attributesOfItem(atPath: catalog.path)
        let size = attrs[.size] as? NSNumber
        XCTAssertEqual(size?.intValue, 995_535, "Scene must stay byte-identical to the chosen 5.2 asset")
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

        // 2:1-Frame ohne Letterbox-Balken (Höhe = Breite/2).
        func renderCard(
            _ name: String,
            width: CGFloat,
            scale: CGFloat,
            ecu: Double?,
            veh: Double?,
            bat: Double?,
            state: DiagnosticAnimationState,
            demo: Bool = false,
            glow: Double? = nil,
            heightCap: CGFloat = 220
        ) throws {
            let view = ScooterDataTransferView(
                ecuProgress: ecu,
                vehicleProgress: veh,
                batteryProgress: bat,
                isTransferring: state == .reading || state == .connecting,
                animationState: state,
                statusText: demo ? "DEMO Auslesevorschau" : "",
                height: heightCap,
                designPreviewLoop: demo,
                qaGlowEnvelope: glow
            )
            .frame(width: width)
            .fixedSize(horizontal: false, vertical: true)

            let renderer = ImageRenderer(content: view)
            renderer.scale = scale
            guard let image = renderer.uiImage, let data = image.pngData() else {
                XCTFail("ImageRenderer failed for \(name)")
                return
            }
            try data.write(to: dir.appendingPathComponent("diag_snapshot_\(name).png"))
            print("DIAG_SNAPSHOT \(dir.appendingPathComponent("diag_snapshot_\(name).png").path)")
        }

        for (name, state, demo, ecu, veh, bat) in specs {
            try renderCard(name, width: 390, scale: 3, ecu: ecu, veh: veh, bat: bat, state: state, demo: demo)
        }

        let xrSceneWidth: CGFloat = 414 - 2 * (Theme.Space.page + Theme.Space.cardPadding)
        try renderCard("iphone_xr_scanning", width: xrSceneWidth, scale: 2, ecu: nil, veh: nil, bat: nil, state: .scanning, heightCap: 200)
        try renderCard("iphone_se", width: 320, scale: 2, ecu: 0.8, veh: 0.4, bat: 0.15, state: .reading, heightCap: 200)
        try renderCard("iphone_pro_max", width: 430, scale: 2, ecu: 0.8, veh: 0.4, bat: 0.15, state: .reading, heightCap: 200)
        try renderCard("glow_min", width: 390, scale: 3, ecu: 1.0, veh: 0.5, bat: 0.2, state: .reading, glow: 0.05)
        try renderCard("glow_max", width: 390, scale: 3, ecu: 1.0, veh: 0.5, bat: 0.2, state: .reading, glow: 1.0)
        // Reduce Motion / Idle / Connecting Coverage
        try renderCard("connecting", width: 390, scale: 3, ecu: nil, veh: nil, bat: nil, state: .connecting)
        try renderCard("scanning", width: 390, scale: 3, ecu: nil, veh: nil, bat: nil, state: .scanning)

        try renderXRHomeSnapshot(in: dir)

        let marker = dir.appendingPathComponent("READY.txt")
        try "ok".write(to: marker, atomically: true, encoding: .utf8)
    }

    @MainActor
    private func renderXRHomeSnapshot(in directory: URL) throws {
        let size = CGSize(width: 414, height: 896)
        let parent = try XCTUnwrap(
            UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap { $0.windows }
                .first(where: { $0.isKeyWindow })?
                .rootViewController
        )
        let host = UIHostingController(rootView: ContentView()
            .environmentObject(AppSettings.shared)
            .environmentObject(AuthSessionStore.shared))
        host.overrideUserInterfaceStyle = .dark
        parent.addChild(host)
        let view = try XCTUnwrap(host.view)
        view.frame = CGRect(origin: .zero, size: size)
        parent.view.addSubview(view)
        host.didMove(toParent: parent)
        defer {
            host.willMove(toParent: nil)
            view.removeFromSuperview()
            host.removeFromParent()
        }

        view.layoutIfNeeded()
        // Match the XR portrait insets even when CI runs on a newer simulator.
        host.additionalSafeAreaInsets = UIEdgeInsets(
            top: 44 - view.safeAreaInsets.top,
            left: 0,
            bottom: 34 - view.safeAreaInsets.bottom,
            right: 0
        )
        view.setNeedsLayout()
        view.layoutIfNeeded()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            if !view.drawHierarchy(in: view.bounds, afterScreenUpdates: true) {
                view.layer.render(in: context.cgContext)
            }
        }
        let png = try XCTUnwrap(image.pngData())
        try png.write(to: directory.appendingPathComponent("diag_snapshot_iphone_xr_home.png"))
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
