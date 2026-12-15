import Foundation

// MARK: - Scooter Profile

/// Marktvariante: DE/L1e-B vs. EU 25 km/h vs. US.
///
/// **Wichtig:** `ratedMaxKmh` = typgenehmigte / rechtliche Bezugsgröße (Schild oft 20 km/h DE).
/// `stockInternalLimitKmh` = werkseitiger interner Speed-Parameter (Ninebot DE oft 22 km/h).
/// Manipulationsbewertung speicherter Limits nutzt die Serienreferenz, nicht pauschal die Typzahl.
enum ScooterMarket: String, Codable, Sendable {
    case de20
    case eu25
    /// US-Max-G3 (SN 1CGC…), typ. bis ~23 mph ≈ 37 km/h.
    case us37

    /// Typgenehmigung / bauartbedingte Höchstgeschwindigkeit (Schild / Recht).
    var ratedMaxKmh: Double {
        switch self {
        case .de20: return 20
        case .eu25: return 25
        case .us37: return 37
        }
    }

    /// Werkseitiges internes Max-Limit (gespeicherte Register), soweit für Ninebot-Familien bekannt.
    /// DE: typisch 22 km/h in `vcu_g3_maxspd` — **kein** Manipulationsindiz allein.
    var stockInternalLimitKmh: Double {
        switch self {
        case .de20: return 22
        case .eu25: return 25
        case .us37: return 37
        }
    }

    /// Ab hier: verdächtig über Serien-Internlimit (nicht über Typ 20).
    var tuningSuspectKmh: Double {
        switch self {
        case .de20: return 25
        case .eu25: return 27
        case .us37: return 40
        }
    }

    /// Ab hier: technisch eindeutige Freigabe über Serie.
    var tuningClearKmh: Double {
        switch self {
        case .de20: return 28
        case .eu25: return 32
        case .us37: return 45
        }
    }
}

enum ScooterFamily: String, CaseIterable, Codable, Sendable {
    case zt3Pro
    case maxG2
    case maxG30
    case maxG3
    case gt3
    case ninebotF
    case ninebotF3
    case ninebotE
    case ninebotD
    case xiaomiClassic
    case xiaomiRecent

    var title: String {
        switch self {
        case .zt3Pro: return "Ninebot ZT3 Pro"
        case .maxG2: return "Ninebot Max G2"
        case .maxG30: return "Ninebot Max G30"
        case .maxG3: return "Ninebot Max G3 / MAX3"
        case .gt3: return "Segway SuperScooter GT3"
        case .ninebotF: return "Ninebot F2 / F-Serie"
        case .ninebotF3: return "Ninebot F3 / F3 Pro"
        case .ninebotE: return "Ninebot E-Serie"
        case .ninebotD: return "Ninebot D-Serie"
        case .xiaomiClassic: return "Xiaomi M365 / Pro 2 / Essential"
        case .xiaomiRecent: return "Xiaomi Scooter 3 / 4"
        }
    }

    /// Kurzer Hinweis zur Auslese-Tiefe in der UI.
    var supportNote: String {
        switch self {
        case .maxG3:
            return "SHU-Parität Enc2: G3/x3-Karte + Deep (SHFW/UID/AirLock/Zellen) + Live. FW-Katalog DE/EU/US."
        case .gt3:
            return "SHU-Parität Enc2: G3/x3-Karte + Deep + Live (HW-ID 257). Kein eigener Serien-FW-Katalog."
        case .ninebotF3:
            return "SHU-Parität Enc2: G3/x3-Karte + Deep + Live. FW-Katalog F3 Pro (1EFH… / 1EFC…)."
        case .zt3Pro:
            return "SHU-Parität Enc2 Nordic/Gen2: G3/x3-Karte + Deep + Live (VCU zt3_*/MCU x3_*)."
        case .maxG2:
            return "SHU-Parität Enc2 Nordic/Gen2: Max-G2-CTRL-Karte (HW 131) + Deep (rRand/UID/FunBool/Zellen/AirLock 0x6E) + Live."
        case .ninebotD:
            return "SHU-Parität Enc2: D18/D28/D38-CTRL-Karte + Deep (UID/rRand/FunBool) + Live."
        case .maxG30:
            return "SHU-Parität: Proto2-Klartext (G30/Max) mit Legacy-DIS-Karte; Enc2-Fallback wenn Gerät AES spricht."
        case .ninebotF:
            return "SHU-Parität: Proto2-Klartext (F2/F-Serie) mit Legacy-DIS-Karte; Enc2-Fallback wenn verfügbar."
        case .ninebotE:
            return "SHU-Parität: Proto2-Klartext (E-Serie) mit Legacy-DIS-Karte; Enc2-Fallback wenn verfügbar."
        case .xiaomiClassic:
            return "SHU-Parität Xiaomi Klartext (55 AA): ESC/BLE/BMS inkl. Lock, Zellen, Live — M365 / Pro 2 / Essential / 1S."
        case .xiaomiRecent:
            return "Xiaomi 3/4/5/6: Klartext (55 AA) wie Classic inkl. Live/Zellen; 55 AB/Elliptic nur Erkennung (kein Dump)."
        }
    }

    /// Read-only Auslese-Ziel (SHU-Parität der Lesefelder, ohne Flash/Schreiben).
    var readoutSummary: String {
        switch self {
        case .maxG3, .ninebotF3, .zt3Pro, .gt3:
            return "Identität, FW, Limits/Gear, Odo/Trip, Batterie/Zellen, SHFW/UID/AirLock, Live"
        case .maxG2, .ninebotD:
            return "Identität, FW, Speed/Limit, Odo/Trip, Batterie/Zellen, SHFW/UID/FunBool/AirLock, Live"
        case .maxG30, .ninebotF, .ninebotE:
            return "Identität, FW, Speed/Limit, Odo, Batterie, Temp, Status — Proto2 oder Enc2"
        case .xiaomiClassic:
            return "ESC/BLE/BMS SN+FW, Speed/Limit, Odo, Batterie/Zellen, Lock, Live"
        case .xiaomiRecent:
            return "Wie Classic bei Klartext; Encrypted/Elliptic nur Erkennung ohne vollen Dump"
        }
    }
}

enum ScooterProfile: String, CaseIterable, Codable, Identifiable, Sendable {
    case zt3ProD
    case zt3ProE
    case maxG2D
    case maxG2E
    case maxG30D
    case maxG30E
    case maxG3D
    case maxG3E
    case maxG3US
    case gt3D
    case gt3E
    case ninebotFD
    case ninebotFE
    case ninebotF3D
    case ninebotF3E
    case ninebotED
    case ninebotEE
    case ninebotDD
    case ninebotDE
    case xiaomiClassicD
    case xiaomiClassicE
    case xiaomiRecentD
    case xiaomiRecentE

