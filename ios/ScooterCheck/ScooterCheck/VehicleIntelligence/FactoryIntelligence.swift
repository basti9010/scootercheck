import Foundation

/// Factory Intelligence — Wiederverwendung von `StockFirmwareCatalog` (kein zweites Referenzsystem).
enum FactoryReferenceTrust: String, Codable, Hashable, Sendable {
    case manufacturerReference
    case validatedOriginalFirmware
    case documentedFactoryConfig
    case authorizedReferenceReadout
    case communityInformation
    case unverifiedAssumption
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
                        : "Nur dokumentierte Beobachtungen — keine Werksbehauptung"
                ]
            )
        )
        for component in analysis.components {
            let trust: FactoryReferenceTrust
            switch component.match {
            case .listedStock:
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
                    matchLabel: String(describing: component.match),
                    notes: [
                        component.rawHex.map { "Raw \($0)" },
                        "Nicht automatisch als Manipulationsnachweis werten"
                    ].compactMap { $0 }
                )
            )
        }
        return hits
    }
}
