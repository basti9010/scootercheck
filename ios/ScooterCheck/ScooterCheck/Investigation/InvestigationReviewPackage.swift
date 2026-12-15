import Foundation

/// Phase E — bereinigtes Review-Paket für manuelle Cursor-/ChatGPT-Übergabe.
/// Keine automatische Agentenausführung; keine personenbezogenen Rohdaten.
enum InvestigationReviewPackage {
    static let schemaVersion = 1
    static let packageKind = "scootercheck.investigation.review_package"

    struct Package: Codable, Equatable, Sendable {
        let schemaVersion: Int
        let kind: String
        let createdAt: Date
        let investigationId: String
        let investigationKind: String
        let qualityStatus: String?
        let qualityFindingIds: [String]
        let priorityHint: String
        let sanitizedSummary: String
        let reportPlainText: String?
        let regressionHints: [String]
        /// Entwurf für AI-Bridge-Task (manuell einspielen) — ohne Secrets, ohne SN.
        let aiBridgeTaskDraft: AIBridgeTaskDraft
        let handoffNotes: [String]
        let chatgptE2EVerified: Bool
        let cursorLiveVerified: Bool
    }

    struct AIBridgeTaskDraft: Codable, Equatable, Sendable {
        let title: String
        let description: String
        let source: String
        let repository: String
        let baseBranch: String
        let priority: String
        let requirements: [String]
        let acceptanceCriteria: [String]
        let affectedComponents: [String]
        let securityClassification: String
        let approvalRequired: Bool
        let status: String
    }

    /// Baut ein datensparsames Review-Paket. Seriennummern und BLE-IDs werden entfernt.
    static func build(
        record: InvestigationRecord,
        reportPlainText: String? = nil,
        baseBranch: String = "cursor/hetzner-deploy-cd-c12-b100"
    ) -> Package {
        let quality = record.qualityReport
        let findingIds = quality?.findings.map(\.id) ?? []
        let priority = priorityHint(from: quality)
        let summary = sanitizedSummary(record: record, quality: quality)
        let regressions = regressionHints(from: quality)
        let draft = AIBridgeTaskDraft(
            title: truncate("QC: \(record.title) [\(record.id.prefix(8))]", max: 200),
            description: """
            Automatisch vorbereitetes Review-Paket (Phase E). \
            Untersuchung \(record.id), Typ \(record.kind.rawValue). \
            Qualitätsstatus: \(quality?.status.rawValue ?? "pending"). \
            Findings: \(findingIds.joined(separator: ", ")). \
            Keine personenbezogenen Rohdaten in diesem Paket. \
            Originalartefakte bleiben lokal im Untersuchungsarchiv.
            """,
            source: "manual",
            repository: "basti9010/scootercheck",
            baseBranch: baseBranch,
            priority: priority,
            requirements: [
                "Quality-Finding-IDs nachvollziehen und Parser-/Berichtspfad prüfen",
                "Keine automatische Änderung forensischer Bewertungsregeln",
                "Regressionstest für bestätigte Fehler anlegen"
            ],
            acceptanceCriteria: [
                "Ursache dokumentiert oder als ungeklärt markiert",
                "Originalbericht unverändert",
                "CI-Regression grün oder Blocker dokumentiert"
            ],
            affectedComponents: affectedComponents(from: quality),
            securityClassification: "internal",
            approvalRequired: true,
            status: "CREATED"
        )

        return Package(
            schemaVersion: schemaVersion,
            kind: packageKind,
            createdAt: Date(),
            investigationId: record.id,
            investigationKind: record.kind.rawValue,
            qualityStatus: quality?.status.rawValue,
            qualityFindingIds: findingIds,
            priorityHint: priority,
            sanitizedSummary: summary,
            reportPlainText: reportPlainText.map(sanitizeText),
            regressionHints: regressions,
            aiBridgeTaskDraft: draft,
            handoffNotes: [
                "AI Bridge liegt auf separaten PRs (#119 / #123) — hier nur Übergabepaket.",
                "CURSOR_API_LIVE_VERIFIED und CHATGPT_CONNECTION_VERIFIED bleiben false, bis live verifiziert.",
                "Kein automatischer Upload an externe KI-Dienste."
            ],
            chatgptE2EVerified: false,
            cursorLiveVerified: false
        )
    }

