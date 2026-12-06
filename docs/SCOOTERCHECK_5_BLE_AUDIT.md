# ScooterCheck 5.0 — BLE / Session / Read-Only Safety Audit

**Role:** Bluetooth Specialist  
**Scope:** BleWriteGate, central leases, Enc2 session lifecycle, dump/live paths, diagnostic maps, ScooterProfile flags, Live↔investigation coexistence, battery register inventory.  
**Constraint:** Read-only diagnosis only. No write / flash / unlock / limit-change recommendations.

---

## Executive verdict

| Area | Status |
|------|--------|
| **BleWriteGate** | **DEFAULT-DENY** — compile-time allowlist; `allowVehicleManipulation` hard-`false` |
| Session leases | Exclusive `BleClient` + secondary GATT/capability leases; tested |
| Enc2 dump reuse | Requires `alive ∧ hasCrypto ∧ peripheralConnected` |
| Dump coverage | Enc2 (G3/G2/D/legacy), Proto2 plain, Xiaomi 55 AA |
| SoH (`batteryHealth`) | Field exists; **never filled from BLE** (demo fixtures only) |
| Live + investigation | Shared `pendingContinuation` / `reading` mutation under live poll — race hazards |

**Deliverable focus:** safe read-only capability gaps for battery / live / config vs explicitly OUT_OF_SCOPE writes.

---

## 1. BleWriteGate — allowlist & default-deny

**Source:** `ios/ScooterCheck/ScooterCheck/Ninebot/BleWriteGate.swift`  
**Tests:** `BleWriteGateTests`, `WriteDisableRegressionTests`

### Status: DEFAULT-DENY (PASS)

- `BleWriteGate.allowVehicleManipulation` is a hardcoded `false` getter — not backed by `UserDefaults` or any runtime toggle.
- Allowlist (only these return `true` from `authorize` / `isAllowed`):
  1. `enc2Auth` — Enc2 `SET_PWD` / auth pairing (session establishment)
  2. `identifyFind` — Ninebot playSound / lookingForScooter beep
  3. `capabilityAlert` — GATT Immediate Alert (Find Me)
  4. `capabilityNordicLed` — documented Nordic LED locate blink
- Denied: `vehicleManipulation`, `unknown` (and anything not listed).
- SoftUnlock is documented as **observational only** — must not receive a write purpose that authorizes vehicle-affecting ops.
- Call sites that build `Nb.writeU16` / `Nb.writeBytes` for identify/auth/capability **must** call `authorize` first. Encrypted UART **read** frames also use `CBPeripheral.writeValue` as transport; those are not manipulation purposes.
- Parallel defense: `NaveeProtocol.isForbiddenWrite` blocks lock/limit/DFU-family cmds (regression-tested).

### OUT_OF_SCOPE (never recommend / never allowlist)

- Unlock / Soft-Unlock as BLE write
- Speed-limit / gear / mode writes
- Firmware flash / DFU / restore
- Password change beyond Enc2 session handshake
- Xiaomi 55 AB decrypt / unlock
- Navee unbind / lock / cruise / custom speed / setParams

---

## 2. BLECentralCoordinator / Enc2SessionLifecycle / leases

### BLECentralCoordinator (`BLEIdentity/BLECentralCoordinator.swift`)

Serializes `BleClient` (restore-ID central) vs secondary centrals:

| Owner | API |
|-------|-----|
| `bleClient` | `beginBleClientExclusive()` / `endBleClientExclusive()` — preempts secondary |
| `gattDeepAnalysis` | `acquire` / `release` |
| `capabilityService` | `acquire` / `release` |

Rules:

- Secondary `acquire` fails with `LeaseError.busy` if BleClient exclusive or another secondary holds the lease.
- `secondaryConnectAllowed` must be re-checked before `central.connect`.
- BleClient `connect` begins exclusive; `resetSession` / connect failure ends exclusive.
- Wired in `BLECapabilityService` and `BLEGattDeepAnalysis`.

**Hazard:** Preemption sets exclusive while a secondary may still be mid-probe. Secondaries check `secondaryConnectAllowed` at connect time; long-running secondary work should also poll `isBleClientExclusive` and abort (documented intent; ensure all cancel paths release).

### Enc2SessionLifecycle (`Ninebot/Enc2SessionLifecycle.swift`)

```
isAuthenticatedForDump ⇔ alive ∧ hasCrypto ∧ peripheralConnected
```

- Handshake success → `markingHandshakeSucceeded()`.
- Disconnect / `resetSession` → `invalidated()` (no dump reuse without re-handshake).
- `BleClient.refreshEnc2LifecycleConnection()` clears crypto if peripheral not connected.

**Reuse path:** Identify then dump on same device skips handshake when `isAuthenticatedForDump` (`connectAndIdentify`, `handshakeAndDump`).

