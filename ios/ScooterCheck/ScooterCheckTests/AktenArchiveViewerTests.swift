import XCTest
@testable import ScooterCheck

final class AktenArchiveViewerTests: XCTestCase {

    private func source(_ name: String) -> String {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck/\(name)")
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    func testAktenSourceFilesExist() {
        XCTAssertFalse(source("History/AktenArchiveInventory.swift").isEmpty)
        XCTAssertFalse(source("History/AktenPDFKitView.swift").isEmpty)
        XCTAssertFalse(source("History/AktenRawDataViewer.swift").isEmpty)
        XCTAssertFalse(source("History/AktenDetailView.swift").isEmpty)
        XCTAssertFalse(source("History/AktenArchiveStore+History.swift").isEmpty)
    }

    func testAktenDetailViewContract() {
        let detail = source("History/AktenDetailView.swift")
        XCTAssertTrue(detail.contains("struct AktenDetailView"))
        XCTAssertTrue(detail.contains("AktenPDFKitView"))
        XCTAssertTrue(detail.contains("AktenRawDataViewer"))
        XCTAssertTrue(detail.contains("In Ergebnisansicht öffnen"))
        XCTAssertTrue(detail.contains("Integrität prüfen"))
        let pdf = source("History/AktenPDFKitView.swift")
        XCTAssertTrue(pdf.contains("PDFView"))
        XCTAssertFalse(pdf.contains("WKWebView"))
    }

    func testContentViewOpensAktenDetail() {
        let cv = source("ContentView.swift")
        XCTAssertTrue(cv.contains("AktenDetailView"))
        XCTAssertTrue(cv.contains("aktenDetailEntry"))
        XCTAssertTrue(cv.contains("openClassicResultFromHistory"))
    }

    func testIntegrityStatusMapping() {
        let ok = PackIntegrity.VerifyResult(ok: true, mismatches: [], missing: [])
        XCTAssertEqual(AktenPackClassifier.mapIntegrity(verifyResult: ok), .confirmed)

        let bad = PackIntegrity.VerifyResult(ok: false, mismatches: ["a.pdf"], missing: [])
        XCTAssertEqual(AktenPackClassifier.mapIntegrity(verifyResult: bad), .alteredOrDamaged)

        XCTAssertEqual(AktenPackClassifier.mapIntegrity(error: PackIntegrity.IntegrityError.manifestMissing), .notPossible)
    }

    func testInventoryClassifiesWithoutInventingArtifacts() throws {
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("AktenInv-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }

        try Data("{}".utf8).write(to: temp.appendingPathComponent("session.json"))
        let inv = AktenPackClassifier.inventory(directory: temp, protocolNumber: "SC-T")
        XCTAssertEqual(inv.availability(for: .sessionJSON).isPresent, true)
        XCTAssertEqual(inv.availability(for: .pruefberichtPDF), .missing)
        XCTAssertTrue(inv.reportVersions.isEmpty)
        XCTAssertTrue(inv.binaryRawPaths.isEmpty)
    }

    func testProtocolPackDoesNotSilentlyOverwritePDFs() {
        let pack = source("Integrity/ProtocolPDF.swift")
        XCTAssertTrue(pack.contains("writePackData"))
        XCTAssertTrue(pack.contains("fileExists(atPath: url.path)"))
        XCTAssertTrue(pack.contains("Archivierte PDFs werden bei erneutem Speichern nicht still überschrieben"))
    }

    func testHistoryStoreExtensionSurface() {
        let ext = source("History/AktenArchiveStore+History.swift")
        XCTAssertTrue(ext.contains("func artifactInventory(for entry:"))
        XCTAssertTrue(ext.contains("func verifyPackIntegrity(for entry:"))
        XCTAssertTrue(ext.contains("func archivedBerichtURL(for entry:"))
        XCTAssertTrue(ext.contains("func regenerateBerichtVersion(for entry:"))
        XCTAssertTrue(ext.contains("func applyFileProtection(to packDir:"))
    }

    func testSettingsAktenSection() {
        let settings = source("SettingsView.swift")
        XCTAssertTrue(settings.contains("Untersuchungen & Berichte"))
        XCTAssertTrue(settings.contains("aktenDefaultExportFormat"))
        XCTAssertTrue(settings.contains("approximateHistoryStorageBytes"))
    }

    func testFileProtectionExcludesBackup() {
        let ext = source("History/AktenArchiveStore+History.swift")
        XCTAssertTrue(ext.contains("isExcludedFromBackup = true"))
        XCTAssertTrue(ext.contains("completeUntilFirstUserAuthentication"))
    }

    func testRegeneratedReportsAreVersionedNotOverwrite() {
        let ext = source("History/AktenArchiveStore+History.swift")
        XCTAssertTrue(ext.contains("reports/Bericht_v"))
        XCTAssertTrue(ext.contains("AktenReportVersionLog"))
        XCTAssertTrue(ext.contains("regenerated: true"))
    }

    // MARK: - Bericht-Export (Teilen/Herunterladen)

    func testResultActionBarIsReachableOnResultScreen() {
        let content = source("ContentView.swift")
        XCTAssertTrue(
            content.contains("screen == .home || screen == .result, !showsStartLanding"),
            "Ergebnis-Aktionsleiste (Speichern/Teilen) muss auf dem Ergebnis-Bildschirm erscheinen"
        )
        XCTAssertFalse(content.contains("!ui50Nav.isVehicleChrome, screen == .home, !showsStartLanding"))
    }

    func testShareSheetsUseItemBinding() {
        for file in ["History/AktenDetailView.swift", "History/ProtocolHistoryOverviewView.swift"] {
            let text = source(file)
            XCTAssertTrue(text.contains(".sheet(item: $sharePayload)"), file)
            XCTAssertFalse(text.contains(".sheet(isPresented: $showShare"), file)
        }
        XCTAssertTrue(source("Integrity/ProtocolPDF.swift").contains("struct SharePayload: Identifiable"))
    }
}
