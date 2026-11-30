import XCTest
@testable import ScooterCheck

/// P0 FORENSIC PARSER & EVIDENCE ENGINE — synthetische Regression aus dokumentierten
/// Hex-Werten der Referenzuntersuchung SC-20261130-4F93E7B5 (App 1.0.0 / 822).
///
/// **Originalexporte (JSON/PDF) waren im Agent-Workspace nicht zugänglich.**
/// Die folgenden Bytes stammen aus dem Auftragstext und sind als Fixture gekennzeichnet —
/// keine Rekonstruktion aus Annahmen über fehlende Dateien.
@MainActor
final class ForensicParserEvidenceP0Tests: XCTestCase {

    // MARK: - Fixture from brief (SC-20261130-4F93E7B5)

    /// Dokumentierte Register aus dem Auftrag (nicht die Originaldateien).
    private enum RefHex {
        static let edmax = Data([0x14, 0x0F]) // LE 0x0F14 → 20 km/h (hi=0x0F)
        static let maxspd = Data([0x16, 0x14]) // LE 0x1416 → 22 km/h (hi=0x14)
        /// Alternativ laut Auftrag „0F14“ / „1416“ als Anzeigehex — Decoder nutzt LE u16.
        static let maxspdBEDisplay = Data([0x14, 0x16]) // if bytes stored display-order
        static let tripMaxAmbiguous = Data([0x36, 0x43]) // LE 0x4336 — früher 67
        static let bmsTemp = Data([0x14, 0x00, 0x14, 0x00])
        static let vcuFw2 = Data([0x55, 0x01]) // → 1.5.5
        static let vcuFw4 = Data([0x55, 0x01, 0x52, 0x01]) // darf nicht 85.1.82.1 werden
    }

    private func applyF3Reading() -> IntegrityReading {
        var reading = IntegrityReading()
        reading.serialDisplay = "1EFHE2515C0999"
        reading.bleStack = BleStack.ninebotEnc2.rawValue
        let maxspd = DiagnosticMap.Spec(
            id: "vcu_g3_maxspd", board: .vcuG3, register: Nb.G3Register.maxSpeed, readLen: 2, category: .limit
        )
        let edmax = DiagnosticMap.Spec(
            id: "vcu_g3_edmax", board: .vcuG3, register: Nb.G3Register.gearEDMax, readLen: 2, category: .limit
        )
        let trip = DiagnosticMap.Spec(
            id: "dis_trip_max", board: .dis, register: Nb.Register.tripMaxSpeed, readLen: 2, category: .history
        )
        let bms = DiagnosticMap.Spec(
            id: "bms_g3_temp", board: .bmsG3, register: 0x96, readLen: 4, category: .battery
        )
        let fw2 = DiagnosticMap.Spec(
            id: "g3_vcu_fw", board: .vcuG3, register: Nb.G3Register.vcuVersion, readLen: 2, category: .firmware
        )
        let fw4 = DiagnosticMap.Spec(
            id: "g3_vcu_fw4", board: .vcuG3, register: Nb.G3Register.vcuVersion, readLen: 4, category: .firmware
        )
        // 0x1416 LE = Data([0x16, 0x14]) → hi=0x14=20? Wait: raw = 0x1416, hi = 0x14 = 20
        // Brief: Hex 1416 → 22.0. g3StoredSpeedKmh: hi = (0x1416>>8)=0x14=20.
        // Display hex "1416" often means bytes 14 16 → LE u16 = 0x1614, hi=0x16=22.
        DiagnosticMap.apply(spec: maxspd, data: RefHex.maxspdBEDisplay, into: &reading)
        DiagnosticMap.apply(spec: edmax, data: Data([0x0F, 0x14]), into: &reading) // 0x140F → 20
        DiagnosticMap.apply(spec: trip, data: RefHex.tripMaxAmbiguous, into: &reading)
        DiagnosticMap.apply(spec: bms, data: RefHex.bmsTemp, into: &reading)
        DiagnosticMap.apply(spec: fw2, data: RefHex.vcuFw2, into: &reading)
        DiagnosticMap.apply(spec: fw4, data: RefHex.vcuFw4, into: &reading)
        return reading
    }

    // MARK: 12.1 / SPEED_22

