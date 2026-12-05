import Foundation

// MARK: - Documented vehicle (derived from protocol history, no parallel DB)

enum VehicleImageSource: Equatable, Sendable {
    case userPhoto
    case modelReference
    case genericFallback

    /// Deutsch — Modell/Generisch niemals als Aufnahmefoto ausgeben.
    var germanCaption: String {
        switch self {
        case .userPhoto:
            return "Eigenes Foto"
        case .modelReference:
            return "Modellreferenz (kein Aufnahmefoto)"
        case .genericFallback:
            return "Generisches Symbol (kein Aufnahmefoto)"
        }
    }
}

struct DocumentedVehicle: Identifiable, Equatable, Hashable, Sendable {
    /// Gruppierungsschlüssel (`sn:…` / `ble:…`); bei Konflikt-Split `…!{entryId}`.
    let id: String
    let identityKey: String
    let profile: ScooterProfile
    let manufacturerLabel: String
    let modelLabel: String
    let knownLabel: String?
    let subjectSummary: String?
    let licensePlate: String?
    let serial: String?
    let vin: String?
    let lastVerdict: VerdictLevel?
    let investigationCount: Int
    let lastInvestigatedAt: Date
    let firstInvestigatedAt: Date
    /// Chronologisch älteste → neueste.
    let entryIds: [UUID]
    let identityConflict: Bool
    /// Bevorzugtes Protokoll für Titelbild / Foto-Verwaltung.
    let preferredCoverEntryId: UUID

    /// Einzelner Listen-Eintrag (z. B. Home „Letzte Fahrzeuge“) ohne Gruppierung.
    static func fromSingleEntry(_ entry: ProtocolHistoryStore.Entry) -> DocumentedVehicle {
        let key = VehicleCatalog.identityKey(for: entry) ?? "id:\(entry.id.uuidString)"
        return DocumentedVehicle(
            id: key,
            identityKey: key,
            profile: entry.profile,
            manufacturerLabel: entry.profile.family.manufacturerLabel,
            modelLabel: entry.profile.family.title,
            knownLabel: entry.knownLabel ?? entry.subjectSummary,
            subjectSummary: entry.subjectSummary,
            licensePlate: nil,
            serial: entry.serialDisplay,
            vin: nil,
            lastVerdict: entry.verdict,
            investigationCount: 1,
            lastInvestigatedAt: entry.createdAt,
            firstInvestigatedAt: entry.createdAt,
            entryIds: [entry.id],
            identityConflict: false,
            preferredCoverEntryId: entry.id
        )
    }
}

// MARK: - Build / identity

enum VehicleCatalog {
    /// Katalogaufbau berührt `ProtocolHistoryStore` → MainActor.
    @MainActor
    static func build(
        from entries: [ProtocolHistoryStore.Entry],
        loadSession: ((UUID) -> CheckSession?)? = nil
    ) -> [DocumentedVehicle] {
        // Default-Closure nicht in Signatur: Default-Args sind nonisolated und
        // dürfen `@MainActor` `loadSession` sonst nicht referenzieren.
        let loadSession = loadSession ?? { ProtocolHistoryStore.shared.loadSession(id: $0) }
        let candidates = entries.filter {
            !$0.isArchived && ScooterVerification.qualifiesAsKnownScooter($0)
        }
        var groups: [String: [ProtocolHistoryStore.Entry]] = [:]
        for entry in candidates {
            guard let key = identityKey(for: entry) else { continue }
            groups[key, default: []].append(entry)
        }

        var vehicles: [DocumentedVehicle] = []
        for (baseKey, groupEntries) in groups {
            let clusters = mergeClusters(in: groupEntries)
            for cluster in clusters {
                let split = cluster.count == 1 && groupEntries.count > 1
                let vehicleId = split
                    ? "\(baseKey)!\(cluster[0].id.uuidString)"
                    : baseKey
                vehicles.append(
                    makeVehicle(
                        id: vehicleId,
                        identityKey: baseKey,
                        entries: cluster.sorted { $0.createdAt < $1.createdAt },
                        identityConflict: split || clusterIndicatesConflict(cluster),
                        loadSession: loadSession
                    )
                )
            }
        }
        return vehicles.sorted { $0.lastInvestigatedAt > $1.lastInvestigatedAt }
    }

    static func identityKey(for entry: ProtocolHistoryStore.Entry) -> String? {
        if let sn = normalizedSerialAlphanumeric(entry.serialDisplay), sn.count >= 8 {
            return "sn:\(sn)"
        }
        if let pid = entry.blePeripheralId {
            return "ble:\(pid.uuidString)"
        }
        return nil
    }

