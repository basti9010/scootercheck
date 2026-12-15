import Foundation

/// Battery intelligence snapshot — quality-tagged, never invents SoH.
struct BatteryIntelligenceSnapshot: Equatable, Sendable {
    var stateOfChargePercent: DiagnosticValue<Int>
    var packVoltageV: DiagnosticValue<Double>
    var packCurrentA: DiagnosticValue<Double>
    var temperatureC: DiagnosticValue<Double>
    var chargeCycles: DiagnosticValue<Int>
    /// Only present when `IntegrityReading.batteryHealth` was set; always `.unverified`.
    var stateOfHealthPercent: DiagnosticValue<Int>
    var cellMillivolts: DiagnosticValue<[Int]>
    var notes: [String]

    static func from(reading: IntegrityReading, profile: ScooterProfile) -> BatteryIntelligenceSnapshot {
        var notes: [String] = []
        let soc: DiagnosticValue<Int>
        if let pct = reading.batteryPercent {
            soc = .stored(pct, unit: "%", sourceId: "batteryPercent", board: "bms")
        } else {
            soc = .unavailable(unit: "%", sourceId: "batteryPercent")
        }

        let voltage: DiagnosticValue<Double>
        if let v = reading.batteryVoltage {
            voltage = .stored(v, unit: "V", sourceId: "batteryVoltage", board: "bms")
        } else {
            voltage = .unavailable(unit: "V", sourceId: "batteryVoltage")
        }

        let current: DiagnosticValue<Double>
        if let a = reading.batteryCurrent {
            current = .stored(a, unit: "A", sourceId: "batteryCurrent", board: "bms")
        } else {
            current = .unavailable(unit: "A", sourceId: "batteryCurrent")
        }

        let temp: DiagnosticValue<Double>
        if let t = reading.batteryTempC {
            temp = .stored(t, unit: "°C", sourceId: "batteryTempC", board: "bms")
        } else {
            temp = .unavailable(unit: "°C", sourceId: "batteryTempC")
        }

        let cycles: DiagnosticValue<Int>
        if let c = reading.chargeCycles {
            cycles = .stored(c, sourceId: "chargeCycles", board: "bms")
        } else {
            cycles = .unavailable(sourceId: "chargeCycles")
        }

        // SoH honesty: never invent. Only surface when reading already carries batteryHealth.
        let soh: DiagnosticValue<Int>
        if let health = reading.batteryHealth {
            soh = DiagnosticValue(
                value: health,
                quality: .unverified,
                provenance: .vehicleRegister,
                updatedAt: Date(),
                unit: "%",
                sourceId: "batteryHealth",
                board: "bms",
                note: "SoH aus Reading — nicht unabhängig verifiziert"
            )
            notes.append("SoH vorhanden, als unverifiziert markiert")
        } else if VehicleCapabilityRegistry.status(.batterySohReported, for: profile) == .unsupported {
            soh = .unsupported(unit: "%", sourceId: "batteryHealth")
            notes.append("SoH nicht unterstützt — kein erfundener Wert")
        } else {
            soh = .unavailable(unit: "%", sourceId: "batteryHealth")
        }

        let cells: DiagnosticValue<[Int]>
        if let mv = reading.deepStatus?.cellMillivolts, !mv.isEmpty {
            cells = .stored(mv, unit: "mV", sourceId: "deepStatus.cellMillivolts", board: "bms")
        } else if VehicleCapabilityRegistry.isUsable(.batteryCells, for: profile) {
            cells = .unavailable(unit: "mV", sourceId: "deepStatus.cellMillivolts", note: "Zellen noch nicht ausgelesen")
        } else {
            cells = .unsupported(unit: "mV", sourceId: "deepStatus.cellMillivolts")
        }

        return BatteryIntelligenceSnapshot(
            stateOfChargePercent: soc,
            packVoltageV: voltage,
            packCurrentA: current,
            temperatureC: temp,
            chargeCycles: cycles,
            stateOfHealthPercent: soh,
            cellMillivolts: cells,
            notes: notes
        )
    }

    mutating func markAllStale(at: Date = Date()) {
        stateOfChargePercent.markStale(at: at)
        packVoltageV.markStale(at: at)
        packCurrentA.markStale(at: at)
        temperatureC.markStale(at: at)
        chargeCycles.markStale(at: at)
        stateOfHealthPercent.markStale(at: at)
        cellMillivolts.markStale(at: at)
    }
}
