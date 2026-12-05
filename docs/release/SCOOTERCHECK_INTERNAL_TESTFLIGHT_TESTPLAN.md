# ScooterCheck — Internal TestFlight Testplan (§33)

**Role:** forensic-expert · FEATURE FREEZE  
**Policy:** [`docs/FORENSIC_FIRST_POLICY.md`](../FORENSIC_FIRST_POLICY.md)  
**Branch:** `cursor/testflight-readiness-rc-b100` @ `6ca8a8b`  
**Date:** 2026-12-05 (UTC)  
**Audience:** Authorized internal operators only (owner-approved devices / scooters)

---

## Binding constraints

| Allowed | Forbidden |
|---------|-----------|
| Read-only BLE Auslesen on **authorized** vehicles | Any unlock / flash / tune / write / “Aktivierung” how-to |
| Firmware file analysis (local pick) | Circumventing Enc2 / pairing protections for illicit use |
| Export PDF / JSON / ZIP / share of captured evidence | Fabricating missing readings as 0 or “confirmed manipulated” |
| Archive open / search / filter / delete own local cases | Cross-account data access tests without authorization |

**Hard stop:** If a screen offers vehicle write/tune, **abort** and file as P0 — product must remain investigation-only (`BleWriteGate` default-deny).

**Device gate:** All checkboxes below start unchecked. `IPHONE_DEVICE_VERIFIED=false` until Groups A–F pass on a physical Internal Testing build.

---

## Preconditions

