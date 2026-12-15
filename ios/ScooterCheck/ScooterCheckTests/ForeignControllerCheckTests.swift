import XCTest
@testable import ScooterCheck

final class ForeignControllerCheckTests: XCTestCase {

    // MARK: - VESC-Paketformat

    func testCrc16MatchesXmodemCheckValue() {
        XCTAssertEqual(VescProtocol.crc16(Data("123456789".utf8)), 0x31C3)
    }

    func testFirmwareVersionRequestIsSingleReadCommand() {
        XCTAssertEqual([UInt8](VescProtocol.firmwareVersionRequest()), [0x02, 0x01, 0x00, 0x00, 0x00, 0x03])
    }

    func testPayloadRejectsBadCrc() {
        var frame = [UInt8](VescProtocol.packet(payload: Data([0x00, 0x06, 0x05])))
        frame[frame.count - 2] ^= 0xFF
        XCTAssertNil(VescProtocol.payload(ofFrame: Data(frame)))
    }

    private func sampleFwPayload() -> Data {
        var p: [UInt8] = [0x00, 6, 5]
        p += Array("60_MK6".utf8) + [0]
        p += (1...12).map { UInt8($0) }
        p += [1, 0, 0, 0, 1, 0, 0, 0]
        p += Array("Scooter-Pkg".utf8) + [0]
        p += [0xDE, 0xAD, 0xBE, 0xEF]
        return Data(p)
    }

    func testParsesFirmwareVersionReply() throws {
        let info = try XCTUnwrap(VescProtocol.parseFirmwareVersion(sampleFwPayload()))
        XCTAssertEqual(info.major, 6)
        XCTAssertEqual(info.minor, 5)
        XCTAssertEqual(info.versionLabel, "6.05")
        XCTAssertEqual(info.hardwareName, "60_MK6")
        XCTAssertEqual(info.uuidHex, "0102030405060708090A0B0C")
        XCTAssertEqual(info.hardwareType, 0)
        XCTAssertEqual(info.firmwareName, "Scooter-Pkg")
    }

    func testParsesShortReplyFromOldFirmware() throws {
        var p: [UInt8] = [0x00, 3, 40]
        p += Array("410".utf8) + [0]
        let info = try XCTUnwrap(VescProtocol.parseFirmwareVersion(Data(p)))
        XCTAssertEqual(info.versionLabel, "3.40")
        XCTAssertNil(info.uuidHex)
        XCTAssertNil(info.hardwareType)
    }

    func testNinebotFrameIsNotAVescReply() {
        XCTAssertNil(VescProtocol.parseFirmwareVersion(Data([0x5A, 0xA5, 0x01, 0x3E])))
        XCTAssertNil(VescProtocol.payload(ofFrame: Data([0x5A, 0xA5, 0x01, 0x3E, 0x20, 0x01, 0x00])))
    }

    func testAssemblerJoinsBleChunksAndSkipsNoise() {
        let frame = VescProtocol.packet(payload: sampleFwPayload())
        let assembler = VescFrameAssembler()
        var stream = Data([0x55, 0xAA, 0x01])
        stream.append(frame)
        var frames: [Data] = []
        var i = 0
        while i < stream.count {
            let end = min(i + 20, stream.count)
            frames += assembler.append(stream.subdata(in: i..<end))
            i = end
        }
        XCTAssertEqual(frames, [frame])
    }

    // MARK: - Gerätesuche

    func testVescModuleNames() {
        XCTAssertEqual(VescModuleHint.recognize("VESC BLE UART 1A:2B"), .vescName)
        XCTAssertEqual(VescModuleHint.recognize("VESC BUILTIN BLE"), .vescName)
        XCTAssertEqual(VescModuleHint.recognize("Flipsky BT"), .vescVendor)
        XCTAssertNil(VescModuleHint.recognize("NBScooter1234"))
        XCTAssertNil(VescModuleHint.recognize(nil))
    }

    func testNearbyAssociationNeedsStrongRecentSignalAndSkipsConnectedDevice() {
        let now = Date()
        let near = NearbyForeignModule(name: "VESC BLE UART", idShort: "AAAA0001", bestRssi: -60, lastSeen: now, match: .vescName)
        let far = NearbyForeignModule(name: "VESC BLE UART", idShort: "AAAA0002", bestRssi: -90, lastSeen: now, match: .vescName)
        let old = NearbyForeignModule(name: "VESC BLE UART", idShort: "AAAA0003", bestRssi: -55, lastSeen: now.addingTimeInterval(-600), match: .vescName)
        let selfDevice = NearbyForeignModule(name: "VESC BLE UART", idShort: "AAAA0004", bestRssi: -40, lastSeen: now, match: .vescName)
        let result = ForeignModuleAssociation.nearbyModules(
            from: [near, far, old, selfDevice],
            excludingIdShort: "AAAA0004",
            now: now
        )
        XCTAssertEqual(result.map(\.idShort), ["AAAA0001"])
    }

    // MARK: - Bewertung

    func testVescReplyRaisesVerdictAndAppearsInReport() throws {
        var reading = IntegrityReading(bleStack: VescProtocol.bleStackId)
        let info = try XCTUnwrap(VescProtocol.parseFirmwareVersion(sampleFwPayload()))
        reading.foreignController = ForeignControllerSnapshot(vescFirmware: info)

        XCTAssertTrue(ScooterVerification.isVerifiedScooterReading(reading))

        let result = IntegrityAnalyzer.analyze(reading: reading, profile: .maxG3D)
        let fact = try XCTUnwrap(result.facts.first { $0.id == ForeignControllerCheck.vescFactId })
        XCTAssertEqual(fact.status, .erheblichAbweichend)
        XCTAssertTrue(fact.erlaeuterung.contains("Indiz, kein Beweis"))
        let marker = try XCTUnwrap(result.evidence.results.first { $0.fact.markerID == ForeignControllerCheck.evidenceMarker })
        XCTAssertEqual(marker.classification, .starkerHinweis)
        XCTAssertNotEqual(result.verdict, .stock)

        let group = try XCTUnwrap(ForeignControllerCheck.reportGroup(result: result))
        XCTAssertTrue(group.rows.contains { $0.key == "VESC-Hardware" && $0.value == "60_MK6" })
    }

    func testNearbyModuleIsReportedButDoesNotMoveVerdict() throws {
        var reading = IntegrityReading()
        reading.foreignController = ForeignControllerSnapshot(nearbyModules: [
            NearbyForeignModule(name: "VESC BLE UART", idShort: "AAAA0001", bestRssi: -60, lastSeen: Date(), match: .vescName)
        ])
        XCTAssertTrue(ForeignControllerCheck.evidenceFacts(reading: reading).isEmpty)
        let fact = try XCTUnwrap(ForeignControllerCheck.buildFacts(reading: reading).first)
        XCTAssertEqual(fact.id, ForeignControllerCheck.nearbyFactId)
        XCTAssertEqual(fact.status, .abweichend)
    }

    func testOldJsonWithoutForeignControllerStillDecodes() throws {
        let json = try JSONEncoder().encode(IntegrityReading(serialDisplay: "1CGBX"))
        let decoded = try JSONDecoder().decode(IntegrityReading.self, from: json)
        XCTAssertNil(decoded.foreignController)
        XCTAssertEqual(decoded.serialDisplay, "1CGBX")
    }
}
