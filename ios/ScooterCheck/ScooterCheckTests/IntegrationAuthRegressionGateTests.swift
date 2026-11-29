import XCTest
@testable import ScooterCheck

/// P0 Integration & Authentication Regression Gate.
@MainActor
final class IntegrationAuthRegressionGateTests: XCTestCase {

    // MARK: - Auth bypass / admin

    func testAuthenticationBypassAbsentInAppRoot() throws {
        let app = sourceURL("ScooterCheckApp.swift")
        let src = try String(contentsOf: app, encoding: .utf8)
        XCTAssertTrue(src.contains("AuthGateView(auth:"))
        XCTAssertFalse(src.contains("DemoAuthBootstrap"))
        XCTAssertFalse(src.contains("authGateEnabled"))
        XCTAssertFalse(src.contains("skipLogin"))
        XCTAssertFalse(src.contains("password123"))
    }

    func testDemoAuthBootstrapFileAbsent() {
        let demo = sourceURL("Auth/DemoAuthBootstrap.swift")
        XCTAssertFalse(FileManager.default.fileExists(atPath: demo.path))
    }

    func testAdminAPIRequiresAdminTier() {
        XCTAssertFalse(AuthSessionPolicy.allowsAdminAPI(.serverAPI))
        XCTAssertTrue(AuthSessionPolicy.allowsAdminAPI(.adminAPI))
        let offlineAdmin = AuthSessionPolicy.accessTier(
            hasToken: true,
            user: makeUser(role: .admin),
            serverReachable: false
        )
        XCTAssertEqual(offlineAdmin, .localOnly)
        XCTAssertFalse(AuthSessionPolicy.allowsAdminAPI(offlineAdmin))
    }

    func testNormalUserNeverGetsAdminTier() {
        let tier = AuthSessionPolicy.accessTier(
            hasToken: true,
            user: makeUser(role: .user),
            serverReachable: true
        )
        XCTAssertEqual(tier, .serverAPI)
        XCTAssertFalse(AuthSessionPolicy.allowsAdminAPI(tier))
    }

    // MARK: - Diagnostics auth classification

    func testHealthSuccessIsNotDiagnosticsAuthorized() {
        let outcome = FirmwareServerAnalysisClient.classifyDiagnosticsAuth(
            isConfigured: true,
            clientClaimsAdmin: false,
            diagnosticsHTTPStatus: 401,
            healthSucceeded: true
        )
        XCTAssertEqual(outcome, .diagnosticsForbidden)
        XCTAssertNotEqual(outcome, .diagnosticsAuthorized)
    }

    func testDiagnostics200IsAuthorized() {
        let outcome = FirmwareServerAnalysisClient.classifyDiagnosticsAuth(
            isConfigured: true,
            clientClaimsAdmin: true,
            diagnosticsHTTPStatus: 200,
            healthSucceeded: true
        )
        XCTAssertEqual(outcome, .diagnosticsAuthorized)
    }

    func testDiagnostics404IsUnavailableNotAuthorized() {
        let outcome = FirmwareServerAnalysisClient.classifyDiagnosticsAuth(
            isConfigured: true,
            clientClaimsAdmin: true,
            diagnosticsHTTPStatus: 404,
            healthSucceeded: true
        )
        XCTAssertEqual(outcome, .diagnosticsUnavailable)
    }

    func testSharedTokenNotDiagnosticsAdmin() {
        let client = FirmwareServerAnalysisClient(
            baseURL: URL(string: "https://example.test"),
            apiToken: "shared",
            adminAPIToken: nil,
            bearerToken: "user-jwt",
            clientId: "c",
            sessionClaimsAdmin: false
        )
        XCTAssertFalse(client.isDiagnosticsAdmin)
    }

    func testAdminJWTOrAdminTokenAuthorizesClientGate() {
        let jwt = FirmwareServerAnalysisClient(
            baseURL: URL(string: "https://example.test"),
            bearerToken: "admin-jwt",
            sessionClaimsAdmin: true
        )
        XCTAssertTrue(jwt.isDiagnosticsAdmin)
        let token = FirmwareServerAnalysisClient(
            baseURL: URL(string: "https://example.test"),
            adminAPIToken: "admin-secret",
            sessionClaimsAdmin: false
        )
        XCTAssertTrue(token.isDiagnosticsAdmin)
    }

