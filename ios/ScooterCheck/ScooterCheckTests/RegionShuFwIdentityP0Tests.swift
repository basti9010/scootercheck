import XCTest
@testable import ScooterCheck

/// P0 Region Detection · SHU Cross-Validation · Firmware Identity
/// Referenz: SC-20261201-2902D108 (Originalexporte nicht im Workspace — nur dokumentierte Hex/SHU-Werte).
final class RegionShuFwIdentityP0Tests: XCTestCase {

    // MARK: Fixtures from brief / SHU

    private enum Ref {
        static let displaySN = "1EFHE2515C0440"
        static let vcuSN = "1EFCE2515C0440"
        /// vcu_g3_maxspd 22-46 Hex 0023 → LE bytes 00 23 → u16 0x2300 → high-byte 35
        static let maxspd35 = Data([0x00, 0x23])
        /// vcu_g3_edmax 22-45 Hex 0C14 → LE 0C 14 → 0x140C → high 20
        static let edmax20 = Data([0x0C, 0x14])
        /// VCU 22-17: 6101 → 1.6.1; 61015701 would wrongly become 97.1.87.1
        static let vcuFw2 = Data([0x61, 0x01])
        static let vcuFw4 = Data([0x61, 0x01, 0x57, 0x01])
        /// MCU primary 4002 → 2.4.0; feedback 5701 → 1.5.7
        static let mcuFw = Data([0x40, 0x02])
        static let mcuFb = Data([0x57, 0x01])
    }

    private func applySC20261201Reading() -> IntegrityReading {
        var reading = IntegrityReading()
        reading.serialDisplay = Ref.displaySN
        reading.serialVcu = Ref.vcuSN
        reading.bleStack = BleStack.ninebotEnc2.rawValue
        reading.fwBle = "0.4.5"
        reading.fwBms = "4.1.6.8"

        let maxspd = DiagnosticMap.Spec(
            id: "vcu_g3_maxspd", board: .vcuG3, register: Nb.G3Register.maxSpeed, readLen: 2, category: .limit
        )
        let edmax = DiagnosticMap.Spec(
            id: "vcu_g3_edmax", board: .vcuG3, register: Nb.G3Register.gearEDMax, readLen: 2, category: .limit
        )
        let vcu2 = DiagnosticMap.Spec(
            id: "g3_vcu_fw", board: .vcuG3, register: Nb.G3Register.vcuVersion, readLen: 2, category: .firmware
        )
        let vcu4 = DiagnosticMap.Spec(
            id: "g3_vcu_fw4", board: .vcuG3, register: Nb.G3Register.vcuVersion, readLen: 4, category: .firmware
        )
        let mcu = DiagnosticMap.Spec(
            id: "g3_mcu_fw", board: .mcuG3, register: Nb.G3Register.mcuVersion, readLen: 2, category: .firmware
        )
        let mcuFb = DiagnosticMap.Spec(
            id: "g3_mcu_fw_fb", board: .vcuG3, register: Nb.G3Register.mcuVersionFallback, readLen: 2, category: .firmware
        )

        DiagnosticMap.apply(spec: maxspd, data: Ref.maxspd35, into: &reading)
        DiagnosticMap.apply(spec: edmax, data: Ref.edmax20, into: &reading)
        DiagnosticMap.apply(spec: vcu2, data: Ref.vcuFw2, into: &reading)
        DiagnosticMap.apply(spec: vcu4, data: Ref.vcuFw4, into: &reading)
        DiagnosticMap.apply(spec: mcu, data: Ref.mcuFw, into: &reading)
        DiagnosticMap.apply(spec: mcuFb, data: Ref.mcuFb, into: &reading)
        return reading
    }

    // MARK: Region

    func testOriginalRegionFromSNIsDE() {
        let reading = applySC20261201Reading()
        XCTAssertEqual(TrackClassifier.serialRegion(for: reading.serialDisplay), .de)
        let analyzed = IntegrityAnalyzer.analyze(reading: reading, profile: .ninebotF3D)
        let original = analyzed.facts.first { $0.id == "serial.region" }
        XCTAssertEqual(original?.auslesewert, SerialRegion.de.label)
        XCTAssertTrue(original?.title.localizedCaseInsensitiveContains("ursprünglich") == true)
    }

