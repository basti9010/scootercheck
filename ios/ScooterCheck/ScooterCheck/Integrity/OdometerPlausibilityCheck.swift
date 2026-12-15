import Foundation

// MARK: - Kilometerstand plausibilisieren

/// Prüft den Kilometerstand gegen Fahrzeit, Akku-Ladezyklen und die letzte Auslese
/// desselben Fahrzeugs.
///
/// Nur Lesen. Jede Auffälligkeit ist ein Indiz: Ein getauschtes Steuergerät (VCU) oder
/// ein getauschter Akku erklärt einen Widerspruch genauso wie ein zurückgestellter Zähler.
enum OdometerPlausibilityCheck {

    static let timeFactId = "odo.plausibility.time"
    static let cyclesFactId = "odo.plausibility.cycles"
    static let historyFactId = "odo.plausibility.history"

    /// Durchschnitt über die gesamte Fahrzeit: darunter wirkt der Kilometerstand zu niedrig.
    static let minAverageKmh: Double = 3
    /// Darüber passen Fahrzeit und Kilometerstand nicht zusammen.
    static let maxAverageKmh: Double = 30
    /// Erst ab so viel Fahrzeit (Stunden) wird der Durchschnitt bewertet.
    static let minRideHours: Double = 5
    /// km je Ladezyklus: darunter wirkt der Kilometerstand zu niedrig für den Akkuverbrauch.
    static let minKmPerCycle: Double = 3
    /// km je Ladezyklus: darüber ist der Akku jünger als das Fahrzeug (Tausch) oder der Zähler neu.
    static let maxKmPerCycle: Double = 150
    /// Erst ab so vielen Zyklen wird das Verhältnis bewertet.
    static let minCycles = 20
    /// Toleranz beim Vergleich mit der letzten Auslese (Rundung der Register).
    static let historyToleranceKm: Double = 0.5

    struct Assessment: Equatable, Sendable {
        let odometerKm: Double?
        let rideHours: Double?
        let averageKmh: Double?
        let chargeCycles: Int?
        let kmPerCycle: Double?
        let priorOdometerKm: Double?
    }

    // MARK: Evaluate

    static func assess(reading: IntegrityReading, prior: IntegrityReading? = nil) -> Assessment {
        let km = reading.odometerKm.flatMap { $0 > 0 ? $0 : nil }
        let hours = rideHours(reading)
        let avg: Double? = {
            guard let km, let hours, hours > 0 else { return nil }
            return km / hours
        }()
        let cycles = reading.chargeCycles.flatMap { (1...20_000).contains($0) ? $0 : nil }
        let perCycle: Double? = {
            guard let km, let cycles else { return nil }
            return km / Double(cycles)
        }()
        return Assessment(
            odometerKm: km,
            rideHours: hours,
            averageKmh: avg,
            chargeCycles: cycles,
            kmPerCycle: perCycle,
            priorOdometerKm: prior?.odometerKm
        )
    }

    /// Gesamtfahrzeit in Stunden: Max G3 VCU 0x66 (Fahrzeit) bevorzugt, sonst 0x64 bzw. Lesewert.
    static func rideHours(_ reading: IntegrityReading) -> Double? {
        for name in ["vcu_g3_ridetime", "vcu_g3_runtime"] {
            if let seconds = rawU32(reading, name: name), seconds > 0 {
                return Double(seconds) / 3600
            }
        }
        if let minutes = reading.totalRideTimeMinutes, minutes > 0 {
            return Double(minutes) / 60
        }
        return nil
    }

    private static func rawU32(_ reading: IntegrityReading, name: String) -> UInt32? {
        guard let reg = reading.rawRegisters.last(where: { $0.name == name }) else { return nil }
        let hex = reg.valueHex.replacingOccurrences(of: " ", with: "")
        guard hex.count >= 8 else { return nil }
        var bytes: [UInt8] = []
        var index = hex.startIndex
        for _ in 0..<4 {
            let next = hex.index(index, offsetBy: 2)
            guard let b = UInt8(hex[index..<next], radix: 16) else { return nil }
            bytes.append(b)
            index = next
        }
        return UInt32(bytes[0]) | UInt32(bytes[1]) << 8 | UInt32(bytes[2]) << 16 | UInt32(bytes[3]) << 24
    }

    // MARK: Facts

