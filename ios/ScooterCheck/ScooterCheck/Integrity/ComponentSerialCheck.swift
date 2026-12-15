import Foundation

// MARK: - Seriennummern-Abgleich aller Steuergeräte

/// Vergleicht die Seriennummern der einzelnen Steuergeräte (VCU, Display, MCU, BLE, BMS)
/// untereinander und, falls vorhanden, mit der letzten Auslese desselben Fahrzeugs.
///
/// Nur Lesen. Ergebnisse sind Indizien: Ein Widerspruch kann auf ein getauschtes
/// Bauteil hinweisen, beweist es aber nicht. Übereinstimmende Nummern bestätigen
/// keinen Serienzustand.
enum ComponentSerialCheck {

    /// Was eine ausgelesene Nummer vermutlich ist.
    enum Kind: String, Codable, Sendable {
        /// Fahrzeug-Seriennummer (z. B. 1CGB…, 1EFH…, N4G…).
        case vehicle
        /// Eigene Board-/Hardware-ID (z. B. Max-G3-MCU Z07…, Hex-ID).
        case module
        /// Akku-Seriennummer (BMS hat eine eigene Nummer).
        case battery
        /// Leer oder Platzhalter (nur Nullen, nur F, ein Zeichen wiederholt).
        case placeholder
        /// Gelesen, aber nicht zuordenbar.
        case unknown
    }

    struct Entry: Equatable, Sendable {
        let board: String
        let serial: String
        let kind: Kind
        /// nil = nicht vergleichbar (Board-ID, Akku, Platzhalter, keine Fahrzeug-SN).
        let matchesVehicle: Bool?
    }

    struct Change: Equatable, Sendable {
        let board: String
        let previous: String
        let current: String
    }

    struct Outcome: Equatable, Sendable {
        let vehicleSerial: String?
        let entries: [Entry]
        let mismatches: [Entry]
        let placeholders: [Entry]
        let changes: [Change]

        var hasData: Bool { !entries.isEmpty }
    }

    // MARK: Fact ids

    static let factMatchId = "serial.components.match"
    static let factPlaceholderId = "serial.components.placeholder"
    static let factHistoryId = "serial.components.history"

    // MARK: Evaluate

    /// Boards in fester Reihenfolge. Fahrzeug-Referenz: Display, sonst VCU.
    static func boards(of reading: IntegrityReading) -> [(String, String?)] {
        [
            ("VCU", reading.serialVcu),
            ("Display", reading.serialDisplay),
            ("MCU", reading.serialMcu),
            ("BLE", reading.serialBle),
            ("BMS", reading.serialBms)
        ]
    }

    static func evaluate(reading: IntegrityReading, prior: IntegrityReading? = nil) -> Outcome {
        let vehicle = vehicleReference(reading)
        var entries: [Entry] = []
        for (board, raw) in boards(of: reading) {
            guard let raw else { continue }
            let serial = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let kind = classify(serial, board: board)
            var matches: Bool?
            if kind == .vehicle, let vehicle {
                matches = !TrackClassifier.serialsMismatch(serial, vehicle)
            }
            entries.append(Entry(board: board, serial: serial, kind: kind, matchesVehicle: matches))
        }

        var changes: [Change] = []
        if let prior, sameVehicle(reading, prior) {
            let previous = Dictionary(uniqueKeysWithValues: boards(of: prior).map { ($0.0, $0.1) })
            for entry in entries {
                guard let old = previous[entry.board] ?? nil,
                      let oldN = normalized(old), let newN = normalized(entry.serial) else { continue }
                if oldN != newN, !TrackClassifier.sameEnc2VehicleBody(oldN, newN) {
                    changes.append(Change(board: entry.board, previous: old, current: entry.serial))
                }
            }
        }

        return Outcome(
            vehicleSerial: vehicle,
            entries: entries,
            mismatches: entries.filter { $0.matchesVehicle == false },
            placeholders: entries.filter { $0.kind == .placeholder },
            changes: changes
        )
    }

    static func classify(_ serial: String, board: String) -> Kind {
        guard let sn = normalized(serial) else { return .placeholder }
        if isPlaceholder(sn) { return .placeholder }
        if board == "BMS" { return .battery }
        if TrackClassifier.looksLikeModuleSerial(sn) { return .module }
        if looksLikeVehicleSerial(sn) { return .vehicle }
        return .unknown
    }

