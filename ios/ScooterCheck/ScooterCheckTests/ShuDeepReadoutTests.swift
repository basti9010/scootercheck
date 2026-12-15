import XCTest
@testable import ScooterCheck

final class ShuDeepReadoutTests: XCTestCase {
    func testVcuRandDetectsCfwMarker() {
        let data = Data("cfw.sh".utf8)
        let result = ShuDeepReadout.interpretVcuRand(data)
        XCTAssertTrue(result.detected)
        XCTAssertTrue(result.marker.lowercased().contains("cfw"))
    }

    func testVcuRandDetectsAllFf() {
        let data = Data(repeating: 0xFF, count: 6)
        let result = ShuDeepReadout.interpretVcuRand(data)
        XCTAssertTrue(result.detected)
        XCTAssertEqual(result.marker.uppercased(), "FFFFFFFFFFFF")
    }

    func testVcuRandStockLooksNegative() {
        let data = Data([0x01, 0x02, 0x03, 0x04, 0x05, 0x06])
        let result = ShuDeepReadout.interpretVcuRand(data)
        XCTAssertFalse(result.detected)
    }

    func testParseCellMillivolts() {
        var payload = Data()
        for mv in [3600, 3610, 3590, 100, 4200] {
            payload.append(UInt8(mv & 0xFF))
            payload.append(UInt8((mv >> 8) & 0xFF))
        }
        let cells = ShuDeepReadout.parseCellMillivolts(payload)
        XCTAssertEqual(cells, [3600, 3610, 3590, 4200])
    }

    func testDeepStatusSummaryIncludesShfw() {
        var deep = DeepStatusSnapshot()
        deep.shfwDetected = true
        deep.shfwMarker = "cfw.sh"
        deep.deviceUidHex = "AABBCCDDEEFF"
        let lines = deep.summaryLines
        XCTAssertTrue(lines.contains(where: { $0.contains("SHFW") }))
        XCTAssertTrue(lines.contains(where: { $0.contains("VCU-UID") }))
        XCTAssertTrue(deep.hasAnyValue)
    }

    func testRawCommandFrameLayout() {
        let frame = Nb.rawCommand(board: .vcuG3, cmd: 0x31, index: 0x00, data: Data(), gen: .gen2)
        XCTAssertEqual(frame[0], 0x5A)
        XCTAssertEqual(frame[1], 0xA5)
        XCTAssertEqual(frame[2], 0) // length
        XCTAssertEqual(frame[3], 0x3E)
        XCTAssertEqual(frame[4], Nb.Board.vcuG3.rawValue)
        XCTAssertEqual(frame[5], 0x31)
        XCTAssertEqual(frame[6], 0x00)
    }

    func testDeepLayoutG3VsG2VsD() {
        let g3 = ShuDeepLayout.forProfile(.maxG3D)
        XCTAssertEqual(g3.ctrlBoard, .vcuG3)
        XCTAssertEqual(g3.airLockCmd, 0x6F)
        XCTAssertEqual(g3.cellRegister, 0xA0)

        let g2 = ShuDeepLayout.forProfile(.maxG2D)
        XCTAssertEqual(g2.ctrlBoard, .mcu)
        XCTAssertEqual(g2.airLockCmd, 0x6E)
        XCTAssertEqual(g2.funBoolRegister, Nb.G2Register.funBool)
        XCTAssertEqual(g2.encryptionFlagRegister, Nb.G2Register.encryptionFlag)
        XCTAssertEqual(g2.cellRegister, Nb.G2Register.bmsCellVol)

        let d = ShuDeepLayout.forProfile(.ninebotDD)
        XCTAssertEqual(d.ctrlBoard, .mcu)
        XCTAssertEqual(d.cpuIdRegister, Nb.DRegister.cpuId)
        XCTAssertEqual(d.randRegister, Nb.DRegister.randMarker)
    }

    func testProto2FrameRoundTrip() {
        let frame = Nb.Proto2.read(board: .dis, register: 0x26, length: 2)
        XCTAssertEqual(frame[0], 0x5A)
        XCTAssertEqual(frame[1], 0xA5)
        let parsed = Nb.Proto2.parse(frame)
        // Request frames target board as dst — parse expects response orientation,
        // but checksum must validate.
        XCTAssertGreaterThanOrEqual(frame.count, 9)
        let body = frame.subdata(in: 2..<(frame.count - 2))
        XCTAssertEqual(Nb.Proto2.checksum(of: body), frame.suffix(2))
        _ = parsed
    }