    // MARK: - Navigation contract

    func testSideMenuSourceHasNoDuplicateInvestigationEntries() throws {
        let cv = sourceURL("ContentView.swift")
        let src = try String(contentsOf: cv, encoding: .utf8)
        // Navigation 4.0: two primary hubs — no legacy duplicate investigation / admin / logout rows.
        XCTAssertTrue(src.contains("E-Scooter-Analyse"))
        XCTAssertTrue(src.contains("E-Scooter finden"))
        XCTAssertFalse(src.contains("title: \"E-Scooter auslesen\""))
        XCTAssertFalse(src.contains("title: \"Firmware-Forensik\""))
        XCTAssertFalse(src.contains("title: \"Admin\""))
        XCTAssertFalse(src.contains("title: \"Abmelden\""))
        XCTAssertFalse(src.contains("title: \"Untersuchen\""))
    }

    func testBleSearchHeaderHasNoFirmwareForensicsShortcut() throws {
        let cv = sourceURL("ContentView.swift")
        let src = try String(contentsOf: cv, encoding: .utf8)
        // The BLE devicesSearchHeader must not contain a Firmware-Forensik primary shortcut.
        guard let range = src.range(of: "private var devicesSearchHeader") else {
            return XCTFail("devicesSearchHeader missing")
        }
        let tail = String(src[range.lowerBound...])
        let end = tail.range(of: "private var devicesSonarStage")?.lowerBound ?? tail.endIndex
        let header = String(tail[..<end])
        XCTAssertFalse(header.contains("Firmware-Forensik"))
    }

    func testInvestigationHubUnifiedOptionsPresent() throws {
        let hub = sourceURL("Investigation/InvestigationHubView.swift")
        let src = try String(contentsOf: hub, encoding: .utf8)
        XCTAssertTrue(src.contains("E-Scooter auslesen"))
        XCTAssertTrue(src.contains("Firmware analysieren"))
        XCTAssertTrue(src.contains("Kombinierte Analyse"))
        XCTAssertTrue(src.contains("Gespeicherte Analysen"))
    }

    func testDiagnosticsViewSingleNavigationTitle() throws {
        let view = sourceURL("FirmwareForensics/FirmwareServerDiagnosticsView.swift")
        let src = try String(contentsOf: view, encoding: .utf8)
        let titleMatches = src.components(separatedBy: "navigationTitle(\"Serverdiagnose\")").count - 1
        XCTAssertEqual(titleMatches, 1)
        XCTAssertFalse(src.contains("chevron.left"))
        XCTAssertFalse(src.contains("PageTitle(text: \"Serverdiagnose\")"))
        XCTAssertTrue(src.contains("authOutcome"))
        XCTAssertTrue(src.contains("diagnosticsStatusDetailed"))
    }

    // MARK: - Feature parity smoke (compile/API presence)

    func testExportKindsPreserved() {
        let kinds: [InvestigationExportKind] = [.rawData, .pdfReport, .jsonEvaluation, .fullPackage]
        XCTAssertEqual(kinds.count, 4)
    }

    func testQualityEngineAndReportV4Present() {
        XCTAssertEqual(InvestigationQualityReport.currentSchemaVersion, 1)
        XCTAssertEqual(ForensicReportV4.schemaVersion, 4)
    }

    func testSettingsHidesAdminTokenUnlessAdminRole() throws {
        let settings = sourceURL("SettingsView.swift")
        let src = try String(contentsOf: settings, encoding: .utf8)
        XCTAssertTrue(src.contains("if auth.isAdmin"))
        XCTAssertTrue(src.contains("Admin-API-Token"))
        XCTAssertTrue(src.contains("@EnvironmentObject private var auth"))
    }

    // MARK: - Helpers

    private func makeUser(role: AuthUserRole) -> AuthUser {
        AuthUser(
            id: "u-\(role.rawValue)",
            email: "\(role.rawValue)@example.com",
            displayName: nil,
            role: role,
            status: .active,
            createdAt: "2026-01-01T00:00:00Z",
            updatedAt: "2026-01-01T00:00:00Z",
            approvedAt: "2026-01-02T00:00:00Z"
        )
    }

    private func sourceURL(_ relative: String) -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck", isDirectory: true)
            .appendingPathComponent(relative)
    }
}
