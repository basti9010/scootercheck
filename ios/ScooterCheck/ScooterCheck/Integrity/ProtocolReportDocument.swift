import Foundation

/// Datenqualitäts-Status gemäß Prüfbericht 2.0 (kein konkurrierendes Evidenzsystem).
enum ReportDataAvailability: String, Codable, Sendable, Equatable {
    case notRead = "NICHT AUSGELESEN"
    case notSupported = "NICHT UNTERSTÜTZT"
    case notAvailable = "NICHT VERFÜGBAR"
    case notVerified = "NICHT VERIFIZIERT"
    case contradictory = "WIDERSPRÜCHLICH"
    case available = "VERFÜGBAR"
}

/// Abbildung der bestehenden KnowledgeSource auf die Berichtsstufen LIVE / VALIDIERTE REFERENZ / INDIZIELL / NICHT BEWERTBAR.
enum ReportEvidenceTier: String, Codable, Sendable, Equatable {
    case live = "LIVE"
    case validatedReference = "VALIDIERTE REFERENZ"
    case indicative = "INDIZIELL"
    case notAssessable = "NICHT BEWERTBAR"

    static func from(source: KnowledgeSource, classification: EvidenceClass) -> ReportEvidenceTier {
        switch source {
        case .manufacturer, .referenceVehicle, .verifiedModSample:
            return .validatedReference
        case .heuristic:
            return classification == .info ? .notAssessable : .indicative
        case .unknown:
            return .notAssessable
        }
    }
}

/// Unveränderliche Projektion von Session+IntegrityResult auf die 8 Berichtabschnitte.
/// Keine zweite Bewertungslogik — nur Darstellung derselben Engine-Ergebnisse.
struct ProtocolReportDocument: Codable, Equatable, Sendable {
    static let schemaVersion = 2
    static let parserVersion = "protocol-report-2.0"

    struct Overview: Codable, Equatable, Sendable {
        let investigationId: String
        let investigatedAt: Date
        let statusLabel: String
        let summary: String
        let anomalyCount: Int
        let limitationHints: [String]
    }

    struct Identification: Codable, Equatable, Sendable {
        let manufacturer: String?
        let model: String?
        let modelVariant: String?
        let identifiers: [KeyValue]
        let identificationMethod: String
        let modelConfidence: String
    }

    struct KeyValue: Codable, Equatable, Sendable {
        let key: String
        let value: String
        let kind: String // "measured" | "interpreted" | "metadata"
    }

    struct TechnicalGroup: Codable, Equatable, Sendable {
        let title: String
        let rows: [KeyValue]
    }

    struct FindingBlock: Codable, Equatable, Sendable {
        let findingId: String
        let title: String
        let technicalFinding: String
        let dataBasis: String
        let referenceOrExpected: String?
        let evidenceTier: ReportEvidenceTier
        let knowledgeSourceLabel: String
        let strengthLabel: String
        let limitations: [String]
        let markerId: String
    }

    struct Methodology: Codable, Equatable, Sendable {
        let interface: String
        let stepsPerformed: [String]
        let rawDataKinds: [String]
        let parsersAndReferences: [String]
        let limits: [String]
    }

    struct DataQualityItem: Codable, Equatable, Sendable {
        let topic: String
        let status: ReportDataAvailability
        let detail: String
    }

    struct OverallAssessment: Codable, Equatable, Sendable {
        let verdictLabel: String
        let scoreNote: String
        let narrative: String
        let findingIds: [String]
        let disclaimer: String
    }

    struct IntegrityBlock: Codable, Equatable, Sendable {
        let investigationId: String
        let reportCreatedAt: Date
        let appVersion: String
        let parserVersion: String
        let catalogVersion: Int
        let sha256Evidence: String?
        let sha256Fingerprint: String?
        let rawDataReferences: [String]
    }

    let schemaVersion: Int
    let overview: Overview
    let identification: Identification
    let technicalGroups: [TechnicalGroup]
    let findings: [FindingBlock]
    let methodology: Methodology
    let dataQuality: [DataQualityItem]
    let overall: OverallAssessment
    let integrity: IntegrityBlock

