import XCTest
@testable import ScooterCheck

final class FirmwareAgeCheckTests: XCTestCase {

    private let listed: Set<String> = ["1.3.9", "1.3.15", "1.4.9", "1.4.12"]

    func testVersionOrderingIsNumericNotTextual() {
        let a = FirmwareAgeCheck.numericParts("1.3.15")!
        let b = FirmwareAgeCheck.numericParts("1.3.9")!
        XCTAssertEqual(FirmwareAgeCheck.compare(a, b), 1)
    }

    func testRawDecodesAreIgnored() {
        XCTAssertNil(FirmwareAgeCheck.numericParts("3.170.76.1"))
        XCTAssertNil(FirmwareAgeCheck.numericParts("abc"))
        XCTAssertEqual(FirmwareAgeCheck.numericParts("v1.4.9_DE"), [1, 4, 9])
    }

    func testOlderThanAllStockIsDowngrade() {
        let age = FirmwareAgeCheck.assess(id: "fw.mcu", title: "MCU", version: "1.2.5", listed: listed)
        XCTAssertEqual(age?.age, .olderThanAllStock)
        XCTAssertEqual(age?.oldestStock, "1.3.9")
    }

    func testListedOlderStockIsNotADowngrade() {
        XCTAssertEqual(FirmwareAgeCheck.assess(id: "fw.mcu", title: "MCU", version: "1.3.15", listed: listed)?.age, .olderThanNewest)
        XCTAssertEqual(FirmwareAgeCheck.assess(id: "fw.mcu", title: "MCU", version: "1.4.12", listed: listed)?.age, .current)
    }

    func testNeedsTwoComparableCatalogEntries() {
        XCTAssertNil(FirmwareAgeCheck.assess(id: "fw.mcu", title: "MCU", version: "1.0.0", listed: ["1.4.9"]))
    }

    func testDowngradeIsReportedAsIndizAndCountsOnlyAsDeviation() throws {
        let reading = IntegrityReading(fwMcu: "1.2.5")
        let facts = FirmwareAgeCheck.buildFacts(reading: reading, profile: .maxG3D)
        let fact = try XCTUnwrap(facts.first)
        XCTAssertEqual(fact.status, .abweichend)
        XCTAssertTrue(fact.bewertung.hasPrefix("Indiz"))

        let result = IntegrityAnalyzer.analyze(reading: reading, profile: .maxG3D)
        let marker = try XCTUnwrap(result.evidence.results.first { $0.fact.markerID == FirmwareAgeCheck.evidenceMarker })
        XCTAssertEqual(marker.classification, .abweichung)
    }

    func testCurrentStockAddsNoEvidence() {
        let reading = IntegrityReading(fwMcu: "1.4.12")
        XCTAssertTrue(FirmwareAgeCheck.evidenceFacts(reading: reading, profile: .maxG3D).isEmpty)
        XCTAssertEqual(FirmwareAgeCheck.buildFacts(reading: reading, profile: .maxG3D).first?.status, .regelkonform)
    }
}