    var id: String { rawValue }

    var family: ScooterFamily {
        switch self {
        case .zt3ProD, .zt3ProE: return .zt3Pro
        case .maxG2D, .maxG2E: return .maxG2
        case .maxG30D, .maxG30E: return .maxG30
        case .maxG3D, .maxG3E, .maxG3US: return .maxG3
        case .gt3D, .gt3E: return .gt3
        case .ninebotFD, .ninebotFE: return .ninebotF
        case .ninebotF3D, .ninebotF3E: return .ninebotF3
        case .ninebotED, .ninebotEE: return .ninebotE
        case .ninebotDD, .ninebotDE: return .ninebotD
        case .xiaomiClassicD, .xiaomiClassicE: return .xiaomiClassic
        case .xiaomiRecentD, .xiaomiRecentE: return .xiaomiRecent
        }
    }

    var market: ScooterMarket {
        switch self {
        case .zt3ProD, .maxG2D, .maxG30D, .maxG3D, .gt3D, .ninebotFD, .ninebotF3D, .ninebotED, .ninebotDD,
             .xiaomiClassicD, .xiaomiRecentD:
            return .de20
        case .zt3ProE, .maxG2E, .maxG30E, .maxG3E, .gt3E, .ninebotFE, .ninebotF3E, .ninebotEE, .ninebotDE,
             .xiaomiClassicE, .xiaomiRecentE:
            return .eu25
        case .maxG3US:
            return .us37
        }
    }

    var label: String {
        "\(family.title) (\(Int(ratedMaxKmh)) km/h)"
    }

    var shortLabel: String {
        switch self {
        case .zt3ProD: return "ZT3 Pro D"
        case .zt3ProE: return "ZT3 Pro E"
        case .maxG2D: return "Max G2 D"
        case .maxG2E: return "Max G2 E"
        case .maxG30D: return "Max G30D"
        case .maxG30E: return "Max G30E"
        case .maxG3D: return "Max G3 / MAX3 D"
        case .maxG3E: return "Max G3 / MAX3 E"
        case .maxG3US: return "Max G3 / MAX3 US"
        case .gt3D: return "GT3 D"
        case .gt3E: return "GT3 E"
        case .ninebotFD: return "F2 / F-Serie D"
        case .ninebotFE: return "F2 / F-Serie E"
        case .ninebotF3D: return "F3 Pro D"
        case .ninebotF3E: return "F3 Pro E"
        case .ninebotED: return "E-Serie D"
        case .ninebotEE: return "E-Serie E"
        case .ninebotDD: return "D-Serie D"
        case .ninebotDE: return "D-Serie E"
        case .xiaomiClassicD: return "Xiaomi Classic D"
        case .xiaomiClassicE: return "Xiaomi Classic E"
        case .xiaomiRecentD: return "Xiaomi 3/4 D"
        case .xiaomiRecentE: return "Xiaomi 3/4 E"
        }
    }

    var ratedMaxKmh: Double { market.ratedMaxKmh }
    /// Werkseitiges internes Speed-Limit (Manipulationsschwelle für gespeicherte Register).
    var stockInternalLimitKmh: Double { market.stockInternalLimitKmh }
    var tuningSuspectKmh: Double { market.tuningSuspectKmh }
    var tuningClearKmh: Double { market.tuningClearKmh }

    /// Typische Seriennummer-Präfixe für werkseitige Zuordnung.
    var stockSerialHints: [String] {
        switch self {
        case .zt3ProD: return ["N2DT", "N2D"]
        case .zt3ProE: return ["N2ET", "N2E"]
        case .maxG2D: return ["N4GSD", "N4GS", "G2", "MAXG2"]
        case .maxG2E: return ["N4GSE", "N4GS", "G2", "MAXG2"]
        case .maxG30D: return ["N4GSD", "N4GS", "N4G"]
        case .maxG30E: return ["N4GSE", "N4GS", "N4G"]
        case .maxG3D: return ["1CGB", "MAX3", "G3"]
        case .maxG3E: return ["1CGE", "MAX3", "G3"]
        case .maxG3US: return ["1CGC", "MAX3", "G3", "US"]
        case .gt3D: return ["GT3", "SUPERSCOOTER", "NBW84"]
        case .gt3E: return ["GT3", "SUPERSCOOTER", "NBW84", "GT3E"]
        case .ninebotFD: return ["N2FS", "N2F", "F2"]
        case .ninebotFE: return ["N2FS", "N2F", "F2"]
        case .ninebotF3D: return ["1EFH", "1EFC", "N2FS", "N2F", "F3"]
        case .ninebotF3E: return ["1EFH", "1EFC", "N2FS", "N2F", "F3", "F3E"]
        case .ninebotED, .ninebotEE: return ["N2ES", "N2E", "E2", "E45", "E25"]
        case .ninebotDD: return ["N2DS", "N2D8", "D18", "D28", "D38"]
        case .ninebotDE: return ["N2DS", "N2D8", "D18", "D28", "D38"]
        case .xiaomiClassicD, .xiaomiClassicE:
            return ["16159", "25708", "M365", "PRO2", "1S", "ESSENTIAL"]
        case .xiaomiRecentD, .xiaomiRecentE:
            return ["MI3", "MI4", "XIAOMI", "PRO3", "PRO4"]
        }
    }

    /// Ninebot Enc2 vs. Xiaomi Klartext (55 AA). Xiaomi 3/4 ggf. verschlüsselt (55 AB) — dann eingeschränkt.
    var usesNinebotEnc2: Bool {
        switch family {
        case .zt3Pro, .maxG2, .maxG30, .maxG3, .gt3, .ninebotF, .ninebotF3, .ninebotE, .ninebotD:
            return true
        case .xiaomiClassic, .xiaomiRecent:
            return false
        }
    }

    /// Welche Registerkarte bei der Auslese verwendet wird.
    /// Max G3, F3 Pro, GT3 und ZT3 Pro teilen die Enc2-/x3-VCU-Karte (Limits, Trip-Peak, FW).
    var usesG3RegisterMap: Bool {
        family == .maxG3 || family == .ninebotF3 || family == .gt3 || family == .zt3Pro
    }

    /// Max G2 Enc2-CTRL-Karte (NootNooot HW 131).
    var usesG2RegisterMap: Bool {
        family == .maxG2
    }

    /// D18/D28/D38 Enc2-CTRL-Karte.
    var usesDRegisterMap: Bool {
        family == .ninebotD
    }

    /// Proto2-Klartext bevorzugen (G30 / F / E) — Enc2 trotzdem als Fallback.
    var prefersProto2Plain: Bool {
        switch family {
        case .maxG30, .ninebotF, .ninebotE:
            return true
        default:
            return false
        }
    }

