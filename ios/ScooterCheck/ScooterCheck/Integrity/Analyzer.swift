import Foundation
import CryptoKit

// MARK: - Integrity Analyzer

enum IntegrityAnalyzer {

    // MARK: - Public API

    static func analyze(
        reading: IntegrityReading,
        profile: ScooterProfile,
        sessionId: UUID = UUID(),
        priorUnlock: PriorUnlockEvidence? = nil,
        priorReading: IntegrityReading? = nil,
        priorProtocolNumber: String? = nil,
        powerCycle: PowerCycleReport? = nil,
        unlockRescan: UnlockRescanReport? = nil
    ) -> IntegrityResult {
        var reading = reading
        backfillStartSpeedFromRawRegisters(&reading)
        normalizeSpeedUnlockFlag(&reading)

        let trackMatch = TrackClassifier.classify(reading: reading, profile: profile)
        let evidence = EvidenceEngine.evaluate(
            reading: reading,
            profile: profile,
            priorUnlock: priorUnlock,
            priorReading: priorReading,
            priorProtocolNumber: priorProtocolNumber,
            powerCycle: powerCycle
        )

        var facts: [MeasuredFact] = []

        facts += buildSerialFacts(reading: reading, profile: profile)
        facts += ComponentSerialCheck.buildFacts(reading: reading, prior: priorReading, priorProtocolNumber: priorProtocolNumber)
        facts += buildSpeedFacts(reading: reading, profile: profile)
        facts += buildFirmwareFacts(reading: reading, profile: profile)
        facts += FirmwareAgeCheck.buildFacts(reading: reading, profile: profile)
        facts += buildConfigRegisterFacts(reading: reading, profile: profile)
        facts += CustomFirmwareDiff.buildFacts(reading: reading, profile: profile)
        facts += buildOdometerFacts(reading: reading)
        facts += buildBatteryFacts(reading: reading)
        facts += BatteryHealthCheck.buildFacts(reading: reading)
        facts += buildTemperatureFacts(reading: reading)
        facts += buildErrorFacts(reading: reading)
        facts += ErrorCodeCatalog.buildFacts(reading: reading)
        facts += buildFlagFacts(reading: reading, profile: profile, priorUnlock: priorUnlock)
        if let unlockRescan {
            facts += buildUnlockRescanFacts(unlockRescan)
        }
        facts += buildGearFacts(reading: reading, profile: profile)
        facts += buildProtocolFacts(reading: reading)
        facts += buildIntegrityFacts(reading: reading)
        facts += buildBoardFacts(reading: reading)
        facts += ForeignControllerCheck.buildFacts(reading: reading)
        facts += buildHistoryFacts(reading: reading)
        facts += OdometerPlausibilityCheck.buildFacts(reading: reading, prior: priorReading, priorProtocolNumber: priorProtocolNumber)
        facts += buildPhysicalFacts(reading: reading)
        // Nur Engine-Ausgabe — keine Neubewertung in Analyzer/UI.
        facts += EvidenceEngine.buildFacts(evidence, reading: reading, profile: profile)
        facts = enrichFactsWithRawCitations(facts, reading: reading, profile: profile)

        var findings = buildFindings(facts: facts, trackMatch: trackMatch)
        findings += evidenceFindings(evidence)

        return IntegrityResult(
            sessionId: sessionId,
            profile: profile,
            reading: reading,
            facts: facts,
            findings: findings,
            trackMatch: trackMatch,
            score: evidence.score,
            verdict: evidence.verdict,
            evidence: evidence,
            unlockRescan: unlockRescan
        )
    }

    // MARK: - Demo Data

    enum DemoKind: String, CaseIterable {
        case stock
        case webapp
        case shu
        case shuDump = "shu_dump"
    }

    static func fillDemo(_ kind: DemoKind, profile: ScooterProfile = .zt3ProD) -> IntegrityReading {
        var reading = IntegrityReading()
        let stockSN = (profile.stockSerialHints.first ?? "SN") + "FACTORY001"

        switch kind {
        case .stock:
            reading.serialDisplay = stockSN
            reading.serialExpected = stockSN
            reading.serialMcu = stockSN
            reading.serialBle = stockSN
            reading.serialBms = stockSN
            reading.serialVcu = stockSN
            reading.speedCurrentKmh = 0
            reading.speedMaxKmh = profile.ratedMaxKmh
            reading.speedRatedKmh = profile.ratedMaxKmh
            reading.speedLimitKmh = profile.ratedMaxKmh
            reading.peakSpeedKmh = profile.ratedMaxKmh - 1
            reading.odometerKm = 342.5
            reading.tripKm = 0
            reading.remainKm = 18.2
            reading.rideTimeMinutes = 0
            reading.totalRideTimeMinutes = 1240
            reading.chargeCycles = 47
            reading.fwMcu = "1.2.8_DE"
            reading.fwBle = "1.1.4"
            reading.fwBms = "1.0.3"
            reading.fwVcu = "1.2.1"
            reading.fwEsc = "1.2.8_DE"
            reading.fwAppCustom = false
            reading.batteryPercent = 78
            reading.batteryVoltage = 41.2
            reading.batteryCurrent = 0
            reading.batteryHealth = 96
            reading.batteryTempC = 24.0
            reading.mcuTempC = 28.0
            reading.motorTempC = 26.0
            reading.errorCode = "0"
            reading.alarmCode = "0"
            reading.errorActive = false
            reading.peakPowerW = 400
            reading.panicModeActive = false
            reading.hiddenTuningDetected = false
            reading.safeLockActive = true
            reading.unboundRebound = false
            reading.gearMode = 1
            reading.gearMax = 1
            reading.protocolGen = 1
            reading.liveBoards = ["MCU", "BMS"]
            reading.physicalMarks = []
            reading.rawRegisters = demoStockRegisters()
            reading.evidenceSha256 = sha256Hex(of: "stock-demo-\(stockSN)")

        case .webapp:
            reading.serialDisplay = stockSN
            reading.serialExpected = "N4GSD9999YYYYYY"
            reading.serialMcu = stockSN
            reading.serialBle = stockSN
            reading.serialBms = stockSN
            reading.serialVcu = stockSN
            reading.speedLimitKmh = profile.tuningClearKmh
            reading.speedMaxKmh = profile.tuningClearKmh + 2
            reading.speedRatedKmh = profile.ratedMaxKmh
            reading.peakSpeedKmh = profile.tuningClearKmh + 1
            reading.odometerKm = 890.0
            reading.tripKm = 5.2
            reading.remainKm = 22.0
            reading.totalRideTimeMinutes = 3200
            reading.chargeCycles = 112
            reading.fwMcu = "1.2.8-WEB-MOD"
            reading.fwBle = "1.1.4"
            reading.fwBms = "1.0.3"
            reading.fwVcu = "1.2.1-CUSTOM"
            reading.fwAppCustom = true
            reading.batteryPercent = 65
            reading.batteryVoltage = 40.8
            reading.batteryHealth = 91
            reading.safeLockActive = false
            reading.panicModeActive = false
            reading.hiddenTuningDetected = false
            reading.unboundRebound = false
            reading.gearMode = 3
            reading.gearMax = 3
            reading.protocolGen = 1
            reading.liveBoards = ["MCU", "BMS", "VCU"]
            reading.rawRegisters = demoWebappRegisters()
            reading.evidenceSha256 = sha256Hex(of: "webapp-demo-\(stockSN)")

        case .shu:
            reading.serialDisplay = stockSN
            reading.serialExpected = stockSN
            reading.serialMcu = "N4GSU2301ZZZZZZ"
            reading.serialBle = stockSN
            reading.serialBms = stockSN
            reading.serialVcu = stockSN
            reading.speedLimitKmh = profile.tuningClearKmh + 5
            reading.speedMaxKmh = profile.tuningClearKmh + 8
            reading.peakSpeedKmh = profile.tuningClearKmh + 7
            reading.fwMcu = "1.2.8-SHU-PATCH"
            reading.fwVcu = "1.2.1-SHU"
            reading.fwAppCustom = true
            reading.panicModeActive = true
            reading.hiddenTuningDetected = true
            reading.unboundRebound = true
            reading.safeLockActive = false
            reading.gearMode = 5
            reading.gearMax = 5
            reading.protocolGen = 2
            reading.liveBoards = ["MCU", "BMS", "VCU", "ESC"]
            reading.rawRegisters = demoShuRegisters()
            reading.evidenceSha256 = sha256Hex(of: "shu-demo-\(stockSN)")

        case .shuDump:
            reading = fillDemo(.shu, profile: profile)
            reading.protocolGen = 3
            reading.liveBoards = ["MCU", "BMS", "VCU", "ESC", "BLE", "DISPLAY"]
            reading.rawRegisters = demoShuDumpRegisters()
            reading.odometerKm = 1520.8
            reading.totalRideTimeMinutes = 8900
            reading.evidenceSha256 = sha256Hex(of: reading.rawRegisters.map(\.valueHex).joined())
        }

        return reading
    }

    static func demoResult(_ kind: DemoKind, profile: ScooterProfile = .zt3ProD) -> IntegrityResult {
        let reading = fillDemo(kind, profile: profile)
        return analyze(reading: reading, profile: profile)
    }

    // MARK: - Fact Builders

