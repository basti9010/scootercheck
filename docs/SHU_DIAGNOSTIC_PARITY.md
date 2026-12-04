# SHU Diagnostic Parity — ScooterCheck 5.0 Phase B

**Stand:** 2026-12-04  
**Rule:** Do **not** claim full ScooterHacking Utility (SHU) parity.  
**Sources:** Lawful store/wiki text, local IPA metadata (no protected-payload RE), prior in-repo SHU cross-checks, `/tmp/shu-analysis` string inventory (read-only feature naming).

## Artifact status

| Item | Status | Notes |
| --- | --- | --- |
| Exact IPA `utility-flutter-4.3.0-ios-adhoc.ipa` | **MISSING** | Not found under `/opt`, `/tmp`, `/agent`, `/home` |
| Equivalent IPA | **PRESENT** | `/tmp/shu-ipa/app.ipa` — `CFBundleIdentifier=sh.cfw.utility`, version `4.3.0`, build `79` |
| Luna https://luna.cfw.sh | **REACHABLE** | Version string `1.2.5`; unsupported-browser gate |
| Scootbatt APK | **MISSING** | Inventory only; Play listing used for claims |

## What “parity” means here

ScooterCheck targets **read-only diagnostic and forensic** overlap with SHU’s *information readout* surface — not flashing, SHFW install, AirLock pairing, unlock services, TEA key override, or settings writes observed in SHU strings.

## Diagnostic areas

| Area | Feature IDs | SHU evidence (lawful) | ScooterCheck | Parity grade |
| --- | --- | --- | --- | --- |
| Live telemetry | DIAG-LIVE-SPEED, DIAG-LIVE-POWER, DIAG-RANGE | Wiki: read scooter/controller/battery info; strings: dashboard / trip / readings | Enc2 dump + live poll (`DiagnosticMap.liveTelemetryFields`) | **PARTIAL → strong** on Enc2/x3; not SHU dashboard UX |
| Identity / SN | DIAG-SN-BOARDS | Wiki + strings | Multi-board SN on G3/legacy/Xiaomi maps | **PARTIAL** |
| Firmware versions | DIAG-FW-VERSIONS | Wiki + REGION_SHU cross-check | Nibble decode aligned to SHU on F3 fixture | **VERIFIED** for documented F3 case; not universal |
| Limits / gear | DIAG-LIMIT | SHU settings surface (write-capable) | Read-only VCU/DIS limits | **PARTIAL** (read only) |
| Battery pack | DIAG-BATT-* | Strings + wiki battery information | % / V / I / temp / cycles / remain / time-full on G3 map | **PARTIAL** |
| Per-cell BMS | DIAG-BATT-CELLS | SHU deep readout / competitor dashboards claim cells | `ShuDeepReadout` cell mV (G3 `0xA0`, G2 `0x40`); not first-class dump/UI everywhere | **PARTIAL** |
| Error codes | DIAG-ERROR-CODES | Wiki error-code docs; SHU readings | Raw error/warn registers; limited humanization | **PARTIAL** |
| Region | DIAG-REGION | SHU region UI strings (often write) | SN-derived original region; active region **not verified** | **PARTIAL / honest gap** |
| Board UID | DIAG-UID | Strings: device UID reads | Best-effort CTRL/MCU UID via `ShuDeepReadout`; not universal | **PARTIAL** |
| SHFW detect | DIAG-SHFW-DETECT | Core SHU product claim | Read-only marker / Cmd `0x31` probe in `ShuDeepReadout` — **no** install/configure | **PARTIAL** |
| FunBool / flags | DIAG-FUNBOOL | SHU security/flag register culture | `vcu_g3_fun*` / bool / encflag + deep FunBool | **IMPLEMENTED** |
| Trips / nav / map | TRIP-*, dashboard map | SHU trip storage + dashboard map strings | Investigation history + radar/find ≠ SHU trip recorder | **GAP** |
| Flash / SHFW / AirLock / TEA | FLASH-*, ANTI-THEFT, DIAG-TEA | Primary SHU differentiators | Intentionally **OUT_OF_SCOPE** (AirLock raw observational only) | **N/A — not a parity goal** |

## Explicit non-goals

- Full SHU UI or dashboard grid parity  
- Firmware flash / ZIPv3 / repo flash  
- SHFW install, profiles, passcodes  
- AirLock pairing / unlock distance calibration  
- Region write / serial rewrite  
- TEA/XTEA key override or unlock channel clients  
- Luna browser client reimplementation  

## Prior documented SHU cross-check (F3)

From `docs/REGION_SHU_FW_IDENTITY_P0.md`:

| Board | ScooterCheck (after fix) | SHU reference |
| --- | --- | --- |
| VCU | 1.6.1 | 1.6.1 |
| MCU primary | 2.4.0 | — |
| MCU feedback | 1.5.7 | 1.5.7 |
| BLE | 0.4.5 | 0.4.5 |
| BMS | 4.1.6.8 | 4.1.6.8 |
| Board UIDs | best-effort deep readout (PARTIAL) | shown in SHU |

`SHU_CROSS_VALIDATION_PASSED = partial` remains the honest gate. **No full SHU parity claim.**

## Parity summary

| Grade | Meaning |
| --- | --- |
| Strong partial | Live Enc2 readout metrics for KickScooter families with maps |
| Partial | FW identity, limits, errors, region (SN only), cells/UID/SHFW detect via deep readout |
| Gap | Consumer trip-dashboard UX, SoH grading, custom tiles |
| Out of scope | Flash, SHFW install, locks/writes, TEA |

**Verdict:** ScooterCheck is **not** SHU-equivalent. It overlaps SHU’s *read diagnostic* slice for supported Enc2/Xiaomi plaintext models and exceeds SHU in forensic dual-source / PDF integrity — while remaining behind on polished BMS health UX and consumer dashboard features.
