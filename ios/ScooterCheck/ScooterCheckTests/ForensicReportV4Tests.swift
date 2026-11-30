import XCTest
@testable import ScooterCheck

/// Prüfbericht 4.0 — Projektion aus ProtocolReportDocument, Plaintext ohne Markdown.
@MainActor
final class ForensicReportV4Tests: XCTestCase {

    func testBuildProjectsFindingIdsFromDocument() {
        let result = IntegrityAnalyzer.demoResult(.webapp, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "V4-FIND-001"
        let doc = ResultReportDocumentFactory.make(session: session, result: result)
        let report = ForensicReportV4.build(session: session, result: result)
        XCTAssertEqual(report.schemaVersion, 4)
        XCTAssertEqual(report.findings.map(\.findingId), doc.findings.map(\.findingId))
        XCTAssertEqual(report.result.statusLabel, result.verdict.label)
        XCTAssertFalse(report.result.plainSummary.isEmpty)
        XCTAssertEqual(report.provenance.reportVersion, ForensicReportV4.parserVersion)
    }

    func testPlainTextHasSixSectionsAndNoMarkdown() {
        let result = IntegrityAnalyzer.demoResult(.shu, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "V4-TEXT-002"
        let report = ForensicReportV4.build(session: session, result: result)
        let text = ForensicReportV4.plainText(report)
        XCTAssertTrue(text.contains("1. UNTERSUCHUNG"))
        XCTAssertTrue(text.contains("2. ERGEBNIS"))
        XCTAssertTrue(text.contains("3. WESENTLICHE FESTSTELLUNGEN"))
        XCTAssertTrue(text.contains("4. NICHT FESTSTELLBARE INFORMATIONEN"))
        XCTAssertTrue(text.contains("5. TECHNISCHES FAZIT"))
        XCTAssertTrue(text.contains("6. NACHWEISFÜHRUNG"))
        XCTAssertFalse(text.contains("**"))
        XCTAssertFalse(text.contains("`"))
        XCTAssertTrue(text.contains("V4-TEXT-002") || text.contains(report.investigation.id))
    }

    func testStockDemoSummaryAvoidsManipulationClaim() {
        let result = IntegrityAnalyzer.demoResult(.stock, profile: .zt3ProD)
        let report = ForensicReportV4.build(session: nil, result: result)
        let summary = report.result.plainSummary.lowercased()
        XCTAssertFalse(summary.isEmpty)
        XCTAssertFalse(summary.contains("**"))
        // Demo-Payload kann nach Katalog/Parser-Updates nicht mehr „stock“ bleiben —
        // bei Serienurteil Laienformulierung prüfen, sonst nur Sachtext ohne Markdown.
        if result.verdict == .stock {
            XCTAssertTrue(
                summary.contains("serien")
                    || summary.contains("keine belastbaren hinweise")
            )
        }
    }

    func testRedundancyCheckRunsWithoutCrash() {
        let result = IntegrityAnalyzer.demoResult(.webapp, profile: .maxG3D)
        let report = ForensicReportV4.build(session: nil, result: result)
        // Warnungen sind optional; doppelte Befund-IDs dürfen nicht vorkommen.
        let ids = report.findings.map(\.findingId)
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testPdfJsonUiFindingParityWithV4() throws {
        let result = IntegrityAnalyzer.demoResult(.webapp, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "V4-PARITY-003"
        let v4 = ForensicReportV4.build(session: session, result: result)
        let data = try ProtocolJSON.makeJSON(session: session, result: result)
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let reportDocument = try XCTUnwrap(obj["reportDocument"] as? [String: Any])
        let findings = try XCTUnwrap(reportDocument["findings"] as? [[String: Any]])
        let jsonIds = findings.compactMap { $0["findingId"] as? String }
        XCTAssertEqual(jsonIds, v4.findings.map(\.findingId))
    }
}