    /// Soft-Unlock-Flag nur aus Tempo-Limit ableiten (nicht aus Gängen).
    private static func normalizeSpeedUnlockFlag(_ reading: inout IntegrityReading) {
        guard SoftUnlockSettings.isEnabledSnapshot() else { return }
        let threshold = SoftUnlockSettings.thresholdKmhSnapshot()
        let lim = reading.speedLimitKmh ?? reading.speedMaxKmh ?? 0
        let peak = reading.peakSpeedKmh ?? 0
        if lim >= threshold || peak >= threshold {
            reading.hiddenTuningDetected = true
        } else if reading.hiddenTuningDetected == nil {
            reading.hiddenTuningDetected = false
        }
    }

    /// Zero Start auch aus Rohregistern nachziehen (ältere Dumps / Builds ohne startSpeedKmh).
    static func backfillStartSpeedFromRawRegisters(_ reading: inout IntegrityReading) {
        guard reading.startSpeedKmh == nil else { return }
        guard let raw = reading.rawRegisters.last(where: { $0.name == "vcu_g3_startspd" }) else { return }
        if let decoded = raw.valueDecoded {
            let digits = decoded
                .replacingOccurrences(of: ",", with: ".")
                .split(whereSeparator: { !$0.isNumber && $0 != "." && $0 != "-" })
                .first
                .flatMap { Double($0) }
            if let kmh = digits, kmh >= 0, kmh <= 40 {
                reading.startSpeedKmh = kmh
                return
            }
        }
        // Fallback: wire-order Hex → LE u16 (z. B. "0000", "0500").
        let hex = raw.valueHex
            .replacingOccurrences(of: "0x", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: " ", with: "")
        guard hex.count == 4, let lo = UInt8(hex.prefix(2), radix: 16),
              let hi = UInt8(hex.suffix(2), radix: 16) else { return }
        let u = UInt16(lo) | (UInt16(hi) << 8)
        let kmh = u <= 120 ? RegisterScale.kmhWhole(u) : RegisterScale.kmh(u)
        if kmh >= 0, kmh <= 40 {
            reading.startSpeedKmh = kmh
        }
    }

    private static func buildSerialFacts(reading: IntegrityReading, profile: ScooterProfile) -> [MeasuredFact] {
        var facts: [MeasuredFact] = []
        let sollSN = reading.serialExpected ?? profile.stockSerialHints.first ?? "—"

        facts.append(MeasuredFact(
            id: "serial.display",
            group: .serial,
            title: "Angezeigte Seriennummer",
            auslesewert: reading.serialDisplay ?? "—",
            sollwert: sollSN,
            status: serialStatus(reading.serialDisplay, expected: reading.serialExpected, profile: profile),
            bewertung: serialBewertung(reading.serialDisplay, expected: reading.serialExpected),
            erlaeuterung: "Die im Display bzw. App sichtbare Seriennummer.",
            raw: reading.serialDisplay
        ))

        facts.append(MeasuredFact(
            id: "serial.mcu",
            group: .serial,
            title: "MCU-Seriennummer",
            auslesewert: reading.serialMcu ?? "—",
            sollwert: TrackClassifier.looksLikeModuleSerial(reading.serialMcu)
                ? "eigene Board-ID (Max G3)"
                : (reading.serialDisplay ?? sollSN),
            status: {
                if reading.serialMcu == nil { return .nichtFeststellbar }
                if TrackClassifier.looksLikeModuleSerial(reading.serialMcu) { return .regelkonform }
                return TrackClassifier.mcuSerialMismatch(reading: reading) ? .erheblichAbweichend : .regelkonform
            }(),
            bewertung: {
                if reading.serialMcu == nil { return "Nicht auslesbar" }
                if TrackClassifier.looksLikeModuleSerial(reading.serialMcu) {
                    return "MCU-Hardware-ID (kein Fahrzeug-SN)"
                }
                return TrackClassifier.mcuSerialMismatch(reading: reading)
                    ? "MCU-SN weicht von Fahrzeug-SN ab"
                    : "MCU-SN konsistent"
            }(),
            erlaeuterung: "Direkt aus dem Motorsteuergerät (MCU) ausgelesene Seriennummer. Auf Max G3 ist das oft eine eigene Board-ID (z. B. Z07…).",
            raw: reading.serialMcu
        ))

        let region = TrackClassifier.serialRegion(for: reading.serialDisplay ?? reading.serialVcu)
        let foreignUS = region == .us
        let expectedRegion: String = {
            switch (profile.family, profile.market) {
            case (.ninebotF3, .de20): return "DE (1EFH… / 1EFC…)"
            case (.ninebotF3, .eu25): return "EU (1EF… / F3E)"
            case (.ninebotF3, .us37): return "US"
            case (.gt3, .de20): return "DE (GT3 / SuperScooter)"
            case (.gt3, .eu25): return "EU (GT3 / SuperScooter)"
            case (.gt3, .us37): return "US (GT3)"
            case (_, .de20): return "DE (1CGB…)"
            case (_, .eu25): return "EU (1CGE…)"
            case (_, .us37): return "US (1CGC…)"
            }
        }()
        let regionStatus: FactStatus = {
            if region == .unknown { return .nichtFeststellbar }
            switch profile.market {
            case .de20:
                return foreignUS ? .erheblichAbweichend : .regelkonform
            case .us37:
                return region == .us ? .regelkonform : .abweichend
            case .eu25:
                return foreignUS ? .abweichend : .regelkonform
            }
        }()
        let regionAssessment: String = {
            if region == .unknown {
                return "Nicht feststellbar"
            }
            switch (profile.market, region) {
            case (.de20, .us):
                return "US-SN-Präfix (1CGC) bei DE-Sollprofil — Region-Unlock prüfen"
            case (.us37, .us):
                return "US-SN-Präfix passend zum Max-G3-US-Profil"
            case (.us37, _):
                return "SN-Region \(region.label) weicht vom US-Sollprofil ab"
            default:
                return regionStatus == .regelkonform
                    ? "Ursprüngliche Fahrzeugregion (SN) zuordenbar"
                    : region.label
            }
        }()
        // A) Ursprüngliche Region = SN-Präfix (LIVE SN, VALIDIERTE REFERENZ Präfix→Markt).
        // Nicht als aktive Regionskonfiguration darstellen.
        facts.append(MeasuredFact(
            id: "serial.region",
            group: .serial,
            title: "Ursprüngliche Fahrzeugregion (SN)",
            auslesewert: region.label,
            sollwert: expectedRegion,
            status: regionStatus,
            bewertung: regionAssessment,
            erlaeuterung: """
            Abgeleitet aus dem SN-Präfix (Max G3: 1CGB=DE, 1CGE=EU, 1CGC=US; F3 Pro: 1EFH…/1EFC… → DE-Default). \
            Das ist die ursprüngliche Fahrzeug-/Serienregion — kein ausgelesener aktiver Regioncode.
            """,
            raw: reading.serialDisplay ?? reading.serialVcu
        ))

        // B) Aktive Region — ohne dokumentiertes Regionsregister nicht verifiziert.
        // 35 km/h allein ≠ Europa.
        facts.append(MeasuredFact(
            id: "serial.region.active",
            group: .serial,
            title: "Aktive Regionskonfiguration",
            auslesewert: "Nicht verifiziert",
            sollwert: "Live-Regioncode (falls Protokoll verfügbar)",
            status: .nichtFeststellbar,
            bewertung: "Kein unabhängiger aktiver Regioncode ausgelesen",
            erlaeuterung: """
            Für Ninebot F3/F3 Pro ist derzeit kein belastbar dokumentiertes, lesendes Regionsregister \
            in der App-Registerkarte belegt. Eine erhöhte Geschwindigkeit (z. B. 35 km/h) darf nicht \
            als bestätigter Regioncode „Europa“ ausgegeben werden.
            """,
            raw: nil
        ))

        // C) Geschwindigkeitskonfiguration — unabhängig von Region.
        if let limit = reading.speedLimitKmh ?? reading.speedMaxKmh {
            let vsStock = limit > profile.stockInternalLimitKmh + 1
            facts.append(MeasuredFact(
                id: "config.speed.limit",
                group: .speed,
                title: "Konfigurierte Geschwindigkeit",
                auslesewert: Format.kmh.format(Optional(limit)),
                sollwert: "≤ \(Format.kmh.format(Optional(profile.stockInternalLimitKmh))) (Serie \(profile.shortLabel))",
                status: vsStock
                    ? (limit >= profile.tuningClearKmh ? .erheblichAbweichend : .abweichend)
                    : .regelkonform,
                bewertung: vsStock
                    ? "Weicht vom deutschen Serien-Internprofil ab"
                    : "Im Serien-Internrahmen",
                erlaeuterung: """
                Ausgelesener Geschwindigkeitsparameter (vcu_g3_maxspd / Limit). Unabhängig von der SN-Region. \
                Ursache (Regionswechsel, Soft-Unlock, Firmwareeingriff) ist ohne weiteren Beleg nicht bestimmbar.
                """,
                raw: Format.kmh.format(Optional(limit))
            ))
        }

        // D) Regionsabweichung nur, wenn aktive Region bestätigt wäre — hier nur Hinweis.
        if let limit = reading.speedLimitKmh ?? reading.speedMaxKmh,
           region == .de || region == .eu,
           profile.market == .de20,
           limit > profile.stockInternalLimitKmh + 1 {
            facts.append(MeasuredFact(
                id: "serial.region.deviation",
                group: .serial,
                title: "Regionsabweichung",
                auslesewert: "Nicht bestätigt",
                sollwert: "Aktive Region + ursprüngliche Region beide verifiziert",
                status: .nichtFeststellbar,
                bewertung: "Geschwindigkeitsabweichung — Regionswechsel möglich, nicht nachgewiesen",
                erlaeuterung: """
                Die ausgelesene Geschwindigkeitskonfiguration weicht vom deutschen Fahrzeugprofil ab. \
                Eine Regionsänderung ist eine mögliche Ursache. Ohne ausgelesenen aktiven Regioncode \
                bleibt die Abweichung unbestätigt.
                """,
                raw: nil
            ))
        }

        for (field, title, value) in [
            ("serial.ble", "BLE-Seriennummer", reading.serialBle),
            ("serial.bms", "BMS-Seriennummer", reading.serialBms),
            ("serial.vcu", "VCU-Seriennummer", reading.serialVcu)
        ] as [(String, String, String?)] {
            let isModule = TrackClassifier.looksLikeModuleSerial(value)
            let mismatch = !isModule && TrackClassifier.serialsMismatch(value, reading.serialDisplay)
            let compatibleBody: Bool = {
                guard !isModule,
                      let a = TrackClassifier.normalizedSerial(value),
                      let b = TrackClassifier.normalizedSerial(reading.serialDisplay) else { return false }
                return TrackClassifier.sameEnc2VehicleBody(a, b)
            }()
            facts.append(MeasuredFact(
                id: field,
                group: .serial,
                title: title,
                auslesewert: value ?? "—",
                sollwert: isModule ? "Modulkennung" : (reading.serialDisplay ?? sollSN),
                status: value == nil
                    ? .nichtFeststellbar
                    : (isModule || !mismatch ? .regelkonform : .abweichend),
                bewertung: {
                    if value == nil { return "Nicht auslesbar" }
                    if isModule { return "Modulkennung (kein Fahrzeug-SN)" }
                    if mismatch { return "Abweichung" }
                    if compatibleBody, value != reading.serialDisplay {
                        return "Technisch kompatibel (1EFH↔1EFC)"
                    }
                    return value == reading.serialDisplay ? "Identisch" : "Konsistent"
                }(),
                erlaeuterung: field == "serial.vcu"
                    ? "VCU-SN. Bei F3 Pro weicht das Präfix 1EFC… werkseitig von der Anzeige 1EFH… ab, solange der Fahrzeug-Suffix gleich ist — keine Manipulation."
                    : "Auslesung des zugehörigen Steuergeräts.",
                raw: value
            ))
        }

        return facts
    }

