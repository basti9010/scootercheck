import Foundation

// MARK: - Register value scaling (used by decode)

enum RegisterScale {
    /// 0.1 km/h units → km/h
    static func kmh(_ raw: UInt16) -> Double {
        Double(raw) / 10.0
    }

    /// Whole km/h (speed limit register).
    static func kmhWhole(_ raw: UInt16) -> Double {
        Double(raw)
    }

    /// Max G3 gespeicherte Speed-Register (MaxSpeed / ED-Max u. ä.).
    /// Beobachtet: `0x2D00` → 45 km/h, `0x1616` → 22 km/h, `0x140F` → 20 km/h (High-Byte = km/h).
    /// Fallback: ganze Zahl oder 0.1-km/h-Skalierung.
    static func g3StoredSpeedKmh(_ raw: UInt16) -> Double? {
        let hi = Int((raw >> 8) & 0xFF)
        let lo = Int(raw & 0xFF)
        if hi >= 5, hi <= 80 {
            // Low-Byte: 0, gleich hi, oder Padding/Bruch — km/h sitzt im High-Byte.
            return Double(hi)
        }
        if raw > 0, raw <= 120 {
            return Double(raw)
        }
        let tenths = Double(raw) / 10.0
        if tenths >= 5, tenths <= 80 {
            return tenths
        }
        return nil
    }

    /// Trip-Spitze (rSigMaxSpeed): klassisch ×0.1 km/h; G3 oft High-Byte oder ganze km/h.
    /// Wichtig: Rohwerte wie `25`/`45` nicht als 2.5/4.5 km/h lesen (Ganzzahl-km/h bzw. G3).
    /// Packed High-Byte nur wenn Low-Byte 0, ≈ High (|Δ|≤5), oder Padding — sonst kein stilles 0x4336→67.
    static func tripPeakKmh(_ raw: UInt16) -> Double? {
        guard raw > 0 else { return nil }
        let hi = Int((raw >> 8) & 0xFF)
        let lo = Int(raw & 0xFF)
        // G3 packed: High-Byte = km/h (0x2D00→45, 0x1616→22, 0x140F→20).
        // Toleranz ≤5 deckt beobachtetes 0x140F (hi=20, lo=15); 0x4336/0x3643 (Δ=13) bleiben raus.
        let packedShape = lo == 0 || lo == hi || abs(lo - hi) <= 5
        if hi >= 5, hi <= 80, packedShape {
            return Double(hi)
        }
        let tenths = Double(raw) / 10.0
        // Klassische DIS ×0.1: Rohwert typisch ≥ 50 (= 5.0 km/h).
        if tenths >= 5, tenths <= 100 {
            return tenths
        }
        // Ganze km/h auf manchen G3-Probes (z. B. raw 20…45).
        if raw >= 5, raw <= 120 {
            return Double(raw)
        }
        if tenths >= 1, tenths < 5 {
            return tenths
        }
        // z. B. 0x4336 / 0x3643-LE ohne Packed-Form → nicht als gesicherte Spitze.
        return nil
    }

    /// Millimetre-/Meter-ODO (klassisch DIS 0xB7): Rohwert in Metern → km.
    static func km(_ metres: UInt32) -> Double {
        Double(metres) / 1000.0
    }

    /// Max G3 / x3 VCU rMileage @ 0x62: Einheit 0.1 km (wie SHU / segMod x3regs).
    static func g3TotalMileageKm(_ raw: UInt32) -> Double {
        Double(raw) / 10.0
    }

    /// Max G3 VCU SingleMileage @ 0x68: Einheit 0.1 km.
    static func g3TripMileageKm(_ raw: UInt16) -> Double {
        Double(raw) / 10.0
    }

    /// 10 m trip units → km (Legacy DIS).
    static func tripKm(_ raw: UInt16) -> Double {
        Double(raw) / 100.0
    }

    /// 0.1 km remaining range → km.
    static func rangeKm(_ raw: UInt16) -> Double {
        Double(raw) / 10.0
    }

    /// Plausible E-Scooter Geschwindigkeit (km/h). Darüber: nicht zuverlässig interpretierbar.
    /// Deckt die typischen DIS-/VCU-Bereiche inkl. Soft-Unlock-Spitzen, schließt 1000+-Artefakte aus.
    static let plausibleScooterSpeedMaxKmh: Double = 99

    static func isPlausibleScooterSpeedKmh(_ kmh: Double) -> Bool {
        kmh >= 0 && kmh <= plausibleScooterSpeedMaxKmh
    }

    /// Dekodiert Geschwindigkeit mit Tenths-Skalierung; verwirft unplausible Artefakte.
    static func decodePlausibleKmhTenths(_ raw: UInt16) -> Double? {
        let kmh = kmh(raw)
        return isPlausibleScooterSpeedKmh(kmh) ? kmh : nil
    }

    /// Seconds → minutes.
    static func minutesFromSeconds(_ raw: UInt16) -> Double {
        Double(raw) / 60.0
    }

    /// 0.01 V → volts.
    static func volts(_ raw: UInt16) -> Double {
        Double(raw) / 100.0
    }

    /// 0.1 °C → celsius.
    static func celsius(_ raw: Int16) -> Double {
        Double(raw) / 10.0
    }

    /// SHU / Ninebot-Protokoll note [3]: 16 Bit = 4×4 Bit.
    /// Oberstes Nibble = PCB (intern), Anzeige = Major.Minor.Patch aus den unteren 12 Bit.
    /// Beispiel `0x1101` → PCB 1, Firmware **1.0.1** (nicht 17.0.1).
    static func firmware(_ raw: UInt16) -> String {
        let major = (raw >> 8) & 0xF
        let minor = (raw >> 4) & 0xF
        let patch = raw & 0xF
        return "\(major).\(minor).\(patch)"
    }

    /// PCB-Nibble (oberste 4 Bit) — separat, wie in der Ninebot-Doku reserviert.
    static func firmwarePcb(_ raw: UInt16) -> Int {
        Int((raw >> 12) & 0xF)
    }

    /// Vier Nibbles → a.b.c.d — SHU-Anzeige für BMS (z. B. 4.1.6.8).
    static func firmwareFourNibbles(_ raw: UInt16) -> String {
        let a = (raw >> 12) & 0xF
        let b = (raw >> 8) & 0xF
        let c = (raw >> 4) & 0xF
        let d = raw & 0xF
        return "\(a).\(b).\(c).\(d)"
    }

    /// 2- oder 4-Byte-Antwort: immer erstes u16 LE als Ninebot-Firmware (SHU-Parität).
    /// 4-Byte-Dezimal (`97.1.87.1`) wird nicht mehr als Version akzeptiert.
    static func firmwareBytes(_ data: Data) -> String? {
        guard data.count >= 2, let raw = Nb.u16(Data(data.prefix(2))) else { return nil }
        return firmware(raw)
    }

    /// BMS-Version: SHU zeigt vier Nibbles; ESC/VCU/MCU/BLE drei Teile.
    static func firmwareBms(_ raw: UInt16) -> String {
        firmwareFourNibbles(raw)
    }
}

// MARK: - Diagnostic register map

enum DiagnosticMap {
    enum Category: String, CaseIterable {
        case identity
        case limit
        case history
        case firmware
        case battery
        case status
        /// Häufig gepollte Livedaten (DarknessBot-Parität).
        case live
    }

    struct Spec: Hashable {
        let id: String
        let board: Nb.Board
        let register: UInt8
        let readLen: Int
        let category: Category

        var key: String {
            "\(board.rawValue)-\(String(format: "%02X", register))"
        }
    }

    static let fields: [Spec] = identityFields + limitFields + historyFields + firmwareFields + batteryFields + statusFields

    /// Profilabhängige Registerliste — G3/x3, Max G2, D-Serie oder Legacy.
    static func fields(for profile: ScooterProfile) -> [Spec] {
        if profile.usesG3RegisterMap {
            // Firmware früh: kurze BLE/VCU-Versionen vor langen Limit-/History-Blöcken.
            // g3LiveFields nur für Poll — Dump enthält dieselben Register bereits in Limit/History/Battery.
            return g3IdentityFields + g3FirmwareFields + g3LimitFields + g3HistoryFields
                + g3BatteryFields + g3StatusFields
        }
        if profile.usesG2RegisterMap {
            return g2IdentityFields + g2FirmwareFields + g2LimitFields + g2HistoryFields
                + g2BatteryFields + g2StatusFields
        }
        if profile.usesDRegisterMap {
            return dIdentityFields + dFirmwareFields + dLimitFields + dHistoryFields
                + dBatteryFields + dStatusFields
        }
        return fields
    }

