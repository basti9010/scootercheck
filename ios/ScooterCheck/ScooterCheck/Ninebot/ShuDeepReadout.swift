import Foundation

/// Read-only Erweiterungsauslese (SHU-Parität): SHFW-Marker, UIDs, Security-Flags, Zellen.
/// Kein Flash, kein AirLock-Pairing, keine Register-Writes.
struct DeepStatusSnapshot: Codable, Hashable, Sendable {
    /// `vcu_rand` / SHFW-Probe: erkanntes Custom-FW-Marker.
    var shfwDetected: Bool?
    /// Rohmarker (z. B. `cfw.sh` oder Hex von rRand).
    var shfwMarker: String?
    /// Antwort auf SHFW-Cmd 0x31 (ohne Payload-Interpretation).
    var shfwCommandResponded: Bool?
    /// VCU CPU-ID (Reg 0xDA), Hex.
    var deviceUidHex: String?
    /// MCU CPU-ID (Reg 0xC0), Hex — falls vorhanden.
    var mcuUidHex: String?
    /// BLE AirLock `getConnectMode` (Cmd 0x6F / Idx 0x0D), roh.
    var airLockConnectMode: UInt16?
    /// BLE AirLock `rssiGet` (Cmd 0x6F / Idx 0x05), roh.
    var airLockRssiRaw: Int16?
    /// VCU `rPwd` (0x61) hat Daten geliefert → Code-Lock konfiguriert/antwortet.
    var scooterLockRegisterPresent: Bool?
    var funBool: UInt16?
    var funBool2: UInt16?
    var funBool3: UInt16?
    var funBool4: UInt16?
    var encryptionFlag: UInt16?
    /// BMS Zellen-mV (Reg 0xA0), soweit lesbar.
    var cellMillivolts: [Int]?
    var notes: [String] = []

    var hasAnyValue: Bool {
        shfwDetected != nil
            || shfwCommandResponded == true
            || deviceUidHex != nil
            || mcuUidHex != nil
            || airLockConnectMode != nil
            || airLockRssiRaw != nil
            || scooterLockRegisterPresent == true
            || funBool != nil
            || encryptionFlag != nil
            || !(cellMillivolts ?? []).isEmpty
    }

    var summaryLines: [String] {
        var lines: [String] = []
        if let shfwDetected {
            lines.append(shfwDetected ? "SHFW/CFW-Marker: ja (\(shfwMarker ?? "cfw"))" : "SHFW/CFW-Marker: nein")
        }
        if shfwCommandResponded == true {
            lines.append("SHFW-Cmd 0x31: Antwort")
        }
        if let uid = deviceUidHex, !uid.isEmpty {
            lines.append("VCU-UID: \(uid)")
        }
        if let uid = mcuUidHex, !uid.isEmpty {
            lines.append("MCU-UID: \(uid)")
        }
        if let mode = airLockConnectMode {
            lines.append(String(format: "AirLock-ConnectMode: 0x%04X", mode))
        }
        if let rssi = airLockRssiRaw {
            lines.append("AirLock-RSSI-Roh: \(rssi)")
        }
        if scooterLockRegisterPresent == true {
            lines.append("Scooter-Lock-Register (0x61): antwortet")
        }
        if let flag = encryptionFlag {
            lines.append(String(format: "EncryptionFlag: 0x%04X", flag))
        }
        if let cells = cellMillivolts, !cells.isEmpty {
            let preview = cells.prefix(4).map(String.init).joined(separator: "/")
            lines.append("BMS-Zellen (\(cells.count)): \(preview)… mV")
        }
        lines.append(contentsOf: notes)
        return lines
    }
}

enum ShuDeepReadout {
    /// VCU rRand — SHU: `vcu_rand == "cfw.sh" || hex == FFFFFFFFFFFF`.
    static let vcuRandRegister: UInt8 = 0xE4
    static let vcuCpuIdRegister: UInt8 = 0xDA
    static let mcuCpuIdRegister: UInt8 = 0xC0
    static let vcuPwdRegister: UInt8 = 0x61
    static let vcuFunBool4Register: UInt8 = 0x2F
    static let vcuEncryptionFlagRegister: UInt8 = 0xE8
    static let bmsCellVolRegister: UInt8 = 0xA0

    /// BLE-Service-Cmd (AirLock/FindMy-Familie) laut Segway-Config.
    static let bleServiceCmd: UInt8 = 0x6F
    static let bleGetConnectModeIndex: UInt8 = 0x0D
    static let bleRssiGetIndex: UInt8 = 0x05

    /// SHFW Overlay-Commands (SHU Utility).
    static let shfwReadCmd: UInt8 = 0x31

    static func interpretVcuRand(_ data: Data) -> (detected: Bool, marker: String) {
        let ascii = String(bytes: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\0", with: "") ?? ""
        let hex = data.map { String(format: "%02X", $0) }.joined()
        let marker = ascii.isEmpty ? hex : ascii
        let isCfw = ascii.lowercased().contains("cfw.sh")
            || hex.uppercased() == String(repeating: "FF", count: max(data.count, 1))
            || hex.uppercased().hasPrefix("FFFFFFFFFFFF")
        return (isCfw, marker)
    }

    static func parseCellMillivolts(_ data: Data) -> [Int] {
        guard data.count >= 2 else { return [] }
        var out: [Int] = []
        var i = 0
        while i + 1 < data.count {
            let mv = Int(data[i]) | (Int(data[i + 1]) << 8)
            // Plausible Li-Ion cell window
            if mv >= 2000, mv <= 4500 {
                out.append(mv)
            }
            i += 2
            if out.count >= 16 { break }
        }
        return out
    }
}

extension Nb {
    /// Beliebiger Enc2-Frame (z. B. SHFW 0x31 oder BLE-Service 0x6F) — nur Lesepfade.
    static func rawCommand(
        board: Board,
        cmd: UInt8,
        index: UInt8,
        data: Data = Data(),
        gen: ProtocolGen = .gen2
    ) -> Data {
        var out = Data()
        out.append(sync1)
        out.append(sync2(for: gen))
        out.append(UInt8(data.count))
        out.append(btId)
        out.append(board.rawValue)
        out.append(cmd)
        out.append(index)
        out.append(data)
        return out
    }
}
