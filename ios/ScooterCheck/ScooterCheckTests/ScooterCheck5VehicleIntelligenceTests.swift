import XCTest
@testable import ScooterCheck

final class ScooterCheck5VehicleIntelligenceTests: XCTestCase {

    // MARK: - Capability registry

    func testG3FamilyMarksEnc2NordicAndDeepShfwSupported() {
        for profile in [ScooterProfile.maxG3D, .zt3ProD] {
            XCTAssertEqual(
                VehicleCapabilityRegistry.status(.enc2NordicGen2, for: profile),
                .supported,
                profile.rawValue
            )
            XCTAssertEqual(
                VehicleCapabilityRegistry.status(.deepShfwMarker, for: profile),
                .supported,
                profile.rawValue
            )
            XCTAssertEqual(
                VehicleCapabilityRegistry.status(.liveSpeed, for: profile),
                .supported,
                profile.rawValue
            )
        }
    }

    func testProto2FamilyMarksProto2PlainSupportedEnc2Unsupported() {
        for profile in [ScooterProfile.maxG30D, .ninebotFD] {
            XCTAssertEqual(
                VehicleCapabilityRegistry.status(.proto2Plain, for: profile),
                .supported,
                profile.rawValue
            )
            XCTAssertEqual(
                VehicleCapabilityRegistry.status(.enc2NordicGen2, for: profile),
                .unsupported,
                profile.rawValue
            )
        }
    }

    func testXiaomiMarks55AASupportedAndDeepShfwUnsupported() {
        XCTAssertEqual(
            VehicleCapabilityRegistry.status(.xiaomi55AA, for: .xiaomiClassicD),
            .supported
        )
        XCTAssertEqual(
            VehicleCapabilityRegistry.status(.deepShfwMarker, for: .xiaomiClassicD),
            .unsupported
        )
    }

    func testBatterySohAlwaysUnsupported() {
        for profile in ScooterProfile.allCases {
            XCTAssertEqual(
                VehicleCapabilityRegistry.status(.batterySohReported, for: profile),
                .unsupported,
                profile.rawValue
            )
        }
    }

    func testIsUsableTreatsPartialAsUsableUnsupportedAsNot() {
        XCTAssertTrue(VehicleCapabilityStatus.partial.isUsable)
        XCTAssertTrue(VehicleCapabilityStatus.supported.isUsable)
        XCTAssertFalse(VehicleCapabilityStatus.unsupported.isUsable)
        XCTAssertFalse(VehicleCapabilityStatus.unknown.isUsable)
    }

    func testConfigCapabilityNeverImpliesWritePurpose() {
        XCTAssertFalse(VehicleCapabilityRegistry.configCapabilityImpliesWrite)
        XCTAssertFalse(BleWriteGate.authorize(.vehicleManipulation))
    }

    // MARK: - Diagnostic quality

    func testLiveFactorySetsVehicleRegisterProvenance() {
        let value = DiagnosticValue.live(42, unit: "km/h", sourceId: "speed")
        XCTAssertEqual(value.quality, .live)
        XCTAssertEqual(value.provenance, .vehicleRegister)
        XCTAssertEqual(value.value, 42)
    }

    func testDerivedFactorySetsCalculationProvenance() {
        let value = DiagnosticValue.derived(100.0, unit: "W", sourceId: "power")
        XCTAssertEqual(value.quality, .derived)
        XCTAssertEqual(value.provenance, .calculation)
    }

    func testUnsupportedAndUnavailableHaveNilValue() {
        let a = DiagnosticValue<Int>.unsupported(unit: "%")
        let b = DiagnosticValue<Int>.unavailable(unit: "%")
        XCTAssertNil(a.value)
        XCTAssertNil(b.value)
        XCTAssertEqual(a.quality, .unsupported)
        XCTAssertEqual(b.quality, .unavailable)
    }

    func testIsPresentableNumericExcludesStaleUnavailableUnsupportedInvalid() {
        XCTAssertTrue(DiagnosticValueQuality.live.isPresentableNumeric)
        XCTAssertTrue(DiagnosticValueQuality.unverified.isPresentableNumeric)
        XCTAssertFalse(DiagnosticValueQuality.stale.isPresentableNumeric)
        XCTAssertFalse(DiagnosticValueQuality.unavailable.isPresentableNumeric)
        XCTAssertFalse(DiagnosticValueQuality.unsupported.isPresentableNumeric)
        XCTAssertFalse(DiagnosticValueQuality.invalid.isPresentableNumeric)
    }