---

## 3. BleClient dump paths, live poll, probeDeepStatus

**Source:** `Ninebot/BleClient.swift`

### Stack selection (`handshakeThen`)

1. **Nordic Enc2 Gen2** if `prefersNordicEnc2Gen2` or name heuristics (`1C…`, `1EF…`, ZT3, MAXG2, …) — requires Nordic UART pipe.
2. Else **Proto2 plain** first when `prefersProto2Plain` (G30 / F / E).
3. Else ordered probe: Xiaomi 55 AA → Enc2 (Nordic then Ninebot custom UART).
4. Enc2 fail → Proto2 retry for Proto2 families.
5. Encrypted Xiaomi (55 AB) → fail with clear message (no decrypt).

### Enc2 `dump()`

- Board probe (`probeG3Boards` / `probeLegacyBoards`), length-mode detect (u16LE ↔ u8).
- Iterates `DiagnosticMap.fields(for: dumpProfileHint)` with per-board fail skip.
- Empty G3 dump → SN-mode retry (prefix specs).
- Then **`probeDeepStatus`** (SHU-parity, read-only).
- Seeds live snapshot; **`startLiveTelemetryPolling()`** (~1 s).

### `probeDeepStatus` (Enc2)

Per `ShuDeepLayout.forProfile`:

| Probe | Notes |
|-------|--------|
| rRand / SHFW marker | CFW detection |
| SHFW cmd `0x31` | Response-only; no flash |
| CTRL/VCU + MCU CPU-ID | Hex UIDs |
| FunBool / FunBool2–4 / encryptionFlag | Status flags |
| Lock/Pwd register | Presence only (read) |
| AirLock BLE cmd `0x6F`/`0x6E` | ConnectMode + RSSI raw |
| BMS cell mV | Layout cell register |

### Proto2 `dumpProto2`

- Klartext `5A A5` + XOR checksum; no AES.
- Uses **same** `DiagnosticMap.fields(for:)` as Enc2 for the profile (G30 → legacy map).
- Deep: best-effort rand / CPU-ID / cells only (no AirLock/SHFW cmd path).
- Live: `pollProto2LiveOnce` on legacy/G2/D/G3 live field lists as profile dictates.

### Xiaomi `dumpXiaomi`

- `XiaomiDiagnosticMap.fields` over ESC/BLE/BMS.
- Deep: lock presence + cells from dump apply.
- Live: `XiaomiDiagnosticMap.liveFields`.
- 55 AB → explicit unsupported failure.

### Live poll mechanics

- Enc2: requires `crypto`, connected, `phase == .done`; else stops.
- Each tick: `DiagnosticMap.apply(..., into: &reading)` **mutates the dump reading** while live.
- Single-flight `pendingContinuation` / `bleRequestSerial` for all UART I/O.

---

## 4. DiagnosticMap + ShuDeepReadout + XiaomiDiagnosticMap

### Profile → map (`DiagnosticMap.fields(for:)`)

| Flag | Families | Map |
|------|----------|-----|
| `usesG3RegisterMap` | maxG3, F3, GT3, ZT3 Pro | g3* fields |
| `usesG2RegisterMap` | maxG2 | g2* fields |
| `usesDRegisterMap` | ninebotD | d* fields |
| else | G30 / F / E / fallback | legacy DIS/MCU/BMS |

Live: `liveTelemetryFields(for:)` → g3/g2/d/legacy compact lists.

### Battery / live register inventory (what already exists)

#### G3 / x3 (`bmsG3` 0x07, `vcuG3` 0x16)

| Signal | Spec / register | Dump | Live | Deep |
|--------|-----------------|------|------|------|
| SoC % | `vcu_g3_battery` 0x55 / `bms_g3_soc` 0x8F | ✓ | SoC via VCU | — |
| Pack V | `bms_g3_voltage` **0x8C** (literal) | ✓ | ✓ | — |
| Current | `bms_g3_current` 0x8D | ✓ | ✓ | — |
| Temp | `bms_g3_temp` 0x96 | ✓ | ✓ | — |
| Cycles | `bms_g3_cycles` **0x59** (literal) | ✓ | — | — |
| Remain mAh | `bms_g3_remain_cap` 0x8A | ✓ decode | — | — |
| Max power / time-to-full | 0x82 / 0x94 | ✓ | — | — |
| Cells mV | BMS **0xA0** (26 B) | — | — | ✓ |
| Design mAh | — | ✗ | ✗ | ✗ |
| SoH % | — | ✗ | ✗ | ✗ |

#### Max G2

