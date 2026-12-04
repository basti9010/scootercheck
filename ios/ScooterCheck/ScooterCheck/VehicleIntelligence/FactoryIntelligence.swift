import Foundation

/// Factory Intelligence — Wiederverwendung von `StockFirmwareCatalog` (kein zweites Referenzsystem).
enum FactoryReferenceTrust: String, Codable, Hashable, Sendable {
    case manufacturerReference
    case validatedOriginalFirmware
    case documentedFactoryConfig
    case authorizedReferenceReadout
    case communityInformation
    case unverifiedAssumption

    /// German UI label — rawValue stays stable for Codable / tests.
    var germanLabel: String {
        switch self {
        case .manufacturerReference: return "Herstellerreferenz"
        case .validatedOriginalFirmware: return "Katalogtreffer (Serienliste)"
        case .documentedFactoryConfig: return "Dokumentierte Werkskonfiguration"
        case .authorizedReferenceReadout: return "Autorisierte Referenzauslese"
        case .communityInformation: return "Community-Information"
        case .unverifiedAssumption: return "Unverifizierte Annahme"
        }
    }
}

struct FactoryReferenceHit: Hashable, Sendable, Identifiable {
    var id: String
    var family: String
    var title: String
    var firmwareHint: String?
    var trust: FactoryReferenceTrust
    var source: String
    var matchLabel: String?
    var notes: [String]
}

enum FactoryIntelligence {
    /// Epistemic guard for Analyse / Gerät chrome: version string ≠ stock proof.
    static let versionIsNotStockProof =
        "Versionsangabe / Katalogtreffer allein beweist keine Originalfirmware und ist kein Manipulationsnachweis."

    /// Baut neutrale Referenztreffer aus dem bestehenden Stock-Katalog.
    /// Community/Remote-Erweiterungen bleiben als solche gekennzeichnet.
    static func stockHits(reading: IntegrityReading, profile: ScooterProfile) -> [FactoryReferenceHit] {
        let analysis = StockFirmwareCatalog.analyze(reading: reading, profile: profile)
        var hits: [FactoryReferenceHit] = []
        hits.append(
            FactoryReferenceHit(
                id: "catalog-\(profile.rawValue)",
                family: profile.family.title,
                title: analysis.hasCatalog
                    ? "Serienkatalog vorhanden · \(profile.shortLabel)"
                    : "Kein Serienkatalog · \(profile.shortLabel)",
                firmwareHint: nil,
                trust: analysis.hasCatalog ? .documentedFactoryConfig : .unverifiedAssumption,
                source: "StockFirmwareCatalog.entry",
                matchLabel: analysis.summaryLine.isEmpty ? nil : analysis.summaryLine,
                notes: [
                    StockFirmwareCatalog.provenanceLabel,
                    analysis.hasCatalog
                        ? "Abweichungen zunächst neutral dokumentieren"
                        : "Nur dokumentierte Beobachtungen — keine Werksbehauptung",
                    versionIsNotStockProof
                ]
            )
        )
        for component in analysis.components {
            let trust: FactoryReferenceTrust
            switch component.match {
            case .listedStock:
                // Trust = catalog membership only — not installation / OEM-origin proof.
                trust = .validatedOriginalFirmware
            case .documentedOnly:
                trust = .documentedFactoryConfig
            case .customMarked:
                trust = .communityInformation
            case .notInCatalog, .unknownComponent:
                trust = .unverifiedAssumption
            }
            hits.append(
                FactoryReferenceHit(
                    id: component.id,
                    family: profile.family.title,
                    title: component.title,
                    firmwareHint: component.version,
                    trust: trust,
                    source: "StockFirmwareCatalog.analyze",
                    matchLabel: component.match.label,
                    notes: [
                        component.rawHex.map { "Raw \($0)" },
                        "Nicht automatisch als Manipulationsnachweis werten",
                        versionIsNotStockProof
                    ].compactMap { $0 }
                )
            )
        }
        return hits
    }
}
