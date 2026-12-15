import Foundation
import CoreBluetooth
import Combine

// MARK: - BLE UUIDs

private enum NbUUID {
    /// Klassische Ninebot-UART-Service-UUID (ältere Modelle).
    static let service = CBUUID(string: "6E400001-0000-0000-006E-696E65626F74")
    static let write = CBUUID(string: "6E400002-0000-0000-006E-696E65626F74")
    /// Manche Firmwares nutzen 003, manche 004 als Notify.
    static let notify = CBUUID(string: "6E400004-0000-0000-006E-696E65626F74")
    static let notifyAlt = CBUUID(string: "6E400003-0000-0000-006E-696E65626F74")
}

/// Erkanntes BLE-Diagnose-Protokoll (Stack) am Scooter.
enum BleStack: String, Codable, CaseIterable, Sendable {
    case unknown
    case ninebotEnc2
    case xiaomiPlain
    case xiaomiEncrypted

    var label: String {
        switch self {
        case .unknown: return "Unbekannt"
        case .ninebotEnc2: return "Ninebot Enc2"
        case .xiaomiPlain: return "Xiaomi Klartext (55 AA)"
        case .xiaomiEncrypted: return "Xiaomi verschlüsselt (55 AB)"
        }
    }

    var shortLabel: String {
        switch self {
        case .unknown: return "—"
        case .ninebotEnc2: return "Enc2"
        case .xiaomiPlain: return "Xiaomi AA"
        case .xiaomiEncrypted: return "Xiaomi AB"
        }
    }

    var isReadable: Bool {
        switch self {
        case .ninebotEnc2, .xiaomiPlain: return true
        case .unknown, .xiaomiEncrypted: return false
        }
    }
}

// MARK: - Frame assembler

final class FrameAssembler {
    private var buffer = Data()

    func append(_ chunk: Data) -> [Data] {
        buffer.append(chunk)
        return extractFrames()
    }

    func reset() {
        buffer.removeAll(keepingCapacity: true)
    }

    private func extractFrames() -> [Data] {
        var frames: [Data] = []
        while true {
            guard let start = findSync(in: buffer) else {
                if let last = buffer.last, last == Nb.sync1 {
                    buffer = Data([last])
                } else {
                    buffer.removeAll(keepingCapacity: true)
                }
                break
            }

            if start > 0 {
                buffer.removeSubrange(0..<start)
            }

            guard buffer.count >= 3 else { break }

            let length = Int(buffer[2])
            let total = length + 13
            guard buffer.count >= total else { break }

            frames.append(buffer.prefix(total))
            buffer.removeSubrange(0..<total)
        }
        return frames
    }

    private func findSync(in data: Data) -> Int? {
        guard data.count >= 2 else { return nil }
        for i in 0..<(data.count - 1) {
            if data[i] == Nb.sync1 && (data[i + 1] == Nb.sync2Gen2 || data[i + 1] == Nb.sync2Gen3) {
                return i
            }
        }
        return nil
    }
}

// MARK: - Data helpers

extension Data {
    var hexString: String {
        map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}

// MARK: - Scan classification (≠ dauerhaft gespeicherter Scooter)

/// Nur Heuristik aus Advertisement — nie automatisch „bekannter Scooter“.
enum BleScanClassification: String, Sendable {
    case unknownBLE
    case possibleScooter
}

// MARK: - Scanned device

struct ScannedDevice: Identifiable, Equatable {
    let id: UUID
    /// Anzeigename (kann „Ohne Namen (…)“ / Platzhalter sein).
    let name: String
    /// Roher BLE-Advertisement-Name für Enc2-Key-Material (leer wenn unbekannt).
    let cryptoName: String
    let rssi: Int
    let peripheral: CBPeripheral
    /// Heuristik anhand BLE-Name/Services (nur Anzeige/Filter, kein Hard-Block beim Scan).
    let looksLikeScooter: Bool
    /// SHU-ähnliche Modellbezeichnung aus dem Advertisement (z. B. „Ninebot Max G3“).
    let modelLabel: String?
    /// Kurzes Badge (z. B. „Max G3“), falls erkannt.
    let modelBadge: String?
    let suggestedProfile: ScooterProfile?
    /// Zeitpunkt der letzten Advertisement-/RSSI-Aktualisierung.
    let lastSeen: Date
    /// Manufacturer Data aus dem Advertisement (Hex), falls vorhanden.
    let manufacturerDataHex: String?
    /// Service-UUIDs aus dem Advertisement.
    let serviceUUIDs: [String]
    /// TX Power Level aus dem Advertisement (dBm), falls vorhanden.
    let txPower: Int?
    /// Ob das Gerät als connectable beworben wurde.
    let isConnectable: Bool?
    /// Service Data (UUID → Hex), falls vorhanden.
    let serviceDataHexByUUID: [String: String]?

    init(
        id: UUID,
        name: String,
        cryptoName: String,
        rssi: Int,
        peripheral: CBPeripheral,
        looksLikeScooter: Bool,
        modelLabel: String?,
        modelBadge: String?,
        suggestedProfile: ScooterProfile?,
        lastSeen: Date,
        manufacturerDataHex: String? = nil,
        serviceUUIDs: [String] = [],
        txPower: Int? = nil,
        isConnectable: Bool? = nil,
        serviceDataHexByUUID: [String: String]? = nil
    ) {
        self.id = id
        self.name = name
        self.cryptoName = cryptoName
        self.rssi = rssi
        self.peripheral = peripheral
        self.looksLikeScooter = looksLikeScooter
        self.modelLabel = modelLabel
        self.modelBadge = modelBadge
        self.suggestedProfile = suggestedProfile
        self.lastSeen = lastSeen
        self.manufacturerDataHex = manufacturerDataHex
        self.serviceUUIDs = serviceUUIDs
        self.txPower = txPower
        self.isConnectable = isConnectable
        self.serviceDataHexByUUID = serviceDataHexByUUID
    }

    static func == (lhs: ScannedDevice, rhs: ScannedDevice) -> Bool {
        lhs.id == rhs.id
            && lhs.rssi == rhs.rssi
            && lhs.name == rhs.name
            && lhs.cryptoName == rhs.cryptoName
            && lhs.looksLikeScooter == rhs.looksLikeScooter
            && lhs.modelLabel == rhs.modelLabel
            && lhs.modelBadge == rhs.modelBadge
            && lhs.suggestedProfile == rhs.suggestedProfile
            && abs(lhs.lastSeen.timeIntervalSince(rhs.lastSeen)) < 0.05
            && lhs.manufacturerDataHex == rhs.manufacturerDataHex
            && lhs.serviceUUIDs == rhs.serviceUUIDs
            && lhs.txPower == rhs.txPower
            && lhs.isConnectable == rhs.isConnectable
            && lhs.serviceDataHexByUUID == rhs.serviceDataHexByUUID
    }

    /// Nur Advertisement-Heuristik — validierter Scooter nur nach erfolgreicher Auslese.
    var classification: BleScanClassification {
        looksLikeScooter ? .possibleScooter : .unknownBLE
    }

    /// Anzeigename für die Alle-BLE-Liste.
    var bleListDisplayName: String {
        let raw = cryptoName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !raw.isEmpty { return raw }
        let ui = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if ui.isEmpty || ui.hasPrefix("Ohne Namen") || ui.hasPrefix("Verbunden (") {
            return "Unbekanntes BLE-Gerät"
        }
        return ui
    }

    /// Kurz-ID (lokale Peripheral-UUID), iOS-sicher.
    var bleIdentifierShort: String {
        String(id.uuidString.prefix(8)).uppercased()
    }

    /// Gerät länger nicht gesehen → UI ausgrauen.
    var isStale: Bool {
        Date().timeIntervalSince(lastSeen) > 8
    }

    /// 0…4 Balken für die UI
    var signalBars: Int {
        switch rssi {
        case -50...0: return 4
        case -65 ..< -50: return 3
        case -80 ..< -65: return 2
        default: return 1
        }
    }

    var signalLabel: String {
        switch signalBars {
        case 4: return "Sehr nah"
        case 3: return "Nah"
        case 2: return "Mittel"
        default: return "Weit"
        }
    }

    /// Neutrale Signalstufe für die Gerätesuche.
    var finderSignalLabel: String {
        switch rssi {
        case -48...0: return "Sehr nah"
        case -58 ..< -48: return "Sehr stark"
        case -68 ..< -58: return "Stark"
        case -80 ..< -68: return "Mittel"
        default: return "Schwach"
        }
    }
}

// MARK: - BleClient

@MainActor
final class BleClient: NSObject, ObservableObject {
    enum Phase: String {
        case idle
        case scanning
        case connecting
        case detecting
        case handshake
        case waitingButton
        case dumping
        case done
        case failed
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var statusMessage = "Bereit"
    /// Echter Dump-Fortschritt (nil außerhalb von `.dumping` / unbekannt).
    @Published private(set) var dumpProgressCurrent: Int?
    @Published private(set) var dumpProgressTotal: Int?
    @Published private(set) var devices: [ScannedDevice] = []
    @Published private(set) var reading = IntegrityReading()
    /// DarknessBot-ähnliche Livedaten (Poll nach erfolgreichem Dump).
    @Published private(set) var liveTelemetry = LiveTelemetrySnapshot()
    @Published private(set) var isLiveTelemetryActive = false
    @Published private(set) var lastError: String?
    @Published private(set) var detectedStack: BleStack = .unknown
    /// Wenn true: Liste nur mit Namen, die nach Scooter aussehen. Sonst alle BLE-Geräte.
    @Published var showOnlyLikelyScooters = true
    /// Leichtgewichtiger Hintergrund-Scan nur für aktive BLE-Wächter (kein UI-Vollscan).
    @Published private(set) var watchScanOnly = false
    /// Radar hält den Scan am Leben (auch ohne Radar-Screen).
    @Published private(set) var radarScanActive = false
    /// Im Hintergrund: Service-UUID-Filter statt `nil` (ehrliche iOS-Grenze).
    @Published private(set) var radarBackgroundFiltered = false

    var centralStatePoweredOn: Bool { central?.state == .poweredOn }

    /// Bekannte Scooter-/Diagnose-Service-UUIDs für eingeschränkte Hintergrundsuche.
    static var radarBackgroundServiceUUIDs: [CBUUID] {
        [NbUUID.service, XiaomiUUID.service]
    }

    private static let maxTrackedDevices = 50
    private static let centralRestoreId = "com.scootercheck.ble.central"
    private var stalePruneTask: Task<Void, Never>?
    /// Stabile Scan-Reihenfolge (gegen RSSI-Flattern).
    private var stableScanOrderIds: [UUID] = []
    private var lastStableScanReorderAt = Date.distantPast
    /// RSSI-Fenster für Sortierung (~5 s Mittelwert); Anzeige bleibt live (`device.rssi`).
    private var rssiAverageStore = BleRssiAverageTracker.Store()

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var writeChar: CBCharacteristic?
    private var notifyChar: CBCharacteristic?

    private var ninebotWrite: CBCharacteristic?
    private var ninebotNotify: CBCharacteristic?
    private var xiaomiWrite: CBCharacteristic?
    private var xiaomiNotify: CBCharacteristic?
    private var pendingCharDiscoveries = 0
    private var hasNinebotPipe: Bool { ninebotWrite != nil && ninebotNotify != nil }
    private var hasXiaomiPipe: Bool { xiaomiWrite != nil && xiaomiNotify != nil }

    private var crypto: NbCrypto?
    /// Enc2-Session: nach Disconnect ungültig — kein Dump-Reuse ohne Handshake.
    private var enc2Lifecycle = Enc2SessionLifecycle.inactive
    private var protocolGen: ProtocolGen = .gen3
    private var authParam = Data()
    private var serialNumber = Data()
    private var sessionPassword = Data()
    private var btName = ""
    /// Name für Enc2-Key (Advertisement Local Name), nie der UI-Platzhalter.
    private var cryptoName = ""
    private var activeStack: BleStack = .unknown
    private var enc2PipeIsNordic = false
    /// Profil-Hinweis für Register-Map (z. B. Max-G3-Board-Adressen).
    private var dumpProfileHint: ScooterProfile = .maxG3D
    /// Letztes Scan-Gerät für einen Reconnect-Versuch nach Abbruch.
    private var lastConnectDevice: ScannedDevice?
    /// Öffentlich für Verlauf/Wiedererkennung (SN + BLE-UUID merken).
    var lastConnectedDevice: ScannedDevice? { lastConnectDevice }

    /// Aktiv verbunden (oder gerade im Verbindungs-/Ausleseablauf) — für UI wie „Trennen“.
    var isConnectedToScooter: Bool {
        if let peripheral, peripheral.state == .connected || peripheral.state == .connecting {
            return true
        }
        switch phase {
        case .connecting, .detecting, .handshake, .waitingButton, .dumping, .done:
            return true
        case .idle, .scanning, .failed:
            return false
        }
    }

    /// Enc2-Session steht — Auslese kann ohne erneutes Pairing folgen (nach Identifizieren).
    /// Erfordert erfolgreichen Handshake seit dem letzten Reset/Disconnect (`enc2Lifecycle.alive`).
    var isAuthenticatedForDump: Bool {
        refreshEnc2LifecycleConnection()
        return enc2Lifecycle.isAuthenticatedForDump
    }

    /// Test-/Diagnose: Session nach Handshake gültig?
    var hasValidEnc2Session: Bool {
        refreshEnc2LifecycleConnection()
        return enc2Lifecycle.alive && enc2Lifecycle.hasCrypto
    }

    private func refreshEnc2LifecycleConnection() {
        let connected = peripheral?.state == .connected
        enc2Lifecycle = Enc2SessionLifecycle(
            alive: enc2Lifecycle.alive,
            hasCrypto: crypto != nil,
            peripheralConnected: connected
        )
        // Verbindung weg → Session sofort ungültig (auch ohne didDisconnect-Pfad).
        if !connected, enc2Lifecycle.alive || enc2Lifecycle.hasCrypto {
            enc2Lifecycle = enc2Lifecycle.invalidated()
            crypto = nil
        }
    }

    private func markEnc2HandshakeSucceeded() {
        enc2Lifecycle = Enc2SessionLifecycle(
            alive: true,
            hasCrypto: crypto != nil,
            peripheralConnected: peripheral?.state == .connected
        )
    }
    private var maxG3Enc2RetryUsed = false
    /// Erwarteter Disconnect (z. B. vor „Erneut prüfen“) — kein Fehlerstatus.
    private var expectDisconnect = false
    /// Pairing-Zielboard aus PRE_COMM-Antwort (oft 0x04 oder 0x21).
    private var pairingBoard: Nb.Board = .ble
    private var discoveredServiceSummary = ""

    private let assembler = FrameAssembler()
    private let xiaomiAssembler = XiaomiFrameAssembler()
    /// VESC-Pakete (nur während der Versionsabfrage aktiv).
    private let vescAssembler = VescFrameAssembler()
    private var vescProbeActive = false
    /// VESC-typische Funkmodule aus der Gerätesuche (Schlüssel: Peripheral-UUID).
    private var foreignModuleSightings: [UUID: NearbyForeignModule] = [:]
    private var pendingContinuation: CheckedContinuation<Data, Error>?
    private var connectContinuation: CheckedContinuation<Void, Error>?
    private var notifyReadyFallback: CheckedContinuation<Void, Never>?
    private var pendingNotifyEnables = 0
    /// Monoton steigend — verhindert, dass abgelaufene Timeout-Tasks den nächsten Request killen.
    private var bleRequestSerial: UInt64 = 0
    private var activeBleRequestSerial: UInt64 = 0
    /// Frames, die ankommen während kein sendReceive wartet (z. B. Power-Taste).
    private var incomingEncryptedFrames: [Data] = []
    private var liveTelemetryTask: Task<Void, Never>?
    private var liveTelemetryLengthMode: Nb.ReadLengthMode = .u16LE

    /// Präfix der früher dauerhaft gespeicherten Enc2-Passwörter (UserDefaults). Nur noch zum Aufräumen.
    static let legacyPasswordKeyPrefix = "ninebot_password_"

    /// Enc2-Pairing-Passwörter nur für die laufende App-Sitzung (Schlüssel: Peripheral-UUID).
    /// Bewusst nicht persistiert: veraltete Passwörter (Scooter neu gekoppelt, Fehlversuch)
    /// ließen AUTH scheitern und den Scooter die Verbindung trennen.
    private static var sessionPairingPasswords: [String: Data] = [:]

    /// Non-SN-Boards (Max G3 / F3 / ZT3 / GT3), bei denen der feste App-Key in dieser Sitzung
    /// abgelehnt wurde (z. B. Scooter mit fremder App gekoppelt) → dort direkt Power-Taste-Pairing.
    private static var stableKeyRejectedDevices: Set<String> = []

