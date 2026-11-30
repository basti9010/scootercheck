import XCTest
@testable import ScooterCheck

/// Navigation 4.0 · Admin redesign · Server diagnostics recovery.
@MainActor
final class Navigation40AdminDiagnosticsTests: XCTestCase {

    // MARK: - Main menu

    func testMainMenuHasTwoPrimaryAreasOnly() throws {
        let src = try contents("ContentView.swift")
        XCTAssertTrue(src.contains("E-Scooter-Analyse"))
        XCTAssertTrue(src.contains("Auslesen · Firmware · Berichte"))
        XCTAssertTrue(src.contains("E-Scooter finden"))
        XCTAssertTrue(src.contains("Radar · Gerätewächter · Signalfinder"))
        XCTAssertTrue(src.contains("Wissensbasis"))
        XCTAssertTrue(src.contains("Einstellungen"))
        XCTAssertFalse(src.contains("sideNavRow(\n                    title: \"Prüfungen\""))
        XCTAssertFalse(src.contains("title: \"Datenschutz\""))
        XCTAssertFalse(src.contains("title: \"Admin\""))
        XCTAssertFalse(src.contains("title: \"Abmelden\""))
        XCTAssertFalse(src.contains("title: \"Untersuchen\""))
        XCTAssertFalse(src.contains("showAdmin"))
        XCTAssertFalse(src.contains("showPrivacy"))
        XCTAssertTrue(src.contains("Gespeicherte Analysen"))
    }

    func testPrimaryAndSecondaryNavHelpersPresent() throws {
        let src = try contents("ContentView.swift")
        XCTAssertTrue(src.contains("sideNavPrimaryRow"))
        XCTAssertTrue(src.contains("sideNavSecondaryRow"))
    }

    // MARK: - Analysis hub

    func testAnalysisHubHasThreePathsAndSavedAnalyses() throws {
        let src = try contents("Investigation/InvestigationHubView.swift")
        XCTAssertTrue(src.contains("E-Scooter-Analyse"))
        XCTAssertTrue(src.contains("E-Scooter auslesen"))
        XCTAssertTrue(src.contains("Firmware analysieren"))
        XCTAssertTrue(src.contains("Kombinierte Analyse"))
        XCTAssertTrue(src.contains("Gespeicherte Analysen"))
        XCTAssertTrue(src.contains("onOpenSavedAnalyses"))
    }

    // MARK: - Settings structure

    func testSettingsHostsPrivacyAdminAccount() throws {
        let src = try contents("SettingsView.swift")
        XCTAssertTrue(src.contains("privacySection"))
        XCTAssertTrue(src.contains("administrationSection"))
        XCTAssertTrue(src.contains("accountSection"))
        XCTAssertTrue(src.contains("AdminHubView(auth: auth)"))
        XCTAssertTrue(src.contains("PrivacyView(embeddedInNavigation: true)"))
        XCTAssertTrue(src.contains("Abmelden"))
        XCTAssertFalse(src.contains("FirmwareServerDiagnosticsView()"))
        XCTAssertTrue(src.contains("if auth.isAdmin"))
    }

    // MARK: - Admin navigation (no modal hub)

    func testAdminHubIsPushNotSheet() throws {
        let admin = try contents("Auth/AdminViews.swift")
        XCTAssertTrue(admin.contains("navigationTitle(\"Administration\")"))
        XCTAssertFalse(admin.contains("Button(\"Fertig\")"))
        XCTAssertTrue(admin.contains("Serverdiagnose"))
        XCTAssertTrue(admin.contains("FirmwareServerDiagnosticsView()"))

        let gate = try contents("Auth/AuthGateView.swift")
        XCTAssertFalse(gate.contains("showAdmin"))
        XCTAssertFalse(gate.contains(".sheet(isPresented: $showAdmin)"))
        XCTAssertTrue(gate.contains("AdminHubView(auth: auth)"))

        let content = try contents("ContentView.swift")
        XCTAssertFalse(content.contains(".sheet(isPresented: $showAdmin)"))
    }

