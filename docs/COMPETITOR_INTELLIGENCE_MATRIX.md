# Competitor Intelligence Matrix — ScooterCheck 5.0 Phase B

**Stand:** 2026-12-04  
**Scope:** Lawful public sources only (App Store / Play descriptions, official wiki pages, in-repo docs).  
**Not claimed:** Full ScooterHacking Utility (SHU) parity. No reverse-engineering of protected payloads beyond prior documented findings.

## Artifact inventory

| Artifact | Path / URL | Status |
| --- | --- | --- |
| SHU IPA exact name `utility-flutter-4.3.0-ios-adhoc.ipa` | searched `/opt` `/tmp` `/agent` `/home` | **MISSING** (exact filename) |
| SHU IPA equivalent (bundle `sh.cfw.utility` 4.3.0 / build 79) | `/tmp/shu-ipa/app.ipa` (SHA-256 `6eebdb6e61f0a15d52c0078be790a12852293e8956d0c4860b8e771ee6418518`) | **PRESENT** (renamed `app.ipa`; Flutter Runner) |
| Prior SHU string dump | `/tmp/shu-analysis/features.txt`, `all-strings.txt` | **PRESENT** (local analysis cache; not shipped in repo) |
| Scootbatt APK `com.basse.scootbatt` | searched same roots | **MISSING** |
| Luna web utility | https://luna.cfw.sh | **REACHABLE** (v1.2.5; browser gate: Chromium / Bluefy) |

## Status enum

| Status | Meaning |
| --- | --- |
| `NOT_ANALYZED` | Not inspected against lawful sources yet |
| `IDENTIFIED` | Feature/capability named from public claim or code path |
| `CLAIMED` | Competitor store/wiki claim only (not verified in ScooterCheck) |
| `DOCUMENTED` | Covered in ScooterCheck docs / prior SHU cross-check notes |
| `PARTIAL` | Present with known gaps or model limits |
| `IMPLEMENTED` | Present in ScooterCheck current codebase (read-only where applicable) |
| `VERIFIED` | Cross-checked against live readout / unit fixtures |
| `GAP` | Competitor has public claim; ScooterCheck lacks equivalent |
| `OUT_OF_SCOPE` | Write/flash/tune/lock — intentionally excluded |
| `BLOCKED` | Cannot proceed (missing artifact, egress, legal bound) |
| `MISSING` | Expected local artifact absent |
| `DISCONTINUED` | Vendor marks tool as legacy/discontinued |

## Competitors surveyed