    /// Textsuche über den gesamten Bericht (Redundanz-/Konsistenztests).
    var searchableText: String {
        var parts: [String] = [
            overview.summary,
            identification.manufacturer ?? "",
            identification.model ?? "",
            overall.narrative
        ]
        parts += identification.identifiers.map(\.value)
        parts += technicalGroups.flatMap { $0.rows.map(\.value) }
        parts += findings.map(\.findingId)
        return parts.joined(separator: "\n")
    }
}

enum ProtocolReportBuilder {
    static func build(session: CheckSession, result: IntegrityResult) -> ProtocolReportDocument {
        let reading = result.reading
        let anomalies = result.evidence.justifyingMarkers
        let findingBlocks = anomalies.enumerated().map { idx, marker -> ProtocolReportDocument.FindingBlock in
            let fid = String(format: "F-%02d", idx + 1)
            let tier = ReportEvidenceTier.from(
                source: marker.fact.knowledgeSource,
                classification: marker.classification
            )
            var limits: [String] = []
            if marker.isNeutralized {
                limits.append("Neutralisiert — trägt nicht zum Urteil bei.")
            }
            limits.append("Abweichung ist kein automatischer Manipulationsnachweis.")
            if marker.fact.knowledgeSource == .heuristic {
                limits.append("Heuristische Datengrundlage.")
            }
            return ProtocolReportDocument.FindingBlock(
                findingId: fid,
                title: marker.shortTitle,
                technicalFinding: marker.humanReadableExplanation,
                dataBasis: "LIVE · Marker \(marker.fact.markerID) · Rohwert \(marker.fact.rawValue)",
                referenceOrExpected: marker.fact.expectedValue,
                evidenceTier: tier,
                knowledgeSourceLabel: marker.fact.knowledgeSource.label,
                strengthLabel: marker.classification.label,
                limitations: limits,
                markerId: marker.fact.markerID
            )
        }

        let overview = ProtocolReportDocument.Overview(
            investigationId: session.protocolNumber,
            investigatedAt: session.createdAt,
            statusLabel: result.verdict.label,
            summary: result.evidence.shortVerdictText,
            anomalyCount: findingBlocks.count,
            limitationHints: limitationHints(result: result)
        )

        let identification = ProtocolReportDocument.Identification(
            manufacturer: manufacturerLabel(for: result.profile),
            model: result.profile.family.title,
            modelVariant: result.profile.shortLabel,
            identifiers: identificationRows(reading: reading, session: session),
            identificationMethod: identificationMethod(session: session, reading: reading),
            modelConfidence: modelConfidence(result: result)
        )

        let technical = technicalGroups(reading: reading, result: result)
        let methodology = methodologyBlock(result: result)
        let quality = dataQualityItems(result: result, reading: reading)
        let overall = ProtocolReportDocument.OverallAssessment(
            verdictLabel: result.verdict.label,
            // Kein Werkzeugname (z. B. „SHU-Tuning“): der Bericht benennt bewusst kein Tuning-Werkzeug.
            scoreNote: "Seriennähe \(result.score)/100 (hoch = unauffällig)",
            narrative: overallNarrative(result: result, findings: findingBlocks),
            findingIds: findingBlocks.map(\.findingId),
            disclaimer: result.disclaimer
        )
        let integrity = ProtocolReportDocument.IntegrityBlock(
            investigationId: session.protocolNumber,
            reportCreatedAt: Date(),
            appVersion: ProtocolPDF.appVersion,
            parserVersion: ProtocolReportDocument.parserVersion,
            catalogVersion: result.evidence.catalogVersion,
            sha256Evidence: reading.evidenceSha256.flatMap { $0.isEmpty ? nil : $0 },
            sha256Fingerprint: {
                let d = result.evidence.fingerprint.digestSHA256
                return d.isEmpty ? nil : d
            }(),
            rawDataReferences: rawReferences(reading: reading, result: result)
        )

        return ProtocolReportDocument(
            schemaVersion: ProtocolReportDocument.schemaVersion,
            overview: overview,
            identification: identification,
            technicalGroups: technical,
            findings: findingBlocks,
            methodology: methodology,
            dataQuality: quality,
            overall: overall,
            integrity: integrity
        )
    }