    static func jsonData(_ package: Package) throws -> Data {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        return try enc.encode(package)
    }

    static func plainHandoffText(_ package: Package) -> String {
        var lines: [String] = []
        lines.append("SCOOTERCHECK – REVIEW-PAKET (Phase E)")
        lines.append("Schema \(package.schemaVersion) · \(package.kind)")
        lines.append("Untersuchung: \(package.investigationId)")
        lines.append("Typ: \(package.investigationKind)")
        lines.append("Qualität: \(package.qualityStatus ?? "pending")")
        lines.append("Priorität: \(package.priorityHint)")
        lines.append("Findings: \(package.qualityFindingIds.joined(separator: ", "))")
        lines.append("")
        lines.append("Zusammenfassung:")
        lines.append(package.sanitizedSummary)
        lines.append("")
        lines.append("Regression-Hinweise:")
        package.regressionHints.forEach { lines.append("- \($0)") }
        lines.append("")
        lines.append("AI-Bridge-Task-Entwurf (manuell, approval_required=true):")
        lines.append(package.aiBridgeTaskDraft.title)
        lines.append(package.aiBridgeTaskDraft.description)
        lines.append("")
        lines.append("Handoff:")
        package.handoffNotes.forEach { lines.append("- \($0)") }
        lines.append("chatgptE2EVerified=\(package.chatgptE2EVerified)")
        lines.append("cursorLiveVerified=\(package.cursorLiveVerified)")
        if let report = package.reportPlainText, !report.isEmpty {
            lines.append("")
            lines.append("--- Prüfbericht 4.0 (bereinigt) ---")
            lines.append(report)
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Helpers

    private static func priorityHint(from quality: InvestigationQualityReport?) -> String {
        guard let quality else { return "P2" }
        if quality.findings.contains(where: { $0.severity == .error }) { return "P0" }
        if quality.status == .reviewRecommended || quality.status == .errorConfirmed { return "P1" }
        return "P2"
    }

    private static func sanitizedSummary(
        record: InvestigationRecord,
        quality: InvestigationQualityReport?
    ) -> String {
        var parts: [String] = []
        parts.append("Titel: \(sanitizeText(record.title))")
        if let model = record.readout?.modelLabel {
            parts.append("Modellhinweis: \(sanitizeText(model))")
        }
        if let q = quality {
            parts.append("Status: \(q.status.label). \(sanitizeText(q.summaryLine))")
        } else {
            parts.append("Qualitätsprüfung ausstehend.")
        }
        return parts.joined(separator: " ")
    }

    private static func regressionHints(from quality: InvestigationQualityReport?) -> [String] {
        guard let quality else { return ["Keine Quality-Findings — allgemeiner Smoke-Test empfohlen."] }
        return quality.findings.prefix(8).map { f in
            "\(f.id): \(sanitizeText(f.title)) — synthetischen Testfall anlegen, wenn bestätigt."
        }
    }

    private static func affectedComponents(from quality: InvestigationQualityReport?) -> [String] {
        var set = Set<String>(["InvestigationQualityEngine", "ForensicReportV4"])
        for f in quality?.findings ?? [] {
            if f.id.hasPrefix("Q-PAR") { set.insert("DiagnosticMap / RegisterScale") }
            if f.id.hasPrefix("Q-REF") { set.insert("StockFirmwareCatalog") }
            if f.id.hasPrefix("Q-REP") { set.insert("ProtocolReportBuilder") }
            if f.id.hasPrefix("Q-RAW") { set.insert("InvestigationStore") }
        }
        return Array(set).sorted()
    }

    private static func sanitizeText(_ text: String) -> String {
        var t = text
        // Nur typische SN-/MAC-Muster — keine pauschale Alnum-Kürzung.
        let patterns = [
            #"\bN[A-Z0-9]{14,}\b"#,
            #"\b[0-9A-Fa-f]{2}(:[0-9A-Fa-f]{2}){5}\b"#
        ]
        for p in patterns {
            if let regex = try? NSRegularExpression(pattern: p) {
                let range = NSRange(t.startIndex..<t.endIndex, in: t)
                t = regex.stringByReplacingMatches(in: t, range: range, withTemplate: "[redacted]")
            }
        }
        return t
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "`", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func truncate(_ s: String, max: Int) -> String {
        guard s.count > max else { return s }
        return String(s.prefix(max - 1)) + "…"
    }
}