    func testActiveRegionNotVerifiedEvenWith35() {
        let reading = applySC20261201Reading()
        let analyzed = IntegrityAnalyzer.analyze(reading: reading, profile: .ninebotF3D)
        let active = analyzed.facts.first { $0.id == "serial.region.active" }
        XCTAssertEqual(active?.status, .nichtFeststellbar)
        XCTAssertEqual(active?.auslesewert, "Nicht verifiziert")
        XCTAssertFalse(active?.auslesewert.localizedCaseInsensitiveContains("europa") == true)
    }

    func testSpeed35IndependentOfRegionClaim() {
        let reading = applySC20261201Reading()
        XCTAssertEqual(reading.speedLimitKmh ?? reading.speedMaxKmh ?? -1, 35, accuracy: 0.01)
        let analyzed = IntegrityAnalyzer.analyze(reading: reading, profile: .ninebotF3D)
        let cfg = analyzed.facts.first { $0.id == "config.speed.limit" }
        XCTAssertNotNil(cfg)
        XCTAssertEqual(cfg?.status, .erheblichAbweichend)
        let deviation = analyzed.facts.first { $0.id == "serial.region.deviation" }
        XCTAssertEqual(deviation?.status, .nichtFeststellbar)
        XCTAssertTrue(deviation?.bewertung.localizedCaseInsensitiveContains("nicht nachgewiesen") == true)
    }

    func testRegionPositiveIsSNProvenanceNotActive() {
        let reading = IntegrityReading(
            serialDisplay: Ref.displaySN,
            speedMaxKmh: 20,
            speedLimitKmh: 20,
            fwMcu: "2.4.0",
            fwBle: "0.4.5",
            fwVcu: "1.6.1"
        )
        let positives = EvidenceExplanationEngine.positiveFindings(
            reading: reading,
            profile: .ninebotF3D,
            results: [],
            powerCycle: nil
        )
        let regionPos = positives.first { $0.id == "positive.region.stock" }
        XCTAssertNotNil(regionPos)
        XCTAssertTrue(regionPos?.title.localizedCaseInsensitiveContains("SN") == true
            || regionPos?.erlaeuterung.localizedCaseInsensitiveContains("Seriennummer") == true)
        XCTAssertFalse(regionPos?.erlaeuterung.localizedCaseInsensitiveContains("interne Regionseinstellung") == true)
    }

    // MARK: Firmware / SHU

    func testVcuDecodePrefers161Not971871() {
        XCTAssertEqual(RegisterScale.firmware(0x0161), "1.6.1")
        XCTAssertEqual(RegisterScale.firmwareBytes(Ref.vcuFw4), "1.6.1")
        XCTAssertNotEqual(RegisterScale.firmwareBytes(Ref.vcuFw4), "97.1.87.1")
        let reading = applySC20261201Reading()
        XCTAssertEqual(reading.fwVcu, "1.6.1")
    }

    func testMcuPrimary240NotOverwrittenByFeedback157() {
        let reading = applySC20261201Reading()
        XCTAssertEqual(reading.fwMcu, "2.4.0")
        XCTAssertEqual(reading.fwMcuFeedback, "1.5.7")
    }

    func testMcuFeedbackFillsOnlyWhenPrimaryMissing() {
        var reading = IntegrityReading()
        let mcuFb = DiagnosticMap.Spec(
            id: "g3_mcu_fw_fb", board: .vcuG3, register: Nb.G3Register.mcuVersionFallback, readLen: 2, category: .firmware
        )
        DiagnosticMap.apply(spec: mcuFb, data: Ref.mcuFb, into: &reading)
        XCTAssertEqual(reading.fwMcu, "1.5.7")
        XCTAssertEqual(reading.fwMcuFeedback, "1.5.7")
    }

    func testCataloguedFwNoUnknownMarkerDespite35() {
        let reading = applySC20261201Reading()
        let custom = CustomFirmwareDiff.analyze(reading: reading, profile: .ninebotF3D)
        XCTAssertEqual(custom.level, .none, "Speed ≠ Custom-FW-Identität")
        XCTAssertTrue(custom.parameterSuspect)
        let fw = StockFirmwareCatalog.analyze(reading: reading, profile: .ninebotF3D)
        XCTAssertEqual(fw.overallStatus, .regelkonform)
        XCTAssertTrue(fw.overallBewertung.localizedCaseInsensitiveContains("Serienkatalog"))
        let evidence = EvidenceEngine.evaluate(reading: reading, profile: .ninebotF3D)
        XCTAssertNil(evidence.results.first { $0.fact.markerID == "fw.unknown" })
        XCTAssertNil(evidence.results.first { $0.fact.markerID == "fw.custom" })
        XCTAssertNotNil(evidence.results.first { $0.fact.markerID == "speed.limit" })
    }