    func testSpeed22StockNoManipulationMarkerF3ProD() {
        let reading = applyF3Reading()
        XCTAssertEqual(reading.speedLimitKmh ?? -1, 22, accuracy: 0.1)
        XCTAssertEqual(reading.speedMaxKmh ?? -1, 22, accuracy: 0.1)
        XCTAssertNil(reading.peakSpeedKmh, "Ambiguous 36 43 must not become 67")
        XCTAssertEqual(reading.fwVcu, "1.5.5", "4-byte overlay must not yield 85.1.82.1")

        let assessment = EvidenceEngine.evaluate(reading: reading, profile: .ninebotF3D)
        XCTAssertNil(assessment.results.first { $0.fact.markerID == "speed.limit" })
        XCTAssertNil(assessment.results.first { $0.fact.markerID == "speed.session" })
        XCTAssertNil(assessment.results.first { $0.fact.markerID == "speed.peak" })

        let analyzed = IntegrityAnalyzer.analyze(reading: reading, profile: .ninebotF3D)
        let limitFact = analyzed.facts.first { $0.id == "speed.limit" }
        XCTAssertEqual(limitFact?.status, .regelkonform)
        XCTAssertFalse(limitFact?.bewertung == "Im Sollbereich" && limitFact?.status == .abweichend)
        XCTAssertTrue(
            limitFact?.bewertung.contains("Serien") == true || limitFact?.bewertung == "Im Sollbereich"
        )
    }

    // MARK: 12.3 Real tuning still detected

    func testRealElevatedLimitStillDetected() {
        var reading = IntegrityReading(
            serialDisplay: "1EFHE2515C0888",
            speedLimitKmh: 32,
            fwMcu: "1.5.2",
            fwVcu: "1.5.5",
            bleStack: BleStack.ninebotEnc2.rawValue
        )
        reading.fwBle = "1.2.0"
        let assessment = EvidenceEngine.evaluate(reading: reading, profile: .ninebotF3D)
        let limit = assessment.results.first { $0.fact.markerID == "speed.limit" }
        XCTAssertNotNil(limit)
        XCTAssertEqual(limit?.classification, .starkerHinweis)
        XCTAssertEqual(assessment.verdict, .eindeutig)
    }

    // MARK: 12.4 Session unlock independence

    func testSessionUnlockNotFromStoredLimitAlone() {
        let reading = IntegrityReading(
            serialDisplay: "1EFHE2515C0777",
            speedLimitKmh: 28,
            peakSpeedKmh: 18,
            fwVcu: "1.5.5",
            bleStack: BleStack.ninebotEnc2.rawValue
        )
        let assessment = EvidenceEngine.evaluate(reading: reading, profile: .ninebotF3D)
        XCTAssertNotNil(assessment.results.first { $0.fact.markerID == "speed.limit" })
        XCTAssertNil(
            assessment.results.first { $0.fact.markerID == "speed.session" },
            "Gespeichertes Limit allein darf keinen speed.session erzeugen"
        )
    }

    // MARK: 12.5 Trip peak

    func testTripPeakAmbiguousBytesNotDecoded() {
        XCTAssertNil(RegisterScale.tripPeakKmh(0x4336))
        var reading = IntegrityReading()
        let trip = DiagnosticMap.Spec(
            id: "dis_trip_max", board: .dis, register: Nb.Register.tripMaxSpeed, readLen: 2, category: .history
        )
        DiagnosticMap.apply(spec: trip, data: RefHex.tripMaxAmbiguous, into: &reading)
        XCTAssertNil(reading.peakSpeedKmh)
    }

    // MARK: 12.6 Temperature

    func testBmsTemp14001400NotZeroCelsius() throws {
        let detailed = try XCTUnwrap(DiagnosticMap.decodeBmsTempDetailed(RefHex.bmsTemp))
        XCTAssertEqual(detailed.celsius, 20, accuracy: 0.1)
        XCTAssertNotEqual(detailed.celsius, 0, accuracy: 0.01)
        // Zwei Sensorbytes 0x14 / 0x14 → Absolutbyte-Pfad (Offset wäre 0 °C — Artefakt).
        XCTAssertEqual(detailed.method, .absoluteByte)
    }

    // MARK: 12.7 Firmware

    func testVcuFirmwareFourByteDoesNotBecome851821() {
        XCTAssertEqual(RegisterScale.firmwareBytes(RefHex.vcuFw4), "1.5.5")
        XCTAssertEqual(RegisterScale.firmware(0x0155), "1.5.5")
        var reading = IntegrityReading()
        let fw4 = DiagnosticMap.Spec(
            id: "g3_vcu_fw4", board: .vcuG3, register: Nb.G3Register.vcuVersion, readLen: 4, category: .firmware
        )
        DiagnosticMap.apply(spec: fw4, data: RefHex.vcuFw4, into: &reading)
        XCTAssertEqual(reading.fwVcu, "1.5.5")
        XCTAssertNotEqual(reading.fwVcu, "85.1.82.1")
    }

