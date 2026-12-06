import Foundation

/// Quality tag for any diagnostic value shown in ScooterCheck 5.0 surfaces.
/// Honesty rule: never present fabricated metrics as `.live` / `.stored`.
enum DiagnosticValueQuality: String, Codable, Hashable, Sendable, CaseIterable {
    case live
    case stored
    case derived
    case estimated
    case stale
    case unavailable
    case unsupported
    case invalid
    case unverified
    case referenceMatched

    var germanLabel: String {
        switch self {
        case .live: return "Live"
        case .stored: return "Gespeichert"
        case .derived: return "Berechnet"
        case .estimated: return "Schätzung"
        case .stale: return "Veraltet"
        case .unavailable: return "Nicht verfügbar"
        case .unsupported: return "Nicht unterstützt"
        case .invalid: return "Ungültig"
        case .unverified: return "Unverifiziert"
        case .referenceMatched: return "Referenzabgleich"
        }
    }

    /// Values safe to render as numeric evidence (not stale / empty / invalid).
    var isPresentableNumeric: Bool {
        switch self {
        case .live, .stored, .derived, .estimated, .referenceMatched, .unverified:
            return true
        case .stale, .unavailable, .unsupported, .invalid:
            return false
        }
    }
}

enum DiagnosticValueProvenance: String, Codable, Hashable, Sendable {
    case vehicleRegister
    case bleAdvertisement
    case sessionCache
    case calculation
    case stockReference
    case communityReference
    case userInput
    case demoFixture
    case unknown
}

struct DiagnosticValue<T: Hashable & Sendable>: Hashable, Sendable {
    var value: T?
    var quality: DiagnosticValueQuality
    var provenance: DiagnosticValueProvenance
    var updatedAt: Date?
    var unit: String?
    var sourceId: String?
    var board: String?
    var note: String?

    static func unavailable(
        unit: String? = nil,
        sourceId: String? = nil,
        note: String? = nil
    ) -> DiagnosticValue<T> {
        DiagnosticValue(
            value: nil,
            quality: .unavailable,
            provenance: .unknown,
            updatedAt: nil,
            unit: unit,
            sourceId: sourceId,
            board: nil,
            note: note
        )
    }

    static func unsupported(
        unit: String? = nil,
        sourceId: String? = nil
    ) -> DiagnosticValue<T> {
        DiagnosticValue(
            value: nil,
            quality: .unsupported,
            provenance: .unknown,
            updatedAt: nil,
            unit: unit,
            sourceId: sourceId,
            board: nil,
            note: nil
        )
    }

    static func live(
        _ value: T,
        unit: String? = nil,
        sourceId: String? = nil,
        board: String? = nil,
        at: Date = Date()
    ) -> DiagnosticValue<T> {
        DiagnosticValue(
            value: value,
            quality: .live,
            provenance: .vehicleRegister,
            updatedAt: at,
            unit: unit,
            sourceId: sourceId,
            board: board,
            note: nil
        )
    }

    static func derived(
        _ value: T,
        unit: String? = nil,
        sourceId: String? = nil,
        note: String? = nil,
        at: Date = Date()
    ) -> DiagnosticValue<T> {
        DiagnosticValue(
            value: value,
            quality: .derived,
            provenance: .calculation,
            updatedAt: at,
            unit: unit,
            sourceId: sourceId,
            board: nil,
            note: note
        )
    }

    static func stored(
        _ value: T,
        unit: String? = nil,
        sourceId: String? = nil,
        board: String? = nil,
        at: Date = Date(),
        note: String? = nil
    ) -> DiagnosticValue<T> {
        DiagnosticValue(
            value: value,
            quality: .stored,
            provenance: .vehicleRegister,
            updatedAt: at,
            unit: unit,
            sourceId: sourceId,
            board: board,
            note: note
        )
    }

    mutating func markStale(at: Date = Date(), note: String? = "Verbindung unterbrochen") {
        guard value != nil else {
            quality = .unavailable
            updatedAt = at
            if let note { self.note = note }
            return
        }
        quality = .stale
        updatedAt = at
        if let note { self.note = note }
    }

    var displayText: String {
        guard let value else { return quality.germanLabel }
        if let unit, !unit.isEmpty { return "\(value) \(unit)" }
        return "\(value)"
    }
}

extension DiagnosticValue: Codable where T: Codable {}
