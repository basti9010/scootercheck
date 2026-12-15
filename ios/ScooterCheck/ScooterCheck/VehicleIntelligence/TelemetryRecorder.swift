import Foundation

struct TelemetryRecordedSample: Equatable, Sendable, Identifiable {
    var id: UUID = UUID()
    var capturedAt: Date
    var snapshot: LiveTelemetrySnapshot?
    var gapAfterPrevious: Bool
    var isConnectionGapMarker: Bool
    var note: String?
}

struct TelemetryRecordingSession: Equatable, Sendable, Identifiable {
    var id: UUID = UUID()
    var startedAt: Date
    var endedAt: Date?
    var samples: [TelemetryRecordedSample]
    var notes: [String]
}

/// Records live telemetry samples with honest gap markers — never fabricates fills.
@MainActor
final class TelemetryRecorder: ObservableObject {
    static let defaultGapThreshold: TimeInterval = 3.0
    static let defaultSampleLimit = 2_000

    @Published private(set) var isRecording = false
    @Published private(set) var activeSession: TelemetryRecordingSession?
    @Published private(set) var archivedSessions: [TelemetryRecordingSession] = []
    @Published private(set) var sampleCount = 0
    @Published private(set) var gapCount = 0

    var gapThreshold: TimeInterval = TelemetryRecorder.defaultGapThreshold
    var sampleLimit: Int = TelemetryRecorder.defaultSampleLimit

    func start(at: Date = Date()) {
        guard !isRecording else { return }
        isRecording = true
        sampleCount = 0
        gapCount = 0
        activeSession = TelemetryRecordingSession(
            startedAt: at,
            endedAt: nil,
            samples: [],
            notes: []
        )
    }

    func stop(at: Date = Date()) {
        guard isRecording, var session = activeSession else { return }
        session.endedAt = at
        archivedSessions.insert(session, at: 0)
        activeSession = nil
        isRecording = false
    }

    func ingest(_ snap: LiveTelemetrySnapshot, at: Date = Date()) {
        guard isRecording, var session = activeSession else { return }

        var gap = false
        if let last = session.samples.last(where: { !$0.isConnectionGapMarker }) {
            let delta = at.timeIntervalSince(last.capturedAt)
            if delta > gapThreshold {
                gap = true
                gapCount += 1
            }
        }

        let sample = TelemetryRecordedSample(
            capturedAt: at,
            snapshot: snap,
            gapAfterPrevious: gap,
            isConnectionGapMarker: false,
            note: gap ? "Lücke > \(Int(gapThreshold))s — keine Interpolation" : nil
        )
        session.samples.append(sample)
        sampleCount += 1
        activeSession = session

        if sampleCount >= sampleLimit {
            session.notes.append("Sample-Limit \(sampleLimit) erreicht — Aufzeichnung gestoppt")
            activeSession = session
            stop(at: at)
        }
    }

    /// Inserts an empty stale gap marker — no speed/V/I invention.
    func markConnectionGap(at: Date = Date(), note: String = "Verbindungsunterbrechung") {
        guard isRecording, var session = activeSession else { return }
        let marker = TelemetryRecordedSample(
            capturedAt: at,
            snapshot: nil,
            gapAfterPrevious: true,
            isConnectionGapMarker: true,
            note: note
        )
        session.samples.append(marker)
        session.notes.append(note)
        gapCount += 1
        activeSession = session
    }
}

// MARK: - CSV-Export

/// Kopfdaten für den CSV-Export (Fahrzeug, Seriennummer, zulässiges Tempo).
struct TelemetryCSVContext: Equatable, Sendable {
    var vehicleName: String?
    var serialNumber: String?
    /// Zulässiges Tempo (DE 22 km/h). Messpunkte darüber werden markiert.
    var allowedSpeedKmh: Double?
    var isDemo: Bool = false
}

/// Exportiert eine Aufzeichnung als CSV für Excel/Numbers (deutsches Format:
/// Semikolon als Trenner, Komma als Dezimalzeichen, UTF-8 mit BOM).
/// Lücken bleiben leere Zeilen mit Hinweis — es wird nichts aufgefüllt.
enum TelemetryCSVExporter {
    static let separator = ";"

    static let columns = [
        "Zeit",
        "Sekunden seit Start",
        "Tempo km/h",
        "Über zulässig",
        "Akku %",
        "Spannung V",
        "Strom A",
        "Leistung W",
        "Reichweite km",
        "Strecke km",
        "Fahrzeit min",
        "Temp. Controller °C",
        "Temp. Akku °C",
        "Lücke",
        "Hinweis",
    ]

