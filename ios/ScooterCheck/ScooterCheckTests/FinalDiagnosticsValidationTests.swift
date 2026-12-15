import XCTest
@testable import ScooterCheck

/// Final Diagnostics Validation & RC — false-positive prevention + UI contracts.
@MainActor
final class FinalDiagnosticsValidationTests: XCTestCase {

    func testOnlyVerifiedIsFunctionalGreenLabel() {
        for grade in FirmwareDiagnosticsGrade.allCases {
            if grade == .verified || grade == .endToEndVerified {
                XCTAssertEqual(grade.labelDE, "Funktionsfähig")
            } else {
                XCTAssertNotEqual(grade.labelDE, "Funktionsfähig", "\(grade) must not look functional")
            }
        }
    }

    func testHealthFallbackNeverVerified() {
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
        XCTAssertNotEqual(status.grade(for: .ghidra), .verified)
        XCTAssertNotEqual(status.grade(for: .worker), .verified)
    }

    func testDegradedParsesAndIsOrangeNotGreen() {
        let g = FirmwareDiagnosticsGrade.parse("DEGRADED")
        XCTAssertEqual(g, .degraded)
        XCTAssertEqual(g.labelDE, "Eingeschränkt")
        XCTAssertNotEqual(g.color, FirmwareDiagnosticsGrade.verified.color)
    }

    func testSelftestStartDecodesJobId() throws {
        let json = """
        {"jobId":"abc-123","state":"queued","message":"queued","progressPercent":0,"phase":"queued"}
        """.data(using: .utf8)!
        let wrap = try JSONDecoder().decode(FirmwareDiagnosticsSelftestStartResponse.self, from: json)
        XCTAssertEqual(wrap.selftest?.id, "abc-123")
        XCTAssertEqual(wrap.selftest?.state, "queued")
    }

    func testSelftestPollPayloadDecodesComponents() throws {
        let json = """
        {"jobId":"j1","state":"completed","overallGrade":"VERIFIED","components":[
          {"id":"tea","grade":"VERIFIED","detail":"ok","functionalTest":"passed","runtimeSec":0.2},
          {"id":"ghidra","grade":"AVAILABLE","detail":"ready","functionalTest":"ready_only"},
          {"id":"workers","grade":"VERIFIED","detail":"lifecycle ok","functionalTest":"passed","runtimeSec":0.05}
        ],"message":"done","syntheticOnly":true}
        """.data(using: .utf8)!
        let job = try JSONDecoder().decode(FirmwareDiagnosticsSelftest.self, from: json)
        XCTAssertEqual(job.id, "j1")
        XCTAssertEqual(job.overallGrade, .verified)
        XCTAssertEqual(job.gradeLike(.tea), .verified)
        XCTAssertEqual(job.components.first(where: { $0.component == .tea })?.functionalTest, "passed")
    }

    func testMainNavigationIsDiagnosticsFocused() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck/ContentView.swift")
        let src = try String(contentsOf: url, encoding: .utf8)
        // 5.2: Bottom-Tabs Prüfen|Fahrzeuge|Mehr (Berichte als Reiter in Fahrzeuge) — kein Side-Menu, Finden feature-gated.
        XCTAssertTrue(src.contains("GeneralChromeTabBar"))
        XCTAssertTrue(src.contains("MehrHubView") || src.contains("case .mehr"))
        XCTAssertFalse(src.contains("sideMenuOverlay"))
        XCTAssertFalse(src.contains("showAdmin"))
        XCTAssertFalse(AppFeatureFlags.findenTabVisible)
        XCTAssertFalse(AppFeatureFlags.firmwareLabVisible)
        XCTAssertEqual(
            AppFeatureFlags.visibleGeneralTabs.map(\.rawValue),
            ["pruefen", "fahrzeuge", "mehr"]
        )
    }
}

private extension FirmwareDiagnosticsSelftest {
    func gradeLike(_ component: FirmwareDiagnosticsComponent) -> FirmwareDiagnosticsGrade? {
        components.first(where: { $0.component == component })?.grade
    }
}