    private static func serialStatus(
        _ display: String?,
        expected: String?,
        profile: ScooterProfile
    ) -> FactStatus {
        if display == nil { return .nichtFeststellbar }
        if TrackClassifier.serialsMismatch(display, expected) { return .erheblichAbweichend }
        if let display, !profile.stockSerialHints.contains(where: { display.uppercased().hasPrefix($0) }) {
            return .abweichend
        }
        return .regelkonform
    }

    private static func serialBewertung(_ display: String?, expected: String?) -> String {
        if display == nil { return "Nicht auslesbar" }
        if TrackClassifier.serialsMismatch(display, expected) { return "SN-Mismatch" }
        return "Konsistent"
    }

    private static func buildSpeedFacts(reading: IntegrityReading, profile: ScooterProfile) -> [MeasuredFact] {
        let legalRated = profile.ratedMaxKmh
        let stockCeiling = profile.stockInternalLimitKmh
        var facts: [MeasuredFact] = []

        // speed.max weglassen, wenn identisch mit speed.limit (gleiche Rohquelle maxspd).
        let maxDistinct: Double? = {
            guard let max = reading.speedMaxKmh else { return nil }
            if let lim = reading.speedLimitKmh, abs(max - lim) < 0.05 { return nil }
            return max
        }()
        var speedRows: [(String, String, Double?, Format)] = [
            ("speed.limit", "Geschwindigkeitslimit", reading.speedLimitKmh, Format.kmh),
            ("speed.peak", "Trip-Spitzengeschwindigkeit (Peak)", reading.peakSpeedKmh, Format.kmh),
            ("speed.rated", "Bauartbedingte Höchstgeschwindigkeit", reading.speedRatedKmh, Format.kmh)
        ]
        if let maxDistinct {
            speedRows.insert(
                ("speed.max", "Maximale Geschwindigkeit (gespeichert)", maxDistinct, Format.kmh),
                at: 1
            )
        }
        for (id, title, value, fmt) in speedRows {
            let useStockCeiling = id == "speed.limit" || id == "speed.max"
            let status = speedStatus(value: value, profile: profile, againstStockCeiling: useStockCeiling)
            let soll: Double = {
                switch id {
                case "speed.rated": return legalRated
                case "speed.peak": return legalRated
                default: return stockCeiling
                }
            }()
            let note: String = {
                switch id {
                case "speed.peak":
                    return "Höchstwert der aktuellen/letzten Fahrt (rSigMaxSpeed), nicht das konfigurierte Limit. Vergleich mit Typ \(fmt.format(Optional(legalRated)))."
                case "speed.rated":
                    return "Bauartbedingte / typgenehmigte Höchstgeschwindigkeit (\(profile.shortLabel))."
                default:
                    return """
                    Gespeicherter Firmware-Parameter. Serien-Internlimit \(fmt.format(Optional(stockCeiling))) \
                    (Typgenehmigung oft \(fmt.format(Optional(legalRated)))). Werte ≤ Serien-Internlimit sind kein Manipulationsindiz.
                    """
                }
            }()
            facts.append(MeasuredFact(
                id: id,
                group: .speed,
                title: title,
                auslesewert: fmt.format(value),
                sollwert: fmt.format(Optional(soll)),
                status: status,
                bewertung: speedBewertung(value: value, profile: profile, againstStockCeiling: useStockCeiling),
                erlaeuterung: note,
                raw: value.map { String($0) }
            ))
        }

        return facts
    }

    private static func speedStatus(
        value: Double?,
        profile: ScooterProfile,
        againstStockCeiling: Bool
    ) -> FactStatus {
        guard let value else { return .nichtFeststellbar }
        if value >= profile.tuningClearKmh { return .erheblichAbweichend }
        if value > profile.tuningSuspectKmh { return .abweichend }
        let ceiling = againstStockCeiling ? profile.stockInternalLimitKmh : profile.ratedMaxKmh
        if value > ceiling + 1 { return .abweichend }
        return .regelkonform
    }

    private static func speedBewertung(
        value: Double?,
        profile: ScooterProfile,
        againstStockCeiling: Bool
    ) -> String {
        guard let value else { return "Nicht feststellbar" }
        if value >= profile.tuningClearKmh { return "Deutlich über Soll" }
        if value > profile.tuningSuspectKmh { return "Verdächtig erhöht" }
        let ceiling = againstStockCeiling ? profile.stockInternalLimitKmh : profile.ratedMaxKmh
        if value > ceiling + 1 { return "Über Serienreferenz" }
        if againstStockCeiling, value > profile.ratedMaxKmh, value <= profile.stockInternalLimitKmh + 0.05 {
            return "Serienmäßiger Internparameter"
        }
        return "Im Sollbereich"
    }

