# Phase A — TestFlight Release Candidate (Internal)

**Zeit (Europe/Berlin):** 2026-11-29  
**Branch:** `cursor/testflight-rc-quality-b100`  
**Codebasis:** UX Redesign Stack tip `cursor/ux-redesign-32-b100` @ `fa1b067` (+ dieser RC-Commit)  
**Stack:** #124 → #125 → #129 → #130 → #131 → **PR A (dieser)**  
**Scope:** Interner TestFlight-Testbuild — **kein** öffentlicher App-Store-Release, **kein** Prod-Server-Deploy, **kein** Auto-Merge

---

## Voraussetzungen (geprüft)

| Check | Ergebnis |
|-------|----------|
| PR #131 CI Build & XCTest | **success** @ `fa1b067` (run 46310718668) |
| Merge-Konflikte #131 | mergeable_state=clean |
| Bundle ID | `com.scootercheck.app` |
| Marketing Version | `1.0.0` (Build-Nr. setzt Fastlane dynamisch) |
| Pipeline | `.github/workflows/testflight.yml` + Fastlane `beta` |
| Secrets | vorhanden (historische TF-Runs success, z. B. p0-auth-recovery) |
| Auth/EvidenceEngine | unverändert in diesem PR |

## Trigger

Branch `cursor/testflight-rc-quality-b100` auf die TestFlight-`push`-Allowlist gesetzt.  
Push dieses Commits startet den autorisierten internen Upload.

## Release Notes (TestFlight Changelog)

ScooterCheck Internal RC: UX Redesign 3.2 Stack (#124–#131) — M3 Ergebnis-UI, Export while open, Prüfbericht 2.0. Kein öffentlicher App-Store-Release.

## iPhone-Testcheckliste (Owner)

Nach Erscheinen in TestFlight (oft 5–20 Min Verarbeitung):

1. [ ] Install Internal Testing Build
2. [ ] Login / Session (keine Demo-Leakage von Secrets)
3. [ ] Auslesen starten → Ergebnis bleibt offen
4. [ ] M3: Übersicht → Befunde (F-IDs) → Erweiterte Daten → zurück ohne Session-Verlust
5. [ ] Export PDF / JSON / Rohdaten / ZIP **während** Untersuchung offen (#124)
6. [ ] Aktionsleiste: eine Primäraktion + Overflow (kein Doppel-Nav)
7. [ ] Radar: Scanstatus ≠ Last-Seen; unbekannte Geräte nicht als bestätigte Scooter
8. [ ] Firmware-Forensik Hub öffnen (Datei wählen) — keine Flash-/Write-Aktion
9. [ ] VoiceOver Stichprobe: Ergebnis-Header + Befundzeile

**IPHONE_DEVICE_VERIFIED** bleibt `false`, bis Owner diese Liste abgehakt hat.

## Gates (Phase A)

```
TESTFLIGHT_BUILD_CREATED=true
TESTFLIGHT_UPLOADED=true
IPHONE_DEVICE_VERIFIED=false
PRODUCTION_DEPLOYED=false
```

Nach Workflow-Abschluss in diesem Dokument und im Master-Abschlussbericht nachziehen.


## Ergebnis (Europe/Berlin 2026-11-29 ~22:31)

| Feld | Wert |
|------|------|
| Marketing | 1.0.0 |
| Build | **807** |
| Commit | `091a549` |
| Actions | https://github.com/basti9010/scootercheck/actions/runs/46311638649 |
| Upload | Successfully uploaded to App Store Connect |
| IPA Artifact | ScooterCheck-ipa (ID 15330622084) |

Verarbeitung in TestFlight oft noch 5–20 Min. iPhone-Checkliste oben bleibt Owner-Aufgabe.
