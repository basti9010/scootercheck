import XCTest
@testable import ScooterCheck

/// Phase B — Parser-/Registervalidierung (ZT3-Fälle SC-20261116-*).
@MainActor
final class ParserValidationZT3Tests: XCTestCase {

    func testImplausibleDisSpeedNotAppliedAsPeak() {
        var reading = IntegrityReading()
        // 14130 raw → 1413.0 km/h bei Tenths-Skalierung (beobachtetes Artefakt).
        let data = u16LE(14130)
        let spec = DiagnosticMap.Spec(
            id: "dis_speed",
            board: .dis,
            register: Nb.Register.currentSpeed,
            readLen: 2,
            category: .history
        )
        DiagnosticMap.apply(spec: spec, data: data, into: &reading)
        XCTAssertNil(reading.speedCurrentKmh)
        XCTAssertNil(reading.peakSpeedKmh)
        let label = DiagnosticMap.decode(spec: spec, data: data)
        XCTAssertTrue(label?.contains("Nicht zuverlässig interpretierbar") == true)
    }

    func testPlausibleDisSpeedStillApplied() {
        var reading = IntegrityReading()
        let data = u16LE(220) // 22.0 km/h
        let spec = DiagnosticMap.Spec(
            id: "dis_speed",
            board: .dis,
            register: Nb.Register.currentSpeed,
            readLen: 2,
            category: .live
        )
        DiagnosticMap.apply(spec: spec, data: data, into: &reading)
        XCTAssertEqual(reading.speedCurrentKmh ?? -1, 22.0, accuracy: 0.01)
        XCTAssertEqual(reading.peakSpeedKmh ?? -1, 22.0, accuracy: 0.01)
    }

    func testVcuG3GearDoesNotInflateGearMax() {
        var reading = IntegrityReading()
        let spec = DiagnosticMap.Spec(
            id: "vcu_g3_gear",
            board: .vcuG3,
            register: Nb.G3Register.gearMode,
            readLen: 2,
            category: .limit
        )
        DiagnosticMap.apply(spec: spec, data: u16LE(4), into: &reading)
        XCTAssertEqual(reading.gearMode, 4)
        XCTAssertNil(reading.gearMax, "Aktueller Modus darf keine Freigabe (gearMax) setzen")
    }

    func testExplicitSGearStillSetsGearMax() {
        var reading = IntegrityReading()
        let spec = DiagnosticMap.Spec(
            id: "vcu_g3_sgear",
            board: .vcuG3,
            register: 0x00,
            readLen: 2,
            category: .limit
        )
        DiagnosticMap.apply(spec: spec, data: u16LE(3), into: &reading)
        XCTAssertEqual(reading.gearMax, 3)
    }

    func testZT3StockMaxGearIsThree() {
        XCTAssertEqual(ScooterProfile.zt3ProD.stockMaxGear, 3)
        XCTAssertEqual(ScooterProfile.zt3ProE.stockMaxGear, 3)
    }

    func testZT3UsesG3MapAndNordicEnc2Gen2() {
        XCTAssertTrue(ScooterProfile.zt3ProD.usesNinebotEnc2)
        XCTAssertTrue(ScooterProfile.zt3ProD.usesG3RegisterMap)
        XCTAssertTrue(ScooterProfile.zt3ProD.prefersNordicEnc2Gen2)
        XCTAssertTrue(ScooterProfile.zt3ProE.prefersNordicEnc2Gen2)
        XCTAssertEqual(BleModelHint.recognize(bleName: "N2DT1234567890")?.profile.family, .zt3Pro)
        XCTAssertTrue(BleModelHint.recognize(bleName: "Ninebot ZT3 Pro")?.profile.prefersNordicEnc2Gen2 == true)
    }

    func testGearModeFourDoesNotCreateGearMaxEvidenceWhenMaxUnset() {
        var reading = IntegrityReading()
        reading.gearMode = 4
        reading.gearMax = nil
        let result = IntegrityAnalyzer.analyze(reading: reading, profile: .zt3ProD)
        let gearMaxFacts = result.evidence.results.filter { $0.fact.markerID == "gear.max" }
        XCTAssertTrue(gearMaxFacts.isEmpty, "Ohne gearMax kein Freigabe-Befund")
    }

    func testPreciseMileageDoesNotOverwriteRemainAsRange() {
        var reading = IntegrityReading()
        let remain = DiagnosticMap.Spec(
            id: "vcu_g3_remain",
            board: .vcuG3,
            register: Nb.G3Register.remainingMileage,
            readLen: 2,
            category: .history
        )
        let precise = DiagnosticMap.Spec(
            id: "vcu_g3_precise",
            board: .vcuG3,
            register: Nb.G3Register.preciseMileage,
            readLen: 2,
            category: .history
        )
        DiagnosticMap.apply(spec: remain, data: u16LE(250), into: &reading) // 25.0 km Rest
        DiagnosticMap.apply(spec: precise, data: u16LE(12340), into: &reading) // 1234.0 km präzise
        XCTAssertEqual(reading.remainKm ?? -1, 25.0, accuracy: 0.1)
        XCTAssertEqual(reading.odometerKm ?? -1, 1234.0, accuracy: 0.1)
    }

    func testFirmwareNotInCatalogIsNotAutomaticCustom() {
        let analysis = StockFirmwareCatalog.analyze(
            reading: IntegrityReading(fwMcu: "9.9.9", fwBle: "9.9.9", fwBms: "9.9.9", fwEsc: "9.9.9"),
            profile: .zt3ProD
        )
        XCTAssertGreaterThan(analysis.notInCatalogCount, 0)
        XCTAssertEqual(analysis.customCount, 0)
        XCTAssertNotEqual(analysis.overallStatus, FactStatus.erheblichAbweichend)
    }

    private func u16LE(_ value: UInt16) -> Data {
        var v = value.littleEndian
        return Data(bytes: &v, count: 2)
    }
}
