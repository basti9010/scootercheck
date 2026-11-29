import Foundation

/// Phase E — versionierte Nachbewertung ohne Überschreiben der Originalbefunde.
enum HistoricalReanalysis {
    static let schemaVersion = 1

    struct DiffRecord: Codable, Equatable, Sendable {
        let schemaVersion: Int
        let investigationId: String
        let createdAt: Date
        let originalParserNote: String
        let correctedParserNote: String
        let originalVerdictLabel: String?
        let correctedVerdictLabel: String?
        let changedFindingIds: [String]
        let explanation: String
        let originalArtifactPreserved: Bool
    }

    /// Erzeugt einen Diff-Datensatz. Speichert nichts selbst — Aufrufer schreibt als Nebenartefakt.
    static func makeDiff(
        investigationId: String,
        originalParserNote: String,
        correctedParserNote: String,
        originalVerdictLabel: String?,
        correctedVerdictLabel: String?,
        originalFindingIds: [String],
        correctedFindingIds: [String],
        explanation: String
    ) -> DiffRecord {
        let removed = Set(originalFindingIds).subtracting(correctedFindingIds)
        let added = Set(correctedFindingIds).subtracting(originalFindingIds)
        let changed = Array(removed.union(added)).sorted()
        return DiffRecord(
            schemaVersion: schemaVersion,
            investigationId: investigationId,
            createdAt: Date(),
            originalParserNote: originalParserNote,
            correctedParserNote: correctedParserNote,
            originalVerdictLabel: originalVerdictLabel,
            correctedVerdictLabel: correctedVerdictLabel,
            changedFindingIds: changed,
            explanation: explanation,
            originalArtifactPreserved: true
        )
    }

    /// ZT3-Fall 8CAC/ABF3 — dokumentierte Softwareursache (Phase B), kein stiller Rewrite.
    static func zt3GearCatalogExampleDiff() -> DiffRecord {
        makeDiff(
            investigationId: "SC-20261116-8CAC802E",
            originalParserNote: "vcu_g3_gear als gearMax; stockMaxGear(zt3Pro)=1; FW-Katalog remote unvollständig",
            correctedParserNote: "vcu_g3_gear nur gearMode; stockMaxGear(zt3Pro)=3; Katalog-Konsistenz getrennt bewertet",
            originalVerdictLabel: "auffällig",
            correctedVerdictLabel: "Serienzustand (bei gleichbleibenden Rohdaten, nach Parserkorrektur)",
            originalFindingIds: ["gear-max-extra", "fw-unknown"],
            correctedFindingIds: [],
            explanation: """
            Die abweichenden Urteile zwischen SC-20261116-8CAC802E und SC-20261116-ABF3F88A \
            sind nach Phase-B-Analyse überwiegend auf Softwareinterpretation (gearMax-Konflation \
            und Katalogstand) zurückzuführen. Originalberichte bleiben erhalten; diese Diff-Notiz \
            erklärt die Nachbewertung.
            """
        )
    }

    static func jsonData(_ diff: DiffRecord) throws -> Data {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        return try enc.encode(diff)
    }

    static func plainText(_ diff: DiffRecord) -> String {
        """
        SCOOTERCHECK – HISTORISCHE REANALYSE
        Untersuchung: \(diff.investigationId)
        Original-Parser: \(diff.originalParserNote)
        Korrigierter Parser: \(diff.correctedParserNote)
        Original-Urteil: \(diff.originalVerdictLabel ?? "—")
        Korrigiertes Urteil: \(diff.correctedVerdictLabel ?? "—")
        Geänderte Befund-IDs: \(diff.changedFindingIds.joined(separator: ", "))
        Originalartefakt erhalten: \(diff.originalArtifactPreserved)
        Erklärung: \(diff.explanation)
        """
    }
}
