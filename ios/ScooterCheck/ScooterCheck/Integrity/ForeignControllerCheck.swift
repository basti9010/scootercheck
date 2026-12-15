import Foundation

// MARK: - Fremd-Controller (VESC) erkennen

/// VESC-Paketformat nach der offenen VESC-Firmware (vedderb/bldc, GPL):
/// `0x02 <len u8> <payload> <crc16 hi> <crc16 lo> 0x03` (bei > 255 Byte `0x03 <len u16>`).
/// CRC-16/XMODEM (Polynom 0x1021, Start 0) über die Nutzdaten.
///
/// ScooterCheck sendet ausschließlich `COMM_FW_VERSION` (Befehl 0). Das ist eine reine
/// Versionsabfrage, sie ändert nichts am Controller. Keine Schreib- oder Steuerbefehle.
enum VescProtocol {
    /// `reading.bleStack` für eine Auslese, bei der nur VESC geantwortet hat.
    static let bleStackId = "vesc"
    static let commFwVersion: UInt8 = 0x00
    static let startShort: UInt8 = 0x02
    static let startLong: UInt8 = 0x03
    static let stop: UInt8 = 0x03

    static func crc16(_ data: Data) -> UInt16 {
        var crc: UInt16 = 0
        for byte in data {
            crc ^= UInt16(byte) << 8
            for _ in 0..<8 {
                crc = (crc & 0x8000) != 0 ? (crc << 1) ^ 0x1021 : crc << 1
            }
        }
        return crc
    }

    static func packet(payload: Data) -> Data {
        var out = Data()
        if payload.count <= 255 {
            out.append(startShort)
            out.append(UInt8(payload.count))
        } else {
            out.append(startLong)
            out.append(UInt8((payload.count >> 8) & 0xFF))
            out.append(UInt8(payload.count & 0xFF))
        }
        out.append(payload)
        let crc = crc16(payload)
        out.append(UInt8(crc >> 8))
        out.append(UInt8(crc & 0xFF))
        out.append(stop)
        return out
    }

    /// Die einzige Anfrage, die ScooterCheck an einen VESC sendet.
    static func firmwareVersionRequest() -> Data {
        packet(payload: Data([commFwVersion]))
    }

    /// Nutzdaten eines vollständigen Pakets, wenn Rahmen und CRC stimmen.
    static func payload(ofFrame frame: Data) -> Data? {
        let bytes = [UInt8](frame)
        guard let first = bytes.first else { return nil }
        let headerLen: Int
        let len: Int
        if first == startShort, bytes.count >= 2 {
            headerLen = 2
            len = Int(bytes[1])
        } else if first == startLong, bytes.count >= 3 {
            headerLen = 3
            len = Int(bytes[1]) << 8 | Int(bytes[2])
        } else {
            return nil
        }
        guard len > 0, bytes.count == headerLen + len + 3, bytes.last == stop else { return nil }
        let payload = Data(bytes[headerLen..<(headerLen + len)])
        let crc = UInt16(bytes[headerLen + len]) << 8 | UInt16(bytes[headerLen + len + 1])
        return crc16(payload) == crc ? payload : nil
    }

