import XCTest
@testable import ScooterCheck

@MainActor
final class InvestigationReviewPackageTests: XCTestCase {

    func testPackageMarksChatGPTAndCursorUnverified() throws {
        let rec = sampleRecord()
        let package = InvestigationReviewPackage.build(record: rec)
        XCTAssertEqual(package.schemaVersion, 1)
        XCTAssertFalse(package.chatgptE2EVerified)
        XCTAssertFalse(package.cursorLiveVerified)
        XCTAssertTrue(package.aiBridgeTaskDraft.approvalRequired)
        XCTAssertEqual(package.aiBridgeTaskDraft.status, "CREATED")
        XCTAssertEqual(package.aiBridgeTaskDraft.source, "manual")
        let data = try InvestigationReviewPackage.jsonData(package)
        XCTAssertFalse(data.isEmpty)
        let text = InvestigationReviewPackage.plainHandoffText(package)
        XCTAssertTrue(text.contains("REVIEW-PAKET"))
        XCTAssertFalse(text.contains("**"))
    }

    func testStoreWritesReviewPackageSideArtifact() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("IRP-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = InvestigationStore(testRoot: root)
        let rec = sampleRecord()
        store.upsert(rec)
        let package = InvestigationReviewPackage.build(record: rec)
        let url = try XCTUnwrap(store.writeReviewPackage(package, for: rec.id))
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
    }

    func testHistoricalReanalysisPreservesOriginalFlag() throws {
        let diff = HistoricalReanalysis.zt3GearCatalogExampleDiff()
        XCTAssertTrue(diff.originalArtifactPreserved)
        XCTAssertEqual(diff.investigationId, "SC-20261116-8CAC802E")
        XCTAssertFalse(diff.explanation.isEmpty)
        let text = HistoricalReanalysis.plainText(diff)
        XCTAssertTrue(text.contains("Originalartefakt erhalten: true"))
        let data = try HistoricalReanalysis.jsonData(diff)
        XCTAssertFalse(data.isEmpty)
    }

    func testStoreWritesReanalysisWithoutDroppingRecord() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("HRA-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = InvestigationStore(testRoot: root)
        var rec = sampleRecord()
        rec.qualityReport = InvestigationQualityEngine.evaluate(record: rec)
        store.upsert(rec)
        let diff = HistoricalReanalysis.zt3GearCatalogExampleDiff()
        let url = try XCTUnwrap(store.writeReanalysisDiff(diff, for: rec.id))
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        let saved = try XCTUnwrap(store.record(id: rec.id))
        XCTAssertTrue(saved.notes.contains { $0.contains("Reanalyse") })
    }

    private func sampleRecord() -> InvestigationRecord {
        InvestigationRecord(
            id: "rev-sample",
            createdAt: Date(),
            updatedAt: Date(),
            title: "Review Sample",
            readout: InvestigationReadoutSummary(
                id: "ro1",
                savedAt: Date(),
                protocolNumber: "SC-REV-001",
                profileId: ScooterProfile.zt3ProD.rawValue,
                modelLabel: "ZT3 Pro",
                manufacturer: "Ninebot",
                serial: nil,
                fwVcu: "1.2.3",
                fwMcu: nil,
                fwBle: nil,
                fwEsc: nil,
                hardwareVersion: nil,
                controllerHint: nil,
                bleAdvertisementName: nil,
                speedLimitKmh: 22,
                blePeripheralId: nil,
                historyEntryId: nil
            ),
            firmwareRefs: [],
            notes: []
        )
    }
}