| Signal | Register | Dump | Live | Deep |
|--------|----------|------|------|------|
| SoC | CTRL 0x22 | ✓ | ✓ | — |
| V / I / Temp | BMS 0x34 / 0x33 / 0x35 | ✓ | ✓ | — |
| Cycles | BMS 0x1B | ✓ | — | — |
| Remain mAh | BMS 0x8A | ✓ | — | — |
| Cells | BMS 0x40 (20 B) | ✓ dump + deep | — | ✓ |
| Design / SoH | — | ✗ | ✗ | ✗ |

#### D-Serie

| Signal | Dump | Live | Deep |
|--------|------|------|------|
| SoC / V / I | ✓ | ✓ | — |
| Cycles | ✓ (`Nb.Register.cycleCount`) | — | — |
| BMS temp | ✗ | ✗ | ✗ |
| Cells | ✗ dump map | — | ✓ (G2 cell reg best-effort) |
| Remain/design/SoH | ✗ | ✗ | ✗ |

#### Legacy (G30 / F / E / Proto2 default)

| Signal | Dump | Live |
|--------|------|------|
| SoC (DIS + BMS) | ✓ | DIS % |
| Voltage | ✓ | ✓ |
| Cycles / remain / design mAh | ✓ raw decode | — |
| Current / BMS temp | ✗ | ✗ (live has MCU ctrl temp) |
| Cells | via Proto2/Enc2 deep layout 0x40 | — |
| Power (DIS 0xBD) | ✓ | ✓ |

**Apply gap:** `bms_remain` / `bms_design` / `bms_g3_remain_cap` are decoded for raw register display but **not** mapped into structured `IntegrityReading` capacity fields (none exist). `chargeCycles` is applied; `batteryHealth` is not.

#### Xiaomi classic

| Signal | Dump | Live |
|--------|------|------|
| SoC / V / cycles / remain / design | ✓ | SoC + V |
| Cells 0x40 | ✓ | — |
| BMS current / BMS temp | ✗ | ✗ |
| Live temp | — | **maps `esc_motor_temp` → `batteryTempC`** (mislabel) |

### ShuDeep layouts

- G3: VCU/BMSG3, cells 0xA0/26, AirLock 0x6F, funBool 0x1D–0x1F + 0x2F, enc 0xE8  
- G2: MCU/BMS, cells 0x40/20, AirLock 0x6E  
- D: MCU/BMS, cells via G2 0x40 best-effort  
- Legacy fallback: MCU/BMS, cells 0x40  

---

## 5. ScooterProfile protocol flags

**Source:** `Integrity/Models.swift`

| Flag | True for | Effect |
|------|----------|--------|
| `usesNinebotEnc2` | All Ninebot families | Enc2-capable family |
| `usesG3RegisterMap` | maxG3, F3, GT3, ZT3 | x3 VCU/BMS map |
| `usesG2RegisterMap` | maxG2 | CTRL 0x20 map |
| `usesDRegisterMap` | ninebotD | D CTRL offsets |
| `prefersProto2Plain` | maxG30, F, E | Proto2 before Enc2 |
| `prefersNordicEnc2Gen2` | G3/F3/ZT3/GT3/G2/D | Nordic UART + Gen2 first |

Xiaomi profiles: no Enc2; classic plaintext only. Recent Xiaomi may be 55 AB → unsupported.

---

## 6. Race / reconnect hazards (Live + investigation)

| # | Hazard | Severity | Safe hardening (read-only) |
|---|--------|----------|----------------------------|
| 1 | Live poll and a new `dump()`/`handshakeAndDump` share one `pendingContinuation` — overlapping UART until `phase != .done` stops poll | High | Cancel live **before** starting dump/handshake; await task end |
| 2 | Live poll **mutates** `reading` after forensic snapshot may be taken for investigation | High | Snapshot/freeze `IntegrityReading` when attaching to investigation; live only updates `liveTelemetry` |
| 3 | `ensureWatchScanRunning` / `ensureRadarScanRunning` allow start when `phase == .done` → flips phase to `.scanning` → live stops; scan while still connected | Med | Do not start watch/radar scan while peripheral connected + live active; or disconnect first |
| 4 | Enc2 session reuse after identify without re-verify peripheral identity beyond device id | Med | Keep id check; invalidate on name/MAC mismatch |
| 5 | BleClient exclusive preempts secondary mid-GATT | Med | Secondary loops must observe `isBleClientExclusive` and release |
| 6 | Proto2 live loop keyed on `isLiveTelemetryActive` only (not `phase == .done`) | Low | Align with Enc2 guard |
| 7 | Reconnect after unexpected disconnect: lifecycle invalidated, but UI may still show last `reading`/`liveTelemetry` | Low | Clear or badge stale telemetry on invalidate |
| 8 | Investigation firmware path concurrent with BLE dump — no BLE lease conflict if no second central; UX may imply dual “active” sessions | Low | UI: single active BLE owner banner |