    /// Antwort auf `COMM_FW_VERSION` (Aufbau wie `commands.c` der VESC-Firmware).
    /// Ältere Firmwares senden nur einen Teil der Felder; alles nach dem Hardware-Namen ist optional.
    static func parseFirmwareVersion(_ payload: Data) -> VescFirmwareInfo? {
        let b = [UInt8](payload)
        guard b.count >= 3, b[0] == commFwVersion else { return nil }
        let major = Int(b[1])
        let minor = Int(b[2])
        var i = 3
        func cString() -> String? {
            guard i < b.count, let end = b[i...].firstIndex(of: 0) else { return nil }
            let s = String(decoding: b[i..<end], as: UTF8.self)
            i = end + 1
            return s
        }
        guard let hwName = cString() else { return nil }
        // Plausibilität: Hardware-Name ist druckbares ASCII, sonst eher Zufallsdaten.
        guard hwName.count <= 40, hwName.unicodeScalars.allSatisfy({ $0.value >= 0x20 && $0.value < 0x7F }) else {
            return nil
        }
        var uuidHex: String?
        if i + 12 <= b.count {
            uuidHex = b[i..<(i + 12)].map { String(format: "%02X", $0) }.joined()
            i += 12
        }
        func byte() -> Int? {
            guard i < b.count else { return nil }
            defer { i += 1 }
            return Int(b[i])
        }
        _ = byte() // pairing_done
        let testVersion = byte()
        let hwType = byte()
        _ = byte() // custom config count
        _ = byte() // phase filters
        _ = byte() // QML HW
        _ = byte() // QML App
        _ = byte() // NRF flags
        let fwName = cString().flatMap { $0.isEmpty ? nil : $0 }
        return VescFirmwareInfo(
            major: major,
            minor: minor,
            hardwareName: hwName,
            uuidHex: uuidHex,
            testVersion: testVersion,
            hardwareType: hwType,
            firmwareName: fwName,
            rawHex: payload.map { String(format: "%02X", $0) }.joined(separator: " ")
        )
    }
}

/// Setzt VESC-Pakete aus BLE-Notify-Stücken zusammen (Nordic UART, 20-Byte-Häppchen).
final class VescFrameAssembler {
    private var buffer = Data()
    private static let maxBuffer = 1024

    func reset() { buffer.removeAll(keepingCapacity: true) }

    func append(_ chunk: Data) -> [Data] {
        buffer.append(chunk)
        if buffer.count > Self.maxBuffer { buffer.removeFirst(buffer.count - Self.maxBuffer) }
        var frames: [Data] = []
        while let first = buffer.first {
            guard first == VescProtocol.startShort || first == VescProtocol.startLong else {
                buffer.removeFirst()
                continue
            }
            let headerLen = first == VescProtocol.startShort ? 2 : 3
            guard buffer.count >= headerLen else { break }
            let b0 = buffer.startIndex
            let len = first == VescProtocol.startShort
                ? Int(buffer[b0 + 1])
                : Int(buffer[b0 + 1]) << 8 | Int(buffer[b0 + 2])
            let total = headerLen + len + 3
            guard len > 0, len <= 512 else {
                buffer.removeFirst()
                continue
            }
            guard buffer.count >= total else { break }
            let candidate = Data(buffer.prefix(total))
            if VescProtocol.payload(ofFrame: candidate) != nil {
                frames.append(candidate)
                buffer.removeFirst(total)
            } else {
                // Kein gültiges Paket an dieser Stelle: ein Byte weiter suchen.
                buffer.removeFirst()
            }
        }
        return frames
    }
}

// MARK: - Modelle (Teil von IntegrityReading, landet im JSON-Bericht)

struct VescFirmwareInfo: Codable, Hashable, Sendable {
    let major: Int
    let minor: Int
    let hardwareName: String
    let uuidHex: String?
    let testVersion: Int?
    /// 0 = VESC-Motorcontroller, 1 = VESC-BMS, 2 = Zusatzmodul (z. B. VESC Express).
    let hardwareType: Int?
    let firmwareName: String?
    let rawHex: String

    var versionLabel: String {
        var v = "\(major).\(String(format: "%02d", minor))"
        if let t = testVersion, t > 0 { v += " (Test \(t))" }
        return v
    }

    var hardwareTypeLabel: String {
        switch hardwareType {
        case 0: return "Motorcontroller"
        case 1: return "Akku-Management (BMS)"
        case 2: return "Zusatzmodul"
        default: return "unbekannt"
        }
    }
}

/// Ein Bluetooth-Gerät in der Nähe, das nach Name zu einem VESC-Funkmodul passt.
struct NearbyForeignModule: Codable, Hashable, Sendable {
    let name: String
    /// Kurz-ID (lokale iOS-Peripheral-UUID, erste 8 Zeichen) — keine MAC-Adresse.
    let idShort: String
    let bestRssi: Int
    let lastSeen: Date
    let match: VescModuleHint.Match
}