    /// Fester Enc2-App-Key für Non-SN-Pairing (wie Max-G3-Flasher). Gleich bei jedem Pairing.
    static let nonSNStablePassword = Data(0..<16)

    override init() {
        super.init()
        Self.purgeLegacyStoredPairingPasswords()
        central = CBCentralManager(
            delegate: self,
            queue: nil,
            options: [CBCentralManagerOptionRestoreIdentifierKey: Self.centralRestoreId]
        )
    }

    // MARK: - Public API

    func startScan() {
        guard central.state == .poweredOn else {
            lastError = "Bluetooth ist aus"
            phase = .failed
            return
        }
        watchScanOnly = false
        // Verbundene Scooter werben oft nicht — trennen und als Seed behalten,
        // sonst bleibt „Erneut prüfen“ leer, obwohl das Handy noch verbunden ist.
        let seed = disconnectForRescan()
        devices.removeAll()
        stableScanOrderIds = []
        lastStableScanReorderAt = .distantPast
        rssiAverageStore.removeAll()
        if let seed {
            devices.append(seed)
            stableScanOrderIds = [seed.id]
            rssiAverageStore.record(id: seed.id, rssi: seed.rssi)
        }
        for peripheral in retrieveAlreadyConnectedScooters() {
            upsertScanned(fromConnected: peripheral)
        }
        phase = .scanning
        let seeded = !devices.isEmpty
        statusMessage = showOnlyLikelyScooters
            ? (seeded ? "Verbunden · suche weitere Scooter…" : "Suche vermutete Scooter…")
            : (seeded ? "Verbunden · suche weitere BLE-Geräte…" : "Suche alle BLE-Geräte in der Nähe…")
        // AllowDuplicates: RSSI live aktualisieren, um bei mehreren Geräten das nähere zu erkennen.
        // withServices: nil — wie SHU alle BLE-Advertiser erfassen (nicht nur bekannte Service-UUIDs).
        central.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
        )
        stalePruneTask?.cancel()
        stalePruneTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard let self, self.phase == .scanning else { break }
                self.pruneStaleDevices(maxAge: self.watchScanOnly ? 60 : 14)
            }
        }
    }

    /// Hält einen gemeinsamen Scan am Leben, solange BLE-Wächter aktiv sind.
    /// Kein zweiter CBCentralManager — erweitert denselben Scan.
    func ensureWatchScanRunning() {
        guard AppFeatureFlags.geraetewaechterEnabled else { return }
        guard central.state == .poweredOn else { return }
        if phase == .scanning {
            return
        }
        // Nur aus ruhigen Phasen starten — nie Diagnose/Connect unterbrechen.
        guard phase == .idle || phase == .failed || phase == .done else { return }
        watchScanOnly = true
        phase = .scanning
        statusMessage = "Geräte-Wächter aktiv"
        central.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        )
        stalePruneTask?.cancel()
        stalePruneTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard let self, self.phase == .scanning else { break }
                self.pruneStaleDevices(maxAge: 90)
            }
        }
    }

    /// Stoppt Watch-only-Scan, wenn keine Wächter mehr aktiv und kein UI-Scan nötig.
    func stopWatchScanIfIdle() {
        guard watchScanOnly, !radarScanActive, phase == .scanning else { return }
        central.stopScan()
        stalePruneTask?.cancel()
        stalePruneTask = nil
        watchScanOnly = false
        phase = .idle
        statusMessage = "Bereit"
    }

    /// Radar-Session: Scan weiterlaufen lassen. Hintergrund → bekannte Service-UUIDs.
    /// Vordergrund → uneingeschränkt (`nil`), sofern erlaubt.
    func ensureRadarScanRunning(preferBackgroundFilter: Bool) {
        guard AppFeatureFlags.scooterRadarEnabled else { return }
        guard central.state == .poweredOn else { return }
        radarScanActive = true
        let wantFilter = preferBackgroundFilter
        if phase == .scanning {
            // Filterwechsel: Scan neu starten
            if radarBackgroundFiltered != wantFilter {
                central.stopScan()
                startRadarScan(filtered: wantFilter)
            }
            return
        }
        guard phase == .idle || phase == .failed || phase == .done || watchScanOnly else { return }
        startRadarScan(filtered: wantFilter)
    }

    func stopRadarScanIfIdle() {
        radarScanActive = false
        radarBackgroundFiltered = false
        if AppFeatureFlags.geraetewaechterEnabled, BLEWatchService.shared.hasActiveWatchers {
            ensureWatchScanRunning()
            return
        }
        guard phase == .scanning else { return }
        // Nur Radar-/Watch-Scan stoppen — UI-Vollscan (startScan) nicht hier beenden.
        if watchScanOnly || statusMessage.contains("Radar") {
            central.stopScan()
            stalePruneTask?.cancel()
            stalePruneTask = nil
            watchScanOnly = false
            phase = .idle
            statusMessage = "Bereit"
        }
    }

    private func startRadarScan(filtered: Bool) {
        watchScanOnly = false
        radarBackgroundFiltered = filtered
        phase = .scanning
        if filtered {
            statusMessage = "Radar · Hintergrund (bekannte Services)"
            central.scanForPeripherals(
                withServices: Self.radarBackgroundServiceUUIDs,
                options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
            )
        } else {
            statusMessage = "Radar · Suche aktiv"
            central.scanForPeripherals(
                withServices: nil,
                options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
            )
        }
        stalePruneTask?.cancel()
        stalePruneTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: filtered ? 5_000_000_000 : 2_000_000_000)
                guard let self, self.phase == .scanning, self.radarScanActive else { break }
                self.pruneStaleDevices(maxAge: filtered ? 90 : 20)
            }
        }
    }

    /// Trennt die aktive Session, damit der Scooter wieder advertisieren kann.
    /// Gibt das zuletzt verbundene Gerät zurück, damit die UI es sofort anzeigt.
    private func disconnectForRescan() -> ScannedDevice? {
        let active = peripheral ?? lastConnectDevice?.peripheral
        guard let active else { return nil }
        let connected = active.state == .connected || active.state == .connecting
        guard connected || peripheral != nil else { return nil }

        // Nie pauschal als Scooter markieren — nur beibehalten, was zuvor heuristisch/verifiziert war.
        let verifiedSeed = lastConnectDevice.map { previous in
            previous.looksLikeScooter && (detectedStack.isReadable || previous.modelLabel != nil)
        } ?? false
        let seed = lastConnectDevice.map { previous in
            ScannedDevice(
                id: active.identifier,
                name: previous.name,
                cryptoName: previous.cryptoName.isEmpty
                    ? (cryptoName.isEmpty ? btName : cryptoName)
                    : previous.cryptoName,
                rssi: max(previous.rssi, -55),
                peripheral: active,
                looksLikeScooter: verifiedSeed || previous.looksLikeScooter,
                modelLabel: previous.modelLabel,
                modelBadge: previous.modelBadge,
                suggestedProfile: previous.suggestedProfile,
                lastSeen: Date()
            )
        } ?? {
            let raw = cryptoName.isEmpty ? (btName.isEmpty ? (active.name ?? "") : btName) : cryptoName
            let hint = BleModelHint.recognize(bleName: raw.isEmpty ? nil : raw)
            let likely = Self.isLikelyScooterName(raw.isEmpty ? nil : raw) || hint != nil
            return ScannedDevice(
                id: active.identifier,
                name: btName.isEmpty ? (active.name ?? "Verbunden") : btName,
                cryptoName: cryptoName.isEmpty ? (active.name ?? "") : cryptoName,
                rssi: -55,
                peripheral: active,
                looksLikeScooter: likely,
                modelLabel: hint?.title,
                modelBadge: hint?.shortBadge,
                suggestedProfile: hint?.profile,
                lastSeen: Date()
            )
        }()

        central.cancelPeripheralConnection(active)
        expectDisconnect = true
        resetSession()
        return seed
    }

    private func retrieveAlreadyConnectedScooters() -> [CBPeripheral] {
        central.retrieveConnectedPeripherals(withServices: [NbUUID.service, XiaomiUUID.service])
    }

    private func upsertScanned(fromConnected peripheral: CBPeripheral) {
        let rawName = (peripheral.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let shortId = String(peripheral.identifier.uuidString.prefix(8))
        let name = rawName.isEmpty ? "Verbunden (\(shortId))" : rawName
        let hint = BleModelHint.recognize(bleName: rawName.isEmpty ? nil : rawName)
        let likely = Self.isLikelyScooterName(rawName.isEmpty ? nil : rawName) || hint != nil
        let device = ScannedDevice(
            id: peripheral.identifier,
            name: name,
            cryptoName: rawName,
            rssi: -50,
            peripheral: peripheral,
            looksLikeScooter: likely,
            modelLabel: hint?.title,
            modelBadge: hint?.shortBadge,
            suggestedProfile: hint?.profile,
            lastSeen: Date()
        )
        if let index = devices.firstIndex(where: { $0.id == device.id }) {
            let existing = devices[index]
            devices[index] = ScannedDevice(
                id: device.id,
                name: existing.name.isEmpty ? device.name : existing.name,
                cryptoName: existing.cryptoName.isEmpty ? device.cryptoName : existing.cryptoName,
                rssi: existing.rssi,
                peripheral: peripheral,
                looksLikeScooter: existing.looksLikeScooter || device.looksLikeScooter,
                modelLabel: existing.modelLabel ?? device.modelLabel,
                modelBadge: existing.modelBadge ?? device.modelBadge,
                suggestedProfile: existing.suggestedProfile ?? device.suggestedProfile,
                lastSeen: Date(),
                manufacturerDataHex: existing.manufacturerDataHex,
                serviceUUIDs: existing.serviceUUIDs,
                txPower: existing.txPower,
                isConnectable: existing.isConnectable,
                serviceDataHexByUUID: existing.serviceDataHexByUUID
            )
        } else {
            devices.append(device)
        }
    }

    /// Gefilterte Ansicht für die UI (alle Geräte oder nur Scooter-Heuristik).
    var visibleDevices: [ScannedDevice] {
        if showOnlyLikelyScooters {
            return devices.filter(\.looksLikeScooter)
        }
        return devices
    }

    /// Entfernt Geräte ohne frisches Advertisement (verbundene bleiben).
    func pruneStaleDevices(maxAge: TimeInterval = 14) {
        let cutoff = Date().addingTimeInterval(-maxAge)
        devices.removeAll { device in
            guard device.lastSeen < cutoff else { return false }
            let state = device.peripheral.state
            return state != .connected && state != .connecting
        }
        rssiAverageStore.prune(keeping: Set(devices.map(\.id)))
    }

    /// Sortier-RSSI: Mittelwert der letzten ~5 s (Anzeige weiter über `device.rssi`).
    func rankingRssi(for device: ScannedDevice) -> Int {
        rssiAverageStore.average(id: device.id, fallback: device.rssi)
    }

    func stopScan() {
        central.stopScan()
        stalePruneTask?.cancel()
        stalePruneTask = nil
        watchScanOnly = false
        if phase == .scanning {
            phase = .idle
            statusMessage = "Scan beendet"
        }
        // Kein automatischer Watch-Restart hier — würde connect/dump stören.
    }

    func connect(to device: ScannedDevice) async throws {
        stopScan()
        // Vor Connect: alte Enc2-Session verwerfen — kein Reuse über Gerätewechsel.
        enc2Lifecycle = enc2Lifecycle.invalidated()
        crypto = nil
        BLECentralCoordinator.beginBleClientExclusive()
        phase = .connecting
        statusMessage = "Verbinde mit \(device.name)…"
        lastError = nil
        lastConnectDevice = device
        detectedStack = .unknown
        activeStack = .unknown
        enc2PipeIsNordic = false
        peripheral = device.peripheral
        btName = device.name
        // Enc2 leitet den Session-Key aus dem echten BLE-Namen ab.
        cryptoName = device.cryptoName.isEmpty ? device.name : device.cryptoName
        if cryptoName.hasPrefix("Ohne Namen") {
            // Fallback: Peripheral-Name aus CoreBluetooth, sonst leerer Key (wird scheitern).
            cryptoName = device.peripheral.name ?? ""
        }
        peripheral?.delegate = self
        assembler.reset()
        xiaomiAssembler.reset()
        ninebotWrite = nil
        ninebotNotify = nil
        xiaomiWrite = nil
        xiaomiNotify = nil
        writeChar = nil
        notifyChar = nil
        pendingCharDiscoveries = 0

        do {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                connectContinuation = continuation
                central.connect(device.peripheral, options: nil)
            }
        } catch {
            BLECentralCoordinator.endBleClientExclusive()
            throw error
        }

        // iOS: CCCD/Notify neu setzen, sonst bleiben Antworten oft aus.
        await prepareNotifyChannel()
    }

    private func prepareNotifyChannel() async {
        guard let peripheral else { return }
        let notifies = [ninebotNotify, xiaomiNotify].compactMap { $0 }
        guard !notifies.isEmpty else { return }

        // Kein Disable/Enable-Tanz wenn Notify schon aktiv — das frisst Pairing-Frames.
        let needEnable = notifies.filter { !$0.isNotifying }
        if needEnable.isEmpty {
            try? await Task.sleep(nanoseconds: 150_000_000)
            assembler.reset()
            xiaomiAssembler.reset()
            incomingEncryptedFrames.removeAll(keepingCapacity: false)
            return
        }

        pendingNotifyEnables = needEnable.count
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            self.notifyReadyFallback = continuation
            for char in needEnable {
                peripheral.setNotifyValue(true, for: char)
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                self.finishNotifyReady()
            }
        }

        try? await Task.sleep(nanoseconds: 150_000_000)
        assembler.reset()
        xiaomiAssembler.reset()
        if let pending = pendingContinuation {
            pendingContinuation = nil
            activeBleRequestSerial = 0
            pending.resume(throwing: BleError.timeout)
        }
        incomingEncryptedFrames.removeAll(keepingCapacity: false)
    }

    private func finishNotifyReady() {
        guard let cont = notifyReadyFallback else { return }
        notifyReadyFallback = nil
        pendingNotifyEnables = 0
        cont.resume()
    }

    private func noteNotifyStateUpdated(enabled: Bool) {
        guard enabled, pendingNotifyEnables > 0 else { return }
        pendingNotifyEnables -= 1
        if pendingNotifyEnables <= 0 {
            finishNotifyReady()
        }
    }

    /// Kurze Verbindung: Enc2-Handshake + Find/Piep, Session bleibt für anschließendes Auslesen.
    func connectAndIdentify(to device: ScannedDevice, profile: ScooterProfile) async {
        do {
            if lastConnectedDevice?.id == device.id, isAuthenticatedForDump {
                dumpProfileHint = profile
                await sendIdentifySignals()
                return
            }
            try await connect(to: device)
            await handshakeThen(profile: profile, afterAuth: .identify)
        } catch {
            if phase != .failed {
                fail(error.localizedDescription)
            }
        }
    }

    /// Erkennt den BLE-Stack automatisch und startet die passende Read-only-Auslese.
    /// `profile` steuert nur die Reihenfolge der Versuche (Hint), nicht das Ergebnis.
    /// Nach erfolgreichem Identifizieren kann die bestehende Enc2-Session wiederverwendet werden.
    func handshakeAndDump(profile: ScooterProfile) async {
        guard peripheral != nil else {
            fail("Kein Gerät verbunden")
            return
        }

        dumpProfileHint = profile
        if isAuthenticatedForDump, detectedStack == .ninebotEnc2 || crypto != nil {
            await dump()
            return
        }
        if detectedStack == .xiaomiPlain, peripheral?.state == .connected {
            await dumpXiaomi()
            return
        }

        await handshakeThen(profile: profile, afterAuth: .dump)
    }

    private enum AfterAuth {
        case dump
        case identify
    }

    private func handshakeThen(profile: ScooterProfile, afterAuth: AfterAuth) async {
        guard peripheral != nil else {
            fail("Kein Gerät verbunden")
            return
        }

        phase = .detecting
        statusMessage = afterAuth == .identify
            ? "Identifizieren: Protokoll erkennen…"
            : "Erkenne BLE-Protokoll…"
        detectedStack = .unknown
        dumpProfileHint = profile

        let name = cryptoName.isEmpty ? btName : cryptoName
        let nameUpper = name.uppercased()

        // VESC-typischer Name: zuerst die (nur lesende) VESC-Versionsabfrage.
        if VescModuleHint.recognize(name) != nil, hasXiaomiPipe {
            if await runVescProbe(afterAuth: afterAuth) { return }
            if phase == .failed { return }
        }

        // Max G3 / F3 / ZT3 / GT3: Nordic-UART + Enc2 Gen2. Gen3-Nullkey trennt oft die BLE-Verbindung;
        // Ninebot-Custom-UART timed out und verdeckte den eigentlichen Nordic-Fehler.
        let usesNordicEnc2Gen2 = profile.prefersNordicEnc2Gen2
            || nameUpper.hasPrefix("1C")
            || nameUpper.hasPrefix("1EF")
            || nameUpper.contains("ZT3")
            || nameUpper.hasPrefix("N2DT")
            || nameUpper.hasPrefix("N2ET")
            || nameUpper.contains("MAXG2")
            || nameUpper.hasPrefix("N4GS")

        if usesNordicEnc2Gen2 {
            guard hasXiaomiPipe else {
                fail(
                    "Nordic-UART fehlt"
                        + (discoveredServiceSummary.isEmpty ? "" : " (gefunden: \(discoveredServiceSummary))")
                        + ". Scooter neu starten und erneut scannen."
                )
                return
            }

            maxG3Enc2RetryUsed = false
            await runMaxG3Enc2WithRetry(afterAuth: afterAuth)
            return
        }

        // Proto2-Familien (G30/F/E): zuerst Klartext, Enc2 als Fallback.
        if profile.prefersProto2Plain, afterAuth == .dump || afterAuth == .identify {
            if hasXiaomiPipe || hasNinebotPipe {
                phase = .detecting
                statusMessage = "Prüfe Ninebot Proto2 (Klartext)…"
                if await dumpProto2(profile: profile, afterAuth: afterAuth) {
                    return
                }
            }
        }

        let order = detectionOrder(profileHint: profile, name: name)
        var sawEncryptedXiaomi = false
        var lastFailure: String?

        for candidate in order {
            switch candidate {
            case .xiaomiPlain:
                guard hasXiaomiPipe else { continue }
                phase = .detecting
                statusMessage = "Prüfe Xiaomi-Protokoll (55 AA)…"
                activate(.xiaomiPlain)
                xiaomiAssembler.reset()
                if await probeXiaomiPlain() {
                    detectedStack = .xiaomiPlain
                    statusMessage = "Stack: \(BleStack.xiaomiPlain.label)"
                    switch afterAuth {
                    case .dump:
                        await dumpXiaomi()
                    case .identify:
                        // Xiaomi Klartext: kein dokumentierter Find-Befehl in dieser App —
                        // Verbindung allein hilft oft schon; Nutzer sieht Status am Display.
                        phase = .done
                        statusMessage = "Verbunden (Xiaomi) — Piepton nicht verfügbar; Display prüfen und Auslesen starten."
                    }
                    return
                }
                if xiaomiAssembler.sawEncryptedHint {
                    sawEncryptedXiaomi = true
                    detectedStack = .xiaomiEncrypted
                }

            case .ninebotEnc2:
                // SHU-Parität: Nordic-UART (NRF) zuerst, Ninebot-Custom danach.
                let pipes: [(String, Bool)] = [
                    hasXiaomiPipe ? ("Nordic-UART/Enc2", true) : nil,
                    hasNinebotPipe ? ("Ninebot-UART", false) : nil
                ].compactMap { $0 }

                for (label, useNordic) in pipes {
                    guard peripheral != nil else {
                        fail("Scooter hat die Verbindung getrennt. Erneut verbinden.")
                        return
                    }
                    phase = .detecting
                    statusMessage = "Prüfe Ninebot Enc2 (\(label))…"
                    activateEnc2(useNordicUART: useNordic)
                    assembler.reset()
                    do {
                        // Bei Nordic-Pipe Gen2 zuerst (weniger Disconnects auf neueren Boards).
                        try await runNinebotHandshake(preferGen2: useNordic)
                        try await finishAfterAuth(afterAuth)
                        return
                    } catch {
                        // Fehlgeschlagener Handshake: Sitzungs-Passwort verwerfen, damit der nächste
                        // Versuch sauber neu paart (Power-Taste) statt erneut am alten Key zu scheitern.
                        clearPassword()
                        // Disconnect während Enc2: didDisconnect hat fail() gesetzt — nicht überschreiben.
                        if phase == .failed { return }
                        lastFailure = "\(label): \(error.localizedDescription)"
                        crypto = nil
                        if case BleError.notConnected = error {
                            fail(
                                "Verbindung zum Scooter während Enc2 verloren. Scooter an lassen, nah bleiben; "
                                    + "bei Pairing Power-Taste drücken und erneut verbinden."
                            )
                            return
                        }
                        continue
                    }
                }

            case .xiaomiEncrypted, .unknown:
                continue
            }
        }

        if phase == .failed { return }

        // Enc2 fehlgeschlagen → Proto2 nachholen (falls Familie das unterstützt und noch nicht versucht).
        if profile.prefersProto2Plain, afterAuth == .dump || afterAuth == .identify {
            if await dumpProto2(profile: profile, afterAuth: afterAuth) {
                return
            }
        }

        // Weder Ninebot noch Xiaomi: antwortet ein VESC (gleicher Nordic-UART-Dienst)?
        if !sawEncryptedXiaomi, peripheral != nil, hasXiaomiPipe, VescModuleHint.recognize(name) == nil {
            if await runVescProbe(afterAuth: afterAuth) { return }
            if phase == .failed { return }
        }

        if sawEncryptedXiaomi {
            fail("Stack erkannt: \(BleStack.xiaomiEncrypted.label) — Klartext-Auslese nicht möglich")
            return
        }

        // Nach Disconnect leert resetSession() Pipes/Namen — nicht als „kein UART / ohne Namen“ maskieren.
        if peripheral == nil || (!hasNinebotPipe && !hasXiaomiPipe) {
            fail(
                "Verbindung zum Scooter während der Protokoll-Erkennung verloren"
                    + (lastFailure.map { " (\($0))" } ?? "")
                    + ". Scooter an lassen, erneut verbinden; bei Pairing Power-Taste drücken."
            )
            return
        }

        let pipes: [String] = [
            hasNinebotPipe ? "Ninebot-UART" : nil,
            hasXiaomiPipe ? "Xiaomi/Nordic-NUS" : nil
        ].compactMap { $0 }
        let pipeInfo = pipes.isEmpty ? "kein UART-Service" : pipes.joined(separator: " + ")
        let nameHint = cryptoName.isEmpty ? "ohne BLE-Namen" : "BLE-Name „\(cryptoName)“"
        fail(
            "Dieses BLE-Gerät konnte nicht als unterstützter Scooter bestätigt werden."
                + " (\(pipeInfo), \(nameHint))"
                + (lastFailure.map { " — \($0)" } ?? "")
                + "."
        )
    }

    private func finishAfterAuth(_ afterAuth: AfterAuth) async throws {
        switch afterAuth {
        case .dump:
            await dump()
            if phase == .failed {
                throw BleError.handshakeFailed(statusMessage)
            }
        case .identify:
            await sendIdentifySignals()
        }
    }

    /// Backwards-compatible entry for Ninebot Enc2 callers.
    func handshakeAndDump() async {
        await handshakeAndDump(profile: .zt3ProD)
    }

    // MARK: - Stack detection helpers

    private func detectionOrder(profileHint: ScooterProfile, name: String) -> [BleStack] {
        let nameSuggestsXiaomi = Self.nameSuggestsXiaomi(name)
        let preferXiaomi = !profileHint.usesNinebotEnc2 || nameSuggestsXiaomi

        var order: [BleStack] = []
        if preferXiaomi {
            if hasXiaomiPipe { order.append(.xiaomiPlain) }
            if hasNinebotPipe { order.append(.ninebotEnc2) }
        } else {
            if hasNinebotPipe { order.append(.ninebotEnc2) }
            if hasXiaomiPipe { order.append(.xiaomiPlain) }
        }
        // Falls Hint und verfügbare Pipes nicht zusammenpassen: alles Verfügbare versuchen.
        if order.isEmpty {
            if hasNinebotPipe { order.append(.ninebotEnc2) }
            if hasXiaomiPipe { order.append(.xiaomiPlain) }
        }
        return order
    }

    private func activate(_ stack: BleStack) {
        activeStack = stack
        enc2PipeIsNordic = false
        switch stack {
        case .xiaomiPlain, .xiaomiEncrypted:
            writeChar = xiaomiWrite
            notifyChar = xiaomiNotify
        case .ninebotEnc2:
            writeChar = ninebotWrite
            notifyChar = ninebotNotify
        case .unknown:
            writeChar = nil
            notifyChar = nil
        }
    }

    /// Enc2 kann auf Ninebot-Custom-UART oder Nordic-UART (Kompatibilität) laufen.
    private func activateEnc2(useNordicUART: Bool) {
        activeStack = .ninebotEnc2
        enc2PipeIsNordic = useNordicUART
        if useNordicUART {
            writeChar = xiaomiWrite
            notifyChar = xiaomiNotify
        } else {
            writeChar = ninebotWrite
            notifyChar = ninebotNotify
        }
    }

    // MARK: - Fremd-Controller (VESC), nur lesend

    /// Fragt per VESC-Versionsabfrage (COMM_FW_VERSION) an. Antwortet ein VESC, wird die Auslese
    /// mit „Fremd-Controller erkannt“ abgeschlossen. Sonst `false`, der normale Ablauf geht weiter.
    private func runVescProbe(afterAuth: AfterAuth) async -> Bool {
        phase = .detecting
        statusMessage = "Prüfe Fremd-Controller (VESC, nur lesen)…"
        guard let info = await probeVescFirmware() else { return false }
        finishVescReadout(info, afterAuth: afterAuth)
        return true
    }

    private func probeVescFirmware() async -> VescFirmwareInfo? {
        guard hasXiaomiPipe else { return nil }
        // VESC nutzt den Nordic-UART-Dienst (gleiche UUID wie Xiaomi), Pakete 0x02 … 0x03.
        activeStack = .unknown
        enc2PipeIsNordic = false
        writeChar = xiaomiWrite
        notifyChar = xiaomiNotify
        vescAssembler.reset()
        vescProbeActive = true
        defer {
            vescProbeActive = false
            vescAssembler.reset()
        }
        let request = VescProtocol.firmwareVersionRequest()
        for _ in 0..<2 {
            guard peripheral != nil else { return nil }
            do {
                let frame = try await requestResponse(request, timeout: 1.5)
                if let payload = VescProtocol.payload(ofFrame: frame),
                   let info = VescProtocol.parseFirmwareVersion(payload) {
                    return info
                }
            } catch {
                continue
            }
        }
        return nil
    }

    private func finishVescReadout(_ info: VescFirmwareInfo, afterAuth: AfterAuth) {
        let label = "Fremd-Controller erkannt: VESC \(info.versionLabel) („\(info.hardwareName)“)"
        guard afterAuth == .dump else {
            phase = .done
            statusMessage = "\(label) — Piepton nicht verfügbar; Auslesen starten."
            return
        }
        reading = IntegrityReading()
        reading.bleStack = VescProtocol.bleStackId
        reading.foreignController = ForeignControllerSnapshot(vescFirmware: info)
        reading.evidenceSha256 = NbCrypto.sha256(Data(info.rawHex.utf8)).map { String(format: "%02x", $0) }.joined()
        attachNearbyForeignModules()
        phase = .done
        statusMessage = "\(label) — keine Ninebot-/Xiaomi-Auslese möglich"
    }

    private func recordForeignModuleSighting(_ id: UUID, name: String, rssi: Int, match: VescModuleHint.Match, at date: Date) {
        let short = String(id.uuidString.prefix(8)).uppercased()
        let best = max(rssi, foreignModuleSightings[id]?.bestRssi ?? Int.min)
        foreignModuleSightings[id] = NearbyForeignModule(name: name, idShort: short, bestRssi: best, lastSeen: date, match: match)
        // Alte Sichtungen verwerfen (Speicher klein halten).
        let cutoff = date.addingTimeInterval(-600)
        foreignModuleSightings = foreignModuleSightings.filter { $0.value.lastSeen >= cutoff }
    }

    /// Hängt VESC-typische Funkmodule, die kurz vorher nah beim Roller gesehen wurden, an die Auslese.
    private func attachNearbyForeignModules() {
        let connectedShort = (peripheral ?? lastConnectDevice?.peripheral).map {
            String($0.identifier.uuidString.prefix(8)).uppercased()
        }
        let nearby = ForeignModuleAssociation.nearbyModules(
            from: Array(foreignModuleSightings.values),
            excludingIdShort: connectedShort
        )
        guard !nearby.isEmpty else { return }
        var snap = reading.foreignController ?? ForeignControllerSnapshot()
        snap.nearbyModules = nearby
        reading.foreignController = snap
    }

    private func probeXiaomiPlain() async -> Bool {
        let probe = Xiaomi.read(board: .esc, register: Xiaomi.Register.error, length: 2)
        do {
            let resp = try await sendReceiveXiaomi(probe, timeout: 2.5)
            if let parsed = Xiaomi.parse(resp), parsed.cmd == Xiaomi.Cmd.readResp.rawValue {
                return true
            }
        } catch {
            // Timeout / no frame — may still have seen 55 AB in assembler
        }
        // Zweiter Versuch über BLE-Board
        let probeBle = Xiaomi.read(board: .ble, register: Xiaomi.Register.serialNumber, length: 14)
        do {
            let resp = try await sendReceiveXiaomi(probeBle, timeout: 2)
            if let parsed = Xiaomi.parse(resp), parsed.cmd == Xiaomi.Cmd.readResp.rawValue {
                return true
            }
        } catch {
            return false
        }
        return false
    }

    private func runNinebotHandshake(preferGen2: Bool = false) async throws {
        phase = .handshake
        statusMessage = "Ninebot Enc2: Handshake…"

        var succeeded = false
        var lastError: Error?
        // Max G3: nur Gen2. Gen3-Nullkey scheitert und trennt oft die BLE-Verbindung.
        let gens: [ProtocolGen] = preferGen2 ? [.gen2] : [.gen3, .gen2]
        for gen in gens {
            guard peripheral != nil else {
                throw BleError.notConnected
            }
            do {
                // Max G3 / Flasher: Pairing komplett Non-SN (kein startSN nach PRE_COMM).
                try await runHandshake(gen: gen, nonSNPairing: preferGen2)
                protocolGen = gen
                detectedStack = .ninebotEnc2
                activeStack = .ninebotEnc2
                markEnc2HandshakeSucceeded()
                succeeded = true
                break
            } catch {
                lastError = error
                crypto = nil
                enc2Lifecycle = enc2Lifecycle.invalidated()
                if case BleError.notConnected = error { throw error }
                if gen == gens.last { break }
                statusMessage = "\(gen.rawValue) fehlgeschlagen, versuche Alternative…"
                phase = .handshake
            }
        }

        guard succeeded else {
            throw lastError ?? BleError.handshakeFailed("Enc2 nicht erkannt")
        }
    }

    /// Moderne Enc2-Boards (Max G3 / F3 / ZT3 / GT3): Gen2/Non-SN über Nordic-UART;
    /// bei Abbruch einmal Passwort löschen + reconnect (Power-Taste).
    private func runMaxG3Enc2WithRetry(afterAuth: AfterAuth) async {
        phase = .detecting
        statusMessage = afterAuth == .identify
            ? "Identifizieren: Enc2…"
            : "Enc2 über Nordic-UART (Gen2)…"
        activateEnc2(useNordicUART: true)
        assembler.reset()

        do {
            try await runNinebotHandshake(preferGen2: true)
            try await finishAfterAuth(afterAuth)
            return
        } catch {
            // AUTH mit stale Passwort trennt oft die CB-Verbindung; didDisconnect setzt
            // phase=.failed bevor der Catch hier landet. Genau dann muss der One-Shot-
            // Retry (Passwort löschen + Power-Taste) trotzdem laufen — sonst bleibt der
            // ZT3/F3/Max-G3-Pfad in der Fehlerkarte ohne Recovery hängen.
            let alreadyFailed = (phase == .failed)
            let canRetry = !maxG3Enc2RetryUsed && lastConnectDevice != nil
            if canRetry {
                maxG3Enc2RetryUsed = true
                clearPassword()
                lastError = nil
                phase = .detecting
                statusMessage = alreadyFailed
                    ? "Verbindung getrennt — Pairing neu (Power-Taste)…"
                    : "Verbindung abgebrochen — baue neu auf…"
                try? await Task.sleep(nanoseconds: 900_000_000)
                guard let device = lastConnectDevice else {
                    if alreadyFailed { return }
                    fail(Self.maxG3Enc2FailMessage(error))
                    return
                }
                do {
                    try await connect(to: device)
                    phase = .detecting
                    statusMessage = "Enc2 erneut (Power-Taste bereithalten)…"
                    activateEnc2(useNordicUART: true)
                    assembler.reset()
                    try await runNinebotHandshake(preferGen2: true)
                    try await finishAfterAuth(afterAuth)
                    return
                } catch {
                    // Zweiter Disconnect: permanente Fehlerkarte von didDisconnect belassen.
                    if phase == .failed { return }
                    fail(Self.maxG3Enc2FailMessage(error))
                    return
                }
            }

            if alreadyFailed { return }
            fail(Self.maxG3Enc2FailMessage(error))
        }
    }

    /// Find/Piep — nur Identifikation, keine Limit-/Unlock-Änderung.
    private func sendIdentifySignals() async {
        guard BleWriteGate.authorize(.identifyFind) else {
            fail("Identifizieren: BLE-Schreibzugriff für Find/Identify ist deaktiviert")
            return
        }
        guard let crypto else {
            fail("Identifizieren: nicht authentifiziert")
            return
        }
        phase = .dumping
        statusMessage = "Sende Identifikationssignal…"

        let gen = protocolGen
        // Mehrere Kandidaten: G3 playSound + klassisches „Looking for scooter“.
        let shots: [(Nb.Board, UInt8, Data)] = [
            (.vcuG3, Nb.Identify.playSound, Data([0x01, 0x00])),
            (.vcuG3, Nb.Identify.playSound, Data([0x01])),
            (.mcuG3, Nb.Identify.lookingForScooter, Data([0x01, 0x00])),
            (.mcu, Nb.Identify.lookingForScooter, Data([0x01, 0x00])),
            (.dis, Nb.Identify.lookingForScooter, Data([0x01, 0x00])),
            (.vcu, Nb.Identify.lookingForScooter, Data([0x01, 0x00]))
        ]

        for (board, register, payload) in shots {
            guard peripheral?.state == .connected else { break }
            let plain = Nb.writeBytes(board: board, register: register, data: payload, noResponse: true, gen: gen)
            do {
                try await sendFireAndForget(plain: plain, crypto: crypto)
            } catch {
                // Nächsten Kandidaten versuchen
            }
            try? await Task.sleep(nanoseconds: 180_000_000)
        }

        phase = .done
        statusMessage = "Identifiziert — auf Piepton oder Blinken achten. Danach „Auslesen starten“."
    }

    private func sendFireAndForget(plain: Data, crypto: NbCrypto) async throws {
        let encrypted = try crypto.encrypt(plain)
        try await write(encrypted)
    }

    private static func maxG3Enc2FailMessage(_ error: Error) -> String {
        if case BleError.notConnected = error {
            return "Verbindung zum Scooter verloren. Scooter an lassen, nah bleiben und erneut verbinden; bei Pairing Power-Taste drücken."
        }
        let detail = error.localizedDescription
        if detail.localizedCaseInsensitiveContains("handshake failed:") {
            let trimmed = detail.replacingOccurrences(
                of: "Handshake failed: ",
                with: "",
                options: .caseInsensitive
            )
            return "Enc2: \(trimmed). Scooter an lassen; bei Pairing Power-Taste drücken."
        }
        return "Enc2 fehlgeschlagen — \(detail). Scooter an lassen; bei Pairing Power-Taste drücken."
    }

    nonisolated private static func nameSuggestsXiaomi(_ name: String) -> Bool {
        let upper = name.uppercased()
        let tokens = [
            "XIAOMI", "XIAOMI.SCOOTER", "M365", "MI ELECTRIC", "MI SCOOTER", "MISCOOTER",
            "SCOOTER 3", "SCOOTER 4", "SCOOTER 5", "SCOOTER 6", "PRO 2", "PRO2"
        ]
        if tokens.contains(where: { upper.contains($0) }) { return true }
        if upper.hasPrefix("MI") && !upper.contains("NINEBOT") { return true }
        return false
    }

    func disconnect() {
        if let peripheral {
            expectDisconnect = true
            central.cancelPeripheralConnection(peripheral)
        }
        resetSession()
        phase = .idle
        dumpProgressCurrent = nil
        dumpProgressTotal = nil
        statusMessage = "Getrennt"
    }

    // MARK: - Handshake

    private func runHandshake(gen: ProtocolGen, nonSNPairing: Bool = false) async throws {
        guard BleWriteGate.authorize(.enc2Auth) else {
            throw BleError.handshakeFailed("Schreibschutz: Enc2-Auth nicht erlaubt")
        }
        crypto = NbCrypto(gen: gen)
        guard let crypto else { throw BleError.encryptionFailed }

        // Phase 1: PRE_COMM — Gen2: key2/ECB = fw_data (SHU/NinebotCrypto); Gen3: Nullen.
        // Ziel 0x04 und Fallback 0x21 (BLE-Legacy), danach Pairing an Antwort-Board.
        let nameKey = Data((cryptoName.isEmpty ? btName : cryptoName).utf8)

        var preResp: Data?
        var lastPreError: Error?
        var usedTarget: Nb.Board = .ble
        let preAttempts = preferGen2StyleRetries(for: gen)

        targetLoop: for target in [Nb.Board.ble, .bleLegacy] {
            for attempt in 1...preAttempts {
                guard peripheral != nil else { throw BleError.notConnected }
                crypto.resetSN()
                crypto.setKey(nameKey, nil)
                assembler.reset()
                // Verspätete Antwort vom vorherigen Versuch?
                if let early = takeQueuedPlain(crypto: crypto, expectedCmd: Nb.Cmd.preComm.rawValue) {
                    preResp = early
                    usedTarget = target
                    break targetLoop
                }
                statusMessage = "Enc2 PRE_COMM (\(gen.rawValue), Board 0x\(String(format: "%02X", target.rawValue)), \(attempt)/\(preAttempts))…"
                let prePlain = Nb.preComm(target: target, gen: gen)
                do {
                    let resp = try await sendReceive(
                        plain: prePlain,
                        crypto: crypto,
                        timeout: nonSNPairing ? 3.0 : 2.0,
                        expectedCmd: Nb.Cmd.preComm.rawValue
                    )
                    if resp == prePlain {
                        throw BleError.handshakeFailed("Gerät hat PRE_COMM zurückgespiegelt (iOS-BLE-Echo)")
                    }
                    preResp = resp
                    usedTarget = target
                    break targetLoop
                } catch {
                    lastPreError = error
                    if case BleError.notConnected = error { throw error }
                    try? await Task.sleep(nanoseconds: 250_000_000)
                }
            }
        }

        guard let preResp else {
            throw lastPreError ?? BleError.timeout
        }

        guard let parsed = Nb.parse(preResp), parsed.cmd == Nb.Cmd.preComm.rawValue else {
            throw BleError.handshakeFailed("Ungültige PRE_COMM-Antwort")
        }
        guard parsed.data.count >= 30 else {
            throw BleError.handshakeFailed("PRE_COMM-Daten zu kurz")
        }

        authParam = parsed.data.prefix(16)
        serialNumber = parsed.data.subdata(in: 16..<30)
        let hasStoredPwd = parsed.index != 0

        if let peer = Nb.Board(rawValue: parsed.boardId) {
            pairingBoard = peer
        } else {
            pairingBoard = usedTarget
        }

        crypto.setAuthParam(authParam)
        // Max G3 (offizieller App-/Flasher-Pfad): nach PRE_COMM im Non-SN bleiben.
        // Klassisches NinebotCrypto/SHU: SN-Modus für SET_PWD/AUTH.
        if nonSNPairing {
            crypto.resetSN()
        } else {
            crypto.startSN()
        }

        // Phase 2: SET_PWD (if needed)
        var password = loadPassword()

        // Lokales Passwort, Scooter ohne Bond (index==0) → AUTH scheitert und trennt oft.
        if password != nil && !hasStoredPwd {
            clearPassword()
            password = nil
            statusMessage = "Kein Scooter-Bond — neues Pairing (Power-Taste)…"
        }

        // Non-SN: Die App paart immer mit demselben festen Key. Hat der Scooter schon einen Bond,
        // ist es sehr wahrscheinlich unserer → erst ohne Power-Taste anmelden. Scheitert das,
        // merkt sich die Sitzung das Gerät und der nächste Versuch paart neu (Power-Taste).
        var usingAssumedStableKey = false
        if password == nil && hasStoredPwd && nonSNPairing
            && !Self.stableKeyRejectedDevices.contains(passwordSessionKey) {
            password = Self.nonSNStablePassword
            usingAssumedStableKey = true
            // Vorab markieren: bricht die Verbindung während AUTH ab, paart der Retry neu.
            Self.stableKeyRejectedDevices.insert(passwordSessionKey)
            statusMessage = "Bekannter Scooter — Anmeldung ohne Power-Taste…"
        }

        if password == nil && hasStoredPwd {
            statusMessage = "Neues Pairing — gleich Power-Taste am Scooter drücken"
        }

        if password == nil {
            crypto.setKey(nameKey, authParam)
            // Stabiles App-Key-Material wie Max-G3-Flasher (0x00…0x0F), nicht jedes Mal neu random.
            if nonSNPairing {
                password = Self.nonSNStablePassword
            } else {
                password = generatePassword(auth: authParam)
            }

            phase = .waitingButton
            statusMessage = "Bitte jetzt die Power-Taste am Scooter drücken…"

            // Non-SN (Max G3): sofort pollen + RX-Queue — kein sendReceive-Fenster,
            // das den Tasten-ACK zwischen Timeouts verwerfen würde.
            // SN-Modus: erstes SET_PWD klassisch, dann pollend warten.
            var setAccepted = false
            if !nonSNPairing {
                // Enc2 handshake SET_PWD — BleWritePurpose.enc2Auth (allowlisted).
                guard BleWriteGate.authorize(.enc2Auth) else {
                    throw BleError.handshakeFailed("BLE-Schreibzugriff für Enc2-Auth ist deaktiviert")
                }
                let setPlain = Nb.setPwd(password!, target: pairingBoard, gen: gen)
                do {
                    let setResp = try await sendReceive(
                        plain: setPlain,
                        crypto: crypto,
                        timeout: 3,
                        expectedCmd: Nb.Cmd.setPwd.rawValue
                    )
                    if let setParsed = Nb.parse(setResp), setParsed.cmd == Nb.Cmd.setPwd.rawValue {
                        if setParsed.index == 1 {
                            setAccepted = true
                        } else if setParsed.index != 0 {
                            throw BleError.handshakeFailed("SET_PWD abgelehnt")
                        }
                    }
                } catch {
                    if case BleError.notConnected = error { throw error }
                }
            }

            if !setAccepted {
                let retryResp = try await waitForButtonPress(
                    crypto: crypto,
                    gen: gen,
                    password: password!,
                    timeout: 60,
                    preferPairingBoardOnly: nonSNPairing
                )
                guard let retryParsed = Nb.parse(retryResp),
                      retryParsed.cmd == Nb.Cmd.setPwd.rawValue,
                      retryParsed.index == 1 else {
                    throw BleError.handshakeFailed("SET_PWD abgelehnt (Taste nicht gedrückt?)")
                }
            }
        }

        sessionPassword = password!

        // Phase 3: AUTH — SET_PWD-Reste aus der Queue entfernen, sonst landet ACK im AUTH-Waiter.
        // Passwort erst nach AUTH OK speichern: sonst bleibt ein fehlgeschlagenes AUTH
        // als stale Key und trennt den nächsten Versuch wieder in Versuch 1/6.
        crypto.setKey(sessionPassword, authParam)
        if nonSNPairing {
            crypto.resetSN()
        }
        flushQueuedCommands(crypto: crypto, cmds: [Nb.Cmd.setPwd.rawValue])
        let authPlain = Nb.auth(serialNumber: serialNumber, target: pairingBoard, gen: gen)
        var authParsed: Nb.ParsedFrame?
        // Mit angenommenem Key nicht 6× 4 s warten: lieber schnell zum Power-Taste-Pairing.
        let authAttempts = usingAssumedStableKey ? 2 : 6
        for attempt in 1...authAttempts {
            guard peripheral != nil else { throw BleError.notConnected }
            statusMessage = "Enc2 AUTH (Versuch \(attempt)/\(authAttempts))…"
            if nonSNPairing {
                crypto.resetSN()
            }
            flushQueuedCommands(crypto: crypto, cmds: [Nb.Cmd.setPwd.rawValue])
            do {
                let authResp = try await sendReceive(
                    plain: authPlain,
                    crypto: crypto,
                    timeout: 4,
                    expectedCmd: Nb.Cmd.auth.rawValue
                )
                if let parsed = Nb.parse(authResp), parsed.cmd == Nb.Cmd.auth.rawValue {
                    authParsed = parsed
                    break
                }
            } catch {
                if case BleError.notConnected = error { throw error }
                try? await Task.sleep(nanoseconds: 400_000_000)
            }
        }

        guard let authParsed else {
            throw BleError.handshakeFailed("Ungültige AUTH-Antwort")
        }

        if authParsed.index != 1 {
            clearPassword()
            throw BleError.handshakeFailed("AUTH abgelehnt — Passwort gelöscht")
        }

        savePassword(sessionPassword)
        Self.stableKeyRejectedDevices.remove(passwordSessionKey)

        // Nach erfolgreichem Pairing: Max G3 oft weiter Non-SN; sonst SN für Register.
        if nonSNPairing {
            crypto.resetSN()
        } else {
            crypto.startSN()
        }

        statusMessage = "Authentifiziert (\(gen.rawValue), Board 0x\(String(format: "%02X", pairingBoard.rawValue)))"
    }

    private func preferGen2StyleRetries(for gen: ProtocolGen) -> Int {
        gen == .gen2 ? 4 : 2
    }

    private func waitForButtonPress(
        crypto: NbCrypto,
        gen: ProtocolGen,
        password: Data,
        timeout: TimeInterval,
        preferPairingBoardOnly: Bool = false
    ) async throws -> Data {
        let deadline = Date().addingTimeInterval(timeout)
        var lastSend = Date.distantPast
        // Max G3: nur Pairing-Board — weniger TX-Flood / Disconnects.
        // Sonst Pairing + Legacy rotieren.
        let targets: [Nb.Board] = {
            if preferPairingBoardOnly { return [pairingBoard] }
            var list = [pairingBoard]
            for board in [Nb.Board.ble, .bleLegacy] where !list.contains(board) {
                list.append(board)
            }
            return list
        }()
        var targetIndex = 0
        var sendInterval: TimeInterval = preferPairingBoardOnly ? 0.9 : 0.45
        var sendCount = 0

        statusMessage = "Bitte jetzt die Power-Taste am Scooter drücken…"
        // Queue nicht leeren: ACK kann schon zwischen erstem SET_PWD und hier angekommen sein.

        while Date() < deadline {
            guard peripheral != nil else { throw BleError.notConnected }

            // Gepufferte Frames zuerst (Antwort nach Tastendruck kann asynchron kommen).
            if let accepted = try drainSetPwdAccepted(crypto: crypto) {
                return accepted
            }

            if Date().timeIntervalSince(lastSend) >= sendInterval {
                lastSend = Date()
                sendCount += 1
                if preferPairingBoardOnly, sendCount == 4 {
                    sendInterval = 1.2
                }
                let target = targets[targetIndex % targets.count]
                targetIndex += 1
                statusMessage = "Power-Taste drücken… (Board 0x\(String(format: "%02X", target.rawValue)))"
                // Enc2 handshake SET_PWD poll — BleWritePurpose.enc2Auth (allowlisted).
                guard BleWriteGate.authorize(.enc2Auth) else {
                    throw BleError.handshakeFailed("BLE-Schreibzugriff für Enc2-Auth ist deaktiviert")
                }
                crypto.resetSN()
                let setPlain = Nb.setPwd(password, target: target, gen: gen)
                do {
                    let encrypted = try crypto.encrypt(setPlain)
                    try await write(encrypted)
                } catch {
                    if case BleError.notConnected = error { throw error }
                }
            }

            // Notify-Zeitfenster: Frames landen in der Queue via deliverFrame.
            try? await Task.sleep(nanoseconds: 150_000_000)
        }
        throw BleError.handshakeFailed("Timeout beim Warten auf Power-Taste — Taste länger halten oder Scooter neu starten")
    }

    private func drainSetPwdAccepted(crypto: NbCrypto) throws -> Data? {
        // Snapshot — kein defer-Overwrite, sonst gehen ACKs verloren, die währenddessen ankommen.
        let snapshot = incomingEncryptedFrames
        guard !snapshot.isEmpty else { return nil }

        var kept: [Data] = []
        var accepted: Data?
        for frame in snapshot {
            if accepted == nil,
               let plain = try? crypto.decrypt(frame),
               let parsed = Nb.parse(plain),
               parsed.cmd == Nb.Cmd.setPwd.rawValue,
               parsed.index == 1 {
                accepted = plain
                continue
            }
            // Index-0 / Noise verwerfen; unbekannte Frames behalten wir nicht (Queue-Schutz).
            if let plain = try? crypto.decrypt(frame),
               let parsed = Nb.parse(plain),
               parsed.cmd == Nb.Cmd.setPwd.rawValue {
                continue
            }
            kept.append(frame)
        }

        // Frames, die nach dem Snapshot ankamen, anhängen.
        let arrivedDuringDrain = incomingEncryptedFrames.suffix(
            max(0, incomingEncryptedFrames.count - snapshot.count)
        )
        incomingEncryptedFrames = kept + Array(arrivedDuringDrain)
        return accepted
    }

    /// Entfernt Queue-Frames bestimmter CMDs (z. B. SET_PWD vor AUTH).
    private func flushQueuedCommands(crypto: NbCrypto, cmds: Set<UInt8>) {
        let snapshot = incomingEncryptedFrames
        guard !snapshot.isEmpty else { return }
        var kept: [Data] = []
        for frame in snapshot {
            if let plain = try? crypto.decrypt(frame),
               let parsed = Nb.parse(plain),
               cmds.contains(parsed.cmd) {
                continue
            }
            kept.append(frame)
        }
        let arrived = incomingEncryptedFrames.suffix(max(0, incomingEncryptedFrames.count - snapshot.count))
        incomingEncryptedFrames = kept + Array(arrived)
    }

    /// Nimmt ein passendes Klartext-Frame aus der RX-Queue (Non-SN-sicher).
    private func takeQueuedPlain(crypto: NbCrypto, expectedCmd: UInt8) -> Data? {
        let snapshot = incomingEncryptedFrames
        guard !snapshot.isEmpty else { return nil }
        var kept: [Data] = []
        var hit: Data?
        for frame in snapshot {
            if hit == nil,
               let plain = try? crypto.decrypt(frame),
               let parsed = Nb.parse(plain),
               parsed.cmd == expectedCmd {
                hit = plain
                continue
            }
            kept.append(frame)
        }
        let arrived = incomingEncryptedFrames.suffix(max(0, incomingEncryptedFrames.count - snapshot.count))
        incomingEncryptedFrames = kept + Array(arrived)
        return hit
    }

    // MARK: - Diagnostic dump

    func dump() async {
        guard let crypto else {
            fail("Nicht authentifiziert")
            return
        }

        phase = .dumping
        statusMessage = "Lese Register…"
        dumpProgressCurrent = nil
        dumpProgressTotal = nil
        reading = IntegrityReading()
        reading.protocolGen = protocolGen == .gen2 ? 2 : 3
        reading.bleStack = BleStack.ninebotEnc2.rawValue
        detectedStack = .ninebotEnc2

        // Max G3: BLE-Name ist oft schon die Geräte-ID (wie in SHU).
        if let id = BleModelHint.compactScooterId(from: cryptoName.isEmpty ? btName : cryptoName) {
            reading.serialDisplay = id
            reading.serialBle = reading.serialBle ?? id
        }

        var evidence = Data()
        let useG3 = dumpProfileHint.usesG3RegisterMap
        let useModernEnc2 = useG3 || dumpProfileHint.usesG2RegisterMap || dumpProfileHint.usesDRegisterMap

        // Board-Probe: G3 mit passenden Registern + u8/u16, sonst Error@0x01.
        let liveBoards: Set<String>
        if useG3 {
            liveBoards = await probeG3Boards(crypto: crypto)
        } else {
            liveBoards = await probeLegacyBoards(crypto: crypto)
        }
        reading.liveBoards = liveBoards.sorted()

        // Längenmodus: Flasher = u16 LE; manche FW (US beobachtet) antworten nur auf u8.
        var lengthMode: Nb.ReadLengthMode = useModernEnc2 ? .u16LE : .u8
        if useModernEnc2 {
            statusMessage = "Ermittle Register-Leseformat…"
            lengthMode = await detectG3ReadLengthMode(crypto: crypto)
        }

        var specs = DiagnosticMap.fields(for: dumpProfileHint)
        if useG3 {
            specs = prioritizedG3Specs(specs, liveBoardLabels: liveBoards)
        }

        let total = specs.count
        dumpProgressTotal = total
        dumpProgressCurrent = 0
        var gotAny = false
        var consecutiveFails = 0
        var boardFailCounts: [UInt8: Int] = [:]
        var flippedLengthMode = false

        for (index, spec) in specs.enumerated() {
            if (boardFailCounts[spec.board.rawValue] ?? 0) >= 3 {
                continue
            }

            dumpProgressCurrent = index + 1
            statusMessage = "Lese \(spec.id) (\(index + 1)/\(total), \(lengthMode.rawValue))…"

            if let parsed = await readDiagnosticRegister(
                spec: spec,
                crypto: crypto,
                mode: lengthMode,
                timeout: useG3 ? 2.0 : 3.0
            ) {
                gotAny = true
                consecutiveFails = 0
                boardFailCounts[spec.board.rawValue] = 0
                evidence.append(spec.key.data(using: .utf8) ?? Data())
                evidence.append(parsed.data)
                DiagnosticMap.apply(spec: spec, data: parsed.data, into: &reading)
            } else {
                consecutiveFails += 1
                boardFailCounts[spec.board.rawValue, default: 0] += 1

                // Früh u16→u8, wenn noch gar nichts ankam.
                if useG3, !gotAny, !flippedLengthMode, consecutiveFails >= 2, lengthMode == .u16LE {
                    lengthMode = .u8
                    flippedLengthMode = true
                    consecutiveFails = 0
                    statusMessage = "Wechsle auf u8-Längenfeld…"
                    if let parsed = await readDiagnosticRegister(
                        spec: spec,
                        crypto: crypto,
                        mode: lengthMode,
                        timeout: 2.0
                    ) {
                        gotAny = true
                        boardFailCounts[spec.board.rawValue] = 0
                        evidence.append(spec.key.data(using: .utf8) ?? Data())
                        evidence.append(parsed.data)
                        DiagnosticMap.apply(spec: spec, data: parsed.data, into: &reading)
                    }
                }

                if phase == .failed { return }
            }

            try? await Task.sleep(nanoseconds: 50_000_000)
        }

        // Leerer Dump: einmal SN-Modus für kritische Register versuchen.
        if useG3, !gotAny, phase != .failed {
            statusMessage = "Leerer Dump — versuche SN-Modus…"
            crypto.startSN()
            lengthMode = await detectG3ReadLengthMode(crypto: crypto)
            let retrySpecs = Array(prioritizedG3Specs(specs, liveBoardLabels: liveBoards).prefix(12))
            for spec in retrySpecs {
                if let parsed = await readDiagnosticRegister(
                    spec: spec,
                    crypto: crypto,
                    mode: lengthMode,
                    timeout: 2.0
                ) {
                    gotAny = true
                    evidence.append(spec.key.data(using: .utf8) ?? Data())
                    evidence.append(parsed.data)
                    DiagnosticMap.apply(spec: spec, data: parsed.data, into: &reading)
                }
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
            crypto.resetSN()
        }

        reading.evidenceSha256 = NbCrypto.sha256(evidence).map { String(format: "%02x", $0) }.joined()
        if reading.serialDisplay == nil,
           let id = BleModelHint.compactScooterId(from: cryptoName.isEmpty ? btName : cryptoName) {
            reading.serialDisplay = id
        }

        if !gotAny {
            fail(
                "Enc2 ok, aber keine Registerantwort (0 Register). Scooter an lassen, nah bleiben; ggf. Power-Taste erneut, dann nochmal auslesen."
            )
            return
        }

        // SHU-Parität (read-only): SHFW-Marker, UIDs, AirLock-Rohstatus, Zellen.
        statusMessage = "Erweiterte Auslese (SHFW/Security/UID)…"
        reading.deepStatus = await probeDeepStatus(
            crypto: crypto,
            lengthMode: lengthMode,
            profile: dumpProfileHint
        )

        attachNearbyForeignModules()
        phase = .done
        dumpProgressCurrent = dumpProgressTotal
        let deepNote = (reading.deepStatus?.hasAnyValue == true) ? "+Deep" : ""
        statusMessage = "Diagnose abgeschlossen (\(BleStack.ninebotEnc2.shortLabel)\(deepNote), \(reading.rawRegisters.count) Register)"
        liveTelemetryLengthMode = lengthMode
        seedLiveTelemetryFromReading()
        startLiveTelemetryPolling()
    }

    /// Read-only Deep-Probe nach Dump — familienweite SHU-Parität, keine Writes.
    private func probeDeepStatus(
        crypto: NbCrypto,
        lengthMode: Nb.ReadLengthMode,
        profile: ScooterProfile
    ) async -> DeepStatusSnapshot {
        var deep = DeepStatusSnapshot()
        let layout = ShuDeepLayout.forProfile(profile)
        let board = layout.ctrlBoard
        let bmsBoard = layout.bmsBoard
        let gen = protocolGen

        // 1) SHFW-Marker rRand
        if let data = await readRawRegister(
            board: board,
            register: layout.randRegister,
            length: 6,
            crypto: crypto,
            mode: lengthMode
        ) {
            let interpreted = ShuDeepReadout.interpretVcuRand(data)
            deep.shfwDetected = interpreted.detected
            deep.shfwMarker = interpreted.marker
            appendRaw(name: "ctrl_rand", board: board, register: layout.randRegister, data: data)
        }

        // 2) SHFW-Cmd 0x31
        if layout.tryShfwCommand {
            do {
                let plain = Nb.rawCommand(
                    board: board,
                    cmd: ShuDeepReadout.shfwReadCmd,
                    index: 0x00,
                    data: Data(),
                    gen: gen
                )
                let resp = try await sendReceive(plain: plain, crypto: crypto, timeout: 1.8)
                if let parsed = Nb.parse(resp), !parsed.data.isEmpty || parsed.cmd != 0 {
                    deep.shfwCommandResponded = true
                    if deep.shfwDetected != true {
                        deep.shfwDetected = true
                        deep.notes.append("SHFW-Cmd 0x31 antwortete (kein Stock-only)")
                    }
                }
            } catch {
                deep.shfwCommandResponded = false
            }
        }

        // 3) UIDs
        if let data = await readRawRegister(
            board: board,
            register: layout.cpuIdRegister,
            length: 12,
            crypto: crypto,
            mode: lengthMode
        ) {
            deep.deviceUidHex = data.map { String(format: "%02X", $0) }.joined()
            appendRaw(name: "ctrl_cpuid", board: board, register: layout.cpuIdRegister, data: data)
        }
        if let mcuBoard = layout.mcuUidBoard,
           let mcuReg = layout.mcuCpuIdRegister,
           let data = await readRawRegister(
               board: mcuBoard,
               register: mcuReg,
               length: 12,
               crypto: crypto,
               mode: lengthMode
           ) {
            deep.mcuUidHex = data.map { String(format: "%02X", $0) }.joined()
            appendRaw(name: "mcu_cpuid", board: mcuBoard, register: mcuReg, data: data)
        }

        // 3b) x3 (G3/F3/ZT3): Register-Suche auf MCU und VCU (nur Lesen).
        // SHFW setzt das Random-Register „cfw.sh“ teils nur auf der MCU (SHU: x3_MCU_AT32),
        // während die VCU einen Zufallswert zeigt. Die Blöcke landen im JSON-Export,
        // damit weitere Felder (z. B. aktive Region) mit echten Messdaten belegt werden können.
        if let mcuBoard = layout.mcuUidBoard {
            for (scanBoard, prefix) in [(mcuBoard, "mcu_scan"), (board, "vcu_scan")] {
                let blocks = await scanBoardRegisters(
                    board: scanBoard,
                    namePrefix: prefix,
                    crypto: crypto,
                    mode: lengthMode
                )
                if let reg = ShuDeepReadout.findCfwMarker(in: blocks) {
                    let label = scanBoard == mcuBoard ? "MCU" : "VCU"
                    deep.shfwDetected = true
                    deep.shfwMarker = String(format: "cfw.sh (%@ 0x%02X)", label, reg)
                    deep.notes.append(String(format: "SHFW-Kennung „cfw.sh“ im %@-Register 0x%02X", label, reg))
                }
            }
        }

        // 4) FunBool / EncryptionFlag
        var flagProbes: [(String, UInt8, WritableKeyPath<DeepStatusSnapshot, UInt16?>)] = []
        if let reg = layout.funBoolRegister { flagProbes.append(("ctrl_fun", reg, \.funBool)) }
        if let reg = layout.funBool2Register { flagProbes.append(("ctrl_fun2", reg, \.funBool2)) }
        if let reg = layout.funBool3Register { flagProbes.append(("ctrl_fun3", reg, \.funBool3)) }
        if let reg = layout.funBool4Register { flagProbes.append(("ctrl_fun4", reg, \.funBool4)) }
        if let reg = layout.encryptionFlagRegister { flagProbes.append(("ctrl_encflag", reg, \.encryptionFlag)) }
        for (name, reg, keyPath) in flagProbes {
            if let data = await readRawRegister(
                board: board,
                register: reg,
                length: 2,
                crypto: crypto,
                mode: lengthMode
            ), let raw = Nb.u16(data) {
                deep[keyPath: keyPath] = raw
                appendRaw(name: name, board: board, register: reg, data: data)
            }
        }

        // 5) Lock/Pwd
        if let pwdReg = layout.pwdRegister {
            let pwdBoard: Nb.Board = (pwdReg == Nb.G2Register.blePwd) ? .ble : board
            if let data = await readRawRegister(
                board: pwdBoard,
                register: pwdReg,
                length: 2,
                crypto: crypto,
                mode: lengthMode
            ) {
                deep.scooterLockRegisterPresent = true
                appendRaw(name: "lock_pwd", board: pwdBoard, register: pwdReg, data: data)
            }
        }

        // 6) AirLock BLE-Cmd (0x6F x3 / 0x6E G2)
        for (label, index, assign) in [
            ("airlock_connect_mode", ShuDeepReadout.bleGetConnectModeIndex, { (d: inout DeepStatusSnapshot, v: UInt16) in d.airLockConnectMode = v }),
            ("airlock_rssi", ShuDeepReadout.bleRssiGetIndex, { (d: inout DeepStatusSnapshot, v: UInt16) in d.airLockRssiRaw = Int16(bitPattern: v) })
        ] as [(String, UInt8, (inout DeepStatusSnapshot, UInt16) -> Void)] {
            do {
                let plain = Nb.rawCommand(
                    board: .ble,
                    cmd: layout.airLockCmd,
                    index: index,
                    data: Data([0x02]),
                    gen: gen
                )
                let resp = try await sendReceive(plain: plain, crypto: crypto, timeout: 1.5)
                if let parsed = Nb.parse(resp), let raw = Nb.u16(parsed.data) {
                    assign(&deep, raw)
                    appendRaw(name: label, board: .ble, register: index, data: parsed.data)
                }
            } catch {
                // Board ohne AirLock → still
            }
        }

        // 7) BMS-Zellen
        if let cellReg = layout.cellRegister,
           let data = await readRawRegister(
               board: bmsBoard,
               register: cellReg,
               length: layout.cellReadLen,
               crypto: crypto,
               mode: lengthMode
           ) {
            let cells = ShuDeepReadout.parseCellMillivolts(data)
            if !cells.isEmpty {
                deep.cellMillivolts = cells
                appendRaw(name: "bms_cells", board: bmsBoard, register: cellReg, data: data)
            }
        }

        return deep
    }

    private func readRawRegister(
        board: Nb.Board,
        register: UInt8,
        length: Int,
        crypto: NbCrypto,
        mode: Nb.ReadLengthMode
    ) async -> Data? {
        let plain = Nb.readRequest(
            board: board,
            register: register,
            length: length,
            mode: mode,
            gen: protocolGen
        )
        do {
            let resp = try await sendReceive(plain: plain, crypto: crypto, timeout: 1.8)
            guard let parsed = Nb.parse(resp), parsed.cmd == Nb.Cmd.readResp.rawValue else { return nil }
            return parsed.data
        } catch {
            return nil
        }
    }

    /// Read-only Register-Suche: 16 Blöcke à 16 Register. Bricht nach 4 Fehlschlägen in Folge
    /// oder nach ~10 s ab, damit die Prüfung nicht hängt.
    private func scanBoardRegisters(
        board: Nb.Board,
        namePrefix: String,
        crypto: NbCrypto,
        mode: Nb.ReadLengthMode
    ) async -> [(start: UInt8, data: Data)] {
        var blocks: [(start: UInt8, data: Data)] = []
        var misses = 0
        let deadline = Date().addingTimeInterval(10)
        for start in ShuDeepReadout.scanStartRegisters {
            if misses >= 4 || Date() > deadline { break }
            guard let data = await readRawRegister(
                board: board,
                register: start,
                length: ShuDeepReadout.scanChunkRegisters * 2,
                crypto: crypto,
                mode: mode
            ), !data.isEmpty else {
                misses += 1
                continue
            }
            misses = 0
            blocks.append((start: start, data: data))
            appendRaw(name: String(format: "%@_%02X", namePrefix, start), board: board, register: start, data: data)
        }
        return blocks
    }

    private func appendRaw(name: String, board: Nb.Board, register: UInt8, data: Data) {
        let address = String(format: "%02X-%02X", board.rawValue, register)
        let hex = data.map { String(format: "%02X", $0) }.joined(separator: " ")
        reading.rawRegisters.append(
            RawRegister(address: address, name: name, valueHex: hex, valueDecoded: nil)
        )
    }

    private func seedLiveTelemetryFromReading() {
        var snap = LiveTelemetrySnapshot()
        snap.speedKmh = reading.speedCurrentKmh
        snap.batteryPercent = reading.batteryPercent
        snap.voltageV = reading.batteryVoltage
        snap.currentA = reading.batteryCurrent
        snap.powerW = reading.peakPowerW
        snap.remainKm = reading.remainKm
        snap.tripKm = reading.tripKm
        snap.tripMinutes = reading.rideTimeMinutes
        snap.controllerTempC = reading.mcuTempC
        snap.batteryTempC = reading.batteryTempC
        snap.rawRegisterCount = reading.rawRegisters.count
        if snap.hasAnyValue {
            liveTelemetry = snap
        }
    }

    /// Stoppt den Live-Poll (Disconnect / neuer Scan).
    func stopLiveTelemetry() {
        liveTelemetryTask?.cancel()
        liveTelemetryTask = nil
        isLiveTelemetryActive = false
    }

    /// Startet periodisches Auslesen der DarknessBot-Kernmetriken (nur Lesen).
    private func startLiveTelemetryPolling() {
        stopLiveTelemetry()
        guard crypto != nil, peripheral?.state == .connected else { return }
        isLiveTelemetryActive = true
        let profile = dumpProfileHint
        let mode = liveTelemetryLengthMode
        liveTelemetryTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                await self.pollLiveTelemetryOnce(profile: profile, mode: mode)
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    private func pollLiveTelemetryOnce(profile: ScooterProfile, mode: Nb.ReadLengthMode) async {
        guard let crypto, peripheral?.state == .connected, phase == .done else {
            stopLiveTelemetry()
            return
        }
        var snap = liveTelemetry
        let specs = DiagnosticMap.liveTelemetryFields(for: profile)
        for spec in specs {
            if Task.isCancelled { return }
            if let parsed = await readDiagnosticRegister(
                spec: spec,
                crypto: crypto,
                mode: mode,
                timeout: 1.2
            ) {
                snap.apply(spec: spec, data: parsed.data)
                DiagnosticMap.apply(spec: spec, data: parsed.data, into: &reading)
            }
            try? await Task.sleep(nanoseconds: 40_000_000)
        }
        if snap.hasAnyValue {
            liveTelemetry = snap
            statusMessage = "Livedaten aktiv · \(reading.rawRegisters.count) Register im Dump"
        }
    }

    /// Klassische Board-Probe über Error-Register 0x01 (u8-Länge).
    private func probeLegacyBoards(crypto: NbCrypto) async -> Set<String> {
        var liveBoards = Set<String>()
        for board in Nb.Board.allCases {
            let probe = Nb.read(board: board, register: Nb.Register.error, length: 2, gen: protocolGen)
            do {
                let resp = try await sendReceive(plain: probe, crypto: crypto, timeout: 2)
                if let parsed = Nb.parse(resp), parsed.cmd == Nb.Cmd.readResp.rawValue {
                    liveBoards.insert(boardLabel(board))
                }
            } catch {
                if case BleError.notConnected = error { break }
                continue
            }
        }
        return liveBoards
    }

    /// G3-Board-Probe mit board-spezifischen Registern und u8/u16-Fallback.
    private func probeG3Boards(crypto: NbCrypto) async -> Set<String> {
        let plan: [(Nb.Board, [UInt8])] = [
            (.ble, [Nb.G3Register.bleVersion, Nb.Register.serialNumber]),
            (.bleLegacy, [Nb.G3Register.bleVersion, Nb.Register.serialNumber]),
            (.vcuG3, [Nb.Register.serialNumber, Nb.G3Register.errorCode, Nb.G3Register.vcuVersion, Nb.G3Register.maxSpeed]),
            (.mcuG3, [Nb.Register.serialNumber, Nb.G3Register.mcuVersion]),
            (.bmsG3, [Nb.Register.serialNumber]),
            // DIS traegt rSigMaxSpeed (Trip-Peak); TFT/VCU 0x24 ist auf x3 kein Peak-Register.
            (.dis, [Nb.Register.serialNumber, Nb.Register.error, Nb.Register.tripMaxSpeed]),
            (.tft, [Nb.Register.serialNumber]),
        ]

        var liveBoards = Set<String>()
        for (board, registers) in plan {
            var alive = false
            for register in registers where !alive {
                for mode in [Nb.ReadLengthMode.u8, .u16LE] {
                    let req = Nb.readRequest(
                        board: board,
                        register: register,
                        length: register == Nb.Register.serialNumber ? 14 : 2,
                        mode: mode,
                        gen: protocolGen
                    )
                    do {
                        let resp = try await sendReceive(plain: req, crypto: crypto, timeout: 1.5)
                        if let parsed = Nb.parse(resp), parsed.cmd == Nb.Cmd.readResp.rawValue {
                            liveBoards.insert(boardLabel(board))
                            alive = true
                            break
                        }
                    } catch {
                        if case BleError.notConnected = error { return liveBoards }
                        continue
                    }
                }
            }
        }
        return liveBoards
    }

    /// Ermittelt, ob Read-Längen als u16 LE oder u8 erwartet werden.
    private func detectG3ReadLengthMode(crypto: NbCrypto) async -> Nb.ReadLengthMode {
        let canaries: [(Nb.Board, UInt8, Int)] = [
            (.ble, Nb.G3Register.bleVersion, 2),
            (.ble, Nb.Register.serialNumber, 14),
            (.vcuG3, Nb.Register.serialNumber, 14),
            (.vcuG3, Nb.G3Register.vcuVersion, 2),
        ]
        for mode in [Nb.ReadLengthMode.u16LE, .u8] {
            for (board, register, length) in canaries {
                let req = Nb.readRequest(
                    board: board,
                    register: register,
                    length: length,
                    mode: mode,
                    gen: protocolGen
                )
                do {
                    let resp = try await sendReceive(plain: req, crypto: crypto, timeout: 1.8)
                    if let parsed = Nb.parse(resp),
                       parsed.cmd == Nb.Cmd.readResp.rawValue,
                       parsed.index == register,
                       !parsed.data.isEmpty {
                        return mode
                    }
                } catch {
                    if case BleError.notConnected = error { return mode }
                    continue
                }
            }
        }
        return .u16LE
    }

    private func readDiagnosticRegister(
        spec: DiagnosticMap.Spec,
        crypto: NbCrypto,
        mode: Nb.ReadLengthMode,
        timeout: TimeInterval
    ) async -> Nb.ParsedFrame? {
        let request = Nb.readRequest(
            board: spec.board,
            register: spec.register,
            length: spec.readLen,
            mode: mode,
            gen: protocolGen
        )
        do {
            let resp = try await sendReceive(plain: request, crypto: crypto, timeout: timeout)
            guard let parsed = Nb.parse(resp),
                  parsed.cmd == Nb.Cmd.readResp.rawValue,
                  parsed.index == spec.register else {
                return nil
            }
            return parsed
        } catch {
            if case BleError.notConnected = error {
                fail("Verbindung während der Registerauslese verloren")
            }
            return nil
        }
    }

    /// Live-Boards und BLE zuerst, damit bei Timeouts trotzdem Nutzdaten bleiben.
    private func prioritizedG3Specs(
        _ specs: [DiagnosticMap.Spec],
        liveBoardLabels: Set<String>
    ) -> [DiagnosticMap.Spec] {
        func rank(_ spec: DiagnosticMap.Spec) -> (Int, Int) {
            let label = boardLabel(spec.board)
            let live = liveBoardLabels.contains(label) ? 0 : 1
            let bleFirst: Int = {
                switch spec.board {
                case .ble, .bleLegacy: return 0
                case .vcuG3: return 1
                case .mcuG3, .bmsG3: return 2
                default: return 3
                }
            }()
            return (live, bleFirst)
        }
        return specs.enumerated()
            .sorted { lhs, rhs in
                let r1 = rank(lhs.element)
                let r2 = rank(rhs.element)
                if r1 != r2 { return r1 < r2 }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }


    /// Proto2-Klartext (G30/F/E) — SHU-Parität ohne AES. Returns true bei Erfolg.
    @discardableResult
    private func dumpProto2(profile: ScooterProfile, afterAuth: AfterAuth) async -> Bool {
        // Nordic bevorzugt; Enc2-Assembler (5A A5), ohne AES — nicht Xiaomi-55-AA-Pfad.
        if hasXiaomiPipe {
            activateEnc2(useNordicUART: true)
        } else if hasNinebotPipe {
            activateEnc2(useNordicUART: false)
        } else {
            return false
        }
        assembler.reset()
        xiaomiAssembler.reset()
        crypto = nil

        switch afterAuth {
        case .identify:
            if BleWriteGate.authorize(.identifyFind) {
                let frame = Nb.Proto2.frame(
                    board: .dis,
                    cmd: .writeNR,
                    index: Nb.Identify.lookingForScooter,
                    data: Data([0x01, 0x00])
                )
                do {
                    _ = try await requestResponse(frame, timeout: 1.2)
                } catch {
                    // Identify optional
                }
            }
            phase = .done
            statusMessage = "Verbunden (Proto2) — Piep ggf. am Scooter prüfen."
            return true
        case .dump:
            break
        }

        phase = .dumping
        statusMessage = "Proto2: lese Register…"
        dumpProgressCurrent = nil
        dumpProgressTotal = nil
        reading = IntegrityReading()
        reading.protocolGen = 0
        reading.bleStack = "ninebotProto2"
        detectedStack = .ninebotEnc2 // UI: Ninebot-Familie

        var evidence = Data()
        var gotAny = false
        var liveBoards = Set<String>()

        for board in [Nb.Board.dis, .ble, .mcu, .bms, .vcu] {
            let probe = Nb.Proto2.read(board: board, register: Nb.Register.error, length: 2)
            do {
                let resp = try await requestResponse(probe, timeout: 1.5)
                if Nb.Proto2.parse(resp) != nil || Nb.parse(resp) != nil {
                    liveBoards.insert(boardLabel(board))
                    gotAny = true
                }
            } catch {
                continue
            }
        }
        reading.liveBoards = liveBoards.sorted()

        let specs = DiagnosticMap.fields(for: profile)
        let total = specs.count
        dumpProgressTotal = total
        dumpProgressCurrent = 0
        for (index, spec) in specs.enumerated() {
            dumpProgressCurrent = index + 1
            statusMessage = "Proto2: \(spec.id) (\(index + 1)/\(total))…"
            let request = Nb.Proto2.read(board: spec.board, register: spec.register, length: spec.readLen)
            do {
                let resp = try await requestResponse(request, timeout: 2.0)
                let parsed = Nb.Proto2.parse(resp) ?? Nb.parse(resp)
                guard let parsed,
                      parsed.cmd == Nb.Cmd.readResp.rawValue || !parsed.data.isEmpty else {
                    continue
                }
                gotAny = true
                evidence.append(spec.key.data(using: .utf8) ?? Data())
                evidence.append(parsed.data)
                DiagnosticMap.apply(spec: spec, data: parsed.data, into: &reading)
            } catch {
                continue
            }
            try? await Task.sleep(nanoseconds: 40_000_000)
        }

        // Deep best-effort ohne Enc2-Crypto: rRand / CPU-ID / Zellen
        var deep = DeepStatusSnapshot()
        let layout = ShuDeepLayout.forProfile(profile)
        for (name, board, reg, len, apply) in [
            ("ctrl_rand", layout.ctrlBoard, layout.randRegister, 6, { (d: inout DeepStatusSnapshot, data: Data) in
                let i = ShuDeepReadout.interpretVcuRand(data)
                d.shfwDetected = i.detected
                d.shfwMarker = i.marker
            }),
            ("ctrl_cpuid", layout.ctrlBoard, layout.cpuIdRegister, 12, { (d: inout DeepStatusSnapshot, data: Data) in
                d.deviceUidHex = data.map { String(format: "%02X", $0) }.joined()
            })
        ] as [(String, Nb.Board, UInt8, Int, (inout DeepStatusSnapshot, Data) -> Void)] {
            let req = Nb.Proto2.read(board: board, register: reg, length: len)
            do {
                let resp = try await requestResponse(req, timeout: 1.5)
                if let parsed = Nb.Proto2.parse(resp) ?? Nb.parse(resp), !parsed.data.isEmpty {
                    apply(&deep, parsed.data)
                    appendRaw(name: name, board: board, register: reg, data: parsed.data)
                    evidence.append(parsed.data)
                }
            } catch { continue }
        }
        if let cellReg = layout.cellRegister {
            let req = Nb.Proto2.read(board: layout.bmsBoard, register: cellReg, length: layout.cellReadLen)
            do {
                let resp = try await requestResponse(req, timeout: 1.5)
                if let parsed = Nb.Proto2.parse(resp) ?? Nb.parse(resp) {
                    let cells = ShuDeepReadout.parseCellMillivolts(parsed.data)
                    if !cells.isEmpty {
                        deep.cellMillivolts = cells
                        appendRaw(name: "bms_cells", board: layout.bmsBoard, register: cellReg, data: parsed.data)
                    }
                }
            } catch { /* optional */ }
        }
        if deep.hasAnyValue {
            reading.deepStatus = deep
        }

        guard gotAny else { return false }

        reading.evidenceSha256 = NbCrypto.sha256(evidence).map { String(format: "%02x", $0) }.joined()
        attachNearbyForeignModules()
        phase = .done
        dumpProgressCurrent = dumpProgressTotal
        statusMessage = "Proto2-Diagnose abgeschlossen (\(gotAny ? "\(reading.rawRegisters.count) Register" : "leer"))"
        seedLiveTelemetryFromReading()
        // Proto2 Live-Poll: gleiche Legacy-Specs ohne Crypto.
        stopLiveTelemetry()
        isLiveTelemetryActive = true
        let mode = Nb.ReadLengthMode.u8
        liveTelemetryTask = Task { [weak self] in
            while let self, !Task.isCancelled, self.isLiveTelemetryActive {
                await self.pollProto2LiveOnce(profile: profile)
                try? await Task.sleep(nanoseconds: 1_200_000_000)
            }
        }
        _ = mode
        return true
    }

    private func pollProto2LiveOnce(profile: ScooterProfile) async {
        guard peripheral?.state == .connected else {
            stopLiveTelemetry()
            return
        }
        let specs = DiagnosticMap.liveTelemetryFields(for: profile)
        var snap = liveTelemetry
        for spec in specs {
            let request = Nb.Proto2.read(board: spec.board, register: spec.register, length: spec.readLen)
            do {
                let resp = try await requestResponse(request, timeout: 1.2)
                if let parsed = Nb.Proto2.parse(resp) ?? Nb.parse(resp), !parsed.data.isEmpty {
                    snap.apply(spec: spec, data: parsed.data)
                    DiagnosticMap.apply(spec: spec, data: parsed.data, into: &reading)
                }
            } catch {
                continue
            }
        }
        liveTelemetry = snap
    }

    private func dumpXiaomi() async {
        phase = .dumping
        statusMessage = "Xiaomi-Protokoll: lese Register…"
        dumpProgressCurrent = nil
        dumpProgressTotal = nil
        reading = IntegrityReading()
        reading.protocolGen = 0 // plaintext Xiaomi (kein Enc2)
        reading.bleStack = BleStack.xiaomiPlain.rawValue
        detectedStack = .xiaomiPlain
        activate(.xiaomiPlain)

        var evidence = Data()
        var liveBoards = Set<String>()
        var gotAny = false

        for board in Xiaomi.Board.allCases {
            let probe = Xiaomi.read(board: board, register: Xiaomi.Register.error, length: 2)
            do {
                let resp = try await sendReceiveXiaomi(probe, timeout: 2)
                if let parsed = Xiaomi.parse(resp), parsed.cmd == Xiaomi.Cmd.readResp.rawValue {
                    liveBoards.insert(Xiaomi.boardLabel(board))
                    gotAny = true
                }
            } catch {
                continue
            }
        }
        reading.liveBoards = liveBoards.sorted()

        let total = XiaomiDiagnosticMap.fields.count
        dumpProgressTotal = total
        dumpProgressCurrent = 0
        for (index, spec) in XiaomiDiagnosticMap.fields.enumerated() {
            dumpProgressCurrent = index + 1
            statusMessage = "Xiaomi: \(spec.id) (\(index + 1)/\(total))…"
            let request = Xiaomi.read(board: spec.board, register: spec.register, length: spec.readLen)
            do {
                let resp = try await sendReceiveXiaomi(request, timeout: 3)
                guard let parsed = Xiaomi.parse(resp),
                      parsed.cmd == Xiaomi.Cmd.readResp.rawValue,
                      parsed.index == spec.register else {
                    continue
                }
                gotAny = true
                evidence.append(spec.key.data(using: .utf8) ?? Data())
                evidence.append(parsed.data)
                XiaomiDiagnosticMap.apply(spec: spec, data: parsed.data, into: &reading)
            } catch {
                continue
            }
            try? await Task.sleep(nanoseconds: 50_000_000)
        }

        if xiaomiAssembler.sawEncryptedHint && !gotAny {
            fail("Gerät nutzt verschlüsseltes Xiaomi-Protokoll (55 AB) — nur Klartext-Auslese unterstützt")
            return
        }

        if !gotAny {
            fail("Keine Xiaomi-Registerantwort — ggf. anderes BLE-Protokoll oder Scooter aus")
            return
        }

        // Deep: Lock + Zellen
        var deep = reading.deepStatus ?? DeepStatusSnapshot()
        if reading.safeLockActive != nil {
            deep.scooterLockRegisterPresent = true
        }
        if deep.hasAnyValue {
            reading.deepStatus = deep
        }

        reading.evidenceSha256 = NbCrypto.sha256(evidence).map { String(format: "%02x", $0) }.joined()
        attachNearbyForeignModules()
        phase = .done
        dumpProgressCurrent = dumpProgressTotal
        let deepNote = (reading.deepStatus?.hasAnyValue == true) ? "+Deep" : ""
        statusMessage = "Xiaomi-Diagnose abgeschlossen (\(BleStack.xiaomiPlain.shortLabel)\(deepNote))"
        seedLiveTelemetryFromReading()
        startXiaomiLiveTelemetryPolling()
    }

    private func startXiaomiLiveTelemetryPolling() {
        stopLiveTelemetry()
        isLiveTelemetryActive = true
        liveTelemetryTask = Task { [weak self] in
            while let self, !Task.isCancelled, self.isLiveTelemetryActive {
                await self.pollXiaomiLiveOnce()
                try? await Task.sleep(nanoseconds: 1_200_000_000)
            }
        }
    }

    private func pollXiaomiLiveOnce() async {
        guard peripheral?.state == .connected else {
            stopLiveTelemetry()
            return
        }
        var snap = liveTelemetry
        for spec in XiaomiDiagnosticMap.liveFields {
            let request = Xiaomi.read(board: spec.board, register: spec.register, length: spec.readLen)
            do {
                let resp = try await sendReceiveXiaomi(request, timeout: 1.5)
                guard let parsed = Xiaomi.parse(resp),
                      parsed.cmd == Xiaomi.Cmd.readResp.rawValue else { continue }
                XiaomiDiagnosticMap.applyLive(spec: spec, data: parsed.data, into: &snap)
                XiaomiDiagnosticMap.apply(spec: spec, data: parsed.data, into: &reading)
            } catch {
                continue
            }
        }
        liveTelemetry = snap
    }

    // MARK: - Transport

    private func sendReceive(
        plain: Data,
        crypto: NbCrypto,
        timeout: TimeInterval,
        expectedCmd: UInt8? = nil
    ) async throws -> Data {
        if let expectedCmd, let queued = takeQueuedPlain(crypto: crypto, expectedCmd: expectedCmd) {
            return queued
        }
        let encrypted = try crypto.encrypt(plain)
        // Continuation VOR dem Write setzen — sonst gehen schnelle Antworten verloren.
        let encryptedResp = try await requestResponse(encrypted, timeout: timeout)
        let decrypted = try crypto.decrypt(encryptedResp)
        if let expectedCmd,
           let parsed = Nb.parse(decrypted),
           parsed.cmd != expectedCmd {
            // Falsches CMD (z. B. SET_PWD während AUTH) → Queue, Caller retry't.
            incomingEncryptedFrames.insert(encryptedResp, at: 0)
            throw BleError.timeout
        }
        return decrypted
    }

    private func sendReceiveXiaomi(_ frame: Data, timeout: TimeInterval) async throws -> Data {
        try await requestResponse(frame, timeout: timeout)
    }

    private func requestResponse(_ data: Data, timeout: TimeInterval) async throws -> Data {
        bleRequestSerial += 1
        let requestID = bleRequestSerial
        activeBleRequestSerial = requestID

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data, Error>) in
            pendingContinuation = continuation
            Task { @MainActor in
                do {
                    try await self.write(data)
                } catch {
                    guard self.activeBleRequestSerial == requestID,
                          let pending = self.pendingContinuation else { return }
                    self.pendingContinuation = nil
                    self.activeBleRequestSerial = 0
                    pending.resume(throwing: error)
                    return
                }
                try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                // Nur eigener Request — kein Timeout auf den Nachfolger.
                guard self.activeBleRequestSerial == requestID,
                      let pending = self.pendingContinuation else { return }
                self.pendingContinuation = nil
                self.activeBleRequestSerial = 0
                pending.resume(throwing: BleError.timeout)
            }
        }
    }

    private func write(_ data: Data) async throws {
        guard let peripheral, let writeChar else { throw BleError.notConnected }

        let canWithoutResponse = writeChar.properties.contains(.writeWithoutResponse)
        let canWithResponse = writeChar.properties.contains(.write)
        // Nordic-UART/Enc2: ohne Response wie SHU/Flasher — withResponse kann hängen.
        let type: CBCharacteristicWriteType =
            (enc2PipeIsNordic && canWithoutResponse) || (canWithoutResponse && !canWithResponse)
            ? .withoutResponse
            : (canWithResponse ? .withResponse : .withoutResponse)
        guard canWithoutResponse || canWithResponse else { throw BleError.notConnected }

        let mtu = peripheral.maximumWriteValueLength(for: type)
        let chunkSize = max(mtu, 20)
        var offset = 0
        while offset < data.count {
            let end = min(offset + chunkSize, data.count)
            let chunk = data.subdata(in: offset..<end)
            peripheral.writeValue(chunk, for: writeChar, type: type)
            offset = end
            if offset < data.count {
                try await Task.sleep(nanoseconds: 15_000_000)
            }
        }
    }

    private func deliverFrame(_ encrypted: Data) {
        if let continuation = pendingContinuation {
            pendingContinuation = nil
            activeBleRequestSerial = 0
            continuation.resume(returning: encrypted)
            return
        }
        // Power-Taste / asynchrone Antworten nicht verwerfen.
        incomingEncryptedFrames.append(encrypted)
        if incomingEncryptedFrames.count > 48 {
            incomingEncryptedFrames.removeFirst(incomingEncryptedFrames.count - 48)
        }
    }

    // MARK: - Pairing password (nur App-Sitzung)

    private var passwordSessionKey: String {
        peripheral?.identifier.uuidString
            ?? lastConnectDevice?.peripheral.identifier.uuidString
            ?? "unknown"
    }

    private func loadPassword() -> Data? {
        Self.sessionPairingPassword(for: passwordSessionKey)
    }

    private func savePassword(_ password: Data) {
        Self.storeSessionPairingPassword(password, for: passwordSessionKey)
    }

    private func clearPassword() {
        Self.sessionPairingPasswords.removeValue(forKey: passwordSessionKey)
    }

    static func sessionPairingPassword(for deviceId: String) -> Data? {
        guard let stored = sessionPairingPasswords[deviceId], stored.count == 16 else { return nil }
        return stored
    }

    static func storeSessionPairingPassword(_ password: Data, for deviceId: String) {
        guard password.count == 16 else { return }
        sessionPairingPasswords[deviceId] = password
    }

    /// Entfernt dauerhaft gespeicherte Enc2-Passwörter älterer App-Versionen aus UserDefaults.
    @discardableResult
    static func purgeLegacyStoredPairingPasswords() -> Int {
        let defaults = UserDefaults.standard
        let keys = defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix(legacyPasswordKeyPrefix) }
        for key in keys {
            defaults.removeObject(forKey: key)
        }
        return keys.count
    }

    /// Löscht alle Enc2-Pairing-Passwörter dieser App-Sitzung (und Altbestände aus UserDefaults).
    /// Nächstes Pairing braucht wieder die Power-Taste. Kein Einfluss auf iOS- oder Scooter-Bond.
    @discardableResult
    static func clearAllStoredPairingPasswords() -> Int {
        let sessionCount = sessionPairingPasswords.count
        sessionPairingPasswords.removeAll()
        stableKeyRejectedDevices.removeAll()
        return sessionCount + purgeLegacyStoredPairingPasswords()
    }

    /// Anzahl Enc2-Passwörter dieser App-Sitzung (inkl. evtl. Altbestände, für Einstellungen).
    static func storedPairingPasswordCount() -> Int {
        sessionPairingPasswords.count
            + UserDefaults.standard.dictionaryRepresentation().keys
                .filter { $0.hasPrefix(legacyPasswordKeyPrefix) }
                .count
    }

    // MARK: - Helpers

    private func boardLabel(_ board: Nb.Board) -> String {
        switch board {
        case .dis: return "DIS"
        case .ble: return "BLE"
        case .bleLegacy: return "BLE(0x21)"
        case .vcu: return "VCU"
        case .vcuG3: return "VCU(x3)"
        case .mcu: return "MCU"
        case .mcuG3: return "MCU(x3)"
        case .bms: return "BMS"
        case .bmsG3: return "BMS(x3)"
        case .tft: return "TFT"
        }
    }

    private func fail(_ message: String) {
        lastError = message
        phase = .failed
        dumpProgressCurrent = nil
        dumpProgressTotal = nil
        statusMessage = message
        demoteUnverifiedLastConnect()
    }

    /// Öffentlich: Verbindung ohne gültige Scooter-Auslese — kein „bekannter Scooter“.
    /// Hängt Diagnose-Metadaten an `reading.physicalMarks` (Evidence) — keine Sollwerte.
    func annotateDiagnosticSnapshot(_ snapshot: ReadOnlyDiagnosticSnapshot) {
        ScooterEvidenceEngineBridge.annotate(reading: &reading, snapshot: snapshot)
    }

    func markUnsupportedScooter(_ message: String) {
        demoteUnverifiedLastConnect()
        // Fremdgerät darf keine spätere Protokoll-Speicherung „verunreinigen“.
        lastConnectDevice = nil
        lastError = message
        phase = .failed
        statusMessage = message
        disconnect()
    }

    private func demoteUnverifiedLastConnect() {
        guard let last = lastConnectDevice else { return }
        // Advertisement-Heuristik behalten; Connect-Erfolg allein macht kein Scooter.
        let keepLikely = last.modelLabel != nil
            || Self.isLikelyScooterName(last.cryptoName.isEmpty ? last.name : last.cryptoName)
        if let index = devices.firstIndex(where: { $0.id == last.id }) {
            let existing = devices[index]
            devices[index] = ScannedDevice(
                id: existing.id,
                name: existing.name,
                cryptoName: existing.cryptoName,
                rssi: existing.rssi,
                peripheral: existing.peripheral,
                looksLikeScooter: keepLikely || existing.modelLabel != nil,
                modelLabel: existing.modelLabel,
                modelBadge: existing.modelBadge,
                suggestedProfile: existing.suggestedProfile,
                lastSeen: existing.lastSeen,
                manufacturerDataHex: existing.manufacturerDataHex,
                serviceUUIDs: existing.serviceUUIDs,
                txPower: existing.txPower,
                isConnectable: existing.isConnectable,
                serviceDataHexByUUID: existing.serviceDataHexByUUID
            )
        }
        // lastConnectDevice nur demoten, wenn fail() (nicht markUnsupported) — sonst nil.
        lastConnectDevice = ScannedDevice(
            id: last.id,
            name: last.name,
            cryptoName: last.cryptoName,
            rssi: last.rssi,
            peripheral: last.peripheral,
            looksLikeScooter: keepLikely,
            modelLabel: last.modelLabel,
            modelBadge: last.modelBadge,
            suggestedProfile: last.suggestedProfile,
            lastSeen: last.lastSeen,
            manufacturerDataHex: last.manufacturerDataHex,
            serviceUUIDs: last.serviceUUIDs,
            txPower: last.txPower,
            isConnectable: last.isConnectable,
            serviceDataHexByUUID: last.serviceDataHexByUUID
        )
    }

    private func resetSession() {
        stopLiveTelemetry()
        peripheral = nil
        writeChar = nil
        notifyChar = nil
        ninebotWrite = nil
        ninebotNotify = nil
        xiaomiWrite = nil
        xiaomiNotify = nil
        pendingCharDiscoveries = 0
        crypto = nil
        enc2Lifecycle = Enc2SessionLifecycle.inactive
        activeStack = .unknown
        detectedStack = .unknown
        enc2PipeIsNordic = false
        pairingBoard = .ble
        discoveredServiceSummary = ""
        cryptoName = ""
        assembler.reset()
        xiaomiAssembler.reset()
        pendingContinuation = nil
        connectContinuation = nil
        notifyReadyFallback = nil
        pendingNotifyEnables = 0
        activeBleRequestSerial = 0
        incomingEncryptedFrames.removeAll(keepingCapacity: false)
        BLECentralCoordinator.endBleClientExclusive()
    }

    /// Strikte Heuristik für „Nur Scooter“ — lieber zu wenig als Nuki/OLED/TV als Scooter.
    nonisolated static func isLikelyScooterName(_ name: String?) -> Bool {
        guard let name, !name.isEmpty else { return false }
        let upper = name.uppercased()
        let compact = String(upper.filter { $0.isLetter || $0.isNumber })

        // Bekannte Nicht-Scooter (Smart Home, Displays, Audio…)
        let blocklist = [
            "NUKI", "OLED", "IPHONE", "IPAD", "WATCH", "AIRPOD", "GALAXY", "SAMSUNG",
            "PIXEL", "HUAWEI", "SONOS", "BOSE", "JBL", "HEADPHONE", "SPEAKER",
            "TV", "LG ", "SONY", "XBOX", "PLAYSTATION", "SWITCH", "FITBIT",
            "GARMIN", "COROS", "WHOOP", "THERMOSTAT", "HUE ", "NEST", "RING",
            "CORE300", "Q-SERIES", "QSERIES", "SHELLY"
        ]
        if blocklist.contains(where: { upper.contains($0) || compact.contains($0.replacingOccurrences(of: " ", with: "")) }) {
            return false
        }

        // Marken / Modellnamen
        let tokens = [
            "NINEBOT", "SEGWAY", "ZT3", "G30", "MAX3", "MAX G3", "G3 PLUS", "MAX G2", "MAXG2",
            "GT3", "SUPERSCOOTER", "NAVEE", "SOFLOW", "SO FLOW", "SO4", "SO ONE",
            "XIAOMI", "XIAOMI.SCOOTER", "M365", "MI ELECTRIC", "MI SCOOTER", "MISCOOTER",
            "SCOOTER 3", "SCOOTER 4", "SCOOTER 5", "SCOOTER 6", "PRO 2", "PRO2", "PRO 3", "PRO3",
            "ESSENTIAL", "KICKSCOOTER"
        ]
        if tokens.contains(where: { upper.contains($0) }) { return true }
        // „SCOOTER“ nur als ganzes Wort (nicht in Zufallsstrings)
        if upper.range(of: #"\bSCOOTER\b"#, options: .regularExpression) != nil { return true }
        // „G3“ / „G2“ als Wort — nicht in beliebigen IDs
        if upper.range(of: #"\bG3\b"#, options: .regularExpression) != nil { return true }
        if upper.range(of: #"\bG2\b"#, options: .regularExpression) != nil { return true }

        // Serien-/BLE-Präfixe
        if compact.hasPrefix("1EF"), compact.count >= 10, compact.count <= 20 {
            // F3 Pro Advertisement-/SN-IDs, z. B. 1EFHE2515C0440 / 1EFCE2515C0440
            return true
        }
        if compact.hasPrefix("1C"), compact.count >= 10, compact.count <= 20 {
            // Max G3 Advertisement-IDs, z. B. 1CGBF2531C0230
            return true
        }
        if compact.hasPrefix("N2DT") || compact.hasPrefix("N2ET") || compact.hasPrefix("N2FS")
            || compact.hasPrefix("N2DS") || compact.hasPrefix("N2ES") || compact.hasPrefix("N4GS")
            || compact.hasPrefix("XN4B") {
            return true
        }
        if upper.hasPrefix("NB-") || upper.hasPrefix("NB_") { return true }

        // F-/D-/E-Serie nur mit klaren Modellmustern
        if upper.range(of: #"\bF[234](\s|/|-)?(PRO|PLUS|D|E)?\b"#, options: .regularExpression) != nil {
            return true
        }
        if upper.range(of: #"\bD(18|28|38)\b"#, options: .regularExpression) != nil {
            return true
        }
        if upper.range(of: #"\bE(2[0-9]|4[0-9]|5[0-9])\b"#, options: .regularExpression) != nil {
            return true
        }

        return false
    }

    nonisolated static func advertisementLooksLikeScooter(_ advertisementData: [String: Any]) -> Bool {
        let uuids = advertisementServiceUUIDs(advertisementData)
        let scooterServices: Set<CBUUID> = [
            NbUUID.service,
            XiaomiUUID.service,
            CBUUID(string: NaveeProtocol.serviceUUID)
        ]
        return uuids.contains { scooterServices.contains($0) }
    }

    nonisolated static func advertisementServiceUUIDs(_ advertisementData: [String: Any]) -> [CBUUID] {
        let keys = [
            CBAdvertisementDataServiceUUIDsKey,
            CBAdvertisementDataOverflowServiceUUIDsKey
        ]
        var uuids: [CBUUID] = []
        for key in keys {
            if let list = advertisementData[key] as? [CBUUID] {
                uuids.append(contentsOf: list)
            }
        }
        return uuids
    }

    nonisolated static func advertisementServiceUUIDStrings(_ advertisementData: [String: Any]) -> [String] {
        advertisementServiceUUIDs(advertisementData).map(\.uuidString)
    }

    nonisolated static func advertisementManufacturerHex(_ advertisementData: [String: Any]) -> String? {
        guard let data = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data,
              !data.isEmpty else { return nil }
        return data.hexString
    }

    nonisolated static func advertisementTxPower(_ advertisementData: [String: Any]) -> Int? {
        guard let num = advertisementData[CBAdvertisementDataTxPowerLevelKey] as? NSNumber else { return nil }
        return num.intValue
    }

    nonisolated static func advertisementIsConnectable(_ advertisementData: [String: Any]) -> Bool? {
        guard let num = advertisementData[CBAdvertisementDataIsConnectable] as? NSNumber else { return nil }
        return num.boolValue
    }

    nonisolated static func advertisementServiceDataHex(_ advertisementData: [String: Any]) -> [String: String]? {
        guard let dict = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data],
              !dict.isEmpty else { return nil }
        var out: [String: String] = [:]
        for (uuid, data) in dict where !data.isEmpty {
            out[uuid.uuidString] = data.hexString
        }
        return out.isEmpty ? nil : out
    }
}

// MARK: - CBCentralManagerDelegate

extension BleClient: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        Task { @MainActor in
            if central.state == .poweredOn {
                BLEWatchService.shared.updateBackgroundScanIfNeeded()
            } else if phase == .scanning, !watchScanOnly {
                fail("Bluetooth nicht verfügbar")
            } else if central.state != .poweredOn, watchScanOnly {
                statusMessage = "Bluetooth ist aus"
            }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, willRestoreState dict: [String: Any]) {
        Task { @MainActor in
            // State Restoration: Scan nur bei aktivem Feature-Flag fortsetzen.
            if AppFeatureFlags.scooterRadarEnabled, BLERadarSessionStore.shared.sessionRequested {
                BLERadarService.shared.startSession(enableRadar: true)
                self.ensureRadarScanRunning(preferBackgroundFilter: true)
            } else if AppFeatureFlags.geraetewaechterEnabled, BLEWatchService.shared.hasActiveWatchers {
                self.ensureWatchScanRunning()
            } else {
                self.stopRadarScanIfIdle()
                self.stopWatchScanIfIdle()
            }
            _ = dict
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let advName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let rawName = (advName ?? peripheral.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let shortId = String(peripheral.identifier.uuidString.prefix(8))
        let name = rawName.isEmpty ? "Ohne Namen (\(shortId))" : rawName
        let rssiValue = RSSI.intValue
        // Extrem schwache/ungültige Readings ignorieren (RSSI 127 = „nicht verfügbar“).
        guard rssiValue < 20 else { return }

        Task { @MainActor in
            let byName = Self.isLikelyScooterName(rawName.isEmpty ? nil : rawName)
            let byService = Self.advertisementLooksLikeScooter(advertisementData)
            let hint = BleModelHint.recognize(bleName: rawName.isEmpty ? nil : rawName)
            let ext = ExtendedScooterModelHint.recognize(
                bleName: rawName.isEmpty ? nil : rawName,
                displayName: name
            )
            let now = Date()
            // VESC-Funkmodule (eigenes BLE-Gerät neben/statt Original-Modul) sichtbar machen und merken.
            let vescHint = hint == nil && ext == nil ? VescModuleHint.recognize(rawName) : nil
            if let vescHint {
                recordForeignModuleSighting(peripheral.identifier, name: rawName, rssi: rssiValue, match: vescHint, at: now)
            }
            let mfg = Self.advertisementManufacturerHex(advertisementData)
            let services = Self.advertisementServiceUUIDStrings(advertisementData)
            let tx = Self.advertisementTxPower(advertisementData)
            let connectable = Self.advertisementIsConnectable(advertisementData)
            let serviceData = Self.advertisementServiceDataHex(advertisementData)
            let device = ScannedDevice(
                id: peripheral.identifier,
                name: name,
                cryptoName: rawName,
                rssi: rssiValue,
                peripheral: peripheral,
                looksLikeScooter: byName || byService || hint != nil || ext != nil || vescHint != nil,
                modelLabel: hint?.title ?? ext?.title ?? vescHint.map(VescModuleHint.listLabel),
                modelBadge: hint?.shortBadge ?? ext?.shortBadge ?? (vescHint != nil ? VescModuleHint.listBadge : nil),
                suggestedProfile: hint?.profile,
                lastSeen: now,
                manufacturerDataHex: mfg,
                serviceUUIDs: services,
                txPower: tx,
                isConnectable: connectable,
                serviceDataHexByUUID: serviceData
            )
            let ingested: ScannedDevice
            if let index = devices.firstIndex(where: { $0.id == device.id }) {
                // Badge/Modell beibehalten, sobald einmal erkannt.
                let previous = devices[index]
                let merged = ScannedDevice(
                    id: device.id,
                    name: device.name,
                    cryptoName: device.cryptoName.isEmpty ? previous.cryptoName : device.cryptoName,
                    rssi: device.rssi,
                    peripheral: device.peripheral,
                    looksLikeScooter: device.looksLikeScooter || previous.looksLikeScooter,
                    modelLabel: device.modelLabel ?? previous.modelLabel,
                    modelBadge: device.modelBadge ?? previous.modelBadge,
                    suggestedProfile: device.suggestedProfile ?? previous.suggestedProfile,
                    lastSeen: now,
                    manufacturerDataHex: device.manufacturerDataHex ?? previous.manufacturerDataHex,
                    serviceUUIDs: device.serviceUUIDs.isEmpty ? previous.serviceUUIDs : device.serviceUUIDs,
                    txPower: device.txPower ?? previous.txPower,
                    isConnectable: device.isConnectable ?? previous.isConnectable,
                    serviceDataHexByUUID: {
                        if let sd = device.serviceDataHexByUUID, !sd.isEmpty { return sd }
                        return previous.serviceDataHexByUUID
                    }()
                )
                devices[index] = merged
                ingested = merged
            } else {
                devices.append(device)
                ingested = device
            }
            // Identifikation im Hintergrund der bestehenden Discovery — kein zweiter Scan.
            BLEIdentificationService.shared.ingest(ingested)
            // Sortierschlüssel = ~5‑s‑RSSI-Mittel; Anzeige bleibt das Live-RSSI.
            rssiAverageStore.record(id: ingested.id, rssi: ingested.rssi)
            let rankingItems = devices.map {
                BleScanListStabilizer.Item(
                    id: $0.id,
                    rssi: rssiAverageStore.average(id: $0.id, fallback: $0.rssi),
                    isStale: $0.isStale
                )
            }
            let stabilized = BleScanListStabilizer.reconcile(
                previousOrder: stableScanOrderIds,
                items: rankingItems,
                lastReorderAt: lastStableScanReorderAt
            )
            stableScanOrderIds = stabilized.order
            lastStableScanReorderAt = stabilized.reorderAt
            devices = BleScanListStabilizer.apply(order: stabilized.order, to: devices)
            pruneStaleDevices(maxAge: 14)
            if devices.count > Self.maxTrackedDevices {
                devices = Array(devices.prefix(Self.maxTrackedDevices))
                stableScanOrderIds = devices.map(\.id)
                rssiAverageStore.prune(keeping: Set(devices.map(\.id)))
            }
            if phase == .scanning {
                let visible = showOnlyLikelyScooters
                    ? devices.filter(\.looksLikeScooter).count
                    : devices.count
                statusMessage = "\(visible) Gerät\(visible == 1 ? "" : "e") · Signal live"
            }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        Task { @MainActor in
            statusMessage = "Suche Diagnose-Services…"
            // Alle Services: Max G3 nutzt Nordic-UART; Filter auf bekannte UUIDs kann fehlschlagen.
            peripheral.discoverServices(nil)
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        Task { @MainActor in
            connectContinuation?.resume(throwing: error ?? BleError.notConnected)
            connectContinuation = nil
            fail(error?.localizedDescription ?? "Verbindung fehlgeschlagen")
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        Task { @MainActor in
            // Pending Continuations fortsetzen — sonst hängt der Handshake ewig.
            if let pending = pendingContinuation {
                pendingContinuation = nil
                pending.resume(throwing: BleError.notConnected)
            }
            if let connect = connectContinuation {
                connectContinuation = nil
                connect.resume(throwing: BleError.notConnected)
            }
            finishNotifyReady()

            if expectDisconnect {
                expectDisconnect = false
                resetSession()
                return
            }

            let wasActive = phase != .idle && phase != .done && phase != .failed && phase != .scanning
            resetSession()
            if wasActive {
                fail(
                    "Scooter hat die Verbindung getrennt"
                        + (error.map { " (\($0.localizedDescription))" } ?? "")
                        + ". Scooter an lassen, nah dran bleiben und erneut verbinden."
                )
            }
        }
    }
}

// MARK: - CBPeripheralDelegate

extension BleClient: CBPeripheralDelegate {
    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        Task { @MainActor in
            if let error {
                connectContinuation?.resume(throwing: error)
                connectContinuation = nil
                fail(error.localizedDescription)
                return
            }

            let services = peripheral.services ?? []
            discoveredServiceSummary = services.map { $0.uuid.uuidString.lowercased() }.joined(separator: ", ")

            let ninebot = services.first(where: { $0.uuid == NbUUID.service })
            // Exakt Nordic-UART; nicht die Ninebot-Custom-UUID (ebenfalls 6e400001-…).
            let nordic = services.first(where: { $0.uuid == XiaomiUUID.service })
                ?? services.first(where: {
                    let u = $0.uuid.uuidString.lowercased()
                    return u.hasPrefix("6e400001-b5a3")
                })

            guard ninebot != nil || nordic != nil else {
                connectContinuation?.resume(throwing: BleError.notConnected)
                connectContinuation = nil
                fail(
                    "Kein UART-Service gefunden"
                        + (discoveredServiceSummary.isEmpty ? "" : ": \(discoveredServiceSummary)")
                )
                return
            }

            pendingCharDiscoveries = 0
            if let ninebot {
                pendingCharDiscoveries += 1
                // Alle Characteristics — Notify kann 003 oder 004 sein.
                peripheral.discoverCharacteristics(nil, for: ninebot)
            }
            if let nordic {
                pendingCharDiscoveries += 1
                peripheral.discoverCharacteristics(nil, for: nordic)
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        Task { @MainActor in
            if let error {
                connectContinuation?.resume(throwing: error)
                connectContinuation = nil
                fail(error.localizedDescription)
                return
            }

            if service.uuid == NbUUID.service {
                for char in service.characteristics ?? [] {
                    if char.uuid == NbUUID.write || char.properties.contains(.write) || char.properties.contains(.writeWithoutResponse) {
                        if ninebotWrite == nil || char.uuid == NbUUID.write { ninebotWrite = char }
                    }
                    if char.uuid == NbUUID.notify || char.uuid == NbUUID.notifyAlt || char.properties.contains(.notify) {
                        if ninebotNotify == nil
                            || char.uuid == NbUUID.notify
                            || char.uuid == NbUUID.notifyAlt {
                            ninebotNotify = char
                        }
                    }
                }
                if let ninebotNotify {
                    peripheral.setNotifyValue(true, for: ninebotNotify)
                }
            } else if service.uuid == XiaomiUUID.service
                        || service.uuid.uuidString.lowercased().hasPrefix("6e400001-b5a3") {
                for char in service.characteristics ?? [] {
                    let u = char.uuid.uuidString.lowercased()
                    if char.uuid == XiaomiUUID.write || u.contains("6e400002")
                        || char.properties.contains(.writeWithoutResponse)
                        || char.properties.contains(.write) {
                        if xiaomiWrite == nil || char.uuid == XiaomiUUID.write || u.contains("6e400002") {
                            xiaomiWrite = char
                        }
                    }
                    if char.uuid == XiaomiUUID.notify || u.contains("6e400003") || u.contains("6e400004")
                        || char.properties.contains(.notify) {
                        if xiaomiNotify == nil || char.uuid == XiaomiUUID.notify || u.contains("6e400003") {
                            xiaomiNotify = char
                        }
                    }
                }
                if let xiaomiNotify {
                    peripheral.setNotifyValue(true, for: xiaomiNotify)
                }
            }

            pendingCharDiscoveries = max(0, pendingCharDiscoveries - 1)
            guard pendingCharDiscoveries == 0 else { return }

            guard hasNinebotPipe || hasXiaomiPipe else {
                connectContinuation?.resume(throwing: BleError.notConnected)
                connectContinuation = nil
                fail("UART-Characteristics unvollständig")
                return
            }

            // Noch keinen Stack aktivieren — das macht die Erkennung.
            var parts: [String] = []
            if hasNinebotPipe { parts.append("Ninebot") }
            if hasXiaomiPipe { parts.append("Xiaomi-NUS") }
            statusMessage = "Verbunden (\(parts.joined(separator: " + ")))"
            connectContinuation?.resume()
            connectContinuation = nil
        }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateNotificationStateFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        Task { @MainActor in
            if let error {
                // Notify-Fehler nicht hart abbrechen — Timeout in prepareNotifyChannel greift.
                statusMessage = "Notify: \(error.localizedDescription)"
            }
            noteNotifyStateUpdated(enabled: characteristic.isNotifying)
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        Task { @MainActor in
            if vescProbeActive, characteristic.uuid == XiaomiUUID.notify || characteristic === xiaomiNotify {
                for frame in vescAssembler.append(data) { deliverFrame(frame) }
                return
            }
            if characteristic.uuid == XiaomiUUID.notify
                || characteristic === xiaomiNotify
                || (enc2PipeIsNordic && characteristic === notifyChar) {
                // Nordic-UART kann Xiaomi-Klartext ODER Ninebot-Enc2 (Kompatibilität) tragen.
                if activeStack == .ninebotEnc2, enc2PipeIsNordic {
                    let frames = assembler.append(data)
                    for frame in frames { deliverFrame(frame) }
                } else {
                    let frames = xiaomiAssembler.append(data)
                    guard activeStack == .xiaomiPlain || activeStack == .xiaomiEncrypted else { return }
                    for frame in frames { deliverFrame(frame) }
                }
            } else if characteristic.uuid == NbUUID.notify
                        || characteristic.uuid == NbUUID.notifyAlt
                        || characteristic === ninebotNotify {
                let frames = assembler.append(data)
                guard activeStack == .ninebotEnc2, !enc2PipeIsNordic else { return }
                for frame in frames {
                    deliverFrame(frame)
                }
            }
        }
    }
}