    func testShuCrossValidationVersions() {
        let reading = applySC20261201Reading()
        // SHU: VCU 1.6.1, MCU 1.5.7 (feedback) / App-Primär 2.4.0, BLE 0.4.5, BMS 4.1.6.8
        XCTAssertEqual(reading.fwVcu, "1.6.1")
        XCTAssertEqual(reading.fwMcu, "2.4.0")
        XCTAssertEqual(reading.fwMcuFeedback, "1.5.7")
        XCTAssertEqual(reading.fwBle, "0.4.5")
        XCTAssertEqual(reading.fwBms, "4.1.6.8")
    }

    // MARK: Serial consistency

    func testDisplayVsVcuSerialCompatibleNotIdenticalClaim() {
        let reading = applySC20261201Reading()
        XCTAssertFalse(TrackClassifier.serialsMismatch(reading.serialDisplay, reading.serialVcu))
        let analyzed = IntegrityAnalyzer.analyze(reading: reading, profile: .ninebotF3D)
        let vcu = analyzed.facts.first { $0.id == "serial.vcu" }
        XCTAssertEqual(vcu?.status, .regelkonform)
        XCTAssertTrue(
            vcu?.bewertung.localizedCaseInsensitiveContains("kompatibel") == true
                || vcu?.bewertung.localizedCaseInsensitiveContains("Identisch") == true
                || vcu?.bewertung == "Konsistent"
        )
        // Präfixe unterscheiden sich — Bewertung soll das nicht als „Abweichung“ markieren.
        XCTAssertNotEqual(vcu?.bewertung, "Abweichung")
    }

    // MARK: Method attribution / double counting

    func testNoSessionFromLimitAloneAt35() {
        let reading = IntegrityReading(
            serialDisplay: Ref.displaySN,
            speedLimitKmh: 35,
            peakSpeedKmh: 18,
            fwMcu: "2.4.0",
            fwBle: "0.4.5",
            fwVcu: "1.6.1"
        )
        let evidence = EvidenceEngine.evaluate(reading: reading, profile: .ninebotF3D)
        XCTAssertNotNil(evidence.results.first { $0.fact.markerID == "speed.limit" })
        XCTAssertNil(evidence.results.first { $0.fact.markerID == "speed.session" })
    }

    func testProtocolReportSeparatesOriginalAndActiveRegion() {
        let reading = applySC20261201Reading()
        let result = IntegrityAnalyzer.analyze(reading: reading, profile: .ninebotF3D)
        var session = CheckSession(profile: .ninebotF3D, result: result)
        session.protocolNumber = "SC-20261201-2902D108-REPLAY"
        let doc = ProtocolReportBuilder.build(session: session, result: result)
        let regionGroup = doc.technicalGroups.first { $0.title == "Region und Konfiguration" }
        XCTAssertNotNil(regionGroup)
        let keys = regionGroup?.rows.map(\.key) ?? []
        XCTAssertTrue(keys.contains(where: { $0.contains("Ursprüngliche") }))
        XCTAssertTrue(keys.contains(where: { $0.contains("Aktive") }))
        let active = regionGroup?.rows.first { $0.key.contains("Aktive") }?.value
        XCTAssertEqual(active, "Nicht verifiziert")
    }

    func testHistoricalRawNotMutatedOnReplay() {
        var reading = applySC20261201Reading()
        let before = reading.rawRegisters
        _ = IntegrityAnalyzer.analyze(reading: reading, profile: .ninebotF3D)
        _ = EvidenceEngine.evaluate(reading: reading, profile: .ninebotF3D)
        XCTAssertEqual(reading.rawRegisters, before)
        XCTAssertEqual(reading.fwVcu, "1.6.1")
        XCTAssertEqual(reading.fwMcu, "2.4.0")
    }
}
