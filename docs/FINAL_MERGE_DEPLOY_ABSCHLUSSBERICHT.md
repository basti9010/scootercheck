# SCOOTERCHECK — Final Merge & Production Deployment
Abschlussbericht (Zwischenstand / Freigabe-Blocker Deploy-Dispatch)

**Datum:** 2026-11-30 (Europe/Berlin)

## Merge-Reihenfolge (tatsächlich ausgeführt)

1. **PR #140** `cursor/navigation-4-admin-diag-b100` → `cursor/hetzner-deploy-cd-c12-b100`  
   Merge-Commit: `4198eb64988a76ac73ad698a7d12db552045f1b7`  
   Tree = RC-Tip `e92dee869c429aaa5e4e0bc8fa91f682c3163983`
2. **PR #141** `cursor/tea-installed-verify-honesty-b100` → `cursor/hetzner-deploy-cd-c12-b100`  
   Tip: `98d76f68cba001e6dc55faf3ca82fe8d18fad018` (Server-CI **success**)  
   Merge-Commit: `e02cc2bead35f32d05077bc3f49997d1ef1cee9c` (Tree = `98d76f6`)

**PR_STACK_FULLY_INTEGRATED:** #140 enthält den kumulativen Navigation/Admin/Diagnostics-RC auf Base C12. Parallel-Stack #137→#139 war bereits inhaltlich in #140 aufgegangen; #141 ist der Honesty-Follow-up auf dem Release-Branch.

## Empfohlener Deployment-SHA

| SHA | Rolle | Server-CI |
|-----|-------|-----------|
| `98d76f68cba001e6dc55faf3ca82fe8d18fad018` | **Empfohlen für Deploy** (identischer Tree wie Merge `e02cc2b`) | **success** |
| `e02cc2bead35f32d05077bc3f49997d1ef1cee9c` | Merge-Commit auf Release-Branch | nach Push neu getriggert |

Deploy-Gate prüft Server Firmware Tests für den angegebenen SHA → **`98d76f6` verwenden**.

## CI

- Tip `e92dee8` / Merge `4198eb6`: Server success; iOS auf Merge ggf. noch laufend (nicht blockierend für Server-Deploy)
- Tip `98d76f6` (#141): Server success
- iOS XCTest: non-blocking für `deploy-hetzner.yml`

## Deployment — Agent kann Dispatch NICHT starten

`workflow_dispatch` → HTTP **403** (Integration ohne `actions:write`).

**Erforderliche Nutzer-Aktion (Environment Required Reviewer):**

1. Öffne: https://github.com/basti9010/scootercheck/actions/workflows/deploy-hetzner.yml  
2. **Run workflow**
3. Inputs:
   - `git_sha` = `98d76f68cba001e6dc55faf3ca82fe8d18fad018`
   - Zuerst: `confirm_deploy` = **false**, `remote_dry_run` = **true**
   - Nach OK: erneut mit `confirm_deploy` = **true**
4. Environment **production** freigeben (Reviewer `basti9010`)
5. Smoke + Auto-Rollback bei Fehler (Workflow-eingebaut)

Kein Umgehen des Required Reviewers. Keine Secrets ausgeben.

## Live (ohne Deploy dieses Tips — aktueller Prod-Stand)

Extern: `https://api.tuningscanner.de/scootercheck-fw/health` → **200**, `ok=true`  
(decryptConfigured/ghidraConfigured true; authMode=separated; authSecurityOk=true)  
Aktiver Release-SHA auf Host: **not_verified** bis nach Deploy dieses Tips.

## TEA Honesty (#141)

- KAT allein → kein installiertes NinebotTEA **VERIFIED**
- VERIFIED nur bei erfolgreichem `DECRYPT_CMD` auf isolierter synthetischer Fixture + KAT
- Sonst AVAILABLE mit Provenance

## Nicht freigegeben / nicht ausgeführt

- TestFlight-Upload = false  
- App-Store = false  
- PRODUCTION_DEPLOYMENT_SUCCESSFUL = false (wartet auf Workflow + Approval)

## Nächster Schritt

Nutzer: Workflow dry-run → approve → live deploy mit SHA `98d76f6`.  
Agent setzt danach Live-Validierung fort (sobald Run existiert / Health/Diagnose erreichbar).
