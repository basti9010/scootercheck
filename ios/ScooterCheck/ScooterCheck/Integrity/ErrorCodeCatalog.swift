import Foundation

// MARK: - Fehlercodes mit Erklärung

/// Übersetzt den ausgelesenen Fehlercode in Klartext.
///
/// Grundlage: Fehlerliste der Segway-Ninebot-Max-Reihe (u. a. Levy Fleets,
/// „Segway Max Error Codes“, abgerufen 2026-12-15). Xiaomi-Roller stammen von Ninebot
/// und nutzen meist dieselben Nummern; Abweichungen je Modell und Firmware sind möglich.
/// Das Fehlerregister liefert die Nummer als Zahl (z. B. 0x0015 = Fehler 21).
enum ErrorCodeCatalog {

    struct Entry: Equatable, Sendable {
        let code: Int
        let meaning: String
        /// Wo ein Prüfer genauer hinsehen sollte (Tausch, Fremd-Firmware). nil = reiner Defekt.
        let inspectionHint: String?
    }

    static let factId = "error.explained"

    static let entries: [Int: Entry] = {
        let list: [Entry] = [
            .init(code: 10, meaning: "Display und Controller kommunizieren nicht", inspectionHint: nil),
            .init(code: 11, meaning: "Strommessung Motorphase A gestört", inspectionHint: nil),
            .init(code: 12, meaning: "Strommessung Motorphase B gestört", inspectionHint: nil),
            .init(code: 13, meaning: "Strommessung Motorphase C gestört", inspectionHint: nil),
            .init(code: 14, meaning: "Gashebel-Sensor gestört", inspectionHint: nil),
            .init(code: 15, meaning: "Bremssensor links gestört", inspectionHint: nil),
            .init(code: 16, meaning: "Bremssensor rechts gestört", inspectionHint: nil),
            .init(code: 18, meaning: "Hallsensor im Motor gestört", inspectionHint: nil),
            .init(code: 19, meaning: "Akkuspannung auffällig", inspectionHint: nil),
            .init(code: 21, meaning: "Kommunikation mit dem Akku (BMS) gestört", inspectionHint: nil),
            .init(code: 22, meaning: "Falsches BMS-Passwort",
                  inspectionHint: "Tritt auf, wenn der Akku nicht zum Controller gehört, etwa nach einem Akkutausch."),
            .init(code: 23, meaning: "Akku meldet eine Standard-Seriennummer",
                  inspectionHint: "Typisch für einen Ersatzakku ohne eingetragene Seriennummer."),
            .init(code: 24, meaning: "Systemspannung auffällig", inspectionHint: nil),
            .init(code: 26, meaning: "Fehler beim Speichern im Flash-Speicher", inspectionHint: nil),
            .init(code: 27, meaning: "Controller-Passwort falsch",
                  inspectionHint: "Kann nach einem Controllertausch oder Eingriff in die Firmware auftreten."),
            .init(code: 31, meaning: "Programmfehler in der Firmware (Sprungfehler)",
                  inspectionHint: "Kann auf eine beschädigte oder fremde Firmware hindeuten."),
            .init(code: 32, meaning: "IoT-Modul antwortet nicht", inspectionHint: nil),
            .init(code: 35, meaning: "Controller meldet eine Standard-Seriennummer",
                  inspectionHint: "Typisch für einen Ersatzcontroller ohne Fahrzeug-Seriennummer oder eine gelöschte Seriennummer."),
            .init(code: 37, meaning: "Ladebuchse oder Ladekabel defekt", inspectionHint: nil),
            .init(code: 39, meaning: "Temperatursensor im Akku gestört", inspectionHint: nil),
            .init(code: 40, meaning: "Temperatursensor im Controller gestört", inspectionHint: nil),
            .init(code: 41, meaning: "Motortemperatur auffällig", inspectionHint: nil),
            .init(code: 45, meaning: "Firmware für Privat- und Verleihbetrieb passt nicht",
                  inspectionHint: "Firmwarestände passen nicht zusammen, etwa nach Teiletausch oder Flashen."),
            .init(code: 50, meaning: "Temperatursensor oder Verleih-Firmware falsch eingerichtet", inspectionHint: nil),
            .init(code: 51, meaning: "Display- und Controller-Firmware passen nicht zusammen",
                  inspectionHint: "Firmwarestände passen nicht zusammen, etwa nach Teiletausch oder Flashen."),
            .init(code: 52, meaning: "E-Lock- und Controller-Firmware passen nicht zusammen",
                  inspectionHint: "Firmwarestände passen nicht zusammen, etwa nach Teiletausch oder Flashen."),
            .init(code: 54, meaning: "E-Lock und Controller kommunizieren nicht", inspectionHint: nil),
            .init(code: 55, meaning: "Sensor am Akkudeckel gestört", inspectionHint: nil)
        ]
        return Dictionary(uniqueKeysWithValues: list.map { ($0.code, $0) })
    }()

    /// "0x0015", "21", "0015" → 21. nil, wenn nicht lesbar.
    static func parse(_ value: String?) -> Int? {
        guard var s = value?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty, s != "—" else { return nil }
        if s.lowercased().hasPrefix("0x") {
            s = String(s.dropFirst(2))
            return Int(s, radix: 16)
        }
        return Int(s)
    }

    static func entry(for code: Int) -> Entry? { entries[code] }

    /// Klartext einer Nummer, auch für unbekannte Codes.
    static func describe(_ code: Int) -> String {
        if code == 0 { return "Kein Fehler gespeichert" }
        if let e = entries[code] { return "Fehler \(code): \(e.meaning)" }
        return "Fehler \(code) (0x\(String(format: "%04X", code))): nicht in der Fehlerliste"
    }

    // MARK: Facts

    static func buildFacts(reading: IntegrityReading) -> [MeasuredFact] {
        guard let code = parse(reading.errorCode) else { return [] }
        let entry = entries[code]
        let status: FactStatus = code == 0 ? .regelkonform : .abweichend
        let bewertung: String
        if code == 0 {
            bewertung = "Kein aktiver Fehler"
        } else if let hint = entry?.inspectionHint {
            bewertung = "Hinweis für die Prüfung: \(hint)"
        } else if entry != nil {
            bewertung = "Technischer Defekt oder Störung, kein Hinweis auf Manipulation"
        } else {
            bewertung = "Unbekannter Code, Bedeutung nicht gesichert"
        }
        return [MeasuredFact(
            id: factId,
            group: .error,
            title: "Fehlercode erklärt",
            auslesewert: describe(code),
            sollwert: "Kein Fehler",
            status: status,
            bewertung: bewertung,
            erlaeuterung: """
            Übersetzung des Fehlerregisters nach der Segway-Ninebot-Fehlerliste. Xiaomi nutzt meist dieselben \
            Nummern; je nach Modell und Firmware kann eine Bedeutung abweichen. Ein Fehlercode allein beweist \
            keine Manipulation.
            """,
            raw: reading.errorCode
        )]
    }

    // MARK: Report

    static func reportGroup(result: IntegrityResult) -> ProtocolReportDocument.TechnicalGroup? {
        guard let code = parse(result.reading.errorCode) else { return nil }
        var rows: [ProtocolReportDocument.KeyValue] = [
            .init(key: "Fehlerregister", value: result.reading.errorCode ?? "—", kind: "measured"),
            .init(key: "Bedeutung", value: describe(code), kind: "interpreted")
        ]
        if let hint = entries[code]?.inspectionHint {
            rows.append(.init(key: "Hinweis für die Prüfung", value: hint, kind: "interpreted"))
        }
        return .init(title: "Fehlercodes", rows: rows)
    }
}
