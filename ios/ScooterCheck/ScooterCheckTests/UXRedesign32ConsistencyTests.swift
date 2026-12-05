import XCTest
@testable import ScooterCheck

/// UX Redesign 3.2 — Design-Konsistenz, M3-Parität, Export-/A11y-Guardrails.
@MainActor
final class UXRedesign32ConsistencyTests: XCTestCase {

    func testTypographyHierarchyTokensExist() {
        // Verbindliche Hierarchy aus Theme (Dynamic Type via textScale).
        _ = Theme.pageTitle
        _ = Theme.sectionTitle
        _ = Theme.cardTitle
        _ = Theme.body
        _ = Theme.fieldValue
        _ = Theme.meta
        _ = Theme.caption
        _ = Theme.secondary
        XCTAssertEqual(Theme.Icon.chevron, 12)
        XCTAssertEqual(Theme.Icon.standard, 20)
        XCTAssertEqual(Theme.Radius.medium, 12)
        XCTAssertEqual(Theme.Control.buttonMinHeight, 44)
        XCTAssertEqual(Theme.Space.page, Theme.Space.xl)
    }

    func testSpacingSystemIsCentralized() {
        XCTAssertEqual(Theme.Space.xs, 4)
        XCTAssertEqual(Theme.Space.sm, 8)
        XCTAssertEqual(Theme.Space.md, 10)
        XCTAssertEqual(Theme.Space.lg, 12)
        XCTAssertEqual(Theme.Space.xl, 18)
        XCTAssertEqual(Theme.Space.cardPadding, Theme.Space.lg)
        XCTAssertEqual(Theme.Space.listGap, 8)
    }

    func testActionBarBudgetPreserved() {
        XCTAssertLessThanOrEqual(ScootResultActionBarMetrics.idleContentHeightBudget, 72)
    }