    func testMarkStaleKeepsValueChangesQuality() {
        var value = DiagnosticValue.live(17, unit: "%")
        value.markStale()
        XCTAssertEqual(value.value, 17)
        XCTAssertEqual(value.quality, .stale)
    }

    func testMarkStaleOnNilValueBecomesUnavailable() {
        var value = DiagnosticValue<Int>.unavailable()
        value.markStale()
        XCTAssertNil(value.value)
        XCTAssertEqual(value.quality, .unavailable)
    }

    func testGermanLabelsNonEmptyForAllCases() {
        for quality in DiagnosticValueQuality.allCases {
            XCTAssertFalse(quality.germanLabel.isEmpty, quality.rawValue)
        }
    }

    // MARK: - Battery SoH honesty

    func testBatterySohUnsupportedWithoutHealth() {
        let reading = IntegrityReading(batteryPercent: 80, batteryVoltage: 36.1)
        let snap = BatteryIntelligenceSnapshot.from(reading: reading, profile: .maxG3D)
        XCTAssertNil(snap.stateOfHealthPercent.value)
        XCTAssertEqual(snap.stateOfHealthPercent.quality, .unsupported)
        XCTAssertEqual(snap.stateOfChargePercent.value, 80)
    }

    func testBatterySohUnverifiedWhenHealthPresent() {
        let reading = IntegrityReading(batteryHealth: 91)
        let snap = BatteryIntelligenceSnapshot.from(reading: reading, profile: .maxG3D)
        XCTAssertEqual(snap.stateOfHealthPercent.value, 91)
        XCTAssertEqual(snap.stateOfHealthPercent.quality, .unverified)
    }

    func testBatteryCellsFromDeepStatus() {
        var deep = DeepStatusSnapshot()
        deep.cellMillivolts = [3700, 3710, 3695]
        let reading = IntegrityReading(deepStatus: deep)
        let snap = BatteryIntelligenceSnapshot.from(reading: reading, profile: .maxG3D)
        XCTAssertEqual(snap.cellMillivolts.value, [3700, 3710, 3695])
        XCTAssertEqual(snap.cellMillivolts.quality, .stored)
    }

    func testBatterySnapshotMarkAllStaleFlipsPresentableValuesToStale() {
        let reading = IntegrityReading(batteryPercent: 55, batteryVoltage: 37.0, batteryHealth: 90)
        var snap = BatteryIntelligenceSnapshot.from(reading: reading, profile: .maxG3D)
        snap.markAllStale()
        XCTAssertEqual(snap.stateOfChargePercent.quality, .stale)
        XCTAssertEqual(snap.packVoltageV.quality, .stale)
        XCTAssertEqual(snap.stateOfHealthPercent.quality, .stale)
        XCTAssertEqual(snap.stateOfChargePercent.value, 55)
    }

    // MARK: - Telemetry gaps

    @MainActor
    func testTelemetryGapThresholdMarksGapAfterPrevious() {
        let recorder = TelemetryRecorder()
        recorder.gapThreshold = 1.0
        recorder.start(at: Date(timeIntervalSince1970: 100))
        var snap = LiveTelemetrySnapshot()
        snap.speedKmh = 12
        recorder.ingest(snap, at: Date(timeIntervalSince1970: 100))
        snap.speedKmh = 13
        recorder.ingest(snap, at: Date(timeIntervalSince1970: 104))
        let samples = recorder.activeSession?.samples ?? []
        XCTAssertEqual(samples.count, 2)
        XCTAssertFalse(samples[0].gapAfterPrevious)
        XCTAssertTrue(samples[1].gapAfterPrevious)
        XCTAssertEqual(samples[1].snapshot?.speedKmh, 13)
    }

    @MainActor
    func testMarkConnectionGapInsertsStaleEmptySampleAndNote() {
        let recorder = TelemetryRecorder()
        recorder.start()
        var snap = LiveTelemetrySnapshot()
        snap.speedKmh = 20
        recorder.ingest(snap)
        recorder.markConnectionGap(note: "drop")
        let samples = recorder.activeSession?.samples ?? []
        XCTAssertEqual(samples.count, 2)
        let gap = samples[1]
        XCTAssertTrue(gap.isConnectionGapMarker)
        XCTAssertNil(gap.snapshot)
        XCTAssertTrue(gap.gapAfterPrevious)
        XCTAssertEqual(gap.note, "drop")
    }

