import Foundation
import UIKit
import SwiftUI

// MARK: - Protocol JSON

enum ProtocolJSON {

    static func makeJSON(session: CheckSession, result: IntegrityResult) throws -> Data {
        let reportDocument = ProtocolReportBuilder.build(session: session, result: result)
        let payload = ProtocolPayload(
            app: ProtocolPayload.AppInfo(
                name: "ScooterCheck",
                version: ProtocolPDF.appVersion,
                bundleId: Bundle.main.bundleIdentifier ?? "com.scootercheck.app"
            ),
            reportSchemaVersion: ProtocolReportDocument.schemaVersion,
            parserVersion: ProtocolReportDocument.parserVersion,
            protocolNumber: session.protocolNumber,
            createdAt: ISO8601DateFormatter().string(from: session.createdAt),
            analyzedAt: ISO8601DateFormatter().string(from: result.analyzedAt),
            subject: session.subject.isEmpty ? nil : session.subject.sanitized(),
            profile: result.profile.rawValue,
            profileLabel: result.profile.label,
            score: result.score,
            verdict: result.verdict.rawValue,
            verdictLabel: result.verdict.label,
            shortVerdict: result.evidence.shortVerdictText,
            justifyingMarkers: result.evidence.justifyingMarkers,
            decisiveEvidence: result.evidence.decisiveEvidence,
            evidenceCatalogVersion: result.evidence.catalogVersion,
            attribution: result.evidence.attribution,
            trackId: result.trackMatch.trackId.rawValue,
            trackConfidence: result.trackMatch.confidence,
            disclaimer: result.disclaimer,
            reading: result.reading,
            facts: result.facts,
            findings: result.findings,
            evidence: result.evidence,
            evidenceSha256: result.reading.evidenceSha256,
            reportDocument: reportDocument
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(payload)
    }

    private struct ProtocolPayload: Encodable {
        struct AppInfo: Encodable {
            let name: String
            let version: String
            let bundleId: String
        }

        let app: AppInfo
        let reportSchemaVersion: Int
        let parserVersion: String
        let protocolNumber: String
        let createdAt: String
        let analyzedAt: String
        let subject: ProtocolSubject?
        let profile: String
        let profileLabel: String
        let score: Int
        let verdict: String
        let verdictLabel: String
        let shortVerdict: String
        let justifyingMarkers: [EvidenceResult]
        let decisiveEvidence: [String]
        let evidenceCatalogVersion: Int
        let attribution: AttributionAssessment?
        let trackId: String
        let trackConfidence: Double
        let disclaimer: String
        let reading: IntegrityReading
        let facts: [MeasuredFact]
        let findings: [Finding]
        let evidence: EvidenceAssessment
        let evidenceSha256: String?
        /// Gleiche unveränderliche Grundlage wie der PDF-Bericht 2.0.
        let reportDocument: ProtocolReportDocument
    }
}

// MARK: - Protocol Pack

enum ProtocolPack {

    struct PackURLs {
        let pdfURL: URL
        let jsonURL: URL
        /// Separates Rohdatenregister-PDF (ohne Bewertung).
        let rawPdfURL: URL
        let directoryURL: URL
    }

    /// AirDrop-freundliche Dateinamen: `ScooterCheck_<Protokoll>_Bericht.pdf/.json/_Rohdaten.pdf`
    static func fileBaseName(protocolNumber: String) -> String {
        let safe = protocolNumber.replacingOccurrences(of: "/", with: "-")
        return "ScooterCheck_\(safe)"
    }

    static func makePack(
        session: CheckSession,
        result: IntegrityResult,
        directory: URL? = nil
    ) throws -> PackURLs {
        let baseDir = directory ?? FileManager.default.temporaryDirectory
            .appendingPathComponent("ScooterCheck-\(session.protocolNumber)", isDirectory: true)
        try FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)

        let base = fileBaseName(protocolNumber: session.protocolNumber)
        // Canonical names used by history store + legacy short names for compatibility.
        let pdfURL = baseDir.appendingPathComponent("\(session.protocolNumber).pdf")
        let jsonURL = baseDir.appendingPathComponent("\(session.protocolNumber).json")
        let rawCanonicalURL = baseDir.appendingPathComponent("\(session.protocolNumber)_raw.pdf")
        let sharePdfURL = baseDir.appendingPathComponent("\(base)_Bericht.pdf")
        let shareJsonURL = baseDir.appendingPathComponent("\(base)_Daten.json")
        let shareRawPdfURL = baseDir.appendingPathComponent("\(base)_Rohdaten.pdf")

        let pdfData = try ProtocolPDF.render(session: session, result: result)
        try writePackData(pdfData, to: pdfURL)
        try writePackData(pdfData, to: sharePdfURL)

        let rawPdfData = try ProtocolPDF.renderRawRegisters(session: session, result: result)
        try writePackData(rawPdfData, to: rawCanonicalURL)
        try writePackData(rawPdfData, to: shareRawPdfURL)