    func testM3FactoryProducesReachableFindingsAndExtendedData() {
        let result = IntegrityAnalyzer.demoResult(.webapp, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "UX32-M3-001"
        let doc = ResultReportDocumentFactory.make(session: session, result: result)

        XCTAssertEqual(doc.schemaVersion, 2)
        XCTAssertFalse(doc.findings.isEmpty)
        XCTAssertEqual(doc.findings.first?.findingId, "F-01")
        XCTAssertFalse(doc.dataQuality.isEmpty)
        XCTAssertFalse(doc.methodology.stepsPerformed.isEmpty)

        let groups = FactGroup.allCases.filter { !(result.factGroups[$0] ?? []).isEmpty }
        XCTAssertFalse(groups.isEmpty, "Extended Hub braucht FactGroups")
    }

    func testPdfJsonUiFindingParity() throws {
        let result = IntegrityAnalyzer.demoResult(.shu, profile: .zt3ProD)
        var session = CheckSession(profile: .zt3ProD, result: result)
        session.protocolNumber = "UX32-PARITY-002"
        let doc = ResultReportDocumentFactory.make(session: session, result: result)
        let data = try ProtocolJSON.makeJSON(session: session, result: result)
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let reportDocument = try XCTUnwrap(obj["reportDocument"] as? [String: Any])
        let findings = try XCTUnwrap(reportDocument["findings"] as? [[String: Any]])
        let jsonIds = findings.compactMap { $0["findingId"] as? String }
        XCTAssertEqual(jsonIds, doc.findings.map(\.findingId))
        XCTAssertEqual(obj["reportSchemaVersion"] as? Int, 2)
    }

    func testExportKindsComplete() {
        let kinds: [InvestigationExportKind] = [.rawData, .pdfReport, .jsonEvaluation, .fullPackage]
        XCTAssertEqual(Set(kinds.map(\.rawValue)).count, 4)
    }

    func testBrandAccentUnchanged() {
        // #6BDBC2 ≈ rgb(0.42, 0.86, 0.76) — keine neue Designsprache.
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(Theme.accent).getRed(&r, green: &g, blue: &b, alpha: &a)
        XCTAssertEqual(r, 0.42, accuracy: 0.02)
        XCTAssertEqual(g, 0.86, accuracy: 0.02)
        XCTAssertEqual(b, 0.76, accuracy: 0.02)
    }

    func testRadarStatusTitlesRemainDistinct() {
        let titles = Set([
            BLERadarScanState.radarActive,
            .bleScanActive,
            .backgroundScanLimited,
            .radarEnded
        ].map(\.compactTitle))
        XCTAssertEqual(titles.count, 4)
        XCTAssertFalse(titles.contains("Radar aktiv"))
    }

    /// UI 5.0 APPROVED chrome: ScootPageHeader on Find/Akten/Privacy; generic thumbnails; no host banner.
    func testUI50ApprovedChromeSourceContracts() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck", isDirectory: true)

        func source(_ relative: String) throws -> String {
            let url = root.appendingPathComponent(relative)
            return try String(contentsOf: url, encoding: .utf8)
        }

        let findHub = try source("ScooterFindHubView.swift")
        XCTAssertTrue(findHub.contains("ScootPageHeader("))
        XCTAssertFalse(findHub.contains("PageTitle(text:"))

        let history = try source("History/ProtocolHistoryOverviewView.swift")
        XCTAssertTrue(history.contains("ScootPageHeader("))
        XCTAssertTrue(history.contains("ScooterThumbnailAsset.name(for:"))
        XCTAssertTrue(history.contains("Akten durchsuchen"))
        XCTAssertTrue(history.contains("verdictFilter"))
        XCTAssertFalse(history.contains("CheckCoverThumbnail("))
        XCTAssertFalse(history.contains("PageTitle(text:"))

        let privacy = try source("PrivacyView.swift")
        XCTAssertTrue(privacy.contains("ScootPageHeader("))
        XCTAssertFalse(privacy.contains("PageTitle(text:"))

        let chrome = try source("VehicleIntelligence/VehicleChromeHost.swift")
        XCTAssertTrue(chrome.contains("VehicleChromeTabBar("))
        XCTAssertFalse(chrome.contains("DesignPendingBanner("))

        let investigation = try source("Investigation/InvestigationHubView.swift")
        XCTAssertTrue(investigation.contains("ScootPageHeader("))
        XCTAssertTrue(investigation.contains("Untersuchungen durchsuchen"))
        XCTAssertTrue(investigation.contains("ScooterThumbnailAsset.name("))
        XCTAssertFalse(investigation.contains("PageTitle(text:"))

        // Analyse / forensic result chrome (ScootPageHeader, DQ labels, no unsupported manipulation).
        let resultViews = try source("Integrity/ResultInvestigationViews.swift")
        XCTAssertTrue(resultViews.contains("ScootPageHeader("))
        XCTAssertTrue(resultViews.contains("DataQualityBadge("))
        XCTAssertTrue(resultViews.contains("fehlende Daten"))
        XCTAssertTrue(resultViews.contains("kein Manipulationsbeweis"))
        XCTAssertTrue(resultViews.contains("Theme.verdictBadgeTitle"))

        let resultChrome = try source("Integrity/IntegrityResultChrome.swift")
        XCTAssertTrue(resultChrome.contains("DataQualityBadge"))
        XCTAssertTrue(resultChrome.contains("FindingChrome"))
        XCTAssertTrue(resultChrome.contains("readingLooksMissing"))
        XCTAssertTrue(resultChrome.contains("Marker-ID:"))

        // Firmware-Labor APPROVED chrome honesty (hub + analysis).
        let fwHub = try source("FirmwareForensics/FirmwareForensicsHubView.swift")
        XCTAssertTrue(fwHub.contains("ScootPageHeader("))
        XCTAssertTrue(fwHub.contains("Importierte Datei"))
        XCTAssertTrue(fwHub.contains("FactoryIntelligence.versionIsNotStockProof"))
        XCTAssertFalse(fwHub.contains("PageTitle(text:"))
        XCTAssertFalse(fwHub.localizedCaseInsensitiveContains("flashen"))
        XCTAssertFalse(fwHub.localizedCaseInsensitiveContains("entsperren"))

        let fwAnalysis = try source("FirmwareForensics/FirmwareForensicsAnalysisView.swift")
        XCTAssertTrue(fwAnalysis.contains("ScootPageHeader("))
        XCTAssertTrue(fwAnalysis.contains("Theme.card"))
        XCTAssertTrue(fwAnalysis.contains("Archiv SHA-256"))
        XCTAssertTrue(fwAnalysis.contains("nicht erfunden"))
        XCTAssertTrue(fwAnalysis.contains("FactoryIntelligence.versionIsNotStockProof"))
        XCTAssertFalse(fwAnalysis.contains(".navigationTitle("))
        XCTAssertFalse(fwAnalysis.localizedCaseInsensitiveContains("Firmware flashen"))
        XCTAssertFalse(fwAnalysis.localizedCaseInsensitiveContains("Unlock starten"))

        XCTAssertTrue(ScooterThumbnailAsset.vehicleAssetsPending)
        XCTAssertEqual(
            ScooterThumbnailAsset.name(for: ScooterProfile.zt3ProD),
            ScooterThumbnailAsset.generic
        )
    }
}
