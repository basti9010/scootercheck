import XCTest
@testable import ScooterCheck

final class AppUpdateGateTests: XCTestCase {
    func testAuthGateWrapsContentInAppUpdateGate() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck/Auth/AuthGateView.swift")
        let src = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(src.contains("AppUpdateGateView"), "AuthGate must wrap behind AppUpdateGateView.")
    }

    func testAppRootStillUsesAuthGateView() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck/ScooterCheckApp.swift")
        let src = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(src.contains("AuthGateView(auth:"))
        XCTAssertFalse(src.contains("authGateEnabled"))
    }

    func testUpdateResponseCodingKeys() throws {
        let json = """
        {
          "update_required": true,
          "minimum_version": "1.0.0",
          "latest_version": "1.0.0",
          "minimum_build": 10,
          "latest_build": 20,
          "store_url": "itms-beta://testflight.apple.com",
          "message": "Bitte updaten",
          "client_version": "1.0.0",
          "client_build": 5
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AppUpdateCheckResponse.self, from: json)
        XCTAssertTrue(decoded.updateRequired)
        XCTAssertEqual(decoded.latestBuild, 20)
        XCTAssertEqual(decoded.clientBuild, 5)
        XCTAssertEqual(decoded.storeURL, "itms-beta://testflight.apple.com")
    }

    func testCheckerUsesClientUpdatePath() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck/Auth/AppUpdateChecker.swift")
        let src = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(src.contains("/client/update"))
        XCTAssertTrue(src.contains("AppUpdateCheckResponse"))
    }

    func testSoftFailuresAllowAppStart() {
        XCTAssertTrue(AppUpdateCheckError.httpStatus(404).allowsAppStart)
        XCTAssertTrue(AppUpdateCheckError.network("offline").allowsAppStart)
        XCTAssertTrue(AppUpdateCheckError.decode.allowsAppStart)
    }

    func testGateFailsOpenOnCheckError() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck/Auth/AppUpdateGateView.swift")
        let src = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(src.contains("Soft-Fail"))
        XCTAssertFalse(src.contains("checkFailed"))
        XCTAssertFalse(src.contains("Ohne erfolgreiche Prüfung darf ScooterCheck nicht starten"))
    }
}