    static func csv(
        session: TelemetryRecordingSession,
        context: TelemetryCSVContext = TelemetryCSVContext(),
        timeZone: TimeZone = .current
    ) -> String {
        var lines: [String] = []
        lines.append(contentsOf: headerLines(session: session, context: context, timeZone: timeZone))
        lines.append(columns.map(escape).joined(separator: separator))
        for sample in session.samples {
            lines.append(row(sample, session: session, context: context, timeZone: timeZone))
        }
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    /// Schreibt die CSV in eine temporäre Datei zum Teilen. Gibt nil zurück, wenn es nichts zu exportieren gibt.
    static func writeTemporaryFile(
        session: TelemetryRecordingSession,
        context: TelemetryCSVContext = TelemetryCSVContext(),
        directory: URL = FileManager.default.temporaryDirectory
    ) -> URL? {
        guard !session.samples.isEmpty else { return nil }
        let text = csv(session: session, context: context)
        var data = Data([0xEF, 0xBB, 0xBF])
        data.append(Data(text.utf8))
        let url = directory.appendingPathComponent(fileName(session: session, context: context))
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    static func fileName(session: TelemetryRecordingSession, context: TelemetryCSVContext) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd_HH-mm"
        let stamp = f.string(from: session.startedAt)
        let serial = (context.serialNumber ?? "")
            .filter { $0.isLetter || $0.isNumber }
        let parts = ["ScooterCheck-Aufzeichnung", context.isDemo ? "DEMO" : nil, serial.isEmpty ? nil : serial, stamp]
        return parts.compactMap { $0 }.joined(separator: "_") + ".csv"
    }

    // MARK: Helpers

    private static func headerLines(
        session: TelemetryRecordingSession,
        context: TelemetryCSVContext,
        timeZone: TimeZone
    ) -> [String] {
        let measured = session.samples.filter { !$0.isConnectionGapMarker }
        let speeds = measured.compactMap { $0.snapshot?.speedKmh }
        let gaps = session.samples.filter { $0.gapAfterPrevious }.count
        var meta: [(String, String)] = []
        if context.isDemo {
            meta.append(("Hinweis", "DEMO-Daten ohne echten Roller"))
        }
        meta.append(("Fahrzeug", context.vehicleName ?? "—"))
        meta.append(("Seriennummer", context.serialNumber ?? "—"))
        meta.append(("Beginn", timestamp(session.startedAt, timeZone: timeZone)))
        meta.append(("Ende", session.endedAt.map { timestamp($0, timeZone: timeZone) } ?? "läuft noch"))
        meta.append(("Messpunkte", "\(measured.count)"))
        meta.append(("Lücken", "\(gaps)"))
        if let peak = speeds.max() {
            meta.append(("Höchstwert km/h", number(peak, digits: 1)))
        }
        if let allowed = context.allowedSpeedKmh {
            meta.append(("Zulässig km/h", number(allowed, digits: 0)))
            let over = speeds.filter { $0 > allowed + 0.5 }.count
            meta.append(("Messpunkte über zulässig", "\(over)"))
        }
        for note in session.notes {
            meta.append(("Notiz", note))
        }
        return meta.map { "\(escape($0.0))\(separator)\(escape($0.1))" } + [""]
    }

    private static func row(
        _ sample: TelemetryRecordedSample,
        session: TelemetryRecordingSession,
        context: TelemetryCSVContext,
        timeZone: TimeZone
    ) -> String {
        let s = sample.snapshot
        let elapsed = sample.capturedAt.timeIntervalSince(session.startedAt)
        var over = ""
        if let speed = s?.speedKmh, let allowed = context.allowedSpeedKmh {
            over = speed > allowed + 0.5 ? "ja" : "nein"
        }
        let cells: [String] = [
            timestamp(sample.capturedAt, timeZone: timeZone),
            number(elapsed, digits: 1),
            s?.speedKmh.map { number($0, digits: 1) } ?? "",
            over,
            s?.batteryPercent.map(String.init) ?? "",
            s?.voltageV.map { number($0, digits: 2) } ?? "",
            s?.currentA.map { number($0, digits: 2) } ?? "",
            s?.powerW.map { number($0, digits: 0) } ?? "",
            s?.remainKm.map { number($0, digits: 1) } ?? "",
            s?.tripKm.map { number($0, digits: 2) } ?? "",
            s?.tripMinutes.map(String.init) ?? "",
            s?.controllerTempC.map { number($0, digits: 1) } ?? "",
            s?.batteryTempC.map { number($0, digits: 1) } ?? "",
            sample.isConnectionGapMarker ? "Verbindung" : (sample.gapAfterPrevious ? "ja" : ""),
            sample.note ?? "",
        ]
        return cells.map(escape).joined(separator: separator)
    }

    static func number(_ value: Double, digits: Int) -> String {
        String(format: "%.\(digits)f", value).replacingOccurrences(of: ".", with: ",")
    }

    static func timestamp(_ date: Date, timeZone: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = timeZone
        f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return f.string(from: date)
    }

    /// Setzt Anführungszeichen, wenn ein Feld Trenner, Zeilenumbruch oder Anführungszeichen enthält.
    /// Felder, die mit = + - @ beginnen, werden entschärft, damit Excel sie nicht als Formel ausführt.
    static func escape(_ field: String) -> String {
        var value = field
        if let first = value.first, "=+@".contains(first) || (first == "-" && Double(value.replacingOccurrences(of: ",", with: ".")) == nil) {
            value = "'" + value
        }
        if value.contains(separator) || value.contains("\"") || value.contains("\n") || value.contains("\r") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}

extension TelemetryRecorder {
    /// Laufende Aufzeichnung, sonst die zuletzt beendete — was der Export teilt.
    var exportableSession: TelemetryRecordingSession? {
        if let active = activeSession, !active.samples.isEmpty { return active }
        return archivedSessions.first(where: { !$0.samples.isEmpty })
    }
}
