import Foundation

// MARK: - Akku-Gesundheit in Klartext mit Ampel

/// Verdichtet die ausgelesenen Akkudaten (Gesundheit/SOH, Ladezyklen, Zellspannungen)
/// zu einer Ampel mit einem Satz in Klartext.
///
/// Nur Lesen. Die Ampel beschreibt den Verschleiß, keine Manipulation, und fließt
/// nicht ins Urteil ein. Ohne SOH-Wert ist sie eine Schätzung aus den Ladezyklen.
enum BatteryHealthCheck {

    enum Light: String, Codable, Sendable, Comparable {
        case green
        case yellow
        case red
        case unknown

        var label: String {
            switch self {
            case .green: return "Grün"
            case .yellow: return "Gelb"
            case .red: return "Rot"
            case .unknown: return "Grau"
            }
        }

        var plainText: String {
            switch self {
            case .green: return "Akku in gutem Zustand"
            case .yellow: return "Akku gebraucht, spürbar weniger Reichweite möglich"
            case .red: return "Akku stark verschlissen, Tausch absehbar"
            case .unknown: return "Akkuzustand nicht feststellbar"
            }
        }

        var factStatus: FactStatus {
            switch self {
            case .green: return .regelkonform
            case .yellow: return .abweichend
            case .red: return .erheblichAbweichend
            case .unknown: return .nichtFeststellbar
            }
        }

        private var rank: Int {
            switch self {
            case .unknown: return 0
            case .green: return 1
            case .yellow: return 2
            case .red: return 3
            }
        }

        static func < (lhs: Light, rhs: Light) -> Bool { lhs.rank < rhs.rank }
    }

    enum SohSource: String, Sendable {
        /// SOH-Register des BMS.
        case bms
        /// Ist-Kapazität / Nennkapazität (Xiaomi-BMS 0x19 / 0x18).
        case capacity
    }

    struct Assessment: Equatable, Sendable {
        let light: Light
        let healthPercent: Int?
        let sohSource: SohSource?
        let chargeCycles: Int?
        let cellSpreadMillivolts: Int?
        let cellCount: Int
        /// Gründe, die zur Ampel geführt haben (für Bericht).
        let reasons: [String]
        /// true = keine SOH-Angabe, Ampel aus Ladezyklen geschätzt.
        let isEstimate: Bool

        var sentence: String {
            var text = light.plainText
            if isEstimate, light != .unknown { text += " (geschätzt aus den Ladezyklen)" }
            return text
        }
    }

    static let factId = "bat.health.light"

    // Schwellen
    static let sohGreenMin = 80
    static let sohYellowMin = 60
    static let cyclesYellowFrom = 300
    static let cyclesRedFrom = 700
    static let spreadYellowFromMv = 51
    static let spreadRedFromMv = 151

    // MARK: Evaluate

    static func assess(reading: IntegrityReading) -> Assessment {
        var reasons: [String] = []
        var lights: [Light] = []

        let (soh, source) = stateOfHealth(reading)
        if let soh {
            let l: Light = soh >= sohGreenMin ? .green : (soh >= sohYellowMin ? .yellow : .red)
            lights.append(l)
            reasons.append("Gesundheit \(soh) % (\(source == .bms ? "BMS-Wert" : "Ist- zu Nennkapazität"))")
        }

        let cycles = reading.chargeCycles.flatMap { (0...20_000).contains($0) ? $0 : nil }
        if let cycles {
            let l: Light = cycles >= cyclesRedFrom ? .red : (cycles >= cyclesYellowFrom ? .yellow : .green)
            // Mit SOH-Wert zählen Zyklen nur als Zusatz: höchstens Gelb.
            lights.append(soh == nil ? l : min(l, .yellow))
            reasons.append("\(cycles) Ladezyklen")
        }

        let cells = (reading.deepStatus?.cellMillivolts ?? []).filter { (2_500...4_400).contains($0) }
        var spread: Int?
        if cells.count >= 2, let lo = cells.min(), let hi = cells.max() {
            spread = hi - lo
            let l: Light = hi - lo >= spreadRedFromMv ? .red : (hi - lo >= spreadYellowFromMv ? .yellow : .green)
            lights.append(l)
            reasons.append("Zellspannungen \(cells.count) Zellen, Spreizung \(hi - lo) mV")
        }

        let light = lights.max() ?? .unknown
        return Assessment(
            light: light,
            healthPercent: soh,
            sohSource: source,
            chargeCycles: cycles,
            cellSpreadMillivolts: spread,
            cellCount: cells.count,
            reasons: reasons,
            isEstimate: soh == nil && spread == nil && cycles != nil
        )
    }

