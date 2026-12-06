# ScooterCheck Gap Analysis — Phase B Competitor Intelligence

**Stand:** 2026-12-04  
**Baseline code:** Enc2 `DiagnosticMap`, `ScooterProfile`, Xiaomi plaintext map, universal diagnosis, forensics.  
**Comparators:** SHU (primary), Scootbatt (battery/ride companion), DarknessBot / m365* (dashboard class).

## Method

1. Inventory lawful competitor claims (stores, wiki, product pages).  
2. Map ScooterCheck capabilities from code + existing docs.  
3. Classify each gap as `P0` / `P1` / `P2` or `OUT_OF_SCOPE`.  
4. Never invent register maps or claim SHU parity.

## Artifact blockers

| Blocker | Status | Impact |
| --- | --- | --- |
| Exact SHU IPA filename | MISSING | Does not block Phase B; equivalent IPA present as `/tmp/shu-ipa/app.ipa` |
| Scootbatt APK | MISSING | Feature claims from Play only; no binary inventory |
| Luna | REACHABLE | Web companion available for future UX observation (browser-gated) |

## Top gaps vs SHU

| Priority | Feature ID | Gap | Why it matters | Suggested direction |
| --- | --- | --- | --- | --- |
| P0 | DIAG-BATT-HEALTH | SoH / health grade never filled from BLE (`batteryHealth` demo-only) | Scootbatt 2.0 claims health grading; BLE audit Top gap | Compute transparent health from remain÷design when both present; provenance tags |
| P0 | DIAG-BATT-CELLS | Cells only via deep path; not first-class dump/UI | Forensic battery integrity + Scootbatt/m365 Dash pressure | Promote G3 `0xA0` / G2 cells into structured battery fields (`SCOOTERCHECK_5_BLE_AUDIT.md`) |
| P1 | DIAG-UID | Best-effort deep UID; not universal / not always in reports | SHU shows UIDs | Surface deep UID in identity section when present; no TEA paths |
| P1 | DIAG-SHFW-DETECT | Marker/probe exists; report UX incomplete | CFW evidence for prosecutors | Promote deep SHFW marker into evidence facts; no install/configure |
| P1 | DIAG-ERROR-CODES | Raw codes; weak humanized catalog UX | Official apps + SH wiki publish meanings | Curate KickScooter code book for reports (read-only) |
| P1 | DASHBOARD-CUSTOM / TRIP-RECORD | No ride-dashboard tile grid / long trip graphs | User expectation set by SHU/DarknessBot/Scootbatt | Product decision: forensic dump ≠ consumer dashboard; optional live tiles later |
| P2 | DIAG-REGION (active) | Active region register unverified | SHU region UI; DE/EU forensic narrative | Keep honest “nicht verifiziert” until register proven |
| — | FLASH-* / SETTINGS-WRITE / AirLock / TEA | Missing by design | Legal + product posture | Remain `OUT_OF_SCOPE` |

## Top gaps vs Scootbatt

Scootbatt Play claims (2026-12-04): supported Ninebot/Xiaomi families; dashboard; real-time battery/range/charge; Scootbatt 2.0 battery health grading; ride statistics/records; maintenance reminders; charge alerts; anti-theft auto-lock (beta); Pro history.

| Priority | Feature ID | Gap vs Scootbatt claim | ScooterCheck today | Direction |
| --- | --- | --- | --- | --- |
| P0 | DIAG-BATT-HEALTH | Health grading + battery reports | Cycles / remain / design capacity only | Derive transparent health score from capacity+cycles with provenance |
| P0 | DIAG-BATT-CELLS | Cell-level insights implied by battery companion class | Deep readout only (PARTIAL) | Same as SHU P0 — promote to dump/UI |
| P1 | TRIP-RECORD | Ride statistics, shareable insights | Investigation history, not rider trip graphs | Optional ride session logger separate from forensic exam |
| P1 | MAINT-REMINDERS | Maintenance reminders | Absent | Low forensic value; optional consumer mode |
| P1 | DIAG-BATT-CHARGE-ETA | Charge alerts / time estimates | G3 `bms_g3_timefull` partial | Surface ETA in results UI when register present |
| — | ANTI-THEFT-LOCK | Auto-lock beta | Out of scope | Do not implement write lock |

Developer reply on Play: Scootbatt is “purely for reading out data coming from the scooter microcontroller and BMS” — aligns with ScooterCheck read posture more than DarknessBot writes.

## Gaps vs DarknessBot / m365 Dashboard class

Already largely covered for Enc2 KickScooter live metrics (`docs/DARKNESSBOT_PARITY.md`). Remaining:

| Feature | Status | Note |
| --- | --- | --- |
| Continuous graphing (year-long) | GAP | Different product |
| NN range prediction | OUT_OF_SCOPE | App-side model |
| Pitch/Roll/PWM | OUT_OF_SCOPE | EUC |
| Per-cell on classic Xiaomi | GAP | m365 Dash/Nine Dash claim cells; Xiaomi map lacks cell specs |
| Cloud-key newer Enc2 models (ZT3/G3/F3 in m365 Dash) | PARTIAL | ScooterCheck has native Enc2 for G3/F3/GT3 — strength |

## ScooterCheck advantages (keep)

| Feature ID | Advantage |
| --- | --- |
| FORENSIC-DUAL-SOURCE | BLE ↔ firmware correlation competitors do not advertise |
| FORENSIC-PDF | Integrity hashes / prosecutor-oriented reporting |
| UNIVERSAL-GATT | Honest unknown-device tiers without fake online hits |
| DIAG-FUNBOOL | Security/manipulation flags on G3 map |
| DIAG-FW-VERSIONS | SHU-aligned nibble decoding with fixtures |

## Recommended Phase C inputs

1. **P0 battery depth:** promote deep cells + transparent SoH with source tags.  
2. **P1 identity depth:** surface deep UID / SHFW marker as evidence facts.  
3. **P1 results UX:** live tile strip for DIAG-LIVE-* without inventing final layouts (`design/ui-5.0` DRAFT).  
4. **Keep OUT_OF_SCOPE wall** for flash/write/lock.

## Honesty checklist

- [x] Exact SHU IPA filename documented MISSING  
- [x] Equivalent IPA documented PRESENT  
- [x] Scootbatt APK documented MISSING  
- [x] Luna documented REACHABLE (not BLOCKED)  
- [x] No full SHU parity claim  
- [x] Write/flash features not treated as ScooterCheck gaps to “close”
