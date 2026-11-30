import Foundation

/// Export roles kept separate for later Continuous-Intelligence upload pipelines.
enum InvestigationExportRole: String, Codable, Sendable {
    case bleRawPdf = "ble_raw_pdf"
    case bleJson = "ble_json"
    case pdfReport = "pdf_report"
    case jsonEvaluation = "json_evaluation"
    case firmwareBinary = "firmware_binary_raw"
    case firmwareReportJson = "firmware_report_json"
    case metadata = "metadata"
    case manifest = "manifest"
    case missingMarker = "missing_marker"
}

enum InvestigationExportCompleteness: String, Codable, Sendable {
    case full = "FULL"
    case partial = "PARTIAL"
}

/// Kind of single-file / package export requested from an open investigation.
enum InvestigationExportKind: String, Sendable {
    case rawData
    case pdfReport
    case jsonEvaluation
    case fullPackage
}

struct InvestigationExportFileEntry: Equatable, Sendable {
    let relativePath: String
    let role: InvestigationExportRole
    let sha256: String
    let byteCount: Int
    let available: Bool
}

struct InvestigationExportManifest: Equatable, Sendable {
    let schemaVersion: Int
    let packageKind: String
    let investigationId: String
    let completeness: InvestigationExportCompleteness
    let missing: [String]
    let files: [InvestigationExportFileEntry]
    let appVersion: String
    let exportedAt: Date
    /// Prepared for a future authorized upload; never auto-transmits.
    let uploadReady: Bool
    let autoUpload: Bool

    func jsonData() throws -> Data {
        let payload: [String: Any] = [
            "schemaVersion": schemaVersion,
            "packageKind": packageKind,
            "investigationId": investigationId,
            "completeness": completeness.rawValue,
            "missing": missing,
            "files": files.map { f -> [String: Any] in
                [
                    "relativePath": f.relativePath,
                    "role": f.role.rawValue,
                    "sha256": f.sha256,
                    "byteCount": f.byteCount,
                    "available": f.available
                ]
            },
            "appVersion": appVersion,
            "exportedAt": ISO8601DateFormatter().string(from: exportedAt),
            "uploadReady": uploadReady,
            "autoUpload": autoUpload,
            "notes": [
                "Rohdaten und interpretierte Daten sind getrennt.",
                "Fehlende Artefakte werden nicht rekonstruiert.",
                "Keine automatische Serverübertragung."
            ]
        ]
        return try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
    }
}

struct InvestigationExportArtifact: Equatable, Sendable {
    let kind: InvestigationExportKind
    let fileURL: URL
    let suggestedName: String
    let utType: String
    let manifest: InvestigationExportManifest
    /// True when the investigation UI is expected to stay open (logic flag for tests).
    let presentedWhileInvestigationOpen: Bool
}

/// Builds investigation export files without mutating stored originals.
@MainActor
enum InvestigationExportPackage {
    enum BuildError: Error, LocalizedError, Equatable {
        case missingInvestigation
        case pdfFailed
        case jsonFailed
        case rawUnavailable
        case writeFailed(String)
        case zipFailed(String)

        var errorDescription: String? {
            switch self {
            case .missingInvestigation: return "Untersuchung nicht gefunden."
            case .pdfFailed: return "PDF-Erstellung fehlgeschlagen."
            case .jsonFailed: return "JSON-Export fehlgeschlagen."
            case .rawUnavailable: return "Keine Rohdaten verfügbar."
            case .writeFailed(let m): return "Datei konnte nicht geschrieben werden: \(m)"
            case .zipFailed(let m): return "ZIP-Erstellung fehlgeschlagen: \(m)"
            }
        }
    }

    /// Optional BLE pack URLs resolved by the caller (history / protocol pack).
    struct BLEArtifacts: Equatable, Sendable {
        var rawPdfData: Data?
        var jsonData: Data?
        var protocolNumber: String?
    }

