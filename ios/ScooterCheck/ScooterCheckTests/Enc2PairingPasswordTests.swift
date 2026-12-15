import XCTest
@testable import ScooterCheck

@MainActor
final class Enc2PairingPasswordTests: XCTestCase {
    private let legacyPrefix = BleClient.legacyPasswordKeyPrefix

    override func tearDown() {
        BleClient.clearAllStoredPairingPasswords()
        super.tearDown()
    }

    func testClearAllStoredPairingPasswordsRemovesOnlyEnc2Keys() {
        let defaults = UserDefaults.standard
        let keepKey = "app.settings.textSize.v1"
        let previousKeep = defaults.object(forKey: keepKey)
        defaults.set("standard", forKey: keepKey)
        defaults.set(Data(repeating: 0xAB, count: 16), forKey: legacyPrefix + "DEVICE-A")
        defaults.set(Data(repeating: 0xCD, count: 16), forKey: legacyPrefix + "DEVICE-B")
        defaults.set("leave-me", forKey: "unrelated.setting")

        XCTAssertEqual(BleClient.storedPairingPasswordCount(), 2)
        let removed = BleClient.clearAllStoredPairingPasswords()
        XCTAssertEqual(removed, 2)
        XCTAssertEqual(BleClient.storedPairingPasswordCount(), 0)
        XCTAssertEqual(defaults.string(forKey: "unrelated.setting"), "leave-me")
        XCTAssertEqual(defaults.string(forKey: keepKey), "standard")

        defaults.removeObject(forKey: "unrelated.setting")
        if let previousKeep {
            defaults.set(previousKeep, forKey: keepKey)
        } else {
            defaults.removeObject(forKey: keepKey)
        }
    }

    func testSessionPasswordIsNeverWrittenToUserDefaults() {
        let password = Data(repeating: 0x42, count: 16)
        BleClient.storeSessionPairingPassword(password, for: "DEVICE-S")

        XCTAssertEqual(BleClient.sessionPairingPassword(for: "DEVICE-S"), password)
        XCTAssertNil(UserDefaults.standard.object(forKey: legacyPrefix + "DEVICE-S"))
        XCTAssertEqual(BleClient.storedPairingPasswordCount(), 1)

        XCTAssertEqual(BleClient.clearAllStoredPairingPasswords(), 1)
        XCTAssertNil(BleClient.sessionPairingPassword(for: "DEVICE-S"))
    }

    func testInvalidLengthSessionPasswordIsIgnored() {
        BleClient.storeSessionPairingPassword(Data(repeating: 0x01, count: 8), for: "DEVICE-X")
        XCTAssertNil(BleClient.sessionPairingPassword(for: "DEVICE-X"))
        XCTAssertEqual(BleClient.storedPairingPasswordCount(), 0)
    }

    func testPurgeLegacyRemovesPersistedPasswords() {
        UserDefaults.standard.set(Data(repeating: 0xEE, count: 16), forKey: legacyPrefix + "OLD")
        XCTAssertEqual(BleClient.purgeLegacyStoredPairingPasswords(), 1)
        XCTAssertNil(UserDefaults.standard.object(forKey: legacyPrefix + "OLD"))
    }
}