    @MainActor
    func testDoesNotIngestWhenNotRecording() {
        let recorder = TelemetryRecorder()
        var snap = LiveTelemetrySnapshot()
        snap.speedKmh = 5
        recorder.ingest(snap)
        XCTAssertNil(recorder.activeSession)
        XCTAssertEqual(recorder.sampleCount, 0)
    }

    @MainActor
    func testStartStopArchivesSessionWithEndedAt() {
        let recorder = TelemetryRecorder()
        let start = Date(timeIntervalSince1970: 50)
        let end = Date(timeIntervalSince1970: 60)
        recorder.start(at: start)
        recorder.stop(at: end)
        XCTAssertFalse(recorder.isRecording)
        XCTAssertEqual(recorder.archivedSessions.count, 1)
        XCTAssertEqual(recorder.archivedSessions[0].startedAt, start)
        XCTAssertEqual(recorder.archivedSessions[0].endedAt, end)
    }

    @MainActor
    func testRecorderDoesNotAuthorizeVehicleWrites() {
        XCTAssertFalse(BleWriteGate.authorize(.vehicleManipulation))
    }

    // MARK: - Navigation coordinator

    @MainActor
    func testEnterVehicleModeSwitchesChromeToVehicleAndSelectsLive() {
        let nav = AppNavigationCoordinator()
        nav.selectGeneral(.akten)
        nav.enterVehicleMode(profile: .maxG3D, peripheralId: UUID())
        XCTAssertEqual(nav.chromeMode, .vehicle)
        XCTAssertEqual(nav.vehicleTab, .live)
        XCTAssertFalse(nav.valuesMarkedStale)
    }

    @MainActor
    func testSelectVehicleIgnoredWhileGeneralChrome() {
        let nav = AppNavigationCoordinator()
        nav.selectVehicle(.daten)
        XCTAssertEqual(nav.vehicleTab, .live)
        XCTAssertEqual(nav.chromeMode, .general)
    }

    @MainActor
    func testIntentionalDisconnectRestoresPreviousGeneralTab() {
        let nav = AppNavigationCoordinator()
        nav.selectGeneral(.finden)
        nav.enterVehicleMode(profile: .maxG3D, peripheralId: UUID())
        nav.intentionalDisconnect()
        XCTAssertEqual(nav.chromeMode, .general)
        XCTAssertEqual(nav.generalTab, .finden)
        XCTAssertNil(nav.session.peripheralId)
        XCTAssertFalse(nav.valuesMarkedStale)
    }

    @MainActor
    func testUnexpectedDisconnectKeepsVehicleChromeMarksInterruptedAndStale() {
        let nav = AppNavigationCoordinator()
        nav.enterVehicleMode(profile: .maxG3D, peripheralId: UUID())
        nav.handleUnexpectedDisconnect()
        XCTAssertEqual(nav.chromeMode, .vehicle)
        XCTAssertTrue(nav.valuesMarkedStale)
        XCTAssertEqual(nav.interruptState, .interrupted)
    }

    @MainActor
    func testOfferReconnectOnlyFromInterrupted() {
        let nav = AppNavigationCoordinator()
        nav.offerReconnect()
        XCTAssertEqual(nav.interruptState, .none)
        nav.enterVehicleMode(profile: .maxG3D, peripheralId: nil)
        nav.handleUnexpectedDisconnect()
        nav.offerReconnect()
        XCTAssertEqual(nav.interruptState, .reconnectOffered)
    }

    @MainActor
    func testMarkLiveClearsStaleOnlyInVehicleMode() {
        let nav = AppNavigationCoordinator()
        nav.handleUnexpectedDisconnect()
        nav.markLive()
        XCTAssertFalse(nav.valuesMarkedStale)
        XCTAssertEqual(nav.chromeMode, .general)

        nav.enterVehicleMode(profile: .maxG3D, peripheralId: nil)
        nav.handleUnexpectedDisconnect()
        XCTAssertTrue(nav.valuesMarkedStale)
        nav.markLive()
        XCTAssertFalse(nav.valuesMarkedStale)
        XCTAssertEqual(nav.interruptState, .none)
    }