    private static func buildFirmwareFacts(reading: IntegrityReading, profile: ScooterProfile) -> [MeasuredFact] {
        var facts: [MeasuredFact] = []
        let analysis = StockFirmwareCatalog.analyze(reading: reading, profile: profile)
        let stockHint = analysis.hasCatalog
            ? "Bekannte Serie (\(profile.shortLabel))"
            : "Werkseitiges Muster (z. B. x.y.z_DE)"

        facts.append(MeasuredFact(
            id: "fw.analysis",
            group: .firmware,
            title: "Firmware-Analyse (Gesamt)",
            auslesewert: analysis.summaryLine.isEmpty ? "—" : analysis.summaryLine,
            sollwert: analysis.hasCatalog ? "Alle Module im Serienkatalog" : "Dokumentierte Serienversionen",
            status: analysis.overallStatus,
            bewertung: {
                // Versionsnummern im Katalog heißen nicht „Serie“: SHFW behält die Serien-Versionsnummern.
                let cfw = reading.deepStatus?.shfwMarker?.lowercased().contains("cfw.sh") == true
                if cfw, analysis.customCount == 0, analysis.notInCatalogCount == 0, analysis.readCount > 0 {
                    return "Versionsnummern wie Serie — trotzdem Custom-Firmware erkannt (Kennung „cfw.sh“); Custom-Firmware behält die Serien-Versionsnummern"
                }
                return analysis.overallBewertung
            }(),
            erlaeuterung: "Lesende Auswertung der Modul-Firmware (MCU/BLE/BMS/VCU) inkl. Rohwert und Abgleich mit öffentlich bekannten Serienständen. Kein Flash/Dump der Binary — nur Versionsregister. Custom-FW kann Versionen fälschen; dann zählen persistente Marker.",
            raw: [
                "read=\(analysis.readCount)",
                "stock=\(analysis.stockCount)",
                "miss=\(analysis.notInCatalogCount)",
                "custom=\(analysis.customCount)"
            ].joined(separator: ";")
        ))

        for component in analysis.components {
            let value = component.version
            let webapp = value.map { TrackClassifier.matchesFwRegex($0, regex: TrackClassifier.webappFwRegex) } ?? false

            let status: FactStatus = {
                if value == nil { return .nichtFeststellbar }
                switch component.match {
                case .customMarked: return .erheblichAbweichend
                case .notInCatalog: return .abweichend
                case .listedStock, .documentedOnly: return .regelkonform
                case .unknownComponent:
                    return webapp ? .abweichend : .regelkonform
                }
            }()

            var bewertung = component.match.label.prefix(1).uppercased() + component.match.label.dropFirst()
            if webapp && component.match != .customMarked { bewertung = "Web-App-Kennung" }

            let hexNote = component.rawHex.map { " Rohhex \($0)." } ?? ""
            let catalogNote: String = {
                guard let listed = component.listed, !listed.isEmpty else {
                    return "Kein Modul-Katalog hinterlegt — Version nur dokumentiert."
                }
                let sample = listed.sorted().prefix(4).joined(separator: ", ")
                return "Serienkatalog u. a.: \(sample)\(listed.count > 4 ? ", …" : "")."
            }()

            facts.append(MeasuredFact(
                id: component.id,
                group: .firmware,
                title: component.title,
                auslesewert: value ?? "—",
                sollwert: stockHint,
                status: status,
                bewertung: bewertung,
                erlaeuterung: "Versionsregister ausgelesen und mit Serienkatalog verglichen.\(hexNote) \(catalogNote)",
                raw: [value, component.rawHex].compactMap { $0 }.joined(separator: "|")
            ))
        }

        if let fb = reading.fwMcuFeedback, !fb.isEmpty {
            facts.append(MeasuredFact(
                id: "fw.mcu.feedback",
                group: .firmware,
                title: "MCU-Version über VCU (Adresse 0x16, Reg. 0x18)",
                auslesewert: fb,
                sollwert: reading.fwMcu.map { "Primär MCU \($0)" } ?? "Dokumentiert, getrennt von Primär-MCU",
                status: .regelkonform,
                bewertung: fb == reading.fwMcu
                    ? "Entspricht MCU-Board-Register"
                    : "Diesen Wert zeigt SHU als MCU-Firmware; das MCU-Board-Register liefert einen anderen Wert",
                erlaeuterung: """
                Register 0x18 an Adresse 0x16 (g3_mcu_fw_fb). Beim F3 Pro zeigt die ScooterHacking Utility \
                diesen Wert (z. B. 1.5.7) als MCU-Firmware. Das Register 0x19 an Adresse 0x02 (z. B. 2.4.0) \
                hat eine noch nicht belegte Bedeutung und wird getrennt aufgeführt.
                """,
                raw: fb
            ))
        }

        facts.append(MeasuredFact(
            id: "fw.app.custom",
            group: .firmware,
            title: "Custom-App-Firmware-Flag",
            auslesewert: reading.fwAppCustom == true ? "gesetzt" : (reading.fwAppCustom == false ? "nicht gesetzt" : "nicht ausgelesen"),
            sollwert: "nicht gesetzt",
            status: reading.fwAppCustom == true ? .erheblichAbweichend : (reading.fwAppCustom == nil ? .nichtFeststellbar : .regelkonform),
            bewertung: {
                switch reading.fwAppCustom {
                case .some(true): return "Custom-Firmware aktiv"
                case .some(false): return "Flag nicht gesetzt (allein kein Nachweis für Serie)"
                case .none: return "Nicht feststellbar — dieses Modell liefert das Flag nicht"
                }
            }(),
            erlaeuterung: "Flag für nicht-werkseitige Firmware-Installation.",
            raw: reading.fwAppCustom.map { String($0) }
        ))

        return facts
    }

    /// Config-Register nur dokumentieren (SHU-Parität lesend — nie schreiben).
    private static func buildConfigRegisterFacts(
        reading: IntegrityReading,
        profile: ScooterProfile
    ) -> [MeasuredFact] {
        var facts: [MeasuredFact] = []
        let stockMax = profile.stockMaxGear

        func gearRow(id: String, title: String, value: Int?, register: String) {
            guard let value else { return }
            let over = value > stockMax
            facts.append(MeasuredFact(
                id: id,
                group: .config,
                title: title,
                auslesewert: "\(value)",
                sollwert: "≤ \(stockMax) (Serie)",
                status: over ? .abweichend : .regelkonform,
                bewertung: over ? "über Serienfreigabe" : "dokumentiert (nur Lesen)",
                erlaeuterung: "VCU \(register) — Gang-/Leistungsstufe, nur ausgelesen.",
                raw: "\(value)"
            ))
        }
        gearRow(id: "config.gear.s", title: "S-Gang-Limit", value: reading.gearLimitS, register: "rSGear 0x6E")
        gearRow(id: "config.gear.e", title: "E-Gang-Limit", value: reading.gearLimitE, register: "rEGear 0x79")
        gearRow(id: "config.gear.d", title: "D-Gang-Limit", value: reading.gearLimitD, register: "rDGear 0x7A")

        // Zero Start steht bereits als eigener Messwert `zero.start` im Bericht.

        func flagRow(id: String, title: String, hex: String?, register: String) {
            guard let hex else { return }
            let odd = hex.uppercased() == "0XFFFF" || hex.uppercased().hasPrefix("0XFF")
            facts.append(MeasuredFact(
                id: id,
                group: .config,
                title: title,
                auslesewert: hex,
                sollwert: "serienüblich / 0x0000…",
                status: odd && id.contains("enc") ? .abweichend : .regelkonform,
                bewertung: "Rohflag dokumentiert (nur Lesen)",
                erlaeuterung: "VCU \(register) — Bitmuster modellabhängig, keine Schreibfunktion in ScooterCheck.",
                raw: hex
            ))
        }
        flagRow(id: "config.bool", title: "Bool-Register", hex: reading.configBoolHex, register: "rBool 0x1C")
        flagRow(id: "config.fun", title: "FunBool", hex: reading.configFunHex, register: "rFun 0x1D")
        flagRow(id: "config.fun2", title: "FunBool2", hex: reading.configFun2Hex, register: "rFun2 0x1E")
        flagRow(id: "config.fun3", title: "FunBool3", hex: reading.configFun3Hex, register: "rFun3 0x1F")
        flagRow(id: "config.encflag", title: "EncFlag", hex: reading.configEncFlagHex, register: "rEncFlag 0xE8")

        return facts
    }

    private static func buildOdometerFacts(reading: IntegrityReading) -> [MeasuredFact] {
        [
            MeasuredFact(
                id: "odo.total",
                group: .odometer,
                title: "Gesamtkilometerstand",
                auslesewert: Format.km.format(reading.odometerKm),
                sollwert: "—",
                status: reading.odometerKm == nil ? .nichtFeststellbar : .regelkonform,
                bewertung: "Auslesewert dokumentiert",
                erlaeuterung: "Kumulierter Kilometerstand laut Steuergerät (Max G3: VCU 0x62 in 0,1 km, wie SHU).",
                raw: reading.odometerKm.map { String($0) }
            ),
            MeasuredFact(
                id: "odo.trip",
                group: .odometer,
                title: "Trip-Kilometerstand",
                auslesewert: Format.km.format(reading.tripKm),
                sollwert: "—",
                status: reading.tripKm == nil ? .nichtFeststellbar : .regelkonform,
                bewertung: "Auslesewert dokumentiert",
                erlaeuterung: "Aktuelle Fahrtstrecke.",
                raw: reading.tripKm.map { String($0) }
            ),
            MeasuredFact(
                id: "odo.remain",
                group: .odometer,
                title: "Restreichweite",
                auslesewert: Format.km.format(reading.remainKm),
                sollwert: "—",
                status: reading.remainKm == nil ? .nichtFeststellbar : .regelkonform,
                bewertung: "Auslesewert dokumentiert",
                erlaeuterung: "Geschätzte Restreichweite.",
                raw: reading.remainKm.map { String($0) }
            )
        ]
    }

    private static func buildBatteryFacts(reading: IntegrityReading) -> [MeasuredFact] {
        var facts: [MeasuredFact] = []
        if let pct = reading.batteryPercent {
            facts.append(MeasuredFact(
                id: "bat.percent",
                group: .battery,
                title: "Ladezustand",
                auslesewert: "\(pct) %",
                sollwert: "0–100 %",
                status: (0...100).contains(pct) ? .regelkonform : .abweichend,
                bewertung: "Plausibel",
                erlaeuterung: "Aktueller Batterieladezustand.",
                raw: String(pct)
            ))
        }
        if let v = reading.batteryVoltage {
            let ok = (30...52).contains(v)
            facts.append(MeasuredFact(
                id: "bat.voltage",
                group: .battery,
                title: "Batteriespannung",
                auslesewert: String(format: "%.1f V", v),
                sollwert: "36–50 V (typ. 10s / Max G3)",
                status: ok ? .regelkonform : .abweichend,
                bewertung: ok ? "Plausibel" : "Unplausibel",
                erlaeuterung: "Packspannung; Max G3 liegt werkseitig oft bei ca. 36–50 V.",
                raw: String(v)
            ))
        }
        if let health = reading.batteryHealth {
            facts.append(MeasuredFact(
                id: "bat.health",
                group: .battery,
                title: "Batteriegesundheit",
                auslesewert: "\(health) %",
                sollwert: "≥ 80 %",
                status: health >= 80 ? .regelkonform : (health >= 60 ? .abweichend : .erheblichAbweichend),
                bewertung: health >= 80 ? "Gut" : "Abgenutzt",
                erlaeuterung: "SOH-Wert des Batteriemanagementsystems.",
                raw: String(health)
            ))
        }
        if let cycles = reading.chargeCycles {
            facts.append(MeasuredFact(
                id: "bat.cycles",
                group: .battery,
                title: "Ladezyklen",
                auslesewert: Format.num.format(cycles),
                sollwert: "—",
                status: .regelkonform,
                bewertung: "Dokumentiert",
                erlaeuterung: "Anzahl vollständiger Ladezyklen.",
                raw: String(cycles)
            ))
        }
        return facts
    }