    static func build(
        kind: InvestigationExportKind,
        record: InvestigationRecord,
        store: InvestigationStore,
        ble: BLEArtifacts = BLEArtifacts(),
        investigationStillOpen: Bool = true,
        fileManager: FileManager = .default
    ) throws -> InvestigationExportArtifact {
        let stamp = Int(Date().timeIntervalSince1970)
        let stem = "ScooterCheck-Untersuchung-\(record.id.prefix(8))-\(stamp)"
        let workDir = fileManager.temporaryDirectory
            .appendingPathComponent("inv-export-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: workDir, withIntermediateDirectories: true)

        var missing: [String] = []
        var files: [(path: String, data: Data, role: InvestigationExportRole, available: Bool)] = []

        // --- PDF report (interpreted) ---
        let pdfData: Data? = {
            let pairs: [(InvestigationFirmwareRef, FirmwareForensicReport)] = record.firmwareRefs.compactMap { ref in
                guard let report = store.loadFirmwareReport(ref: ref, investigationId: record.id) else { return nil }
                return (ref, report)
            }
            let dual: DualSourcePanicAssessment? = {
                guard let first = pairs.first?.1 else { return nil }
                return DualSourcePanicCorrelator.assess(
                    forensic: first,
                    reading: nil,
                    profile: nil,
                    storedCombo: SoftUnlockComboStore.load(forSerial: record.readout?.serial)
                )
            }()
            let data = InvestigationCombinedPDF.render(record: record, reports: pairs, dualSource: dual)
            guard data.count > 500, String(data: data.prefix(5), encoding: .ascii) == "%PDF-" else {
                return nil
            }
            return data
        }()

        // --- JSON evaluation (interpreted) ---
        let jsonEval: Data? = {
            do { return try store.exportJSON(for: record.id) }
            catch { return nil }
        }()

        // --- BLE raw (original technical) ---
        if let raw = ble.rawPdfData, !raw.isEmpty {
            files.append(("raw/ble_rohdaten.pdf", raw, .bleRawPdf, true))
        } else {
            missing.append("ble_raw_pdf")
            let marker = Data("NOT_AVAILABLE: ble_raw_pdf\n".utf8)
            files.append(("raw/ble_rohdaten.MISSING.txt", marker, .missingMarker, false))
        }
        if let bleJson = ble.jsonData, !bleJson.isEmpty {
            files.append(("raw/ble_daten.json", bleJson, .bleJson, true))
        } else if record.readout != nil {
            missing.append("ble_json")
            let marker = Data("NOT_AVAILABLE: ble_json\n".utf8)
            files.append(("raw/ble_daten.MISSING.txt", marker, .missingMarker, false))
        }

        // --- Archived firmware binaries (original bytes, not interpreted) ---
        var anyFirmwareBinary = false
        for ref in record.firmwareRefs {
            if let bin = store.loadArchivedFirmwareData(ref: ref, investigationId: record.id), !bin.isEmpty {
                anyFirmwareBinary = true
                let safe = sanitizeFileName(ref.originalFileName)
                files.append(("raw/firmware/\(safe)", bin, .firmwareBinary, true))
            } else {
                missing.append("firmware_binary:\(ref.id)")
            }
            if let report = store.loadFirmwareReport(ref: ref, investigationId: record.id),
               let reportJSON = try? FirmwareForensicPDF.jsonData(report) {
                files.append(
                    ("interpreted/firmware/\(ref.id).json", reportJSON, .firmwareReportJson, true)
                )
            }
        }
        if record.firmwareRefs.isEmpty {
            missing.append("firmware_files")
        } else if !anyFirmwareBinary {
            missing.append("firmware_binaries_all")
        }

        if let pdfData {
            files.append(("interpreted/untersuchungsbericht.pdf", pdfData, .pdfReport, true))
        } else {
            missing.append("pdf_report")
        }
        if let jsonEval {
            files.append(("interpreted/auswertung.json", jsonEval, .jsonEvaluation, true))
        } else {
            missing.append("json_evaluation")
        }

        let completeness: InvestigationExportCompleteness =
            missing.isEmpty ? .full : .partial

        var metaPayload: [String: Any] = [
            "investigationId": record.id,
            "title": record.title,
            "kind": record.kind.rawValue,
            "progress": record.reconciledProgress.rawValue,
            "readoutPresent": record.readout != nil,
            "firmwareCount": record.firmwareRefs.count,
            "appVersion": ProtocolPDF.appVersion,
            "parserNotes": [
                "investigationModel=1.1",
                "firmwareReport=FirmwareForensicReport"
            ]
        ]
        if let pn = ble.protocolNumber {
            metaPayload["protocolNumber"] = pn
        } else {
            metaPayload["protocolNumber"] = NSNull()
        }
        let metaData = try JSONSerialization.data(withJSONObject: metaPayload, options: [.prettyPrinted, .sortedKeys])
        files.append(("metadata/device_protocol.json", metaData, .metadata, true))

        let entries: [InvestigationExportFileEntry] = files.map { f in
            InvestigationExportFileEntry(
                relativePath: f.path,
                role: f.role,
                sha256: PackIntegrity.sha256Hex(of: f.data),
                byteCount: f.data.count,
                available: f.available
            )
        }

        let manifest = InvestigationExportManifest(
            schemaVersion: 1,
            packageKind: "investigation-export",
            investigationId: record.id,
            completeness: completeness,
            missing: missing.sorted(),
            files: entries,
            appVersion: ProtocolPDF.appVersion,
            exportedAt: Date(),
            uploadReady: true,
            autoUpload: false
        )
        let manifestData = try manifest.jsonData()
        files.append(("MANIFEST.json", manifestData, .manifest, true))

        switch kind {
        case .pdfReport:
            guard let pdfData else { throw BuildError.pdfFailed }
            let url = workDir.appendingPathComponent("\(stem).pdf")
            do { try pdfData.write(to: url, options: .atomic) }
            catch { throw BuildError.writeFailed(error.localizedDescription) }
            return InvestigationExportArtifact(
                kind: kind,
                fileURL: url,
                suggestedName: "\(stem).pdf",
                utType: "com.adobe.pdf",
                manifest: manifest,
                presentedWhileInvestigationOpen: investigationStillOpen
            )

        case .jsonEvaluation:
            guard let jsonEval else { throw BuildError.jsonFailed }
            let url = workDir.appendingPathComponent("\(stem).json")
            do { try jsonEval.write(to: url, options: .atomic) }
            catch { throw BuildError.writeFailed(error.localizedDescription) }
            return InvestigationExportArtifact(
                kind: kind,
                fileURL: url,
                suggestedName: "\(stem).json",
                utType: "public.json",
                manifest: manifest,
                presentedWhileInvestigationOpen: investigationStillOpen
            )

        case .rawData:
            let rawFiles = files.filter {
                $0.role == .bleRawPdf || $0.role == .bleJson || $0.role == .firmwareBinary
                    || $0.role == .missingMarker || $0.role == .manifest || $0.role == .metadata
            }
            let hasRealRaw = rawFiles.contains {
                ($0.role == .bleRawPdf || $0.role == .bleJson || $0.role == .firmwareBinary) && $0.available
            }
            guard hasRealRaw else { throw BuildError.rawUnavailable }
            let zipData: Data
            do {
                zipData = try MinimalZipWriter.build(rawFiles.map { ($0.path, $0.data) })
            } catch {
                throw BuildError.zipFailed(error.localizedDescription)
            }
            let url = workDir.appendingPathComponent("\(stem)-Rohdaten.zip")
            do { try zipData.write(to: url, options: .atomic) }
            catch { throw BuildError.writeFailed(error.localizedDescription) }
            return InvestigationExportArtifact(
                kind: kind,
                fileURL: url,
                suggestedName: "\(stem)-Rohdaten.zip",
                utType: "public.zip-archive",
                manifest: manifest,
                presentedWhileInvestigationOpen: investigationStillOpen
            )

        case .fullPackage:
            guard pdfData != nil || jsonEval != nil || files.contains(where: {
                ($0.role == .bleRawPdf || $0.role == .firmwareBinary) && $0.available
            }) else {
                throw BuildError.writeFailed("Keine exportierbaren Artefakte.")
            }
            // Completeness must not claim FULL when anything is missing.
            if completeness == .full {
                assert(missing.isEmpty)
            }
            let zipData: Data
            do {
                zipData = try MinimalZipWriter.build(files.map { ($0.path, $0.data) })
            } catch {
                throw BuildError.zipFailed(error.localizedDescription)
            }
            let url = workDir.appendingPathComponent("\(stem)-Vollstaendig.zip")
            do { try zipData.write(to: url, options: .atomic) }
            catch { throw BuildError.writeFailed(error.localizedDescription) }
            return InvestigationExportArtifact(
                kind: kind,
                fileURL: url,
                suggestedName: "\(stem)-Vollstaendig.zip",
                utType: "public.zip-archive",
                manifest: manifest,
                presentedWhileInvestigationOpen: investigationStillOpen
            )
        }
    }

    /// Resolves BLE pack bytes from protocol history when linked.
    static func resolveBLEArtifacts(
        for record: InvestigationRecord,
        history: ProtocolHistoryStore
    ) -> BLEArtifacts {
        var out = BLEArtifacts(protocolNumber: record.readout?.protocolNumber)
        guard let readout = record.readout else { return out }

        let entry: ProtocolHistoryStore.Entry? = {
            if let hid = readout.historyEntryId,
               let uuid = UUID(uuidString: hid) {
                return history.entries.first(where: { $0.id == uuid })
            }
            if let pn = readout.protocolNumber {
                return history.entries.first(where: { $0.protocolNumber == pn })
            }
            return nil
        }()

        guard let entry else { return out }
        out.protocolNumber = entry.protocolNumber
        if let pack = try? history.ensurePack(for: entry) {
            out.rawPdfData = try? Data(contentsOf: pack.rawPdfURL)
            out.jsonData = try? Data(contentsOf: pack.jsonURL)
        }
        return out
    }

    private static func sanitizeFileName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let safe = trimmed
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "\\", with: "_")
            .replacingOccurrences(of: "..", with: "_")
        return safe.isEmpty ? "firmware.bin" : safe
    }
}

