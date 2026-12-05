import SwiftUI

/// Asset-Namen für freigestellte Scooter-Vorschaubilder (Asset Catalog).
///
/// Seitenprofil-Standard (5.1): Vorderseite / Lenker **rechts**, Hinterrad links.
/// Transparente Hintergründe; dunkle Karten ohne schwarzen Bildcontainer.
/// Neue Modelle: PNG als `scooter_<slug>.imageset` ablegen und Mapping ergänzen.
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

    /// Primäre Zuordnung Familie → Asset.
    private static let familyAssetNames: [ScooterFamily: String] = [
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

    /// Zusätzliche Texttreffer (lowercase) → Asset, falls kein Profil/Familie bekannt ist.
    private static let labelMatchers: [(needles: [String], asset: String)] = [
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

    static func name(for family: ScooterFamily?) -> String {
        guard let family else { return generic }
        return familyAssetNames[family] ?? generic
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
        if let profile {
            return name(for: profile)
        }
        if let family {
            return name(for: family)
        }
        return name(fromModelText: [modelLabel, modelBadge].compactMap { $0 }.joined(separator: " "))
    }

    static func name(fromModelText text: String?) -> String {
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

    /// Alle katalogisierten Asset-Namen (Inventar / Tests).
    static var allCatalogNames: [String] {
        [
            generic, zt3Pro, maxG2, maxG30, maxG3, gt3,
            ninebotF, ninebotF3, ninebotE, ninebotD,
            xiaomiClassic, xiaomiRecent,
        ]
    }
}

/// Einheitliches Seitenprofil-Thumbnail (Lenker rechts). Kein schwarzer Bildcontainer.
struct ScooterModelThumbnail: View {
    enum SizePreset {
        case list
        case akten
        case overview
        case hero
        case custom(width: CGFloat, height: CGFloat)

        var width: CGFloat {
            switch self {
            case .list: return Theme.ScooterThumb.listWidth
            case .akten: return Theme.ScooterThumb.aktenWidth
            case .overview: return Theme.ScooterThumb.overviewWidth
            case .hero: return Theme.ScooterThumb.heroWidth
            case .custom(let w, _): return w
            }
        }

        var height: CGFloat {
            switch self {
            case .list: return Theme.ScooterThumb.listHeight
            case .akten: return Theme.ScooterThumb.aktenHeight
            case .overview: return Theme.ScooterThumb.overviewHeight
            case .hero: return Theme.ScooterThumb.heroHeight
            case .custom(_, let h): return h
            }
        }
    }

    let assetName: String
    var preset: SizePreset = .list
    var width: CGFloat?
    var height: CGFloat?
    var cornerRadius: CGFloat = Theme.Radius.medium
    /// Unsichere Modellzuordnung — generisches Asset + Kennzeichnung durch Aufrufer.
    var isUncertain: Bool = false

    private var resolvedWidth: CGFloat { width ?? preset.width }
    private var resolvedHeight: CGFloat { height ?? preset.height }

    var body: some View {
        // Kein Innen-Padding: Assets sind bereits mit ~5 % Sicherheitsrand normalisiert.
        Image(assetName)
            .resizable()
            .scaledToFit()
            .frame(width: resolvedWidth, height: resolvedHeight)
            .opacity(isUncertain ? 0.85 : 1)
            .accessibilityHidden(true)
    }
}