    /// Moderne Ninebot-Boards: Enc2 primär über Nordic-UART mit Gen2 (Gen3 trennt oft die BLE-Verbindung).
    var prefersNordicEnc2Gen2: Bool {
        switch family {
        case .maxG3, .ninebotF3, .zt3Pro, .gt3, .maxG2, .ninebotD:
            return true
        case .maxG30, .ninebotF, .ninebotE, .xiaomiClassic, .xiaomiRecent:
            return false
        }
    }

    /// Serienmäßige höchste Leistungsstufe (nicht Eco/Drive/Sport-Label).
    /// F3 Pro / GT3 / ZT3 Pro: mehrere Fahrmodi ab Werk → max. Stufe 3 ist Serie; Max G3 DE typisch 1.
    /// Wichtig: `vcu_g3_gear` = aktueller Modus, nicht automatisch die Freigabe (`gearMax`).
    var stockMaxGear: Int {
        switch family {
        case .ninebotF3, .gt3, .zt3Pro:
            return 3
        case .maxG3:
            return market == .us37 ? 3 : 1
        default:
            return 1
        }
    }

    var legalText: String {
        let speedNote: String
        switch market {
        case .de20:
            speedNote = "bauartbedingter Höchstgeschwindigkeit 20 km/h (DE, eKFV; zulässig bis 22 km/h)"
        case .eu25:
            speedNote = "bauartbedingter Höchstgeschwindigkeit 25 km/h (EU)"
        case .us37:
            speedNote = "marktüblicher Höchstgeschwindigkeit ca. 37 km/h (US / ~23 mph)"
        }
        return """
        Soll-Profil für \(family.title) mit \(speedNote). \
        Abweichungen von werkseitigen Parametern können Betriebserlaubnis und \
        Versicherungsschutz beeinträchtigen. Die App liest nur Diagnosedaten und \
        verändert keine Fahrzeugparameter.
        """
    }

    /// Einheitliche Soll-Angabe für Bericht und Befunde, z. B. „zulässig bis 22 km/h (Nennwert 20 km/h)“.
    static func speedReference(_ profile: ScooterProfile) -> String {
        let allowed = Int(profile.stockInternalLimitKmh.rounded())
        let rated = Int(profile.ratedMaxKmh.rounded())
        return allowed == rated
            ? "zulässig bis \(allowed) km/h"
            : "zulässig bis \(allowed) km/h (Nennwert \(rated) km/h)"
    }

    static func profiles(in family: ScooterFamily) -> [ScooterProfile] {
        allCases.filter { $0.family == family }
    }

    /// Grobe Zuordnung aus Bluetooth-Namen / SN-Präfix (nur Vorschlag).
    static func suggested(fromBluetoothName name: String?, serial: String? = nil) -> ScooterProfile? {
        BleModelHint.recognize(bleName: name, serial: serial)?.profile
    }
}

// MARK: - Scan-time model recognition (SHU-ähnlich)

/// Erkennt Modell schon am BLE-Advertisement-Namen — ohne Verbindung.
/// Max G3: Namen beginnend mit „1C…“ (SHU / G3-Flasher-Konvention).
struct BleModelHint: Equatable, Sendable {
    let title: String
    let shortBadge: String
    let profile: ScooterProfile

