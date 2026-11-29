import Foundation

/// Prüfbericht 4.0 — verständlicher Hauptbericht + Verweis auf technischen Anhang.
/// Keine zweite Bewertungslogik: Projektion aus ProtocolReportDocument (Schema 2) / IntegrityResult.
enum ForensicReportV4 {
    static let schemaVersion = 4
    static let parserVersion = "forensic-report-4.0"

    struct MainReport: Codable, Equatable, Sendable {
        let schemaVersion: Int
        let investigation: Investigation
        let result: ResultSection
        let findings: [Finding]
        let notDeterminable: [String]
        let technicalConclusion: TechnicalConclusion
        let provenance: Provenance
        /// Interne Redundanzprüfung (IDs, die mehrfach ausführlich vorkamen — sollten 0 sein).
        let redundancyWarnings: [String]
    }

    struct Investigation: Codable, Equatable, Sendable {
        let id: String
        let investigatedAt: Date
        let kindLabel: String
        let subjectLabel: String
    }

    struct ResultSection: Codable, Equatable, Sendable {
        let statusLabel: String
        let plainSummary: String
    }

    struct Finding: Codable, Equatable, Sendable {
        let findingId: String
        let title: String
        let observed: String
        let explanation: String
        let technicalMeaning: String
        let dataBasis: String
        let evidenceTier: String
        let limitations: [String]
    }

    struct TechnicalConclusion: Codable, Equatable, Sendable {
        let secured: [String]
        let anomalies: [String]
        let unresolved: [String]
        let recommendedFollowUp: [String]
    }

    struct Provenance: Codable, Equatable, Sendable {
        let annexReference: String
        let appVersion: String
        let reportVersion: String
        let catalogVersion: Int
        let sha256Evidence: String?
        let sha256Fingerprint: String?
    }

    // MARK: - Builder

    static func build(
        document: ProtocolReportDocument,
        result: IntegrityResult,
        kindLabel: String = "BLE-Auslesung / Untersuchung"
    ) -> MainReport {
        let findings = document.findings.map { block -> Finding in
            Finding(
                findingId: block.findingId,
                title: block.title,
                observed: sanitizeSentence(block.technicalFinding),
                explanation: laypersonExplanation(for: block),
                technicalMeaning: sanitizeSentence(block.strengthLabel + ". " + block.knowledgeSourceLabel),
                dataBasis: block.dataBasis,
                evidenceTier: block.evidenceTier.rawValue,
                limitations: block.limitations
            )
        }

        let notDeterminable = document.dataQuality
            .filter { $0.status != .available }
            .prefix(8)
            .map { "\($0.topic): \($0.status.rawValue) — \($0.detail)" }

        let secured: [String] = {
            var s: [String] = []
            s.append("Gesamtbewertung laut EvidenceEngine: \(result.verdict.label).")
            if let model = document.identification.model {
                s.append("Fahrzeug-/Modellhinweis: \(model).")
            }
            if document.findings.isEmpty {
                s.append("Keine urteilsrelevanten Befunde mit Befund-ID dokumentiert.")
            }
            return s
        }()

        let anomalies = findings
            .filter { $0.evidenceTier != ReportEvidenceTier.notAssessable.rawValue }
            .prefix(5)
            .map { "\($0.findingId): \($0.title)" }

        let unresolved = document.overview.limitationHints.prefix(5).map { $0 }
            + notDeterminable.prefix(3)

        let followUp: [String] = {
            var f: [String] = []
            if findings.contains(where: { $0.evidenceTier == ReportEvidenceTier.indicative.rawValue }) {
                f.append("Indizielle Befunde durch Referenzfirmware oder erneute Auslese absichern.")
            }
            if document.dataQuality.contains(where: { $0.status == .notRead || $0.status == .contradictory }) {
                f.append("Fehlende oder widersprüchliche Register erneut auslesen.")
            }
            if f.isEmpty {
                f.append("Bei Bedarf technischen Anhang und Rohdatenpaket prüfen.")
            }
            return f
        }()

        let redundancy = redundancyWarnings(document: document, findings: findings)

        return MainReport(
            schemaVersion: schemaVersion,
            investigation: Investigation(
                id: document.overview.investigationId,
                investigatedAt: document.overview.investigatedAt,
                kindLabel: kindLabel,
                subjectLabel: document.identification.model
                    ?? document.identification.modelVariant
                    ?? "Nicht eindeutig identifiziert"
            ),
            result: ResultSection(
                statusLabel: document.overview.statusLabel,
                plainSummary: laypersonSummary(document: document, result: result)
            ),
            findings: findings,
            notDeterminable: Array(notDeterminable),
            technicalConclusion: TechnicalConclusion(
                secured: secured,
                anomalies: anomalies,
                unresolved: Array(unresolved),
                recommendedFollowUp: followUp
            ),
            provenance: Provenance(
                annexReference: "Technischer Anhang / ProtocolReportDocument Schema \(ProtocolReportDocument.schemaVersion)",
                appVersion: document.integrity.appVersion,
                reportVersion: parserVersion,
                catalogVersion: document.integrity.catalogVersion,
                sha256Evidence: document.integrity.sha256Evidence,
                sha256Fingerprint: document.integrity.sha256Fingerprint
            ),
            redundancyWarnings: redundancy
        )
    }

