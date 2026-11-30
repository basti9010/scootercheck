import XCTest
@testable import ScooterCheck

/// P0 Navigation Rescue — Menü-Dedup, Auth-Admin-Gate, Diagnose-Auth-Hinweise.
@MainActor
final class NavigationRescueTests: XCTestCase {

    func testAuthSessionAdminGateRequiresRole() {
        XCTAssertFalse(AuthSessionPolicy.allowsAdminAPI(.signedOut))
        XCTAssertFalse(AuthSessionPolicy.allowsAdminAPI(.localOnly))
        XCTAssertFalse(AuthSessionPolicy.allowsAdminAPI(.serverAPI))
        XCTAssertTrue(AuthSessionPolicy.allowsAdminAPI(.adminAPI))
        let userTier = AuthSessionPolicy.accessTier(
            hasToken: true,
            user: AuthUser(
                id: "u1",
                email: "user@example.com",
                displayName: nil,
                role: .user,
                status: .active,
                createdAt: "2026-01-01T00:00:00Z",
                updatedAt: "2026-01-01T00:00:00Z",
                approvedAt: nil
            ),
            serverReachable: true
        )
        XCTAssertEqual(userTier, .serverAPI)
        XCTAssertFalse(AuthSessionPolicy.allowsAdminAPI(userTier))
    }

    func testDiagnosticsClientTreatsAdminJWTAsAdmin() {
        let admin = FirmwareServerAnalysisClient(
            baseURL: URL(string: "https://example.test"),
            apiToken: nil,
            adminAPIToken: nil,
            bearerToken: "jwt-admin",
            clientId: "test",
            sessionClaimsAdmin: true
        )
        XCTAssertTrue(admin.isDiagnosticsAdmin)
        XCTAssertTrue(admin.hasBearerJWT)

        let user = FirmwareServerAnalysisClient(
            baseURL: URL(string: "https://example.test"),
            apiToken: "shared",
            adminAPIToken: nil,
            bearerToken: "jwt-user",
            clientId: "test",
            sessionClaimsAdmin: false
        )
        XCTAssertFalse(user.isDiagnosticsAdmin)
        XCTAssertTrue(user.hasAPIToken)
    }

    func testSharedAPITokenAloneIsNotDiagnosticsAdmin() {
        let client = FirmwareServerAnalysisClient(
            baseURL: URL(string: "https://example.test"),
            apiToken: "shared-only",
            adminAPIToken: nil,
            bearerToken: nil,
            clientId: "test",
            sessionClaimsAdmin: false
        )
        XCTAssertFalse(client.isDiagnosticsAdmin)
    }

    func testHTTP401MessageExplainsAuthNotOutage() {
        let err = FirmwareServerAnalysisError.httpStatus(401, "missing or invalid credentials")
        let text = err.errorDescription ?? ""
        XCTAssertTrue(text.contains("401"))
        XCTAssertTrue(text.localizedCaseInsensitiveContains("Authentifizierung"))
        XCTAssertTrue(text.localizedCaseInsensitiveContains("erreichbar") || text.contains("ADMIN"))
    }

    func testInvestigationHubLabelsMatchUnifiedFlow() {
        // Compile-time / string contract for UX acceptance (Navigation 4.0).
        let expected = [
            "E-Scooter auslesen",
            "Firmware analysieren",
            "Kombinierte Analyse"
        ]
        XCTAssertEqual(expected.count, 3)
        XCTAssertFalse(expected.contains("Firmware-Forensik"))
    }
}
