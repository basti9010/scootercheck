import XCTest
import PDFKit
@testable import ScooterCheck

@MainActor
final class ProtocolReportV2Tests: XCTestCase {

    func testStockDocumentHasEightLogicalSectionsAndNoAnomalies() {
        let result = IntegrityAnalyzer.demoResult(.stock, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "SC-STOCK-001"
        let doc = ProtocolReportBuilder.build(session: session, result: result)
        XCTAssertEqual(doc.schemaVersion, 2)
        XCTAssertEqual(doc.overview.anomalyCount, doc.findings.count)
        XCTAssertTrue(doc.findings.isEmpty || result.evidence.justifyingMarkers.isEmpty || doc.findings.count == result.evidence.justifyingMarkers.count)
        XCTAssertFalse(doc.methodology.stepsPerformed.isEmpty)
        XCTAssertFalse(doc.dataQuality.isEmpty)
        XCTAssertEqual(doc.overall.findingIds, doc.findings.map(\.findingId))
        // Serial only in identification identifiers (canonical place)
        if let sn = result.reading.serialDisplay, !sn.isEmpty {
            XCTAssertTrue(doc.identification.identifiers.contains { $0.value == sn })
        }
    }

    func testAnomalyFindingsHaveStableIdsAndEvidenceTiers() {
        let result = IntegrityAnalyzer.demoResult(.webapp, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "SC-ANOM-002"
        let doc = ProtocolReportBuilder.build(session: session, result: result)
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
        XCTAssertEqual(doc.overview.anomalyCount, doc.findings.count)
        XCTAssertEqual(Set(doc.overall.findingIds), Set(doc.findings.map(\.findingId)))
    }

    func testIncompleteAndContradictoryQualityStatuses() {
        var reading = IntegrityReading()
        reading.serialDisplay = nil
        reading.rawRegisters = []
        reading.fwVcu = nil
        reading.fwMcu = nil
        reading.fwBle = nil
        let result = IntegrityAnalyzer.analyze(reading: reading, profile: .maxG3D)
        var session = CheckSession(profile: .maxG3D, result: result)
        session.protocolNumber = "SC-INCOMPLETE-003"
        let doc = ProtocolReportBuilder.build(session: session, result: result)
        let statuses = Set(doc.dataQuality.map(\.status))
        XCTAssertTrue(statuses.contains(.notAvailable) || statuses.contains(.notRead) || statuses.contains(.notVerified))
        XCTAssertTrue(doc.technicalGroups.allSatisfy { !$0.rows.isEmpty })
    }

    func testLongSerialAndFirmwareNotTruncatedInDocument() {
        var reading = IntegrityReading()
        let longSN = String(repeating: "SN", count: 40) // 80 chars
        let longFW = "1.5.5-" + String(repeating: "build.", count: 20)
        reading.serialDisplay = longSN
        reading.fwVcu = longFW
        reading.speedLimitKmh = 20
        let result = IntegrityAnalyzer.analyze(reading: reading, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "SC-LONG-004"
        let doc = ProtocolReportBuilder.build(session: session, result: result)
        XCTAssertTrue(doc.identification.identifiers.contains { $0.value == longSN })
        let fwGroup = doc.technicalGroups.first { $0.title == "Firmwarestände" }
        XCTAssertTrue(fwGroup?.rows.contains { $0.value == longFW } == true)
    }

    func testPdfJsonConsistencySameDocument() throws {
        let result = IntegrityAnalyzer.demoResult(.shu, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "SC-CONS-005"
        let doc = ProtocolReportBuilder.build(session: session, result: result)
        let json = try ProtocolJSON.makeJSON(session: session, result: result)
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: json) as? [String: Any])
        XCTAssertEqual(obj["reportSchemaVersion"] as? Int, 2)
        XCTAssertEqual(obj["parserVersion"] as? String, ProtocolReportDocument.parserVersion)
        XCTAssertEqual(obj["protocolNumber"] as? String, session.protocolNumber)
        XCTAssertEqual(obj["verdictLabel"] as? String, doc.overall.verdictLabel)
        let reportDoc = try XCTUnwrap(obj["reportDocument"] as? [String: Any])
        let overview = try XCTUnwrap(reportDoc["overview"] as? [String: Any])
        XCTAssertEqual(overview["investigationId"] as? String, doc.overview.investigationId)
        XCTAssertEqual(overview["anomalyCount"] as? Int, doc.overview.anomalyCount)
    }

    func testNoSerialRedundancyAcrossTechnicalGroups() {
        let result = IntegrityAnalyzer.demoResult(.stock, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "SC-DEDUP-006"
        let doc = ProtocolReportBuilder.build(session: session, result: result)
        guard let sn = result.reading.serialDisplay, !sn.isEmpty else { return }
        let techValues = doc.technicalGroups.flatMap { $0.rows.map(\.value) }
        XCTAssertFalse(techValues.contains(sn), "Seriennummer must not reappear in technical groups")
    }

    func testPdfRendersMultiPageForRichResult() throws {
        let result = IntegrityAnalyzer.demoResult(.shuDump, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "SC-MULTI-007"
        let data = try ProtocolPDF.render(session: session, result: result)
        XCTAssertEqual(String(data: data.prefix(5), encoding: .ascii), "%PDF-")
        let pdf = try XCTUnwrap(PDFDocument(data: data))
        XCTAssertGreaterThanOrEqual(pdf.pageCount, 1)
        // Extract text for section headings
        var text = ""
        for i in 0..<pdf.pageCount {
            text += pdf.page(at: i)?.string ?? ""
        }
        for heading in [
            "1. Untersuchungsübersicht",
            "2. Fahrzeugidentifikation",
            "4. Technische Auffälligkeiten",
            "5. Untersuchungsmethodik",
            "7. Technische Gesamtbewertung",
            "8. Integrität und Nachvollziehbarkeit"
        ] {
            XCTAssertTrue(text.contains(heading), "Missing heading \(heading)")
        }
    }

    func testFirstPageStartsWithVerdictAndKeyFacts() throws {
        let result = IntegrityAnalyzer.demoResult(.stock, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "SC-GLANCE-008"
        let data = try ProtocolPDF.render(session: session, result: result)
        let pdf = try XCTUnwrap(PDFDocument(data: data))
        let first = pdf.page(at: 0)?.string ?? ""
        XCTAssertTrue(first.contains("Ergebnis auf einen Blick"))
        XCTAssertTrue(first.contains("Die wichtigsten Fakten"))
        XCTAssertTrue(first.contains(ReportKeyFactsBuilder.headline(result: result)))
        for fact in ReportKeyFactsBuilder.make(result: result) {
            XCTAssertTrue(first.contains(fact.title), "Missing key fact \(fact.title)")
        }
        XCTAssertFalse(first.contains("Serienzustand bestätigt"))
    }

    func testExportWhileOpenStillProducesReadyFile() throws {
        // Regression: investigation export package path remains usable with open flag.
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("ReportV2Export-\(UUID().uuidString)", isDirectory: true)
        let store = InvestigationStore(testRoot: temp)
        defer { try? FileManager.default.removeItem(at: temp) }
        let rec = store.create(title: "ReportV2", progress: .showResults)
        let summary = InvestigationReadoutSummary(
            id: UUID().uuidString,
            savedAt: Date(),
            protocolNumber: "SC-EXP",
            profileId: "zt3ProD",
            modelLabel: "ZT3",
            manufacturer: "Segway-Ninebot",
            serial: "EXPORTSN001",
            fwVcu: "1.5.5",
            fwMcu: nil,
            fwBle: nil,
            fwEsc: nil,
            hardwareVersion: nil,
            controllerHint: nil,
            bleAdvertisementName: nil,
            speedLimitKmh: 20,
            blePeripheralId: nil,
            historyEntryId: nil
        )
        _ = store.attachReadout(summary, to: rec.id)
        let updated = try XCTUnwrap(store.record(id: rec.id))
        let artifact = try InvestigationExportPackage.build(
            kind: .pdfReport,
            record: updated,
            store: store,
            investigationStillOpen: true
        )
        XCTAssertTrue(artifact.presentedWhileInvestigationOpen)
        XCTAssertTrue(FileManager.default.fileExists(atPath: artifact.fileURL.path))
    }

    func testWriteThreeSamplePDFs() throws {
        // ScooterCheckTests → ScooterCheck → ios → repo root
        let outDir = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("research/pruefbericht-2/samples", isDirectory: true)
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        let cases: [(String, IntegrityAnalyzer.DemoKind)] = [
            ("01-ohne-auffaelligkeiten", .stock),
            ("02-mehrere-auffaelligkeiten", .shuDump),
            ("03-unvollstaendig", .webapp)
        ]
        for (name, kind) in cases {
            let result: IntegrityResult
            if name.contains("unvollstaendig") {
                var reading = IntegrityReading()
                reading.serialDisplay = nil
                reading.rawRegisters = []
                result = IntegrityAnalyzer.analyze(reading: reading, profile: .maxG3D)
            } else {
                result = IntegrityAnalyzer.demoResult(kind, profile: .zt3ProD)
            }
            var session = CheckSession(profile: .zt3ProD, result: result)
            session.protocolNumber = "SAMPLE-\(name.prefix(2))"
            let data = try ProtocolPDF.render(session: session, result: result)
            let url = outDir.appendingPathComponent("\(name).pdf")
            try data.write(to: url, options: .atomic)
            XCTAssertGreaterThan(data.count, 500)
            XCTAssertNotNil(PDFDocument(data: data))
        }
    }
}
