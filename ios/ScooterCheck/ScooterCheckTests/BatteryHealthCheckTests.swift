import XCTest
@testable import ScooterCheck

/// Akku-Gesundheit in Klartext mit Ampel (Feature 5).
final class BatteryHealthCheckTests: XCTestCase {

    func testNoBatteryDataIsGrey() {
        let a = BatteryHealthCheck.assess(reading: IntegrityReading())
        XCTAssertEqual(a.light, .unknown)
        XCTAssertEqual(a.sentence, "Akkuzustand nicht feststellbar")
        let fact = BatteryHealthCheck.buildFacts(reading: IntegrityReading()).first
        XCTAssertEqual(fact?.status, .nichtFeststellbar)
    }

    func testSohDrivesLight() {
        var r = IntegrityReading()
        r.batteryHealth = 92
        XCTAssertEqual(BatteryHealthCheck.assess(reading: r).light, .green)
        r.batteryHealth = 72
        XCTAssertEqual(BatteryHealthCheck.assess(reading: r).light, .yellow)
        r.batteryHealth = 55
        XCTAssertEqual(BatteryHealthCheck.assess(reading: r).light, .red)
    }

    func testCyclesOnlyIsEstimate() {
        var r = IntegrityReading()
        r.chargeCycles = 47
        var a = BatteryHealthCheck.assess(reading: r)
        XCTAssertEqual(a.light, .green)
        XCTAssertTrue(a.isEstimate)
        XCTAssertTrue(a.sentence.contains("geschätzt"))

        r.chargeCycles = 450
        XCTAssertEqual(BatteryHealthCheck.assess(reading: r).light, .yellow)
        r.chargeCycles = 900
        a = BatteryHealthCheck.assess(reading: r)
        XCTAssertEqual(a.light, .red)
    }

    func testCyclesCapAtYellowWhenSohIsGood() {
        var r = IntegrityReading()
        r.batteryHealth = 90
        r.chargeCycles = 900
        let a = BatteryHealthCheck.assess(reading: r)
        XCTAssertEqual(a.light, .yellow)
        XCTAssertFalse(a.isEstimate)
    }

    func testCellSpread() {
        var r = IntegrityReading()
        var deep = DeepStatusSnapshot()
        deep.cellMillivolts = [3_900, 3_905, 3_898, 3_902, 3_901, 3_899, 3_904, 3_900, 3_903, 3_900]
        r.deepStatus = deep
        XCTAssertEqual(BatteryHealthCheck.assess(reading: r).light, .green)
        deep.cellMillivolts = [3_900, 3_905, 3_700, 3_902]
        r.deepStatus = deep
        let a = BatteryHealthCheck.assess(reading: r)
        XCTAssertEqual(a.light, .red)
        XCTAssertEqual(a.cellSpreadMillivolts, 205)
    }

    func testXiaomiCapacityRatio() {
        var r = IntegrityReading()
        r.bleStack = "xiaomiPlain"
        // 7800 mAh Nenn (0x1E78 LE → 78 1E), 6240 mAh Ist (0x1860 LE → 60 18) = 80 %
        r.rawRegisters = [
            RawRegister(address: "xm-22-18", index: 0x18, name: "bms_design", valueHex: "781E", valueDecoded: "7800"),
            RawRegister(address: "xm-22-19", index: 0x19, name: "bms_remain", valueHex: "6018", valueDecoded: "6240")
        ]
        let (soh, source) = BatteryHealthCheck.stateOfHealth(r)
        XCTAssertEqual(soh, 80)
        XCTAssertEqual(source, .capacity)
    }

    func testXiaomiCycleRegisterIsNotFirmwareRegister() {
        XCTAssertEqual(Xiaomi.Register.cycleCount, 0x1B)
        XCTAssertNotEqual(Xiaomi.Register.cycleCount, Xiaomi.Register.bmsFirmware)
    }

    func testBatteryWearIsNotAManipulationFinding() {
        var r = IntegrityReading()
        r.batteryHealth = 40
        let result = IntegrityAnalyzer.analyze(reading: r, profile: .maxG3D)
        XCTAssertTrue(result.facts.contains { $0.id == BatteryHealthCheck.factId && $0.status == .erheblichAbweichend })
        XCTAssertFalse(result.findings.contains { $0.relatedFactIds.contains(BatteryHealthCheck.factId) })
    }

    func testReportGroup() {
        var r = IntegrityReading()
        r.chargeCycles = 120
        let result = IntegrityAnalyzer.analyze(reading: r, profile: .maxG3D)
        let doc = ProtocolReportBuilder.build(session: CheckSession(profile: .maxG3D, result: result), result: result)
        let group = doc.technicalGroups.first { $0.title == "Akku-Gesundheit" }
        XCTAssertEqual(group?.rows.first { $0.key == "Ampel" }?.value, "Grün")
        XCTAssertEqual(group?.rows.first { $0.key == "Ladezyklen" }?.value, "120")
    }
}
