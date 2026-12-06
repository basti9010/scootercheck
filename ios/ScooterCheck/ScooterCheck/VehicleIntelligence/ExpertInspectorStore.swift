import Foundation

struct ExpertInspectorParameter: Identifiable, Hashable, Sendable {
    var id: String
    var group: String
    var title: String
    var displayValue: String
    var quality: DiagnosticValueQuality
    var sourceId: String?
    var searchableText: String

    init(
        id: String,
        group: String,
        title: String,
        displayValue: String,
        quality: DiagnosticValueQuality,
        sourceId: String? = nil
    ) {
        self.id = id
        self.group = group
        self.title = title
        self.displayValue = displayValue
        self.quality = quality
        self.sourceId = sourceId
        self.searchableText = "\(group) \(title) \(displayValue) \(sourceId ?? "")".lowercased()
    }
}

/// Read-only searchable parameter builder for the Expert / Details surface.
@MainActor
final class ExpertInspectorStore: ObservableObject {
    @Published private(set) var parameters: [ExpertInspectorParameter] = []
    @Published var query: String = ""

    var filtered: [ExpertInspectorParameter] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return parameters }
        return parameters.filter { $0.searchableText.contains(q) }
    }

    func rebuild(from reading: IntegrityReading, profile: ScooterProfile) {
        var rows: [ExpertInspectorParameter] = []

        func add(
            _ group: String,
            _ title: String,
            _ value: String?,
            quality: DiagnosticValueQuality,
            sourceId: String
        ) {
            let display: String
            let q: DiagnosticValueQuality
            if let value, !value.isEmpty {
                display = value
                q = quality
            } else {
                display = DiagnosticValueQuality.unavailable.germanLabel
                q = .unavailable
            }
            rows.append(
                ExpertInspectorParameter(
                    id: sourceId,
                    group: group,
                    title: title,
                    displayValue: display,
                    quality: q,
                    sourceId: sourceId
                )
            )
        }

        add("Identität", "SN Anzeige", reading.serialDisplay, quality: .stored, sourceId: "serialDisplay")
        add("Identität", "SN VCU", reading.serialVcu, quality: .stored, sourceId: "serialVcu")
        add("Identität", "SN BLE", reading.serialBle, quality: .stored, sourceId: "serialBle")
        add("Identität", "SN BMS", reading.serialBms, quality: .stored, sourceId: "serialBms")
        add("Firmware", "FW VCU", reading.fwVcu, quality: .stored, sourceId: "fwVcu")
        add("Firmware", "FW BLE", reading.fwBle, quality: .stored, sourceId: "fwBle")
        add("Firmware", "FW BMS", reading.fwBms, quality: .stored, sourceId: "fwBms")
        add("Firmware", "FW MCU", reading.fwMcu, quality: .stored, sourceId: "fwMcu")

        if let limit = reading.speedLimitKmh {
            add("Limits", "Speed-Limit", String(format: "%.1f km/h", limit), quality: .stored, sourceId: "speedLimitKmh")
        } else {
            add("Limits", "Speed-Limit", nil, quality: .unavailable, sourceId: "speedLimitKmh")
        }

        if let odo = reading.odometerKm {
            add("Historie", "Odometer", String(format: "%.1f km", odo), quality: .stored, sourceId: "odometerKm")
        } else {
            add("Historie", "Odometer", nil, quality: .unavailable, sourceId: "odometerKm")
        }

        if let peak = reading.peakSpeedKmh {
            add("Historie", "Peak-Speed", String(format: "%.1f km/h", peak), quality: .stored, sourceId: "peakSpeedKmh")
        } else {
            add("Historie", "Peak-Speed", nil, quality: .unavailable, sourceId: "peakSpeedKmh")
        }

        let battery = BatteryIntelligenceSnapshot.from(reading: reading, profile: profile)
        add("Batterie", "SoC", battery.stateOfChargePercent.displayText, quality: battery.stateOfChargePercent.quality, sourceId: "batteryPercent")
        add("Batterie", "SoH", battery.stateOfHealthPercent.displayText, quality: battery.stateOfHealthPercent.quality, sourceId: "batteryHealth")
        add("Batterie", "Spannung", battery.packVoltageV.displayText, quality: battery.packVoltageV.quality, sourceId: "batteryVoltage")

        if let deep = reading.deepStatus {
            if let marker = deep.shfwMarker {
                add("Deep", "SHFW-Marker", marker, quality: .stored, sourceId: "shfwMarker")
            } else if let detected = deep.shfwDetected {
                add("Deep", "SHFW", detected ? "ja" : "nein", quality: .stored, sourceId: "shfwDetected")
            }
            if let uid = deep.deviceUidHex {
                add("Deep", "CTRL-UID", uid, quality: .stored, sourceId: "deviceUidHex")
            }
            if let cells = deep.cellMillivolts, !cells.isEmpty {
                let preview = cells.prefix(6).map(String.init).joined(separator: "/")
                add("Deep", "Zellen mV", "\(cells.count): \(preview)", quality: .stored, sourceId: "cellMillivolts")
            }
        }

        for raw in reading.rawRegisters.prefix(80) {
            let title = "\(raw.name) @ \(raw.address)"
            add("Rohregister", title, raw.valueHex, quality: .stored, sourceId: "raw.\(raw.id)")
        }

        // Capability rows (read-only meta)
        for entry in VehicleCapabilityRegistry.entries(for: profile) {
            rows.append(
                ExpertInspectorParameter(
                    id: "cap.\(entry.id.rawValue)",
                    group: "Fähigkeiten",
                    title: entry.id.rawValue,
                    displayValue: entry.status.rawValue,
                    quality: entry.status.isUsable ? .referenceMatched : .unsupported,
                    sourceId: entry.id.rawValue
                )
            )
        }

        parameters = rows
    }

    func clear() {
        parameters = []
        query = ""
    }
}