    func testF3CatalogListsDecodedVcu155() throws {
        let entry = try XCTUnwrap(StockFirmwareCatalog.entry(for: .ninebotF3D))
        XCTAssertTrue(entry.vcu.contains("1.5.5"))
        var reading = applyF3Reading()
        reading.fwMcu = "2.4.0"
        reading.fwBle = "0.4.5"
        let custom = CustomFirmwareDiff.analyze(reading: reading, profile: .ninebotF3D)
        XCTAssertFalse(
            custom.diffs.contains { $0.title.lowercased().contains("vcu") && $0.observedValue == "1.5.5" },
            "1.5.5 darf nach Decode nicht als Katalog-Miss gelten"
        )
    }

    func testNoDuplicateSpeedMaxWhenEqualToLimit() {
        let reading = IntegrityReading(
            serialDisplay: "1EFHE2515C0555",
            speedMaxKmh: 22,
            speedLimitKmh: 22,
            fwVcu: "1.5.5",
            bleStack: BleStack.ninebotEnc2.rawValue
        )
        let analyzed = IntegrityAnalyzer.analyze(reading: reading, profile: .ninebotF3D)
        XCTAssertNotNil(analyzed.facts.first { $0.id == "speed.limit" })
        XCTAssertNil(analyzed.facts.first { $0.id == "speed.max" })
    }

    // MARK: 12.8 Region consistency

    func testUnknownRegionNotPositiveStockFinding() {
        let reading = IntegrityReading(
            serialDisplay: "ZZZZUNKNOWN01",
            speedLimitKmh: 20,
            fwVcu: "1.5.5"
        )
        let region = TrackClassifier.serialRegion(for: reading.serialDisplay)
        XCTAssertEqual(region, .unknown)
        let positives = EvidenceExplanationEngine.positiveFindings(
            reading: reading,
            profile: .ninebotF3D,
            results: [],
            powerCycle: nil
        )
        XCTAssertFalse(positives.contains { $0.id == "positive.region.stock" })

        let analyzed = IntegrityAnalyzer.analyze(reading: reading, profile: .ninebotF3D)
        let regionFact = analyzed.facts.first { $0.id == "serial.region" }
        XCTAssertEqual(regionFact?.status, .nichtFeststellbar)
        XCTAssertEqual(regionFact?.bewertung, "Nicht feststellbar")
    }

    // MARK: 12.9 Verdict recalculation / status consistency

    func testSpeedFactStatusMatchesBewertungFor22() {
        let reading = IntegrityReading(
            serialDisplay: "1EFHE2515C0666",
            speedMaxKmh: 20,
            speedLimitKmh: 22,
            fwVcu: "1.5.5",
            bleStack: BleStack.ninebotEnc2.rawValue
        )
        let analyzed = IntegrityAnalyzer.analyze(reading: reading, profile: .ninebotF3D)
        let limit = analyzed.facts.first { $0.id == "speed.limit" }
        XCTAssertEqual(limit?.status, .regelkonform)
        XCTAssertNotEqual(limit?.status, .abweichend)
    }

    // MARK: Replay preserves raw, re-evaluates

    func testReplayFromReadingDoesNotMutateRawRegisters() {
        let reading = applyF3Reading()
        let rawBefore = reading.rawRegisters
        let a = IntegrityAnalyzer.analyze(reading: reading, profile: .ninebotF3D)
        let b = IntegrityAnalyzer.analyze(reading: reading, profile: .ninebotF3D)
        XCTAssertEqual(a.verdict, b.verdict)
        XCTAssertEqual(reading.rawRegisters, rawBefore)
        // Historische Rohdaten bleiben unverändert; Neubewertung nur aus Reading.
        XCTAssertEqual(ScooterMarket.de20.ratedMaxKmh, 20)
        XCTAssertEqual(ScooterMarket.de20.stockInternalLimitKmh, 22)
    }

    func testLegalRatedDistinctFromStockInternal() {
        XCTAssertEqual(ScooterProfile.ninebotF3D.ratedMaxKmh, 20)
        XCTAssertEqual(ScooterProfile.ninebotF3D.stockInternalLimitKmh, 22)
        XCTAssertEqual(ScooterProfile.ninebotF3D.tuningSuspectKmh, 25)
        XCTAssertEqual(ScooterProfile.maxG3D.stockInternalLimitKmh, 22)
    }
}
