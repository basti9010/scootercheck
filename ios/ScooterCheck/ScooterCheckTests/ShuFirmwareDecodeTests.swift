import XCTest
@testable import ScooterCheck

/// SHU-/Ninebot-Protokoll-Parität der Firmware-Nummern (nbdoc note [3]).
final class ShuFirmwareDecodeTests: XCTestCase {

    func testClassicEscSkipsPcbNibble() {
        // 0x1101 → PCB 1, Firmware V1.0.1 (nicht 17.0.1)
        XCTAssertEqual(RegisterScale.firmware(0x1101), "1.0.1")
        XCTAssertEqual(RegisterScale.firmwarePcb(0x1101), 1)
        XCTAssertNotEqual(RegisterScale.firmware(0x1101), "17.0.1")
    }

    func testShuReferenceF3Versions() {
        // LE wire: 61 01 → 0x0161 → 1.6.1
        XCTAssertEqual(RegisterScale.firmware(0x0161), "1.6.1")
        // LE: 40 02 → 0x0240 → 2.4.0
        XCTAssertEqual(RegisterScale.firmware(0x0240), "2.4.0")
        // LE: 57 01 → 0x0157 → 1.5.7
        XCTAssertEqual(RegisterScale.firmware(0x0157), "1.5.7")
        // BLE 0.4.5
        XCTAssertEqual(RegisterScale.firmware(0x0045), "0.4.5")
    }

    func testBmsFourNibblesNotThreePart() {
        // 0x4168 → SHU 4.1.6.8 — nie 65.6.8
        XCTAssertEqual(RegisterScale.firmwareBms(0x4168), "4.1.6.8")
        XCTAssertEqual(RegisterScale.firmwareFourNibbles(0x4168), "4.1.6.8")
        XCTAssertNotEqual(RegisterScale.firmware(0x4168), "4.1.6.8")
        XCTAssertEqual(RegisterScale.firmware(0x4168), "1.6.8") // 3-teilig ohne PCB-Nibble
    }

    func testFirmwareBytesNeverShowsByteDecimal() {
        let four = Data([0x61, 0x01, 0x57, 0x01])
        XCTAssertEqual(RegisterScale.firmwareBytes(four), "1.6.1")
        XCTAssertNotEqual(RegisterScale.firmwareBytes(four), "97.1.87.1")
        let alt = Data([0x55, 0x01, 0x52, 0x01])
        XCTAssertEqual(RegisterScale.firmwareBytes(alt), "1.5.5")
    }

    func testApplyBmsUsesFourNibbles() {
        var reading = IntegrityReading()
        let spec = DiagnosticMap.Spec(
            id: "bms_fw", board: .bms, register: Nb.Register.disVersion, readLen: 2, category: .firmware
        )
        DiagnosticMap.apply(spec: spec, data: Data([0x68, 0x41]), into: &reading) // LE 0x4168
        XCTAssertEqual(reading.fwBms, "4.1.6.8")
    }

    func testApplyVcuUsesNibbleMajor() {
        var reading = IntegrityReading()
        let spec = DiagnosticMap.Spec(
            id: "g3_vcu_fw", board: .vcuG3, register: Nb.G3Register.vcuVersion, readLen: 2, category: .firmware
        )
        DiagnosticMap.apply(spec: spec, data: Data([0x01, 0x11]), into: &reading) // LE 0x1101
        XCTAssertEqual(reading.fwVcu, "1.0.1")
    }

    func testDirectBmsOverridesProxy() {
        var reading = IntegrityReading()
        let proxy = DiagnosticMap.Spec(
            id: "g3_bms_fw", board: .vcuG3, register: Nb.G3Register.bmsVersion, readLen: 2, category: .firmware
        )
        let direct = DiagnosticMap.Spec(
            id: "g3_bms_fw_direct", board: .bmsG3, register: 0x0E, readLen: 2, category: .firmware
        )
        DiagnosticMap.apply(spec: proxy, data: Data([0x68, 0x41]), into: &reading)
        XCTAssertEqual(reading.fwBms, "4.1.6.8")
        DiagnosticMap.apply(spec: direct, data: Data([0x78, 0x41]), into: &reading) // 4.1.7.8
        XCTAssertEqual(reading.fwBms, "4.1.7.8")
    }

    func testXiaomiEscUsesShuNibbleDecode() {
        XCTAssertEqual(
            XiaomiDiagnosticMap.decode(
                spec: XiaomiDiagnosticMap.Spec(
                    id: "esc_fw", board: .esc, register: Xiaomi.Register.firmware, readLen: 2
                ),
                data: Data([0x01, 0x11])
            ),
            "1.0.1"
        )
    }
}
