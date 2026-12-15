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

    /// So lange muss ein Tempo mindestens gehalten werden, damit es zählt (Sekunden).
    static let holdSeconds: Double = 3
    /// Toleranz über dem zulässigen Wert: Ein unbelastetes Rad dreht schneller als im Fahrbetrieb.
    static let toleranceKmh: Double = 2

    /// Höchstes Tempo, das über mindestens `holdSeconds` ununterbrochen gehalten wurde.
    /// Kurze Spitzen beim Hochbeschleunigen (Überschwinger) fallen dadurch heraus.
    var sustainedSpeedKmh: Double? {
        Self.sustainedSpeed(samples: samples, holdSeconds: Self.holdSeconds)
    }

    /// Ab diesem gehaltenen Tempo gilt der Test als Indiz für ein höheres Tempo.
    var exceedThresholdKmh: Double { allowedKmh + Self.toleranceKmh }

    var exceedsAllowed: Bool {
        guard let held = sustainedSpeedKmh else { return false }
        return held >= exceedThresholdKmh
    }

    /// Gleitendes Fenster: für jeden Startpunkt das niedrigste Tempo der nächsten `holdSeconds`,
    /// davon das Maximum. Ein Fenster zählt nur mit mindestens drei Messpunkten, die es abdecken.
    static func sustainedSpeed(samples: [Sample], holdSeconds: Double) -> Double? {
        let points = samples.compactMap { s in s.speedKmh.map { (t: s.t, v: $0) } }.sorted { $0.t < $1.t }
        guard points.count >= 3 else { return nil }
        var best: Double?
        for i in points.indices {
            let end = points[i].t + holdSeconds
            guard let last = points.last, last.t >= end - 0.05 else { break }
            let window = points[i...].prefix { $0.t <= end + 0.05 }
            guard window.count >= 3, let low = window.map({ $0.v }).min() else { continue }
            best = max(best ?? low, low)
        }
        return best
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
        guard report.peakSpeedKmh != nil else {
            return "Keine Geschwindigkeit empfangen, Test nicht auswertbar."
        }
        let allowedText = String(format: "%.0f km/h", report.allowedKmh)
        guard let held = report.sustainedSpeedKmh else {
            return "Kein Tempo lange genug gehalten (mind. \(Int(StandTestReport.holdSeconds)) s), Test nicht auswertbar."
        }
        let heldText = String(format: "%.1f km/h", held)
        if report.exceedsAllowed {
            return "Gehaltenes Tempo \(heldText) liegt deutlich über den zulässigen \(allowedText). Indiz für eine höhere Höchstgeschwindigkeit."
        }
        if !report.completed {
            return "Test vorzeitig beendet. Gehaltenes Tempo \(heldText), zulässig \(allowedText)."
        }
        return "Gehaltenes Tempo \(heldText), zulässig sind \(allowedText). Im Test keine Überschreitung."
    }

    static func buildFacts(reading: IntegrityReading, profile: ScooterProfile) -> [MeasuredFact] {
        guard let report = reading.standTest else { return [] }
        let status: FactStatus
        if report.sustainedSpeedKmh == nil {
            status = .nichtFeststellbar
        } else if report.exceedsAllowed {
            // Nur Indiz: Leerlauf am aufgebockten Rad ist nicht der Fahrbetrieb. Urteil bleibt unberührt.
            status = .abweichend
        } else {
            // Unauffälliger Test ist kein Nachweis des Serienzustands (z. B. falscher Fahrmodus).
            status = report.completed ? .regelkonform : .nichtFeststellbar
        }
        var details: [String] = []
        if let p = report.peakSpeedKmh { details.append(String(format: "kurze Spitze %.1f km/h (nur Zusatzwert)", p)) }
        if let a = report.peakCurrentA { details.append(String(format: "Spitzenstrom %.1f A", a)) }
        if let w = report.peakPowerW { details.append(String(format: "Spitzenleistung %.0f W", w)) }
        details.append(String(format: "%.0f s von %.0f s", report.durationSeconds, report.plannedSeconds))
        details.append("\(report.speedSampleCount) Tempo-Messpunkte")
        return [MeasuredFact(
            id: factId,
            group: .speed,
            title: "Aufbock-Test (Vollgas, Rad frei)",
            auslesewert: report.sustainedSpeedKmh.map { String(format: "%.1f km/h gehalten", $0) } ?? "keine auswertbaren Messwerte",
            sollwert: String(format: "gehalten unter %.0f km/h (zulässig %.0f km/h + %.0f km/h Toleranz)",
                             report.exceedThresholdKmh, report.allowedKmh, StandTestReport.toleranceKmh),
            status: status,
            bewertung: sentence(for: report),
            erlaeuterung: """
            Geführter Test: Roller aufgebockt, Antriebsrad frei, \(Int(report.plannedSeconds)) s Vollgas in der \
            höchsten Fahrstufe. Gemessen wurde das vom Roller selbst gemeldete Tempo. \(details.joined(separator: ", ")). \
            Gewertet wird das höchste Tempo, das mindestens \(Int(StandTestReport.holdSeconds)) s gehalten wurde; kurze \
            Spitzen beim Hochbeschleunigen zählen nicht. Weil ein unbelastetes Rad schneller dreht als im Fahrbetrieb, \
            gilt erst ein gehaltenes Tempo ab \(String(format: "%.0f", report.exceedThresholdKmh)) km/h als Indiz. Ein \
            unauffälliger Test bestätigt keinen Serienzustand, etwa wenn nicht die schnellste Fahrstufe gewählt war \
            oder die Firmware das Tempo nur unter Last freigibt.
            """,
            raw: report.sustainedSpeedKmh.map { String($0) },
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
        if let held = report.sustainedSpeedKmh {
            rows.append(.init(
                key: "Gehaltenes Tempo (≥ \(Int(StandTestReport.holdSeconds)) s)",
                value: String(format: "%.1f km/h", held),
                kind: "measured"
            ))
        }
        if let peak = report.peakSpeedKmh {
            rows.append(.init(key: "Kurze Spitze (Zusatzwert)", value: String(format: "%.1f km/h", peak), kind: "measured"))
        }
        rows.append(.init(
            key: "Zulässig",
            value: String(format: "bis %.0f km/h, Indiz ab %.0f km/h gehalten", report.allowedKmh, report.exceedThresholdKmh),
            kind: "interpreted"
        ))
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
        // Indiz, kein Befund: Findings und Urteil bleiben unverändert.
        let findings = result.findings.filter { $0.id != "finding.\(factId)" }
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