    private static func buildTemperatureFacts(reading: IntegrityReading) -> [MeasuredFact] {
        var facts: [MeasuredFact] = []
        let mcu = reading.mcuTempC
        for (id, title, value) in [
            ("temp.battery", "Batterietemperatur", reading.batteryTempC),
            ("temp.mcu", "MCU-Temperatur", reading.mcuTempC),
            ("temp.motor", "Motortemperatur", reading.motorTempC)
        ] {
            guard let value else { continue }
            var status: FactStatus = value > 70 ? .erheblichAbweichend : (value > 55 ? .abweichend : .regelkonform)
            var bewertung = status == .regelkonform ? "Normal" : "Erhöht"
            var erlaeuterung = "Temperaturauslesewert zum Prüfzeitpunkt."

            // Batterie vs. MCU: große Spreizung → keine uneingeschränkt positive Bewertung.
            if id == "temp.battery", let mcu, abs(value - mcu) > 15 {
                status = .nichtFeststellbar
                bewertung = "Messwert nicht verifiziert"
                erlaeuterung = """
                Batterietemperatur \(String(format: "%.1f", value)) °C weicht um mehr als 15 K von der MCU-Temperatur (\(String(format: "%.1f", mcu)) °C) ab. \
                Mögliche Ursachen: Sensorposition, veralteter BMS-Wert, modell-/firmwareabhängige Skalierung. \
                Kein automatischer Tausch mit dem MCU-Wert. Rohwert unverändert; Evidenzqualität eingeschränkt.
                """
            } else if id == "temp.battery", value < 10, mcu.map({ $0 >= 18 }) == true {
                status = .nichtFeststellbar
                bewertung = "Messwert nicht verifiziert"
                erlaeuterung = """
                Batterietemperatur \(String(format: "%.1f", value)) °C wirkt bei warmer MCU (\(String(format: "%.1f", mcu ?? 0)) °C) ungewöhnlich niedrig. \
                Parser nutzt BMS-Dekodierung mit Provenienz (byte−20 / Absolutbyte / i16/10) — siehe technische Details. \
                Wert nicht uneingeschränkt bestätigt.
                """
            } else if value < -20 || value > 90 {
                status = .nichtFeststellbar
                bewertung = "Messwert nicht verifiziert"
                erlaeuterung = "Außerhalb physikalischer Plausibilität (−20…90 °C) für Betriebssensoren."
            }

            facts.append(MeasuredFact(
                id: id,
                group: .temperature,
                title: title,
                auslesewert: String(format: "%.1f °C", value),
                sollwert: "< 55 °C (Betrieb)",
                status: status,
                bewertung: bewertung,
                erlaeuterung: erlaeuterung,
                raw: String(value)
            ))
        }
        return facts
    }

    private static func buildErrorFacts(reading: IntegrityReading) -> [MeasuredFact] {
        let errorZero = isInactiveDiagCode(reading.errorCode)
        let alarmZero = isInactiveDiagCode(reading.alarmCode)
        let hasError = reading.errorActive == true || (reading.errorCode != nil && !errorZero)
        let hasAlarm = reading.alarmCode != nil && !alarmZero
        return [
            MeasuredFact(
                id: "error.code",
                group: .error,
                title: "Fehlercode",
                auslesewert: reading.errorCode ?? "—",
                sollwert: "0 / 0x0000",
                status: hasError ? .abweichend : (reading.errorCode == nil ? .nichtFeststellbar : .regelkonform),
                bewertung: hasError ? "Fehler aktiv" : "Kein Fehler",
                erlaeuterung: "Aktiver Diagnosefehlercode des Fahrzeugsystems.",
                raw: reading.errorCode
            ),
            MeasuredFact(
                id: "error.alarm",
                group: .error,
                title: "Alarmcode",
                auslesewert: reading.alarmCode ?? "—",
                sollwert: "0 / 0x0000",
                status: hasAlarm ? .abweichend : (reading.alarmCode == nil ? .nichtFeststellbar : .regelkonform),
                bewertung: hasAlarm ? "Alarm gesetzt" : "Kein Alarm",
                erlaeuterung: "Alarmzustand des Batterie- oder Antriebssystems.",
                raw: reading.alarmCode
            )
        ]
    }

    /// `0`, `0x0000`, `0x0` usw. gelten als inaktiv.
    private static func isInactiveDiagCode(_ code: String?) -> Bool {
        guard var s = code?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty, s != "—" else {
            return true
        }
        if s.lowercased().hasPrefix("0x") { s = String(s.dropFirst(2)) }
        return s.allSatisfy { $0 == "0" }
    }

    private static func buildFlagFacts(
        reading: IntegrityReading,
        profile: ScooterProfile,
        priorUnlock: PriorUnlockEvidence?
    ) -> [MeasuredFact] {
        [
            flagFact(id: "flag.safelock", title: "SafeLock", value: reading.safeLockActive, soll: true, inverted: true),
            flagFact(id: "flag.panic", title: "Panic-Modus", value: reading.panicModeActive, soll: false, inverted: false),
            MeasuredFact(
                id: "flag.hidden",
                group: .flags,
                title: "Soft-Unlock (Tempo, aktuelle Session)",
                auslesewert: {
                    if reading.hiddenTuningDetected == true {
                        let threshold = SoftUnlockSettings.thresholdKmhSnapshot()
                        let limit = reading.speedLimitKmh ?? reading.speedMaxKmh
                        let peak = reading.peakSpeedKmh
                        let fromLimit = (limit ?? 0) >= threshold
                        let fromPeak = (peak ?? 0) >= threshold
                        // Nur den Wert nennen, der die Schwelle wirklich überschreitet —
                        // sonst wirkt ein serienmäßiges Limit wie der Unlock-Beweis.
                        switch (fromLimit, fromPeak) {
                        case (true, true):
                            return "Limit \(Format.kmh.format(limit)) / Trip-Peak \(Format.kmh.format(peak))"
                        case (true, false):
                            return "Limit \(Format.kmh.format(limit))"
                        case (false, true):
                            return "Trip-Peak \(Format.kmh.format(peak))"
                        case (false, false):
                            if let peak, peak > 0 { return "Trip-Peak \(Format.kmh.format(peak))" }
                            if let limit, limit > 0 { return "Limit \(Format.kmh.format(limit))" }
                            return "Tempo über Schwelle"
                        }
                    }
                    if reading.hiddenTuningDetected == false { return "inaktiv / zurückgesetzt" }
                    return "—"
                }(),
                sollwert: "inaktiv (≤ Typ \(Format.kmh.format(Optional(profile.ratedMaxKmh))))",
                status: {
                    if !SoftUnlockSettings.isEnabledSnapshot() { return .nichtFeststellbar }
                    if reading.hiddenTuningDetected == true { return .erheblichAbweichend }
                    if reading.hiddenTuningDetected == false { return .regelkonform }
                    // Kein Flag gesetzt, aber Limit/Peak klar über Typ → trotzdem auffällig.
                    let lim = reading.speedLimitKmh ?? reading.speedMaxKmh ?? 0
                    let peak = reading.peakSpeedKmh ?? 0
                    if max(lim, peak) >= SoftUnlockSettings.thresholdKmhSnapshot() {
                        return .erheblichAbweichend
                    }
                    return .nichtFeststellbar
                }(),
                bewertung: {
                    let gesture = SoftUnlockSettings.gestureSummarySnapshot()
                    if !SoftUnlockSettings.isEnabledSnapshot() {
                        return "Erkennung aus (Geste: \(gesture))"
                    }
                    let lim = reading.speedLimitKmh ?? reading.speedMaxKmh
                    let peak = reading.peakSpeedKmh
                    if reading.hiddenTuningDetected == true
                        || (lim ?? 0) >= SoftUnlockSettings.thresholdKmhSnapshot()
                        || (peak ?? 0) >= SoftUnlockSettings.thresholdKmhSnapshot() {
                        return "Freigeschaltetes Tempo — Geste: \(gesture)"
                    }
                    if reading.hiddenTuningDetected == false {
                        return "Kein Session-Unlock — nach Ausschalten oft unsichtbar"
                    }
                    return "Nicht feststellbar"
                }(),
                erlaeuterung: SoftUnlockSettings.isEnabledSnapshot()
                    ? "Session-Unlock (Wirkung Limit/Peak ≥ \(Int(SoftUnlockSettings.thresholdKmhSnapshot())) km/h). Geheimkombination eingeben und erneut auslesen (Höchstgeschwindigkeiten). Nach Ausschalten sonst oft weg."
                    : "Soft-Unlock-Erkennung ist in den Einstellungen ausgeschaltet.",
                raw: reading.hiddenTuningDetected.map { $0 ? "1" : "0" }
            ),
            sessionResetFact(reading: reading, profile: profile, priorUnlock: priorUnlock),
            persistentTuningFact(reading: reading, profile: profile),
            flagFact(id: "flag.unbound", title: "Unbound Rebound", value: reading.unboundRebound, soll: false, inverted: false)
        ]
    }

