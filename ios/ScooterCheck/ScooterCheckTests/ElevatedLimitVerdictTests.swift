import XCTest
@testable import ScooterCheck

final class ElevatedLimitVerdictTests: XCTestCase {

    func testStoredLimitAtSuspectIsEindeutigAndLowScore() {
        // DE: Serien-Intern 22, Suspect ≥25 → 25 = starker Hinweis
        let reading = IntegrityReading(
            serialDisplay: "1CGBTEST0001",
            speedLimitKmh: 25,
            peakSpeedKmh: 18,
            fwMcu: "1.4.9",
            fwBle: "0.4.0",
            fwVcu: "1.5.8"
        )
        let assessment = EvidenceEngine.evaluate(reading: reading, profile: .maxG3D)
        XCTAssertEqual(assessment.verdict, .eindeutig)
        XCTAssertLessThanOrEqual(assessment.score, 35)
        XCTAssertFalse(assessment.score >= 82)
        let limit = assessment.results.first { $0.fact.markerID == "speed.limit" }
        XCTAssertEqual(limit?.classification, .starkerHinweis)
        XCTAssertTrue(limit?.contributesToVerdict == true)
    }

    func testStockInternal22DoesNotCreateLimitMarker() {
        // DE Typ 20, Serien-Intern 22 — kein Manipulationsmarker allein aus 22.
        let reading = IntegrityReading(
            serialDisplay: "1CGBTEST0001",
            speedLimitKmh: 22,
            peakSpeedKmh: 18,
            fwMcu: "1.4.9",
            fwBle: "0.4.0",
            fwVcu: "1.5.8"
        )
        let assessment = EvidenceEngine.evaluate(reading: reading, profile: .maxG3D)
        XCTAssertNil(assessment.results.first { $0.fact.markerID == "speed.limit" })
        XCTAssertNil(assessment.results.first { $0.fact.markerID == "speed.session" })
        XCTAssertNotEqual(assessment.verdict, .eindeutig)
    }

    func testStoredLimitJustOverStockButNotSuspectStaysCautious() {
        // 23.5 > 22+1 → Marker, aber < 25 Suspect → nicht starker Hinweis / nicht eindeutig allein
        let reading = IntegrityReading(
            serialDisplay: "1CGBTEST0001",
            speedLimitKmh: 23.5,
            peakSpeedKmh: 18,
            fwMcu: "1.4.9",
            fwBle: "0.4.0",
            fwVcu: "1.5.8"
        )
        let assessment = EvidenceEngine.evaluate(reading: reading, profile: .maxG3D)
        XCTAssertNotEqual(assessment.verdict, .eindeutig)
        let limit = assessment.results.first { $0.fact.markerID == "speed.limit" }
        XCTAssertNotNil(limit)
        XCTAssertNotEqual(limit?.classification, .starkerHinweis)
    }

    func testLimit26IsEindeutig() {
        let reading = IntegrityReading(
            serialDisplay: "1CGBTEST0001",
            speedLimitKmh: 26,
            fwMcu: "1.4.9",
            fwBle: "0.4.0",
            fwVcu: "1.5.8"
        )
        let assessment = EvidenceEngine.evaluate(reading: reading, profile: .maxG3D)
        XCTAssertEqual(assessment.verdict, .eindeutig)
        XCTAssertLessThanOrEqual(assessment.score, 35)
    }

    func testStockLimitRemainsStock() {
        // Catalogued Max G3 FW — unknown 1.0.0 would yield fw.unknown → auffaellig.
        let reading = IntegrityReading(
            serialDisplay: "1CGBTEST0001",
            speedLimitKmh: 20,
            peakSpeedKmh: 18,
            fwMcu: "1.4.9",
            fwBle: "0.4.0",
            fwVcu: "1.5.8"
        )
        let assessment = EvidenceEngine.evaluate(reading: reading, profile: .maxG3D)
        XCTAssertEqual(assessment.verdict, .stock)
        XCTAssertGreaterThanOrEqual(assessment.score, 90)
    }

    func testStockLimit22RemainsStockForF3ProD() {
        let reading = IntegrityReading(
            serialDisplay: "1EFHE2515C0440",
            speedLimitKmh: 22,
            speedMaxKmh: 22,
            peakSpeedKmh: 18,
            fwMcu: "1.5.2",
            fwBle: "1.2.0",
            fwVcu: "1.5.5"
        )
        let assessment = EvidenceEngine.evaluate(reading: reading, profile: .ninebotF3D)
        XCTAssertNil(assessment.results.first { $0.fact.markerID == "speed.limit" })
        XCTAssertNil(assessment.results.first { $0.fact.markerID == "speed.session" })
    }
}
