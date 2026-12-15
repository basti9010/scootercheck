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
    /// VCU/CTRL CPU-ID, Hex.
    var deviceUidHex: String?
    /// MCU CPU-ID, Hex — falls vorhanden (x3-Boards).
    var mcuUidHex: String?
    /// BLE AirLock `getConnectMode` (Cmd 0x6F/0x6E), roh.
    var airLockConnectMode: UInt16?
    /// BLE AirLock `rssiGet`, roh.
    var airLockRssiRaw: Int16?
    /// Lock-/Pwd-Register hat Daten geliefert.
    var scooterLockRegisterPresent: Bool?
    var funBool: UInt16?
    var funBool2: UInt16?
    var funBool3: UInt16?
    var funBool4: UInt16?
    var encryptionFlag: UInt16?
    /// BMS Zellen-mV, soweit lesbar.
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
            lines.append("CTRL/VCU-UID: \(uid)")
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
            lines.append("Scooter-Lock-Register: antwortet")
        }
        if let flag = encryptionFlag {
            lines.append(String(format: "EncryptionFlag: 0x%04X", flag))
        }
        if let fun = funBool {
            lines.append(String(format: "FunBool: 0x%04X", fun))
        }
        if let cells = cellMillivolts, !cells.isEmpty {
            let preview = cells.prefix(4).map(String.init).joined(separator: "/")
            lines.append("BMS-Zellen (\(cells.count)): \(preview)… mV")
        }
        lines.append(contentsOf: notes)
        return lines
    }
}

/// Familien-spezifische Deep-Probe-Offsets (SHU / NootNooot).
struct ShuDeepLayout: Sendable {
    var ctrlBoard: Nb.Board
    var bmsBoard: Nb.Board
    var mcuUidBoard: Nb.Board?
    var randRegister: UInt8
    var cpuIdRegister: UInt8
    var mcuCpuIdRegister: UInt8?
    var pwdRegister: UInt8?
    var funBoolRegister: UInt8?
    var funBool2Register: UInt8?
    var funBool3Register: UInt8?
    var funBool4Register: UInt8?
    var encryptionFlagRegister: UInt8?
    var cellRegister: UInt8?
    var cellReadLen: Int
    /// AirLock BLE-Cmd (G3/x3: 0x6F, Max G2: 0x6E).
    var airLockCmd: UInt8
    var tryShfwCommand: Bool

