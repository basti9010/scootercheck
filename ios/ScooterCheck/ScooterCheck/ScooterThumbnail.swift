import SwiftUI

/// Asset-Namen für freigestellte Scooter-Vorschaubilder (Asset Catalog).
///
/// design/ui-5.0/vehicle-assets.json: all motifs are PENDING (no manufacturer-
/// verified / hardware-validated art yet). Until statuses leave PENDING,
/// `name(for:)` / resolvers ALWAYS return `generic` (`scooter_generic`).
/// Family/label maps below are retained for future activation only — do not
/// wire them into production resolution while assets remain PENDING.
enum ScooterThumbnailAsset {
    static let generic = "scooter_generic"
    static let zt3Pro = "scooter_zt3pro"
    static let maxG2 = "scooter_max_g2"
    static let maxG30 = "scooter_max_g30"
    static let maxG3 = "scooter_max_g3"
    static let gt3 = "scooter_gt3"
    static let ninebotF = "scooter_f_series"
    static let ninebotF3 = "scooter_f3pro"
    static let ninebotE = "scooter_e_series"
    static let ninebotD = "scooter_d_series"
    static let xiaomiClassic = "scooter_xiaomi_classic"
    static let xiaomiRecent = "scooter_xiaomi_recent"

    /// UI 5.0 vehicle-assets.json: every listed motif is PENDING.
    /// Flip to `false` only after APPROVED assets ship in the catalog.
    static let vehicleAssetsPending = true

    /// Primäre Zuordnung Familie → Asset (future use when PENDING clears).
    static let familyAssetNames: [ScooterFamily: String] = [
        .zt3Pro: zt3Pro,
        .maxG2: maxG2,
        .maxG30: maxG30,
        .maxG3: maxG3,
        .gt3: gt3,
        .ninebotF: ninebotF,
        .ninebotF3: ninebotF3,
        .ninebotE: ninebotE,
        .ninebotD: ninebotD,
        .xiaomiClassic: xiaomiClassic,
        .xiaomiRecent: xiaomiRecent,
    ]

    /// Zusätzliche Texttreffer (lowercase) → Asset (future use when PENDING clears).
    static let labelMatchers: [(needles: [String], asset: String)] = [
        (["zt3 pro", "zt3pro", "zt3"], zt3Pro),
        (["gt3", "superscooter"], gt3),
        (["f3 pro", "f3pro", "f3"], ninebotF3),
        (["max g3", "maxg3", "max3", "max 3"], maxG3),
        (["max g2", "maxg2", "max 2"], maxG2),
        (["g30", "max g30", "maxg30"], maxG30),
        (["f2", "f-serie", "f serie", "ninebot f"], ninebotF),
        (["e45", "e25", "e-serie", "e serie", "ninebot e"], ninebotE),
        (["d18", "d28", "d38", "d-serie", "d serie", "ninebot d"], ninebotD),
        (["m365", "pro 2", "pro2", "essential", "1s", "xiaomi classic"], xiaomiClassic),
        (["scooter 3", "scooter 4", "scooter 5", "scooter 6", "mi3", "mi4", "xiaomi"], xiaomiRecent),
    ]

    /// Future resolver — ignores PENDING gate (for tests / activation).
    static func resolvedFamilyAsset(for family: ScooterFamily?) -> String {
        guard let family else { return generic }
        return familyAssetNames[family] ?? generic
    }

    static func name(for family: ScooterFamily?) -> String {
        // PENDING: always generic (see vehicle-assets.json + file comment).
        if vehicleAssetsPending { return generic }
        return resolvedFamilyAsset(for: family)
    }

    static func name(for profile: ScooterProfile) -> String {
        name(for: profile.family)
    }

    /// Auflösung aus Profil, Familie und/oder freiem Modelltext (Badge/Label).
    static func name(
        profile: ScooterProfile? = nil,
        family: ScooterFamily? = nil,
        modelLabel: String? = nil,
        modelBadge: String? = nil
    ) -> String {
        if vehicleAssetsPending { return generic }
        if let profile {
            return name(for: profile)
        }
        if let family {
            return name(for: family)
        }
        return name(fromModelText: [modelLabel, modelBadge].compactMap { $0 }.joined(separator: " "))
    }

    static func name(fromModelText text: String?) -> String {
        if vehicleAssetsPending { return generic }
        let hay = (text ?? "")
            .folding(options: .diacriticInsensitive, locale: .current)
            .lowercased()
        guard !hay.isEmpty else { return generic }
        for entry in labelMatchers {
            if entry.needles.contains(where: { hay.contains($0) }) {
                return entry.asset
            }
        }
        return generic
    }
}

/// Dunkles, freigestelltes Scooter-Thumbnail für Karten (kein weißer Bildhintergrund).
struct ScooterModelThumbnail: View {
    let assetName: String
    var width: CGFloat = 76
    var height: CGFloat = 68
    var cornerRadius: CGFloat = Theme.Radius.medium

    var body: some View {
        Image(assetName)
            .resizable()
            .scaledToFit()
            .padding(8)
            .frame(width: width, height: height)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Theme.line, lineWidth: Theme.Control.hairline)
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .accessibilityHidden(true)
    }
}