    static func build(
        session: CheckSession?,
        result: IntegrityResult,
        kindLabel: String = "BLE-Auslesung / Untersuchung"
    ) -> MainReport {
        let doc = ResultReportDocumentFactory.make(session: session, result: result)
        return build(document: doc, result: result, kindLabel: kindLabel)
    }

    // MARK: - Plain text (kopierbar, ohne Markdown)

    static func plainText(_ report: MainReport) -> String {
        var lines: [String] = []
        lines.append("SCOOTERCHECK – PRÜFBERICHT 4.0")
        lines.append("Schema \(report.schemaVersion) · \(report.provenance.reportVersion)")
        lines.append("")
        lines.append("1. UNTERSUCHUNG")
        lines.append("Untersuchungs-ID: \(report.investigation.id)")
        lines.append("Zeitpunkt: \(Self.formatDate(report.investigation.investigatedAt))")
        lines.append("Art: \(report.investigation.kindLabel)")
        lines.append("Gegenstand: \(report.investigation.subjectLabel)")
        lines.append("")
        lines.append("2. ERGEBNIS")
        lines.append(report.result.statusLabel)
        lines.append(report.result.plainSummary)
        lines.append("")
        lines.append("3. WESENTLICHE FESTSTELLUNGEN")
        if report.findings.isEmpty {
            lines.append("Keine urteilsrelevanten Feststellungen mit Befund-ID.")
        } else {
            for f in report.findings {
                lines.append("\(f.findingId) — \(f.title)")
                lines.append("Erfasst: \(f.observed)")
                lines.append("Erklärung: \(f.explanation)")
                lines.append("Technische Bedeutung: \(f.technicalMeaning)")
                lines.append("Datengrundlage: \(f.dataBasis)")
                lines.append("Evidenzgrad: \(f.evidenceTier)")
                if !f.limitations.isEmpty {
                    lines.append("Einschränkungen: \(f.limitations.joined(separator: "; "))")
                }
                lines.append("")
            }
        }
        lines.append("4. NICHT FESTSTELLBARE INFORMATIONEN")
        if report.notDeterminable.isEmpty {
            lines.append("Keine für das Ergebnis zentralen Einschränkungen dokumentiert.")
        } else {
            report.notDeterminable.forEach { lines.append("- \($0)") }
        }
        lines.append("")
        lines.append("5. TECHNISCHES FAZIT")
        lines.append("Gesichert:")
        report.technicalConclusion.secured.forEach { lines.append("- \($0)") }
        lines.append("Auffälligkeiten:")
        if report.technicalConclusion.anomalies.isEmpty {
            lines.append("- Keine zusätzlichen Auffälligkeiten über die Befundliste hinaus.")
        } else {
            report.technicalConclusion.anomalies.forEach { lines.append("- \($0)") }
        }
        lines.append("Ungeklärt:")
        report.technicalConclusion.unresolved.prefix(6).forEach { lines.append("- \($0)") }
        lines.append("Weiterführende Prüfung:")
        report.technicalConclusion.recommendedFollowUp.forEach { lines.append("- \($0)") }
        lines.append("")
        lines.append("6. NACHWEISFÜHRUNG")
        lines.append("Technischer Anhang: \(report.provenance.annexReference)")
        lines.append("App-Version: \(report.provenance.appVersion)")
        lines.append("Berichtsversion: \(report.provenance.reportVersion)")
        lines.append("Referenzkatalog: v\(report.provenance.catalogVersion)")
        if let sha = report.provenance.sha256Evidence {
            lines.append("Evidence-SHA-256: \(sha)")
        }
        if let fp = report.provenance.sha256Fingerprint {
            lines.append("Fingerprint-SHA-256: \(fp)")
        }
        if !report.redundancyWarnings.isEmpty {
            lines.append("")
            lines.append("Hinweis Redundanzprüfung: \(report.redundancyWarnings.joined(separator: "; "))")
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Helpers

    private static func laypersonSummary(document: ProtocolReportDocument, result: IntegrityResult) -> String {
        let base = sanitizeSentence(document.overview.summary)
        if result.verdict == .stock {
            return "Die Auswertung ergab keine belastbaren Hinweise auf eine Abweichung vom erwarteten Serienzustand. \(base)"
        }
        let count = document.findings.count
        if count == 0 {
            return "Die Gesamtbewertung lautet „\(result.verdict.label)“. Einzelne Befund-IDs liegen nicht vor. \(base)"
        }
        return "Die Gesamtbewertung lautet „\(result.verdict.label)“. Es wurden \(count) relevante Feststellung\(count == 1 ? "" : "en") dokumentiert (Befund-IDs). \(base)"
    }

    private static func laypersonExplanation(for block: ProtocolReportDocument.FindingBlock) -> String {
        switch block.evidenceTier {
        case .live:
            return "Der Wert wurde bei dieser Auslese direkt am Fahrzeug gemessen. \(sanitizeSentence(block.technicalFinding))"
        case .validatedReference:
            return "Der Befund stützt sich auf eine geprüfte Referenz oder bekannte Vergleichswerte. \(sanitizeSentence(block.technicalFinding))"
        case .indicative:
            return "Es handelt sich um einen Hinweis, dessen technische Bedeutung noch nicht abschließend bestätigt ist. Daraus folgt keine sichere Manipulationsfeststellung allein. \(sanitizeSentence(block.technicalFinding))"
        case .notAssessable:
            return "Mit den vorliegenden Daten lässt sich dieser Punkt nicht zuverlässig bewerten. \(sanitizeSentence(block.technicalFinding))"
        }
    }

    private static func redundancyWarnings(
        document: ProtocolReportDocument,
        findings: [Finding]
    ) -> [String] {
        var warnings: [String] = []
        let ids = findings.map(\.findingId)
        if Set(ids).count != ids.count {
            warnings.append("Doppelte Befund-IDs im Hauptbericht.")
        }
        // Firmwarelisten nicht im Hauptbericht wiederholen — nur IDs.
        let fwMentions = findings.filter {
            $0.observed.lowercased().contains("firmware") && $0.explanation.lowercased().contains("firmware")
        }
        if fwMentions.count > 3 {
            warnings.append("Mehrere Befunde wiederholen Firmware-Text ausführlich — Anhang bevorzugen.")
        }
        if document.overall.narrative == document.overview.summary {
            warnings.append("Übersicht und Gesamtnarrativ sind textgleich — im v4-Fließtext entzerrt.")
        }
        return warnings
    }

    private static func sanitizeSentence(_ text: String) -> String {
        text
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func formatDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.timeZone = TimeZone(identifier: "Europe/Berlin")
        f.dateFormat = "dd.MM.yyyy HH:mm"
        return f.string(from: date) + " (Europe/Berlin)"
    }
}