struct ForeignControllerSnapshot: Codable, Hashable, Sendable {
    /// Antwort des verbundenen Geräts auf die VESC-Versionsabfrage.
    var vescFirmware: VescFirmwareInfo?
    /// VESC-typische Bluetooth-Module, die während der Gerätesuche nah gesehen wurden.
    var nearbyModules: [NearbyForeignModule] = []

    var isEmpty: Bool { vescFirmware == nil && nearbyModules.isEmpty }
}

// MARK: - Namens-Heuristik für die Gerätesuche

enum VescModuleHint {
    enum Match: String, Codable, Hashable, Sendable {
        /// Name enthält „VESC“ (Standardnamen „VESC BLE UART“, „VESC BUILTIN BLE“ der offenen nRF-Firmware).
        case vescName
        /// Händlername, der VESC-Hardware verkauft. Schwächer: diese Firmen bauen auch anderes.
        case vescVendor
    }

    static let vendorTokens = ["FLIPSKY", "SPINTEND", "MAKERBASE", "TRAMPA"]

    static func recognize(_ name: String?) -> Match? {
        guard let raw = name?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        let upper = raw.uppercased()
        if upper.contains("VESC") { return .vescName }
        if vendorTokens.contains(where: { upper.contains($0) }) { return .vescVendor }
        return nil
    }

    static func listLabel(_ match: Match) -> String {
        switch match {
        case .vescName: return "Mögliches VESC-Bluetooth-Modul"
        case .vescVendor: return "Bluetooth-Modul eines VESC-Herstellers"
        }
    }

    static let listBadge = "VESC?"
}

// MARK: - Zuordnung „Modul gehört vermutlich zum geprüften Roller“

enum ForeignModuleAssociation {
    /// Ab dieser Signalstärke gilt ein Modul als „unmittelbar beim Roller“ (Handy steht am Roller).
    static let nearRssi = -75
    /// So lange vor der Auslese darf die Sichtung zurückliegen.
    static let maxAge: TimeInterval = 180

    static func nearbyModules(
        from sightings: [NearbyForeignModule],
        excludingIdShort: String?,
        now: Date = Date()
    ) -> [NearbyForeignModule] {
        sightings
            .filter { $0.idShort != excludingIdShort }
            .filter { $0.bestRssi >= nearRssi && now.timeIntervalSince($0.lastSeen) <= maxAge }
            .sorted { $0.bestRssi > $1.bestRssi }
    }
}

// MARK: - Bewertung und Bericht

enum ForeignControllerCheck {
    static let vescFactId = "foreign.vesc"
    static let nearbyFactId = "foreign.nearby"
    /// Marker im EvidenceEngine (zählt zum Gesamturteil).
    static let evidenceMarker = "foreign.controller"

