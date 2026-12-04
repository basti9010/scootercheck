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
}