    // MARK: - Helpers

    private static func limitationHints(result: IntegrityResult) -> [String] {
        var hints = result.evidence.warnings
        if result.reading.rawRegisters.isEmpty {
            hints.append("Keine Rohdatenregister in dieser Auslese.")
        }
        if result.evidence.justifyingMarkers.isEmpty {
            hints.append("Keine urteilsrelevanten Auffälligkeiten dokumentiert.")
        }
        hints.append("Schreibgeschützte BLE-Auslese — keine Änderung am Fahrzeug.")
        return Array(hints.prefix(6))
    }

    private static func manufacturerLabel(for profile: ScooterProfile) -> String {
        switch profile.family {
        case .xiaomiClassic, .xiaomiRecent:
            return "Xiaomi"
        default:
            return "Segway-Ninebot"
        }
    }

    private static func identificationRows(reading: IntegrityReading, session: CheckSession) -> [ProtocolReportDocument.KeyValue] {
        var rows: [ProtocolReportDocument.KeyValue] = []
        if let sn = reading.serialDisplay, !sn.isEmpty {
            let key = ComponentSerialCheck.displaySerialFromRegister(reading)
                ? "Seriennummer"
                : "Seriennummer (Bluetooth-Name)"
            rows.append(.init(key: key, value: sn, kind: "measured"))
        }
        // Boards ohne lesbare SN liefern nur Hex-Bytes: als Kennung (Rohwert) gruppiert zeigen,
        // nicht als „Seriennummer“.
        func boardRow(_ board: String, _ value: String?) {
            guard let v = value?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else { return }
            if ComponentSerialCheck.isRawHexIdentifier(v) {
                rows.append(.init(
                    key: "\(board)-Kennung (Rohwert)",
                    value: ComponentSerialCheck.groupedHex(v),
                    kind: "measured"
                ))
            } else {
                rows.append(.init(key: "\(board)-Seriennummer", value: v, kind: "measured"))
            }
        }
        boardRow("VCU", reading.serialVcu)
        boardRow("MCU", reading.serialMcu)
        boardRow("BLE", reading.serialBle)
        boardRow("BMS", reading.serialBms)
        if !session.subject.isEmpty, let line = session.subject.summaryLine {
            rows.append(.init(key: "Zuordnung (optional)", value: line, kind: "metadata"))
        }
        return rows
    }

    private static func identificationMethod(session: CheckSession, reading: IntegrityReading) -> String {
        var parts = ["BLE-GATT (schreibgeschützt)"]
        if let stack = reading.bleStack, !stack.isEmpty {
            parts.append("Stack \(stack)")
        }
        if session.subject.summaryLine != nil { parts.append("optionale manuelle Zuordnung") }
        return parts.joined(separator: " · ")
    }

    private static func firmwareRowValue(_ fact: MeasuredFact) -> String {
        switch fact.id {
        case "fw.analysis":
            return "\(fact.bewertung) · \(fact.auslesewert)"
        case "fw.custom.diff":
            return fact.bewertung
        case "fw.app.custom":
            return "\(fact.auslesewert) · \(fact.bewertung)"
        default:
            return fact.auslesewert == "—" ? fact.bewertung : "\(fact.auslesewert) (Soll: \(fact.sollwert))"
        }
    }

    /// Wie sicher das Modell bestimmt ist — aus SN-Präfix und Steuergeräte-Antworten, nicht aus der
    /// Tuning-Methoden-Zuordnung (`trackMatch`), die hier bis Build 914 fälschlich stand.
    static func modelConfidence(result: IntegrityResult) -> String {
        let reading = result.reading
        let family = result.profile.family
        let snFamily = [reading.serialDisplay, reading.serialVcu, reading.serialMcu]
            .lazy
            .compactMap { BleModelHint.recognize(bleName: nil, serial: $0)?.profile.family }
            .first
        let boardsAnswered = !reading.liveBoards.isEmpty || !reading.rawRegisters.isEmpty
        switch (snFamily, boardsAnswered) {
        case (let fam?, true) where fam == family:
            return "hoch — SN-Präfix und Steuergeräte-Antworten passen zu \(family.title)"
        case (let fam?, false) where fam == family:
            return "mittel — nur das SN-Präfix passt, keine Steuergeräte-Antworten"
        case (let fam?, _):
            return "niedrig — SN-Präfix deutet auf \(fam.title), Profil ist \(family.title)"
        case (nil, true):
            return "mittel — Steuergeräte antworten, SN-Präfix nicht zuordenbar"
        case (nil, false):
            return "niedrig — weder SN noch Steuergeräte zuordenbar"
        }
    }

