import Foundation
import CryptoKit

// MARK: - Quality status (Phase C)

/// Qualitätsstatus einer gespeicherten Untersuchung.
/// „Automatische Prüfung abgeschlossen“ ≠ „vollständig validiert“.
enum InvestigationQualityStatus: String, Codable, Sendable, Equatable {
    case pending = "pending"
    case autoComplete = "auto_complete"
    case noKnownConflicts = "no_known_conflicts"
    case reviewRecommended = "review_recommended"
    case errorConfirmed = "error_confirmed"
    case correctedAvailable = "corrected_available"

    var label: String {
        switch self {
        case .pending: return "Prüfung ausstehend"
        case .autoComplete: return "Automatische Prüfung abgeschlossen"
        case .noKnownConflicts: return "Keine bekannten Widersprüche erkannt"
        case .reviewRecommended: return "Technische Überprüfung empfohlen"
        case .errorConfirmed: return "Fehler bestätigt"
        case .correctedAvailable: return "Korrigierte Auswertung verfügbar"
        }
    }
}

enum InvestigationQualityLayer: String, Codable, Sendable, Equatable {
    case rawIntegrity = "raw_integrity"
    case parserValidation = "parser_validation"
    case plausibility = "plausibility"
    case referenceCompare = "reference_compare"
    case reportConsistency = "report_consistency"

    var title: String {
        switch self {
        case .rawIntegrity: return "Rohdatenintegrität"
        case .parserValidation: return "Parservalidierung"
        case .plausibility: return "Plausibilität"
        case .referenceCompare: return "Referenzvergleich"
        case .reportConsistency: return "Berichtskonsistenz"
        }
    }
}

enum InvestigationQualitySeverity: String, Codable, Sendable, Equatable {
    case info
    case warning
    case error
}

struct InvestigationQualityFinding: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var layer: InvestigationQualityLayer
    var severity: InvestigationQualitySeverity
    var title: String
    var detail: String
    var relatedRegister: String?
}

struct InvestigationQualityReport: Codable, Equatable, Sendable {
    var schemaVersion: Int
    var evaluatedAt: Date
    var status: InvestigationQualityStatus
    var appVersion: String
    var parserVersion: String
    var catalogProvenance: String
    var reportSchemaVersion: Int
    var findings: [InvestigationQualityFinding]
    /// SHA-256 über kanonische Metadaten (keine zusätzlichen PII).
    var integrityDigest: String?

    static let currentSchemaVersion = 1
    static let parserVersionLabel = "DiagnosticMap+RegisterScale/2026-11-29-B"

    var summaryLine: String {
        let errors = findings.filter { $0.severity == .error }.count
        let warns = findings.filter { $0.severity == .warning }.count
        return "\(status.label) · \(errors) Fehler · \(warns) Hinweise"
    }
}

// MARK: - Engine

/// Zentrale Qualitätskontrolle — ergänzt EvidenceEngine, ersetzt sie nicht.
enum InvestigationQualityEngine {

    static func evaluate(
        record: InvestigationRecord,
        reading: IntegrityReading? = nil,
        result: IntegrityResult? = nil
    ) -> InvestigationQualityReport {
        var findings: [InvestigationQualityFinding] = []

        findings += rawIntegrityFindings(record: record)

        if let reading {
            findings += parserFindings(reading: reading)
            findings += plausibilityFindings(reading: reading)
        }

        if let reading, let result {
            findings += referenceFindings(reading: reading, result: result)
        } else if let reading, let profileId = record.readout?.profileId,
                  let profile = ScooterProfile(rawValue: profileId) {
            findings += firmwareCatalogFindings(StockFirmwareCatalog.analyze(reading: reading, profile: profile))
        }

        if let result {
            findings += reportConsistencyFindings(result: result)
        }

        let status = deriveStatus(findings: findings, hasArtifacts: record.isValid)
        let digest = digest(for: record, status: status, findingCount: findings.count)

        return InvestigationQualityReport(
            schemaVersion: InvestigationQualityReport.currentSchemaVersion,
            evaluatedAt: Date(),
            status: status,
            appVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0",
            parserVersion: InvestigationQualityReport.parserVersionLabel,
            catalogProvenance: StockFirmwareCatalog.provenanceLabel,
            reportSchemaVersion: 2,
            findings: findings,
            integrityDigest: digest
        )
    }

    // MARK: Layers

    private static func rawIntegrityFindings(record: InvestigationRecord) -> [InvestigationQualityFinding] {
        var out: [InvestigationQualityFinding] = []
        if !record.isValid {
            out.append(.init(
                id: "Q-RAW-01",
                layer: .rawIntegrity,
                severity: .warning,
                title: "Unvollständige Untersuchung",
                detail: "Weder Auslesung noch Firmwareartefakt gespeichert.",
                relatedRegister: nil
            ))
        }
        for ref in record.firmwareRefs where ref.subjectSHA256 == nil {
            out.append(.init(
                id: "Q-RAW-02-\(ref.id.prefix(8))",
                layer: .rawIntegrity,
                severity: .warning,
                title: "Firmware ohne SHA-256",
                detail: "Datei \(ref.originalFileName) ohne gespeicherte Prüfsumme.",
                relatedRegister: nil
            ))
        }
        for ref in record.firmwareRefs where ref.archiveStatus == "ok" && ref.archivedBinaryFileName == nil {
            out.append(.init(
                id: "Q-RAW-03-\(ref.id.prefix(8))",
                layer: .rawIntegrity,
                severity: .error,
                title: "Archivstatus widersprüchlich",
                detail: "archiveStatus=ok ohne archivedBinaryFileName.",
                relatedRegister: nil
            ))
        }
        return out
    }