    static func normalizedSerialAlphanumeric(_ value: String?) -> String? {
        guard let value else { return nil }
        let sn = value.uppercased().filter { $0.isLetter || $0.isNumber }
        return sn.isEmpty ? nil : sn
    }

    private static func mergeClusters(in entries: [ProtocolHistoryStore.Entry]) -> [[ProtocolHistoryStore.Entry]] {
        guard entries.count > 1 else { return [entries] }
        for i in 0..<entries.count {
            for j in (i + 1)..<entries.count where !entryPairCompatible(entries[i], entries[j]) {
                return entries.map { [$0] }
            }
        }
        return [entries]
    }

    private static func entryPairCompatible(
        _ a: ProtocolHistoryStore.Entry,
        _ b: ProtocolHistoryStore.Entry
    ) -> Bool {
        if a.profile.family != b.profile.family { return false }
        if let sa = normalizedSerialAlphanumeric(a.serialDisplay),
           let sb = normalizedSerialAlphanumeric(b.serialDisplay),
           sa.count >= 8, sb.count >= 8,
           !serialsMatch(sa, sb) {
            return false
        }
        return true
    }

    private static func clusterIndicatesConflict(_ cluster: [ProtocolHistoryStore.Entry]) -> Bool {
        guard cluster.count > 1 else { return false }
        let families = Set(cluster.map { $0.profile.family })
        if families.count > 1 { return true }
        let serials = cluster.compactMap { normalizedSerialAlphanumeric($0.serialDisplay) }.filter { $0.count >= 8 }
        guard let first = serials.first else { return false }
        return serials.contains { !serialsMatch(first, $0) }
    }

    static func serialsMatch(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        let prefixLen = min(12, min(a.count, b.count))
        guard prefixLen >= 8 else { return false }
        return a.prefix(prefixLen) == b.prefix(prefixLen)
    }

    private static func makeVehicle(
        id: String,
        identityKey: String,
        entries: [ProtocolHistoryStore.Entry],
        identityConflict: Bool,
        loadSession: (UUID) -> CheckSession?
    ) -> DocumentedVehicle {
        let sorted = entries.sorted { $0.createdAt < $1.createdAt }
        let latest = sorted.last!
        let profile = majorityProfile(in: sorted) ?? latest.profile
        let family = profile.family

        var plate: String?
        var vinValue: String?
        for entry in sorted.reversed() {
            if let session = loadSession(entry.id) {
                let subject = session.subject.sanitized()
                if plate == nil, let p = subject.licensePlate { plate = p }
                if vinValue == nil,
                   let v = Self.vin(from: session.reading) ?? Self.vin(from: session.result?.reading) {
                    vinValue = v
                }
            }
        }

        let coverEntry = sorted.reversed().first { !$0.photoIds.isEmpty } ?? latest

        return DocumentedVehicle(
            id: id,
            identityKey: identityKey,
            profile: profile,
            manufacturerLabel: family.manufacturerLabel,
            modelLabel: family.title,
            knownLabel: latest.knownLabel ?? latest.subjectSummary,
            subjectSummary: latest.subjectSummary,
            licensePlate: plate,
            serial: latest.serialDisplay,
            vin: vinValue,
            lastVerdict: latest.verdict,
            investigationCount: sorted.count,
            lastInvestigatedAt: latest.createdAt,
            firstInvestigatedAt: sorted.first!.createdAt,
            entryIds: sorted.map(\.id),
            identityConflict: identityConflict,
            preferredCoverEntryId: coverEntry.id
        )
    }

    private static func majorityProfile(in entries: [ProtocolHistoryStore.Entry]) -> ScooterProfile? {
        let counts = Dictionary(grouping: entries, by: \.profile).mapValues(\.count)
        return counts.max(by: { $0.value < $1.value })?.key
    }

    /// Kein dediziertes VIN-Feld in `IntegrityReading` — nur explizite Marker, nichts erfinden.
    static func vin(from reading: IntegrityReading?) -> String? {
        guard let reading else { return nil }
        for mark in reading.physicalMarks {
            let upper = mark.uppercased()
            if upper.hasPrefix("VIN:") {
                let value = mark.dropFirst(4).trimmingCharacters(in: .whitespacesAndNewlines)
                return value.isEmpty ? nil : String(value)
            }
        }
        return nil
    }
}

extension ScooterFamily {
    var manufacturerLabel: String {
        switch self {
        case .zt3Pro, .maxG2, .maxG30, .maxG3, .ninebotF, .ninebotF3, .ninebotE, .ninebotD:
            return "Segway-Ninebot"
        case .gt3:
            return "Segway"
        case .xiaomiClassic, .xiaomiRecent:
            return "Xiaomi"
        }
    }
}

// MARK: - Search / filter / sort