        let jsonData = try ProtocolJSON.makeJSON(session: session, result: result)
        try jsonData.write(to: jsonURL, options: .atomic)
        try jsonData.write(to: shareJsonURL, options: .atomic)

        let resolvedPdf = FileManager.default.fileExists(atPath: sharePdfURL.path)
            ? sharePdfURL
            : pdfURL
        let resolvedRaw = FileManager.default.fileExists(atPath: shareRawPdfURL.path)
            ? shareRawPdfURL
            : rawCanonicalURL

        return PackURLs(
            pdfURL: resolvedPdf,
            jsonURL: shareJsonURL,
            rawPdfURL: resolvedRaw,
            directoryURL: baseDir
        )
    }

    /// Archivierte PDFs werden bei erneutem Speichern nicht still überschrieben.
    private static func writePackData(_ data: Data, to url: URL) throws {
        if FileManager.default.fileExists(atPath: url.path) { return }
        try data.write(to: url, options: .atomic)
    }
}

// MARK: - PDF Renderer

enum ProtocolPDF {

    static var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return "\(version) (\(build))"
    }

    private static let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8) // A4 @ 72 dpi
    private static let margin: CGFloat = 48
    private static let lineHeight: CGFloat = 16
    private static let sectionGap: CGFloat = 14
    private static let contentWidth: CGFloat = pageRect.width - 2 * margin

    static func render(session: CheckSession, result: IntegrityResult) throws -> Data {
        let document = ProtocolReportBuilder.build(session: session, result: result)
        return try renderReportV2(document: document, session: session, result: result)
    }

    /// Prüfbericht 2.0 — acht Abschnitte ohne fachliche Doppelungen.
    static func renderReportV2(
        document: ProtocolReportDocument,
        session: CheckSession,
        result: IntegrityResult
    ) throws -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        return renderer.pdfData { context in
            var y = beginStyledPage(context)
            y = drawV2Letterhead(context: context, document: document, y: y)
            y = drawV2AtAGlance(context: context, result: result, y: y)
            y = drawV2Overview(context: context, document: document, y: y)
            y = drawV2Identification(context: context, document: document, y: y)
            y = drawV2Technical(context: context, document: document, y: y)
            y = drawV2Findings(context: context, document: document, result: result, y: y)
            y = drawV2Methodology(context: context, document: document, y: y)
            y = drawV2DataQuality(context: context, document: document, y: y)
            y = drawV2Overall(context: context, document: document, result: result, y: y)
            y = drawV2Integrity(context: context, document: document, y: y)
            _ = drawV2Footer(context: context, document: document, session: session, y: y)
        }
    }

    /// Separates PDF: alle ausgelesenen Register mit Inhalt — ohne Bewertung/Urteil.
    static func renderRawRegisters(session: CheckSession, result: IntegrityResult) throws -> Data {
        let registers = registersWithContent(from: result.reading)
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        return renderer.pdfData { context in
            var y = beginStyledPage(context)
            y = drawRawDumpLetterhead(context: context, session: session, result: result, registerCount: registers.count, y: y)
            y = drawRawDumpBody(context: context, registers: registers, y: y)
            _ = drawRawDumpFooter(context: context, session: session, y: y)
        }
    }

    /// Register mit nicht-leerem Hex-Inhalt (sortiert nach Board/Adresse und Index).
    static func registersWithContent(from reading: IntegrityReading) -> [RawRegister] {
        reading.rawRegisters
            .filter { !$0.valueHex.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted {
                if $0.address != $1.address { return $0.address.localizedStandardCompare($1.address) == .orderedAscending }
                if $0.index != $1.index { return $0.index < $1.index }
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
    }

    // MARK: Prüfbericht 2.0 sections

    private static func drawV2Letterhead(
        context: UIGraphicsPDFRendererContext,
        document: ProtocolReportDocument,
        y: CGFloat
    ) -> CGFloat {
        var cursor = y
        let brandY = cursor
        let scooterW = measure("Scooter", font: titleFont(size: 22))
        _ = drawText("Scooter", at: brandY, font: titleFont(size: 22), color: Theme.UI.text)
        cursor = drawText("Check", at: brandY, font: titleFont(size: 22), color: Theme.UI.accent, xOffset: scooterW)
        cursor += 4
        cursor = drawText(
            "Prüfbericht 2.0 · technische Dokumentation",
            at: cursor,
            font: bodyFont(size: 10),
            color: Theme.UI.muted
        )
        cursor += 8
        cursor = drawText(
            "Untersuchungs-ID  \(document.overview.investigationId)",
            at: cursor,
            font: bodyFont(size: 11, weight: .semibold),
            color: Theme.UI.text
        )
        cursor = drawText(
            germanDate(document.overview.investigatedAt),
            at: cursor,
            font: bodyFont(size: 10),
            color: Theme.UI.muted
        )
        return cursor + sectionGap
    }

    /// 5.2: Seite 1 wie der Bericht in der App — Urteil in einem Satz + die Kernfakten (inkl. Zero Start).
    /// Nie „original bestätigt“: Formulierungen kommen aus `ReportKeyFactsBuilder`.
    private static func drawV2AtAGlance(
        context: UIGraphicsPDFRendererContext,
        result: IntegrityResult,
        y: CGFloat
    ) -> CGFloat {
        var cursor = ensureSpace(context: context, y: y, needed: 200)
        cursor = drawHeading("Ergebnis auf einen Blick", at: cursor)
        let verdictColor = Theme.UI.verdict(result.verdict)
        cursor = drawText(
            Theme.verdictBadgeTitle(result.verdict).uppercased(),
            at: cursor,
            font: bodyFont(size: 9, weight: .semibold),
            color: verdictColor
        )
        cursor = drawText(
            ReportKeyFactsBuilder.headline(result: result),
            at: cursor,
            font: titleFont(size: 17),
            color: Theme.UI.text
        )
        if let sentence = ReportKeyFactsBuilder.speedSentence(result: result) {
            cursor = drawParagraph(sentence, at: cursor, font: bodyFont(size: 10), color: Theme.UI.text)
        }
        cursor += 6
        cursor = drawSubheading("Die wichtigsten Fakten", at: cursor)
        for fact in ReportKeyFactsBuilder.make(result: result) {
            cursor = ensureSpace(context: context, y: cursor, needed: lineHeight * 2)
            let titleEnd = drawText(fact.title, at: cursor, font: bodyFont(size: 10), color: Theme.UI.muted)
            let valueEnd = drawText(
                fact.value,
                at: cursor,
                font: bodyFont(size: 10, weight: .semibold),
                color: keyFactColor(fact.tone),
                indent: 150
            )
            let referenceEnd = drawText(
                fact.reference,
                at: cursor,
                font: bodyFont(size: 9),
                color: Theme.UI.muted,
                indent: 300
            )
            cursor = max(titleEnd, valueEnd, referenceEnd)
        }
        return cursor + sectionGap
    }

    private static func keyFactColor(_ tone: ReportKeyFact.Tone) -> UIColor {
        switch tone {
        case .ok: return Theme.UI.accent
        case .warn: return Theme.UI.warn
        case .alert: return Theme.UI.danger
        case .neutral, .unknown: return Theme.UI.text
        }
    }

    private static func drawV2Overview(
        context: UIGraphicsPDFRendererContext,
        document: ProtocolReportDocument,
        y: CGFloat
    ) -> CGFloat {
        var cursor = ensureSpace(context: context, y: y, needed: 100)
        cursor = drawHeading("1. Untersuchungsübersicht", at: cursor)
        cursor = drawKeyValue("Untersuchungs-ID", value: document.overview.investigationId, at: cursor)
        cursor = drawKeyValue("Datum / Uhrzeit", value: germanDate(document.overview.investigatedAt), at: cursor)
        cursor = drawKeyValue("Status", value: document.overview.statusLabel, at: cursor)
        cursor = drawKeyValue("Auffälligkeiten", value: "\(document.overview.anomalyCount)", at: cursor)
        cursor += 4
        cursor = drawParagraph(document.overview.summary, at: cursor)
        if !document.overview.limitationHints.isEmpty {
            cursor += 4
            cursor = drawSubheading("Wesentliche Einschränkungen", at: cursor)
            for hint in document.overview.limitationHints {
                cursor = ensureSpace(context: context, y: cursor, needed: lineHeight * 2)
                cursor = drawParagraph("• \(hint)", at: cursor, font: bodyFont(size: 9), color: Theme.UI.muted)
            }
        }
        return cursor + sectionGap
    }

    private static func drawV2Identification(
        context: UIGraphicsPDFRendererContext,
        document: ProtocolReportDocument,
        y: CGFloat
    ) -> CGFloat {
        var cursor = ensureSpace(context: context, y: y, needed: 90)
        cursor = drawHeading("2. Fahrzeugidentifikation", at: cursor)
        if let m = document.identification.manufacturer {
            cursor = drawKeyValue("Hersteller", value: m, at: cursor)
        }
        if let m = document.identification.model {
            cursor = drawKeyValue("Modell", value: m, at: cursor)
        }
        if let v = document.identification.modelVariant {
            cursor = drawKeyValue("Modellvariante", value: v, at: cursor)
        }
        for row in document.identification.identifiers {
            cursor = ensureSpace(context: context, y: cursor, needed: lineHeight * 2)
            // Full value — no truncation
            cursor = drawKeyValue(row.key, value: row.value, at: cursor)
        }
        cursor = drawKeyValue("Identifikationsmethode", value: document.identification.identificationMethod, at: cursor)
        cursor = drawKeyValue("Zuverlässigkeit Modell", value: document.identification.modelConfidence, at: cursor)
        return cursor + sectionGap
    }

    private static func drawV2Technical(
        context: UIGraphicsPDFRendererContext,
        document: ProtocolReportDocument,
        y: CGFloat
    ) -> CGFloat {
        guard !document.technicalGroups.isEmpty else { return y }
        var cursor = ensureSpace(context: context, y: y, needed: 60)
        cursor = drawHeading("3. Technische Fahrzeugdaten", at: cursor)
        cursor = drawText(
            "Ausgelesene Werte (measured) und Interpretationen (interpreted) sind gekennzeichnet.",
            at: cursor,
            font: bodyFont(size: 8),
            color: Theme.UI.muted
        )
        for group in document.technicalGroups {
            cursor = ensureSpace(context: context, y: cursor, needed: 36 + CGFloat(group.rows.count) * lineHeight)
            cursor = drawSubheading(group.title, at: cursor)
            for row in group.rows {
                cursor = ensureSpace(context: context, y: cursor, needed: lineHeight * 2)
                let suffix = row.kind == "interpreted" ? " · interpretiert" : ""
                cursor = drawKeyValue(row.key, value: row.value + suffix, at: cursor)
            }
        }
        return cursor + sectionGap
    }

    private static func drawV2Findings(
        context: UIGraphicsPDFRendererContext,
        document: ProtocolReportDocument,
        result: IntegrityResult,
        y: CGFloat
    ) -> CGFloat {
        var cursor = ensureSpace(context: context, y: y, needed: 70)
        cursor = drawHeading("4. Technische Auffälligkeiten", at: cursor)
        if document.findings.isEmpty {
            cursor = drawParagraph(
                "Keine urteilsrelevanten Auffälligkeiten festgestellt.",
                at: cursor
            )
            return cursor + sectionGap
        }
        for f in document.findings {
            cursor = ensureSpace(context: context, y: cursor, needed: 88)
            cursor = drawText(
                "\(f.findingId) · \(f.title)",
                at: cursor,
                font: bodyFont(size: 11, weight: .semibold),
                color: Theme.UI.text
            )
            cursor = drawParagraph(f.technicalFinding, at: cursor)
            cursor = drawKeyValue("Datengrundlage", value: f.dataBasis, at: cursor)
            if let ref = f.referenceOrExpected {
                cursor = drawKeyValue("Referenz / Soll", value: ref, at: cursor)
            }
            cursor = drawKeyValue(
                "Aussagekraft",
                value: "\(f.evidenceTier.rawValue) · \(f.knowledgeSourceLabel) · \(f.strengthLabel)",
                at: cursor
            )
            for lim in f.limitations {
                cursor = drawParagraph("Einschränkung: \(lim)", at: cursor, font: bodyFont(size: 8), color: Theme.UI.muted)
            }
            cursor += 6
        }
        // Attribution only as optional note under findings (not a duplicate vehicle dump)
        if let attr = result.evidence.attribution {
            cursor = ensureSpace(context: context, y: cursor, needed: 50)
            cursor = drawSubheading("Heuristische Zuordnung (nicht beweisend)", at: cursor)
            cursor = drawParagraph(
                "\(attr.headline) · Konfidenz \(attr.confidenceLabel). Zeigt kein Manipulationswerkzeug.",
                at: cursor,
                font: bodyFont(size: 9),
                color: Theme.UI.muted
            )
        }
        return cursor + sectionGap
    }

    private static func drawV2Methodology(
        context: UIGraphicsPDFRendererContext,
        document: ProtocolReportDocument,
        y: CGFloat
    ) -> CGFloat {
        var cursor = ensureSpace(context: context, y: y, needed: 80)
        cursor = drawHeading("5. Untersuchungsmethodik", at: cursor)
        cursor = drawKeyValue("Schnittstelle", value: document.methodology.interface, at: cursor)
        cursor = drawSubheading("Durchgeführte Schritte", at: cursor)
        for step in document.methodology.stepsPerformed {
            cursor = ensureSpace(context: context, y: cursor, needed: lineHeight * 2)
            cursor = drawParagraph("• \(step)", at: cursor, font: bodyFont(size: 9))
        }
        cursor = drawSubheading("Rohdatenarten", at: cursor)
        for kind in document.methodology.rawDataKinds {
            cursor = drawParagraph("• \(kind)", at: cursor, font: bodyFont(size: 9))
        }
        cursor = drawSubheading("Parser / Referenzen", at: cursor)
        for p in document.methodology.parsersAndReferences {
            cursor = drawParagraph("• \(p)", at: cursor, font: bodyFont(size: 9))
        }
        cursor = drawSubheading("Grenzen", at: cursor)
        for lim in document.methodology.limits {
            cursor = drawParagraph("• \(lim)", at: cursor, font: bodyFont(size: 9), color: Theme.UI.muted)
        }
        return cursor + sectionGap
    }

    private static func drawV2DataQuality(
        context: UIGraphicsPDFRendererContext,
        document: ProtocolReportDocument,
        y: CGFloat
    ) -> CGFloat {
        guard !document.dataQuality.isEmpty else { return y }
        var cursor = ensureSpace(context: context, y: y, needed: 60)
        cursor = drawHeading("6. Datenqualität", at: cursor)
        for item in document.dataQuality {
            cursor = ensureSpace(context: context, y: cursor, needed: lineHeight * 3)
            cursor = drawText(
                "\(item.topic) · \(item.status.rawValue)",
                at: cursor,
                font: bodyFont(size: 10, weight: .semibold),
                color: Theme.UI.text
            )
            cursor = drawParagraph(item.detail, at: cursor, font: bodyFont(size: 9), color: Theme.UI.muted)
        }
        return cursor + sectionGap
    }

    private static func drawV2Overall(
        context: UIGraphicsPDFRendererContext,
        document: ProtocolReportDocument,
        result: IntegrityResult,
        y: CGFloat
    ) -> CGFloat {
        var cursor = ensureSpace(context: context, y: y, needed: 90)
        cursor = drawHeading("7. Technische Gesamtbewertung", at: cursor)
        cursor = drawText(
            document.overall.verdictLabel,
            at: cursor,
            font: bodyFont(size: 13, weight: .semibold),
            color: Theme.UI.verdict(result.verdict)
        )
        cursor = drawText(document.overall.scoreNote, at: cursor, font: bodyFont(size: 9), color: Theme.UI.muted)
        cursor += 4
        cursor = drawParagraph(document.overall.narrative, at: cursor)
        if !document.overall.findingIds.isEmpty {
            cursor = drawKeyValue("Befund-IDs", value: document.overall.findingIds.joined(separator: ", "), at: cursor)
        }
        cursor += 4
        cursor = drawParagraph(document.overall.disclaimer, at: cursor, font: bodyFont(size: 8), color: Theme.UI.muted)
        cursor = drawParagraph(result.profile.legalText, at: cursor, font: bodyFont(size: 8), color: Theme.UI.muted)
        return cursor + sectionGap
    }

    private static func drawV2Integrity(
        context: UIGraphicsPDFRendererContext,
        document: ProtocolReportDocument,
        y: CGFloat
    ) -> CGFloat {
        var cursor = ensureSpace(context: context, y: y, needed: 100)
        cursor = drawHeading("8. Integrität und Nachvollziehbarkeit", at: cursor)
        cursor = drawKeyValue("Untersuchungs-ID", value: document.integrity.investigationId, at: cursor)
        cursor = drawKeyValue("Berichtszeitpunkt", value: germanDate(document.integrity.reportCreatedAt), at: cursor)
        cursor = drawKeyValue("App-Version", value: document.integrity.appVersion, at: cursor)
        cursor = drawKeyValue("Parser-Version", value: document.integrity.parserVersion, at: cursor)
        cursor = drawKeyValue("Referenzkatalog", value: "v\(document.integrity.catalogVersion)", at: cursor)
        if let sha = document.integrity.sha256Evidence {
            cursor = drawKeyValue("SHA-256 Evidence", value: sha, at: cursor)
        } else {
            cursor = drawKeyValue("SHA-256 Evidence", value: "NICHT VERFÜGBAR", at: cursor)
        }
        if let fp = document.integrity.sha256Fingerprint {
            cursor = drawKeyValue("SHA-256 Fingerprint", value: fp, at: cursor)
        } else {
            cursor = drawKeyValue("SHA-256 Fingerprint", value: "NICHT VERFÜGBAR", at: cursor)
        }
        cursor = drawSubheading("Rohdatenverweise", at: cursor)
        for ref in document.integrity.rawDataReferences {
            cursor = ensureSpace(context: context, y: cursor, needed: lineHeight * 2)
            cursor = drawParagraph("• \(ref)", at: cursor, font: bodyFont(size: 9), color: Theme.UI.muted)
        }
        return cursor + sectionGap
    }

    private static func drawV2Footer(
        context: UIGraphicsPDFRendererContext,
        document: ProtocolReportDocument,
        session: CheckSession,
        y: CGFloat
    ) -> CGFloat {
        var cursor = ensureSpace(context: context, y: y, needed: 40)
        cursor = drawText(
            "— Ende Prüfbericht 2.0 · \(document.overview.investigationId) —",
            at: cursor,
            font: bodyFont(size: 9),
            color: Theme.UI.muted
        )
        let year = Calendar.current.component(.year, from: Date())
        return drawText(
            "© \(year) Bastian Ellinghausen · ScooterCheck",
            at: cursor,
            font: bodyFont(size: 8),
            color: Theme.UI.muted
        )
    }

    // MARK: - Raw register dump PDF (no verdict)

    private static func drawRawDumpLetterhead(
        context: UIGraphicsPDFRendererContext,
        session: CheckSession,
        result: IntegrityResult,
        registerCount: Int,
        y: CGFloat
    ) -> CGFloat {
        var cursor = y
        let brandY = cursor
        let scooterW = measure("Scooter", font: titleFont(size: 26))
        _ = drawText("Scooter", at: brandY, font: titleFont(size: 26), color: Theme.UI.text)
        cursor = drawText(
            "Check",
            at: brandY,
            font: titleFont(size: 26),
            color: Theme.UI.accent,
            xOffset: scooterW
        )
        cursor += 6
        cursor = drawText(
            "Rohdatenregister · ohne Bewertung",
            at: cursor,
            font: bodyFont(size: 11),
            color: Theme.UI.muted
        )
        cursor += 10

        let metaH: CGFloat = 96
        drawCard(in: CGRect(x: margin, y: cursor, width: contentWidth, height: metaH))
        var metaY = cursor + 12
        metaY = drawText("Protokoll-Nr.  \(session.protocolNumber)", at: metaY, font: bodyFont(size: 11, weight: .semibold), color: Theme.UI.text, indent: 14)
        metaY = drawText("Erstellt        \(germanDate(session.createdAt))", at: metaY, font: bodyFont(size: 11), color: Theme.UI.muted, indent: 14)
        metaY = drawText("Profil          \(result.profile.label)", at: metaY, font: bodyFont(size: 11), color: Theme.UI.muted, indent: 14)
        metaY = drawText("Seriennummer    \(result.reading.serialDisplay ?? "—")", at: metaY, font: bodyFont(size: 11), color: Theme.UI.muted, indent: 14)
        metaY = drawText("Register        \(registerCount) mit Inhalt", at: metaY, font: bodyFont(size: 11), color: Theme.UI.muted, indent: 14)
        cursor += metaH + 12

        cursor = drawParagraph(
            """
            Diese Anlage listet ausschließlich ausgelesene Register mit Inhalt (Adresse, Name, Hex, ggf. Decodierung). \
            Es erfolgt hier keine Einschätzung, kein Urteil und keine Evidenzbewertung — nur Rohdaten zur eigenen Nachprüfung.
            """,
            at: cursor,
            font: bodyFont(size: 9),
            color: Theme.UI.muted
        )
        return cursor + 6
    }

    private static func drawRawDumpBody(
        context: UIGraphicsPDFRendererContext,
        registers: [RawRegister],
        y: CGFloat
    ) -> CGFloat {
        var cursor = ensureSpace(context: context, y: y, needed: 40)
        if registers.isEmpty {
            return drawText(
                "Keine Register mit Inhalt in dieser Auslese.",
                at: cursor,
                font: bodyFont(size: 10),
                color: Theme.UI.muted
            ) + sectionGap
        }

        cursor = drawText(
            "Adresse / Index          Name                         Hex / Inhalt",
            at: cursor,
            font: monoFont(size: 8, weight: .semibold),
            color: Theme.UI.muted
        )
        cursor += 4

        var lastAddress: String?
        for reg in registers {
            if reg.address != lastAddress {
                cursor = ensureSpace(context: context, y: cursor, needed: lineHeight * 3)
                cursor = drawText(
                    "— \(reg.address) —",
                    at: cursor,
                    font: bodyFont(size: 9, weight: .semibold),
                    color: Theme.UI.accent
                )
                lastAddress = reg.address
            }
            cursor = ensureSpace(context: context, y: cursor, needed: lineHeight * 2)
            let idx = String(format: "0x%02X", reg.index)
            let head = "\(reg.address) \(idx)"
            cursor = drawText(
                "\(pad(head, to: 22))  \(pad(reg.name, to: 28))  \(reg.valueHex)",
                at: cursor,
                font: monoFont(size: 8),
                color: Theme.UI.text
            )
            if let decoded = reg.valueDecoded?.trimmingCharacters(in: .whitespacesAndNewlines), !decoded.isEmpty {
                cursor = drawText(
                    "    Inhalt: \(decoded)",
                    at: cursor,
                    font: bodyFont(size: 8),
                    color: Theme.UI.muted
                )
            }
        }
        return cursor + sectionGap
    }

    private static func drawRawDumpFooter(
        context: UIGraphicsPDFRendererContext,
        session: CheckSession,
        y: CGFloat
    ) -> CGFloat {
        var cursor = ensureSpace(context: context, y: y, needed: 50)
        cursor = drawText(
            "— Ende Rohdaten \(session.protocolNumber) —",
            at: cursor,
            font: bodyFont(size: 9),
            color: Theme.UI.muted
        )
        let year = Calendar.current.component(.year, from: Date())
        return drawText(
            "© \(year) Bastian Ellinghausen · App \(appVersion)",
            at: cursor,
            font: bodyFont(size: 8),
            color: Theme.UI.muted
        )
    }

    private static func pad(_ text: String, to width: Int) -> String {
        if text.count >= width { return String(text.prefix(width)) }
        return text + String(repeating: " ", count: width - text.count)
    }

    @discardableResult
    private static func beginStyledPage(_ context: UIGraphicsPDFRendererContext) -> CGFloat {
        context.beginPage()
        Theme.UI.bg.setFill()
        UIBezierPath(rect: pageRect).fill()
        // Top accent bar
        Theme.UI.accent.setFill()
        UIBezierPath(rect: CGRect(x: 0, y: 0, width: pageRect.width, height: 4)).fill()
        return margin
    }

    private static func ensureSpace(context: UIGraphicsPDFRendererContext, y: CGFloat, needed: CGFloat) -> CGFloat {
        if y + needed > pageRect.height - margin {
            return beginStyledPage(context)
        }
        return y
    }

    private static func drawCard(in rect: CGRect) {
        drawRoundedRect(rect, fill: Theme.UI.card, stroke: Theme.UI.line)
    }

    private static func drawRoundedRect(_ rect: CGRect, fill: UIColor, stroke: UIColor) {
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 12)
        fill.setFill()
        path.fill()
        stroke.setStroke()
        path.lineWidth = 1
        path.stroke()
    }

    private static func drawHeading(_ text: String, at y: CGFloat) -> CGFloat {
        var cursor = drawText(text, at: y, font: titleFont(size: 14), color: Theme.UI.accent)
        drawAccentRule(at: cursor)
        return cursor + 8
    }

    private static func drawSubheading(_ text: String, at y: CGFloat) -> CGFloat {
        drawText(text, at: y, font: bodyFont(size: 11, weight: .semibold), color: Theme.UI.accent)
    }

    private static func drawAccentRule(at y: CGFloat) {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: margin, y: y))
        path.addLine(to: CGPoint(x: margin + 48, y: y))
        Theme.UI.accent.setStroke()
        path.lineWidth = 2
        path.stroke()
    }

    private static func drawParagraph(
        _ text: String,
        at y: CGFloat,
        font: UIFont = bodyFont(size: 10),
        color: UIColor = Theme.UI.text
    ) -> CGFloat {
        let width = contentWidth
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let bounding = (text as NSString).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attrs,
            context: nil
        )
        (text as NSString).draw(in: CGRect(x: margin, y: y, width: width, height: bounding.height), withAttributes: attrs)
        return y + bounding.height + 4
    }

    @discardableResult
    private static func drawText(
        _ text: String,
        at y: CGFloat,
        font: UIFont,
        color: UIColor = Theme.UI.text,
        alignment: NSTextAlignment = .left,
        indent: CGFloat = 0,
        continueSameLine: Bool = false,
        xOffset: CGFloat = 0
    ) -> CGFloat {
        let width = contentWidth - indent
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
        let x = margin + indent + xOffset
        let drawWidth = max(40, width - xOffset)
        let bounding = (text as NSString).boundingRect(
            with: CGSize(width: drawWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attrs,
            context: nil
        )
        let rect = CGRect(x: x, y: y, width: drawWidth, height: max(lineHeight, bounding.height))
        (text as NSString).draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil)
        if continueSameLine { return y }
        return y + max(lineHeight, bounding.height) + 2
    }

    private static func measure(_ text: String, font: UIFont) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width
    }

    private static func drawKeyValue(
        _ key: String,
        value: String,
        at y: CGFloat,
        valueColor: UIColor = Theme.UI.text
    ) -> CGFloat {
        let keyWidth: CGFloat = 150
        _ = drawText(key, at: y, font: bodyFont(size: 10), color: Theme.UI.muted)
        return drawText(
            value,
            at: y,
            font: bodyFont(size: 10, weight: .medium),
            color: valueColor,
            indent: keyWidth
        )
    }

    private static func drawTableHeader(at y: CGFloat) -> CGFloat {
        let header = String(format: "%-26@ %-14@ %-14@ %@", "Merkmal", "Auslese", "Soll", "Status")
        var cursor = drawText(header, at: y, font: monoFont(size: 9, weight: .semibold), color: Theme.UI.accent)
        let path = UIBezierPath()
        path.move(to: CGPoint(x: margin, y: cursor))
        path.addLine(to: CGPoint(x: pageRect.width - margin, y: cursor))
        Theme.UI.line.setStroke()
        path.lineWidth = 1
        path.stroke()
        return cursor + 6
    }

    private static func drawFactRow(_ fact: MeasuredFact, at y: CGFloat) -> CGFloat {
        let title = String(fact.title.prefix(24))
        let aus = String(fact.auslesewert.prefix(12))
        let soll = String(fact.sollwert.prefix(12))
        let line = String(format: "%-26@ %-14@ %-14@ %@", title, aus, soll, fact.status.label)
        return drawText(line, at: y, font: monoFont(size: 8), color: Theme.UI.fact(fact.status))
    }

    // MARK: Typography (aligned with app: SF Rounded / system)

    private static func titleFont(size: CGFloat) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: .bold).rounded()
    }

    private static func bodyFont(size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: weight).rounded()
    }

    private static func monoFont(size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        UIFont.monospacedSystemFont(ofSize: size, weight: weight)
    }

    private static func germanDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateStyle = .long
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