    /// SOH: BMS-Wert, sonst Ist-/Nennkapazität aus den Rohregistern (Xiaomi-BMS).
    static func stateOfHealth(_ reading: IntegrityReading) -> (Int?, SohSource?) {
        if let h = reading.batteryHealth, (1...110).contains(h) {
            return (min(h, 100), .bms)
        }
        if let design = rawU16(reading, name: "bms_design"),
           let actual = rawU16(reading, name: "bms_remain"),
           reading.bleStack?.lowercased().hasPrefix("xiaomi") == true,
           (1_000...40_000).contains(design), actual > 0 {
            let ratio = Double(actual) / Double(design)
            guard ratio >= 0.3, ratio <= 1.1 else { return (nil, nil) }
            return (min(100, Int((ratio * 100).rounded())), .capacity)
        }
        return (nil, nil)
    }

    private static func rawU16(_ reading: IntegrityReading, name: String) -> Int? {
        guard let reg = reading.rawRegisters.last(where: { $0.name == name }) else { return nil }
        let hex = reg.valueHex.replacingOccurrences(of: " ", with: "")
        guard hex.count >= 4,
              let lo = UInt8(hex.prefix(2), radix: 16),
              let hi = UInt8(hex.dropFirst(2).prefix(2), radix: 16) else { return nil }
        return Int(UInt16(hi) << 8 | UInt16(lo))
    }

    // MARK: Facts

    static func buildFacts(reading: IntegrityReading) -> [MeasuredFact] {
        let a = assess(reading: reading)
        return [MeasuredFact(
            id: factId,
            group: .battery,
            title: "Akku-Gesundheit",
            auslesewert: "\(a.light.label): \(a.sentence)",
            sollwert: "Grün: Gesundheit ≥ \(sohGreenMin) %, unter \(cyclesYellowFrom) Zyklen, Zellspreizung ≤ \(spreadYellowFromMv - 1) mV",
            status: a.light.factStatus,
            bewertung: a.sentence,
            erlaeuterung: """
            Ampel aus den ausgelesenen Akkudaten: \(a.reasons.isEmpty ? "keine Akkudaten gelesen" : a.reasons.joined(separator: ", ")). \
            Gelb ab \(sohGreenMin - 1) % Gesundheit, \(cyclesYellowFrom) Zyklen oder \(spreadYellowFromMv) mV Zellspreizung; \
            Rot unter \(sohYellowMin) %, ab \(cyclesRedFrom) Zyklen (nur ohne SOH-Wert) oder ab \(spreadRedFromMv) mV. \
            Die Ampel beschreibt den Verschleiß und ist kein Hinweis auf Manipulation. Ein BMS-Wert kann \
            nach einem Akkutausch oder BMS-Reset neu beginnen.
            """,
            raw: a.reasons.joined(separator: "; ")
        )]
    }

    // MARK: Report

    static func reportGroup(result: IntegrityResult) -> ProtocolReportDocument.TechnicalGroup? {
        let a = assess(reading: result.reading)
        guard a.light != .unknown else { return nil }
        var rows: [ProtocolReportDocument.KeyValue] = [
            .init(key: "Ampel", value: a.light.label, kind: "interpreted"),
            .init(key: "Einschätzung", value: a.sentence, kind: "interpreted")
        ]
        if let soh = a.healthPercent {
            rows.append(.init(
                key: "Gesundheit (SOH)",
                value: "\(soh) % (\(a.sohSource == .bms ? "BMS-Wert" : "Ist- zu Nennkapazität"))",
                kind: a.sohSource == .bms ? "measured" : "interpreted"
            ))
        }
        if let c = a.chargeCycles {
            rows.append(.init(key: "Ladezyklen", value: "\(c)", kind: "measured"))
        }
        if let s = a.cellSpreadMillivolts {
            rows.append(.init(key: "Zellspreizung", value: "\(s) mV über \(a.cellCount) Zellen", kind: "measured"))
        }
        return .init(title: "Akku-Gesundheit", rows: rows)
    }
}
