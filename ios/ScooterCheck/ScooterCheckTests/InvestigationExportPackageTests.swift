import XCTest
@testable import ScooterCheck

@MainActor
final class InvestigationExportPackageTests: XCTestCase {

    private var tempRoot: URL!
    private var store: InvestigationStore!

    override func setUp() {
        super.setUp()
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("InvestigationExportTests-\(UUID().uuidString)", isDirectory: true)
        store = InvestigationStore(testRoot: tempRoot)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempRoot)
        store = nil
        tempRoot = nil
        super.tearDown()
    }

    // 1 + 5: PDF export while investigation open (file ready before share, cover flag true)
    func testPDFExportWhileInvestigationOpen() throws {
        let rec = makeCombinedRecord()
        let artifact = try InvestigationExportPackage.build(
            kind: .pdfReport,
            record: rec,
            store: store,
            investigationStillOpen: true
        )
        XCTAssertTrue(artifact.presentedWhileInvestigationOpen)
        XCTAssertTrue(FileManager.default.fileExists(atPath: artifact.fileURL.path))
        XCTAssertEqual(String(data: try Data(contentsOf: artifact.fileURL).prefix(5), encoding: .ascii), "%PDF-")
        XCTAssertEqual(artifact.utType, "com.adobe.pdf")
    }

    // 2: Raw data export
    func testRawDataExportIncludesFirmwareBinaryAndManifest() throws {
        let rec = makeCombinedRecord()
        let artifact = try InvestigationExportPackage.build(
            kind: .rawData,
            record: rec,
            store: store,
            ble: .init(rawPdfData: nil, jsonData: nil, protocolNumber: nil),
            investigationStillOpen: true
        )
        XCTAssertTrue(artifact.presentedWhileInvestigationOpen)
        let zip = try Data(contentsOf: artifact.fileURL)
        let entries = try MinimalZipReader.entries(from: zip)
        let names = Set(entries.map(\.name))
        XCTAssertTrue(names.contains { $0.hasPrefix("raw/firmware/") })
        XCTAssertTrue(names.contains("MANIFEST.json"))
        XCTAssertEqual(artifact.manifest.completeness, .partial)
        XCTAssertTrue(artifact.manifest.missing.contains("ble_raw_pdf"))
    }

    // 3: JSON export
    func testJSONExport() throws {
        let rec = makeCombinedRecord()
        let artifact = try InvestigationExportPackage.build(
            kind: .jsonEvaluation,
            record: rec,
            store: store,
            investigationStillOpen: true
        )
        let obj = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(contentsOf: artifact.fileURL)) as? [String: Any]
        )
        XCTAssertEqual(obj["investigationId"] as? String, rec.id)
        XCTAssertNotNil(obj["firmwareFiles"])
    }

    // 4: Full ZIP package
    func testFullPackageZipSeparatesRawAndInterpreted() throws {
        let bleRaw = Data("%PDF-1.4 raw".utf8)
        let bleJson = Data("{\"registers\":[]}".utf8)
        let rec = makeCombinedRecord()
        let artifact = try InvestigationExportPackage.build(
            kind: .fullPackage,
            record: rec,
            store: store,
            ble: .init(rawPdfData: bleRaw, jsonData: bleJson, protocolNumber: "P-TEST"),
            investigationStillOpen: true
        )
        let zip = try Data(contentsOf: artifact.fileURL)
        let entries = try MinimalZipReader.entries(from: zip)
        let names = Set(entries.map(\.name))
        XCTAssertTrue(names.contains("raw/ble_rohdaten.pdf"))
        XCTAssertTrue(names.contains("raw/ble_daten.json"))
        XCTAssertTrue(names.contains("interpreted/untersuchungsbericht.pdf"))
        XCTAssertTrue(names.contains("interpreted/auswertung.json"))
        XCTAssertTrue(names.contains("MANIFEST.json"))
        XCTAssertTrue(names.contains("metadata/device_protocol.json"))
        XCTAssertEqual(artifact.manifest.completeness, .full)
        XCTAssertTrue(artifact.manifest.uploadReady)
        XCTAssertFalse(artifact.manifest.autoUpload)

        // SHA-256 in manifest matches file bytes
        let pdfEntry = try XCTUnwrap(entries.first { $0.name == "interpreted/untersuchungsbericht.pdf" })
        let expected = PackIntegrity.sha256Hex(of: pdfEntry.data)
        let listed = try XCTUnwrap(
            artifact.manifest.files.first { $0.relativePath == "interpreted/untersuchungsbericht.pdf" }
        )
        XCTAssertEqual(listed.sha256, expected)
    }

    // 6: Cancel / closed investigation must not claim open presentation
    func testExportMarksClosedInvestigation() throws {
        let rec = makeCombinedRecord()
        let artifact = try InvestigationExportPackage.build(
            kind: .pdfReport,
            record: rec,
            store: store,
            investigationStillOpen: false
        )
        XCTAssertFalse(artifact.presentedWhileInvestigationOpen)
    }

    // 7: Re-export produces a new file
    func testReExportCreatesDistinctFiles() throws {
        let rec = makeCombinedRecord()
        let a = try InvestigationExportPackage.build(kind: .pdfReport, record: rec, store: store)
        let b = try InvestigationExportPackage.build(kind: .pdfReport, record: rec, store: store)
        XCTAssertNotEqual(a.fileURL.path, b.fileURL.path)
        XCTAssertTrue(FileManager.default.fileExists(atPath: a.fileURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: b.fileURL.path))
    }

    // 8: Missing raw data
    func testRawExportFailsWhenNothingAvailable() throws {
        let rec = store.create(title: "Empty", progress: .selectScooter)
        XCTAssertThrowsError(
            try InvestigationExportPackage.build(kind: .rawData, record: rec, store: store)
        ) { err in
            XCTAssertEqual(err as? InvestigationExportPackage.BuildError, .rawUnavailable)
        }
    }

    // 9: PDF failure path (record with no renderable content still may produce PDF —
    // force via empty firmware + no readout still renders letterhead; instead test zip fail)
    func testPartialPackageNeverClaimsFull() throws {
        let rec = makeCombinedRecord()
        let artifact = try InvestigationExportPackage.build(
            kind: .fullPackage,
            record: rec,
            store: store,
            ble: .init(), // no BLE
            investigationStillOpen: true
        )
        XCTAssertEqual(artifact.manifest.completeness, .partial)
        XCTAssertFalse(artifact.manifest.missing.isEmpty)
        let manifestJSON = try artifact.manifest.jsonData()
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: manifestJSON) as? [String: Any])
        XCTAssertEqual(obj["completeness"] as? String, "PARTIAL")
    }

    // 10: Large payload
    func testLargeFirmwareBinaryInPackage() throws {
        let rec = store.create(title: "Large", progress: .showResults)
        _ = store.attachReadout(makeSummary(serial: "LG"), to: rec.id)
        let big = Data(repeating: 0xAB, count: 512 * 1024)
        let sha = FirmwareDigest.sha256Hex(big)
        let report = makeReport(id: "big", fileName: "big.bin", sha: sha)
        _ = try store.attachFirmwareReport(report, originalData: big, to: rec.id)
        let updated = try XCTUnwrap(store.record(id: rec.id))
        let artifact = try InvestigationExportPackage.build(
            kind: .fullPackage,
            record: updated,
            store: store,
            ble: .init(rawPdfData: Data("%PDF-big".utf8), jsonData: Data("{}".utf8), protocolNumber: "P"),
            investigationStillOpen: true
        )
        let zip = try Data(contentsOf: artifact.fileURL)
        XCTAssertGreaterThan(zip.count, 512 * 1024)
        let entries = try MinimalZipReader.entries(from: zip)
        let fw = try XCTUnwrap(entries.first { $0.name.contains("big.bin") })
        XCTAssertEqual(fw.data.count, big.count)
        XCTAssertEqual(fw.data, big) // originals unchanged / not mutated
    }

    // 11 + 12: Runner keeps investigation open; share callback; state unchanged
    func testRunnerPresentsWhileOpenAndLeavesRecordIntact() async throws {
        let rec = makeCombinedRecord()
        let before = try XCTUnwrap(store.record(id: rec.id))
        var presentedItems: [Any] = []
        let outcome = try await InvestigationExportRunner.exportAndShare(
            kind: .pdfReport,
            record: before,
            store: store,
            history: ProtocolHistoryStore.shared,
            investigationStillOpen: true,
            present: { items, done in
                presentedItems = items
                done(true)
            }
        )
        XCTAssertTrue(outcome.sharePresented)
        XCTAssertTrue(outcome.investigationRemainedOpen)
        XCTAssertFalse(presentedItems.isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: outcome.artifact.fileURL.path))
        let after = try XCTUnwrap(store.record(id: rec.id))
        XCTAssertEqual(before, after)
    }

    func testRunnerRejectsWhenInvestigationClosed() async {
        let rec = makeCombinedRecord()
        do {
            _ = try await InvestigationExportRunner.exportAndShare(
                kind: .pdfReport,
                record: rec,
                store: store,
                history: ProtocolHistoryStore.shared,
                investigationStillOpen: false,
                present: { _, done in done(true) }
            )
            XCTFail("Expected failure when investigation closed")
        } catch let err as InvestigationExportPackage.BuildError {
            guard case .writeFailed = err else {
                return XCTFail("Unexpected \(err)")
            }
        } catch {
            XCTFail("Unexpected \(error)")
        }
    }

    func testMinimalZipWriterRoundTrip() throws {
        let payload = Data("hello-export".utf8)
        let zip = try MinimalZipWriter.build([("a/b.txt", payload)])
        let entries = try MinimalZipReader.entries(from: zip)
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].name, "a/b.txt")
        XCTAssertEqual(entries[0].data, payload)
    }

    func testSharePresenterCallbackDoesNotCrashWithoutWindow() {
        // Use presentNow to avoid an extra main-queue hop that flakes under CI load.
        let exp = expectation(description: "presenter")
        FirmwareExportSharePresenter.presentNow(items: ["fixture"]) { _ in
            exp.fulfill()
        }
        wait(for: [exp], timeout: 5.0)
    }

    // MARK: - Helpers

    private func makeCombinedRecord() -> InvestigationRecord {
        let rec = store.create(title: "Export Fixture", progress: .showResults)
        _ = store.attachReadout(makeSummary(serial: "EX-1"), to: rec.id)
        let bytes = Data((0..<128).map { UInt8($0) })
        let sha = FirmwareDigest.sha256Hex(bytes)
        let report = makeReport(id: "ex-rep", fileName: "fixture.bin", sha: sha)
        _ = try? store.attachFirmwareReport(report, originalData: bytes, to: rec.id)
        return store.record(id: rec.id) ?? rec
    }

    private func makeSummary(serial: String) -> InvestigationReadoutSummary {
        InvestigationReadoutSummary(
            id: UUID().uuidString,
            savedAt: Date(),
            protocolNumber: "PN-\(serial)",
            profileId: "zt3ProD",
            modelLabel: "ZT3 Pro D",
            manufacturer: "Segway-Ninebot",
            serial: serial,
            fwVcu: "1.5.5",
            fwMcu: "1.5.2",
            fwBle: "2.1.13",
            fwEsc: nil,
            hardwareVersion: nil,
            controllerHint: nil,
            bleAdvertisementName: "NBZing",
            speedLimitKmh: 25,
            blePeripheralId: nil,
            historyEntryId: nil
        )
    }

    private func makeReport(id: String, fileName: String, sha: String) -> FirmwareForensicReport {
        let digest = FirmwareFileDigest(
            md5: "d41d8cd98f00b204e9800998ecf8427e",
            sha256: sha,
            byteCount: 64,
            shannonEntropy: 4.0
        )
        return FirmwareForensicReport(
            id: id,
            analyzedAt: Date(timeIntervalSince1970: 1_700_000_000),
            originalFileName: fileName,
            containerKind: .bareBinary,
            archiveByteCount: 64,
            archiveDigest: digest,
            meta: FirmwarePackageMeta(
                schemaVersion: 1,
                displayName: "Unit",
                models: ["zt3"],
                type: "VCU",
                compatible: [],
                declaredMd5: nil,
                declaredEncrypted: false,
                rawInfoJSON: nil
            ),
            entries: [],
            primaryFirmwarePath: fileName,
            crypto: FirmwareCryptoAssessment(
                status: .plaintext,
                detectedFormat: "bin",
                decryptionAvailable: false,
                decryptionNote: "",
                evidence: []
            ),
            binary: FirmwareBinaryAnalysis(
                performed: true,
                unavailableReason: nil,
                architecture: .armCortexMLikely,
                vectorTableLikely: true,
                resetHandlerHint: nil,
                stringsSample: [],
                codeDataNotes: []
            ),
            evidence: [],
            comparison: nil,
            verdict: .gray,
            verdictRationale: "unit",
            limits: [],
            vehicleContext: nil,
            vehicleLinkNotes: [],
            summary: "unit",
            deepAnalysis: nil,
            serverArtifacts: FirmwareServerArtifacts(jobId: "job-\(id)")
        )
    }
}