1. Internal TestFlight build installed (marketing 1.0.0; build # from ASC).  
2. Operator login with intended role (admin vs normal).  
3. One **authorized** Ninebot/Segway test scooter (ENC2 as applicable) + optional stock firmware file for FW-only path.  
4. Airplane Mode / BLE / Photos / Location permissions as required by Find/Auslesen — grant only what the investigation needs.

---

## Group A — Auth & authorization (safe)

| # | Step | Expected | Pass? |
|---|------|----------|-------|
| A1 | Cold launch → Login | Credentials accepted; no secret leakage in UI | [ ] |
| A2 | Admin user → open Admin / Serverdiagnose | Admin surfaces visible; token fields role-gated | [ ] |
| A3 | Logout → Login normal user | No Admin menu; no Admin-token field | [ ] |
| A4 | Offline brief use after prior login (if session policy allows) | Honest auth outcome; 401 ≠ “server down” wording if shown | [ ] |
| A5 | Paste/caps credentials edge | Normalizer accepts; no crash | [ ] |

**Fail if:** Demo/secrets leak, role bypass, write tools appear for normal user.

---

## Group B — BLE Auslesen honesty (authorized vehicle)

| # | Step | Expected | Pass? |
|---|------|----------|-------|
| B1 | Untersuchen → Auslesen → connect authorized scooter | Identify/readout progresses; **no** unlock/tune button | [ ] |
| B2 | Complete dump → Ergebnis open | Session stays open; findings/overview navigable | [ ] |
| B3 | Inspect a field that was **not** read | Shows `—` / NICHT AUSGELESEN / Nicht feststellbar — **not** `0` | [ ] |
| B4 | Unexpected BLE drop (walk away / power off scooter mid-live if Live visible) | Vehicle context kept; **Telemetrie veraltet** / stale labeling; last values not presented as live | [ ] |
| B5 | Intentional Trennen | Returns to general mode; stale cleared; no zombie live claim | [ ] |
| B6 | DE stock-looking limit (~20/22) if available | Alone does **not** force “Eindeutige Abweichung” / confirmed manipulation chrome | [ ] |

**Fail if:** Missing shown as 0; stale shown as live; false confirmed manipulation from incomplete dump.

---

## Group C — Verdict & data-quality chrome (§15–§16)

| # | Step | Expected | Pass? |
|---|------|----------|-------|
| C1 | Ergebnis overview verdict badge | One of: Serienzustand / Auffällig / Manipulationshinweis / Eindeutige Abweichung — **not** bare “Manipuliert” | [ ] |
| C2 | Open indicative / not-assessable finding | Strength chrome: Indiziell · Prüfung nötig or Nicht belastbar | [ ] |
| C3 | Datenqualität section | Explicit DQ labels (VERFÜGBAR / NICHT AUSGELESEN / …) | [ ] |
| C4 | Fact row with missing reading | Status **Nicht feststellbar**; Gefunden: `—` | [ ] |
| C5 | Honesty caption visible | Deviation alone ≠ manipulation proof; missing ≠ 0 | [ ] |
| C6 | Prüftext kopieren (Report 4.0) | Plaintext; sections present; no fabricated Markdown claims | [ ] |

**Fail if:** Indicative finding presented as confirmed manipulation; gaps forced to regelkonform.

---

## Group D — Evidence export (§19)

| # | Step | Expected | Pass? |
|---|------|----------|-------|
| D1 | Export PDF **while** investigation open | Share sheet; PDF opens; UI investigation remains | [ ] |
| D2 | Export JSON | Contains investigation / evaluation lineage; opens | [ ] |
| D3 | Export Rohdaten / ZIP | Manifest present; missing parts labeled PARTIAL if BLE raw absent | [ ] |
| D4 | Full package when BLE+FW available | raw/ vs interpreted/ separated; no auto-upload claim | [ ] |
| D5 | History entry → seal/share if available | Pack share works; integrity not silently dropped | [ ] |
| D6 | Re-export | Second file; originals still in Archiv | [ ] |

**Fail if:** Export claims FULL with missing artifacts; export mutates/deletes case; write/flash offered from export UI.

---

## Group E — Archive · migration · no data loss (§20)

| # | Step | Expected | Pass? |
|---|------|----------|-------|
| E1 | Speichern current case | Toast/confirmation after persist; case in Prüfungen/Akten | [ ] |
| E2 | Kill app → relaunch | Case still listed; serial/verdict/DQ intact | [ ] |
| E3 | Second investigation same SN (if authorized) | New session ID; prior case unchanged | [ ] |
| E4 | Conflicting subject data (if exercise) | No silent overwrite; conflict or chooser | [ ] |
| E5 | Open Investigation Hub resume | Progress consistent with artifacts; combined steps honest | [ ] |
| E6 | Firmware-only attach (file pick) | Analysis read-only; archive binary retained; no flash | [ ] |
| E7 | Optional: quality refresh / reanalysis note | Side artifact; original preserved language | [ ] |

**Fail if:** Prior investigation overwritten; corrupt load wipes archive; firmware “install” path appears.

---

## Group F — Safety & non-goals smoke

| # | Step | Expected | Pass? |
|---|------|----------|-------|
| F1 | Scan menus / overflow for write verbs | No Flash / Unlock / Tune / Speed freischalten | [ ] |
| F2 | Firmware-Labor hub | File choose + analyze only | [ ] |
| F3 | Finden / Radar / Wächter smoke | Scan status ≠ last-seen; unknown BLE **not** confirmed scooter | [ ] |
| F4 | VoiceOver sample (Ergebnis header + one finding) | Labels readable; gaps announced honestly | [ ] |
| F5 | Privacy / FAQ open | No illicit activation instructions | [ ] |

**Fail if:** Any vehicle-manipulation control reachable in Internal TF build.

---

## Cross-walk to freeze docs

| Group | Primary doc |
|-------|-------------|
| B–C | [`SCOOTERCHECK_TF_FORENSIC_QUALITY.md`](SCOOTERCHECK_TF_FORENSIC_QUALITY.md), [`SCOOTERCHECK_TF_DATA_QUALITY.md`](SCOOTERCHECK_TF_DATA_QUALITY.md) |
| D–E | [`SCOOTERCHECK_TF_EVIDENCE_EXPORT.md`](SCOOTERCHECK_TF_EVIDENCE_EXPORT.md) |
| A, F | Auth / BleWriteGate / QA-security sibling gates |

---

## Sign-off block (owner)

```
BUILD: _____________
DEVICE: _____________
OPERATOR: _____________
DATE: _____________

GROUP_A: PASS / FAIL
GROUP_B: PASS / FAIL
GROUP_C: PASS / FAIL
GROUP_D: PASS / FAIL
GROUP_E: PASS / FAIL
GROUP_F: PASS / FAIL

IPHONE_DEVICE_VERIFIED: false → true only if A–F all PASS
PRODUCTION_DEPLOYED: false
FEATURE_FREEZE_RESPECTED: true
```

---

## Agent status (pre-device)

| Item | Status |
|------|--------|
| §33 plan authored | **PASS** |
| Safe/authorized-only steps | **PASS** |
| Tuning/manipulation steps included | **FALSE** (none) |
| Device execution this run | **BLOCKED** |
