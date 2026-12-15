import Foundation
import Combine

// MARK: - Geführter Aufbock-Test

/// Ergebnis des Aufbock-Tests: Roller aufgebockt, Antriebsrad dreht frei, 30 s Vollgas.
/// Gemessen wird, was der Roller selbst über BLE meldet (Tempo, Akkustrom). Nur Lesen.
struct StandTestReport: Codable, Hashable, Sendable {
    struct Sample: Codable, Hashable, Sendable {
        /// Sekunden seit Start.
        let t: Double
        let speedKmh: Double?
        let currentA: Double?
        let powerW: Double?
    }

    let startedAt: Date
    let plannedSeconds: Double
    let durationSeconds: Double
    /// false = vorzeitig beendet.
    let completed: Bool
    let peakSpeedKmh: Double?
    let peakCurrentA: Double?
    let peakPowerW: Double?
    /// Zulässiges Limit zum Testzeitpunkt (DE: 22 km/h).
    let allowedKmh: Double
    let samples: [Sample]

    var speedSampleCount: Int { samples.filter { $0.speedKmh != nil }.count }

    /// Ab dieser gemessenen Spitze gilt das Tempo als über dem zulässigen Wert.
    /// Ein halber km/h Puffer fängt Rundung und Anzeige-Schwankung ab (22,4 → 22).
    var exceedThresholdKmh: Double { allowedKmh + 0.5 }

    var exceedsAllowed: Bool {
        guard let peak = peakSpeedKmh else { return false }
        return peak >= exceedThresholdKmh
    }
}

// MARK: - Recorder

/// Zeichnet die Livedaten während des Aufbock-Tests auf.
@MainActor
final class StandTestRecorder: ObservableObject {
    enum Phase: Equatable {
        case ready
        case running
        case finished
    }

    static let defaultSeconds: Double = 30

    @Published private(set) var phase: Phase = .ready
    @Published private(set) var elapsed: Double = 0
    @Published private(set) var peakSpeedKmh: Double?
    @Published private(set) var peakCurrentA: Double?
    @Published private(set) var peakPowerW: Double?
    @Published private(set) var report: StandTestReport?

    let plannedSeconds: Double
    let allowedKmh: Double
    private var startedAt: Date?
    private var samples: [StandTestReport.Sample] = []
    private var timer: AnyCancellable?
    private let now: () -> Date

    init(allowedKmh: Double, plannedSeconds: Double = StandTestRecorder.defaultSeconds, now: @escaping () -> Date = { Date() }) {
        self.allowedKmh = allowedKmh
        self.plannedSeconds = plannedSeconds
        self.now = now
    }

    var remaining: Double { max(0, plannedSeconds - elapsed) }

    func start(withTimer: Bool = true) {
        samples = []
        peakSpeedKmh = nil
        peakCurrentA = nil
        peakPowerW = nil
        report = nil
        elapsed = 0
        startedAt = now()
        phase = .running
        if withTimer {
            timer = Timer.publish(every: 0.25, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in
                    Task { @MainActor in self?.tick() }
                }
        }
    }

    /// Prüft die Restzeit; beendet den Test nach `plannedSeconds`.
    func tick() {
        guard phase == .running, let startedAt else { return }
        elapsed = now().timeIntervalSince(startedAt)
        if elapsed >= plannedSeconds {
            finish(completed: true)
        }
    }

    func ingest(_ snap: LiveTelemetrySnapshot) {
        guard phase == .running, let startedAt else { return }
        let t = now().timeIntervalSince(startedAt)
        let speed = snap.speedKmh.flatMap { RegisterScale.isPlausibleScooterSpeedKmh($0) ? $0 : nil }
        // Entladestrom kann je nach BMS negativ gemeldet werden — Betrag zählt.
        let current = snap.currentA.map { abs($0) }.flatMap { $0 < 200 ? $0 : nil }
        let power = snap.powerW.flatMap { $0 < 5_000 ? $0 : nil }
        guard speed != nil || current != nil || power != nil else { return }
        samples.append(.init(t: (t * 10).rounded() / 10, speedKmh: speed, currentA: current, powerW: power))
        if let speed { peakSpeedKmh = max(peakSpeedKmh ?? 0, speed) }
        if let current { peakCurrentA = max(peakCurrentA ?? 0, current) }
        if let power { peakPowerW = max(peakPowerW ?? 0, power) }
    }

    func stopEarly() {
        guard phase == .running else { return }
        finish(completed: false)
    }

    func reset() {
        timer?.cancel()
        timer = nil
        phase = .ready
        elapsed = 0
        report = nil
    }

    private func finish(completed: Bool) {
        timer?.cancel()
        timer = nil
        let start = startedAt ?? now()
        let duration = min(plannedSeconds, now().timeIntervalSince(start))
        elapsed = duration
        report = StandTestReport(
            startedAt: start,
            plannedSeconds: plannedSeconds,
            durationSeconds: (duration * 10).rounded() / 10,
            completed: completed,
            peakSpeedKmh: peakSpeedKmh,
            peakCurrentA: peakCurrentA,
            peakPowerW: peakPowerW,
            allowedKmh: allowedKmh,
            samples: samples
        )
        phase = .finished
    }
}

// MARK: - Bewertung, Fakten, Bericht

enum StandTestCheck {
    static let factId = "speed.standtest"

    /// Zulässige Höchstgeschwindigkeit für den Test (DE: 22 km/h).
    static func allowedKmh(for profile: ScooterProfile) -> Double {
        profile.stockInternalLimitKmh
    }