    private static func parserFindings(reading: IntegrityReading) -> [InvestigationQualityFinding] {
        var out: [InvestigationQualityFinding] = []
        if let peak = reading.peakSpeedKmh, !RegisterScale.isPlausibleScooterSpeedKmh(peak) {
            out.append(.init(
                id: "Q-PAR-01",
                layer: .parserValidation,
                severity: .error,
                title: "Unplausible Peak-Geschwindigkeit",
                detail: String(format: "%.1f km/h überschreitet die Plausibilitätsgrenze.", peak),
                relatedRegister: "dis_speed"
            ))
        }
        if reading.gearMode != nil, reading.gearMax == nil {
            out.append(.init(
                id: "Q-PAR-02",
                layer: .parserValidation,
                severity: .info,
                title: "Fahrmodus ohne Freigabe-Register",
                detail: "vcu_g3_gear beschreibt den aktuellen Modus; gearMax fehlt — kein Freigabe-Befund allein daraus.",
                relatedRegister: "vcu_g3_gear"
            ))
        }
        if let mode = reading.gearMode, let max = reading.gearMax, mode > max {
            out.append(.init(
                id: "Q-PAR-03",
                layer: .parserValidation,
                severity: .warning,
                title: "Modus größer als Freigabe",
                detail: "gearMode=\(mode) > gearMax=\(max) — mögliche Fehlzuordnung.",
                relatedRegister: "vcu_g3_gear"
            ))
        }
        return out
    }

    private static func plausibilityFindings(reading: IntegrityReading) -> [InvestigationQualityFinding] {
        var out: [InvestigationQualityFinding] = []
        if let cur = reading.speedCurrentKmh, !RegisterScale.isPlausibleScooterSpeedKmh(cur) {
            out.append(.init(
                id: "Q-PLA-01",
                layer: .plausibility,
                severity: .error,
                title: "Unplausible aktuelle Geschwindigkeit",
                detail: String(format: "%.1f km/h ist für einen E-Scooter nicht glaubwürdig.", cur),
                relatedRegister: "dis_speed"
            ))
        }
        if let remain = reading.remainKm, let odo = reading.odometerKm, remain > odo, odo > 10 {
            out.append(.init(
                id: "Q-PLA-02",
                layer: .plausibility,
                severity: .warning,
                title: "Restreichweite größer als Gesamtkilometer",
                detail: String(format: "remain=%.1f km, odo=%.1f km — Registerzuordnung prüfen.", remain, odo),
                relatedRegister: "vcu_g3_remain"
            ))
        }
        return out
    }

    private static func referenceFindings(reading: IntegrityReading, result: IntegrityResult) -> [InvestigationQualityFinding] {
        firmwareCatalogFindings(StockFirmwareCatalog.analyze(reading: reading, profile: result.profile))
    }

    private static func firmwareCatalogFindings(_ analysis: StockFirmwareCatalog.Analysis) -> [InvestigationQualityFinding] {
        var out: [InvestigationQualityFinding] = []
        if analysis.notInCatalogCount > 0 {
            out.append(.init(
                id: "Q-REF-01",
                layer: .referenceCompare,
                severity: .warning,
                title: "Firmware nicht im Serienkatalog",
                detail: "\(analysis.notInCatalogCount) Version(en) nicht gelistet — Katalog unvollständig ≠ Manipulation. Herkunft: \(StockFirmwareCatalog.provenanceLabel).",
                relatedRegister: nil
            ))
        }
        if analysis.customCount > 0 {
            out.append(.init(
                id: "Q-REF-02",
                layer: .referenceCompare,
                severity: .error,
                title: "Custom-/Mod-Firmwarekennung",
                detail: "\(analysis.customCount) Komponente(n) mit Custom-/SHU-/WebApp-Muster.",
                relatedRegister: nil
            ))
        }
        return out
    }

    private static func reportConsistencyFindings(result: IntegrityResult) -> [InvestigationQualityFinding] {
        var out: [InvestigationQualityFinding] = []
        let session = CheckSession(
            id: result.sessionId,
            profile: result.profile,
            reading: result.reading,
            result: result
        )
        let doc = ProtocolReportBuilder.build(session: session, result: result)
        if doc.schemaVersion != 2 {
            out.append(.init(
                id: "Q-REP-01",
                layer: .reportConsistency,
                severity: .warning,
                title: "Unerwartete Berichtsschema-Version",
                detail: "schemaVersion=\(doc.schemaVersion), erwartet 2.",
                relatedRegister: nil
            ))
        }
        if result.verdict.label != doc.overview.statusLabel {
            out.append(.init(
                id: "Q-REP-03",
                layer: .reportConsistency,
                severity: .error,
                title: "Urteil UI ≠ Report-Übersicht",
                detail: "result=\(result.verdict.label) · report=\(doc.overview.statusLabel)",
                relatedRegister: nil
            ))
        }
        return out
    }

    private static func deriveStatus(
        findings: [InvestigationQualityFinding],
        hasArtifacts: Bool
    ) -> InvestigationQualityStatus {
        guard hasArtifacts else { return .pending }
        if findings.contains(where: { $0.severity == .error || $0.severity == .warning }) {
            return .reviewRecommended
        }
        if findings.isEmpty {
            return .noKnownConflicts
        }
        return .autoComplete
    }

    private static func digest(
        for record: InvestigationRecord,
        status: InvestigationQualityStatus,
        findingCount: Int
    ) -> String {
        let payload = [
            record.id,
            record.kind.rawValue,
            status.rawValue,
            "\(findingCount)",
            record.readout?.historyEntryId ?? "",
            record.firmwareRefs.map { $0.subjectSHA256 ?? "" }.joined(separator: ",")
        ].joined(separator: "|")
        guard let data = payload.data(using: .utf8) else { return "" }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
