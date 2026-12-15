import Foundation

// MARK: - Firmware auffällig alt / heruntergestuft

/// Vergleicht die ausgelesenen Firmware-Stände mit dem Serienkatalog (`StockFirmwareCatalog`).
///
/// Hintergrund: Anbieter von Lizenz-/Freischaltcodes und Custom-Firmware funktionieren nur bis zu
/// bestimmten Firmware-Ständen. Getunte Roller werden deshalb oft auf alte Stände heruntergestuft
/// oder nie aktualisiert. Ein Stand **älter als jeder bekannte Serienstand** ist ein Indiz für
/// ein Herunterstufen. Ein älterer, aber gelisteter Serienstand ist für sich kein Hinweis und wird
/// nur dokumentiert. Der Katalog ist unvollständig: sehr frühe Serienstände können fehlen.
enum FirmwareAgeCheck {
    static let factId = "fw.age"
    static let evidenceMarker = "fw.downgrade"

    enum Age: String, Equatable, Sendable {
        /// Älter als der älteste bekannte Serienstand.
        case olderThanAllStock
        /// Bekannter Serienstand, aber nicht der neueste bekannte.
        case olderThanNewest
        /// Neuester bekannter Stand oder neuer.
        case current
    }

    struct ComponentAge: Equatable, Sendable {
        let id: String
        let title: String
        let version: String
        let oldestStock: String
        let newestStock: String
        let age: Age
    }

    // MARK: Versionen vergleichen

    /// „1.4.9“ → [1, 4, 9]. Rohwert-Dekodierungen mit Teilen ≥ 100 (z. B. „3.170.76.1“) zählen nicht.
    static func numericParts(_ version: String?) -> [Int]? {
        guard let norm = StockFirmwareCatalog.normalize(version) else { return nil }
        let parts = norm.split(separator: ".").map { Int($0) }
        guard (2...4).contains(parts.count), parts.allSatisfy({ $0 != nil }) else { return nil }
        let ints = parts.compactMap { $0 }
        guard ints.allSatisfy({ (0..<100).contains($0) }) else { return nil }
        return ints
    }

    static func compare(_ a: [Int], _ b: [Int]) -> Int {
        let n = max(a.count, b.count)
        for i in 0..<n {
            let x = i < a.count ? a[i] : 0
            let y = i < b.count ? b[i] : 0
            if x != y { return x < y ? -1 : 1 }
        }
        return 0
    }

    /// Bewertet eine Komponente. Braucht mindestens zwei vergleichbare Katalogstände
    /// (gleiche Stellenzahl), sonst ist „ältester Stand“ nicht aussagekräftig.
    static func assess(id: String, title: String, version: String?, listed: Set<String>?) -> ComponentAge? {
        guard let version, let listed, let parts = numericParts(version) else { return nil }
        let comparable = listed.compactMap { numericParts($0) }.filter { $0.count == parts.count }
        guard comparable.count >= 2,
              let oldest = comparable.min(by: { compare($0, $1) < 0 }),
              let newest = comparable.max(by: { compare($0, $1) < 0 }) else { return nil }
        let age: Age
        if compare(parts, oldest) < 0 {
            age = .olderThanAllStock
        } else if compare(parts, newest) < 0 {
            age = .olderThanNewest
        } else {
            age = .current
        }
        return ComponentAge(
            id: id,
            title: title,
            version: version,
            oldestStock: oldest.map { String($0) }.joined(separator: "."),
            newestStock: newest.map { String($0) }.joined(separator: "."),
            age: age
        )
    }

    static func assess(reading: IntegrityReading, profile: ScooterProfile) -> [ComponentAge] {
        guard let catalog = StockFirmwareCatalog.entry(for: profile) else { return [] }
        let specs: [(String, String, String?, Set<String>)] = [
            ("fw.mcu", "MCU", reading.fwMcu, catalog.mcu),
            ("fw.vcu", "VCU", reading.fwVcu, catalog.vcu),
            ("fw.ble", "BLE", reading.fwBle, catalog.ble),
            ("fw.bms", "BMS", reading.fwBms, catalog.bms)
        ]
        return specs.compactMap { assess(id: $0.0, title: $0.1, version: $0.2, listed: $0.3) }
    }

