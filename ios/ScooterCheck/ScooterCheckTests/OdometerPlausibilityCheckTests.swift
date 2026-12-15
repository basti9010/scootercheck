import XCTest
@testable import ScooterCheck

/// Kilometerstand plausibilisieren (Feature 1).
final class OdometerPlausibilityCheckTests: XCTestCase {

    private func reading(km: Double?, rideSeconds: UInt32? = nil, cycles: Int? = nil) -> IntegrityReading {
        var r = IntegrityReading()
        r.odometerKm = km
        r.chargeCycles = cycles
        if let s = rideSeconds {
            let bytes = [UInt8(s & 0xFF), UInt8((s >> 8) & 0xFF), UInt8((s >> 16) & 0xFF), UInt8((s >> 24) & 0xFF)]
            r.rawRegisters = [RawRegister(
                address: "0x0A-66", index: 0x66, name: "vcu_g3_ridetime",
                valueHex: bytes.map { String(format: "%02X", $0) }.joined()
            )]
        }
        return r
    }

    private func fact(_ id: String, _ facts: [MeasuredFact]) -> MeasuredFact? {
        facts.first { $0.id == id }
    }

    func testRideHoursFromRawRegister() {
        // 72 000 s = 20 h
        XCTAssertEqual(OdometerPlausibilityCheck.rideHours(reading(km: 1, rideSeconds: 72_000)), 20)
    }

    func testPlausibleScooter() {
        let facts = OdometerPlausibilityCheck.buildFacts(reading: reading(km: 1_200, rideSeconds: 72_000 * 4, cycles: 60))
        XCTAssertEqual(fact(OdometerPlausibilityCheck.timeFactId, facts)?.status, .regelkonform) // 15 km/h
        XCTAssertEqual(fact(OdometerPlausibilityCheck.cyclesFactId, facts)?.status, .regelkonform) // 20 km/Zyklus
    }

    func testTooFewKilometresForRideTime() {
        // 80 km in 100 h → 0,8 km/h
        let facts = OdometerPlausibilityCheck.buildFacts(reading: reading(km: 80, rideSeconds: 360_000))
        let f = fact(OdometerPlausibilityCheck.timeFactId, facts)
        XCTAssertEqual(f?.status, .abweichend)
        XCTAssertTrue(f?.bewertung.hasPrefix("Indiz") == true)
    }

    func testShortRideTimeIsNotAssessed() {
        let facts = OdometerPlausibilityCheck.buildFacts(reading: reading(km: 1, rideSeconds: 3_600))
        XCTAssertEqual(fact(OdometerPlausibilityCheck.timeFactId, facts)?.status, .nichtFeststellbar)
    }

    func testTooFewKilometresForCycles() {
        let facts = OdometerPlausibilityCheck.buildFacts(reading: reading(km: 150, cycles: 200))
        XCTAssertEqual(fact(OdometerPlausibilityCheck.cyclesFactId, facts)?.status, .abweichend)
    }

    func testBatteryYoungerThanVehicle() {
        let facts = OdometerPlausibilityCheck.buildFacts(reading: reading(km: 9_000, cycles: 25))
        let f = fact(OdometerPlausibilityCheck.cyclesFactId, facts)
        XCTAssertEqual(f?.status, .abweichend)
        XCTAssertTrue(f?.bewertung.contains("Akku") == true)
    }

    func testOdometerDecreasedSinceLastCheck() {
        let facts = OdometerPlausibilityCheck.buildFacts(
            reading: reading(km: 410),
            prior: reading(km: 1_830),
            priorProtocolNumber: "SC-OLD-7"
        )
        let f = fact(OdometerPlausibilityCheck.historyFactId, facts)
        XCTAssertEqual(f?.status, .abweichend)
        XCTAssertTrue(f?.bewertung.contains("SC-OLD-7") == true)
    }

    func testOdometerRoundingIsTolerated() {
        let facts = OdometerPlausibilityCheck.buildFacts(reading: reading(km: 410.0), prior: reading(km: 410.3))
        XCTAssertEqual(fact(OdometerPlausibilityCheck.historyFactId, facts)?.status, .regelkonform)
    }

    func testNoOdometerNoFacts() {
        XCTAssertTrue(OdometerPlausibilityCheck.buildFacts(reading: reading(km: nil, cycles: 100)).isEmpty)
    }

    func testStockDemoStaysPlausibleAndReportHasSection() {
        let result = IntegrityAnalyzer.demoResult(.stock, profile: .zt3ProD)
        XCTAssertFalse(result.facts.contains { $0.id.hasPrefix("odo.plausibility") && $0.status == .abweichend })
        let doc = ProtocolReportBuilder.build(session: CheckSession(profile: .zt3ProD, result: result), result: result)
        XCTAssertNotNil(doc.technicalGroups.first { $0.title == "Kilometerstand-Plausibilität" })
    }
}