private extension UIFont {
    func rounded() -> UIFont {
        guard let descriptor = fontDescriptor.withDesign(.rounded) else { return self }
        return UIFont(descriptor: descriptor, size: pointSize)
    }
}

// MARK: - Activity Share

struct ActivityShare: UIViewControllerRepresentable {
    let items: [Any]
    var subject: String?
    var excludedActivityTypes: [UIActivity.ActivityType]? = [
        .assignToContact,
        .addToReadingList,
        .postToFacebook,
        .postToTwitter,
        .postToWeibo,
        .postToVimeo,
        .postToFlickr,
        .postToTencentWeibo
    ]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.excludedActivityTypes = excludedActivityTypes
        if let subject {
            controller.setValue(subject, forKey: "subject")
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// Ein Share-Vorgang für `sheet(item:)`: Dateien und Betreff in einem Wert.
struct SharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
    var subject: String?
}

/// Named file wrapper so AirDrop / Files show clear ScooterCheck titles.
final class NamedShareFile: NSObject, UIActivityItemSource {
    let url: URL
    let title: String
    let utType: String

    init(url: URL, title: String, utType: String) {
        self.url = url
        self.title = title
        self.utType = utType
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        url
    }

    func activityViewController(
        _ activityViewController: UIActivityViewController,
        itemForActivityType activityType: UIActivity.ActivityType?
    ) -> Any? {
        url
    }

