import Foundation

enum DashboardPreset: String, CaseIterable, Codable, Sendable, Identifiable {
    case standard
    case werkstatt
    case batterie
    case forensik
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return "Standard"
        case .werkstatt: return "Werkstatt"
        case .batterie: return "Batterie"
        case .forensik: return "Forensik"
        case .custom: return "Custom"
        }
    }
}

struct DashboardCardID: RawRepresentable, Hashable, Codable, Sendable {
    var rawValue: String
    init(rawValue: String) { self.rawValue = rawValue }

    static let speed = DashboardCardID(rawValue: "speed")
    static let battery = DashboardCardID(rawValue: "battery")
    static let power = DashboardCardID(rawValue: "power")
    static let temperature = DashboardCardID(rawValue: "temperature")
    static let trip = DashboardCardID(rawValue: "trip")
    static let identity = DashboardCardID(rawValue: "identity")
    static let cells = DashboardCardID(rawValue: "cells")
    static let soh = DashboardCardID(rawValue: "soh")
    static let findings = DashboardCardID(rawValue: "findings")
    static let rawDump = DashboardCardID(rawValue: "rawDump")
}

struct DashboardConfiguration: Equatable, Codable, Sendable {
    var preset: DashboardPreset
    var visibleCards: [DashboardCardID]

    static func cards(for preset: DashboardPreset) -> [DashboardCardID] {
        switch preset {
        case .standard:
            return [.speed, .battery, .power, .trip]
        case .werkstatt:
            return [.speed, .battery, .power, .temperature, .identity]
        case .batterie:
            return [.battery, .cells, .soh, .temperature, .power]
        case .forensik:
            return [.identity, .findings, .rawDump, .battery, .speed]
        case .custom:
            return [.speed, .battery]
        }
    }

    static func make(_ preset: DashboardPreset) -> DashboardConfiguration {
        DashboardConfiguration(preset: preset, visibleCards: cards(for: preset))
    }
}

@MainActor
final class DashboardConfigurationStore: ObservableObject {
    private static let defaultsKey = "scootercheck.ui50.dashboardConfiguration"

    @Published private(set) var configuration: DashboardConfiguration

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.defaultsKey),
           let decoded = try? JSONDecoder().decode(DashboardConfiguration.self, from: data) {
            configuration = decoded
        } else {
            configuration = .make(.standard)
        }
    }

    func applyPreset(_ preset: DashboardPreset) {
        if preset == .custom {
            configuration.preset = .custom
        } else {
            configuration = .make(preset)
        }
        persist()
    }

    func setCustomCards(_ cards: [DashboardCardID]) {
        configuration = DashboardConfiguration(preset: .custom, visibleCards: cards)
        persist()
    }

    func resetToStandard() {
        applyPreset(.standard)
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(configuration) {
            defaults.set(data, forKey: Self.defaultsKey)
        }
    }
}