**Never** “fix” races by writing vehicle registers.

---

## 7. Safe battery registers — summary

### Already read (by family)

- **Universal-ish:** SoC %, pack voltage, charge cycles (G3/G2/D/legacy/Xiaomi).
- **Modern Enc2 (G3/G2):** pack current, BMS temp, remain capacity (mAh), G2 cells in dump; G3 cells in deep.
- **Legacy/Xiaomi:** remain + design capacity (mAh) in dump; Xiaomi cells in dump.
- **Derived:** power ≈ U·I when both present (G3/G2/D); DIS power register on legacy.

### Missing / incomplete (SAFE read-only gaps)

See Top 10 below. **SoH:** `IntegrityReading.batteryHealth` is Analyzer-demo only — no BLE path populates it. A safe approach is compute from remain/design when both reads succeed (document confidence), not invent a vendor SoH write API.

---

## 8. Capability gaps

### SAFE read-only (candidates to close)

1. Populate structured capacity + **computed SoH** from existing remain/design reads.  
2. Add G3 **design capacity** read (documented BMS register) + apply remain/design into reading.  
3. Promote G3 **cell mV** into dump battery fields (already deep 0xA0).  
4. Xiaomi: BMS **current** + **temp** reads; fix live temp mapping (motor ≠ battery).  
5. D-Serie: BMS **temp** + cells in dump map; remain/design if confirmed.  
6. Legacy Proto2/Enc2: BMS **current** + **temp** in dump/live (DarknessBot parity).  
7. Live: optional slow poll for cycles / cell imbalance / SoH (read-only).  
8. Freeze dump `reading` when binding to investigation; live-only channel for dashboard.  
9. Stop live before any re-dump / re-handshake; don’t start radar/watch scan over `phase == .done` while connected.  
10. Name G3 literals `0x8C` / `0x59` / `0x8F` in `Nb.G3Register` for auditability.

### OUT_OF_SCOPE writes (do not implement)

- Unlock, soft-unlock commands, lock clear  
- Speed limit / gear / region / funBool **writes**  
- DFU / flash / SHFW install / restore  
- Enc2 password change UX beyond session auth  
- Xiaomi encrypted session / unlock  
- Navee forbidden write family  
- Any “fix by writing and reading back”

---

## Top 10 safe gaps (battery / live / config)

1. **SoH / `batteryHealth` from BLE** — compute from remain÷design when both present; surface confidence; stop leaving field demo-only.  
2. **G3 design capacity** — pair with existing `bms_g3_remain_cap` for health math.  
3. **G3 cells in dump map** — first-class battery category (deep already reads 0xA0).  
4. **Apply mAh into `IntegrityReading`** — remain/design today are raw-only.  
5. **Xiaomi BMS current + temp** — fill live power and true battery temperature.  
6. **Fix Xiaomi live temp** — stop assigning motor temp to `batteryTempC`.  
7. **D-Serie BMS temp + cells in dump** — align with G2 battery depth.  
8. **Legacy current + BMS temp** — live dashboard for G30/F/E Proto2.  
9. **Live↔dump isolation** — snapshot reading for investigation; cancel live before re-dump.  
10. **Config/status completeness** — Proto2 deep parity (funBool/enc flag) as reads only; document G3 register constants.

---

## Write-gate status (one-liner)

**DEFAULT-DENY with fixed allowlist `{enc2Auth, identifyFind, capabilityAlert, capabilityNordicLed}`; `allowVehicleManipulation ≡ false`; vehicleManipulation/unknown denied; SoftUnlock observational only.**

---

## Key source files

| File | Role |
|------|------|
| `Ninebot/BleWriteGate.swift` | Write purpose gate |
| `BLEIdentity/BLECentralCoordinator.swift` | Central leases |
| `Ninebot/Enc2SessionLifecycle.swift` | Enc2 dump-auth state |
| `Ninebot/BleClient.swift` | Connect, handshake, dump, live, deep |
| `Ninebot/DiagnosticMap.swift` | Ninebot register maps + decode/apply |
| `Ninebot/ShuDeepReadout.swift` | Deep layouts + cell parse |
| `Xiaomi/XiaomiDiagnosticMap.swift` | Xiaomi dump/live |
| `Ninebot/LiveTelemetry.swift` | Live snapshot apply |
| `Integrity/Models.swift` | ScooterProfile flags + reading fields |
| `*BleWriteGateTests*`, `*WriteDisableRegressionTests*`, `*Enc2SessionLifecycleTests*`, `*BLECentralCoordinatorTests*` | Safety regressions |

---

*Audit date: 2026-12-04. ScooterCheck 5.0 BLE safety baseline — read-only.*
