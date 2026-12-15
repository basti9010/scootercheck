import Foundation

/// Kontinuierlich gepollte Livedaten — DarknessBot-Parität für KickScooter (ohne EUC PWM/Pitch).
struct LiveTelemetrySnapshot: Equatable, Sendable {
    var updatedAt: Date = Date()
    var speedKmh: Double?
    var batteryPercent: Int?
    var voltageV: Double?
    var currentA: Double?
    var powerW: Double?
    var remainKm: Double?
    var tripKm: Double?
    var tripMinutes: Int?
    var controllerTempC: Double?
    var batteryTempC: Double?
    var rawRegisterCount: Int = 0

    var hasAnyValue: Bool {
        speedKmh != nil || batteryPercent != nil || voltageV != nil || currentA != nil
            || powerW != nil || remainKm != nil || controllerTempC != nil || batteryTempC != nil
    }

    mutating func apply(spec: DiagnosticMap.Spec, data: Data) {
        switch spec.id {
        case "vcu_g3_speed", "dis_speed", "g2_speed", "d_speed":
            if let raw = Nb.u16(data) {
                let kmh = RegisterScale.kmh(raw)
                if kmh >= 0, kmh < 120 { speedKmh = kmh }
                else if let packed = RegisterScale.g3StoredSpeedKmh(raw) { speedKmh = packed }
            }
        case "vcu_g3_battery", "dis_battery", "g2_battery", "d_battery":
            if let raw = Nb.u16(data) { batteryPercent = Int(raw) }
        case "bms_g3_voltage", "bms_voltage", "g2_bms_voltage", "d_bms_voltage":
            if let raw = Nb.u16(data) { voltageV = RegisterScale.volts(raw) }
        case "bms_g3_current", "g2_bms_current", "d_bms_current":
            if let raw = Nb.i16(data) { currentA = Double(raw) / 100.0 }
        case "dis_power":
            if let raw = Nb.i16(data) { powerW = abs(Double(raw)) }
        case "vcu_g3_remain", "dis_range", "g2_remain", "d_remain":
            if let raw = Nb.u16(data) { remainKm = RegisterScale.rangeKm(raw) }
        case "vcu_g3_trip":
            if let raw = Nb.u16(data) { tripKm = RegisterScale.g3TripMileageKm(raw) }
        case "g2_trip", "d_trip":
            if let raw = Nb.u16(data) { tripKm = RegisterScale.tripKm(raw) }
        case "vcu_g3_runtime_trip", "vcu_g3_ridetime_trip", "dis_trip_time",
             "g2_runtime", "g2_ridetime", "d_runtime":
            if let raw = Nb.u16(data) {
                tripMinutes = Int(RegisterScale.minutesFromSeconds(raw).rounded())
            }
        case "vcu_g3_bodytemp", "mcu_ctrl_temp", "g2_bodytemp", "d_bodytemp":
            if let raw = Nb.i16(data) { controllerTempC = RegisterScale.celsius(raw) }
        case "bms_g3_temp":
            if let t = DiagnosticMap.decodeBmsTempC(data) { batteryTempC = t }
        case "g2_bms_temp":
            if let raw = Nb.i16(data) { batteryTempC = RegisterScale.celsius(raw) }
        default:
            break
        }
        if let v = voltageV, let a = currentA {
            let w = abs(v * a)
            if w > 0, w < 5000 { powerW = w }
        }
        rawRegisterCount += 1
        updatedAt = Date()
    }
}

// MARK: - Demo-Modus (ohne Roller)

/// Beispielszenarien für Vorführungen und die App-Store-Prüfung. Nichts davon kommt von einem echten Roller;
/// Bericht, Live-Reiter und CSV sind überall als DEMO gekennzeichnet und werden nie gespeichert.
enum DemoScenario: String, CaseIterable, Identifiable, Sendable {
    case stock
    case webapp
    case shu

    var id: String { rawValue }

    /// Max G3 (DE): verbreitetster Prüffall.
    static let profile: ScooterProfile = .maxG3D
    /// Plausible Seriennummer im G3-Format (kein echtes Fahrzeug).
    static let serialNumber = "1CGBD2347C0815"

    var title: String {
        switch self {
        case .stock: return "Unveränderter Roller"
        case .webapp: return "Per Web-App getunt"
        case .shu: return "ScooterHacking-Firmware"
        }
    }

    var analyzerKind: IntegrityAnalyzer.DemoKind {
        switch self {
        case .stock: return .stock
        case .webapp: return .webapp
        case .shu: return .shu
        }
    }

    /// Höchsttempo der simulierten Fahrt im Live-Reiter.
    var rideTopKmh: Double {
        switch self {
        case .stock: return 21.4
        case .webapp: return 27.6
        case .shu: return 33.2
        }
    }

