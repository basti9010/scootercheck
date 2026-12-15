import XCTest
@testable import ScooterCheck

/// Geführter Aufbock-Test (Feature 3).
@MainActor
final class StandTestTests: XCTestCase {

    private final class Clock {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
    }

    private func snap(speed: Double?, current: Double? = nil, voltage: Double? = nil) -> LiveTelemetrySnapshot {
        var s = LiveTelemetrySnapshot()
        s.speedKmh = speed
        s.currentA = current
        s.voltageV = voltage
        if let current, let voltage { s.powerW = abs(current * voltage) }
        return s
    }

    func testRecorderTracksPeaksAndFinishesAfterPlannedTime() {
        let clock = Clock()
        let rec = StandTestRecorder(allowedKmh: 22, plannedSeconds: 30, now: { clock.now })
        rec.start(withTimer: false)
        XCTAssertEqual(rec.phase, .running)
        for (i, v) in [5.0, 14.0, 21.8, 22.1, 21.9].enumerated() {
            clock.now += 1
            rec.ingest(snap(speed: v, current: -Double(i) * 2.5, voltage: 46))
        }
        clock.now += 26
        rec.tick()
        XCTAssertEqual(rec.phase, .finished)
        let report = try? XCTUnwrap(rec.report)
        XCTAssertEqual(report?.peakSpeedKmh, 22.1)
        XCTAssertEqual(report?.peakCurrentA, 10.0)
        XCTAssertEqual(report?.completed, true)
        XCTAssertEqual(report?.durationSeconds, 30)
        // Fenster über 3 s: bestes Fenster 2…5 s hat als Minimum 14 km/h.
        XCTAssertEqual(report?.sustainedSpeedKmh, 14.0)
        XCTAssertEqual(report?.exceedsAllowed, false)
    }

    func testImplausibleSpeedIgnored() {
        let rec = StandTestRecorder(allowedKmh: 22, plannedSeconds: 30)
        rec.start(withTimer: false)
        rec.ingest(snap(speed: 640))
        rec.ingest(snap(speed: 18))
        rec.stopEarly()
        XCTAssertEqual(rec.report?.peakSpeedKmh, 18)
        XCTAssertEqual(rec.report?.completed, false)
    }

    /// Hochbeschleunigen, kurzer Überschwinger auf `peak`, dann `plateau` gehalten (10 Hz).
    private func samples(plateau: Double, peak: Double) -> [StandTestReport.Sample] {
        var out: [StandTestReport.Sample] = []
        var step = 0
        func t() -> Double { Double(step) * 0.2 }
        for v in stride(from: 0.0, through: plateau, by: 2) { out.append(.init(t: t(), speedKmh: v, currentA: 12, powerW: 550)); step += 1 }
        out.append(.init(t: t(), speedKmh: peak, currentA: 15, powerW: 700)); step += 1
        while step < 125 {
            out.append(.init(t: t(), speedKmh: plateau + (step % 2 == 0 ? 0.2 : -0.2), currentA: 6, powerW: 280))
            step += 1
        }
        return out
    }

    private func report(peak: Double?, plateau: Double? = nil, completed: Bool = true) -> StandTestReport {
        StandTestReport(
            startedAt: Date(timeIntervalSince1970: 1_800_000_000),
            plannedSeconds: 30,
            durationSeconds: completed ? 30 : 12,
            completed: completed,
            peakSpeedKmh: peak,
            peakCurrentA: 14.2,
            peakPowerW: 650,
            allowedKmh: 22,
            samples: peak.map { samples(plateau: plateau ?? $0, peak: $0) } ?? []
        )
    }

    func testShortOvershootIsIgnored() {
        // Kurz 27 km/h beim Hochbeschleunigen, danach 22 km/h gehalten → keine Überschreitung.
        let rep = report(peak: 27, plateau: 22)
        XCTAssertEqual(rep.sustainedSpeedKmh ?? 0, 21.8, accuracy: 0.01)
        XCTAssertFalse(rep.exceedsAllowed)
    }

    func testHeldSpeedWithinToleranceIsNotFlagged() {
        XCTAssertFalse(report(peak: 24, plateau: 23.5).exceedsAllowed)
    }

    func testHeldSpeedAboveToleranceIsIndicatorOnly() {
        var r = IntegrityReading()
        r.standTest = report(peak: 33, plateau: 31)
        XCTAssertTrue(r.standTest?.exceedsAllowed == true)
        let fact = StandTestCheck.buildFacts(reading: r, profile: .maxG3D).first
        XCTAssertEqual(fact?.status, .abweichend)
        XCTAssertEqual(fact?.group, .speed)
        XCTAssertTrue(fact?.bewertung.hasPrefix("Gehaltenes Tempo 30.8 km/h") == true)
        XCTAssertTrue(fact?.bewertung.contains("Indiz") == true)
    }