    /// Vergleicht aktuelle Session mit früherer Auslese derselben SN (ohne Unlock-Geste).
    private static func sessionResetFact(
        reading: IntegrityReading,
        profile: ScooterProfile,
        priorUnlock: PriorUnlockEvidence?
    ) -> MeasuredFact {
        let threshold = SoftUnlockSettings.thresholdKmhSnapshot()
        let currentTempo = max(
            reading.speedLimitKmh ?? 0,
            reading.speedMaxKmh ?? 0,
            reading.peakSpeedKmh ?? 0
        )
        let storedLimit = reading.speedLimitKmh ?? reading.speedMaxKmh ?? 0
        let sessionActive = reading.hiddenTuningDetected == true
            || currentTempo >= threshold
            || storedLimit > profile.stockInternalLimitKmh + 1

        guard let prior = priorUnlock, prior.showsUnlock(threshold: threshold) else {
            return MeasuredFact(
                id: "flag.session.reset",
                group: .flags,
                title: "Session nach Ausschalten",
                auslesewert: sessionActive ? "Unlock aktiv" : "kein früherer Unlock-Nachweis",
                sollwert: "persistente Marker / Vorher-Auslese",
                status: .nichtFeststellbar,
                bewertung: sessionActive
                    ? "Aktuelles Session-Unlock sichtbar — Protokoll speichern, bevor ausgeschaltet wird"
                    : "Kein Vergleichsprotokoll mit erhöhtem Tempo für diese SN",
                erlaeuterung: """
                Soft-Unlock verschwindet oft nach Ausschalten. Geheimkombination eingeben und erneut auslesen; \
                während freigeschaltetem Tempo auslesen und speichern; danach beweisen persistente Marker \
                (gespeichertes Max-Limit, FW, Region, Gänge) bzw. das gespeicherte Protokoll den Zustand.
                """,
                raw: nil
            )
        }

        if sessionActive {
            return MeasuredFact(
                id: "flag.session.reset",
                group: .flags,
                title: "Session nach Ausschalten",
                auslesewert: "weiterhin erhöht · früher \(Format.kmh.format(Optional(prior.observedTempoKmh))) (\(prior.protocolNumber))",
                sollwert: "persistente Marker / Vorher-Auslese",
                // Kein eigener Befund: die Freigabe ist nicht weg, sie steht schon als Tempolimit im Bericht.
                status: .nichtFeststellbar,
                bewertung: "Nicht zurückgesetzt — erhöhte Freigabe besteht weiter (auch in Protokoll \(prior.protocolNumber))",
                erlaeuterung: "Frühere Auslese derselben Seriennummer zeigte bereits erhöhtes Tempo; die aktuelle Auslese ebenso. Das ist kein Zurücksetzen nach dem Ausschalten.",
                raw: prior.protocolNumber
            )
        }

        // Aktuell seriennah, früher Unlock → typisches Ausschalten/Panic.
        let priorPeak = Format.kmh.format(prior.peakSpeedKmh)
        let priorLimit = Format.kmh.format(prior.speedLimitKmh ?? prior.speedMaxKmh)
        return MeasuredFact(
            id: "flag.session.reset",
            group: .flags,
            title: "Session nach Ausschalten",
            auslesewert: "zurückgesetzt · früher Peak \(priorPeak) / Limit \(priorLimit)",
            sollwert: "persistente Marker / Vorher-Auslese",
            status: prior.observedTempoKmh >= profile.tuningClearKmh
                ? .erheblichAbweichend
                : .abweichend,
            bewertung: "Session-Unlock vermutlich nach Ausschalten weg — Nachweis in Protokoll \(prior.protocolNumber)",
            erlaeuterung: """
            Aktuelle Limits wirken seriennah, frühere Auslese derselben SN (\(prior.protocolNumber)) zeigte \
            jedoch erhöhtes Tempo. Das ist typisch für Soft-Unlock nach Power-Off — ohne erneute Freischaltung. \
            Gerichtstauglich bleibt das gespeicherte Vorher-Protokoll plus persistente Marker dieser Auslese.
            """,
            raw: prior.protocolNumber
        )
    }

    /// Marker, die ein Panic-/Soft-Reset typischerweise nicht löscht.
    private static func persistentTuningFact(reading: IntegrityReading, profile: ScooterProfile) -> MeasuredFact {
        var markers: [String] = []
        let custom = CustomFirmwareDiff.analyze(reading: reading, profile: profile)
        if custom.level == .confirmed {
            markers.append("Custom-FW")
        } else if custom.level == .suspected {
            markers.append("FW/Parameter verdächtig")
        }
        for item in custom.diffs.prefix(6) {
            // Kurzformen ohne Duplikat zu Custom-FW
            if item.id.hasPrefix("diff.fw.") { continue }
            if item.id == "diff.softunlock" { continue }
            markers.append(item.title)
        }
        // Dedup
        var seen = Set<String>()
        markers = markers.filter { seen.insert($0).inserted }

        let status: FactStatus
        let bewertung: String
        if markers.isEmpty {
            let limit = reading.speedLimitKmh ?? reading.speedMaxKmh
            status = (limit == nil && reading.gearMax == nil && reading.fwMcu == nil && reading.peakSpeedKmh == nil)
                ? .nichtFeststellbar : .regelkonform
            bewertung = status == .nichtFeststellbar ? "Nicht feststellbar" : "Keine persistenten Tuning-Marker"
        } else if custom.level == .confirmed || custom.severeDiffCount > 0 {
            status = .erheblichAbweichend
            bewertung = "Panic-resistent: \(markers.joined(separator: ", "))"
        } else {
            status = .abweichend
            bewertung = "Verdächtig: \(markers.joined(separator: ", "))"
        }

        return MeasuredFact(
            id: "flag.persistent",
            group: .flags,
            title: "Persistente Tuning-Marker",
            auslesewert: markers.isEmpty ? "—" : markers.joined(separator: ", "),
            sollwert: "keine",
            status: status,
            bewertung: bewertung,
            erlaeuterung: "Hinweise, die Soft-Unlock/Panic typischerweise nicht zurücksetzen: Region-SN, gespeicherte Max-Limits, freigeschaltete Gänge, Custom-FW. Reines Session-Unlock ohne diese Marker ist nach Panic oft unsichtbar.",
            raw: markers.joined(separator: "|")
        )
    }

    private static func flagFact(id: String, title: String, value: Bool?, soll: Bool, inverted: Bool) -> MeasuredFact {
        let auslese = value == nil ? "—" : (value == true ? "aktiv" : "inaktiv")
        let sollText = soll ? "aktiv" : "inaktiv"
        var status: FactStatus = .nichtFeststellbar
        if let value {
            let matches = value == soll
            if inverted {
                status = matches ? .regelkonform : (value ? .erheblichAbweichend : .abweichend)
            } else {
                status = matches ? .regelkonform : (value ? .erheblichAbweichend : .regelkonform)
            }
        }
        return MeasuredFact(
            id: id,
            group: .flags,
            title: title,
            auslesewert: auslese,
            sollwert: sollText,
            status: status,
            bewertung: status == .regelkonform ? "Unauffällig" : (status == .nichtFeststellbar ? "Nicht feststellbar" : "Auffällig"),
            erlaeuterung: "Sicherheits- bzw. Manipulationsrelevantes Flag.",
            raw: value.map { String($0) }
        )
    }

    private static func buildGearFacts(reading: IntegrityReading, profile: ScooterProfile) -> [MeasuredFact] {
        let maxGear = reading.gearMax
        let stockMax = profile.stockMaxGear
        let modeOverStock = (reading.gearMode ?? 0) > stockMax
        let maxOverStock = (maxGear ?? 0) > stockMax
        var facts = [
            MeasuredFact(
                id: "gear.mode",
                group: .gear,
                title: "Aktueller Fahrmodus",
                auslesewert: Format.num.format(reading.gearMode),
                sollwert: "≤ \(stockMax) (Serie)",
                status: reading.gearMode == nil ? .nichtFeststellbar : (modeOverStock ? .abweichend : .regelkonform),
                bewertung: reading.gearMode == nil
                    ? "Nicht feststellbar"
                    : (modeOverStock ? "Über Serienfreigabe" : "Serienmodus"),
                erlaeuterung: "Gerade gewählter Fahrmodus (z. B. Eco/Normal/Sport). Das ist nicht dasselbe wie freigeschaltete Zusatzstufen.",
                raw: reading.gearMode.map { String($0) }
            ),
            MeasuredFact(
                id: "gear.max",
                group: .gear,
                title: "Maximale Freigabe",
                auslesewert: Format.num.format(maxGear),
                sollwert: "\(stockMax) (\(profile.shortLabel))",
                status: maxGear == nil ? .nichtFeststellbar : (maxOverStock ? .abweichend : .regelkonform),
                bewertung: maxGear == nil
                    ? "Nicht feststellbar"
                    : (maxOverStock ? "Mehr Stufen als Serie" : "Serienfreigabe"),
                erlaeuterung: "Höchste freigeschaltete Leistungsstufe in der Elektronik. Eco/Normal/Sport allein sind keine Freigabe — erst ein erhöhter Maximalwert gilt als Auffälligkeit.",
                raw: maxGear.map { String($0) }
            )
        ]

        let start = reading.startSpeedKmh
        let zeroStart = ZeroStart.isActive(start)
        let flagZeroStart = zeroStart && profile.market != .us37
        facts.append(MeasuredFact(
            id: "zero.start",
            group: .speed,
            title: "Zero Start",
            auslesewert: EvidenceEngine.zeroStartLabel(start) ?? "—",
            sollwert: profile.market == .us37 ? "modellabhängig" : "Kickstart ≥ 3 km/h (Serie)",
            status: start == nil
                ? .nichtFeststellbar
                : (flagZeroStart ? .erheblichAbweichend : .regelkonform),
            bewertung: start == nil
                ? "Nicht feststellbar"
                : (flagZeroStart ? "Zero Start — nicht serienmäßig (Indiz)" : "Kickstart / Anfahrschwelle gesetzt"),
            erlaeuterung: "Anfahrschwelle (VCU rStartSpeed). 0 km/h = Zero Start (Gas aus dem Stand). DE/EU-Serie hat das nicht — Hinweis auf Einstellungs-/Softwareeingriff.",
            raw: start.map { String(format: "%.1f", $0) },
            evidenceClass: flagZeroStart ? .indiz : nil
        ))
        return facts
    }

