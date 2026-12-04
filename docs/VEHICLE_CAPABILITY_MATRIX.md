# Vehicle Capability Matrix — ScooterCheck (code-backed)

**Stand:** 2026-12-04  
**Basis:** `ScooterProfile` / `ScooterFamily` in `Integrity/Models.swift`, `DiagnosticMap.swift`, `XiaomiDiagnosticMap.swift`, `UNIVERSAL_SCOOTER_DIAGNOSIS.md`, `PROTOCOL_SOURCES.md`.  
**Honesty rule:** statuses are about *current tree* capability — not marketing aspiration.

## Status keys (vehicle × capability)

| Status | Meaning |
| --- | --- |
| `IMPLEMENTED` | Dedicated read path / register map in code |
| `PARTIAL` | Family covered via shared map with known limits |
| `IDENTIFIED` | Model known in profile/catalog; map incomplete |
| `NOT_ANALYZED` | Named elsewhere / public sources exist; no ScooterCheck map work |
| `BLOCKED` | Protocol encryption / missing auth prevents readout |
| `GAP` | Expected for family but missing |
| `OUT_OF_SCOPE` | Intentionally not supported |

## Register-map routing (code)

| Condition | Map used |
| --- | --- |
| `usesG3RegisterMap` (`maxG3`, `ninebotF3`, `gt3`) | G3/x3 Enc2 fields (`g3Identity/Limit/History/Battery/Status/Live`) |
| Other Ninebot Enc2 families | Legacy DIS/MCU/BMS/VCU `DiagnosticMap.fields` |
| `xiaomiClassic` | `XiaomiDiagnosticMap` plaintext 55 AA |
| `xiaomiRecent` | Same Xiaomi map attempted; **often 55 AB → blocked/limited** |
| Unknown brands | Universal diagnosis: GATT/DIS or research hint only |

Note: No separate G2/D register-map flags on this tip — G2/D/E/F/ZT3 share legacy Enc2 field list when not G3-routed.

## Family matrix

| Family | Profiles | Protocol | Identity SN | FW versions | Limits | Live telem. | Battery pack | Cells | FunBool | Peak/ODO | Errors | Forensic dual-source | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Max G3 / MAX3 | D/E/US | Enc2 | IMPLEMENTED | IMPLEMENTED | IMPLEMENTED | IMPLEMENTED | IMPLEMENTED | PARTIAL | IMPLEMENTED | IMPLEMENTED | PARTIAL | IMPLEMENTED | Deepest native map; deep cells `0xA0` |
| F3 / F3 Pro | D/E | Enc2 (G3 map) | IMPLEMENTED | VERIFIED (fixture) | IMPLEMENTED | IMPLEMENTED | IMPLEMENTED | PARTIAL | IMPLEMENTED | IMPLEMENTED | PARTIAL | IMPLEMENTED | SHU version cross-check documented |
| GT3 | D/E | Enc2 (G3 map) | IMPLEMENTED | PARTIAL | IMPLEMENTED | IMPLEMENTED | IMPLEMENTED | PARTIAL | IMPLEMENTED | IMPLEMENTED | PARTIAL | PARTIAL | No dedicated stock FW catalog |
| ZT3 Pro | D/E | Enc2 legacy map | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | Profile + handshake tip; deep best-effort |
| Max G2 | D/E | Enc2 legacy | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | Shared legacy map; G2 cells in dump/deep |
| Max G30 | D/E | Enc2 legacy | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | GAP | GAP | PARTIAL | PARTIAL | PARTIAL | Classic DIS-oriented |
| F2 / F-Serie | D/E | Enc2 legacy | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | GAP | GAP | PARTIAL | PARTIAL | PARTIAL | Proto2 variants may differ |
| E-Serie | D/E | Enc2 legacy | IDENTIFIED | IDENTIFIED | IDENTIFIED | PARTIAL | PARTIAL | GAP | GAP | PARTIAL | PARTIAL | PARTIAL | Coarse family |
| D-Serie | D/E | Enc2 legacy | IDENTIFIED | IDENTIFIED | IDENTIFIED | PARTIAL | PARTIAL | PARTIAL | GAP | PARTIAL | PARTIAL | PARTIAL | Coarse; cells via G2 best-effort |
| Xiaomi classic | D/E | 55 AA | IMPLEMENTED | IMPLEMENTED | IMPLEMENTED | IMPLEMENTED | PARTIAL | PARTIAL | OUT_OF_SCOPE | IMPLEMENTED | PARTIAL | PARTIAL | Cells in dump path per BLE audit |
| Xiaomi 3/4 | D/E | often 55 AB | PARTIAL | PARTIAL | BLOCKED/PARTIAL | BLOCKED/PARTIAL | BLOCKED/PARTIAL | GAP | OUT_OF_SCOPE | BLOCKED/PARTIAL | PARTIAL | PARTIAL | Encryption without keys = honest limit |
| P65 / ST2 / GT1/GT2 | — | Enc2 (public maps) | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | Listed in `PROTOCOL_SOURCES` as next read-only maps |
| Navee | — | proprietary | IDENTIFIED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | OUT_OF_SCOPE | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | Detection + codec partial |
| KuKirin / Vsett / Dualtron / SoFlow | — | closed / incomplete | IDENTIFIED | NOT_ANALYZED | NOT_ANALYZED | GATT only | NOT_ANALYZED | NOT_ANALYZED | OUT_OF_SCOPE | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | `researchHintOnly` / GATT |