    private static func technicalGroups(reading: IntegrityReading, result: IntegrityResult) -> [ProtocolReportDocument.TechnicalGroup] {
        var groups: [ProtocolReportDocument.TechnicalGroup] = []

        var hw: [ProtocolReportDocument.KeyValue] = []
        if !reading.liveBoards.isEmpty {
            hw.append(.init(key: "Live-Boards", value: reading.liveBoards.joined(separator: ", "), kind: "measured"))
        }
        if let gen = reading.protocolGen {
            hw.append(.init(key: "Protokoll-Generation", value: "\(gen)", kind: "measured"))
        }
        if let stack = reading.bleStack, !stack.isEmpty {
            hw.append(.init(key: "BLE-Stack", value: stack, kind: "measured"))
        }
        if !hw.isEmpty { groups.append(.init(title: "Hardware", rows: hw)) }
        if let serials = ComponentSerialCheck.reportGroup(result: result) { groups.append(serials) }
        if let foreign = ForeignControllerCheck.reportGroup(result: result) { groups.append(foreign) }

        var fw: [ProtocolReportDocument.KeyValue] = []
        if let v = reading.fwVcu, !v.isEmpty { fw.append(.init(key: "VCU", value: v, kind: "measured")) }
        if let fb = reading.fwMcuFeedback, !fb.isEmpty, let v = reading.fwMcu, !v.isEmpty, fb != v {
            // F3 Pro: SHU zeigt den Wert von Adresse 0x16/Reg 0x18 als MCU-Firmware (z. B. 1.5.7).
            fw.append(.init(key: "MCU (wie SHU)", value: fb, kind: "measured"))
            fw.append(.init(key: "MCU-Board-Register 0x19", value: "\(v) (Bedeutung nicht belegt)", kind: "measured"))
        } else if let v = reading.fwMcu ?? reading.fwMcuFeedback, !v.isEmpty {
            fw.append(.init(key: "MCU", value: v, kind: "measured"))
        }
        if let v = reading.fwBle, !v.isEmpty { fw.append(.init(key: "BLE", value: v, kind: "measured")) }
        if let v = reading.fwEsc, !v.isEmpty { fw.append(.init(key: "ESC", value: v, kind: "measured")) }
        if let v = reading.fwBms, !v.isEmpty { fw.append(.init(key: "BMS", value: v, kind: "measured")) }
        // Interpreted firmware facts once — skip titles that only restate VCU/MCU/BLE/ESC/BMS versions
        for fact in result.facts where fact.group == .firmware {
            let t = fact.title.lowercased()
            if t.contains("vcu") || t.contains("mcu") || t.contains("ble") || t.contains("esc") || t.contains("bms") {
                continue
            }
            // Bewertung statt Soll zeigen: „(Soll: Alle Module im Serienkatalog)“ las sich wie ein Ergebnis.
            fw.append(.init(key: fact.title, value: firmwareRowValue(fact), kind: "interpreted"))
        }
        if !fw.isEmpty { groups.append(.init(title: "Firmwarestände", rows: fw)) }
        if let battery = BatteryHealthCheck.reportGroup(result: result) { groups.append(battery) }

        var region: [ProtocolReportDocument.KeyValue] = []
        let snRegion = TrackClassifier.serialRegion(for: reading.serialDisplay ?? reading.serialVcu)
        region.append(.init(key: "Ursprüngliche Fahrzeugregion (SN)", value: snRegion.label, kind: "interpreted"))
        region.append(.init(
            key: "Aktive Regionskonfiguration",
            value: "Nicht verifiziert",
            kind: "interpreted"
        ))
        region.append(.init(key: "Markt-/Profilregion", value: result.profile.market.rawValue, kind: "interpreted"))
        region.append(.init(
            key: "Zulässige Geschwindigkeit",
            value: ScooterProfile.speedReference(result.profile),
            kind: "interpreted"
        ))
        if let lim = reading.speedLimitKmh ?? reading.speedMaxKmh {
            region.append(.init(
                key: "Konfigurierte Geschwindigkeit",
                value: String(format: "%.1f km/h", lim),
                kind: "measured"
            ))
        }
        if let custom = reading.fwAppCustom {
            region.append(.init(key: "Custom-App-Flag", value: custom ? "gesetzt" : "nicht gesetzt", kind: "measured"))
        }
        if !region.isEmpty { groups.append(.init(title: "Region und Konfiguration", rows: region)) }
        if let odometer = OdometerPlausibilityCheck.reportGroup(result: result) { groups.append(odometer) }

        var speed: [ProtocolReportDocument.KeyValue] = []
        if let lim = reading.speedLimitKmh {
            speed.append(.init(key: "Geschwindigkeitslimit", value: String(format: "%.1f km/h", lim), kind: "measured"))
        }
        if let peak = reading.peakSpeedKmh {
            speed.append(.init(key: "Peak-Geschwindigkeit", value: String(format: "%.1f km/h", peak), kind: "measured"))
        }
        if let max = reading.speedMaxKmh, reading.speedLimitKmh != max {
            speed.append(.init(key: "Speed-Max", value: String(format: "%.1f km/h", max), kind: "measured"))
        }
        if let km = reading.odometerKm {
            speed.append(.init(key: "Kilometerstand", value: String(format: "%.1f km", km), kind: "measured"))
        }
        if !speed.isEmpty { groups.append(.init(title: "Geschwindigkeitsparameter", rows: speed)) }

        var modes: [ProtocolReportDocument.KeyValue] = []
        if let gear = reading.gearMode {
            modes.append(.init(key: "Fahrmodus", value: "\(gear)", kind: "measured"))
        }
        if let gearMax = reading.gearMax {
            modes.append(.init(key: "Max-Modus", value: "\(gearMax)", kind: "measured"))
        }
        if let panic = reading.panicModeActive {
            modes.append(.init(key: "Panic-Mode", value: panic ? "aktiv" : "inaktiv", kind: "measured"))
        }
        for fact in result.facts where fact.group == .gear {
            modes.append(.init(key: fact.title, value: fact.auslesewert, kind: "interpreted"))
        }
        if !modes.isEmpty { groups.append(.init(title: "Betriebsmodi", rows: modes)) }
        if let errors = ErrorCodeCatalog.reportGroup(result: result) { groups.append(errors) }

        return groups
    }

