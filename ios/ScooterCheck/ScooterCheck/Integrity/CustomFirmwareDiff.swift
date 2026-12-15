import Foundation

/// Erkennt Custom-/Mod-Firmware und listet messbare Abweichungen zur Hersteller-Serie.
/// Kein Binary-Diff der Firmware-Images — nur Versionsregister und auslesbare Parameter.
enum CustomFirmwareDiff {

    enum DetectionLevel: String, Sendable {
        case none
        case suspected
        case confirmed

        var label: String {
            switch self {
            case .none: return "Keine Custom-Firmware erkannt"
            case .suspected: return "Vermutlich modifiziert / Custom"
            case .confirmed: return "Custom-Firmware erkannt"
            }
        }
    }

    struct DiffItem: Sendable, Equatable {
        let id: String
        let title: String
        let stockValue: String
        let observedValue: String
        let severity: FactStatus
        let explanation: String
    }

    struct Result: Sendable, Equatable {
        /// Nur Firmware-Identität (Katalog/Custom-Kennung) — nicht Geschwindigkeit/SafeLock.
        let level: DetectionLevel
        let reasons: [String]
        let diffs: [DiffItem]
        /// Parameterabweichungen (Speed/Gear/…) ohne FW-Identitätsproblem.
        let parameterSuspect: Bool

        var hasCustomSignals: Bool { level == .confirmed || level == .suspected }
        var severeDiffCount: Int { diffs.filter { $0.severity == .erheblichAbweichend }.count }
        var hasFirmwareCatalogMiss: Bool {
            diffs.contains { $0.id.hasPrefix("diff.fw.") }
                || reasons.contains(where: { $0.localizedCaseInsensitiveContains("nicht im Serienkatalog") })
        }

        var summaryLine: String {
            if diffs.isEmpty {
                return level == .none ? "keine Abweichungen" : reasons.joined(separator: "; ")
            }
            return diffs.map { "\($0.title): \($0.observedValue)≠\($0.stockValue)" }.joined(separator: "; ")
        }
    }