    private static func buildProtocolFacts(reading: IntegrityReading) -> [MeasuredFact] {
        let gen = reading.protocolGen ?? 1
        let enc2Expected = (reading.bleStack == BleStack.ninebotEnc2.rawValue) || gen >= 2
        return [
            MeasuredFact(
                id: "protocol.gen",
                group: .proto,
                title: "Protokoll-Generation",
                auslesewert: Format.num.format(reading.protocolGen),
                sollwert: enc2Expected ? "2 (Enc2)" : "1",
                status: enc2Expected
                    ? (gen >= 2 ? .regelkonform : .abweichend)
                    : (gen > 1 ? .abweichend : .regelkonform),
                bewertung: enc2Expected
                    ? (gen >= 2 ? "Ninebot Enc2" : "Unerwartet")
                    : (gen > 1 ? "Erweitertes Protokoll" : "Standard"),
                erlaeuterung: "Version des verwendeten Ausleseprotokolls. Max G3 nutzt Enc2 (Gen 2) werkseitig.",
                raw: reading.protocolGen.map { String($0) }
            ),
            MeasuredFact(
                id: "protocol.registers",
                group: .proto,
                title: "Rohregister-Anzahl",
                auslesewert: "\(reading.rawRegisters.count)",
                sollwert: "Diagnoseauslese",
                status: .regelkonform,
                bewertung: "\(reading.rawRegisters.count) Register",
                erlaeuterung: "Anzahl ausgelesener Rohdatenregister.",
                raw: String(reading.rawRegisters.count)
            )
        ]
    }

    private static func buildIntegrityFacts(reading: IntegrityReading) -> [MeasuredFact] {
        let hashValid = reading.evidenceSha256?.count == 64
        return [
            MeasuredFact(
                id: "integrity.hash",
                group: .integrity,
                title: "Integritäts-Hash (SHA-256)",
                auslesewert: reading.evidenceSha256 ?? "—",
                sollwert: "64 Zeichen Hex",
                status: reading.evidenceSha256 == nil ? .nichtFeststellbar : (hashValid ? .regelkonform : .abweichend),
                bewertung: hashValid ? "Hash vorhanden" : "Kein gültiger Hash",
                erlaeuterung: "Kryptographischer Fingerabdruck der Auslesedaten.",
                raw: reading.evidenceSha256
            )
        ]
    }

    private static func buildBoardFacts(reading: IntegrityReading) -> [MeasuredFact] {
        [
            MeasuredFact(
                id: "boards.live",
                group: .boards,
                title: "Ausgelesene Steuergeräte",
                auslesewert: reading.liveBoards.isEmpty ? "—" : reading.liveBoards.joined(separator: ", "),
                sollwert: "MCU, BMS",
                status: reading.liveBoards.count > 4 ? .abweichend : .regelkonform,
                bewertung: "\(reading.liveBoards.count) Board(s)",
                erlaeuterung: "Liste der erfolgreich angebundenen Steuergeräte.",
                raw: reading.liveBoards.joined(separator: ",")
            )
        ]
    }

    private static func buildHistoryFacts(reading: IntegrityReading) -> [MeasuredFact] {
        [
            MeasuredFact(
                id: "history.ride",
                group: .history,
                title: "Gesamtfahrzeit",
                auslesewert: Format.minutes.format(reading.totalRideTimeMinutes),
                sollwert: "—",
                status: reading.totalRideTimeMinutes == nil ? .nichtFeststellbar : .regelkonform,
                bewertung: "Dokumentiert",
                erlaeuterung: "Kumulierte Betriebszeit laut Steuergerät.",
                raw: reading.totalRideTimeMinutes.map { String($0) }
            ),
            MeasuredFact(
                id: "history.peak.power",
                group: .history,
                title: "Spitzenleistung",
                auslesewert: reading.peakPowerW.map { String(format: "%.0f W", $0) } ?? "—",
                sollwert: "≤ 500 W (typ.)",
                status: (reading.peakPowerW ?? 0) > 700 ? .erheblichAbweichend : ((reading.peakPowerW ?? 0) > 500 ? .abweichend : .regelkonform),
                bewertung: (reading.peakPowerW ?? 0) > 500 ? "Erhöht" : "Im Bereich",
                erlaeuterung: "Historisch gespeicherte maximale Antriebsleistung.",
                raw: reading.peakPowerW.map { String($0) }
            )
        ]
    }

    private static func buildPhysicalFacts(reading: IntegrityReading) -> [MeasuredFact] {
        [
            MeasuredFact(
                id: "physical.marks",
                group: .physical,
                title: "Physische Merkmale / Beschädigungen",
                auslesewert: reading.physicalMarks.isEmpty ? "keine dokumentiert" : reading.physicalMarks.joined(separator: "; "),
                sollwert: "—",
                status: reading.physicalMarks.isEmpty ? .regelkonform : .abweichend,
                bewertung: reading.physicalMarks.isEmpty ? "Keine Einträge" : "\(reading.physicalMarks.count) Merkmal(e)",
                erlaeuterung: "Vom Prüfer dokumentierte äußere Merkmale (nur Beobachtung, keine Auslesung).",
                raw: reading.physicalMarks.joined(separator: ";")
            )
        ]
    }

    /// Ermittelte Geheimkombination + erneute Höchstgeschwindigkeits-Auslese.
    private static func buildUnlockRescanFacts(_ report: UnlockRescanReport) -> [MeasuredFact] {
        let afterTempo = max(report.afterLimitKmh ?? 0, report.afterPeakKmh ?? 0)
        let unlocked = afterTempo >= report.thresholdKmh
        return [
            MeasuredFact(
                id: "unlock.rescan.code",
                group: .flags,
                title: "Geheimkombination (gespeichert / eingegeben)",
                auslesewert: report.unlockCode,
                sollwert: "am Fahrzeug eingegeben",
                status: .regelkonform,
                bewertung: "Geheimkombination vom Nutzer eingegeben bzw. aus Speicher geladen",
                erlaeuterung: "Keine festen Katalog-Kombinationen. Der Nutzer findet die Kombination selbst; sie wird pro Seriennummer gespeichert und bei Bedarf wieder ausgelesen. Nach Eingabe am Scooter erneut auslesen und Limit/Peak sichern.",
                raw: report.unlockCode
            ),
            MeasuredFact(
                id: "unlock.rescan.before",
                group: .speed,
                title: "Tempo vor Geheimkombination",
                auslesewert: "Limit \(Format.kmh.format(report.beforeLimitKmh)) / Peak \(Format.kmh.format(report.beforePeakKmh))",
                sollwert: "Vergleichswert vor Freischaltung",
                status: .nichtFeststellbar,
                bewertung: "Auslese A (vor Geheimkombination)",
                erlaeuterung: "Registerzustand vor Eingabe der ermittelten Geheimkombination.",
                raw: nil
            ),
            MeasuredFact(
                id: "unlock.rescan.after",
                group: .speed,
                title: "Höchstgeschwindigkeit nach Geheimkombination",
                auslesewert: "Limit \(Format.kmh.format(report.afterLimitKmh)) / Peak \(Format.kmh.format(report.afterPeakKmh))",
                sollwert: "≤ Schwelle \(Format.kmh.format(report.thresholdKmh))",
                status: unlocked ? .erheblichAbweichend : .regelkonform,
                bewertung: unlocked
                    ? "Freigeschaltetes Tempo nach Geheimkombination sichtbar"
                    : "Nach Geheimkombination kein Tempo über Schwelle",
                erlaeuterung: report.summary,
                raw: nil
            )
        ]
    }

    // MARK: - Findings