    // MARK: - Dashboard presets

    @MainActor
    func testDashboardPresetsAndPersistence() {
        let defaults = UserDefaults(suiteName: "scootercheck.ui50.tests.\(UUID().uuidString)")!
        let store = DashboardConfigurationStore(defaults: defaults)
        XCTAssertEqual(store.configuration.preset, .standard)
        store.applyPreset(.batterie)
        XCTAssertEqual(store.configuration.preset, .batterie)
        XCTAssertTrue(store.configuration.visibleCards.contains(.soh))

        let reloaded = DashboardConfigurationStore(defaults: defaults)
        XCTAssertEqual(reloaded.configuration.preset, .batterie)

        store.applyPreset(.werkstatt)
        store.applyPreset(.forensik)
        store.setCustomCards([.speed, .battery])
        XCTAssertEqual(store.configuration.preset, .custom)
        XCTAssertEqual(store.configuration.visibleCards, [.speed, .battery])
    }

    // MARK: - Expert filter

    @MainActor
    func testExpertInspectorFilter() {
        let store = ExpertInspectorStore()
        var reading = IntegrityReading(
            serialDisplay: "N4GS123",
            fwVcu: "1.2.3",
            batteryPercent: 77
        )
        store.rebuild(from: reading, profile: .maxG3D)
        XCTAssertFalse(store.parameters.isEmpty)
        store.query = "fwvcu"
        XCTAssertTrue(store.filtered.contains(where: { $0.sourceId == "fwVcu" }))
        store.query = "zzzz-missing"
        XCTAssertTrue(store.filtered.isEmpty)
    }

    func testUi50AdaptiveNavigationFlagEnabled() {
        XCTAssertTrue(AppFeatureFlags.ui50AdaptiveNavigation)
    }

    // MARK: - P0-REG-1 classic shell without disconnect

    @MainActor
    func testClassicShellPinKeepsVehicleSessionButHidesHost() {
        let nav = AppNavigationCoordinator()
        nav.enterVehicleMode(profile: .maxG3D, peripheralId: UUID())
        XCTAssertTrue(nav.presentsVehicleHost)
        nav.openClassicShellWhileConnected()
        XCTAssertEqual(nav.chromeMode, .vehicle)
        XCTAssertTrue(nav.isVehicleChrome)
        XCTAssertTrue(nav.suppressVehicleHost)
        XCTAssertFalse(nav.presentsVehicleHost)
        XCTAssertNotNil(nav.session.peripheralId)
    }