## Capability detail — G3 map (Max G3 / F3 / GT3)

| Feature ID | Spec IDs (examples) | Status |
| --- | --- | --- |
| DIAG-LIVE-SPEED | `vcu_g3_speed` | IMPLEMENTED |
| DIAG-LIMIT | `vcu_g3_maxspd`, `edmax`, gears | IMPLEMENTED |
| DIAG-PEAK-SPEED | `dis_trip_max` (DIS 0x24) | IMPLEMENTED |
| DIAG-ODO | `vcu_g3_odo` (0.1 km) + DIS fallback | IMPLEMENTED |
| DIAG-RANGE | `vcu_g3_remain` | IMPLEMENTED |
| DIAG-TRIP | `vcu_g3_trip`, runtime/ridetime | IMPLEMENTED |
| DIAG-BATT-PCT | `vcu_g3_battery`, `bms_g3_soc` | IMPLEMENTED |
| DIAG-BATT-VOLT | `bms_g3_voltage` 0x8C | IMPLEMENTED |
| DIAG-LIVE-POWER | current + derived power path | IMPLEMENTED |
| DIAG-BATT-TEMP | `bms_g3_temp` | IMPLEMENTED |
| DIAG-BATT-CYCLES | `bms_g3_cycles` | IMPLEMENTED |
| DIAG-BATT-CHARGE-ETA | `bms_g3_timefull` | PARTIAL |
| DIAG-BATT-CELLS | Deep `0xA0` / 26 B via `ShuDeepReadout` | PARTIAL |
| DIAG-FW-VERSIONS | `g3_*_fw` (+ BMS four-nibble) | IMPLEMENTED |
| DIAG-FUNBOOL | `vcu_g3_fun*` / bool / encflag + deep | IMPLEMENTED |
| DIAG-ERROR-CODES | `vcu_g3_error` / alarm | PARTIAL |
| DIAG-UID | Deep CTRL/MCU UID best-effort | PARTIAL |
| DIAG-SHFW-DETECT | Deep marker + Cmd `0x31` (read-only) | PARTIAL |
| DIAG-REGION | SN prefix only | PARTIAL |

## Capability detail — Xiaomi classic

| Feature ID | Status |
| --- | --- |
| DIAG-SN-BOARDS | IMPLEMENTED (ESC/BLE/BMS) |
| DIAG-LIVE-SPEED / AVG / PEAK | IMPLEMENTED |
| DIAG-LIMIT | IMPLEMENTED |
| DIAG-ODO / TRIP / RANGE | IMPLEMENTED |
| DIAG-FW-VERSIONS | IMPLEMENTED |
| DIAG-BATT-PCT / VOLT / CYCLES / capacity | IMPLEMENTED / PARTIAL |
| DIAG-BATT-CELLS | PARTIAL (dump path; not structured health UI) |
| DIAG-ERROR-CODES | PARTIAL (raw) |
| Motor/frame temp | IMPLEMENTED |
| Lock status **read** | IMPLEMENTED (display only; no write) |

## Universal / unknown vehicles

| Tier | Status | Capability |
| --- | --- | --- |
| `fullNative` | IMPLEMENTED | Ninebot Enc2 / Xiaomi plaintext via `BleClient` |
| `gattReadonly` | IMPLEMENTED | SIG Device Information Service only |
| `researchHintOnly` | IMPLEMENTED | Manufacturer hint; no fake metrics |
| `none` | IMPLEMENTED | Explicit unsupported |

## Competitor vehicle coverage (public claims — not ScooterCheck)

| Competitor | Claimed families (summary) |
| --- | --- |
| SHU | Xiaomi M365 family; Ninebot ES/E2x/E4x/Max/T15/F-series (+ wider Utility V4 set per community wiki) |
| Scootbatt | Ninebot ESx/E2x/E4x, Max, F, T15, D, P100, E2, GT2, G2; Xiaomi M365 / 3 / Pro / Pro2 / 1S / Essential |
| DarknessBot | Broad KickScooter list incl. G3/GT3/F3/ZT3 + many non-scooter EV brands |
| m365 Dashboard | Classic Xiaomi + many Ninebot; partial ZT3/G3/F3/GT3 via cloud key |
| m365 Tools | Classic Xiaomi + G30/G2/F2/E2 class (FW version caveats) |
| Nine Dash | ES1/ES2/G30 class |
| Segway Mobility / Xiaomi Home | Own fleets; OTA + consumer status |

## Honest summary

- **Best coverage:** Max G3, F3 Pro, GT3 (shared x3 map) + Xiaomi plaintext classics.  
- **Coarse but present:** ZT3, G2, G30, F/E/D via legacy Enc2 list.  
- **Systematic remaining gaps:** SoH grading (`DIAG-BATT-HEALTH`), polished error catalogs, first-class cell/UID UX (deep path exists).  
- **Blocked:** Xiaomi encrypted 55 AB without keys — do not pretend otherwise.  
- **Not analyzed as ScooterCheck maps:** P65, ST2, GT1/GT2, many Dualtron-class brands (see `PROTOCOL_SOURCES.md`).  
- **Not claimed:** full SHU parity.