    static func analyze(reading: IntegrityReading, profile: ScooterProfile) -> Result {
        var fwReasons: [String] = []
        var paramReasons: [String] = []
        var diffs: [DiffItem] = []
        var confirmed = false
        var fwSuspected = false
        var parameterSuspect = false

        let fw = StockFirmwareCatalog.analyze(reading: reading, profile: profile)

        // --- Firmware-Kennungen / Katalog ---
        if TrackClassifier.hasCustomFirmware(reading) {
            confirmed = true
            fwReasons.append("Versionsstring mit Custom-/Mod-/SHU-/WEB-Kennung")
        }
        if reading.fwAppCustom == true {
            confirmed = true
            fwReasons.append("Custom-App-Firmware-Flag gesetzt")
        }
        // SHFW-Kennung im Random-Register (wie SHU „Random register: cfw.sh“).
        // Nur die ASCII-Kennung gilt als Nachweis; 0x31-Antwort oder FF-Muster allein nicht.
        if let marker = reading.deepStatus?.shfwMarker,
           marker.lowercased().contains("cfw.sh") {
            confirmed = true
            fwReasons.append("ScooterHacking-Firmware-Kennung „\(marker)“ im Random-Register")
        }
        for component in fw.components {
            guard let version = component.version else { continue }
            switch component.match {
            case .customMarked:
                confirmed = true
                diffs.append(DiffItem(
                    id: "diff.\(component.id)",
                    title: component.title,
                    stockValue: stockHint(for: component),
                    observedValue: version,
                    severity: .erheblichAbweichend,
                    explanation: "Versionskennung weicht vom Hersteller-Muster ab (Custom/Mod/SHU/WEB)."
                ))
            case .notInCatalog:
                fwSuspected = true
                fwReasons.append("\(component.title) nicht im Serienkatalog (\(version))")
                diffs.append(DiffItem(
                    id: "diff.\(component.id)",
                    title: component.title,
                    stockValue: stockHint(for: component),
                    observedValue: version,
                    severity: .abweichend,
                    explanation: "Version nicht in bekannten Serienständen — kann neuere Serie oder Custom sein. Unbekannt ≠ nachgewiesen manipuliert."
                ))
            case .listedStock, .documentedOnly, .unknownComponent:
                break
            }
        }

        // --- Geschwindigkeit vs. Serien-Internlimit (nicht Typzahl allein) ---
        // Parameterabweichungen ≠ Custom-Firmware-Identität.
        let stockCeiling = profile.stockInternalLimitKmh
        let stockText = Format.kmh.format(Optional(stockCeiling))
        let legalText = Format.kmh.format(Optional(profile.ratedMaxKmh))
        appendSpeedDiff(
            id: "diff.speed.limit",
            title: "Geschwindigkeitslimit",
            value: reading.speedLimitKmh,
            ceiling: stockCeiling,
            ceilingText: stockText,
            profile: profile,
            into: &diffs,
            suspected: &parameterSuspect,
            reasons: &paramReasons
        )
        appendSpeedDiff(
            id: "diff.speed.max",
            title: "Maximalgeschwindigkeit (gespeichert)",
            value: reading.speedMaxKmh,
            ceiling: stockCeiling,
            ceilingText: stockText,
            profile: profile,
            into: &diffs,
            suspected: &parameterSuspect,
            reasons: &paramReasons
        )
        appendSpeedDiff(
            id: "diff.speed.peak",
            title: "Trip-Spitzengeschwindigkeit",
            value: reading.peakSpeedKmh,
            ceiling: stockCeiling,
            ceilingText: stockText,
            profile: profile,
            into: &diffs,
            suspected: &parameterSuspect,
            reasons: &paramReasons
        )
        if let ratedObs = reading.speedRatedKmh, ratedObs > profile.ratedMaxKmh + 1 {
            parameterSuspect = true
            paramReasons.append("Rated-Speed über Typ (\(Format.kmh.format(Optional(ratedObs))))")
            diffs.append(DiffItem(
                id: "diff.speed.rated",
                title: "Nenngeschwindigkeit",
                stockValue: legalText,
                observedValue: Format.kmh.format(Optional(ratedObs)),
                severity: ratedObs >= profile.tuningClearKmh ? .erheblichAbweichend : .abweichend,
                explanation: "Werkseitige Nenngeschwindigkeit laut Soll-Profil."
            ))
        }

        // --- Leistungsstufen ---
        if let gear = reading.gearMax, gear > profile.stockMaxGear {
            parameterSuspect = true
            paramReasons.append("Zusätzliche Leistungsstufen freigeschaltet (max \(gear))")
            diffs.append(DiffItem(
                id: "diff.gear.max",
                title: "Maximale Freigabe",
                stockValue: "\(profile.stockMaxGear) (Serie \(profile.shortLabel))",
                observedValue: "\(gear)",
                severity: .abweichend,
                explanation: "Zusätzliche Stufen in der Elektronik — nicht dasselbe wie Eco/Normal/Sport."
            ))
        }

        // --- Region (SN-Präfix = ursprüngliche Fahrzeugregion, nicht aktiver Regioncode) ---
        let region = TrackClassifier.serialRegion(for: reading.serialDisplay ?? reading.serialVcu)
        if region == .us && profile.market == .de20 {
            parameterSuspect = true
            paramReasons.append("US-Region-SN auf DE-Sollprofil")
            diffs.append(DiffItem(
                id: "diff.region",
                title: "SN-Region (ursprünglich)",
                stockValue: "DE (1CGB…)",
                observedValue: "US (\(reading.serialDisplay ?? reading.serialVcu ?? "—"))",
                severity: .erheblichAbweichend,
                explanation: "SN-Präfix weicht vom DE-Marktprofil ab. Das ist die ursprüngliche Fahrzeugregion — kein ausgelesener aktiver Regioncode."
            ))
        } else if profile.market == .us37, region != .us, region != .unknown {
            parameterSuspect = true
            paramReasons.append("Nicht-US-Region-SN auf US-Sollprofil")
            diffs.append(DiffItem(
                id: "diff.region",
                title: "SN-Region (ursprünglich)",
                stockValue: "US (1CGC…)",
                observedValue: "\(region.label) (\(reading.serialDisplay ?? reading.serialVcu ?? "—"))",
                severity: .abweichend,
                explanation: "US-Max-G3-Profil erwartet SN-Präfix 1CGC."
            ))
        }

        // --- Soft-Unlock: Peak/Session — nicht allein gespeichertes Limit (Doppelzählung) ---
        let threshold = SoftUnlockSettings.thresholdKmhSnapshot()
        let unlockPeak = reading.peakSpeedKmh
        let tempoFromPeak = (unlockPeak ?? 0) >= threshold
        if tempoFromPeak {
            let evidenceKmh = unlockPeak ?? 0
            parameterSuspect = true
            paramReasons.append("Tempo-Unlock Trip-Peak \(Format.kmh.format(unlockPeak))")
            diffs.append(DiffItem(
                id: "diff.softunlock",
                title: "Soft-Unlock (Tempo / Peak)",
                stockValue: "≤ \(Format.kmh.format(Optional(profile.stockInternalLimitKmh)))",
                observedValue: "Trip-Peak \(Format.kmh.format(unlockPeak))",
                severity: evidenceKmh >= profile.tuningClearKmh ? .erheblichAbweichend : .abweichend,
                explanation: "Peak über Schwelle — unabhängig vom gespeicherten Limit bewertet (keine Doppelzählung)."
            ))
        }

        // --- SafeLock ---
        if reading.safeLockActive == false {
            parameterSuspect = true
            paramReasons.append("SafeLock inaktiv")
            diffs.append(DiffItem(
                id: "diff.safelock",
                title: "SafeLock",
                stockValue: "aktiv",
                observedValue: "inaktiv",
                severity: .abweichend,
                explanation: "SafeLock ist im Serienzustand typischerweise gesetzt — kein Firmware-Identitätsbeweis."
            ))
        }

        // Deduplicate diffs by id (keep highest severity)
        var byId: [String: DiffItem] = [:]
        for item in diffs {
            if let existing = byId[item.id] {
                let order: [FactStatus: Int] = [
                    .nichtFeststellbar: 0, .regelkonform: 1, .abweichend: 2, .erheblichAbweichend: 3
                ]
                if (order[item.severity] ?? 0) >= (order[existing.severity] ?? 0) {
                    byId[item.id] = item
                }
            } else {
                byId[item.id] = item
            }
        }
        let uniqueDiffs = byId.values.sorted { $0.id < $1.id }
        let allReasons = uniqueReasons(fwReasons + paramReasons)

        // Firmware-Level nur aus FW-Signalen — Speed/SafeLock heben level nicht auf „suspected“.
        if confirmed {
            return Result(
                level: .confirmed,
                reasons: allReasons,
                diffs: uniqueDiffs,
                parameterSuspect: parameterSuspect
            )
        }
        if fwSuspected {
            return Result(
                level: .suspected,
                reasons: allReasons,
                diffs: uniqueDiffs,
                parameterSuspect: parameterSuspect
            )
        }
        return Result(
            level: .none,
            reasons: allReasons,
            diffs: uniqueDiffs,
            parameterSuspect: parameterSuspect
        )
    }