    static func sentence(for report: StandTestReport) -> String {
        guard let peak = report.peakSpeedKmh else {
            return "Keine Geschwindigkeit empfangen, Test nicht auswertbar."
        }
        let peakText = String(format: "%.1f km/h", peak)
        let allowedText = String(format: "%.0f km/h", report.allowedKmh)
        if report.exceedsAllowed {
            return "Gemessene Spitze \(peakText) liegt über den zulässigen \(allowedText). Das belegt eine höhere Höchstgeschwindigkeit als zulässig."
        }
        if !report.completed {
            return "Test vorzeitig beendet. Gemessene Spitze \(peakText), zulässig \(allowedText)."
        }
        return "Gemessene Spitze \(peakText), zulässig sind \(allowedText). Im Test keine Überschreitung."
    }

    static func buildFacts(reading: IntegrityReading, profile: ScooterProfile) -> [MeasuredFact] {
        guard let report = reading.standTest else { return [] }
        let status: FactStatus
        if report.peakSpeedKmh == nil {
            status = .nichtFeststellbar
        } else if report.exceedsAllowed {
            status = .erheblichAbweichend
        } else {
            // Unauffälliger Test ist kein Nachweis des Serienzustands (z. B. falscher Fahrmodus).
            status = report.completed ? .regelkonform : .nichtFeststellbar
        }
        var details: [String] = []
        if let a = report.peakCurrentA { details.append(String(format: "Spitzenstrom %.1f A", a)) }
        if let w = report.peakPowerW { details.append(String(format: "Spitzenleistung %.0f W", w)) }
        details.append(String(format: "%.0f s von %.0f s", report.durationSeconds, report.plannedSeconds))
        details.append("\(report.speedSampleCount) Tempo-Messpunkte")
        return [MeasuredFact(
            id: factId,
            group: .speed,
            title: "Aufbock-Test (Vollgas, Rad frei)",
            auslesewert: report.peakSpeedKmh.map { String(format: "%.1f km/h Spitze", $0) } ?? "keine Messwerte",
            sollwert: String(format: "bis %.0f km/h", report.allowedKmh),
            status: status,
            bewertung: sentence(for: report),
            erlaeuterung: """
            Geführter Test: Roller aufgebockt, Antriebsrad frei, \(Int(report.plannedSeconds)) s Vollgas in der \
            höchsten Fahrstufe. Gemessen wurde das vom Roller selbst gemeldete Tempo. \(details.joined(separator: ", ")). \
            Eine Spitze ab \(String(format: "%.1f", report.exceedThresholdKmh)) km/h gilt als Überschreitung. Ein \
            unauffälliger Test bestätigt keinen Serienzustand, etwa wenn nicht die schnellste Fahrstufe gewählt war \
            oder die Firmware das Tempo nur unter Last freigibt.
            """,
            raw: report.peakSpeedKmh.map { String($0) },
            volatility: nil,
            evidenceClass: nil,
            sourceBoard: "Livedaten",
            sourceRegister: nil,
            rawHex: nil,
            resetsOnPowerOff: nil
        )]
    }

    static func reportGroup(result: IntegrityResult) -> ProtocolReportDocument.TechnicalGroup? {
        guard let report = result.reading.standTest else { return nil }
        var rows: [ProtocolReportDocument.KeyValue] = []
        rows.append(.init(key: "Durchgeführt", value: report.startedAt.formatted(date: .numeric, time: .shortened), kind: "metadata"))
        rows.append(.init(
            key: "Dauer",
            value: String(format: "%.0f s von %.0f s%@", report.durationSeconds, report.plannedSeconds, report.completed ? "" : " (vorzeitig beendet)"),
            kind: "metadata"
        ))
        if let peak = report.peakSpeedKmh {
            rows.append(.init(key: "Gemessene Spitze", value: String(format: "%.1f km/h", peak), kind: "measured"))
        }
        rows.append(.init(key: "Zulässig", value: String(format: "bis %.0f km/h", report.allowedKmh), kind: "interpreted"))
        if let a = report.peakCurrentA {
            rows.append(.init(key: "Spitzenstrom", value: String(format: "%.1f A", a), kind: "measured"))
        }
        if let w = report.peakPowerW {
            rows.append(.init(key: "Spitzenleistung", value: String(format: "%.0f W", w), kind: "measured"))
        }
        rows.append(.init(key: "Ergebnis", value: sentence(for: report), kind: "interpreted"))
        return .init(title: "Aufbock-Test", rows: rows)
    }

    /// Übernimmt den Test in ein bestehendes Ergebnis, ohne Urteil oder Evidenz neu zu rechnen.
    static func applying(_ report: StandTestReport, to result: IntegrityResult) -> IntegrityResult {
        var reading = result.reading
        reading.standTest = report
        var facts = result.facts.filter { $0.id != factId }
        facts += buildFacts(reading: reading, profile: result.profile)
        var findings = result.findings.filter { $0.id != "finding.\(factId)" }
        if let fact = facts.last, fact.id == factId, fact.status == .erheblichAbweichend {
            findings.append(Finding(
                id: "finding.\(factId)",
                severity: .erheblichAbweichend,
                title: fact.title,
                detail: fact.bewertung,
                relatedFactIds: [factId],
                trackHint: result.trackMatch.trackId
            ))
        }
        return IntegrityResult(
            sessionId: result.sessionId,
            profile: result.profile,
            reading: reading,
            facts: facts,
            findings: findings,
            trackMatch: result.trackMatch,
            score: result.score,
            verdict: result.verdict,
            evidence: result.evidence,
            analyzedAt: result.analyzedAt,
            disclaimer: result.disclaimer,
            unlockRescan: result.unlockRescan
        )
    }
}
