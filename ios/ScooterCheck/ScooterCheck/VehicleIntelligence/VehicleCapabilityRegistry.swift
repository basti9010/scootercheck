import Foundation

/// Capability identifiers for ScooterCheck 5.0 vehicle intelligence.
/// Mirrors existing DiagnosticMap / profile flags — no invented SHU registers.
enum VehicleCapabilityID: String, CaseIterable, Codable, Sendable, Hashable {
    case enc2NordicGen2
    case proto2Plain
    case xiaomi55AA
    case liveSpeed
    case liveBattery
    case batteryPack
    case batteryCells
    case batterySohReported
    case deepShfwMarker
    case deepUid
    case funBool
    case peakSpeed
    case odometer
    case errorCodes
    case configReadOnly
    case forensicDualSource
}

enum VehicleCapabilityStatus: String, Codable, Sendable, Hashable {
    case supported
    case partial
    case unsupported
    case unknown

    var isUsable: Bool {
        switch self {
        case .supported, .partial: return true
        case .unsupported, .unknown: return false
        }
    }
}

struct VehicleCapabilityEntry: Hashable, Sendable {
    var id: VehicleCapabilityID
    var status: VehicleCapabilityStatus
    var note: String?
}

enum VehicleCapabilityRegistry {
    static func status(_ id: VehicleCapabilityID, for profile: ScooterProfile) -> VehicleCapabilityStatus {
        entry(id, for: profile).status
    }

    static func isUsable(_ id: VehicleCapabilityID, for profile: ScooterProfile) -> Bool {
        status(id, for: profile).isUsable
    }

    static func entry(_ id: VehicleCapabilityID, for profile: ScooterProfile) -> VehicleCapabilityEntry {
        VehicleCapabilityEntry(id: id, status: resolve(id, profile), note: note(id, profile))
    }

    static func entries(for profile: ScooterProfile) -> [VehicleCapabilityEntry] {
        VehicleCapabilityID.allCases.map { entry($0, for: profile) }
    }

    /// Registry may expose read-only config inspection — never maps to vehicle writes.
    static var configCapabilityImpliesWrite: Bool { false }

    private static func resolve(_ id: VehicleCapabilityID, _ profile: ScooterProfile) -> VehicleCapabilityStatus {
        let family = profile.family
        switch id {
        case .enc2NordicGen2:
            if profile.prefersNordicEnc2Gen2 { return .supported }
            // Proto2-preferring / Xiaomi families: Enc2 Gen2 not the primary path.
            return .unsupported

        case .proto2Plain:
            if profile.prefersProto2Plain { return .supported }
            return .unsupported

        case .xiaomi55AA:
            switch family {
            case .xiaomiClassic: return .supported
            case .xiaomiRecent: return .partial
            default: return .unsupported
            }

        case .liveSpeed, .liveBattery:
            switch family {
            case .maxG3, .ninebotF3, .gt3, .zt3Pro, .xiaomiClassic:
                return .supported
            case .maxG2, .ninebotD, .maxG30, .ninebotF, .ninebotE, .xiaomiRecent:
                return .partial
            }

        case .batteryPack:
            switch family {
            case .maxG3, .ninebotF3, .gt3, .xiaomiClassic:
                return .supported
            case .zt3Pro, .maxG2, .ninebotD, .maxG30, .ninebotF, .ninebotE, .xiaomiRecent:
                return .partial
            }

        case .batteryCells:
            if profile.usesG3RegisterMap || family == .maxG2 || family == .xiaomiClassic {
                return .partial
            }
            return .unsupported

        case .batterySohReported:
            // Honesty: BLE path never fills SoH — capability stays unsupported.
            return .unsupported

        case .deepShfwMarker, .deepUid, .funBool:
            if profile.usesG3RegisterMap || family == .maxG2 {
                return .supported
            }
            if profile.usesNinebotEnc2 {
                return .partial
            }
            return .unsupported

        case .peakSpeed, .odometer, .errorCodes:
            if profile.usesG3RegisterMap || family == .xiaomiClassic {
                return .supported
            }
            if profile.usesNinebotEnc2 || family == .xiaomiRecent {
                return .partial
            }
            return .unsupported

        case .configReadOnly:
            if profile.usesNinebotEnc2 || family == .xiaomiClassic {
                return .partial
            }
            return .unsupported

        case .forensicDualSource:
            if profile.usesG3RegisterMap {
                return .supported
            }
            if profile.usesNinebotEnc2 || family == .xiaomiClassic {
                return .partial
            }
            return .unsupported
        }
    }

    private static func note(_ id: VehicleCapabilityID, _ profile: ScooterProfile) -> String? {
        switch id {
        case .batterySohReported:
            return "SoH wird nicht aus BLE erfunden — nur bei vorhandenem batteryHealth als unverifiziert."
        case .configReadOnly:
            return "Nur Lese-Inspektion; BleWritePurpose.vehicleManipulation bleibt gesperrt."
        case .xiaomi55AA where profile.family == .xiaomiRecent:
            return "Xiaomi 3/4 oft 55 AB — ehrliche Einschränkung ohne Schlüssel."
        default:
            return nil
        }
    }
}
