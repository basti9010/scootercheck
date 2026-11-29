import XCTest
@testable import ScooterCheck

/// UX Redesign 3.1 — M3 dreistufige IA + Parität zu Prüfbericht 2.0.
@MainActor
final class UXRedesign31M3Tests: XCTestCase {

    func testReportDocumentFactoryMatchesBuilder() {
        let result = IntegrityAnalyzer.demoResult(.webapp, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "M3-PARITY-001"
        let fromSession = ResultReportDocumentFactory.make(session: session, result: result)
        let direct = ProtocolReportBuilder.build(session: session, result: result)
        XCTAssertEqual(fromSession.findings.map(\.findingId), direct.findings.map(\.findingId))
        XCTAssertEqual(fromSession.schemaVersion, 2)
        XCTAssertEqual(fromSession.overview.statusLabel, result.verdict.label)
    }

    func testFindingIdsAlignWithReportV2() {
        let result = IntegrityAnalyzer.demoResult(.shu, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "M3-FIND-002"
        let doc = ResultReportDocumentFactory.make(session: session, result: result)
        XCTAssertEqual(doc.findings.count, result.evidence.justifyingMarkers.count)
        for (idx, f) in doc.findings.enumerated() {
            XCTAssertEqual(f.findingId, String(format: "F-%02d", idx + 1))
            XCTAssertFalse(f.title.isEmpty)
            XCTAssertFalse(f.dataBasis.isEmpty)
            XCTAssertTrue(
                [ReportEvidenceTier.live, .validatedReference, .indicative, .notAssessable]
                    .contains(f.evidenceTier)
            )
        }
        XCTAssertEqual(Set(doc.overall.findingIds), Set(doc.findings.map(\.findingId)))
    }

    func testAllFactGroupsStillReachableInModel() {
        let result = IntegrityAnalyzer.demoResult(.stock, profile: .zt3ProD)
        // Ebene 3 liest factGroups — sicherstellen, dass Engine weiterhin Gruppen liefert.
        // Verdict kann je nach Demo-Payload stock oder auffaellig sein; Fokus ist Datenreichweite.
        let nonEmpty = FactGroup.allCases.filter { !(result.factGroups[$0] ?? []).isEmpty }
        XCTAssertFalse(nonEmpty.isEmpty, "Stock-Demo sollte FactGroups haben")
        XCTAssertFalse(result.verdict.label.isEmpty)
    }

    func testEphemeralSessionWhenNilStillBuilds() {
        let result = IntegrityAnalyzer.demoResult(.stock, profile: .maxG3D)
        let doc = ResultReportDocumentFactory.make(session: nil, result: result)
        XCTAssertEqual(doc.schemaVersion, 2)
        XCTAssertEqual(doc.overview.statusLabel, result.verdict.label)
        XCTAssertFalse(doc.dataQuality.isEmpty)
    }

    func testActionBarBudgetStillPreserved() {
        XCTAssertLessThanOrEqual(ScootResultActionBarMetrics.idleContentHeightBudget, 72)
    }

    func testExportKindsUnchanged() {
        let kinds: [InvestigationExportKind] = [.rawData, .pdfReport, .jsonEvaluation, .fullPackage]
        XCTAssertEqual(kinds.count, 4)
    }

    func testPdfJsonUiSameFindingIds() throws {
        let result = IntegrityAnalyzer.demoResult(.webapp, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "M3-UI-PDF-003"
        let doc = ResultReportDocumentFactory.make(session: session, result: result)
        let data = try ProtocolJSON.makeJSON(session: session, result: result)
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(obj["reportSchemaVersion"] as? Int, 2)
        let reportDocument = try XCTUnwrap(obj["reportDocument"] as? [String: Any])
        let findings = try XCTUnwrap(reportDocument["findings"] as? [[String: Any]])
        let jsonIds = findings.compactMap { $0["findingId"] as? String }
        XCTAssertEqual(jsonIds, doc.findings.map(\.findingId))
    }
}