    func activityViewController(
        _ activityViewController: UIActivityViewController,
        subjectForActivityType activityType: UIActivity.ActivityType?
    ) -> String {
        title
    }

    func activityViewController(
        _ activityViewController: UIActivityViewController,
        dataTypeIdentifierForActivityType activityType: UIActivity.ActivityType?
    ) -> String {
        utType
    }

    func activityViewController(
        _ activityViewController: UIActivityViewController,
        thumbnailImageForActivityType activityType: UIActivity.ActivityType?,
        suggestedSize size: CGSize
    ) -> UIImage? {
        nil
    }
}

// MARK: - SwiftUI Convenience

extension View {
    /// 5.2: Standard = nur das Bericht-PDF; `includeAllFiles` legt Rohdaten-PDF + JSON dazu.
    func shareIntegrityPack(
        session: CheckSession,
        result: IntegrityResult,
        includeAllFiles: Bool = false,
        isPresented: Binding<Bool>
    ) -> some View {
        modifier(IntegrityPackShareModifier(
            session: session,
            result: result,
            includeAllFiles: includeAllFiles,
            isPresented: isPresented
        ))
    }

    func sharePackURLs(_ packURLs: Binding<ProtocolPack.PackURLs?>, subject: String, isPresented: Binding<Bool>) -> some View {
        modifier(PackURLsShareModifier(packURLs: packURLs, subject: subject, isPresented: isPresented))
    }
}

private struct IntegrityPackShareModifier: ViewModifier {
    let session: CheckSession
    let result: IntegrityResult
    var includeAllFiles: Bool = false
    @Binding var isPresented: Bool
    @State private var packURLs: ProtocolPack.PackURLs?
    @State private var errorMessage: String?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented, onDismiss: { packURLs = nil; errorMessage = nil }) {
                if let packURLs {
                    ActivityShare(
                        items: includeAllFiles
                            ? shareItems(from: packURLs, protocolNumber: session.protocolNumber)
                            : reportOnlyShareItems(from: packURLs, protocolNumber: session.protocolNumber),
                        subject: "ScooterCheck Prüfbericht \(session.protocolNumber)"
                    )
                } else if let errorMessage {
                    Text(errorMessage)
                        .padding()
                } else {
                    ProgressView("Prüfbericht wird erstellt…")
                        .task { await preparePack() }
                }
            }
    }

    private func preparePack() async {
        do {
            // Dauerhaft im Offline-Verlauf ablegen, dann PDF+JSON teilen.
            var durable = session
            if durable.result == nil {
                durable.result = result
            }
            packURLs = try ProtocolHistoryStore.shared.save(durable)
        } catch {
            do {
                packURLs = try ProtocolPack.makePack(session: session, result: result)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

private struct PackURLsShareModifier: ViewModifier {
    @Binding var packURLs: ProtocolPack.PackURLs?
    let subject: String
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) {
                if let packURLs {
                    ActivityShare(
                        items: shareItems(from: packURLs, protocolNumber: subject),
                        subject: subject
                    )
                } else {
                    ProgressView()
                }
            }
    }
}

/// Für Empfänger reicht meist der Bericht — Rohdaten/JSON nur auf Wunsch („Alle Dateien teilen“).
private func reportOnlyShareItems(from pack: ProtocolPack.PackURLs, protocolNumber: String) -> [Any] {
    [
        NamedShareFile(
            url: pack.pdfURL,
            title: "ScooterCheck \(protocolNumber) Bericht.pdf",
            utType: "com.adobe.pdf"
        )
    ]
}

private func shareItems(from pack: ProtocolPack.PackURLs, protocolNumber: String) -> [Any] {
    [
        NamedShareFile(
            url: pack.pdfURL,
            title: "ScooterCheck \(protocolNumber) Bericht.pdf",
            utType: "com.adobe.pdf"
        ),
        NamedShareFile(
            url: pack.rawPdfURL,
            title: "ScooterCheck \(protocolNumber) Rohdaten.pdf",
            utType: "com.adobe.pdf"
        ),
        NamedShareFile(
            url: pack.jsonURL,
            title: "ScooterCheck \(protocolNumber) Daten.json",
            utType: "public.json"
        )
    ]
}