    static func recognize(bleName: String?, serial: String? = nil) -> BleModelHint? {
        let rawParts = [bleName, serial].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard !rawParts.isEmpty else { return nil }

        let hay = rawParts.map { $0.uppercased() }.joined(separator: " ")
        let compact = String(hay.filter { $0.isLetter || $0.isNumber })

        // Fremdgeräte: keine Modellzuordnung nur wegen zufälliger Teilstrings (z. B. Shelly …F3…)
        let foreignBlock = ["SHELLY", "NUKI", "SONOS", "THERMOSTAT", "IPHONE", "IPAD", "AIRPOD"]
        if foreignBlock.contains(where: { hay.contains($0) || compact.contains($0) }) {
            return nil
        }

        // F3 Pro — SN/BLE-IDs „1EFH…“ (Fahrzeug/DIS), „1EFC…“ (VCU); vor generischem 1C…-G3
        if compact.hasPrefix("1EFH") || compact.hasPrefix("1EFC") || compact.hasPrefix("1EF") {
            let eu = hay.contains("F3E") || hay.contains("25 KM") || hay.contains("25KM")
                || hay.contains("25KMH")
            return BleModelHint(
                title: "Ninebot F3 Pro",
                shortBadge: "F3 Pro",
                profile: eu ? .ninebotF3E : .ninebotF3D
            )
        }

        // Segway SuperScooter GT3 — vor generischem „G3“ / 1C…-Max-G3
        if hay.contains("GT3") || hay.contains("SUPERSCOOTER") || compact.contains("NBW84")
            || hay.contains("GT3 PRO") || compact.contains("GT3PRO") {
            let eu = hay.contains("GT3E") || hay.contains("25 KM") || hay.contains("25KM")
                || hay.contains("25KMH")
            return BleModelHint(
                title: "Segway SuperScooter GT3",
                shortBadge: "GT3",
                profile: eu ? .gt3E : .gt3D
            )
        }

        // Max G3 / MAX3 — BLE-IDs wie „1CGBF2531C0230“ (ohne „G3“ im Klartext)
        if compact.hasPrefix("1CGB") {
            return BleModelHint(title: "Ninebot Max G3", shortBadge: "Max G3", profile: .maxG3D)
        }
        if compact.hasPrefix("1CGE") {
            return BleModelHint(title: "Ninebot Max G3", shortBadge: "Max G3", profile: .maxG3E)
        }
        if compact.hasPrefix("1CGC") {
            return BleModelHint(title: "Ninebot Max G3 US", shortBadge: "Max G3 US", profile: .maxG3US)
        }
        if compact.hasPrefix("1CGD") || compact.hasPrefix("1C") {
            // 1CGD = RU / sonstige 1C… — G3-Karte, DE-Soll nur als Fallback
            return BleModelHint(title: "Ninebot Max G3", shortBadge: "Max G3", profile: .maxG3D)
        }
        if hay.contains("MAX3") || hay.contains("MAX G3") || hay.contains("G3 PLUS")
            || hay.contains("XN4B")
            || hay.range(of: #"\bG3\b"#, options: .regularExpression) != nil {
            let eu = hay.contains("G3E") || hay.contains("25 KM") || hay.contains("25KM")
            let profile: ScooterProfile = eu ? .maxG3E : .maxG3D
            return BleModelHint(title: "Ninebot Max G3", shortBadge: "Max G3", profile: profile)
        }

        if hay.contains("ZT3") || hay.hasPrefix("N2DT") || hay.hasPrefix("N2ET")
            || compact.hasPrefix("N2DT") || compact.hasPrefix("N2ET") {
            let eu = hay.contains("N2E") || hay.contains("25")
            return BleModelHint(
                title: "Ninebot ZT3 Pro",
                shortBadge: "ZT3 Pro",
                profile: eu ? .zt3ProE : .zt3ProD
            )
        }

        // Max G2 vor G30, damit „G2“ nicht als G30 landet
        if hay.contains("MAX G2") || hay.contains("MAXG2")
            || hay.range(of: #"\bG2\b"#, options: .regularExpression) != nil {
            let eu = hay.contains("G2E") || hay.contains("25 KM") || hay.contains("25KM")
            return BleModelHint(
                title: "Ninebot Max G2",
                shortBadge: "Max G2",
                profile: eu ? .maxG2E : .maxG2D
            )
        }

        if hay.contains("G30") || hay.contains("N4GS") || compact.hasPrefix("N4GS")
            || (hay.contains("MAX") && !hay.contains("MAX3") && !hay.contains("MAXG2") && !compact.hasPrefix("1C")) {
            let eu = hay.contains("G30E") || hay.contains("N4GSE")
            return BleModelHint(
                title: "Ninebot Max G30",
                shortBadge: "Max G30",
                profile: eu ? .maxG30E : .maxG30D
            )
        }

        // F3 / F3 Pro vor generischem F2 — nicht in Hex-Fragmenten (z. B. Shelly …F3CF…)
        if hay.range(of: #"(?<![0-9A-F])F3(?![0-9A-F])"#, options: .regularExpression) != nil
            || hay.contains("NINEBOT F3") || hay.contains("SEGWAY F3") {
            let eu = hay.contains("F3E") || hay.contains("25 KM") || hay.contains("25KM")
            return BleModelHint(
                title: "Ninebot F3 Pro",
                shortBadge: "F3 Pro",
                profile: eu ? .ninebotF3E : .ninebotF3D
            )
        }

        if hay.range(of: #"\bF[24]0\b"#, options: .regularExpression) != nil
            || hay.range(of: #"(?<![0-9A-F])F2(?![0-9A-F])"#, options: .regularExpression) != nil
            || hay.contains("NINEBOT F2") || hay.contains("SEGWAY F2") {
            let eu = hay.contains("F25") || hay.contains("F2E") || hay.contains("25")
            return BleModelHint(
                title: "Ninebot F2 / F-Serie",
                shortBadge: "F2",
                profile: eu ? .ninebotFE : .ninebotFD
            )
        }

        // E-Serie (nicht mit N2ET/ZT3 verwechseln — ZT3 bereits oben)
        if hay.range(of: #"\bE(2[0-9]|4[0-9]|5[0-9])\b"#, options: .regularExpression) != nil
            || hay.contains("E-SERIES") || hay.contains("E SERIE")
            || compact.hasPrefix("N2ES") {
            let eu = hay.contains("25") || hay.contains("E25") || hay.contains("E45E")
            return BleModelHint(
                title: "Ninebot E-Serie",
                shortBadge: "E-Serie",
                profile: eu ? .ninebotEE : .ninebotED
            )
        }

        if hay.contains("D18") || hay.contains("D28") || hay.contains("D38") || hay.contains("D-SERIES") {
            let eu = hay.contains("25") || hay.contains("D28E") || hay.contains("D38E")
            return BleModelHint(
                title: "Ninebot D-Serie",
                shortBadge: "D-Serie",
                profile: eu ? .ninebotDE : .ninebotDD
            )
        }

        // Mi-Home-Geräte-IDs: „xiaomi.scooter.6“ = Electric Scooter 6 usw.
        if hay.contains("XIAOMI.SCOOTER") || compact.hasPrefix("XIAOMISCOOTER")
            || hay.contains("MISCOOTER") {
            let eu = hay.contains("25 KM") || hay.contains("25KM") || hay.contains("25KMH")
            if hay.contains("SCOOTER.6") || hay.contains("SCOOTER 6") || compact.contains("SCOOTER6") {
                return BleModelHint(
                    title: "Xiaomi Electric Scooter 6",
                    shortBadge: "Xiaomi 6",
                    profile: eu ? .xiaomiRecentE : .xiaomiRecentD
                )
            }
            if hay.contains("SCOOTER.5") || hay.contains("SCOOTER 5") || compact.contains("SCOOTER5")
                || hay.contains("SCOOTER.4") || hay.contains("SCOOTER 4") || compact.contains("SCOOTER4")
                || hay.contains("SCOOTER.3") || hay.contains("SCOOTER 3") || compact.contains("SCOOTER3") {
                return BleModelHint(
                    title: "Xiaomi Scooter 3 / 4 / 5",
                    shortBadge: "Xiaomi 3–5",
                    profile: eu ? .xiaomiRecentE : .xiaomiRecentD
                )
            }
            return BleModelHint(
                title: "Xiaomi E-Scooter",
                shortBadge: "Xiaomi",
                profile: eu ? .xiaomiRecentE : .xiaomiRecentD
            )
        }

        if hay.contains("SCOOTER 3") || hay.contains("SCOOTER 4") || hay.contains("SCOOTER 5")
            || hay.contains("SCOOTER 6") || hay.contains("MI3") || hay.contains("MI4")
            || hay.contains("PRO 3") || hay.contains("PRO3") || hay.contains("PRO 4") || hay.contains("PRO4") {
            let eu = hay.contains("25")
            let isSix = hay.contains("SCOOTER 6")
            return BleModelHint(
                title: isSix ? "Xiaomi Electric Scooter 6" : "Xiaomi Scooter 3 / 4",
                shortBadge: isSix ? "Xiaomi 6" : "Xiaomi 3/4",
                profile: eu ? .xiaomiRecentE : .xiaomiRecentD
            )
        }

        if hay.contains("PRO 2") || hay.contains("PRO2") || hay.contains("M365")
            || hay.contains("1S") || hay.contains("ESSENTIAL") {
            let eu = hay.contains("25")
            return BleModelHint(
                title: "Xiaomi M365 / Pro 2 / Essential",
                shortBadge: "Xiaomi",
                profile: eu ? .xiaomiClassicE : .xiaomiClassicD
            )
        }

        return nil
    }

    /// Kompakte BLE-Serien-ID (z. B. Max-G3-Advertisement), sonst nil.
    static func compactScooterId(from bleName: String?) -> String? {
        guard let bleName else { return nil }
        let trimmed = bleName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("Ohne Namen") else { return nil }
        let compact = String(trimmed.uppercased().filter { $0.isLetter || $0.isNumber })
        guard compact.count >= 8, compact.count <= 20 else { return nil }
        if compact.hasPrefix("1C") || compact.hasPrefix("1EF") { return compact }
        if compact.first?.isNumber == true, compact.allSatisfy({ $0.isLetter || $0.isNumber }) {
            return compact
        }
        return nil
    }
}

// MARK: - Fact Status & Verdict

enum FactStatus: String, Codable, CaseIterable, Sendable {
    case regelkonform = "regelkonform"
    case abweichend = "abweichend"
    case erheblichAbweichend = "erheblich abweichend"
    case nichtFeststellbar = "nicht feststellbar"

    var label: String { rawValue }

    var sortOrder: Int {
        switch self {
        case .regelkonform: return 0
        case .abweichend: return 1
        case .erheblichAbweichend: return 2
        case .nichtFeststellbar: return 3
        }
    }
}

enum VerdictLevel: String, Codable, CaseIterable, Sendable {
    case stock
    /// Früher `watch`.
    case auffaellig = "auffaellig"
    case hinweise
    /// Früher `tuned` — technisch eindeutige Abweichung.
    case eindeutig = "eindeutig"

    var label: String {
        switch self {
        // Nie „Serienzustand bestätigt“: modifizierte Firmware kann Originalwerte vortäuschen.
        case .stock: return "Keine Veränderung gefunden"
        case .auffaellig: return "auffällig"
        case .hinweise: return "Manipulationshinweise"
        case .eindeutig: return "technisch eindeutige Abweichung"
        }
    }

    var laymanText: String {
        switch self {
        case .stock:
            return "Kurz: Keine Veränderung gefunden — die gelesenen Werte passen zum Serienprofil. Eine verschleierte Firmware lässt sich nie ganz ausschließen."
        case .auffaellig:
            return "Kurz: Einzelne Auffälligkeiten — noch kein klarer Nachweis für eine Veränderung."
        case .hinweise:
            return "Kurz: Mehrere Hinweise sprechen zusammen dafür, dass der Serienzustand verändert wurde."
        case .eindeutig:
            return "Kurz: Mindestens ein klarer technischer Punkt weicht vom Serienzustand ab — Details unten."
        }
    }

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        switch raw {
        case "stock": self = .stock
        case "watch", "auffaellig", "Auffälligkeiten": self = .auffaellig
        case "hinweise", "Manipulationshinweise": self = .hinweise
        case "tuned", "eindeutig", "Manipuliert / getunt": self = .eindeutig
        default:
            self = VerdictLevel(rawValue: raw) ?? .stock
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(rawValue)
    }
}

/// Frühere Auslese derselben SN mit freigeschaltetem Tempo (für Nachweis nach Ausschalten).
struct PriorUnlockEvidence: Sendable, Equatable {
    let protocolNumber: String
    let createdAt: Date
    let peakSpeedKmh: Double?
    let speedLimitKmh: Double?
    let speedMaxKmh: Double?
    let verdict: VerdictLevel?
    let hiddenTuningDetected: Bool?

    var observedTempoKmh: Double {
        max(peakSpeedKmh ?? 0, speedLimitKmh ?? 0, speedMaxKmh ?? 0)
    }

    func showsUnlock(threshold: Double) -> Bool {
        observedTempoKmh >= threshold
            || hiddenTuningDetected == true
            || verdict == .eindeutig
            || verdict == .hinweise
    }
}

/// Geheimkombination eingeben → erneut auslesen → Höchstgeschwindigkeiten sichern.
struct UnlockRescanReport: Codable, Hashable, Sendable {
    let unlockCode: String
    let thresholdKmh: Double
    let beforeLimitKmh: Double?
    let beforePeakKmh: Double?
    let afterLimitKmh: Double?
    let afterPeakKmh: Double?
    let summary: String

    static func make(
        unlockCode: String,
        thresholdKmh: Double,
        before: IntegrityReading,
        after: IntegrityReading
    ) -> UnlockRescanReport {
        let beforeLimit = before.speedLimitKmh ?? before.speedMaxKmh
        let afterLimit = after.speedLimitKmh ?? after.speedMaxKmh
        let beforePeak = before.peakSpeedKmh
        let afterPeak = after.peakSpeedKmh
        let afterTempo = max(afterLimit ?? 0, afterPeak ?? 0)
        let summary: String
        if afterTempo >= thresholdKmh {
            summary = "Nach Entsperrcode „\(unlockCode)“ erneut ausgelesen: freigeschaltetes Tempo \(Format.kmh.format(afterTempo)) (Limit \(Format.kmh.format(afterLimit)), Peak \(Format.kmh.format(afterPeak)))."
        } else {
            summary = "Nach Entsperrcode „\(unlockCode)“ erneut ausgelesen — freigeschaltetes Tempo ≥ \(Int(thresholdKmh)) km/h nicht sichtbar (Limit \(Format.kmh.format(afterLimit)), Peak \(Format.kmh.format(afterPeak)))."
        }
        return UnlockRescanReport(
            unlockCode: unlockCode,
            thresholdKmh: thresholdKmh,
            beforeLimitKmh: beforeLimit,
            beforePeakKmh: beforePeak,
            afterLimitKmh: afterLimit,
            afterPeakKmh: afterPeak,
            summary: summary
        )
    }
}

// MARK: - Display Format

enum Format: String, Codable, Sendable {
    case kmh
    case num
    case km
    case minutes
    case code

    func format(_ value: String?) -> String {
        guard let value, !value.isEmpty else { return "—" }
        switch self {
        case .kmh: return "\(value) km/h"
        case .num: return value
        case .km: return "\(value) km"
        case .minutes: return "\(value) min"
        case .code: return value
        }
    }

    func format(_ value: Double?) -> String {
        guard let value else { return "—" }
        switch self {
        case .kmh: return String(format: "%.1f km/h", value)
        case .num: return String(format: "%.0f", value)
        case .km: return String(format: "%.1f km", value)
        case .minutes: return String(format: "%.0f min", value)
        case .code: return String(format: "%.0f", value)
        }
    }

    func format(_ value: Int?) -> String {
        guard let value else { return "—" }
        switch self {
        case .kmh: return "\(value) km/h"
        case .num: return "\(value)"
        case .km: return "\(value) km"
        case .minutes: return "\(value) min"
        case .code: return "\(value)"
        }
    }
}

enum SerialRegion: String, Codable, CaseIterable, Sendable {
    case eu = "EU"
    case de = "DE"
    case us = "US"
    case cn = "CN"
    case unknown = "unbekannt"

    var label: String {
        switch self {
        case .eu: return "Europa (EU)"
        case .de: return "Deutschland (DE)"
        case .us: return "USA (US)"
        case .cn: return "China (CN)"
        case .unknown: return "Nicht zuordenbar"
        }
    }
}

// MARK: - Raw Register

struct RawRegister: Identifiable, Codable, Hashable, Sendable {
    var id: String { "\(address)-\(index)" }
    let address: String
    let index: Int
    let name: String
    let valueHex: String
    let valueDecoded: String?
    let note: String?

    init(
        address: String,
        index: Int = 0,
        name: String,
        valueHex: String,
        valueDecoded: String? = nil,
        note: String? = nil
    ) {
        self.address = address
        self.index = index
        self.name = name
        self.valueHex = valueHex
        self.valueDecoded = valueDecoded
        self.note = note
    }
}

// MARK: - Integrity Reading

struct IntegrityReading: Codable, Hashable, Sendable {
    // Seriennummern
    var serialDisplay: String?
    var serialExpected: String?
    var serialMcu: String?
    var serialBle: String?
    var serialBms: String?
    var serialVcu: String?

    // Geschwindigkeiten
    var speedCurrentKmh: Double?
    var speedMaxKmh: Double?
    var speedRatedKmh: Double?
    var speedLimitKmh: Double?
    var peakSpeedKmh: Double?
    /// Anfahr-/Kickstart-Schwelle (VCU rStartSpeed). 0 = Zero Start aktiv.
    var startSpeedKmh: Double?

    // Kilometerstände / Fahrzeiten
    var odometerKm: Double?
    var tripKm: Double?
    var remainKm: Double?
    var rideTimeMinutes: Int?
    var totalRideTimeMinutes: Int?
    var chargeCycles: Int?

    // Firmware
    var fwMcu: String?
    /// VCU-seitiger MCU-Versions-Feedbackwert (`g3_mcu_fw_fb` / Reg 22-18) — nicht die MCU-Primärversion.
    var fwMcuFeedback: String?
    var fwBle: String?
    var fwBms: String?
    var fwVcu: String?
    var fwEsc: String?
    var fwAppCustom: Bool?

    // Batterie
    var batteryPercent: Int?
    var batteryVoltage: Double?
    var batteryCurrent: Double?
    var batteryHealth: Int?
    var batteryTempC: Double?

    // Temperaturen
    var mcuTempC: Double?
    var motorTempC: Double?

    // Fehler / Alarm
    var errorCode: String?
    var alarmCode: String?
    var errorActive: Bool?

    // Leistung
    var peakPowerW: Double?

    // Flags
    var panicModeActive: Bool?
    var hiddenTuningDetected: Bool?
    var safeLockActive: Bool?
    var unboundRebound: Bool?

    // Sonstiges
    var physicalMarks: [String]
    var gearMode: Int?
    var gearMax: Int?
    /// S-/E-/D-Gang-Limits (VCU 0x6E / 0x79 / 0x7A) — nur Dokumentation.
    var gearLimitS: Int?
    var gearLimitE: Int?
    var gearLimitD: Int?
    /// Config-Flags als Hex (Bool/Fun/Enc) — nur Lesen, nie Schreiben.
    var configBoolHex: String?
    var configFunHex: String?
    var configFun2Hex: String?
    var configFun3Hex: String?
    var configEncFlagHex: String?
    var protocolGen: Int?
    /// Erkanntes BLE-Protokoll: `ninebotEnc2` | `xiaomiPlain` | `xiaomiEncrypted`
    var bleStack: String?
    var evidenceSha256: String?
    var rawRegisters: [RawRegister]
    var liveBoards: [String]
    /// SHU-ähnliche Deep-Auslese (SHFW/UID/AirLock-Rohwerte) — nur Lesen.
    var deepStatus: DeepStatusSnapshot?
    /// Fremd-Controller (VESC-Antwort) und VESC-typische Funkmodule in der Nähe — nur Lesen.
    var foreignController: ForeignControllerSnapshot? = nil

    init(
        serialDisplay: String? = nil,
        serialExpected: String? = nil,
        serialMcu: String? = nil,
        serialBle: String? = nil,
        serialBms: String? = nil,
        serialVcu: String? = nil,
        speedCurrentKmh: Double? = nil,
        speedMaxKmh: Double? = nil,
        speedRatedKmh: Double? = nil,
        speedLimitKmh: Double? = nil,
        peakSpeedKmh: Double? = nil,
        startSpeedKmh: Double? = nil,
        odometerKm: Double? = nil,
        tripKm: Double? = nil,
        remainKm: Double? = nil,
        rideTimeMinutes: Int? = nil,
        totalRideTimeMinutes: Int? = nil,
        chargeCycles: Int? = nil,
        fwMcu: String? = nil,
        fwMcuFeedback: String? = nil,
        fwBle: String? = nil,
        fwBms: String? = nil,
        fwVcu: String? = nil,
        fwEsc: String? = nil,
        fwAppCustom: Bool? = nil,
        batteryPercent: Int? = nil,
        batteryVoltage: Double? = nil,
        batteryCurrent: Double? = nil,
        batteryHealth: Int? = nil,
        batteryTempC: Double? = nil,
        mcuTempC: Double? = nil,
        motorTempC: Double? = nil,
        errorCode: String? = nil,
        alarmCode: String? = nil,
        errorActive: Bool? = nil,
        peakPowerW: Double? = nil,
        panicModeActive: Bool? = nil,
        hiddenTuningDetected: Bool? = nil,
        safeLockActive: Bool? = nil,
        unboundRebound: Bool? = nil,
        physicalMarks: [String] = [],
        gearMode: Int? = nil,
        gearMax: Int? = nil,
        gearLimitS: Int? = nil,
        gearLimitE: Int? = nil,
        gearLimitD: Int? = nil,
        configBoolHex: String? = nil,
        configFunHex: String? = nil,
        configFun2Hex: String? = nil,
        configFun3Hex: String? = nil,
        configEncFlagHex: String? = nil,
        protocolGen: Int? = nil,
        bleStack: String? = nil,
        evidenceSha256: String? = nil,
        rawRegisters: [RawRegister] = [],
        liveBoards: [String] = [],
        deepStatus: DeepStatusSnapshot? = nil
    ) {
        self.serialDisplay = serialDisplay
        self.serialExpected = serialExpected
        self.serialMcu = serialMcu
        self.serialBle = serialBle
        self.serialBms = serialBms
        self.serialVcu = serialVcu
        self.speedCurrentKmh = speedCurrentKmh
        self.speedMaxKmh = speedMaxKmh
        self.speedRatedKmh = speedRatedKmh
        self.speedLimitKmh = speedLimitKmh
        self.peakSpeedKmh = peakSpeedKmh
        self.startSpeedKmh = startSpeedKmh
        self.odometerKm = odometerKm
        self.tripKm = tripKm
        self.remainKm = remainKm
        self.rideTimeMinutes = rideTimeMinutes
        self.totalRideTimeMinutes = totalRideTimeMinutes
        self.chargeCycles = chargeCycles
        self.fwMcu = fwMcu
        self.fwMcuFeedback = fwMcuFeedback
        self.fwBle = fwBle
        self.fwBms = fwBms
        self.fwVcu = fwVcu
        self.fwEsc = fwEsc
        self.fwAppCustom = fwAppCustom
        self.batteryPercent = batteryPercent
        self.batteryVoltage = batteryVoltage
        self.batteryCurrent = batteryCurrent
        self.batteryHealth = batteryHealth
        self.batteryTempC = batteryTempC
        self.mcuTempC = mcuTempC
        self.motorTempC = motorTempC
        self.errorCode = errorCode
        self.alarmCode = alarmCode
        self.errorActive = errorActive
        self.peakPowerW = peakPowerW
        self.panicModeActive = panicModeActive
        self.hiddenTuningDetected = hiddenTuningDetected
        self.safeLockActive = safeLockActive
        self.unboundRebound = unboundRebound
        self.physicalMarks = physicalMarks
        self.gearMode = gearMode
        self.gearMax = gearMax
        self.gearLimitS = gearLimitS
        self.gearLimitE = gearLimitE
        self.gearLimitD = gearLimitD
        self.configBoolHex = configBoolHex
        self.configFunHex = configFunHex
        self.configFun2Hex = configFun2Hex
        self.configFun3Hex = configFun3Hex
        self.configEncFlagHex = configEncFlagHex
        self.protocolGen = protocolGen
        self.bleStack = bleStack
        self.evidenceSha256 = evidenceSha256
        self.rawRegisters = rawRegisters
        self.liveBoards = liveBoards
        self.deepStatus = deepStatus
    }
}

// MARK: - Tracks

enum TrackId: String, Codable, CaseIterable, Sendable {
    case stock
    case webapp
    case shu
    case shuDump = "shu_dump"
    case unknown

    var label: String {
        switch self {
        case .stock: return "Serienkonfiguration"
        case .webapp: return "Web-App-Tuning"
        case .shu: return "SHU-Tuning"
        case .shuDump: return "SHU-Dump / Vollauslese"
        case .unknown: return "Nicht klassifiziert"
        }
    }
}

struct TrackMatch: Codable, Hashable, Sendable {
    let trackId: TrackId
    let confidence: Double
    let matchedPatterns: [String]
    let explanation: String

    init(trackId: TrackId, confidence: Double, matchedPatterns: [String], explanation: String = "") {
        self.trackId = trackId
        self.confidence = min(1.0, max(0.0, confidence))
        self.matchedPatterns = matchedPatterns
        self.explanation = explanation
    }
}

// MARK: - Facts & Findings

enum FactGroup: String, Codable, CaseIterable, Sendable {
    case serial = "Seriennummern"
    case speed = "Geschwindigkeit"
    case firmware = "Firmware"
    case config = "Konfiguration"
    case odometer = "Kilometerstand"
    case battery = "Batterie"
    case temperature = "Temperatur"
    case error = "Fehler / Alarm"
    case flags = "Sicherheitsflags"
    case proto = "Protokoll"
    case integrity = "Integrität"
    case physical = "Physische Merkmale"
    case boards = "Steuergeräte"
    case history = "Fahrhistorie"
    case gear = "Fahrmodus"
    case evidence = "Bewertung & Verlauf"
}

struct MeasuredFact: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let group: FactGroup
    let title: String
    let auslesewert: String
    let sollwert: String
    let status: FactStatus
    let bewertung: String
    let erlaeuterung: String
    let raw: String?
    /// Persistenzklasse für Analyseberichte (optional).
    let volatility: MarkerVolatility?
    let evidenceClass: EvidenceClass?
    let sourceBoard: String?
    let sourceRegister: String?
    let rawHex: String?
    let resetsOnPowerOff: Bool?

    init(
        id: String,
        group: FactGroup,
        title: String,
        auslesewert: String,
        sollwert: String,
        status: FactStatus,
        bewertung: String,
        erlaeuterung: String,
        raw: String? = nil,
        volatility: MarkerVolatility? = nil,
        evidenceClass: EvidenceClass? = nil,
        sourceBoard: String? = nil,
        sourceRegister: String? = nil,
        rawHex: String? = nil,
        resetsOnPowerOff: Bool? = nil
    ) {
        self.id = id
        self.group = group
        self.title = title
        self.auslesewert = auslesewert
        self.sollwert = sollwert
        self.status = status
        self.bewertung = bewertung
        self.erlaeuterung = erlaeuterung
        self.raw = raw
        self.volatility = volatility
        self.evidenceClass = evidenceClass
        self.sourceBoard = sourceBoard
        self.sourceRegister = sourceRegister
        self.rawHex = rawHex
        self.resetsOnPowerOff = resetsOnPowerOff
    }
}

struct Finding: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let severity: FactStatus
    let title: String
    let detail: String
    let relatedFactIds: [String]
    let trackHint: TrackId?

    init(
        id: String,
        severity: FactStatus,
        title: String,
        detail: String,
        relatedFactIds: [String] = [],
        trackHint: TrackId? = nil
    ) {
        self.id = id
        self.severity = severity
        self.title = title
        self.detail = detail
        self.relatedFactIds = relatedFactIds
        self.trackHint = trackHint
    }
}

// MARK: - Results & Session

struct IntegrityResult: Codable, Hashable, Sendable {
    let sessionId: UUID
    let profile: ScooterProfile
    let reading: IntegrityReading
    let facts: [MeasuredFact]
    let factGroups: [FactGroup: [MeasuredFact]]
    let findings: [Finding]
    let trackMatch: TrackMatch
    let score: Int
    let verdict: VerdictLevel
    let evidence: EvidenceAssessment
    let analyzedAt: Date
    let disclaimer: String
    /// Geheimkombination → erneute Auslese der Höchstgeschwindigkeiten.
    let unlockRescan: UnlockRescanReport?

    init(
        sessionId: UUID,
        profile: ScooterProfile,
        reading: IntegrityReading,
        facts: [MeasuredFact],
        findings: [Finding],
        trackMatch: TrackMatch,
        score: Int,
        verdict: VerdictLevel,
        evidence: EvidenceAssessment = .empty,
        analyzedAt: Date = Date(),
        disclaimer: String = IntegrityResult.defaultDisclaimer,
        unlockRescan: UnlockRescanReport? = nil
    ) {
        self.sessionId = sessionId
        self.profile = profile
        self.reading = reading
        self.facts = facts
        self.factGroups = Dictionary(grouping: facts, by: \.group)
        self.findings = findings
        self.trackMatch = trackMatch
        self.score = min(100, max(0, score))
        self.verdict = verdict
        self.evidence = evidence
        self.analyzedAt = analyzedAt
        self.disclaimer = disclaimer
        self.unlockRescan = unlockRescan
    }

    enum CodingKeys: String, CodingKey {
        case sessionId, profile, reading, facts, factGroups, findings
        case trackMatch, score, verdict, evidence, analyzedAt, disclaimer, unlockRescan
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sessionId = try c.decode(UUID.self, forKey: .sessionId)
        profile = try c.decode(ScooterProfile.self, forKey: .profile)
        reading = try c.decode(IntegrityReading.self, forKey: .reading)
        facts = try c.decode([MeasuredFact].self, forKey: .facts)
        if let groups = try c.decodeIfPresent([FactGroup: [MeasuredFact]].self, forKey: .factGroups) {
            factGroups = groups
        } else {
            factGroups = Dictionary(grouping: facts, by: \.group)
        }
        findings = try c.decode([Finding].self, forKey: .findings)
        trackMatch = try c.decode(TrackMatch.self, forKey: .trackMatch)
        score = try c.decode(Int.self, forKey: .score)
        verdict = try c.decode(VerdictLevel.self, forKey: .verdict)
        evidence = try c.decodeIfPresent(EvidenceAssessment.self, forKey: .evidence) ?? .empty
        analyzedAt = try c.decodeIfPresent(Date.self, forKey: .analyzedAt) ?? Date()
        disclaimer = try c.decodeIfPresent(String.self, forKey: .disclaimer) ?? IntegrityResult.defaultDisclaimer
        unlockRescan = try c.decodeIfPresent(UnlockRescanReport.self, forKey: .unlockRescan)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(sessionId, forKey: .sessionId)
        try c.encode(profile, forKey: .profile)
        try c.encode(reading, forKey: .reading)
        try c.encode(facts, forKey: .facts)
        try c.encode(factGroups, forKey: .factGroups)
        try c.encode(findings, forKey: .findings)
        try c.encode(trackMatch, forKey: .trackMatch)
        try c.encode(score, forKey: .score)
        try c.encode(verdict, forKey: .verdict)
        try c.encode(evidence, forKey: .evidence)
        try c.encode(analyzedAt, forKey: .analyzedAt)
        try c.encode(disclaimer, forKey: .disclaimer)
        try c.encodeIfPresent(unlockRescan, forKey: .unlockRescan)
    }

    static let defaultDisclaimer = """
    Dieses Protokoll wurde ausschließlich auf Basis einer schreibgeschützten Auslesung erstellt. \
    Es erfolgt keine Veränderung von Fahrzeugparametern. Die Bewertung ersetzt keine amtliche \
    Begutachtung, Typgenehmigungsprüfung oder Sachverständigenbegutachtung im Sinne der \
    Straßenverkehrs-Zulassungs-Ordnung (StVZO). Die Bewertung gewichtet Marker nach Persistenz \
    und technischer Einordnung (Info / Abweichung / Manipulationsindiz / starker Manipulationshinweis). \
    Der Score (Seriennähe 0–100: hoch = unauffällig, niedrig = eher getunt) verdichtet Feststellungen nur; das Kurzurteil folgt festen Regeln und nicht dem Score. Flüchtige Session-Marker \
    allein begründen keinen Manipulationshinweis.
    """
}

struct ProtocolSubject: Codable, Hashable, Sendable {
    var lastName: String?
    var firstName: String?
    var birthDate: Date?
    var licensePlate: String?

    static let empty = ProtocolSubject()

    var isEmpty: Bool {
        normalized(lastName) == nil
            && normalized(firstName) == nil
            && birthDate == nil
            && normalized(licensePlate) == nil
    }

    /// „Max Mustermann“ oder nil.
    var displayName: String? {
        let parts = [normalized(firstName), normalized(lastName)].compactMap { $0 }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: " ")
    }

    /// Kurze Zeile für Verlauf / PDF-Kopf.
    var summaryLine: String? {
        var parts: [String] = []
        if let name = displayName { parts.append(name) }
        if let birth = birthDate {
            parts.append(Self.birthFormatter.string(from: birth))
        }
        if let plate = normalized(licensePlate) {
            parts.append(plate)
        }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: " · ")
    }

