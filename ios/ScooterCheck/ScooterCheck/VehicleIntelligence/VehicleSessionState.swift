import Foundation

enum AppChromeMode: String, Codable, Hashable, Sendable {
    case general
    case vehicle
}

enum GeneralTab: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    /// Legacy / Codable — nicht mehr in der Tab-Bar (in Prüfen aufgegangen).
    case home
    case finden
    case pruefen
    case fahrzeuge
    case akten
    case mehr

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .finden: return "Finden"
        case .pruefen: return "Prüfen"
        case .fahrzeuge: return "Fahrzeuge"
        case .akten: return "Akten"
        case .mehr: return "Mehr"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "house"
        case .finden: return "dot.radiowaves.left.and.right"
        case .pruefen: return "checkmark.shield"
        case .fahrzeuge: return "scooter"
        case .akten: return "folder"
        case .mehr: return "ellipsis.circle"
        }
    }

    /// Mappt Legacy-Home auf Prüfen (5.1) und Akten auf Fahrzeuge (5.2: Berichte als Reiter dort).
    var resolvedVisible: GeneralTab {
        switch self {
        case .home: return .pruefen
        case .akten: return .fahrzeuge
        default: return self
        }
    }
}

enum VehicleTab: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case live
    case geraet
    case daten
    case analyse
    case details

    var id: String { rawValue }

    var title: String {
        switch self {
        case .live: return "Live"
        case .geraet: return "Gerät"
        case .daten: return "Daten"
        case .analyse: return "Analyse"
        case .details: return "Details"
        }
    }

    var systemImage: String {
        switch self {
        case .live: return "gauge"
        case .geraet: return "scooter"
        case .daten: return "list.bullet.rectangle"
        case .analyse: return "shield.lefthalf.filled"
        case .details: return "info.circle"
        }
    }
}

enum VehicleConnectionInterruptState: String, Codable, Hashable, Sendable {
    case none
    case interrupted
    case reconnectOffered
}

struct VehicleSessionState: Equatable, Sendable {
    var chromeMode: AppChromeMode = .general
    var generalTab: GeneralTab = .pruefen
    var vehicleTab: VehicleTab = .live
    var previousGeneralTab: GeneralTab = .pruefen
    var profile: ScooterProfile?
    var peripheralId: UUID?
    var serialHint: String?
    var valuesMarkedStale: Bool = false
    var interruptState: VehicleConnectionInterruptState = .none
    var enteredVehicleAt: Date?
    var lastLiveAt: Date?
    /// When true while still in vehicle session: show classic Untersuchung/Ergebnis/Find shell
    /// without tearing down BLE. Live/Fahrzeug-Tabs clear this again.
    var suppressVehicleHost: Bool = false

    var isVehicleChrome: Bool { chromeMode == .vehicle }
    /// Full-screen VehicleChromeHost (Live dashboard etc.) — false when classic shell is pinned.
    var presentsVehicleHost: Bool { chromeMode == .vehicle && !suppressVehicleHost }
}