| ID | Product | Platforms (public) | Primary sources |
| --- | --- | --- | --- |
| `shu` | ScooterHacking Utility | Android / iOS / desktop / web (`utility.cfw.sh`, Luna) | Wiki utility page; scooterhacking.org; local IPA Info.plist; prior `/tmp/shu-analysis` |
| `scootbatt` | Scootbatt | Android | [Play listing](https://play.google.com/store/apps/details?id=com.basse.scootbatt) |
| `darknessbot` | DarknessBot | iOS / Android / Watch | Store listings; `docs/DARKNESSBOT_PARITY.md` |
| `m365tools` | m365 Tools | Android | [Play listing](https://play.google.com/store/apps/details?id=app.peretti.m365tools) |
| `m365dash` | m365 Dashboard | Android (+ iOS m365Dash) | [Play listing](https://play.google.com/store/apps/details?id=adriandp.m365dashboard) |
| `ninedash` | Nine Dash | Android | [Play listing](https://play.google.com/store/apps/details?id=adriandp.ninedash) |
| `ninebot_iap` | Ninebot IAP (legacy) | Windows (UART/BLE legacy) | [SH wiki](https://wiki.scooterhacking.org/doku.php?id=ninebot_iap) — **safe diag only** |
| `segway_official` | Segway Mobility (ex Segway-Ninebot) | iOS / Android | App Store / Play + support pages |
| `xiaomi_home` | Xiaomi Home | iOS / Android | Play listing + product pages (vehicle plugin claims) |
| `scootercheck` | ScooterCheck | iOS | Repo code + `PROTOCOL_SOURCES.md` / forensic docs |

## Feature matrix (diagnostic / companion — read-oriented)

| Feature ID | Capability | SHU | Scootbatt | DarknessBot | m365 Tools | m365 Dash | Nine Dash | Official Segway | Xiaomi Home | ScooterCheck |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| DIAG-LIVE-SPEED | Live speed | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | IMPLEMENTED |
| DIAG-LIVE-POWER | Live power / U·I | IDENTIFIED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | PARTIAL | PARTIAL | PARTIAL | IMPLEMENTED |
| DIAG-BATT-PCT | Battery % | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | IMPLEMENTED |
| DIAG-BATT-VOLT | Pack voltage | IDENTIFIED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | PARTIAL | PARTIAL | IMPLEMENTED |
| DIAG-BATT-TEMP | Battery temperature | IDENTIFIED | PARTIAL | CLAIMED | CLAIMED | CLAIMED | CLAIMED | PARTIAL | PARTIAL | IMPLEMENTED |
| DIAG-BATT-CYCLES | Charge cycles | IDENTIFIED | CLAIMED | PARTIAL | CLAIMED | CLAIMED | CLAIMED | PARTIAL | PARTIAL | IMPLEMENTED |
| DIAG-BATT-CELLS | Per-cell voltages | IDENTIFIED | CLAIMED | PARTIAL | CLAIMED | CLAIMED | CLAIMED | NOT_ANALYZED | PARTIAL | PARTIAL |
| DIAG-BATT-HEALTH | Battery health grade | PARTIAL | CLAIMED (2.0) | PARTIAL | PARTIAL | CLAIMED | PARTIAL | PARTIAL | CLAIMED | GAP |
| DIAG-BATT-CHARGE-ETA | Charge time estimate | PARTIAL | CLAIMED | CLAIMED | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL |
| DIAG-RANGE | Remaining range | IDENTIFIED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | IMPLEMENTED |
| DIAG-ODO | Odometer | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | IMPLEMENTED |
| DIAG-TRIP | Trip distance/time | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | IMPLEMENTED |
| DIAG-PEAK-SPEED | Trip / stored peak | IDENTIFIED | PARTIAL | CLAIMED | CLAIMED | CLAIMED | CLAIMED | PARTIAL | PARTIAL | IMPLEMENTED |
| DIAG-AVG-SPEED | Average speed | IDENTIFIED | PARTIAL | CLAIMED | CLAIMED | CLAIMED | CLAIMED | PARTIAL | PARTIAL | IMPLEMENTED |
| DIAG-LIMIT | Configured speed limit | CLAIMED | PARTIAL | CLAIMED | CLAIMED | PARTIAL | PARTIAL | CLAIMED | CLAIMED | IMPLEMENTED (read) |
| DIAG-FW-VERSIONS | ESC/VCU/MCU/BLE/BMS FW | CLAIMED | PARTIAL | PARTIAL | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | VERIFIED (G3/F3) |
| DIAG-SN-BOARDS | Multi-board serials | CLAIMED | PARTIAL | PARTIAL | CLAIMED | CLAIMED | CLAIMED | PARTIAL | PARTIAL | IMPLEMENTED |
| DIAG-ERROR-CODES | Error / warn codes | CLAIMED | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | CLAIMED | CLAIMED | PARTIAL |
| DIAG-CTRL-TEMP | Controller temperature | IDENTIFIED | PARTIAL | CLAIMED | CLAIMED | CLAIMED | CLAIMED | PARTIAL | PARTIAL | IMPLEMENTED |
| DIAG-REGION | Region / locale identity | IDENTIFIED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | PARTIAL | PARTIAL | PARTIAL |
| DIAG-UID | Device / chip UID | IDENTIFIED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | PARTIAL |
| DIAG-SHFW-DETECT | Detect SHFW present | CLAIMED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | OUT_OF_SCOPE | OUT_OF_SCOPE | PARTIAL |
| DIAG-FUNBOOL | FunBool / security flags | IDENTIFIED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | IMPLEMENTED |
| DIAG-TEA | TEA / cipher service | IDENTIFIED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | OUT_OF_SCOPE |
| TRIP-RECORD | Trip logging + graphs | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | PARTIAL | PARTIAL |
| TRIP-MAP | GPS trip map | CLAIMED | PARTIAL | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | PARTIAL | PARTIAL |
| DASHBOARD-CUSTOM | Custom live dashboard tiles | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | PARTIAL | PARTIAL | GAP |
| MAINT-REMINDERS | Maintenance reminders | PARTIAL | CLAIMED | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | PARTIAL | GAP |
| ANTI-THEFT-LOCK | App lock / AirLock | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | OUT_OF_SCOPE |
| FLASH-FW | Flash stock/custom FW | CLAIMED | OUT_OF_SCOPE | CLAIMED | OUT_OF_SCOPE | OUT_OF_SCOPE | OUT_OF_SCOPE | CLAIMED | CLAIMED | OUT_OF_SCOPE |
| FLASH-SHFW | Install/configure SHFW | CLAIMED | OUT_OF_SCOPE | OUT_OF_SCOPE | OUT_OF_SCOPE | OUT_OF_SCOPE | OUT_OF_SCOPE | OUT_OF_SCOPE | OUT_OF_SCOPE | OUT_OF_SCOPE |
| SETTINGS-WRITE | Write speed/KERS/cruise | CLAIMED | OUT_OF_SCOPE | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | CLAIMED | OUT_OF_SCOPE |
| FORENSIC-DUAL-SOURCE | BLE ↔ firmware dual-source | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | IMPLEMENTED |
| FORENSIC-PDF | Prosecutor-style PDF / integrity | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | NOT_ANALYZED | PARTIAL | NOT_ANALYZED | IMPLEMENTED |
| UNIVERSAL-GATT | Unknown scooter GATT/DIS | NOT_ANALYZED | NOT_ANALYZED | PARTIAL | PARTIAL | PARTIAL | PARTIAL | OUT_OF_SCOPE | OUT_OF_SCOPE | IMPLEMENTED |
| NINEBOT-IAP-UART | Legacy UART IAP | DISCONTINUED | — | — | — | — | — | — | — | OUT_OF_SCOPE |

## ScooterCheck intentional strengths

1. Read-only forensic posture — no flash / no speed-write parity goals.
2. Dual-source + PDF integrity.
3. Enc2 G3/x3 native maps for Max G3 / F3 Pro / GT3.
4. Universal diagnosis tiers without fake online hits.

## Top gaps vs SHU / Scootbatt

See `docs/SCOOTERCHECK_GAP_ANALYSIS.md` and `docs/SHU_DIAGNOSTIC_PARITY.md`.

## Source footnotes

1. SHU wiki: https://wiki.scooterhacking.org/doku.php?id=utility  
2. Scootbatt Play (fetched 2026-12-04).  
3. DarknessBot stores + `docs/DARKNESSBOT_PARITY.md`.  
4. m365 Tools / m365 Dashboard / Nine Dash Play descriptions.  
5. Ninebot IAP discontinued wiki page.  
6. Segway Mobility / Xiaomi Home public claims.  
7. In-repo: `PROTOCOL_SOURCES.md`, `UNIVERSAL_SCOOTER_DIAGNOSIS.md`, `REGION_SHU_FW_IDENTITY_P0.md`.
