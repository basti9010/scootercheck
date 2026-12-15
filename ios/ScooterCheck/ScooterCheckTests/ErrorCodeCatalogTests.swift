import XCTest
@testable import ScooterCheck

/// Fehlercodes mit Erklärung (Feature 6).
final class ErrorCodeCatalogTests: XCTestCase {

    func testParse() {
        XCTAssertEqual(ErrorCodeCatalog.parse("0x0015"), 21)
        XCTAssertEqual(ErrorCodeCatalog.parse("0x0000"), 0)
        XCTAssertEqual(ErrorCodeCatalog.parse("14"), 14)
        XCTAssertNil(ErrorCodeCatalog.parse(nil))
        XCTAssertNil(ErrorCodeCatalog.parse("—"))
    }

    func testKnownCodes() {
        XCTAssertEqual(ErrorCodeCatalog.describe(21), "Fehler 21: Kommunikation mit dem Akku (BMS) gestört")
        XCTAssertEqual(ErrorCodeCatalog.describe(0), "Kein Fehler gespeichert")
        XCTAssertNotNil(ErrorCodeCatalog.entry(for: 35)?.inspectionHint)
        XCTAssertNil(ErrorCodeCatalog.entry(for: 14)?.inspectionHint)
    }

    func testUnknownCode() {
        XCTAssertTrue(ErrorCodeCatalog.describe(0x1234).contains("nicht in der Fehlerliste"))
        var r = IntegrityReading()
        r.errorCode = "0x1234"
        XCTAssertEqual(ErrorCodeCatalog.buildFacts(reading: r).first?.bewertung, "Unbekannter Code, Bedeutung nicht gesichert")
    }

    func testFactForReplacementControllerCode() {
        var r = IntegrityReading()
        r.errorCode = String(format: "0x%04X", 35)
        let fact = ErrorCodeCatalog.buildFacts(reading: r).first
        XCTAssertEqual(fact?.status, .abweichend)
        XCTAssertEqual(fact?.auslesewert, "Fehler 35: Controller meldet eine Standard-Seriennummer")
        XCTAssertTrue(fact?.bewertung.hasPrefix("Hinweis für die Prüfung") == true)
    }

    func testDefectIsNotManipulation() {
        var r = IntegrityReading()
        r.errorCode = "0x000E"
        let fact = ErrorCodeCatalog.buildFacts(reading: r).first
        XCTAssertEqual(fact?.auslesewert, "Fehler 14: Gashebel-Sensor gestört")
        XCTAssertTrue(fact?.bewertung.contains("kein Hinweis auf Manipulation") == true)
    }

    func testNoErrorAndNoRegister() {
        var r = IntegrityReading()
        r.errorCode = "0x0000"
        XCTAssertEqual(ErrorCodeCatalog.buildFacts(reading: r).first?.status, .regelkonform)
        XCTAssertTrue(ErrorCodeCatalog.buildFacts(reading: IntegrityReading()).isEmpty)
    }

    func testReportSection() {
        var r = IntegrityReading()
        r.errorCode = "0x0017"
        let result = IntegrityAnalyzer.analyze(reading: r, profile: .maxG3D)
        let doc = ProtocolReportBuilder.build(session: CheckSession(profile: .maxG3D, result: result), result: result)
        let group = doc.technicalGroups.first { $0.title == "Fehlercodes" }
        XCTAssertEqual(group?.rows.first { $0.key == "Bedeutung" }?.value, "Fehler 23: Akku meldet eine Standard-Seriennummer")
        XCTAssertNotNil(group?.rows.first { $0.key == "Hinweis für die Prüfung" })
    }
}
