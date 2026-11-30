# SCOOTERCHECK – RELEASE STABILIZATION & TESTFLIGHT RC

**Datum:** 2026-11-29 (Europe/Berlin)  
**Branch:** `cursor/release-stabilize-tf-b100`  
**Codebasis-Tip:** `cursor/integration-auth-gate-b100` @ `2711d29` (+ dieser RC-Commit)  
**Scope:** Interner TestFlight — **kein** App Store, **kein** Prod-Deploy, **kein** Auto-Merge

## 1. Integrationsmatrix (Stack)

| PR | Branch | Funktion | Tip / Hinweis | Unit CI |
|----|--------|----------|---------------|---------|
| #117 | `p0-auth-recovery` | Auth/Keychain/Admin | in #137 portiert | green |
| #124 | `export-while-open` | Export while open | Stack | (via UX) |
| #125 | `pruefbericht-2` | Prüfbericht 2.0 | Stack | |
| #129–#131 | UX 3.0–3.2 | Design/M3 | `fa1b067` | green |
| #132 | `testflight-rc-quality` | TF Build **807** | Phase A | TF success |
| #133 | `parser-validation` | ZT3 Parser | `04a0de9` | green |
| #134 | `investigation-quality-archive` | Quality Engine | `d04254e` | green |
| #135 | `forensic-report-4` | Report 4.0 | `f33e573` | green |
| #136 | `continuous-dev-review` | Review-Prep | `9b828f4` | green |
| #137 | `nav-rescue` | Auth wire + Nav | `38a6398` | green |
| #138 | `integration-auth-gate` | Auth Gate | `2711d29` | green |
| #139 | `release-stabilize-tf-b100` | TF RC | `0bad6fd` | XCTest + TF green |

## 2. Funktionsmatrix (Code vorhanden)

| Feature | Status im Tip |
|---------|---------------|
| AuthGate / Login / Logout | ja |
| AdminHub (role-gated) | ja |
| Session Keychain + Offline local | ja |
| Untersuchen Hub (3 Wege) | ja |
| Prüfungen / Archiv | ja |
| Finden / Radar / Wächter / Signalfinder | ja |
| Firmware-Forensik | ja |
| Quality Engine | ja |
| Prüfbericht 4.0 + Kopieren | ja |
| Export PDF/JSON/Raw/ZIP | ja |
| Serverdiagnose Auth-Outcomes | ja |
| Admin-Token nur Admin-UI | ja |

## 3. TestFlight — Ergebnis

| Feld | Wert |
|------|------|
| Build | **822** |
| Version | 1.0.0 (822) |
| Commit | `0bad6fd` |
| Actions | https://github.com/basti9010/scootercheck/actions/runs/46315663002 |
| Upload | **success** — ASC „Successfully uploaded the new binary“ |
| XCTest | https://github.com/basti9010/scootercheck/actions/runs/46315669076 · success |
| App Store | nicht veröffentlicht |
| Prod-Deploy | nein |

### Release Notes

ScooterCheck Internal RC: Auth + Navigation Rescue + Quality/Report 4.0 (#117, #124–#138). Login, Admin, Untersuchen-Hub, Quality Engine. Kein App-Store-Release.

### iPhone-Checkliste (Owner)

1. [ ] Install Internal Testing Build **822**  
2. [ ] Login Admin → Admin-Menü sichtbar; Logout  
3. [ ] Login Normaluser → kein Admin; kein Admin-Token-Feld  
4. [ ] Untersuchen → Auslesen / Firmware / Kombiniert  
5. [ ] Menü ohne Auslesen/Firmware-Duplikate  
6. [ ] Prüfungen + Export while open  
7. [ ] Serverdiagnose: Auth-Outcome lesbar; 401≠Ausfall  
8. [ ] Radar / Finder Smoke  
9. [ ] VoiceOver Stichprobe  

**IPHONE_DEVICE_VERIFIED=false** bis Owner abhakt.

## 4. Gates (nach CI)

```
INTEGRATION_COMPLETE=partial
AUTHENTICATION_VERIFIED=partial
ADMIN_AUTHORIZATION_VERIFIED=partial
NAVIGATION_VERIFIED=partial
FEATURE_PARITY_VERIFIED=partial
EXPORT_VERIFIED=partial
PARSER_TESTS_PASSED=partial
QUALITY_ENGINE_TESTS_PASSED=partial
IOS_BUILD_PASSED=true
IOS_TESTS_PASSED=true
TESTFLIGHT_UPLOADED=true
IPHONE_DEVICE_VERIFIED=false
PRODUCTION_DEPLOYED=false
```