    static func forProfile(_ profile: ScooterProfile) -> ShuDeepLayout {
        if profile.usesG3RegisterMap {
            return ShuDeepLayout(
                ctrlBoard: .vcuG3,
                bmsBoard: .bmsG3,
                mcuUidBoard: .mcuG3,
                randRegister: 0xE4,
                cpuIdRegister: 0xDA,
                mcuCpuIdRegister: 0xC0,
                pwdRegister: 0x61,
                funBoolRegister: Nb.G3Register.funBool,
                funBool2Register: Nb.G3Register.funBool2,
                funBool3Register: Nb.G3Register.funBool3,
                funBool4Register: 0x2F,
                encryptionFlagRegister: Nb.G3Register.encryptionFlag,
                cellRegister: 0xA0,
                cellReadLen: 26,
                airLockCmd: 0x6F,
                tryShfwCommand: true
            )
        }
        if profile.usesG2RegisterMap {
            return ShuDeepLayout(
                ctrlBoard: .mcu,
                bmsBoard: .bms,
                mcuUidBoard: nil,
                randRegister: Nb.G2Register.randMarker,
                cpuIdRegister: Nb.G2Register.cpuId,
                mcuCpuIdRegister: nil,
                pwdRegister: Nb.G2Register.blePwd,
                funBoolRegister: Nb.G2Register.funBool,
                funBool2Register: nil,
                funBool3Register: nil,
                funBool4Register: nil,
                encryptionFlagRegister: Nb.G2Register.encryptionFlag,
                cellRegister: Nb.G2Register.bmsCellVol,
                cellReadLen: 20,
                airLockCmd: Nb.G2Register.bleAirLockCmd,
                tryShfwCommand: true
            )
        }
        if profile.usesDRegisterMap {
            return ShuDeepLayout(
                ctrlBoard: .mcu,
                bmsBoard: .bms,
                mcuUidBoard: nil,
                randRegister: Nb.DRegister.randMarker,
                cpuIdRegister: Nb.DRegister.cpuId,
                mcuCpuIdRegister: nil,
                pwdRegister: nil,
                funBoolRegister: Nb.DRegister.funBool,
                funBool2Register: nil,
                funBool3Register: nil,
                funBool4Register: nil,
                encryptionFlagRegister: nil,
                cellRegister: Nb.G2Register.bmsCellVol,
                cellReadLen: 20,
                airLockCmd: Nb.G2Register.bleAirLockCmd,
                tryShfwCommand: true
            )
        }
        // Legacy Enc2 / Proto2-Fallback: CTRL + DIS-Offsets best-effort.
        return ShuDeepLayout(
            ctrlBoard: .mcu,
            bmsBoard: .bms,
            mcuUidBoard: nil,
            randRegister: 0xE4,
            cpuIdRegister: 0xDA,
            mcuCpuIdRegister: nil,
            pwdRegister: 0x1D,
            funBoolRegister: 0x7D,
            funBool2Register: nil,
            funBool3Register: nil,
            funBool4Register: nil,
            encryptionFlagRegister: 0x91,
            cellRegister: 0x40,
            cellReadLen: 20,
            airLockCmd: 0x6E,
            tryShfwCommand: true
        )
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

    /// BLE-Service-Cmd (AirLock/FindMy-Familie) laut Segway-Config (x3).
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

    /// Register-Suche (read-only) über einen Board-Bereich: 16 Register (32 Bytes) je Anfrage.
    static let scanChunkRegisters: Int = 16
    /// Von oben nach unten: Random-/UID-Felder liegen im oberen Bereich und werden so zuerst gelesen.
    static let scanStartRegisters: [UInt8] = stride(from: 0xF0, through: 0x00, by: -16).map { UInt8($0) }

    /// Sucht die SHFW-Kennung „cfw.sh“ in zusammenhängend gelesenen Registerblöcken.
    /// SHU zeigt das Random-Register je Board; bei x3 (G3/F3/ZT3) steht die Kennung oft nur auf der MCU.
    /// - Returns: Registerindex (16-Bit-Wort), an dem die Kennung beginnt.
    static func findCfwMarker(in blocks: [(start: UInt8, data: Data)]) -> UInt8? {
        let needle = Array("cfw.sh".utf8)
        for block in blocks {
            let bytes = Array(block.data)
            guard bytes.count >= needle.count else { continue }
            for offset in 0...(bytes.count - needle.count) where Array(bytes[offset..<(offset + needle.count)]) == needle {
                let reg = Int(block.start) + offset / 2
                return UInt8(clamping: reg)
            }
        }
        return nil
    }

    /// Gespeicherte Form der Fundstelle, z. B. „cfw.sh (Board 0x16, Reg 0xC7)“.
    static func cfwMarker(board: UInt8, register: UInt8) -> String {
        String(format: "cfw.sh (Board 0x%02X, Reg 0x%02X)", board, register)
    }

    /// Lesbarer Text zur Fundstelle für Bericht/App. Versteht auch die alte Form „cfw.sh (VCU 0xC7)“
    /// aus Build ≤ 914, die die Adresse 0x16 fälschlich als VCU-Register ausgab.
    static func describeCfwMarker(_ marker: String) -> String {
        let lower = marker.lowercased()
        guard lower.contains("cfw.sh") else { return "„\(marker)“" }
        func hex(after token: String) -> String? {
            guard let r = marker.range(of: token) else { return nil }
            let tail = marker[r.upperBound...]
            guard let end = tail.firstIndex(where: { !($0.isHexDigit || $0 == "x") }) else { return String(tail) }
            return String(tail[..<end])
        }
        var where_: String?
        if let board = hex(after: "Board "), let reg = hex(after: "Reg ") {
            where_ = "gelesen über Adresse \(board), Register \(reg)"
        } else if let reg = hex(after: "VCU ") {
            where_ = "gelesen über Adresse 0x16, Register \(reg)"
        } else if let reg = hex(after: "MCU ") {
            where_ = "gelesen über Adresse 0x02, Register \(reg)"
        }
        let base = "ScooterHacking-Firmware-Kennung „cfw.sh“"
        guard let where_ else { return base }
        return "\(base) (\(where_); SHU zeigt sie im Random-Register der MCU)"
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