    // MARK: Bericht

    static func buildFacts(reading: IntegrityReading, profile: ScooterProfile) -> [MeasuredFact] {
        let comps = assess(reading: reading, profile: profile)
        guard !comps.isEmpty else { return [] }
        let downgraded = comps.filter { $0.age == .olderThanAllStock }
        let older = comps.filter { $0.age == .olderThanNewest }
        let value = comps.map { "\($0.title) \($0.version)" }.joined(separator: ", ")

        if !downgraded.isEmpty {
            let detail = downgraded
                .map { "\($0.title) \($0.version) (ältester bekannter Serienstand \($0.oldestStock))" }
                .joined(separator: ", ")
            return [MeasuredFact(
                id: factId,
                group: .firmware,
                title: "Firmware-Alter",
                auslesewert: detail,
                sollwert: "mindestens ältester bekannter Serienstand",
                status: .abweichend,
                bewertung: "Indiz: Firmware älter als jeder bekannte Serienstand (heruntergestuft?)",
                erlaeuterung: """
                Mindestens ein Steuergerät läuft mit einem Stand, der älter ist als alle Serienstände im \
                Katalog. Anbieter von Freischaltcodes und Custom-Firmware setzen oft alte Stände voraus, \
                deshalb werden getunte Roller häufig heruntergestuft. Indiz, kein Beweis: Der Katalog ist \
                unvollständig, ein sehr früher Serienstand kann fehlen.
                """,
                evidenceClass: .abweichung
            )]
        }
        if !older.isEmpty {
            let detail = older
                .map { "\($0.title) \($0.version) (neuester bekannter Stand \($0.newestStock))" }
                .joined(separator: ", ")
            return [MeasuredFact(
                id: factId,
                group: .firmware,
                title: "Firmware-Alter",
                auslesewert: detail,
                sollwert: "aktueller Serienstand",
                status: .regelkonform,
                bewertung: "Älterer Serienstand, für sich kein Hinweis",
                erlaeuterung: """
                Die Stände sind als Serie bekannt, aber nicht die neuesten. Das ist bei nie aktualisierten \
                Rollern normal. Zur Einordnung: Freischaltcodes funktionieren meist nur auf älteren Ständen.
                """
            )]
        }
        return [MeasuredFact(
            id: factId,
            group: .firmware,
            title: "Firmware-Alter",
            auslesewert: value,
            sollwert: "aktueller Serienstand",
            status: .regelkonform,
            bewertung: "Neueste bekannte Serienstände",
            erlaeuterung: "Alle vergleichbaren Stände entsprechen dem neuesten bekannten Serienstand im Katalog."
        )]
    }

    /// Zählt als Abweichung zum Gesamturteil (nicht als starkes Indiz, weil der Katalog lückenhaft ist).
    static func evidenceFacts(reading: IntegrityReading, profile: ScooterProfile) -> [EvidenceFact] {
        let downgraded = assess(reading: reading, profile: profile).filter { $0.age == .olderThanAllStock }
        guard !downgraded.isEmpty else { return [] }
        return [EvidenceFact(
            markerID: evidenceMarker,
            title: "Firmware heruntergestuft",
            source: downgraded.map(\.title).joined(separator: "/"),
            register: "Versionsregister",
            rawValue: downgraded.map { "\($0.title)=\($0.version)" }.joined(separator: ", "),
            interpretedValue: downgraded.map { "\($0.title) \($0.version) < \($0.oldestStock)" }.joined(separator: ", "),
            expectedValue: "≥ ältester bekannter Serienstand",
            persistence: .persistent,
            resetResistant: true,
            confidence: 0.5,
            knowledgeSource: .heuristic,
            knownModMatchId: "fw.downgrade.below_catalog",
            knownStockMatch: false
        )]
    }
}