    private static func methodologyBlock(result: IntegrityResult) -> ProtocolReportDocument.Methodology {
        var steps = [
            "Schreibgeschützte BLE-Verbindung",
            "Register-/Kennwertauslese gemäß Profil \(result.profile.label)",
            "Bewertung über EvidenceEngine (Katalog v\(result.evidence.catalogVersion))"
        ]
        if result.unlockRescan != nil {
            steps.append("Unlock-Rescan der Höchstgeschwindigkeiten (falls ausgelöst)")
        }
        if result.evidence.powerCycle != nil {
            steps.append("Power-Cycle-Vergleich (falls vorhanden)")
        }
        var rawKinds: [String] = []
        if !result.reading.rawRegisters.isEmpty {
            rawKinds.append("Rohdatenregister (\(result.reading.rawRegisters.count))")
        }
        if result.reading.evidenceSha256 != nil {
            rawKinds.append("Evidence-SHA-256")
        }
        if rawKinds.isEmpty { rawKinds.append("Keine Rohdatenregister in dieser Session") }

        return ProtocolReportDocument.Methodology(
            interface: "Bluetooth Low Energy (GATT), schreibgeschützt",
            stepsPerformed: steps,
            rawDataKinds: rawKinds,
            parsersAndReferences: [
                "EvidenceCatalog v\(result.evidence.catalogVersion)",
                ProtocolReportDocument.parserVersion,
                "Profil \(result.profile.rawValue)"
            ],
            limits: [
                "Nur ausgelesene Werte — keine Flash-Manipulation durch die App.",
                "Heuristische Marker sind indikativ, nicht beweisend.",
                "Nicht durchgeführte Verfahren werden nicht als durchgeführt dargestellt."
            ]
        )
    }

