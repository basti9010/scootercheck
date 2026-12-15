import XCTest
@testable import ScooterCheck

/// Seriennummern-Abgleich aller Steuergeräte (Feature 2).
final class ComponentSerialCheckTests: XCTestCase {

    private func g3Reading() -> IntegrityReading {
        var r = IntegrityReading()
        r.serialDisplay = "1CGBE2433C1234"
        r.serialVcu = "1CGBE2433C1234"
        r.serialBle = "1CGBE2433C1234"
        r.serialMcu = "Z07XB2433A0042"
        r.serialBms = "4BGXE2433B0077"
        return r
    }

    func testConsistentG3SerialsAreNotFlagged() {
        let outcome = ComponentSerialCheck.evaluate(reading: g3Reading())
        XCTAssertTrue(outcome.mismatches.isEmpty)
        XCTAssertTrue(outcome.placeholders.isEmpty)
        XCTAssertEqual(outcome.entries.first { $0.board == "MCU" }?.kind, .module)
        XCTAssertEqual(outcome.entries.first { $0.board == "BMS" }?.kind, .battery)

        let fact = ComponentSerialCheck.buildFacts(reading: g3Reading())
            .first { $0.id == ComponentSerialCheck.factMatchId }
        XCTAssertEqual(fact?.status, .regelkonform)
        XCTAssertFalse(fact?.bewertung.lowercased().contains("serie bestätigt") == true)
    }

    func testF3ProDisplayAndVcuPrefixesCountAsSameVehicle() {
        var r = IntegrityReading()
        r.serialDisplay = "1EFHE2515C0440"
        r.serialVcu = "1EFCE2515C0440"
        XCTAssertTrue(ComponentSerialCheck.evaluate(reading: r).mismatches.isEmpty)
    }

    func testForeignVcuSerialIsIndicatorNotProof() {
        var r = g3Reading()
        r.serialVcu = "1CGBE2301C9999"
        let outcome = ComponentSerialCheck.evaluate(reading: r)
        XCTAssertEqual(outcome.mismatches.map(\.board), ["VCU"])
        let fact = ComponentSerialCheck.buildFacts(reading: r).first { $0.id == ComponentSerialCheck.factMatchId }
        XCTAssertEqual(fact?.status, .abweichend)
        XCTAssertTrue(fact?.bewertung.hasPrefix("Indiz") == true)
    }

    func testPlaceholderSerialIsReported() {
        var r = g3Reading()
        r.serialMcu = "00000000000000"
        r.serialBms = "FFFFFFFFFFFFFFFFFFFFFFFFFFFF"
        let outcome = ComponentSerialCheck.evaluate(reading: r)
        XCTAssertEqual(Set(outcome.placeholders.map(\.board)), ["MCU", "BMS"])
        let fact = ComponentSerialCheck.buildFacts(reading: r).first { $0.id == ComponentSerialCheck.factPlaceholderId }
        XCTAssertEqual(fact?.status, .abweichend)
    }

    func testBatterySerialDifferentFromVehicleIsNormal() {
        var r = IntegrityReading()
        r.serialDisplay = "1CGBE2433C1234"
        r.serialBms = "1CGBE2433C9999"
        XCTAssertTrue(ComponentSerialCheck.evaluate(reading: r).mismatches.isEmpty)
    }

    func testChangedBatterySinceLastCheck() {
        var prior = g3Reading()
        prior.serialBms = "4BGXE2201B0001"
        let facts = ComponentSerialCheck.buildFacts(reading: g3Reading(), prior: prior, priorProtocolNumber: "SC-OLD-1")
        let history = facts.first { $0.id == ComponentSerialCheck.factHistoryId }
        XCTAssertEqual(history?.status, .abweichend)
        XCTAssertTrue(history?.bewertung.contains("BMS") == true)
        XCTAssertTrue(history?.bewertung.contains("SC-OLD-1") == true)
    }

    func testUnchangedSinceLastCheck() {
        let facts = ComponentSerialCheck.buildFacts(reading: g3Reading(), prior: g3Reading(), priorProtocolNumber: "SC-OLD-1")
        XCTAssertEqual(facts.first { $0.id == ComponentSerialCheck.factHistoryId }?.status, .regelkonform)
    }

    func testOtherVehicleIsNotComparedAsHistory() {
        var prior = g3Reading()
        prior.serialDisplay = "1CGBE2000C0001"
        prior.serialVcu = "1CGBE2000C0001"
        prior.serialBms = "4BGXE2000B0001"
        let outcome = ComponentSerialCheck.evaluate(reading: g3Reading(), prior: prior)
        XCTAssertTrue(outcome.changes.isEmpty)
    }

    func testNoSerialsIsNotDeterminable() {
        let facts = ComponentSerialCheck.buildFacts(reading: IntegrityReading())
        XCTAssertEqual(facts.count, 1)
        XCTAssertEqual(facts.first?.status, .nichtFeststellbar)
    }

    func testAnalyzerAndReportContainSerialCheck() {
        var r = g3Reading()
        r.serialVcu = "1CGBE2301C9999"
        let result = IntegrityAnalyzer.analyze(reading: r, profile: .maxG3D)
        XCTAssertTrue(result.facts.contains { $0.id == ComponentSerialCheck.factMatchId && $0.status == .abweichend })
        let session = CheckSession(profile: .maxG3D, result: result)
        let doc = ProtocolReportBuilder.build(session: session, result: result)
        let group = doc.technicalGroups.first { $0.title == "Seriennummern-Abgleich" }
        XCTAssertNotNil(group)
        XCTAssertTrue(group?.rows.contains { $0.key == "VCU-SN" && $0.value == "Fahrzeug-SN, weicht ab" } == true)
        // Nummern selbst nur in der Fahrzeugidentifikation.
        XCTAssertFalse(group?.rows.contains { $0.value == "1CGBE2433C1234" } == true)
    }
}