    /// Kompakte Poll-Liste für kontinuierliche Livedaten (nach Dump, Enc2-Session offen).
    static func liveTelemetryFields(for profile: ScooterProfile) -> [Spec] {
        if profile.usesG3RegisterMap {
            return g3LiveFields
        }
        if profile.usesG2RegisterMap {
            return g2LiveFields
        }
        if profile.usesDRegisterMap {
            return dLiveFields
        }
        return [
            Spec(id: "dis_speed", board: .dis, register: Nb.Register.currentSpeed, readLen: 2, category: .live),
            Spec(id: "dis_battery", board: .dis, register: Nb.Register.batteryPercent, readLen: 2, category: .live),
            Spec(id: "bms_voltage", board: .bms, register: Nb.Register.bmsVoltage, readLen: 2, category: .live),
            Spec(id: "dis_power", board: .dis, register: Nb.Register.power, readLen: 2, category: .live),
            Spec(id: "dis_range", board: .dis, register: Nb.Register.remainingRange, readLen: 2, category: .live),
            Spec(id: "mcu_ctrl_temp", board: .mcu, register: Nb.Register.controllerTemp, readLen: 2, category: .live),
        ]
    }

    // MARK: - Display (DIS 0x01)

    private static let identityFields: [Spec] = [
        Spec(id: "dis_sn", board: .dis, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
        Spec(id: "ble_sn", board: .ble, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
        Spec(id: "vcu_sn", board: .vcu, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
        Spec(id: "mcu_sn", board: .mcu, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
        Spec(id: "bms_sn", board: .bms, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
    ]

    private static let g3IdentityFields: [Spec] = [
        // BLE zuerst: auf manchen FW antwortet nur BLE zuverlässig; VCU-Timeouts sonst Disconnect.
        Spec(id: "ble_sn", board: .ble, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
        Spec(id: "vcu_g3_sn", board: .vcuG3, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
        Spec(id: "dis_sn", board: .dis, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
        Spec(id: "mcu_g3_sn", board: .mcuG3, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
        Spec(id: "bms_g3_sn", board: .bmsG3, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
    ]

    /// Max G3: Limits/Speed auf VCU laut Segway-Config 10258 (nicht G30-DIS-Map).
    private static let g3LimitFields: [Spec] = [
        Spec(id: "vcu_g3_speed", board: .vcuG3, register: Nb.G3Register.currentSpeed, readLen: 2, category: .limit),
        Spec(id: "vcu_g3_maxspd", board: .vcuG3, register: Nb.G3Register.maxSpeed, readLen: 2, category: .limit),
        Spec(id: "vcu_g3_startspd", board: .vcuG3, register: Nb.G3Register.startSpeed, readLen: 2, category: .limit),
        Spec(id: "vcu_g3_edmax", board: .vcuG3, register: Nb.G3Register.gearEDMax, readLen: 2, category: .limit),
        Spec(id: "vcu_g3_gear", board: .vcuG3, register: Nb.G3Register.gearMode, readLen: 2, category: .limit),
        Spec(id: "vcu_g3_sgear", board: .vcuG3, register: Nb.G3Register.sGear, readLen: 2, category: .limit),
        Spec(id: "vcu_g3_egear", board: .vcuG3, register: Nb.G3Register.eGear, readLen: 2, category: .limit),
        Spec(id: "vcu_g3_dgear", board: .vcuG3, register: Nb.G3Register.dGear, readLen: 2, category: .limit),
    ]

    private static let g3HistoryFields: [Spec] = [
        // Trip-Peak = DIS rSigMaxSpeed 0x24 (×0.1 km/h laut Segway-Config).
        // Nicht VCU/TFT 0x24: auf Max G3 / F3 ist VCU 0x24 kein Trip-Peak (Config hat
        // dort kein rSigMaxSpeed) — falsche Reads lieferten z. B. „67 km/h“ aus Mülldaten.
        Spec(id: "dis_trip_max", board: .dis, register: Nb.Register.tripMaxSpeed, readLen: 2, category: .history),
        Spec(id: "dis_trip_avg", board: .dis, register: Nb.Register.averageSpeed, readLen: 2, category: .history),
        Spec(id: "dis_speed", board: .dis, register: Nb.Register.currentSpeed, readLen: 2, category: .history),
        // SHU/segMod x3: VCU rMileage @ 0x62 = Gesamtkilometer in 0.1 km (4 Byte).
        // Klassisches DIS 0xB7 bleibt Meter (0.001 km) — parallel als Fallback.
        Spec(id: "vcu_g3_odo", board: .vcuG3, register: Nb.G3Register.totalMileage, readLen: 4, category: .history),
        Spec(id: "vcu_g3_remain", board: .vcuG3, register: Nb.G3Register.remainingMileage, readLen: 2, category: .history),
        Spec(id: "vcu_g3_precise", board: .vcuG3, register: Nb.G3Register.preciseMileage, readLen: 2, category: .history),
        Spec(id: "vcu_g3_trip", board: .vcuG3, register: Nb.G3Register.singleMileage, readLen: 2, category: .history),
        Spec(id: "vcu_g3_runtime", board: .vcuG3, register: Nb.G3Register.runtime, readLen: 4, category: .history),
        Spec(id: "vcu_g3_ridetime", board: .vcuG3, register: Nb.G3Register.rideTime, readLen: 4, category: .history),
        Spec(id: "vcu_g3_runtime_trip", board: .vcuG3, register: Nb.G3Register.runningTime, readLen: 2, category: .history),
        Spec(id: "vcu_g3_ridetime_trip", board: .vcuG3, register: Nb.G3Register.singleRideTime, readLen: 2, category: .history),
        Spec(id: "vcu_g3_bodytemp", board: .vcuG3, register: Nb.G3Register.bodyTemp, readLen: 2, category: .history),
        Spec(id: "dis_odo", board: .dis, register: Nb.Register.odometer, readLen: 4, category: .history),
        Spec(id: "tft_odo", board: .tft, register: Nb.Register.odometer, readLen: 4, category: .history),
        Spec(id: "vcu_legacy_odo", board: .vcuG3, register: Nb.Register.odometer, readLen: 4, category: .history),
    ]

    private static let g3BatteryFields: [Spec] = [
        Spec(id: "vcu_g3_battery", board: .vcuG3, register: Nb.G3Register.batteryPercent, readLen: 2, category: .battery),
        Spec(id: "bms_g3_voltage", board: .bmsG3, register: 0x8C, readLen: 2, category: .battery),
        Spec(id: "bms_g3_current", board: .bmsG3, register: Nb.G3Register.bmsCurrent, readLen: 2, category: .battery),
        Spec(id: "bms_g3_temp", board: .bmsG3, register: Nb.G3Register.bmsTemp, readLen: 4, category: .battery),
        Spec(id: "bms_g3_soc", board: .bmsG3, register: 0x8F, readLen: 2, category: .battery),
        Spec(id: "bms_g3_cycles", board: .bmsG3, register: 0x59, readLen: 2, category: .battery),
        Spec(id: "bms_g3_remain_cap", board: .bmsG3, register: Nb.G3Register.bmsRemainCapacity, readLen: 2, category: .battery),
        Spec(id: "bms_g3_maxpower", board: .bmsG3, register: Nb.G3Register.bmsMaxPower, readLen: 2, category: .battery),
        Spec(id: "bms_g3_timefull", board: .bmsG3, register: Nb.G3Register.bmsTimeFull, readLen: 2, category: .battery),
    ]

    /// DarknessBot-Parität: Speed, Batt, U/I, Temp, Reichweite, Trip-Zeiten — auch im Dump.
    private static let g3LiveFields: [Spec] = [
        Spec(id: "vcu_g3_speed", board: .vcuG3, register: Nb.G3Register.currentSpeed, readLen: 2, category: .live),
        Spec(id: "vcu_g3_battery", board: .vcuG3, register: Nb.G3Register.batteryPercent, readLen: 2, category: .live),
        Spec(id: "bms_g3_voltage", board: .bmsG3, register: 0x8C, readLen: 2, category: .live),
        Spec(id: "bms_g3_current", board: .bmsG3, register: Nb.G3Register.bmsCurrent, readLen: 2, category: .live),
        Spec(id: "vcu_g3_bodytemp", board: .vcuG3, register: Nb.G3Register.bodyTemp, readLen: 2, category: .live),
        Spec(id: "bms_g3_temp", board: .bmsG3, register: Nb.G3Register.bmsTemp, readLen: 4, category: .live),
        Spec(id: "vcu_g3_remain", board: .vcuG3, register: Nb.G3Register.remainingMileage, readLen: 2, category: .live),
        Spec(id: "vcu_g3_trip", board: .vcuG3, register: Nb.G3Register.singleMileage, readLen: 2, category: .live),
        Spec(id: "vcu_g3_runtime_trip", board: .vcuG3, register: Nb.G3Register.runningTime, readLen: 2, category: .live),
        Spec(id: "vcu_g3_ridetime_trip", board: .vcuG3, register: Nb.G3Register.singleRideTime, readLen: 2, category: .live),
    ]

    private static let g3StatusFields: [Spec] = [
        Spec(id: "vcu_g3_error", board: .vcuG3, register: Nb.G3Register.errorCode, readLen: 2, category: .status),
        Spec(id: "vcu_g3_alarm", board: .vcuG3, register: Nb.G3Register.warnCode, readLen: 2, category: .status),
        // Persistente Flags — überleben typischerweise Soft-Unlock-/Panic-Umschaltung.
        Spec(id: "vcu_g3_bool", board: .vcuG3, register: Nb.G3Register.boolReg, readLen: 2, category: .status),
        Spec(id: "vcu_g3_fun", board: .vcuG3, register: Nb.G3Register.funBool, readLen: 2, category: .status),
        Spec(id: "vcu_g3_fun2", board: .vcuG3, register: Nb.G3Register.funBool2, readLen: 2, category: .status),
        Spec(id: "vcu_g3_fun3", board: .vcuG3, register: Nb.G3Register.funBool3, readLen: 2, category: .status),
        Spec(id: "vcu_g3_encflag", board: .vcuG3, register: Nb.G3Register.encryptionFlag, readLen: 2, category: .status),
    ]

    // MARK: - Max G2 Enc2 (CTRL 0x20)

    private static let g2IdentityFields: [Spec] = [
        Spec(id: "ble_sn", board: .ble, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
        Spec(id: "mcu_sn", board: .mcu, register: Nb.G2Register.serialNumber, readLen: 14, category: .identity),
        Spec(id: "bms_sn", board: .bms, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
        Spec(id: "dis_sn", board: .dis, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
    ]

    private static let g2FirmwareFields: [Spec] = [
        Spec(id: "g2_ctrl_fw", board: .mcu, register: Nb.G2Register.ctrlVersion, readLen: 2, category: .firmware),
        Spec(id: "g2_ble_fw", board: .mcu, register: Nb.G2Register.bleVersion, readLen: 2, category: .firmware),
        Spec(id: "g2_bms_fw", board: .mcu, register: Nb.G2Register.bmsVersion, readLen: 2, category: .firmware),
        Spec(id: "ble_fw", board: .ble, register: Nb.Register.bleVersion, readLen: 2, category: .firmware),
    ]

    private static let g2LimitFields: [Spec] = [
        Spec(id: "g2_speed", board: .mcu, register: Nb.G2Register.currentSpeed, readLen: 2, category: .limit),
        Spec(id: "g2_maxspd", board: .mcu, register: Nb.G2Register.maxSpeed, readLen: 2, category: .limit),
        Spec(id: "g2_startspd", board: .mcu, register: Nb.G2Register.startSpeed, readLen: 2, category: .limit),
        Spec(id: "g2_gear", board: .mcu, register: Nb.G2Register.gearMode, readLen: 2, category: .limit),
        Spec(id: "dis_limit", board: .dis, register: Nb.Register.speedLimit, readLen: 2, category: .limit),
    ]

    private static let g2HistoryFields: [Spec] = [
        Spec(id: "g2_odo", board: .mcu, register: Nb.G2Register.totalMileage, readLen: 4, category: .history),
        Spec(id: "g2_remain", board: .mcu, register: Nb.G2Register.remainingMileage, readLen: 2, category: .history),
        Spec(id: "g2_trip", board: .mcu, register: Nb.G2Register.singleRideMileage, readLen: 2, category: .history),
        Spec(id: "g2_runtime", board: .mcu, register: Nb.G2Register.runningTime, readLen: 2, category: .history),
        Spec(id: "g2_ridetime", board: .mcu, register: Nb.G2Register.onceRunningTime, readLen: 2, category: .history),
        Spec(id: "g2_bodytemp", board: .mcu, register: Nb.G2Register.bodyTemp, readLen: 2, category: .history),
        Spec(id: "dis_trip_max", board: .dis, register: Nb.Register.tripMaxSpeed, readLen: 2, category: .history),
        Spec(id: "dis_odo", board: .dis, register: Nb.Register.odometer, readLen: 4, category: .history),
    ]

    private static let g2BatteryFields: [Spec] = [
        Spec(id: "g2_battery", board: .mcu, register: Nb.G2Register.batteryPercent, readLen: 2, category: .battery),
        Spec(id: "g2_bms_voltage", board: .bms, register: Nb.G2Register.bmsVoltage, readLen: 2, category: .battery),
        Spec(id: "g2_bms_current", board: .bms, register: Nb.G2Register.bmsCurrent, readLen: 2, category: .battery),
        Spec(id: "g2_bms_temp", board: .bms, register: Nb.G2Register.bmsTemp, readLen: 2, category: .battery),
        Spec(id: "g2_bms_cycles", board: .bms, register: Nb.G2Register.bmsCycleCount, readLen: 2, category: .battery),
        Spec(id: "g2_bms_remain", board: .bms, register: Nb.G2Register.bmsRemainCapacity, readLen: 2, category: .battery),
        Spec(id: "g2_bms_cells", board: .bms, register: Nb.G2Register.bmsCellVol, readLen: 20, category: .battery),
    ]

    private static let g2StatusFields: [Spec] = [
        Spec(id: "g2_error", board: .mcu, register: Nb.G2Register.errorCode, readLen: 2, category: .status),
        Spec(id: "g2_alarm", board: .mcu, register: Nb.G2Register.warnCode, readLen: 2, category: .status),
        Spec(id: "g2_fun", board: .mcu, register: Nb.G2Register.funBool, readLen: 2, category: .status),
        Spec(id: "g2_encflag", board: .mcu, register: Nb.G2Register.encryptionFlag, readLen: 2, category: .status),
        Spec(id: "ble_lock", board: .ble, register: Nb.G2Register.bleLock, readLen: 2, category: .status),
    ]

    private static let g2LiveFields: [Spec] = [
        Spec(id: "g2_speed", board: .mcu, register: Nb.G2Register.currentSpeed, readLen: 2, category: .live),
        Spec(id: "g2_battery", board: .mcu, register: Nb.G2Register.batteryPercent, readLen: 2, category: .live),
        Spec(id: "g2_bms_voltage", board: .bms, register: Nb.G2Register.bmsVoltage, readLen: 2, category: .live),
        Spec(id: "g2_bms_current", board: .bms, register: Nb.G2Register.bmsCurrent, readLen: 2, category: .live),
        Spec(id: "g2_bodytemp", board: .mcu, register: Nb.G2Register.bodyTemp, readLen: 2, category: .live),
        Spec(id: "g2_bms_temp", board: .bms, register: Nb.G2Register.bmsTemp, readLen: 2, category: .live),
        Spec(id: "g2_remain", board: .mcu, register: Nb.G2Register.remainingMileage, readLen: 2, category: .live),
        Spec(id: "g2_trip", board: .mcu, register: Nb.G2Register.singleRideMileage, readLen: 2, category: .live),
        Spec(id: "g2_runtime", board: .mcu, register: Nb.G2Register.runningTime, readLen: 2, category: .live),
    ]

    // MARK: - D-Serie Enc2 (CTRL 0x20)

    private static let dIdentityFields: [Spec] = [
        Spec(id: "ble_sn", board: .ble, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
        Spec(id: "mcu_sn", board: .mcu, register: Nb.DRegister.serialNumber, readLen: 14, category: .identity),
        Spec(id: "bms_sn", board: .bms, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
        Spec(id: "dis_sn", board: .dis, register: Nb.Register.serialNumber, readLen: 14, category: .identity),
    ]

    private static let dFirmwareFields: [Spec] = [
        Spec(id: "d_ctrl_fw", board: .mcu, register: Nb.DRegister.ctrlVersion, readLen: 2, category: .firmware),
        Spec(id: "ble_fw", board: .ble, register: Nb.Register.bleVersion, readLen: 2, category: .firmware),
        Spec(id: "bms_fw", board: .bms, register: Nb.Register.disVersion, readLen: 2, category: .firmware),
    ]

    private static let dLimitFields: [Spec] = [
        Spec(id: "d_speed", board: .mcu, register: Nb.DRegister.currentSpeed, readLen: 2, category: .limit),
        Spec(id: "d_startspd", board: .mcu, register: Nb.DRegister.startSpeed, readLen: 2, category: .limit),
        Spec(id: "dis_limit", board: .dis, register: Nb.Register.speedLimit, readLen: 2, category: .limit),
        Spec(id: "mcu_max", board: .mcu, register: Nb.Register.mcuMaxSpeed, readLen: 2, category: .limit),
    ]

    private static let dHistoryFields: [Spec] = [
        Spec(id: "d_odo", board: .mcu, register: Nb.DRegister.totalMileage, readLen: 4, category: .history),
        Spec(id: "d_remain", board: .mcu, register: Nb.DRegister.remainingMileage, readLen: 2, category: .history),
        Spec(id: "d_trip", board: .mcu, register: Nb.DRegister.singleMileage, readLen: 2, category: .history),
        Spec(id: "d_runtime", board: .mcu, register: Nb.DRegister.runningTime, readLen: 2, category: .history),
        Spec(id: "d_bodytemp", board: .mcu, register: Nb.DRegister.bodyTemp, readLen: 2, category: .history),
        Spec(id: "dis_trip_max", board: .dis, register: Nb.Register.tripMaxSpeed, readLen: 2, category: .history),
        Spec(id: "dis_odo", board: .dis, register: Nb.Register.odometer, readLen: 4, category: .history),
    ]

    private static let dBatteryFields: [Spec] = [
        Spec(id: "d_battery", board: .mcu, register: Nb.DRegister.batteryPercent, readLen: 2, category: .battery),
        Spec(id: "d_bms_voltage", board: .bms, register: Nb.DRegister.bmsVoltage, readLen: 2, category: .battery),
        Spec(id: "d_bms_current", board: .bms, register: Nb.DRegister.bmsCurrent, readLen: 2, category: .battery),
        Spec(id: "bms_cycles", board: .bms, register: Nb.Register.cycleCount, readLen: 2, category: .battery),
    ]

    private static let dStatusFields: [Spec] = [
        Spec(id: "d_error", board: .mcu, register: Nb.DRegister.errorCode, readLen: 2, category: .status),
        Spec(id: "d_alarm", board: .mcu, register: Nb.DRegister.warnCode, readLen: 2, category: .status),
        Spec(id: "d_fun", board: .mcu, register: Nb.DRegister.funBool, readLen: 2, category: .status),
    ]

    private static let dLiveFields: [Spec] = [
        Spec(id: "d_speed", board: .mcu, register: Nb.DRegister.currentSpeed, readLen: 2, category: .live),
        Spec(id: "d_battery", board: .mcu, register: Nb.DRegister.batteryPercent, readLen: 2, category: .live),
        Spec(id: "d_bms_voltage", board: .bms, register: Nb.DRegister.bmsVoltage, readLen: 2, category: .live),
        Spec(id: "d_bms_current", board: .bms, register: Nb.DRegister.bmsCurrent, readLen: 2, category: .live),
        Spec(id: "d_bodytemp", board: .mcu, register: Nb.DRegister.bodyTemp, readLen: 2, category: .live),
        Spec(id: "d_remain", board: .mcu, register: Nb.DRegister.remainingMileage, readLen: 2, category: .live),
        Spec(id: "d_trip", board: .mcu, register: Nb.DRegister.singleMileage, readLen: 2, category: .live),
        Spec(id: "d_runtime", board: .mcu, register: Nb.DRegister.runningTime, readLen: 2, category: .live),
    ]

    private static let limitFields: [Spec] = [
        Spec(id: "dis_limit", board: .dis, register: Nb.Register.speedLimit, readLen: 2, category: .limit),
        Spec(id: "dis_rated", board: .dis, register: Nb.Register.ratedSpeed, readLen: 2, category: .limit),
        Spec(id: "mcu_max", board: .mcu, register: Nb.Register.mcuMaxSpeed, readLen: 2, category: .limit),
        Spec(id: "mcu_safe", board: .mcu, register: Nb.Register.speedSafeLock, readLen: 2, category: .limit),
        Spec(id: "mcu_gear", board: .mcu, register: Nb.Register.gearTopSpeed, readLen: 2, category: .limit),
    ]

    private static let historyFields: [Spec] = [
        Spec(id: "dis_trip_max", board: .dis, register: Nb.Register.tripMaxSpeed, readLen: 2, category: .history),
        Spec(id: "dis_trip_avg", board: .dis, register: Nb.Register.averageSpeed, readLen: 2, category: .history),
        Spec(id: "dis_speed", board: .dis, register: Nb.Register.currentSpeed, readLen: 2, category: .history),
        Spec(id: "dis_range", board: .dis, register: Nb.Register.remainingRange, readLen: 2, category: .history),
        Spec(id: "dis_odo", board: .dis, register: Nb.Register.odometer, readLen: 4, category: .history),
        Spec(id: "dis_trip_km", board: .dis, register: Nb.Register.tripDistance, readLen: 2, category: .history),
        Spec(id: "dis_trip_time", board: .dis, register: Nb.Register.tripTime, readLen: 2, category: .history),
    ]

    private static let firmwareFields: [Spec] = [
        Spec(id: "dis_fw", board: .dis, register: Nb.Register.disVersion, readLen: 2, category: .firmware),
        Spec(id: "dis_mcu_fw", board: .dis, register: Nb.Register.mcuVersion, readLen: 2, category: .firmware),
        Spec(id: "dis_ecu_fw", board: .dis, register: Nb.Register.ecuVersion, readLen: 2, category: .firmware),
        Spec(id: "ble_fw", board: .ble, register: Nb.Register.bleVersion, readLen: 2, category: .firmware),
        Spec(id: "mcu_fw", board: .mcu, register: Nb.Register.disVersion, readLen: 2, category: .firmware),
        Spec(id: "bms_fw", board: .bms, register: Nb.Register.disVersion, readLen: 2, category: .firmware),
        Spec(id: "vcu_fw", board: .vcu, register: Nb.Register.disVersion, readLen: 2, category: .firmware),
    ]

    /// Max G3: Board-/Register-Map laut öffentlichem G3-Flasher (+ 4-Byte-VCU-Versuch).
    private static let g3FirmwareFields: [Spec] = [
        Spec(id: "g3_ble_fw", board: .ble, register: Nb.G3Register.bleVersion, readLen: 2, category: .firmware),
        Spec(id: "g3_vcu_fw", board: .vcuG3, register: Nb.G3Register.vcuVersion, readLen: 2, category: .firmware),
        Spec(id: "g3_vcu_fw4", board: .vcuG3, register: Nb.G3Register.vcuVersion, readLen: 4, category: .firmware),
        Spec(id: "g3_mcu_fw", board: .mcuG3, register: Nb.G3Register.mcuVersion, readLen: 2, category: .firmware),
        Spec(id: "g3_mcu_fw_fb", board: .vcuG3, register: Nb.G3Register.mcuVersionFallback, readLen: 2, category: .firmware),
        // VCU-Proxy 0x19 (Flasher) + direkte BMS-Board-Version 0x0E (NootNooot/SHU).
        Spec(id: "g3_bms_fw", board: .vcuG3, register: Nb.G3Register.bmsVersion, readLen: 2, category: .firmware),
        Spec(id: "g3_bms_fw_direct", board: .bmsG3, register: 0x0E, readLen: 2, category: .firmware),
    ]

    private static let batteryFields: [Spec] = [
        Spec(id: "dis_battery", board: .dis, register: Nb.Register.batteryPercent, readLen: 2, category: .battery),
        Spec(id: "bms_voltage", board: .bms, register: Nb.Register.bmsVoltage, readLen: 2, category: .battery),
        Spec(id: "bms_cycles", board: .bms, register: Nb.Register.cycleCount, readLen: 2, category: .battery),
        Spec(id: "bms_soc", board: .bms, register: Nb.Register.bmsSoc, readLen: 2, category: .battery),
        Spec(id: "bms_remain", board: .bms, register: Nb.Register.remainCapacity, readLen: 2, category: .battery),
        Spec(id: "bms_design", board: .bms, register: Nb.Register.designCapacity, readLen: 2, category: .battery),
        Spec(id: "dis_power", board: .dis, register: Nb.Register.power, readLen: 2, category: .battery),
    ]

    private static let statusFields: [Spec] = [
        Spec(id: "dis_error", board: .dis, register: Nb.Register.error, readLen: 2, category: .status),
        Spec(id: "dis_alarm", board: .dis, register: Nb.Register.alarm, readLen: 2, category: .status),
        Spec(id: "mcu_motor_temp", board: .mcu, register: Nb.Register.motorTemp, readLen: 2, category: .status),
        Spec(id: "mcu_ctrl_temp", board: .mcu, register: Nb.Register.controllerTemp, readLen: 2, category: .status),
    ]

    // MARK: - Decode

    static func decode(spec: Spec, data: Data) -> String? {
        guard !data.isEmpty else { return nil }

        switch spec.id {
        case "dis_sn", "ble_sn", "vcu_sn", "mcu_sn", "bms_sn", "mcu_g3_sn", "vcu_g3_sn", "bms_g3_sn":
            return Nb.asciiString(data)

        case "dis_limit", "mcu_max", "mcu_safe", "mcu_gear", "g2_maxspd":
            guard let raw = Nb.u16(data) else { return nil }
            let whole = RegisterScale.kmhWhole(raw)
            let scaled = RegisterScale.kmh(raw)
            let kmh = whole > 120 ? scaled : whole
            return Format.kmh.format(Optional(kmh))

        case "g2_speed", "d_speed", "g2_startspd", "d_startspd":
            guard let raw = Nb.u16(data) else { return nil }
            if spec.id.hasSuffix("startspd") {
                let kmh = raw <= 120 ? RegisterScale.kmhWhole(raw) : RegisterScale.kmh(raw)
                return Format.kmh.format(Optional(kmh))
            }
            return Format.kmh.format(Optional(RegisterScale.kmh(raw)))

        case "g2_gear":
            guard let raw = Nb.u16(data) else { return nil }
            return Format.num.format(Int(raw))

        case "g2_fun", "g2_encflag", "d_fun", "ble_lock":
            guard let raw = Nb.u16(data) else { return nil }
            return Format.code.format("0x\(String(format: "%04X", raw))")

        case "vcu_g3_maxspd", "vcu_g3_edmax":
            guard let raw = Nb.u16(data),
                  let kmh = RegisterScale.g3StoredSpeedKmh(raw) else { return nil }
            return Format.kmh.format(Optional(kmh))

        case "vcu_g3_startspd":
            guard let raw = Nb.u16(data) else { return nil }
            // Startgeschwindigkeit: kleine Ganzzahl (z. B. 3 km/h), nicht das Fahrtlimit.
            let kmh = raw <= 120 ? RegisterScale.kmhWhole(raw) : RegisterScale.kmh(raw)
            return Format.kmh.format(Optional(kmh))

        case "vcu_g3_speed":
            guard let raw = Nb.u16(data) else { return nil }
            return Format.kmh.format(Optional(RegisterScale.kmh(raw)))

        case "vcu_g3_gear", "vcu_g3_sgear", "vcu_g3_egear", "vcu_g3_dgear":
            guard let raw = Nb.u16(data) else { return nil }
            return Format.num.format(Int(raw))

        case "vcu_g3_bool", "vcu_g3_fun", "vcu_g3_fun2", "vcu_g3_fun3", "vcu_g3_encflag":
            guard let raw = Nb.u16(data) else { return nil }
            return Format.code.format("0x\(String(format: "%04X", raw))")

        case "dis_trip_max", "tft_trip_max":
            guard let raw = Nb.u16(data),
                  let kmh = RegisterScale.tripPeakKmh(raw) else { return nil }
            return Format.kmh.format(Optional(kmh))

        case "vcu_g3_trip_max":
            return nil

        case "dis_rated", "dis_trip_avg", "dis_speed",
             "vcu_g3_rated", "mcu_g3_rated":
            guard let raw = Nb.u16(data) else { return nil }
            if let kmh = RegisterScale.decodePlausibleKmhTenths(raw) {
                return Format.kmh.format(Optional(kmh))
            }
            // Rohwert bleibt in der Registerliste; Anzeige nicht als gültige Tempo-Messung.
            return "Nicht zuverlässig interpretierbar (\(Nb.hex(data)))"

        case "dis_range", "vcu_g3_range", "vcu_g3_remain", "g2_remain", "d_remain":
            guard let raw = Nb.u16(data) else { return nil }
            // Remaining: oft 0.1 km; bei großen Werten Meter→km.
            let asTenths = RegisterScale.rangeKm(raw)
            let asMetres = Double(raw) / 1000.0
            if asTenths > 0, asTenths < 500 { return Format.km.format(Optional(asTenths)) }
            return Format.km.format(Optional(asMetres))

        case "vcu_g3_precise":
            // PreciseMileage ≠ Remaining — als Gesamtkilometer (0.1 km) darstellen, nicht als Restreichweite.
            guard let raw = Nb.u16(data) else { return nil }
            let km = RegisterScale.rangeKm(raw)
            if km >= 0, km < 500_000 {
                return Format.km.format(Optional(km))
            }
            return "Nicht zuverlässig interpretierbar (\(Nb.hex(data)))"

        case "dis_odo", "tft_odo", "mcu_g3_odo", "vcu_legacy_odo", "g2_odo", "d_odo":
            return Format.km.format(plausibleOdometerKm(data))

        case "vcu_g3_odo":
            return Format.km.format(g3TotalOdometerKm(data))

        case "dis_trip_km", "vcu_g3_trip_km", "g2_trip", "d_trip":
            guard let raw = Nb.u16(data) else { return nil }
            let trip = RegisterScale.tripKm(raw)
            let metres = Double(raw) / 1000.0
            if trip < 500 { return Format.km.format(Optional(trip)) }
            return Format.km.format(Optional(metres))

        case "vcu_g3_trip":
            guard let raw = Nb.u16(data) else { return nil }
            return Format.km.format(Optional(RegisterScale.g3TripMileageKm(raw)))

        case "dis_trip4", "vcu_g3_trip4", "tft_trip4", "vcu_g3_runtime", "vcu_g3_ridetime":
            if spec.id == "vcu_g3_runtime" || spec.id == "vcu_g3_ridetime" {
                guard let raw = Nb.u32(data) else { return nil }
                return Format.minutes.format(Int(Double(raw) / 60.0))
            }
            return Format.km.format(plausibleOdometerKm(data))

        case "dis_trip_time", "vcu_g3_runtime_trip", "vcu_g3_ridetime_trip",
             "g2_runtime", "g2_ridetime", "d_runtime":
            guard let raw = Nb.u16(data) else { return nil }
            return Format.minutes.format(Int(RegisterScale.minutesFromSeconds(raw).rounded()))

        case "vcu_g3_bodytemp", "g2_bodytemp", "d_bodytemp":
            guard let raw = Nb.i16(data) else { return nil }
            return String(format: "%.1f °C", RegisterScale.celsius(raw))

        case "bms_g3_current", "g2_bms_current", "d_bms_current":
            guard let raw = Nb.i16(data) else { return nil }
            return String(format: "%.2f A", Double(raw) / 100.0)

        case "bms_g3_temp":
            if let t = decodeBmsTempC(data) {
                return String(format: "%.1f °C", t)
            }
            return Nb.hex(data)

        case "g2_bms_temp":
            guard let raw = Nb.i16(data) else { return nil }
            return String(format: "%.1f °C", RegisterScale.celsius(raw))

        case "bms_g3_remain_cap", "bms_g3_maxpower", "bms_g3_timefull", "g2_bms_remain":
            guard let raw = Nb.u16(data) else { return nil }
            if spec.id == "bms_g3_maxpower" {
                return String(format: "%d W", Int(raw))
            }
            if spec.id == "bms_g3_timefull" {
                return Format.minutes.format(Int(raw))
            }
            return Format.num.format(Int(raw)) + " mAh"

        case "g2_bms_cells":
            let cells = ShuDeepReadout.parseCellMillivolts(data)
            if cells.isEmpty { return Nb.hex(data) }
            return cells.map(String.init).joined(separator: "/") + " mV"

        case "dis_fw", "dis_mcu_fw", "dis_ecu_fw", "ble_fw", "mcu_fw", "vcu_fw",
             "g3_ble_fw", "g3_vcu_fw", "g3_mcu_fw", "g3_mcu_fw_fb",
             "g2_ctrl_fw", "g2_ble_fw", "d_ctrl_fw":
            guard let raw = Nb.u16(data) else { return nil }
            return RegisterScale.firmware(raw)

        case "bms_fw", "g2_bms_fw", "g3_bms_fw", "g3_bms_fw_direct":
            guard let raw = Nb.u16(data) else { return nil }
            return RegisterScale.firmwareBms(raw)

        case "g3_vcu_fw4":
            return RegisterScale.firmwareBytes(data)

        case "dis_battery", "bms_soc", "vcu_g3_battery", "bms_g3_soc", "g2_battery", "d_battery":
            guard let raw = Nb.u16(data) else { return nil }
            return Format.num.format(Int(raw)) + " %"

        case "bms_voltage", "bms_g3_voltage", "g2_bms_voltage", "d_bms_voltage":
            guard let raw = Nb.u16(data) else { return nil }
            return String(format: "%.2f V", RegisterScale.volts(raw))

        case "bms_cycles", "bms_remain", "bms_design", "bms_g3_cycles", "g2_bms_cycles":
            guard let raw = Nb.u16(data) else { return nil }
            return Format.num.format(Int(raw))

        case "dis_power":
            guard let raw = Nb.i16(data) else { return nil }
            return String(format: "%.0f W", Double(raw))

        case "dis_error", "dis_alarm", "vcu_g3_error", "vcu_g3_alarm", "mcu_g3_error",
             "vcu_g3_flag_a", "g2_error", "g2_alarm", "d_error", "d_alarm":
            guard let raw = Nb.u16(data) else { return nil }
            return Format.code.format("0x\(String(format: "%04X", raw))")

        case "vcu_g3_flag_b":
            return Nb.hex(data)

        case "mcu_motor_temp", "mcu_ctrl_temp":
            guard let raw = Nb.i16(data) else { return nil }
            return String(format: "%.1f °C", RegisterScale.celsius(raw))

        default:
            return Nb.hex(data)
        }
    }

    // MARK: - Apply into IntegrityReading

    static func apply(spec: Spec, data: Data, into reading: inout IntegrityReading) {
        let decoded = decode(spec: spec, data: data)
        let raw = RawRegister(
            address: spec.key,
            index: Int(spec.register),
            name: spec.id,
            valueHex: Nb.hex(data),
            valueDecoded: decoded
        )
        reading.rawRegisters.append(raw)

        switch spec.id {
        case "dis_sn":
            let sn = Nb.asciiString(data)
            if looksLikeVehicleSerial(sn) {
                reading.serialDisplay = sn
            }
        case "ble_sn":
            reading.serialBle = Nb.asciiString(data)
        case "vcu_sn", "vcu_g3_sn":
            let sn = Nb.asciiString(data)
            reading.serialVcu = sn
            // Max G3: VCU-SN ist die Fahrzeug-SN.
            if looksLikeVehicleSerial(sn) {
                reading.serialDisplay = reading.serialDisplay ?? sn
                reading.serialExpected = reading.serialExpected ?? sn
            }
        case "mcu_sn", "mcu_g3_sn":
            let sn = Nb.asciiString(data)
            reading.serialMcu = sn
            // Max G2 / D: CTRL-SN ist oft die Fahrzeug-SN.
            if looksLikeVehicleSerial(sn) {
                reading.serialDisplay = reading.serialDisplay ?? sn
                reading.serialExpected = reading.serialExpected ?? sn
            }
        case "bms_sn", "bms_g3_sn":
            reading.serialBms = Nb.asciiString(data)

        case "dis_limit", "vcu_g3_limit", "mcu_g3_limit", "g2_maxspd":
            if let raw = Nb.u16(data) {
                let kmh = RegisterScale.kmhWhole(raw)
                if kmh > 0 {
                    reading.speedLimitKmh = max(reading.speedLimitKmh ?? 0, kmh)
                    reading.speedMaxKmh = max(reading.speedMaxKmh ?? 0, kmh)
                    // Persistentes Limit ≠ Session-Unlock-Flag (kein markSoftUnlock).
                }
            }

        case "vcu_g3_maxspd":
            if let raw = Nb.u16(data), let kmh = RegisterScale.g3StoredSpeedKmh(raw) {
                reading.speedMaxKmh = max(reading.speedMaxKmh ?? 0, kmh)
                reading.speedLimitKmh = max(reading.speedLimitKmh ?? 0, kmh)
                // Gespeichertes Limit allein setzt kein flüchtiges Session-Flag.
            }

        case "vcu_g3_edmax":
            // Eco/Drive-Max: Limit nur wenn plausibel als Höchsttempo (≥ Typbereich).
            if let raw = Nb.u16(data), let kmh = RegisterScale.g3StoredSpeedKmh(raw), kmh >= 15 {
                reading.speedMaxKmh = max(reading.speedMaxKmh ?? 0, kmh)
                reading.speedLimitKmh = max(reading.speedLimitKmh ?? 0, kmh)
            }

        case "vcu_g3_startspd":
            // Anfahrgeschwindigkeit / Zero Start — niemals als Fahrtlimit übernehmen.
            // 0 km/h = Zero Start (Gas aus dem Stand); ≥ ~3 km/h = Kickstart (Serie DE/EU).
            if let raw = Nb.u16(data) {
                let kmh = raw <= 120 ? RegisterScale.kmhWhole(raw) : RegisterScale.kmh(raw)
                if kmh >= 0, kmh <= 40 {
                    reading.startSpeedKmh = kmh
                }
            }

        case "dis_rated", "vcu_g3_rated", "mcu_g3_rated":
            if let raw = Nb.u16(data),
               let kmh = RegisterScale.decodePlausibleKmhTenths(raw),
               kmh > 0 {
                reading.speedRatedKmh = max(reading.speedRatedKmh ?? 0, kmh)
            }

        case "dis_trip_max", "tft_trip_max":
            // Tatsächliche Trip-Spitze (nicht konfiguriertes Limit). Nur DIS/Legacy-TFT —
            // nicht VCU 0x24 auf der G3-Karte (dort kein rSigMaxSpeed).
            if let raw = Nb.u16(data), let kmh = RegisterScale.tripPeakKmh(raw), kmh > 0 {
                reading.peakSpeedKmh = max(reading.peakSpeedKmh ?? 0, kmh)
                // Peak über Soft-Unlock-Schwelle = gefahrenes Tempo-Unlock.
                markSoftUnlockIfNeeded(kmh: kmh, into: &reading)
            }

        case "vcu_g3_trip_max":
            // Veralteter Spec-Name: auf x3-VCU kein Trip-Peak — ignorieren.
            break

        case "dis_trip_avg":
            // Historischer Mittelwert — nicht als Peak/Limit übernehmen; Anzeige separat gefiltert.
            break

        case "dis_speed", "vcu_g3_speed", "g2_speed", "d_speed":
            if let raw = Nb.u16(data),
               let kmh = RegisterScale.decodePlausibleKmhTenths(raw) {
                reading.speedCurrentKmh = kmh
                // Live-Speed während der Auslese kann die Trip-Spitze ergänzen.
                if kmh >= 5 {
                    reading.peakSpeedKmh = max(reading.peakSpeedKmh ?? 0, kmh)
                }
            }
            // Unplausible Werte (z. B. 1413 km/h) nicht als Peak übernehmen — Rohdaten bleiben in rawRegisters.

        case "dis_range", "vcu_g3_range", "vcu_g3_remain", "g2_remain", "d_remain":
            if let raw = Nb.u16(data) {
                let tenths = RegisterScale.rangeKm(raw)
                let metres = Double(raw) / 1000.0
                reading.remainKm = (tenths > 0 && tenths < 500) ? tenths : metres
            }

        case "vcu_g3_precise":
            // PreciseMileage: Gesamtkilometer (0.1 km), nicht Restreichweite.
            if let raw = Nb.u16(data) {
                let km = RegisterScale.rangeKm(raw)
                if km >= 0, km < 500_000 {
                    reading.odometerKm = max(reading.odometerKm ?? 0, km)
                }
            }

        case "dis_odo", "tft_odo", "mcu_g3_odo", "vcu_legacy_odo", "g2_odo", "d_odo":
            if let km = plausibleOdometerKm(data) {
                // Keinen bereits korrekten G3-Gesamtwert mit einem winzigen Legacy-Fehldecode überschreiben.
                if let existing = reading.odometerKm, existing >= 200, km < existing * 0.2 {
                    break
                }
                reading.odometerKm = max(reading.odometerKm ?? 0, km)
            }

        case "vcu_g3_odo":
            // G3-VCU 0x62 (0.1 km) — dieselbe Quelle wie SHU.
            if let km = g3TotalOdometerKm(data) {
                reading.odometerKm = km
            }

        case "dis_trip_km", "vcu_g3_trip_km", "g2_trip", "d_trip":
            if let raw = Nb.u16(data) {
                let trip = RegisterScale.tripKm(raw)
                let metres = Double(raw) / 1000.0
                reading.tripKm = trip < 500 ? trip : metres
            }

        case "vcu_g3_trip":
            if let raw = Nb.u16(data) {
                reading.tripKm = RegisterScale.g3TripMileageKm(raw)
            }

        case "dis_trip4", "vcu_g3_trip4", "tft_trip4":
            if let km = plausibleOdometerKm(data) {
                reading.tripKm = max(reading.tripKm ?? 0, km)
            }

        case "vcu_g3_runtime", "vcu_g3_ridetime":
            if let raw = Nb.u32(data) {
                reading.totalRideTimeMinutes = Int(Double(raw) / 60.0)
                if spec.id == "vcu_g3_ridetime" {
                    reading.rideTimeMinutes = Int(Double(raw) / 60.0)
                }
            }

        case "dis_trip_time":
            if let raw = Nb.u16(data) {
                reading.rideTimeMinutes = Int(RegisterScale.minutesFromSeconds(raw).rounded())
            }

        case "mcu_max", "vcu_g3_max", "mcu_g3_max", "mcu_g3_gear", "mcu_gear",
             "vcu_g3_g1", "vcu_g3_g2":
            if let raw = Nb.u16(data) {
                let kmh = RegisterScale.kmhWhole(raw)
                if kmh > 0 && kmh < 120 {
                    reading.speedMaxKmh = max(reading.speedMaxKmh ?? 0, kmh)
                    markSoftUnlockIfNeeded(kmh: kmh, into: &reading)
                }
            }

        case "vcu_g3_gear":
            // Aktueller Fahrmodus (Eco/Drive/Sport …) — NICHT als Freigabe (gearMax) werten.
            // Früherer Bug: gearMax = max(gearMax, gear) → wechselnder Modus erzeugte Manipulation-Marker.
            if let raw = Nb.u16(data) {
                reading.gearMode = Int(raw)
            }

        case "vcu_g3_sgear", "vcu_g3_egear", "vcu_g3_dgear":
            // Explizite Stufen-/Freigabe-Register (soweit modellabhängig belegt) — Einzelwerte nur dokumentieren.
            if let raw = Nb.u16(data) {
                let value = Int(raw)
                switch spec.id {
                case "vcu_g3_sgear": reading.gearLimitS = value
                case "vcu_g3_egear": reading.gearLimitE = value
                case "vcu_g3_dgear": reading.gearLimitD = value
                default: break
                }
                if raw > 0 {
                    reading.gearMax = max(reading.gearMax ?? 0, value)
                }
            }

        case "vcu_g3_bool", "vcu_g3_fun", "vcu_g3_fun2", "vcu_g3_fun3", "vcu_g3_encflag",
             "g2_fun", "g2_encflag", "d_fun":
            // Rohflags für Panic-resistente Heuristik (Bitmuster modellabhängig) — nur Lesen.
            if let raw = Nb.u16(data) {
                let hex = "0x\(String(format: "%04X", raw))"
                switch spec.id {
                case "vcu_g3_bool": reading.configBoolHex = hex
                case "vcu_g3_fun": reading.configFunHex = hex
                case "vcu_g3_fun2": reading.configFun2Hex = hex
                case "vcu_g3_fun3": reading.configFun3Hex = hex
                case "vcu_g3_encflag": reading.configEncFlagHex = hex
                default: break
                }
                if raw != 0 {
                    // Encryption-/Fun-Flags ≠ 0 allein kein belastbarer Hinweis — nur bei ungewöhnlichen Mustern.
                    if (spec.id == "vcu_g3_encflag" || spec.id == "g2_encflag"),
                       raw == 0xFFFF || (raw & 0xFF00) == 0xFF00 {
                        reading.fwAppCustom = true
                    }
                }
            }

        case "g2_gear":
            if let raw = Nb.u16(data) {
                reading.gearMode = Int(raw)
            }

        case "ble_lock":
            if let raw = Nb.u16(data) {
                reading.safeLockActive = raw != 0
            }

        case "mcu_safe", "vcu_g3_safe", "mcu_g3_safe":
            if let raw = Nb.u16(data) {
                let kmh = RegisterScale.kmhWhole(raw)
                reading.safeLockActive = kmh > 0
                // Safe-Lock ist ein Limit, keine Trip-Spitze.
            }

        case "vcu_g3_cfg":
            if let raw = Nb.u16(data), raw > 1 {
                reading.gearMax = max(reading.gearMax ?? 1, Int(raw))
            }

        case "dis_fw", "g2_ctrl_fw", "d_ctrl_fw":
            if let raw = Nb.u16(data) { reading.fwEsc = RegisterScale.firmware(raw) }

        case "dis_mcu_fw", "mcu_fw", "g3_mcu_fw":
            // Primäre MCU-Firmware (Board MCU, Reg 0x19) — SHU-Referenz für F3: z. B. 4002 → 2.4.0.
            if let raw = Nb.u16(data) { reading.fwMcu = RegisterScale.firmware(raw) }

        case "g3_mcu_fw_fb":
            // VCU-seitiger Feedback-Wert (Reg 22-18) — oft andere Semantik (z. B. 5701 → 1.5.7).
            // Nicht die Primärversion überschreiben; nur dokumentieren / Lücken füllen.
            if let raw = Nb.u16(data) {
                let ver = RegisterScale.firmware(raw)
                reading.fwMcuFeedback = ver
                if reading.fwMcu == nil { reading.fwMcu = ver }
            }

        case "dis_ecu_fw":
            if let raw = Nb.u16(data) { reading.fwEsc = RegisterScale.firmware(raw) }

        case "ble_fw", "g3_ble_fw", "g2_ble_fw":
            if let raw = Nb.u16(data) { reading.fwBle = RegisterScale.firmware(raw) }

        case "bms_fw", "g2_bms_fw", "g3_bms_fw", "g3_bms_fw_direct":
            // Direkter BMS-Board-Wert (…_direct) überschreibt den VCU-Proxy.
            if let raw = Nb.u16(data) {
                let ver = RegisterScale.firmwareBms(raw)
                if spec.id.hasSuffix("_direct") || reading.fwBms == nil {
                    reading.fwBms = ver
                }
            }

        case "vcu_fw", "g3_vcu_fw":
            if let raw = Nb.u16(data) { reading.fwVcu = RegisterScale.firmware(raw) }

        case "g3_vcu_fw4":
            // 4-Byte nur übernehmen, wenn noch keine 2-Byte-Version steht oder die bestehende absurd ist
            // (z. B. 97.1.87.1). Sonst bleibt die klassische 2-Byte-Dekodierung (6101 → 1.6.1).
            if let ver = RegisterScale.firmwareBytes(data) {
                if let existing = reading.fwVcu {
                    let parts = existing.split(separator: ".").compactMap { Int($0) }
                    let absurd = parts.contains(where: { $0 > 32 }) || parts.count >= 4
                    if absurd { reading.fwVcu = ver }
                } else {
                    reading.fwVcu = ver
                }
            }

        case "dis_error", "vcu_g3_error", "mcu_g3_error", "g2_error", "d_error":
            if let raw = Nb.u16(data) {
                reading.errorCode = String(format: "0x%04X", raw)
                reading.errorActive = raw != 0
            }

        case "dis_alarm", "vcu_g3_alarm", "g2_alarm", "d_alarm":
            if let raw = Nb.u16(data) {
                reading.alarmCode = String(format: "0x%04X", raw)
            }

        case "dis_battery", "vcu_g3_battery", "g2_battery", "d_battery":
            if let raw = Nb.u16(data) { reading.batteryPercent = Int(raw) }

        case "bms_voltage", "bms_g3_voltage", "g2_bms_voltage", "d_bms_voltage":
            if let raw = Nb.u16(data) {
                reading.batteryVoltage = RegisterScale.volts(raw)
                refreshComputedPower(into: &reading)
            }

        case "bms_g3_current", "g2_bms_current", "d_bms_current":
            if let raw = Nb.i16(data) {
                reading.batteryCurrent = Double(raw) / 100.0
                refreshComputedPower(into: &reading)
            }

        case "bms_g3_temp":
            if let t = decodeBmsTempC(data) {
                reading.batteryTempC = t
            }

        case "g2_bms_temp":
            if let raw = Nb.i16(data) {
                reading.batteryTempC = RegisterScale.celsius(raw)
            }

        case "g2_bodytemp", "d_bodytemp":
            if let raw = Nb.i16(data) {
                reading.mcuTempC = RegisterScale.celsius(raw)
            }

        case "g2_runtime", "g2_ridetime", "d_runtime":
            if let raw = Nb.u16(data) {
                reading.rideTimeMinutes = Int(RegisterScale.minutesFromSeconds(raw).rounded())
            }

        case "g2_bms_cells":
            let cells = ShuDeepReadout.parseCellMillivolts(data)
            if !cells.isEmpty {
                var deep = reading.deepStatus ?? DeepStatusSnapshot()
                deep.cellMillivolts = cells
                reading.deepStatus = deep
            }

        case "bms_g3_maxpower":
            if let raw = Nb.u16(data), raw > 0 {
                reading.peakPowerW = max(reading.peakPowerW ?? 0, Double(raw))
            }

        case "vcu_g3_bodytemp":
            if let raw = Nb.i16(data) {
                reading.mcuTempC = RegisterScale.celsius(raw)
            }

        case "vcu_g3_runtime_trip", "vcu_g3_ridetime_trip", "dis_trip_time":
            if let raw = Nb.u16(data) {
                let minutes = Int(RegisterScale.minutesFromSeconds(raw).rounded())
                reading.rideTimeMinutes = max(reading.rideTimeMinutes ?? 0, minutes)
            }

        case "bms_cycles", "bms_g3_cycles", "g2_bms_cycles":
            if let raw = Nb.u16(data) { reading.chargeCycles = Int(raw) }

        case "bms_soc", "bms_g3_soc":
            if let raw = Nb.u16(data) { reading.batteryPercent = reading.batteryPercent ?? Int(raw) }

        case "dis_power":
            // Legacy DIS 0xBD: Watt (nicht Strom).
            if let raw = Nb.i16(data) {
                reading.peakPowerW = max(reading.peakPowerW ?? 0, abs(Double(raw)))
            }

        case "mcu_motor_temp":
            if let raw = Nb.i16(data) { reading.motorTempC = RegisterScale.celsius(raw) }

        case "mcu_ctrl_temp":
            if let raw = Nb.i16(data) { reading.mcuTempC = RegisterScale.celsius(raw) }

        default:
            break
        }
    }

    /// DarknessBot zeigt Leistung oft als U·I; hier aus BMS-Spannung und -Strom.
    private static func refreshComputedPower(into reading: inout IntegrityReading) {
        guard let v = reading.batteryVoltage, let a = reading.batteryCurrent else { return }
        let watts = abs(v * a)
        guard watts > 0, watts < 5000 else { return }
        reading.peakPowerW = max(reading.peakPowerW ?? 0, watts)
    }

    /// Ergebnis der BMS-Temperaturdekodierung inkl. Provenienz (forensisch nachvollziehbar).
    struct BmsTempDecode: Equatable, Sendable {
        enum Method: String, Equatable, Sendable {
            /// DarknessBot / ältere Maps: `byte − 20`.
            case offsetMinus20 = "byte-20"
            /// Rohbyte bereits in °C (ohne Offset) — wenn Offset-Pfad unplausibel kalt wirkt.
            case absoluteByte = "absolute-byte"
            /// LE int16 / 10 (°C in Zehnteln).
            case tenthsI16 = "i16/10"
        }

        enum Confidence: String, Equatable, Sendable {
            case high
            case uncertain
        }

        let celsius: Double
        let method: Method
        let confidence: Confidence
        let rawHex: String
        let note: String
    }

    /// BMS 0x96: zwei Sensorbytes üblich.
    /// Reihenfolge (nachgewiesen gegen Fixture + Feldbeobachtung):
    /// 1. `(byte−20)` wenn Ergebnis im Betriebsbereich und nicht „unplausibel kalt“ bei warmem Absolutbyte
    /// 2. Absolutbyte, wenn `(byte−20)` unter 15 °C und Absolutbyte 15…45 °C (Offset-Artefakt-Hypothese)
    /// 3. sonst LE16/10
    /// Kein pauschaler MCU-Austausch, kein fester Offset-Hack ohne Heuristik.
    static func decodeBmsTempDetailed(_ data: Data) -> BmsTempDecode? {
        guard !data.isEmpty else { return nil }
        let hex = Nb.hex(Data(data.prefix(min(4, data.count))))
        let absolute = Double(data[0])
        let offset = absolute - 20.0

        // Tenths candidate (nur wenn hi-byte ≠ 0 oder |raw| groß — sonst kollidiert mit [24,0]).
        let tenths: Double? = {
            guard data.count >= 2, let raw = Nb.i16(Data(data.prefix(2))) else { return nil }
            let t = RegisterScale.celsius(raw)
            guard t >= -20, t <= 90 else { return nil }
            // [45, 48] → i16=12333 → absurd; [24,0] → 2.4 — nur nutzen wenn hi≠0 und plausibel.
            if data[1] == 0 { return nil }
            return t
        }()

        // Offset-Pfad „unplausibel kalt“, Absolutbyte wirkt wie Raum-/Betriebtemp.
        if offset >= -10, offset < 15, absolute >= 15, absolute <= 45 {
            return BmsTempDecode(
                celsius: absolute,
                method: .absoluteByte,
                confidence: .uncertain,
                rawHex: hex,
                note: "Offset (byte−20)=\(String(format: "%.1f", offset))°C wirkte unplausibel kalt; Absolutbyte \(String(format: "%.1f", absolute))°C gewählt. Messwert nicht uneingeschränkt verifiziert."
            )
        }

        if offset >= -10, offset <= 80 {
            return BmsTempDecode(
                celsius: offset,
                method: .offsetMinus20,
                confidence: .high,
                rawHex: hex,
                note: "Interpretation byte−20 (DarknessBot/BMS-Map)."
            )
        }

        if let tenths {
            return BmsTempDecode(
                celsius: tenths,
                method: .tenthsI16,
                confidence: .uncertain,
                rawHex: hex,
                note: "Interpretation LE int16/10 °C."
            )
        }

        return nil
    }

    /// BMS 0x96: typisch zwei Sensoren. Siehe `decodeBmsTempDetailed`.
    static func decodeBmsTempC(_ data: Data) -> Double? {
        decodeBmsTempDetailed(data)?.celsius
    }

    /// Fahrzeug-SN (z. B. 1CGB…) vs. Modul-/MCU-Hardware-IDs (Z07…, Hex-MAC).
    private static func looksLikeVehicleSerial(_ value: String) -> Bool {
        let sn = value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard sn.count >= 10 else { return false }
        if sn.hasPrefix("1CG") || sn.hasPrefix("1EF") || sn.hasPrefix("N4G") || sn.hasPrefix("N2") {
            return true
        }
        // Alphanumerisch, beginnt mit Ziffer → oft Fahrzeug-ID
        if sn.first?.isNumber == true, sn.allSatisfy({ $0.isLetter || $0.isNumber }) {
            return true
        }
        return false
    }

    /// Odometer: BLE oft 0.001 km (Meter). Manche Boards liefern mm — plausibelste Skala wählen.
    private static func plausibleOdometerKm(_ data: Data) -> Double? {
        guard let raw = Nb.u32(data), raw > 0 else { return nil }
        let asMetres = Double(raw) / 1000.0          // 0.001 km units
        let asMillimetres = Double(raw) / 1_000_000.0
        // Typischer Scooter: 0…50 000 km
        if asMetres > 0, asMetres < 50_000 { return asMetres }
        if asMillimetres > 0, asMillimetres < 50_000 { return asMillimetres }
        if asMetres < 500_000 { return asMetres }
        return nil
    }

    /// Max G3 / x3: VCU 0x62 in 0.1 km (SHU / segMod).
    private static func g3TotalOdometerKm(_ data: Data) -> Double? {
        guard let raw = Nb.u32(data), raw > 0 else { return nil }
        let km = RegisterScale.g3TotalMileageKm(raw)
        // Plausibel: 0.1 … 50 000 km
        guard km >= 0.1, km < 50_000 else { return nil }
        return km
    }

    private static func markSoftUnlockIfNeeded(kmh: Double, into reading: inout IntegrityReading) {
        guard SoftUnlockSettings.isEnabledSnapshot() else { return }
        let threshold = SoftUnlockSettings.thresholdKmhSnapshot()
        if kmh >= threshold {
            reading.hiddenTuningDetected = true
        }
    }

    static func fields(for category: Category) -> [Spec] {
        fields.filter { $0.category == category }
    }
}