    /// Ausgelesene Werte: Analyzer-Demo plus einheitliche, realistische Kennung und Zustandswerte.
    func makeReading() -> IntegrityReading {
        var reading = IntegrityAnalyzer.fillDemo(analyzerKind, profile: Self.profile)
        let sn = Self.serialNumber
        reading.serialDisplay = sn
        reading.serialExpected = sn
        reading.serialMcu = sn
        reading.serialBle = sn
        reading.serialBms = sn
        reading.serialVcu = sn
        if reading.odometerKm == nil { reading.odometerKm = 1_284.6 }
        if reading.totalRideTimeMinutes == nil { reading.totalRideTimeMinutes = 4_410 }
        if reading.chargeCycles == nil { reading.chargeCycles = 138 }
        if reading.batteryPercent == nil { reading.batteryPercent = 71 }
        if reading.batteryVoltage == nil { reading.batteryVoltage = 40.9 }
        if reading.batteryHealth == nil { reading.batteryHealth = 89 }
        if reading.batteryTempC == nil { reading.batteryTempC = 23.0 }
        if reading.mcuTempC == nil { reading.mcuTempC = 29.0 }
        if reading.remainKm == nil { reading.remainKm = 24.5 }
        // Max-G3-Serienstände aus StockFirmwareCatalog.maxG3 (Analyzer-Demo nutzt ZT3-Versionen).
        reading.fwBle = "0.4.0"
        reading.fwBms = "4.1.6.8"
        if self == .stock {
            reading.fwMcu = "1.4.12"
            reading.fwVcu = "1.6.2"
            reading.fwEsc = nil
        }
        return reading
    }

    func makeResult() -> IntegrityResult {
        IntegrityAnalyzer.analyze(reading: makeReading(), profile: Self.profile)
    }
}

/// Erzeugt eine wiederholte, plausible Fahrt (60 s): anfahren, fahren, abbremsen, stehen.
enum DemoRideSimulator {
    static let cycleSeconds: TimeInterval = 60

    static func speedKmh(elapsed: TimeInterval, topKmh: Double) -> Double {
        let t = elapsed.truncatingRemainder(dividingBy: cycleSeconds)
        func ease(_ x: Double) -> Double { let c = min(max(x, 0), 1); return c * c * (3 - 2 * c) }
        let cruise = topKmh - 0.8
        switch t {
        case ..<3: return 0
        case ..<11: return cruise * ease((t - 3) / 8)
        case ..<40: return min(topKmh, cruise + 0.8 * sin((t - 11) / 3.1))
        case ..<46: return cruise + (12 - cruise) * ease((t - 40) / 6)
        case ..<52: return 12 + 0.4 * sin(t)
        case ..<57: return 12 * (1 - ease((t - 52) / 5))
        default: return 0
        }
    }

    /// Momentaufnahme ohne Strecke (Strecke/Restreichweite führt der Controller fort).
    static func snapshot(elapsed: TimeInterval, topKmh: Double, now: Date = Date()) -> LiveTelemetrySnapshot {
        let speed = speedKmh(elapsed: elapsed, topKmh: topKmh)
        let previous = speedKmh(elapsed: max(0, elapsed - 1), topKmh: topKmh)
        let accel = max(0, speed - previous)
        var snap = LiveTelemetrySnapshot()
        snap.updatedAt = now
        snap.speedKmh = (speed * 10).rounded() / 10
        snap.batteryPercent = max(5, 71 - Int(elapsed / 120))
        let current = speed < 0.5 ? 0.3 : 0.6 + speed * 0.34 + accel * 2.2
        let voltage = 40.9 - elapsed / 1_800 - current * 0.04
        snap.currentA = (current * 100).rounded() / 100
        snap.voltageV = (voltage * 100).rounded() / 100
        snap.powerW = (voltage * current).rounded()
        snap.controllerTempC = ((29 + min(elapsed / 120, 1) * 7) * 10).rounded() / 10
        snap.batteryTempC = ((23 + min(elapsed / 600, 1) * 3) * 10).rounded() / 10
        snap.rawRegisterCount = Int(elapsed)
        return snap
    }
}

/// Spielt die Demo-Fahrt ab und zeichnet sie in einem eigenen Recorder auf
/// (nie im Recorder echter Fahrten, damit kein Demo-Export dort landet).
@MainActor
final class DemoModeController: ObservableObject {
    static let tickInterval: TimeInterval = 1.0

    @Published private(set) var scenario: DemoScenario?
    @Published private(set) var telemetry = LiveTelemetrySnapshot()
    let recorder = TelemetryRecorder()

    var isActive: Bool { scenario != nil }

    private var timer: Timer?
    private var startedAt = Date()
    private var lastTick: Date?
    private var distanceKm = 0.0

    func start(_ scenario: DemoScenario, at: Date = Date(), autoTick: Bool = true) {
        stop(at: at)
        self.scenario = scenario
        startedAt = at
        lastTick = nil
        distanceKm = 0
        recorder.start(at: at)
        tick(at: at)
        guard autoTick else { return }
        let t = Timer(timeInterval: Self.tickInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick(at: Date()) }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop(at: Date = Date()) {
        timer?.invalidate()
        timer = nil
        guard scenario != nil else { return }
        if recorder.isRecording { recorder.stop(at: at) }
        scenario = nil
        telemetry = LiveTelemetrySnapshot()
    }

    func tick(at now: Date) {
        guard let scenario else { return }
        let elapsed = max(0, now.timeIntervalSince(startedAt))
        var snap = DemoRideSimulator.snapshot(elapsed: elapsed, topKmh: scenario.rideTopKmh, now: now)
        if let last = lastTick, let speed = snap.speedKmh {
            distanceKm += speed * max(0, now.timeIntervalSince(last)) / 3_600
        }
        lastTick = now
        snap.tripKm = (distanceKm * 100).rounded() / 100
        snap.tripMinutes = Int(elapsed / 60)
        snap.remainKm = max(0, ((24.5 - distanceKm) * 10).rounded() / 10)
        telemetry = snap
        if recorder.isRecording {
            recorder.ingest(snap, at: now)
        }
    }
}
