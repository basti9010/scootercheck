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

    // MARK: - 5.2 Kernfakten / Urteil

    func testKeyFactsAlwaysListSixCorePointsInOrder() {
        for kind in IntegrityAnalyzer.DemoKind.allCases {
            let result = IntegrityAnalyzer.demoResult(kind, profile: .zt3ProD)
            let facts = ReportKeyFactsBuilder.make(result: result)
            XCTAssertEqual(facts.map(\.id), ["speed", "zeroStart", "firmware", "serial", "odometer", "battery"], "\(kind)")
            XCTAssertTrue(facts.allSatisfy { !$0.value.isEmpty && !$0.title.isEmpty })
        }
    }

    func testZeroStartIsOwnKeyFactAndDoesNotColourSpeed() {
        let base = IntegrityAnalyzer.demoResult(.stock, profile: .zt3ProD)
        var reading = base.reading
        reading.startSpeedKmh = 0
        let active = IntegrityAnalyzer.analyze(reading: reading, profile: .zt3ProD)
        let facts = Dictionary(uniqueKeysWithValues: ReportKeyFactsBuilder.make(result: active).map { ($0.id, $0) })
        XCTAssertEqual(facts["zeroStart"]?.value, "aktiv")
        XCTAssertEqual(facts["zeroStart"]?.tone, .alert)
        if !ReportKeyFactsBuilder.speedExceedsRated(active) {
            XCTAssertNotEqual(facts["speed"]?.tone, .alert)
        }

        reading.startSpeedKmh = 3
        let kick = IntegrityAnalyzer.analyze(reading: reading, profile: .zt3ProD)
        let kickFact = ReportKeyFactsBuilder.make(result: kick).first { $0.id == "zeroStart" }
        XCTAssertEqual(kickFact?.value, "aus (ab 3 km/h)")
        XCTAssertEqual(kickFact?.tone, .ok)
    }

    func testStockDemoNeverClaimsConfirmedStock() {
        let result = IntegrityAnalyzer.demoResult(.stock, profile: .zt3ProD)
        XCTAssertFalse(ReportKeyFactsBuilder.speedExceedsRated(result))
        XCTAssertNotEqual(ReportKeyFactsBuilder.make(result: result).first?.tone, .alert)
        if result.verdict == .stock {
            XCTAssertEqual(ReportKeyFactsBuilder.headline(result: result), "Keine Veränderung gefunden")
        }
        XCTAssertEqual(VerdictLevel.stock.label, "Keine Veränderung gefunden")
        for level in VerdictLevel.allCases {
            XCTAssertFalse(level.label.lowercased().contains("bestätigt"))
            XCTAssertFalse(Theme.verdictBadgeTitle(level).lowercased().contains("bestätigt"))
        }
        let firmware = ReportKeyFactsBuilder.make(result: result).first { $0.id == "firmware" }
        XCTAssertNotEqual(firmware?.value, "original")
    }

    func testRaisedSpeedLimitLeadsHeadlineAndKeyFact() {
        let profile = ScooterProfile.zt3ProD
        var reading = IntegrityAnalyzer.fillDemo(.stock, profile: profile)
        reading.speedLimitKmh = 32
        reading.speedMaxKmh = 32
        let result = IntegrityAnalyzer.analyze(reading: reading, profile: profile)

        XCTAssertTrue(ReportKeyFactsBuilder.speedExceedsRated(result))
        XCTAssertEqual(ReportKeyFactsBuilder.headline(result: result), "Höchstgeschwindigkeit wurde verändert")
        let sentence = try? XCTUnwrap(ReportKeyFactsBuilder.speedSentence(result: result))
        XCTAssertTrue(sentence?.contains("32 km/h") ?? false)
        let speed = ReportKeyFactsBuilder.make(result: result)[0]
        XCTAssertEqual(speed.tone, .alert)
        XCTAssertEqual(speed.value, "32 km/h")
        XCTAssertEqual(speed.reference, "Zulässig: bis 22 km/h")
    }

    func testTwentyTwoKmhIsAllowedOnGermanScooters() {
        let profile = ScooterProfile.zt3ProD
        XCTAssertEqual(ReportKeyFactsBuilder.allowedSpeedKmh(profile), 22)
        var reading = IntegrityAnalyzer.fillDemo(.stock, profile: profile)
        reading.speedLimitKmh = 22
        reading.speedMaxKmh = 22
        let result = IntegrityAnalyzer.analyze(reading: reading, profile: profile)
        XCTAssertFalse(ReportKeyFactsBuilder.speedExceedsRated(result))
        XCTAssertNil(ReportKeyFactsBuilder.speedSentence(result: result))
        XCTAssertNotEqual(ReportKeyFactsBuilder.make(result: result)[0].tone, .alert)
    }

    func testMissingValuesAreMarkedNotReadable() {
        let profile = ScooterProfile.zt3ProD
        var reading = IntegrityAnalyzer.fillDemo(.stock, profile: profile)
        reading.odometerKm = nil
        reading.batteryHealth = nil
        reading.chargeCycles = nil
        reading.speedLimitKmh = nil
        reading.speedMaxKmh = nil
        let result = IntegrityAnalyzer.analyze(reading: reading, profile: profile)
        let facts = Dictionary(uniqueKeysWithValues: ReportKeyFactsBuilder.make(result: result).map { ($0.id, $0) })
        XCTAssertEqual(facts["odometer"]?.value, ReportKeyFactsBuilder.notReadable)
        XCTAssertEqual(facts["battery"]?.value, ReportKeyFactsBuilder.notReadable)
        XCTAssertEqual(facts["odometer"]?.tone, .unknown)
    }

    func testOdometerUsesGermanGrouping() {
        let profile = ScooterProfile.zt3ProD
        var reading = IntegrityAnalyzer.fillDemo(.stock, profile: profile)
        reading.odometerKm = 1284.4
        let result = IntegrityAnalyzer.analyze(reading: reading, profile: profile)
        let odo = ReportKeyFactsBuilder.make(result: result).first { $0.id == "odometer" }
        XCTAssertEqual(odo?.value, "1.284 km")
    }

    func testVehicleChromeHostDisabledInFavourOfReportTabs() {
        XCTAssertFalse(AppFeatureFlags.vehicleChromeHostEnabled)
    }
}