    // MARK: - Helpers

    private static func stockHint(for component: StockFirmwareCatalog.ComponentResult) -> String {
        guard let listed = component.listed, !listed.isEmpty else {
            return "Hersteller-Serie"
        }
        let sample = listed.sorted().prefix(3).joined(separator: "/")
        return listed.count > 3 ? "\(sample)/…" : sample
    }

    private static func appendSpeedDiff(
        id: String,
        title: String,
        value: Double?,
        ceiling: Double,
        ceilingText: String,
        profile: ScooterProfile,
        into diffs: inout [DiffItem],
        suspected: inout Bool,
        reasons: inout [String]
    ) {
        guard let value, value > ceiling + 1 else { return }
        suspected = true
        let clear = value >= profile.tuningClearKmh
        reasons.append("\(title) \(Format.kmh.format(Optional(value))) > Serie \(ceilingText)")
        diffs.append(DiffItem(
            id: id,
            title: title,
            stockValue: ceilingText,
            observedValue: Format.kmh.format(Optional(value)),
            severity: clear ? .erheblichAbweichend : .abweichend,
            explanation: "Werkseitige Höchstgeschwindigkeit laut Soll-Profil (\(profile.shortLabel))."
        ))
    }

    private static func uniqueReasons(_ reasons: [String]) -> [String] {
        var seen = Set<String>()
        return reasons.filter { seen.insert($0).inserted }
    }