    func sanitized() -> ProtocolSubject {
        ProtocolSubject(
            lastName: normalized(lastName),
            firstName: normalized(firstName),
            birthDate: birthDate,
            licensePlate: normalized(licensePlate)?.uppercased()
        )
    }

    private func normalized(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static let birthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()
}

struct CheckSession: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    var profile: ScooterProfile
    var reading: IntegrityReading
    var result: IntegrityResult?
    let createdAt: Date
    var protocolNumber: String
    /// Optionale Zuordnung (Fahrer / Kennzeichen) — rein dokumentarisch, nicht bewertungsrelevant.
    var subject: ProtocolSubject

    init(
        id: UUID = UUID(),
        profile: ScooterProfile,
        reading: IntegrityReading = IntegrityReading(),
        result: IntegrityResult? = nil,
        createdAt: Date = Date(),
        protocolNumber: String? = nil,
        subject: ProtocolSubject = .empty
    ) {
        self.id = id
        self.profile = profile
        self.reading = reading
        self.result = result
        self.createdAt = createdAt
        self.protocolNumber = protocolNumber ?? CheckSession.makeProtocolNumber(from: createdAt, id: id)
        self.subject = subject.sanitized()
    }

    enum CodingKeys: String, CodingKey {
        case id, profile, reading, result, createdAt, protocolNumber, subject
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        profile = try c.decode(ScooterProfile.self, forKey: .profile)
        reading = try c.decodeIfPresent(IntegrityReading.self, forKey: .reading) ?? IntegrityReading()
        result = try c.decodeIfPresent(IntegrityResult.self, forKey: .result)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        protocolNumber = try c.decode(String.self, forKey: .protocolNumber)
        subject = (try c.decodeIfPresent(ProtocolSubject.self, forKey: .subject) ?? .empty).sanitized()
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(profile, forKey: .profile)
        try c.encode(reading, forKey: .reading)
        try c.encodeIfPresent(result, forKey: .result)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(protocolNumber, forKey: .protocolNumber)
        if !subject.isEmpty {
            try c.encode(subject.sanitized(), forKey: .subject)
        }
    }

    static func makeProtocolNumber(from date: Date, id: UUID) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "yyyyMMdd"
        let suffix = id.uuidString.prefix(8).uppercased()
        return "SC-\(formatter.string(from: date))-\(suffix)"
    }
}