enum VehicleSortOption: String, CaseIterable, Identifiable, Sendable {
    case lastInvestigated
    case firstInvestigated
    case manufacturerModel
    case investigationCount

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lastInvestigated: return "Zuletzt geprüft"
        case .firstInvestigated: return "Erstmals geprüft"
        case .manufacturerModel: return "Hersteller / Modell"
        case .investigationCount: return "Anzahl Prüfungen"
        }
    }
}

struct VehicleListFilter: Equatable, Sendable {
    var manufacturer: String?
    var modelFamily: ScooterFamily?
    var lastVerdict: VerdictLevel?
    var minimumInvestigationCount: Int = 1
    var investigatedAfter: Date?
    var investigatedBefore: Date?

    static let `default` = VehicleListFilter()
}

enum VehicleSearch {
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    static func normalize(_ query: String) -> [String] {
        query
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    static func matches(
        vehicle: DocumentedVehicle,
        entries: [ProtocolHistoryStore.Entry],
        query: String,
        loadSession: (UUID) -> CheckSession?
    ) -> Bool {
        let terms = normalize(query)
        guard !terms.isEmpty else { return true }
        let haystack = haystackText(for: vehicle, entries: entries, loadSession: loadSession)
        let compactHaystack = haystack
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: " ", with: "")
        return terms.allSatisfy { term in
            let compactTerm = term
                .replacingOccurrences(of: "-", with: "")
                .replacingOccurrences(of: " ", with: "")
            return haystack.contains(term) || compactHaystack.contains(compactTerm)
        }
    }

    /// Suchindex ohne Passwörter, Tokens oder Roh-Register.
    static func haystackText(
        for vehicle: DocumentedVehicle,
        entries: [ProtocolHistoryStore.Entry],
        loadSession: (UUID) -> CheckSession?
    ) -> String {
        var parts: [String] = [
            vehicle.manufacturerLabel,
            vehicle.modelLabel,
            vehicle.knownLabel ?? "",
            vehicle.subjectSummary ?? "",
            vehicle.licensePlate ?? "",
            vehicle.serial ?? "",
            vehicle.vin ?? "",
            vehicle.id,
            vehicle.identityKey,
        ]
        for entry in entries {
            parts.append(entry.protocolNumber)
            parts.append(entry.knownLabel ?? "")
            parts.append(entry.subjectSummary ?? "")
            parts.append(entry.serialDisplay ?? "")
            parts.append(entry.profile.family.title)
            parts.append(entry.verdict?.label ?? "")
            parts.append(dateFormatter.string(from: entry.createdAt))
            if let session = loadSession(entry.id) {
                let subject = session.subject.sanitized()
                parts.append(subject.displayName ?? "")
                parts.append(subject.licensePlate ?? "")
                let reading = session.result?.reading ?? session.reading
                parts.append(contentsOf: firmwareTokens(from: reading))
                if let vin = VehicleCatalog.vin(from: reading) {
                    parts.append(vin)
                }
            }
        }
        return parts
            .joined(separator: " ")
            .lowercased()
    }

    private static func firmwareTokens(from reading: IntegrityReading) -> [String] {
        [
            reading.fwMcu, reading.fwMcuFeedback, reading.fwBle, reading.fwBms,
            reading.fwVcu, reading.fwEsc,
        ].compactMap { $0 }
    }

    static func apply(
        sort: VehicleSortOption,
        filter: VehicleListFilter,
        to vehicles: [DocumentedVehicle]
    ) -> [DocumentedVehicle] {
        var list = vehicles.filter { $0.investigationCount >= max(1, filter.minimumInvestigationCount) }
        if let manufacturer = filter.manufacturer, !manufacturer.isEmpty {
            list = list.filter { $0.manufacturerLabel == manufacturer }
        }
        if let family = filter.modelFamily {
            list = list.filter { $0.profile.family == family }
        }
        if let verdict = filter.lastVerdict {
            list = list.filter { $0.lastVerdict == verdict }
        }
        if let after = filter.investigatedAfter {
            list = list.filter { $0.lastInvestigatedAt >= after }
        }
        if let before = filter.investigatedBefore {
            list = list.filter { $0.lastInvestigatedAt <= before }
        }

        switch sort {
        case .lastInvestigated:
            list.sort { $0.lastInvestigatedAt > $1.lastInvestigatedAt }
        case .firstInvestigated:
            list.sort { $0.firstInvestigatedAt > $1.firstInvestigatedAt }
        case .manufacturerModel:
            list.sort {
                if $0.manufacturerLabel != $1.manufacturerLabel {
                    return $0.manufacturerLabel < $1.manufacturerLabel
                }
                return $0.modelLabel < $1.modelLabel
            }
        case .investigationCount:
            list.sort { $0.investigationCount > $1.investigationCount }
        }
        return list
    }
}