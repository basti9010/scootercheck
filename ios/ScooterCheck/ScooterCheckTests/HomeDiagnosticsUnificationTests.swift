import XCTest
@testable import ScooterCheck

/// Gates for Home→Prüfen unification (ScooterCheck 5.1).
final class HomeDiagnosticsUnificationTests: XCTestCase {

    func testFourTabNavigation() {
        XCTAssertEqual(
            AppFeatureFlags.visibleGeneralTabs.map(\.rawValue),
            ["pruefen", "fahrzeuge", "akten", "mehr"]
        )
        XCTAssertEqual(GeneralTab.home.resolvedVisible, .pruefen)
        XCTAssertEqual(GeneralTab.fahrzeuge.systemImage, "scooter")
    }

    func testDefaultSessionTabIsPruefen() {
        let session = VehicleSessionState()
        XCTAssertEqual(session.generalTab, .pruefen)
        XCTAssertEqual(session.previousGeneralTab, .pruefen)
    }

    func testStartLandingContracts() throws {
        let src = try contents("ContentView.swift")
        XCTAssertTrue(src.contains("ScooterDataTransferView("))
        XCTAssertTrue(src.contains("Fahrzeugdiagnostik"))
        XCTAssertTrue(src.contains("Fahrzeug verbinden"))
        XCTAssertTrue(src.contains("Nach E-Scootern suchen"))
        XCTAssertTrue(src.contains("copyrightToTabBarSpacing"))
        XCTAssertTrue(src.contains("homeRecentVehicleEntries"))
        XCTAssertTrue(src.contains("homeNearbySearchSection"))
        XCTAssertTrue(src.contains("homeSearchingPlaceholder"))
        XCTAssertTrue(src.contains("homeRecentExitTransition"))
        XCTAssertTrue(src.contains("Suche E-Scooter in der Nähe"))
        XCTAssertTrue(src.contains("sn:"))
        XCTAssertFalse(src.contains("Letzte Untersuchungen"))
        XCTAssertFalse(src.contains("AnimatedSignalWaves("))
        XCTAssertFalse(src.contains("RotatingSonarIcon("))
        XCTAssertTrue(src.contains("CompactBluetoothSearchIndicator("))
        XCTAssertTrue(src.contains("Letzte Fahrzeuge"))
        // Prüfen-Tab öffnet Diagnose-Start, nicht den alten Investigate-Hub.
        XCTAssertTrue(src.contains("// Prüfen = Diagnose-Start"))
        XCTAssertTrue(src.contains("navigateFromMenu(to: .home)"))
    }

    func testVehicleIdentityDedupePrefersSerial() {
        let a = ProtocolHistoryStore.Entry(
            id: UUID(),
            protocolNumber: "P-1",
            createdAt: Date(),
            profile: .zt3ProD,
            verdict: .stock,
            serialDisplay: "1EFHE2515C0440",
            wasVerifiedAsScooter: true
        )
        let b = ProtocolHistoryStore.Entry(
            id: UUID(),
            protocolNumber: "P-2",
            createdAt: Date().addingTimeInterval(-3600),
            profile: .zt3ProD,
            verdict: .auffaellig,
            serialDisplay: "1efhe2515c0440",
            knownLabel: "Andere Person",
            wasVerifiedAsScooter: true
        )
        let keyA = identityKey(a)
        let keyB = identityKey(b)
        XCTAssertEqual(keyA, keyB)
        XCTAssertNotEqual(a.knownLabel, b.knownLabel)
    }

    // MARK: - Helpers

    private func identityKey(_ entry: ProtocolHistoryStore.Entry) -> String {
        if let sn = entry.serialDisplay?.uppercased().filter({ $0.isLetter || $0.isNumber }),
           sn.count >= 8 {
            return "sn:\(sn)"
        }
        if let pid = entry.blePeripheralId {
            return "ble:\(pid.uuidString)"
        }
        return "id:\(entry.id.uuidString)"
    }

    private func contents(_ relative: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("ScooterCheck")
            .appendingPathComponent(relative)
        return try String(contentsOf: root, encoding: .utf8)
    }
}
