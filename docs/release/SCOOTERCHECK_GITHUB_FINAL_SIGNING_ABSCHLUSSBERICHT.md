# ScooterCheck — GitHub Final Signing (Fastlane Match)

**Abschlussbericht** · 05.12.2026 (Europe/Berlin)  
**Gesamtstatus:** **CONDITIONAL_READY**  
**Pfad:** GitHub Actions + Fastlane Match · **Codemagic:** nicht erforderlich / nicht genutzt  
**Upload:** **NICHT AUSGEFÜHRT**

---

## 1–3. Stand / Freeze

| Item | Wert |
|------|------|
| PR | [#154](https://github.com/basti9010/scootercheck/pull/154) |
| Branch | `cursor/testflight-readiness-rc-b100` |
| Product pin | `a4b33825988f553f01ffc24da8acb9d3d0a42ff2` |
| Feature Freeze | **PASS** — nur Workflows / Fastlane / Docs |

Simulator-CI am Tip `4c7190c` zuvor grün (652 XCTest / 0 Fail). Infra-Commits danach müssen Unit/Release-Build-Only erneut grün sein.

## 4–6. GitHub Actions Änderungen

1. **`.github/workflows/testflight.yml`** — Push-Trigger entfernt; nur `workflow_dispatch` mit `release_sha`, `changelog`, `confirm_upload=UPLOAD`; Environment `testflight-release`; Commit-Pin-Check.
2. **`.github/workflows/ios-signed-preflight.yml`** — neu; manuell; Match readonly via Fastlane `signed_preflight`; **kein** Upload; Artefakt IPA+SHA.
3. **Default-branch Risiko:** `origin/main` hat weiterhin `testflight.yml` mit **push** (Legacy `ios/ScootProof/**`). RC-Disarm gilt **nicht** für main → Owner muss Workflow deaktivieren oder freigegeben mergen.

## 7. Environment-Schutz

Nur Environment `production` vorhanden. `testflight-release` muss Owner anlegen (Reviewers). Bis dahin: Bestätigungseingabe `UPLOAD` allein.

## 8–11. Secrets / Match / Signing

- Secret-**Namen** unverändert wiederverwendet; Agent kann Secret-Werte nicht listen (403) → **NOT_VERIFIED** bis Preflight-Lauf.
- `signed_preflight`: `match(..., readonly: true)` — kein nuke/revoke.
- Certificate/Profile: **NOT_VERIFIED** bis Lauf.

## 12–13. ASC / Xcode

- ASC Read: **NOT_RUN** (kein Preflight).
- Xcode: Workflow erzwingt **26+** / iPhoneOS SDK **26+**.

## 14–20. Preflight Ausführung / IPA

- Lane: `signed_preflight` erstellt (**PASS**).
- Workflow erstellt (**PASS**) auf RC Tip `edf847e`.
- Ausführung: **BLOCKED / NOT_RUN** — `gh workflow run ios-signed-preflight.yml` → **HTTP 404: workflow not found on the default branch**. GitHub erfordert die Workflow-Datei auf `main` für `workflow_dispatch` (ohne Merge/Schutz umgehen).
- Minimale Owner-Aktion: freigegebene Integration der Workflow-Datei (oder temporäres Disable+cherry-pick nur der Preflight-Infra) — **kein** Ersatz durch `beta`.
- IPA / SHA / Artefaktlink: **NOT_AVAILABLE**.

## 21–22. Security / Gates

- Safety-critical App-Code: Pin-Check schließt Fastlane aus; BleWriteGate unverändert erwartet.
- Gate-Register: `SCOOTERCHECK_GITHUB_FINAL_SIGNING_QUALITY_GATES.json`.

## 23–25. Blocker / Owner / Empfehlung

### P0 Owner

1. TestFlight-Workflow auf **main** deaktivieren oder freigegeben disarm mergen.  
2. Environment **testflight-release** mit Reviewers anlegen.  
3. Secrets-Präsenz bestätigen.  
4. **iOS Signed Preflight – No Upload** manuell starten (release_sha = freigegebener Tip).  
5. IPA prüfen; erst dann ggf. manuellen TestFlight mit `UPLOAD`.

### Empfehlung

**CONDITIONAL_READY** — Repository-Prep für GitHub-only Signed Preflight fertig; signierte IPA und Default-Branch-Upload-Schutz noch nicht vollständig nachgewiesen.

**TESTFLIGHT-UPLOAD: NICHT AUSGEFÜHRT** · **MERGE: NICHT AUSGEFÜHRT**
