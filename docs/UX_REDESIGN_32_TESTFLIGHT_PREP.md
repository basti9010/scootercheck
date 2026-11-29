# ScooterCheck – UX Redesign 3.2 TestFlight-Vorbereitung

**Zeit (Europe/Berlin):** 2026-11-29  
**Branch-Kandidat:** `cursor/ux-redesign-32-b100`  
**Upload in diesem Auftrag:** **nicht gestartet** (`TESTFLIGHT_UPLOADED=false`)

## Pipeline (vorhanden)

| Element | Wert |
|---------|------|
| Workflow | `.github/workflows/testflight.yml` |
| Trigger | `workflow_dispatch` **und** `push` auf allowlisted Branches |
| Job | `Build & upload TestFlight` (macos-15, Fastlane `beta`) |
| Bundle ID | `com.scootercheck.app` |
| Signing | match + App Store Connect API (Secrets) |
| SDK-Gate | iOS 26 SDK / Xcode 26+ erforderlich für ASC-Upload |

Secrets (Namen only, keine Werte): `APPLE_TEAM_ID`, `APP_STORE_CONNECT_API_*`, `MATCH_*`.

## Warum kein Push-Auto-Upload für UX-3.2

`cursor/ux-redesign-32-b100` steht **bewusst nicht** in der `push.branches`-Allowlist.  
Ein Push würde sonst unautorisiert `fastlane beta` starten. Dieser Auftrag erteilt keine Upload-Freigabe.

## Owner-Aktion nach Freigabe

1. Stack merge-ready: #124 → #125 → #129 → #130 → **#131 (dieser PR)** (oder Branch-Checkout mit allen Commits).
2. CI auf dem Kandidaten-Branch **grün**.
3. GitHub → Actions → **TestFlight** → **Run workflow**.
4. Branch: `cursor/ux-redesign-32-b100` (oder gemergter Release-Branch).
5. Optional Changelog setzen (Input `changelog`).
6. Nach Upload: TestFlight-Gruppe / Internal Testing prüfen; iPhone-Smoke (Export while open, M3-Nav, Radar).

## Release-Gates (Vorbedingungen)

- [ ] IOS_BUILD_PASSED / IOS_TESTS_PASSED auf Kandidaten-Head
- [ ] Keine EvidenceEngine-/BLE-Write-Änderungen im Diff
- [ ] Explizite Owner-Freigabe „TestFlight upload“
- [ ] Kein produktives Server-Deploy in diesem Schritt

## Nicht Teil dieses Auftrags

- Kein automatischer Merge  
- Kein produktives Deployment  
- Keine Credentials im Abschlussbericht  
