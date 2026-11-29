import XCTest
@testable import ScooterCheck

@MainActor
final class InvestigationQualityEngineTests: XCTestCase {

    func testEmptyRecordIsPendingOrIncomplete() {
        let rec = InvestigationRecord(
            id: "q-empty",
            createdAt: Date(),
            updatedAt: Date(),
            title: "Leer",
            readout: nil,
            firmwareRefs: [],
            notes: []
        )
        let report = InvestigationQualityEngine.evaluate(record: rec)
        XCTAssertEqual(report.status, .pending)
    }

    func testImplausibleSpeedFlagged() {
        var reading = IntegrityReading()
        reading.peakSpeedKmh = 1413
        let rec = sampleRecord()
        let report = InvestigationQualityEngine.evaluate(record: rec, reading: reading)
        XCTAssertTrue(report.findings.contains { $0.id == "Q-PAR-01" })
        XCTAssertEqual(report.status, .reviewRecommended)
    }

    func testStorePersistsQualityOnUpsert() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("IQE-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = InvestigationStore(testRoot: root)
        let rec = sampleRecord()
        store.upsert(rec)
        let saved = try XCTUnwrap(store.record(id: rec.id))
        XCTAssertNotNil(saved.qualityReport)
        XCTAssertFalse(saved.qualityReport!.integrityDigest?.isEmpty ?? true)
    }

    func testFirmwareMissingShaWarned() {
        var rec = sampleRecord()
        rec.firmwareRefs = [
            InvestigationFirmwareRef(
                id: "fw1",
                addedAt: Date(),
                analyzedAt: nil,
                originalFileName: "test.zip",
                subjectSHA256: nil,
                byteCount: 10,
                containerKind: "zip",
                reportId: "r1",
                reportFileName: "r1.json",
                archivedBinaryFileName: nil,
                archiveStatus: nil,
                archiveError: nil,
                serverJobId: nil,
                analysisCompleteness: nil,
                packageDisplayName: nil,
                referenceTrust: nil
            )
        ]
        let report = InvestigationQualityEngine.evaluate(record: rec)
        XCTAssertTrue(report.findings.contains { $0.id.hasPrefix("Q-RAW-02") })
    }

    private func sampleRecord() -> InvestigationRecord {
        InvestigationRecord(
            id: "q-sample",
            createdAt: Date(),
            updatedAt: Date(),
            title: "Sample",
            readout: InvestigationReadoutSummary(
                id: "ro1",
                savedAt: Date(),
                protocolNumber: "SC-TEST",
                profileId: ScooterProfile.zt3ProD.rawValue,
                modelLabel: "ZT3 Pro",
                manufacturer: "Ninebot",
                serial: "N2DTTEST",
                fwVcu: "1.0.0",
                fwMcu: "1.0.0",
                fwBle: "1.0.0",
                fwEsc: nil,
                hardwareVersion: nil,
                controllerHint: nil,
                bleAdvertisementName: "NB",
                speedLimitKmh: 22,
                blePeripheralId: nil,
                historyEntryId: nil
            ),
            firmwareRefs: [],
            notes: []
        )
    }
}