    // MARK: - Facts for Analyzer / PDF

    static func buildFacts(reading: IntegrityReading, profile: ScooterProfile) -> [MeasuredFact] {
        let result = analyze(reading: reading, profile: profile)
        var facts: [MeasuredFact] = []

        let detectStatus: FactStatus = {
            switch result.level {
            case .none:
                let anyFw = reading.fwMcu != nil || reading.fwVcu != nil || reading.fwBle != nil
                return anyFw ? .regelkonform : .nichtFeststellbar
            case .suspected: return .abweichend
            case .confirmed: return .erheblichAbweichend
            }
        }()

        let detectAuslese: String = {
            if result.level != .none {
                return result.reasons.isEmpty
                    ? result.level.label
                    : result.reasons.prefix(3).joined(separator: "; ")
            }
            if result.parameterSuspect {
                return "keine Custom-FW; Parameterabweichung separat"
            }
            return "nicht erkannt"
        }()
        facts.append(MeasuredFact(
            id: "fw.custom.detect",
            group: .firmware,
            title: "Custom-Firmware-Erkennung",
            auslesewert: detectAuslese,
            sollwert: "Hersteller-Serie / keine Custom-Kennung",
            status: detectStatus,
            bewertung: result.level.label,
            erlaeuterung: """
            Firmware-Identität über Versionskennungen und Serienkatalog. \
            Geschwindigkeits-/SafeLock-Abweichungen werden getrennt bewertet und gelten nicht als Custom-Firmware.
            """,
            raw: "level=\(result.level.rawValue);param=\(result.parameterSuspect);reasons=\(result.reasons.joined(separator: "|"))"
        ))

        facts.append(MeasuredFact(
            id: "fw.custom.diff",
            group: .firmware,
            title: "Abweichungen zur Hersteller-Serie",
            auslesewert: result.diffs.isEmpty ? "—" : "\(result.diffs.count) Abweichung(en)",
            sollwert: "keine",
            status: {
                if result.diffs.isEmpty {
                    return result.level == .none ? .regelkonform : .nichtFeststellbar
                }
                return result.severeDiffCount > 0 ? .erheblichAbweichend : .abweichend
            }(),
            bewertung: result.diffs.isEmpty
                ? "Keine messbaren Abweichungen"
                : result.summaryLine,
            erlaeuterung: "Gegenüberstellung ausgelesener Werte mit dem Soll-Profil der Hersteller-Serie (Limits, Gänge, Region, Firmware-Versionen).",
            raw: result.summaryLine
        ))

        // Speed-/Gang-Diffs weglassen — stehen schon als speed.*/gear.* Messwerte.
        // Hier nur Firmware-/Region-/Custom-Kennungen, die Analyzer nicht doppelt führt.
        for item in result.diffs where !isRedundantWithAnalyzerFacts(item.id) {
            facts.append(MeasuredFact(
                id: item.id,
                group: .firmware,
                title: "Diff: \(item.title)",
                auslesewert: item.observedValue,
                sollwert: item.stockValue,
                status: item.severity,
                bewertung: "\(item.observedValue) statt \(item.stockValue)",
                erlaeuterung: item.explanation,
                raw: "stock=\(item.stockValue)|obs=\(item.observedValue)"
            ))
        }

        return facts
    }

    private static func isRedundantWithAnalyzerFacts(_ id: String) -> Bool {
        id.hasPrefix("diff.speed.") || id.hasPrefix("diff.gear.")
    }
}