    static func buildFacts(
        reading: IntegrityReading,
        prior: IntegrityReading? = nil,
        priorProtocolNumber: String? = nil
    ) -> [MeasuredFact] {
        let a = assess(reading: reading, prior: prior)
        guard let km = a.odometerKm else { return [] }
        var facts: [MeasuredFact] = []
        let kmText = String(format: "%.1f km", km)

        if let hours = a.rideHours, let avg = a.averageKmh {
            let status: FactStatus
            let bewertung: String
            if hours < minRideHours {
                status = .nichtFeststellbar
                bewertung = "Zu wenig Fahrzeit für eine Aussage"
            } else if avg < minAverageKmh {
                status = .abweichend
                bewertung = "Indiz: Kilometerstand wirkt zu niedrig für die Fahrzeit"
            } else if avg > maxAverageKmh {
                status = .abweichend
                bewertung = "Indiz: Fahrzeit und Kilometerstand passen nicht zusammen"
            } else {
                status = .regelkonform
                bewertung = "Kilometerstand passt zur Fahrzeit"
            }
            facts.append(MeasuredFact(
                id: timeFactId,
                group: .odometer,
                title: "Kilometerstand und Fahrzeit",
                auslesewert: String(format: "%@ in %.0f h · Ø %.1f km/h", kmText, hours, avg),
                sollwert: String(format: "Ø %.0f–%.0f km/h über die gesamte Fahrzeit", minAverageKmh, maxAverageKmh),
                status: status,
                bewertung: bewertung,
                erlaeuterung: """
                Durchschnitt aus Gesamtkilometern und gespeicherter Gesamtfahrzeit. Ein sehr niedriger Wert \
                spricht für einen zurückgestellten Kilometerstand oder ein getauschtes Steuergerät; ein sehr \
                hoher für widersprüchliche Zähler. Ab \(Int(minRideHours)) h Fahrzeit bewertet.
                """,
                raw: String(format: "km=%.1f h=%.2f", km, hours)
            ))
        }

        if let cycles = a.chargeCycles, let perCycle = a.kmPerCycle {
            let status: FactStatus
            let bewertung: String
            if cycles < minCycles {
                status = .nichtFeststellbar
                bewertung = "Zu wenige Ladezyklen für eine Aussage"
            } else if perCycle < minKmPerCycle {
                status = .abweichend
                bewertung = "Indiz: Kilometerstand wirkt zu niedrig für den Akkuverbrauch"
            } else if perCycle > maxKmPerCycle {
                status = .abweichend
                bewertung = "Indiz: Akku hat weniger Zyklen als zum Kilometerstand passt (Akku getauscht oder Zähler neu)"
            } else {
                status = .regelkonform
                bewertung = "Kilometerstand passt zu den Ladezyklen"
            }
            facts.append(MeasuredFact(
                id: cyclesFactId,
                group: .odometer,
                title: "Kilometerstand und Ladezyklen",
                auslesewert: String(format: "%@ bei %ld Zyklen · %.0f km je Zyklus", kmText, cycles, perCycle),
                sollwert: String(format: "%.0f–%.0f km je Zyklus", minKmPerCycle, maxKmPerCycle),
                status: status,
                bewertung: bewertung,
                erlaeuterung: """
                Eine volle Akkuladung reicht je nach Modell für etwa 25 bis 70 km. Wenige Kilometer bei vielen \
                Zyklen sprechen für einen zurückgestellten Kilometerstand oder einen gebraucht eingebauten Akku; \
                sehr viele Kilometer bei wenigen Zyklen für einen neueren Akku oder einen zurückgesetzten \
                Zyklenzähler. Ab \(minCycles) Zyklen bewertet.
                """,
                raw: "km=\(km) cycles=\(cycles)"
            ))
        }

        if let previous = a.priorOdometerKm, previous > 0 {
            let reference = priorProtocolNumber.map { "Protokoll \($0)" } ?? "letzte Auslese"
            let delta = km - previous
            let decreased = delta < -historyToleranceKm
            facts.append(MeasuredFact(
                id: historyFactId,
                group: .odometer,
                title: "Kilometerstand seit letzter Prüfung",
                auslesewert: String(format: "%.1f km → %.1f km (%@%.1f km)", previous, km, delta >= 0 ? "+" : "", delta),
                sollwert: "gleich oder höher als \(reference)",
                status: decreased ? .abweichend : .regelkonform,
                bewertung: decreased
                    ? "Indiz: Kilometerstand ist seit \(reference) gesunken"
                    : "Kilometerstand seit \(reference) nicht gesunken",
                erlaeuterung: """
                Ein Kilometerstand kann nur steigen. Ist er gesunken, wurde der Zähler zurückgestellt oder das \
                Steuergerät mit dem Zähler getauscht.
                """,
                raw: "prior=\(previous) current=\(km)"
            ))
        }
        return facts
    }

    // MARK: Report

    static func reportGroup(result: IntegrityResult) -> ProtocolReportDocument.TechnicalGroup? {
        let facts = result.facts.filter { [timeFactId, cyclesFactId, historyFactId].contains($0.id) }
        guard !facts.isEmpty else { return nil }
        let rows: [ProtocolReportDocument.KeyValue] = facts.flatMap { fact -> [ProtocolReportDocument.KeyValue] in
            [
                .init(key: fact.title, value: fact.auslesewert, kind: "measured"),
                .init(key: "Einordnung", value: fact.bewertung, kind: "interpreted")
            ]
        }
        return .init(title: "Kilometerstand-Plausibilität", rows: rows)
    }
}