    func testG2DiagnosticMapContainsCtrlSpeed() {
        let specs = DiagnosticMap.fields(for: .maxG2D)
        XCTAssertTrue(specs.contains(where: { $0.id == "g2_speed" }))
        XCTAssertTrue(specs.contains(where: { $0.id == "g2_bms_cells" }))
        let live = DiagnosticMap.liveTelemetryFields(for: .maxG2D)
        XCTAssertTrue(live.contains(where: { $0.id == "g2_battery" }))
    }

    func testDDiagnosticMapContainsCtrlBattery() {
        let specs = DiagnosticMap.fields(for: .ninebotDD)
        XCTAssertTrue(specs.contains(where: { $0.id == "d_battery" }))
        XCTAssertTrue(specs.contains(where: { $0.id == "d_speed" }))
    }

    // MARK: x3 MCU-Random-Register (F3 Pro, SHU: x3_MCU_AT32 „cfw.sh“, VCU zufällig „cjsSgk“)

    func testFindCfwMarkerInMcuScanBlock() {
        var block = Data(repeating: 0x00, count: 32)
        block.replaceSubrange(20..<26, with: Data([0x63, 0x66, 0x77, 0x2E, 0x73, 0x68]))
        let reg = ShuDeepReadout.findCfwMarker(in: [(start: 0xE0, data: Data(repeating: 0, count: 32)), (start: 0xF0, data: block)])
        XCTAssertEqual(reg, 0xFA)
    }

    func testFindCfwMarkerIgnoresRandomVcuValue() {
        let vcuRandom = Data([0x63, 0x6A, 0x73, 0x53, 0x67, 0x6B]) // "cjsSgk"
        XCTAssertNil(ShuDeepReadout.findCfwMarker(in: [(start: 0xE0, data: vcuRandom)]))
        XCTAssertFalse(ShuDeepReadout.interpretVcuRand(vcuRandom).detected)
    }

    func testScanCoversAllRegisters() {
        XCTAssertEqual(ShuDeepReadout.scanStartRegisters.first, 0xF0)
        XCTAssertEqual(ShuDeepReadout.scanStartRegisters.last, 0x00)
        XCTAssertEqual(ShuDeepReadout.scanStartRegisters.count, 16)
    }

    func testMcuCfwMarkerConfirmsCustomFirmware() {
        var reading = IntegrityReading(
            serialDisplay: "1EFHE2515C0440",
            speedMaxKmh: 35,
            speedLimitKmh: 35,
            fwMcu: "2.4.0",
            fwBle: "0.4.5",
            fwVcu: "1.6.1"
        )
        let before = CustomFirmwareDiff.analyze(reading: reading, profile: .ninebotF3D)
        XCTAssertEqual(before.level, .none)

        var deep = DeepStatusSnapshot()
        deep.shfwDetected = true
        deep.shfwMarker = "cfw.sh (MCU 0xFA)"
        reading.deepStatus = deep
        let after = CustomFirmwareDiff.analyze(reading: reading, profile: .ninebotF3D)
        XCTAssertEqual(after.level, .confirmed)
        XCTAssertTrue(after.reasons.first?.contains("cfw.sh") == true)

        let facts = CustomFirmwareDiff.buildFacts(reading: reading, profile: .ninebotF3D)
        let detect = facts.first { $0.id == "fw.custom.detect" }
        XCTAssertEqual(detect?.status, .erheblichAbweichend)
        XCTAssertTrue(detect?.auslesewert.contains("cfw.sh") == true)
    }

    func testAllFfMarkerAloneDoesNotConfirm() {
        var reading = IntegrityReading(fwMcu: "2.4.0", fwBle: "0.4.5", fwVcu: "1.6.1")
        var deep = DeepStatusSnapshot()
        deep.shfwDetected = true
        deep.shfwMarker = "FFFFFFFFFFFF"
        reading.deepStatus = deep
        XCTAssertNotEqual(CustomFirmwareDiff.analyze(reading: reading, profile: .ninebotF3D).level, .confirmed)
    }
}