    private static func dataQualityItems(result: IntegrityResult, reading: IntegrityReading) -> [ProtocolReportDocument.DataQualityItem] {
        var items: [ProtocolReportDocument.DataQualityItem] = []
        if reading.rawRegisters.isEmpty {
            items.append(.init(
                topic: "Rohdatenregister",
                status: .notAvailable,
                detail: "In dieser Auslese wurden keine Registerinhalte gespeichert."
            ))
        }
        if !result.evidence.unknownRegisters.isEmpty {
            items.append(.init(
                topic: "Unbekannte Register",
                status: .notVerified,
                detail: "\(result.evidence.unknownRegisters.count) Register ohne Parser-Zuordnung."
            ))
        }
        for w in result.evidence.warnings.prefix(8) {
            items.append(.init(topic: "Warnung", status: .notVerified, detail: w))
        }
        for issue in result.evidence.crossBoardIssues.prefix(5) {
            items.append(.init(
                topic: "Cross-Board",
                status: .contradictory,
                detail: "\(issue.title): \(issue.detail)"
            ))
        }
        // Fields commonly missing
        if reading.fwVcu == nil && reading.fwMcu == nil && reading.fwBle == nil {
            items.append(.init(
                topic: "Firmwarestände",
                status: .notRead,
                detail: "Keine Firmwareversionen ausgelesen."
            ))
        }
        if reading.serialDisplay == nil || reading.serialDisplay?.isEmpty == true {
            items.append(.init(
                topic: "Seriennummer",
                status: .notAvailable,
                detail: "Seriennummer nicht verfügbar."
            ))
        }
        if items.isEmpty {
            items.append(.init(
                topic: "Gesamtdatenlage",
                status: .available,
                detail: "Keine besonderen Datenqualitätsprobleme dokumentiert."
            ))
        }
        return items
    }

    private static func overallNarrative(
        result: IntegrityResult,
        findings: [ProtocolReportDocument.FindingBlock]
    ) -> String {
        if findings.isEmpty {
            return "Auf Grundlage der dokumentierten Auslese ergeben sich keine urteilsrelevanten Auffälligkeiten. Die technische Gesamtbewertung entspricht „\(result.verdict.label)“."
        }
        let ids = findings.map(\.findingId).joined(separator: ", ")
        return "Die Gesamtbewertung „\(result.verdict.label)“ stützt sich auf die dokumentierten Befunde \(ids). Einzelheiten und Grenzen stehen in Abschnitt 4; eine erneute Auflistung der Fahrzeugdaten erfolgt hier nicht."
    }

    private static func rawReferences(reading: IntegrityReading, result: IntegrityResult) -> [String] {
        var refs: [String] = []
        if !reading.rawRegisters.isEmpty {
            refs.append("Rohdaten-PDF: Register mit Inhalt (\(ProtocolPDF.registersWithContent(from: reading).count) Einträge)")
        }
        if let sha = reading.evidenceSha256, !sha.isEmpty {
            refs.append("evidenceSha256: \(sha)")
        }
        let fp = result.evidence.fingerprint.digestSHA256
        if !fp.isEmpty {
            refs.append("fingerprint.digestSHA256: \(fp)")
        }
        refs.append("JSON-Export: gleiche IntegrityResult-Grundlage (schema \(ProtocolReportDocument.schemaVersion))")
        return refs
    }
}

extension KnowledgeSource {
    var reportEvidenceTier: ReportEvidenceTier {
        ReportEvidenceTier.from(source: self, classification: .info)
    }
}
