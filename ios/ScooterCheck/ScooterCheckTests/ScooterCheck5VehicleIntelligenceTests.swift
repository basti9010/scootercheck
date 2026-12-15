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

    // MARK: - CSV-Export

    private func csvSession() -> TelemetryRecordingSession {
        let start = Date(timeIntervalSince1970: 1_000)
        var a = LiveTelemetrySnapshot()
        a.speedKmh = 18.4
        a.batteryPercent = 80
        a.voltageV = 41.25
        a.currentA = 6.5
        var b = LiveTelemetrySnapshot()
        b.speedKmh = 27.3
        b.batteryPercent = 79
        return TelemetryRecordingSession(
            startedAt: start,
            endedAt: start.addingTimeInterval(10),
            samples: [
                TelemetryRecordedSample(capturedAt: start, snapshot: a, gapAfterPrevious: false, isConnectionGapMarker: false, note: nil),
                TelemetryRecordedSample(capturedAt: start.addingTimeInterval(2), snapshot: nil, gapAfterPrevious: true, isConnectionGapMarker: true, note: "Verbindungsunterbrechung"),
                TelemetryRecordedSample(capturedAt: start.addingTimeInterval(5.5), snapshot: b, gapAfterPrevious: true, isConnectionGapMarker: false, note: "Lücke; > 3s"),
            ],
            notes: []
        )
    }

    func testCSVUsesGermanFormatAndMarksSpeedOverAllowedLimit() {
        let csv = TelemetryCSVExporter.csv(
            session: csvSession(),
            context: TelemetryCSVContext(vehicleName: "Max G3", serialNumber: "N4GTEST1", allowedSpeedKmh: 22),
            timeZone: TimeZone(identifier: "UTC")!
        )
        let lines = csv.components(separatedBy: "\r\n")
        XCTAssertTrue(lines.contains("Seriennummer;N4GTEST1"))
        XCTAssertTrue(lines.contains("Höchstwert km/h;27,3"))
        XCTAssertTrue(lines.contains("Messpunkte über zulässig;1"))
        XCTAssertTrue(lines.contains(TelemetryCSVExporter.columns.joined(separator: ";")))
        XCTAssertTrue(lines.contains("1970-01-01 00:16:40.000;0,0;18,4;nein;80;41,25;6,50;;;;;;;;"))
        XCTAssertTrue(lines.contains { $0.hasPrefix("1970-01-01 00:16:45.500;5,5;27,3;ja;79;") })
        // Lücke bleibt leer, nichts wird aufgefüllt.
        XCTAssertTrue(lines.contains("1970-01-01 00:16:42.000;2,0;;;;;;;;;;;;Verbindung;Verbindungsunterbrechung"))
        // Feld mit Semikolon wird gequotet.
        XCTAssertTrue(csv.contains("\"Lücke; > 3s\""))
    }

    func testCSVEscapesFormulaInjection() {
        XCTAssertEqual(TelemetryCSVExporter.escape("=HYPERLINK()"), "'=HYPERLINK()")
        XCTAssertEqual(TelemetryCSVExporter.escape("-3,5"), "-3,5")
        XCTAssertEqual(TelemetryCSVExporter.escape("a\"b"), "\"a\"\"b\"")
    }

    func testCSVFileHasBOMAndDemoInName() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = try XCTUnwrap(TelemetryCSVExporter.writeTemporaryFile(
            session: csvSession(),
            context: TelemetryCSVContext(serialNumber: "N4G/TEST 1", isDemo: true),
            directory: dir
        ))
        XCTAssertTrue(url.lastPathComponent.hasPrefix("ScooterCheck-Aufzeichnung_DEMO_N4GTEST1_"))
        XCTAssertEqual(url.pathExtension, "csv")
        let data = try Data(contentsOf: url)
        XCTAssertEqual(Array(data.prefix(3)), [0xEF, 0xBB, 0xBF])
    }

    func testCSVFileNotWrittenForEmptySession() {
        let empty = TelemetryRecordingSession(startedAt: Date(), endedAt: nil, samples: [], notes: [])
        XCTAssertNil(TelemetryCSVExporter.writeTemporaryFile(session: empty))
    }

    @MainActor
    func testExportableSessionPrefersActiveThenLatestArchived() {
        let recorder = TelemetryRecorder()
        XCTAssertNil(recorder.exportableSession)
        var snap = LiveTelemetrySnapshot()
        snap.speedKmh = 10
        recorder.start(at: Date(timeIntervalSince1970: 1))
        recorder.ingest(snap, at: Date(timeIntervalSince1970: 1))
        recorder.stop(at: Date(timeIntervalSince1970: 2))
        XCTAssertEqual(recorder.exportableSession?.startedAt, Date(timeIntervalSince1970: 1))
        recorder.start(at: Date(timeIntervalSince1970: 3))
        // Leere laufende Aufzeichnung -> letzte beendete wird geteilt.
        XCTAssertEqual(recorder.exportableSession?.startedAt, Date(timeIntervalSince1970: 1))
        recorder.ingest(snap, at: Date(timeIntervalSince1970: 3))
        XCTAssertEqual(recorder.exportableSession?.startedAt, Date(timeIntervalSince1970: 3))
    }

    // MARK: - Demo-Modus

    func testDemoScenariosUseConsistentSerialAndExpectedVerdicts() {
        for scenario in DemoScenario.allCases {
            let result = scenario.makeResult()
            XCTAssertEqual(result.profile, DemoScenario.profile, scenario.rawValue)
            XCTAssertEqual(result.reading.serialDisplay, DemoScenario.serialNumber, scenario.rawValue)
            XCTAssertEqual(result.reading.serialMcu, DemoScenario.serialNumber, scenario.rawValue)
            XCTAssertNotNil(result.reading.odometerKm, scenario.rawValue)
            XCTAssertNotNil(result.reading.batteryPercent, scenario.rawValue)
        }
        XCTAssertEqual(DemoScenario.stock.makeResult().verdict, .stock)
        XCTAssertNotEqual(DemoScenario.webapp.makeResult().verdict, .stock)
        XCTAssertNotEqual(DemoScenario.shu.makeResult().verdict, .stock)
    }

    func testDemoRideStaysWithinTopSpeedAndRepeats() {
        for scenario in DemoScenario.allCases {
            var peak = 0.0
            for step in 0..<600 {
                let t = Double(step) / 10
                let v = DemoRideSimulator.speedKmh(elapsed: t, topKmh: scenario.rideTopKmh)
                XCTAssertGreaterThanOrEqual(v, 0)
                peak = max(peak, v)
            }
            XCTAssertLessThanOrEqual(peak, scenario.rideTopKmh + 0.001, scenario.rawValue)
            XCTAssertGreaterThan(peak, scenario.rideTopKmh - 1, scenario.rawValue)
            XCTAssertEqual(
                DemoRideSimulator.speedKmh(elapsed: 20, topKmh: scenario.rideTopKmh),
                DemoRideSimulator.speedKmh(elapsed: 20 + DemoRideSimulator.cycleSeconds, topKmh: scenario.rideTopKmh),
                accuracy: 0.0001
            )
        }
        // Unveränderter Roller bleibt unter den zulässigen 22 km/h, die getunten Szenarien darüber.
        XCTAssertLessThan(DemoScenario.stock.rideTopKmh, ScooterProfile.maxG3D.stockInternalLimitKmh)
        XCTAssertGreaterThan(DemoScenario.webapp.rideTopKmh, ScooterProfile.maxG3D.stockInternalLimitKmh)
        XCTAssertEqual(DemoRideSimulator.speedKmh(elapsed: 0, topKmh: 21.4), 0)
    }

    @MainActor
    func testDemoControllerRecordsIntoOwnRecorderAndStops() {
        let demo = DemoModeController()
        let start = Date(timeIntervalSince1970: 10_000)
        demo.start(.webapp, at: start, autoTick: false)
        XCTAssertTrue(demo.isActive)
        for second in 1...30 {
            demo.tick(at: start.addingTimeInterval(Double(second)))
        }
        XCTAssertEqual(demo.recorder.sampleCount, 31)
        XCTAssertGreaterThan(demo.telemetry.tripKm ?? 0, 0)
        XCTAssertGreaterThan(demo.telemetry.speedKmh ?? 0, 22)
        XCTAssertNotNil(demo.telemetry.voltageV)
        demo.stop(at: start.addingTimeInterval(31))
        XCTAssertFalse(demo.isActive)
        XCTAssertFalse(demo.recorder.isRecording)
        XCTAssertEqual(demo.recorder.archivedSessions.count, 1)
        XCTAssertNotNil(demo.recorder.exportableSession)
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
    }

    func testFactoryIntelligenceUnknownFamilyIsUnverifiedCatalog() {
        var reading = IntegrityReading()
        reading.fwVcu = "9.9.9"
        let hits = FactoryIntelligence.stockHits(reading: reading, profile: .gt3D)
        XCTAssertTrue(hits.contains(where: { $0.id.hasPrefix("catalog-") && $0.trust == .unverifiedAssumption }))
    }
}