    static func buildFacts(reading: IntegrityReading) -> [MeasuredFact] {
        guard let snap = reading.foreignController, !snap.isEmpty else { return [] }
        var facts: [MeasuredFact] = []
        if let fw = snap.vescFirmware {
            facts.append(MeasuredFact(
                id: vescFactId,
                group: .boards,
                title: "Fremd-Controller erkannt (VESC)",
                auslesewert: "VESC-Firmware \(fw.versionLabel) · Hardware „\(fw.hardwareName)“ · \(fw.hardwareTypeLabel)",
                sollwert: "Original-Steuergerät des Herstellers",
                status: .erheblichAbweichend,
                bewertung: "Starkes Indiz für einen umgebauten Antrieb",
                erlaeuterung: """
                Das verbundene Bluetooth-Gerät antwortet auf die offen dokumentierte VESC-Versionsabfrage \
                und nicht auf Anfragen im Ninebot- oder Xiaomi-Protokoll. VESC ist ein frei programmierbarer \
                Motorcontroller, Tempo und Leistung sind dort frei einstellbar. Indiz, kein Beweis: Ob der \
                Controller in diesem Roller verbaut ist, bitte am Fahrzeug prüfen (Kabel, Gehäuse, zusätzliches Modul).
                """,
                raw: fw.rawHex,
                evidenceClass: .starkerHinweis,
                sourceBoard: "VESC",
                sourceRegister: "COMM_FW_VERSION"
            ))
        }
        if !snap.nearbyModules.isEmpty {
            let list = snap.nearbyModules.prefix(3).map { "„\($0.name)“ (\($0.bestRssi) dBm)" }.joined(separator: ", ")
            let strong = snap.nearbyModules.contains { $0.match == .vescName }
            facts.append(MeasuredFact(
                id: nearbyFactId,
                group: .boards,
                title: "Zusätzliches Bluetooth-Modul in der Nähe",
                auslesewert: list,
                sollwert: "Kein zusätzliches Funkmodul",
                status: .abweichend,
                bewertung: strong
                    ? "Indiz: VESC-typisches Bluetooth-Modul direkt beim Roller"
                    : "Schwaches Indiz: Modul eines VESC-Herstellers direkt beim Roller",
                erlaeuterung: """
                Bei der Gerätesuche war ein weiteres Bluetooth-Gerät mit VESC-typischem Namen sehr nah. \
                VESC-Controller werden oft über ein eigenes Funkmodul angebunden, neben oder statt des \
                Original-Moduls. Es kann aber auch zu einem anderen Fahrzeug in der Nähe gehören (z. B. E-Skateboard). \
                Zur Klärung das Modul in der Geräteliste antippen und prüfen: Antwortet es als VESC, wird das im Bericht vermerkt.
                """,
                evidenceClass: .abweichung
            ))
        }
        return facts
    }

    /// Nur die bestätigte VESC-Antwort zählt zum Gesamturteil. Ein Modul in der Nähe bleibt
    /// im Bericht, bewegt das Urteil aber nicht (kann zu einem anderen Fahrzeug gehören).
    static func evidenceFacts(reading: IntegrityReading) -> [EvidenceFact] {
        guard let fw = reading.foreignController?.vescFirmware else { return [] }
        return [EvidenceFact(
            markerID: evidenceMarker,
            title: "Fremd-Controller (VESC)",
            source: "BLE",
            register: "COMM_FW_VERSION",
            rawValue: fw.rawHex,
            interpretedValue: "VESC \(fw.versionLabel), Hardware \(fw.hardwareName)",
            expectedValue: "Original-Steuergerät",
            persistence: .persistent,
            resetResistant: true,
            confidence: 0.85,
            knowledgeSource: .manufacturer,
            knownModMatchId: "foreign.vesc.reply",
            knownStockMatch: false
        )]
    }

    static func reportGroup(result: IntegrityResult) -> ProtocolReportDocument.TechnicalGroup? {
        guard let snap = result.reading.foreignController, !snap.isEmpty else { return nil }
        var rows: [ProtocolReportDocument.KeyValue] = []
        if let fw = snap.vescFirmware {
            rows.append(.init(key: "VESC-Firmware", value: fw.versionLabel, kind: "measured"))
            rows.append(.init(key: "VESC-Hardware", value: fw.hardwareName, kind: "measured"))
            rows.append(.init(key: "Gerätetyp", value: fw.hardwareTypeLabel, kind: "measured"))
            if let name = fw.firmwareName {
                rows.append(.init(key: "Firmware-Name", value: name, kind: "measured"))
            }
            if let uuid = fw.uuidHex {
                rows.append(.init(key: "Controller-ID", value: uuid, kind: "measured"))
            }
            rows.append(.init(key: "Einordnung", value: "Fremd-Controller erkannt (Indiz, kein Beweis)", kind: "interpreted"))
        }
        for module in snap.nearbyModules.prefix(3) {
            rows.append(.init(
                key: "Modul in der Nähe",
                value: "\(module.name) · \(module.bestRssi) dBm · ID \(module.idShort)",
                kind: "measured"
            ))
        }
        return ProtocolReportDocument.TechnicalGroup(title: "Fremd-Controller und Zusatzmodule", rows: rows)
    }
}