    /// Nur Nullen, nur F, ein einziges wiederholtes Zeichen oder sehr kurz.
    static func isPlaceholder(_ serial: String) -> Bool {
        let sn = serial.replacingOccurrences(of: " ", with: "").uppercased()
        if sn.count < 4 { return true }
        if Set(sn).count == 1 { return true }
        let placeholders: Set<String> = ["N/A", "NA", "NONE", "NULL", "UNKNOWN", "DEFAULT"]
        return placeholders.contains(sn)
    }

    static func looksLikeVehicleSerial(_ serial: String) -> Bool {
        guard let sn = normalized(serial), sn.count >= 10 else { return false }
        if sn.hasPrefix("1CG") || sn.hasPrefix("1EF") || sn.hasPrefix("N4G") || sn.hasPrefix("N2") {
            return true
        }
        // Xiaomi: z. B. 16133/00123456 oder 26xxx/… — beginnt mit Ziffer.
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "/"))
        return sn.first?.isNumber == true && sn.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    // MARK: Facts

    static func buildFacts(
        reading: IntegrityReading,
        prior: IntegrityReading? = nil,
        priorProtocolNumber: String? = nil
    ) -> [MeasuredFact] {
        let outcome = evaluate(reading: reading, prior: prior)
        guard outcome.hasData else {
            return [MeasuredFact(
                id: factMatchId,
                group: .serial,
                title: "Seriennummern-Abgleich der Steuergeräte",
                auslesewert: "keine Seriennummern gelesen",
                sollwert: "Fahrzeug-SN auf allen Steuergeräten gleich",
                status: .nichtFeststellbar,
                bewertung: "Nicht feststellbar",
                erlaeuterung: "Kein Steuergerät hat eine Seriennummer geliefert."
            )]
        }

        var facts: [MeasuredFact] = []
        let comparable = outcome.entries.filter { $0.matchesVehicle != nil }
        let matchStatus: FactStatus
        let matchBewertung: String
        if !outcome.mismatches.isEmpty {
            matchStatus = .abweichend
            let boards = outcome.mismatches.map(\.board).joined(separator: ", ")
            matchBewertung = "Indiz: \(boards) trägt eine andere Fahrzeug-SN — Bauteil möglicherweise aus einem anderen Fahrzeug"
        } else if comparable.count >= 2 {
            matchStatus = .regelkonform
            let names = comparable.map { displayName(board: $0.board, reading: reading) }
            matchBewertung = "Fahrzeug-SN stimmt überein (\(names.joined(separator: ", ")))"
        } else {
            matchStatus = .nichtFeststellbar
            matchBewertung = "Zu wenige vergleichbare Fahrzeug-SN (nur \(comparable.count))"
        }
        facts.append(MeasuredFact(
            id: factMatchId,
            group: .serial,
            title: "Seriennummern-Abgleich der Steuergeräte",
            auslesewert: outcome.entries.map { "\($0.board): \($0.serial)" }.joined(separator: " · "),
            sollwert: outcome.vehicleSerial.map { "Fahrzeug-SN \($0) auf VCU/Display/BLE" }
                ?? "Fahrzeug-SN auf allen Steuergeräten gleich",
            status: matchStatus,
            bewertung: matchBewertung,
            erlaeuterung: """
            Verglichen werden nur Nummern, die wie eine Fahrzeug-SN aussehen. Eigene Board-IDs \
            (z. B. Max-G3-MCU Z07…) und die Akku-SN sind werkseitig verschieden und werden nicht \
            als Widerspruch gewertet. Gleiche Nummern sind kein Nachweis für den Serienzustand; \
            ein Widerspruch ist ein Indiz, kein Beweis.
            """,
            raw: outcome.entries.map { "\($0.board)=\($0.serial) [\($0.kind.rawValue)]" }.joined(separator: "; ")
        ))

        if !outcome.placeholders.isEmpty {
            let list = outcome.placeholders.map { "\($0.board): \($0.serial.isEmpty ? "leer" : $0.serial)" }
            facts.append(MeasuredFact(
                id: factPlaceholderId,
                group: .serial,
                title: "Leere oder Platzhalter-Seriennummer",
                auslesewert: list.joined(separator: " · "),
                sollwert: "eindeutige Seriennummer",
                status: .abweichend,
                bewertung: "Indiz: Ersatz- oder Austauschteil ohne eingetragene Seriennummer möglich",
                erlaeuterung: """
                Ersatzsteuergeräte und Ersatzakkus werden oft ohne Fahrzeug-SN ausgeliefert. Segway \
                meldet so etwas teils als Fehler 23 (Akku) oder 35 (Controller). Auch ein Lesefehler \
                kann einen leeren Wert ergeben.
                """,
                raw: outcome.placeholders.map { "\($0.board)=\($0.serial)" }.joined(separator: "; ")
            ))
        }

        if prior != nil {
            let reference = priorProtocolNumber.map { "Protokoll \($0)" } ?? "letzte Auslese"
            if outcome.changes.isEmpty {
                facts.append(MeasuredFact(
                    id: factHistoryId,
                    group: .serial,
                    title: "Seriennummern seit letzter Prüfung",
                    auslesewert: "unverändert",
                    sollwert: "gleich wie \(reference)",
                    status: .regelkonform,
                    bewertung: "Keine Steuergeräte-SN geändert",
                    erlaeuterung: "Vergleich mit der gespeicherten Auslese desselben Fahrzeugs (\(reference))."
                ))
            } else {
                let list = outcome.changes.map { "\($0.board): \($0.previous) → \($0.current)" }
                facts.append(MeasuredFact(
                    id: factHistoryId,
                    group: .serial,
                    title: "Seriennummern seit letzter Prüfung",
                    auslesewert: list.joined(separator: " · "),
                    sollwert: "gleich wie \(reference)",
                    status: .abweichend,
                    bewertung: "Indiz: \(outcome.changes.map(\.board).joined(separator: ", ")) seit \(reference) vermutlich getauscht",
                    erlaeuterung: """
                    Die Seriennummer dieses Steuergeräts unterscheidet sich von der gespeicherten Auslese \
                    desselben Fahrzeugs (\(reference)). Das spricht für einen Bauteiltausch, etwa eines \
                    Controllers oder Akkus. Ein Tausch kann auch eine legitime Reparatur sein.
                    """
                ))
            }
        }
        return facts
    }

    // MARK: Report

    /// Abschnitt „Seriennummern-Abgleich“ im Prüfbericht (PDF, App, JSON).
    static func reportGroup(result: IntegrityResult) -> ProtocolReportDocument.TechnicalGroup? {
        let outcome = evaluate(reading: result.reading)
        guard outcome.hasData else { return nil }
        var rows: [ProtocolReportDocument.KeyValue] = outcome.entries.map { entry in
            // Die Nummern selbst stehen schon unter Fahrzeugidentifikation — hier nur die Einordnung.
            .init(
                key: displayName(board: entry.board, reading: result.reading),
                value: label(for: entry, vehicleSerial: outcome.vehicleSerial),
                kind: "interpreted"
            )
        }
        for id in [factMatchId, factPlaceholderId, factHistoryId] {
            guard let fact = result.facts.first(where: { $0.id == id }) else { continue }
            rows.append(.init(key: fact.title, value: fact.bewertung, kind: "interpreted"))
        }
        return .init(title: "Seriennummern-Abgleich", rows: rows)
    }

    static func label(for entry: Entry, vehicleSerial: String? = nil) -> String {
        switch entry.kind {
        case .vehicle:
            switch entry.matchesVehicle {
            case .some(true):
                guard let ref = normalized(vehicleSerial), let own = normalized(entry.serial), own != ref else {
                    return "Fahrzeug-SN (Referenz)"
                }
                // F3 / F3 Pro: Fahrzeug 1EFH…, Steuergerät 1EFC… — nur der Kennbuchstabe an Stelle 4 unterscheidet sich.
                if TrackClassifier.sameEnc2VehicleBody(own, ref) {
                    let a = own[own.index(own.startIndex, offsetBy: 3)]
                    let b = ref[ref.index(ref.startIndex, offsetBy: 3)]
                    return "gleiche Fahrzeug-SN; 4. Zeichen \(a) statt \(b) ist die Steuergeräte-Kennung (werkseitig so)"
                }
                return "gleiche Fahrzeug-SN"
            case .some(false): return "andere Fahrzeug-SN — weicht ab"
            case .none: return "Fahrzeug-SN"
            }
        case .module:
            return isRawHexIdentifier(entry.serial)
                ? "eigene Board-Kennung (nur Rohwert, keine lesbare SN)"
                : "eigene Board-ID"
        case .battery:
            return isRawHexIdentifier(entry.serial)
                ? "Akku-Kennung (nur Rohwert, keine lesbare SN)"
                : "Akku-SN"
        case .placeholder: return "leer / Platzhalter"
        case .unknown: return "nicht zuordenbar"
        }
    }

    /// Anzeigename eines Boards im Bericht. Auf G3/F3/ZT3 kommt die „Display“-Nummer meist aus dem
    /// Bluetooth-Namen (wie in SHU), nicht aus einem Display-Register.
    static func displayName(board: String, reading: IntegrityReading) -> String {
        guard board == "Display" else { return "\(board)-SN" }
        return displaySerialFromRegister(reading) ? "Display-SN" : "Fahrzeug-SN (Bluetooth-Name)"
    }

    /// true, wenn die Fahrzeug-SN aus dem Display-Register (`dis_sn`) stammt.
    static func displaySerialFromRegister(_ reading: IntegrityReading) -> Bool {
        guard let sn = normalized(reading.serialDisplay) else { return false }
        return reading.rawRegisters.contains { raw in
            guard raw.name == "dis_sn" else { return false }
            if normalized(raw.valueDecoded)?.contains(sn) == true { return true }
            let hex = raw.valueHex.replacingOccurrences(of: " ", with: "")
            var bytes: [UInt8] = []
            var i = hex.startIndex
            while let j = hex.index(i, offsetBy: 2, limitedBy: hex.endIndex), i < hex.endIndex {
                if let b = UInt8(hex[i..<j], radix: 16) { bytes.append(b) }
                i = j
            }
            let ascii = String(bytes: bytes.filter { $0 >= 0x20 && $0 < 0x7F }, encoding: .ascii)
            return normalized(ascii)?.contains(sn) == true
        }
    }

    /// Nicht lesbare Kennung: nur Hex-Zeichen, lang (≥ 16) — z. B. BLE/BMS-Register ohne ASCII-SN.
    static func isRawHexIdentifier(_ value: String?) -> Bool {
        guard let sn = normalized(value), sn.count >= 16 else { return false }
        return sn.unicodeScalars.allSatisfy { CharacterSet(charactersIn: "0123456789ABCDEF").contains($0) }
    }

    /// Hex-Rohwert lesbar gruppiert („326B 0A85 …“).
    static func groupedHex(_ value: String) -> String {
        let chars = Array(value.replacingOccurrences(of: " ", with: ""))
        return stride(from: 0, to: chars.count, by: 4)
            .map { String(chars[$0..<min($0 + 4, chars.count)]) }
            .joined(separator: " ")
    }

    // MARK: Helpers

    private static func vehicleBoard(_ reading: IntegrityReading) -> String? {
        if let d = normalized(reading.serialDisplay), looksLikeVehicleSerial(d), !isPlaceholder(d) { return "Display" }
        if let v = normalized(reading.serialVcu), looksLikeVehicleSerial(v), !isPlaceholder(v) { return "VCU" }
        return nil
    }

    private static func vehicleReference(_ reading: IntegrityReading) -> String? {
        switch vehicleBoard(reading) {
        case "Display": return reading.serialDisplay?.trimmingCharacters(in: .whitespacesAndNewlines)
        case "VCU": return reading.serialVcu?.trimmingCharacters(in: .whitespacesAndNewlines)
        default: return nil
        }
    }

    private static func sameVehicle(_ a: IntegrityReading, _ b: IntegrityReading) -> Bool {
        guard let x = normalized(vehicleReference(a)), let y = normalized(vehicleReference(b)) else { return false }
        return x == y || TrackClassifier.sameEnc2VehicleBody(x, y)
    }

    private static func normalized(_ value: String?) -> String? {
        TrackClassifier.normalizedSerial(value)
    }
}