    func testAdminUserListUsesMenuNotButtonRows() throws {
        let src = try contents("Auth/AdminViews.swift")
        XCTAssertTrue(src.contains("Menu {"))
        XCTAssertTrue(src.contains("ellipsis"))
        XCTAssertTrue(src.contains("confirmDelete"))
        XCTAssertTrue(src.contains("confirmDisable"))
        XCTAssertTrue(src.contains("confirmPromote"))
        XCTAssertFalse(src.contains(".buttonStyle(.borderedProminent)"))
        XCTAssertTrue(src.contains("Freigeben"))
        XCTAssertTrue(src.contains("AdminUserEditView"))
    }

    // MARK: - Diagnostics status model

    func testUnknownLabelIsNichtGeprueftNotUnavailable() {
        XCTAssertEqual(FirmwareDiagnosticsGrade.unknown.labelDE, "Nicht geprüft")
        XCTAssertEqual(FirmwareDiagnosticsGrade.parse("UNAVAILABLE"), .unknown)
        XCTAssertEqual(FirmwareDiagnosticsGrade.parse("NOT_CHECKED"), .unknown)
        XCTAssertNotEqual(FirmwareDiagnosticsGrade.unknown.labelDE.lowercased(), "unavailable")
        XCTAssertEqual(FirmwareDiagnosticsGrade.configured.labelDE, "Bereit")
        XCTAssertEqual(FirmwareDiagnosticsGrade.available.labelDE, "Bereit")
        XCTAssertEqual(FirmwareDiagnosticsGrade.verified.labelDE, "Funktionsfähig")
        XCTAssertEqual(FirmwareDiagnosticsGrade.degraded.labelDE, "Eingeschränkt")
        // False-positive prevention: green label only for verified.
        XCTAssertNotEqual(FirmwareDiagnosticsGrade.available.labelDE, "Funktionsfähig")
        XCTAssertNotEqual(FirmwareDiagnosticsGrade.configured.color, FirmwareDiagnosticsGrade.verified.color)
    }

    func testDiagnosticsViewHasFullDiagnosticsButton() throws {
        let src = try contents("FirmwareForensics/FirmwareServerDiagnosticsView.swift")
        XCTAssertTrue(src.contains("Vollständige Serverdiagnose starten"))
        XCTAssertTrue(src.contains("pollSelftest"))
        XCTAssertTrue(src.contains("isRunningFullDiagnostics"))
    }

    func testHealthFallbackNeverClaimsVerified() {
        let health = FirmwareWorkerHealth(
            ok: true,
            service: "scootercheck-fw",
            decryptConfigured: true,
            ghidraConfigured: true,
            ghidraEnabled: true,
            llmConfigured: nil,
            llmKeyStatus: nil,
            llmProvider: nil,
            llmModel: nil,
            jwtConfigured: nil,
            retentionDays: nil,
            maxStoredJobs: nil,
            stockFwDir: nil,
            stockRefCount: nil,
            r2Configured: nil,
            capstoneConfigured: nil,
            yaraConfigured: nil,
            unicornConfigured: nil,
            angrLiteConfigured: nil,
            angrEngineConfigured: nil,
            angrTimeoutSec: nil,
            angrMemMb: nil,
            angrCfgDepth: nil,
            angrSymbolic: nil
        )
        let status = FirmwareDiagnosticsStatusMapper.fromWorkerHealth(health)
        XCTAssertEqual(status.grade(for: .tea), .configured)
        XCTAssertEqual(status.grade(for: .ghidra), .configured)
        XCTAssertEqual(status.grade(for: .worker), .available)
        XCTAssertNotEqual(status.grade(for: .tea), .verified)
        let teaDetail = status.components.first(where: { $0.component == .tea })?.detail ?? ""
        XCTAssertTrue(
            teaDetail.contains("Selftest") || teaDetail.contains("Funktionstest"),
            "health fallback must clarify no functional verification: \(teaDetail)"
        )
    }