/// Orchestrates build → share while tracking that the investigation cover stays open.
@MainActor
enum InvestigationExportRunner {
    struct Outcome: Equatable {
        let artifact: InvestigationExportArtifact
        let sharePresented: Bool
        let investigationRemainedOpen: Bool
    }

    static func exportAndShare(
        kind: InvestigationExportKind,
        record: InvestigationRecord,
        store: InvestigationStore,
        history: ProtocolHistoryStore,
        investigationStillOpen: Bool,
        present: (([Any], @escaping (Bool) -> Void) -> Void)? = nil
    ) async throws -> Outcome {
        // Resolve on MainActor — default args cannot call @MainActor APIs.
        let presentShare = present ?? { items, done in
            FirmwareExportSharePresenter.present(items: items, completion: done)
        }
        let ble = InvestigationExportPackage.resolveBLEArtifacts(for: record, history: history)
        let artifact = try InvestigationExportPackage.build(
            kind: kind,
            record: record,
            store: store,
            ble: ble,
            investigationStillOpen: investigationStillOpen
        )
        // File must exist before share, while investigation is still open.
        guard investigationStillOpen else {
            throw InvestigationExportPackage.BuildError.writeFailed(
                "Export abgebrochen: Untersuchung wurde geschlossen."
            )
        }
        guard FileManager.default.fileExists(atPath: artifact.fileURL.path) else {
            throw InvestigationExportPackage.BuildError.writeFailed("Exportdatei fehlt.")
        }

        let presented = await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
            let item = NamedShareFile(
                url: artifact.fileURL,
                title: artifact.suggestedName,
                utType: artifact.utType
            )
            presentShare([item]) { ok in
                cont.resume(returning: ok)
            }
        }

        return Outcome(
            artifact: artifact,
            sharePresented: presented,
            investigationRemainedOpen: investigationStillOpen && artifact.presentedWhileInvestigationOpen
        )
    }
}