    /// TF readiness: Speichern/Export overflow must not be orphaned under UI 5.0 adaptive bottom chrome.
    func testUi50BottomChromeWiresResultActionPanel() throws {
        let root = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck")
        let url = root.appendingPathComponent("ContentView.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(source.contains("private var showsResultActionChrome: Bool"))
        XCTAssertTrue(source.contains("screen == .result && result != nil"))
        // Gate both classic-shell (vehicle tabs) and general-chrome paths.
        let gateHits = source.components(separatedBy: "if showsResultActionChrome").count - 1
        let elseGateHits = source.components(separatedBy: "else if showsResultActionChrome").count - 1
        XCTAssertGreaterThanOrEqual(gateHits + elseGateHits, 2)
        XCTAssertTrue(source.contains("resultActionPanel"))
    }

    @MainActor
    func testResumeVehicleHostClearsClassicPin() {
        let nav = AppNavigationCoordinator()
        nav.enterVehicleMode(profile: .maxG3D, peripheralId: UUID())
        nav.openClassicShellWhileConnected()
        nav.resumeVehicleHost(tab: .analyse)
        XCTAssertFalse(nav.suppressVehicleHost)
        XCTAssertTrue(nav.presentsVehicleHost)
        XCTAssertEqual(nav.vehicleTab, .analyse)
    }

    @MainActor
    func testSelectVehicleClearsClassicPin() {
        let nav = AppNavigationCoordinator()
        nav.enterVehicleMode(profile: .maxG3D, peripheralId: nil)
        nav.openClassicShellWhileConnected()
        nav.selectVehicle(.live)
        XCTAssertFalse(nav.suppressVehicleHost)
        XCTAssertEqual(nav.vehicleTab, .live)
    }

    // MARK: - Factory Intelligence

    func testFactoryIntelligenceListedStockTrust() {
        var reading = IntegrityReading()
        reading.fwVcu = "1.5.8" // in maxG3 stock catalog
        reading.fwBle = "0.3.14"
        reading.fwBms = "4.1.6.8"
        reading.fwMcu = "1.4.12"
        let hits = FactoryIntelligence.stockHits(reading: reading, profile: .maxG3D)
        XCTAssertFalse(hits.isEmpty)
        XCTAssertTrue(hits.contains(where: { $0.trust == .validatedOriginalFirmware }))
        // Notes remind: catalog match alone is not a manipulation proof.
        XCTAssertTrue(hits.contains(where: { $0.notes.contains(where: { $0.contains("Manipulationsnachweis") }) }))
        XCTAssertTrue(hits.contains(where: { $0.notes.contains(FactoryIntelligence.versionIsNotStockProof) }))
        // UI trust label is German; matchLabel uses StockFirmwareCatalog.Match.label (not raw enum).
        XCTAssertEqual(FactoryReferenceTrust.validatedOriginalFirmware.germanLabel, "Katalogtreffer (Serienliste)")
        XCTAssertTrue(hits.contains(where: { $0.matchLabel == "im Serienkatalog" }))
    }

    func testFactoryIntelligenceUnknownFamilyIsUnverifiedCatalog() {
        var reading = IntegrityReading()
        reading.fwVcu = "9.9.9"
        let hits = FactoryIntelligence.stockHits(reading: reading, profile: .gt3D)
        XCTAssertTrue(hits.contains(where: { $0.id.hasPrefix("catalog-") && $0.trust == .unverifiedAssumption }))
        XCTAssertEqual(FactoryReferenceTrust.unverifiedAssumption.germanLabel, "Unverifizierte Annahme")
    }

    func testFactoryIntelligenceVersionIsNotStockProofCopy() {
        XCTAssertTrue(FactoryIntelligence.versionIsNotStockProof.contains("keine Originalfirmware"))
        XCTAssertTrue(FactoryIntelligence.versionIsNotStockProof.contains("kein Manipulationsnachweis"))
    }

    // MARK: - D3/D4 chrome honesty (source contracts)

    func testLiveDashboardUsesSpeedometerAndEmDashForMissingSpeed() throws {
        let root = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck")
        let url = root.appendingPathComponent("VehicleIntelligence/VehicleModeViews.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(source.contains("Theme.speedometer"))
        XCTAssertTrue(source.contains("Theme.measurement"))
        XCTAssertTrue(source.contains("powerIsComputed"))
        XCTAssertTrue(source.contains("Berechnet"))
        // Missing speed must never fabricate 0.
        XCTAssertTrue(source.contains("guard let speed = telemetry.speedKmh else { return \"—\" }"))
        XCTAssertTrue(source.contains("sectionTitle: \"Fahrzeug\""))
        XCTAssertTrue(source.contains("sectionTitle: \"Aufzeichnung\""))
        XCTAssertTrue(source.contains("sectionTitle: \"Import\""))
        XCTAssertTrue(source.contains("IN_REVIEW — Design noch nicht freigegeben"))
        XCTAssertFalse(source.contains("BleWriteGate"))
    }

    func testHomeLandingWiresRealRecentsAndShortcuts() throws {
        let root = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck")
        let url = root.appendingPathComponent("ContentView.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(source.contains("Zuletzt verwendete Fahrzeuge"))
        XCTAssertTrue(source.contains("Letzte Untersuchungen"))
        XCTAssertTrue(source.contains("qualifiesAsKnownScooter"))
        XCTAssertTrue(source.contains("ScooterThumbnailAsset.name(for:"))
        XCTAssertTrue(source.contains("title: \"Verbinden\""))
        XCTAssertTrue(source.contains("title: \"Neue Untersuchung\""))
        XCTAssertTrue(source.contains("title: \"Firmware-Labor\""))
        XCTAssertTrue(source.contains("title: \"Akten\""))
        XCTAssertTrue(source.contains("title: \"Finden\""))
        XCTAssertFalse(source.contains("Beispielfahrzeug"))
    }
}