    func testSustainedNeedsHoldTime() {
        let short: [StandTestReport.Sample] = [
            .init(t: 0, speedKmh: 30, currentA: nil, powerW: nil),
            .init(t: 1, speedKmh: 30, currentA: nil, powerW: nil),
            .init(t: 2, speedKmh: 30, currentA: nil, powerW: nil)
        ]
        XCTAssertNil(StandTestReport.sustainedSpeed(samples: short, holdSeconds: 3))
    }

    func testStockPeakIsNotConfirmation() {
        var r = IntegrityReading()
        r.standTest = report(peak: 21.6)
        let fact = StandTestCheck.buildFacts(reading: r, profile: .maxG3D).first
        XCTAssertEqual(fact?.status, .regelkonform)
        XCTAssertFalse(fact?.bewertung.lowercased().contains("serie bestätigt") == true)
        XCTAssertTrue(fact?.erlaeuterung.contains("bestätigt keinen Serienzustand") == true)
    }

    func testAbortedTestWithoutExceedIsNotDeterminable() {
        var r = IntegrityReading()
        r.standTest = report(peak: 15, completed: false)
        XCTAssertEqual(StandTestCheck.buildFacts(reading: r, profile: .maxG3D).first?.status, .nichtFeststellbar)
    }

    func testApplyingKeepsVerdictAndAddsReportSection() {
        var reading = IntegrityReading()
        reading.serialDisplay = "1CGBE2433C1234"
        reading.speedLimitKmh = 22
        let base = IntegrityAnalyzer.analyze(reading: reading, profile: .maxG3D)
        let updated = StandTestCheck.applying(report(peak: 33, plateau: 31.4), to: base)
        XCTAssertEqual(updated.verdict, base.verdict)
        XCTAssertEqual(updated.score, base.score)
        XCTAssertEqual(updated.sessionId, base.sessionId)
        XCTAssertEqual(updated.reading.standTest?.peakSpeedKmh, 33)
        // Indiz, kein Befund.
        XCTAssertEqual(updated.findings, base.findings)
        XCTAssertEqual(updated.facts.first { $0.id == StandTestCheck.factId }?.status, .abweichend)

        // Erneut anwenden ersetzt statt zu verdoppeln.
        let again = StandTestCheck.applying(report(peak: 21), to: updated)
        XCTAssertEqual(again.facts.filter { $0.id == StandTestCheck.factId }.count, 1)

        let doc = ProtocolReportBuilder.build(session: CheckSession(profile: .maxG3D, result: updated), result: updated)
        let group = doc.technicalGroups.first { $0.title == "Aufbock-Test" }
        XCTAssertEqual(group?.rows.first { $0.key == "Gehaltenes Tempo (≥ 3 s)" }?.value, "31.2 km/h")
        XCTAssertEqual(group?.rows.first { $0.key == "Kurze Spitze (Zusatzwert)" }?.value, "33.0 km/h")
    }

    func testStandTestSurvivesReanalysisAndJsonRoundTrip() throws {
        var reading = IntegrityReading()
        reading.standTest = report(peak: 28)
        let data = try JSONEncoder().encode(reading)
        let decoded = try JSONDecoder().decode(IntegrityReading.self, from: data)
        XCTAssertEqual(decoded.standTest?.peakSpeedKmh, 28)
        let result = IntegrityAnalyzer.analyze(reading: decoded, profile: .maxG3D)
        XCTAssertTrue(result.facts.contains { $0.id == StandTestCheck.factId })

        // Alte Auslesen ohne Feld bleiben lesbar.
        let legacy = try JSONDecoder().decode(IntegrityReading.self, from: try JSONEncoder().encode(IntegrityReading()))
        XCTAssertNil(legacy.standTest)
    }

    func testFocusModePollsOnlySpeedAndBatteryElectrics() {
        let ids = Set(DiagnosticMap.liveTelemetryFields(for: .maxG3D).map(\.id))
        let focus = ids.intersection(BleClient.liveFocusSpecIds)
        XCTAssertTrue(focus.contains("vcu_g3_speed"))
        XCTAssertTrue(focus.contains("bms_g3_current"))
        XCTAssertFalse(focus.contains("vcu_g3_remain"))
    }
}