    private static func buildFindings(facts: [MeasuredFact], trackMatch: TrackMatch) -> [Finding] {
        var findings: [Finding] = []

        // Keine Evidence-/Diff-Spiegelungen — die stehen schon als Klartext-Bullets bzw. Custom-FW-Finding.
        let critical = facts.filter {
            $0.status == .erheblichAbweichend
                && $0.group != .evidence
                && !$0.id.hasPrefix("evidence.")
                && !$0.id.hasPrefix("diff.")
                && !$0.id.hasPrefix("positive.")
                // Akku-Verschleiß ist kein Manipulationsbefund.
                && $0.group != .battery
        }
        for fact in critical {
            findings.append(Finding(
                id: "finding.\(fact.id)",
                severity: fact.status,
                title: fact.title,
                detail: fact.erlaeuterung + " " + fact.bewertung,
                relatedFactIds: [fact.id],
                trackHint: trackMatch.trackId
            ))
        }

        if trackMatch.trackId == .webapp || trackMatch.trackId == .shu || trackMatch.trackId == .shuDump {
            findings.append(Finding(
                id: "finding.track.\(trackMatch.trackId.rawValue)",
                severity: trackMatch.confidence > 0.6 ? .erheblichAbweichend : .abweichend,
                title: "Musterzuordnung: \(trackMatch.trackId.label)",
                detail: trackMatch.explanation,
                relatedFactIds: facts.filter { $0.status != .regelkonform }.map(\.id),
                trackHint: trackMatch.trackId
            ))
        }

        let snMismatch = facts.first { $0.id == "serial.display" && $0.status == .erheblichAbweichend }
        if let snMismatch {
            findings.append(Finding(
                id: "finding.sn.mismatch",
                severity: .erheblichAbweichend,
                title: "Seriennummer-Inkonsistenz",
                detail: "Angezeigte und erwartete Seriennummer stimmen nicht überein — typisches Merkmal parameterändernder Web-Apps.",
                relatedFactIds: [snMismatch.id],
                trackHint: .webapp
            ))
        }

        if let persistent = facts.first(where: { $0.id == "flag.persistent" && $0.status == .erheblichAbweichend }) {
            findings.append(Finding(
                id: "finding.persistent.tuning",
                severity: .erheblichAbweichend,
                title: "Persistente Tuning-Marker (Panic-resistent)",
                detail: persistent.bewertung + " — Soft-Unlock/Panic allein reicht zum Verstecken nicht.",
                relatedFactIds: [persistent.id],
                trackHint: .shu
            ))
        }

        if let reset = facts.first(where: {
            $0.id == "flag.session.reset" && ($0.status == .abweichend || $0.status == .erheblichAbweichend)
        }) {
            findings.append(Finding(
                id: "finding.session.reset",
                severity: reset.status,
                title: "Session-Unlock nach Ausschalten",
                detail: reset.bewertung + " " + reset.erlaeuterung,
                relatedFactIds: [reset.id, "flag.hidden", "flag.persistent"],
                trackHint: .shu
            ))
        }

        if let fw = facts.first(where: {
            $0.id == "fw.analysis" && ($0.status == .abweichend || $0.status == .erheblichAbweichend)
        }) {
            let related = facts.filter { $0.group == .firmware && $0.status != .regelkonform }.map(\.id)
            findings.append(Finding(
                id: "finding.firmware.analysis",
                severity: fw.status,
                title: "Firmware-Analyse auffällig",
                detail: fw.bewertung + " — Modulversionen und Katalogabgleich sind im Protokoll dokumentiert.",
                relatedFactIds: related.isEmpty ? [fw.id] : related,
                trackHint: trackMatch.trackId
            ))
        }

        if let custom = facts.first(where: {
            $0.id == "fw.custom.detect" && ($0.status == .abweichend || $0.status == .erheblichAbweichend)
        }) {
            let related = facts.filter {
                $0.id == "fw.custom.detect" || $0.id == "fw.custom.diff" || $0.id.hasPrefix("diff.")
            }.map(\.id)
            let diffFact = facts.first { $0.id == "fw.custom.diff" }
            findings.append(Finding(
                id: "finding.firmware.custom",
                severity: custom.status,
                title: custom.bewertung,
                detail: (diffFact?.bewertung ?? custom.erlaeuterung)
                    + " Gegenüberstellung: Auslese vs. Hersteller-Serie.",
                relatedFactIds: related,
                trackHint: trackMatch.trackId == .stock ? .webapp : trackMatch.trackId
            ))
        }

        return findings
    }

    // MARK: - EvidenceEngine findings (Anzeige der Engine-Ausgabe)

    /// Nur Meta-Findings — keine erneute Spiegelung der Klartext-Bullets/Marker/Attribution.
    private static func evidenceFindings(_ evidence: EvidenceAssessment) -> [Finding] {
        var findings: [Finding] = []
        for n in evidence.results.flatMap(\.neutralizations).prefix(4) {
            findings.append(Finding(
                id: "finding.evidence.neutral.\(n.ruleId)",
                severity: .regelkonform,
                title: "Neutralisierung \(n.ruleId)",
                detail: "\(n.classBefore.label) → \(n.classAfter.label): \(n.reason)",
                relatedFactIds: []
            ))
        }
        return findings
    }

    private static func enrichFactsWithRawCitations(
        _ facts: [MeasuredFact],
        reading: IntegrityReading,
        profile: ScooterProfile
    ) -> [MeasuredFact] {
        facts.map { fact in
            switch fact.id {
            case "serial.region":
                let sn = reading.serialDisplay ?? reading.serialVcu ?? "—"
                let raw = reading.rawRegisters.last(where: {
                    ["vcu_g3_sn", "dis_sn", "vcu_sn"].contains($0.name)
                })
                let citation: String
                if let raw {
                    citation = "\(raw.name) \(raw.address): Rohwert \(raw.valueHex); interpretiert als \(sn); Typ-Soll: \(profile.market == .de20 ? "DE 1CGB…" : (profile.market == .us37 ? "US 1CGC…" : "EU"))"
                } else {
                    citation = "SN-Quelle: \(sn); Typ-Soll: \(profile.market == .de20 ? "DE 1CGB…" : (profile.market == .us37 ? "US 1CGC…" : "EU"))"
                }
                return MeasuredFact(
                    id: fact.id,
                    group: fact.group,
                    title: fact.title,
                    auslesewert: fact.auslesewert,
                    sollwert: fact.sollwert,
                    status: fact.status,
                    bewertung: fact.bewertung,
                    erlaeuterung: citation,
                    raw: citation,
                    volatility: .persistent,
                    evidenceClass: fact.status == .erheblichAbweichend ? .indiz : .abweichung,
                    sourceBoard: raw.map { _ in "VCU/DIS" } ?? "SN",
                    sourceRegister: "0x10",
                    rawHex: raw?.valueHex,
                    resetsOnPowerOff: false
                )
            case "speed.limit", "speed.max", "speed.peak", "zero.start":
                let names: [String]
                switch fact.id {
                case "speed.peak": names = ["dis_trip_max", "tft_trip_max"]
                case "speed.max": names = ["vcu_g3_maxspd", "vcu_g3_edmax"]
                case "zero.start": names = ["vcu_g3_startspd"]
                default: names = ["vcu_g3_maxspd", "dis_limit", "vcu_g3_edmax"]
                }
                let raw = names.compactMap { name in reading.rawRegisters.last(where: { $0.name == name }) }.first
                let vol: MarkerVolatility = fact.id == "speed.peak" ? .semiPersistent : .persistent
                let citation: String
                if let raw {
                    citation = "\(raw.name) \(raw.address): Rohwert \(raw.valueHex)"
                        + (raw.valueDecoded.map { "; interpretiert als \($0)" } ?? "")
                        + "; Typ-Soll: \(fact.sollwert)"
                } else {
                    citation = fact.erlaeuterung
                }
                let enrichedClass: EvidenceClass = {
                    if fact.id == "zero.start" { return .indiz }
                    return fact.status == .erheblichAbweichend ? .indiz : .abweichung
                }()
                return MeasuredFact(
                    id: fact.id,
                    group: fact.group,
                    title: fact.title,
                    auslesewert: fact.auslesewert,
                    sollwert: fact.sollwert,
                    status: fact.status,
                    bewertung: fact.bewertung,
                    erlaeuterung: citation,
                    raw: citation,
                    volatility: vol,
                    evidenceClass: enrichedClass,
                    sourceBoard: raw?.name.split(separator: "_").first.map(String.init) ?? "VCU",
                    sourceRegister: raw?.address ?? "—",
                    rawHex: raw?.valueHex,
                    resetsOnPowerOff: vol != .persistent
                )
            default:
                return fact
            }
        }
    }

    // MARK: - Demo Registers

    private static func demoStockRegisters() -> [RawRegister] {
        [
            RawRegister(address: "0x20A0", name: "SpeedLimit", valueHex: "0x0014", valueDecoded: "20 km/h"),
            RawRegister(address: "0x20A2", name: "MaxSpeed", valueHex: "0x0014", valueDecoded: "20 km/h"),
            RawRegister(address: "0x2100", name: "SafeLock", valueHex: "0x01", valueDecoded: "enabled")
        ]
    }

    private static func demoWebappRegisters() -> [RawRegister] {
        demoStockRegisters() + [
            RawRegister(address: "0x20A0", index: 1, name: "SpeedLimitOverride", valueHex: "0x001F", valueDecoded: "31 km/h"),
            RawRegister(address: "0x3001", name: "DisplaySN", valueHex: "—", valueDecoded: "N4GSD2412XXXXXX"),
            RawRegister(address: "0x3002", name: "InternalSN", valueHex: "—", valueDecoded: "N4GSD9999YYYYYY", note: "SN-Mismatch")
        ]
    }

    private static func demoShuRegisters() -> [RawRegister] {
        [
            RawRegister(address: "0x20A0", name: "SpeedLimit", valueHex: "0x0023", valueDecoded: "35 km/h"),
            RawRegister(address: "0x20B0", name: "HiddenTuneFlag", valueHex: "0x01", valueDecoded: "1"),
            RawRegister(address: "0x20C0", name: "PanicMode", valueHex: "0x01", valueDecoded: "active"),
            RawRegister(address: "0x3100", name: "MCUSerial", valueHex: "—", valueDecoded: "N4GSU2301ZZZZZZ"),
            RawRegister(address: "0x3101", name: "UnboundRebound", valueHex: "0x01", valueDecoded: "true")
        ]
    }

    private static func demoShuDumpRegisters() -> [RawRegister] {
        var regs = demoShuRegisters()
        for i in 0..<20 {
            regs.append(RawRegister(
                address: String(format: "0x%04X", 0x4000 + i),
                index: i,
                name: "DumpReg_\(i)",
                valueHex: String(format: "0x%04X", i * 17),
                valueDecoded: "raw"
            ))
        }
        return regs
    }

    private static func sha256Hex(of string: String) -> String {
        let digest = SHA256.hash(data: Data(string.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