    func testNilHealthFlagsMapToNichtGeprueft() {
        let health = FirmwareWorkerHealth(
            ok: true,
            service: "scootercheck-fw",
            decryptConfigured: nil,
            ghidraConfigured: nil,
            ghidraEnabled: nil,
            llmConfigured: nil,
            llmKeyStatus: nil,
            llmProvider: nil,
            llmModel: nil,
            jwtConfigured: nil,
            retentionDays: nil,
            maxStoredJobs: nil,
            stockFwDir: nil,
            stockRefCount: nil,
            r2Configured: nil,
            capstoneConfigured: nil,
            yaraConfigured: nil,
            unicornConfigured: nil,
            angrLiteConfigured: nil,
            angrEngineConfigured: nil,
            angrTimeoutSec: nil,
            angrMemMb: nil,
            angrCfgDepth: nil,
            angrSymbolic: nil
        )
        let status = FirmwareDiagnosticsStatusMapper.fromWorkerHealth(health)
        XCTAssertEqual(status.grade(for: .tea), .unknown)
        XCTAssertEqual(FirmwareDiagnosticsGrade.unknown.labelDE, "Nicht geprüft")
        XCTAssertEqual(status.grade(for: .ghidra), .unknown)
    }

    func testServerComponentIdAliasesDecode() throws {
        let json = """
        {"ok":true,"generatedAt":"2026-11-29T12:00:00Z","components":[
          {"id":"auth","grade":"AVAILABLE","detail":"ok"},
          {"id":"decrypt","grade":"AVAILABLE","detail":"TEA path present"},
          {"id":"ghidra","grade":"CONFIGURED","detail":"headless set"},
          {"id":"workers","grade":"AVAILABLE","detail":"idle ready"}
        ]}
        """.data(using: .utf8)!
        let decoder = JSONDecoder()
        let status = try decoder.decode(FirmwareDiagnosticsStatus.self, from: json)
        XCTAssertEqual(status.grade(for: .tea), .available)
        XCTAssertEqual(status.grade(for: .ghidra), .configured)
        XCTAssertEqual(status.grade(for: .worker), .available)
        XCTAssertEqual(status.grade(for: .server), .available)
        XCTAssertNotNil(status.checkedAt)
    }

    func testAuthOutcomesDistinguish401And404() {
        XCTAssertEqual(
            FirmwareServerAnalysisClient.classifyDiagnosticsAuth(
                isConfigured: true,
                clientClaimsAdmin: true,
                diagnosticsHTTPStatus: 401,
                healthSucceeded: true
            ),
            .diagnosticsForbidden
        )
        XCTAssertEqual(
            FirmwareServerAnalysisClient.classifyDiagnosticsAuth(
                isConfigured: true,
                clientClaimsAdmin: true,
                diagnosticsHTTPStatus: 403,
                healthSucceeded: true
            ),
            .diagnosticsForbidden
        )
        XCTAssertEqual(
            FirmwareServerAnalysisClient.classifyDiagnosticsAuth(
                isConfigured: true,
                clientClaimsAdmin: true,
                diagnosticsHTTPStatus: 404,
                healthSucceeded: true
            ),
            .diagnosticsUnavailable
        )
        XCTAssertNotEqual(
            DiagnosticsAuthOutcome.diagnosticsForbidden.labelDE,
            DiagnosticsAuthOutcome.serverUnreachable.labelDE
        )
    }

    func testDiagnosticsViewStillSingleTitle() throws {
        let src = try contents("FirmwareForensics/FirmwareServerDiagnosticsView.swift")
        let titles = src.components(separatedBy: "navigationTitle(\"Serverdiagnose\")").count - 1
        XCTAssertEqual(titles, 1)
        XCTAssertFalse(src.contains("PageTitle(text: \"Serverdiagnose\")"))
        XCTAssertTrue(src.contains("Administration → Serverdiagnose"))
    }

    // MARK: - Helpers

    private func contents(_ relative: String) throws -> String {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck", isDirectory: true)
            .appendingPathComponent(relative)
        return try String(contentsOf: url, encoding: .utf8)
    }
}
