# SCOOTERCHECK — C13 Production Validation & Deployment

**Datum:** 2026-11-30 (Europe/Berlin)  
**Branch:** `cursor/navigation-4-admin-diag-b100`  
**PR:** [#140](https://github.com/basti9010/scootercheck/pull/140)  
**Basis:** PR #139 / `1304ecc` · Navigation 4.0 + Admin + Diagnostics RC

## Gesamtstatus

C13 **Code-Stabilisierung** für ehrliche Funktionstests ist umgesetzt und lokal grün.  
**Kein Production-Deploy**, **kein Merge**, **kein TestFlight-Upload** — ausdrücklich ohne Freigabe gestoppt.

| Bereich | Status |
|---------|--------|
| CI tip (vor C13-Push) `ee7e28a` | iOS XCTest **success** · Server Pytest **success** |
| C13 Code (dieser Commit) | TEA `--help` ≠ VERIFIED · TEA synthetischer Roundtrip · Worker = `process_job` |
| Hetzner Live Selftest | **not_verified** (kein Deploy / kein SSH) |
| Production Deploy | **false** (Freigabe ausstehend) |

## Änderungen (C13)

### NinebotTEA
- `diagnose_tea()`: erfolgreiches `--help` → höchstens **AVAILABLE** (Bereit)
- `grades.VERIFIED=False` aus Readiness-Diagnose
- Neu: `run_tea_functional_selftest()` — synthetische Fixture, Exit-Code, SHA-Soll, Timeout, Cleanup
- Selftest-Route ruft den Funktionstest auf (nicht nur `--help`)
- Fixture-Shim: `testdata/diagnostics/tea_diag_passthrough.sh` (nur Marker-Fixture, kein Fake von Real-FW)

### Worker
- `diagnostics_worker.run_worker_diagnostics_selftest()` nutzt **`app.process_job`** (gleiche Pipeline wie reguläre Jobs)
- Zustände: queued → running/decrypting… → completed
- Ghidra in diesem Job abgeschaltet (4-GB-Schutz; Ghidra hat eigenen Selftest)
- Cleanup von Job-Dir + Diagnostics-Plaintext-Kopie

### Ghidra
- Unverändert: VERIFIED nur über `run_ghidra_diagnostics_selftest()` (echter Headless oder injizierter Runner in Unit-Tests)
- Mock-Unit-Tests ≠ Live-Nachweis; Live bleibt **not_verified** bis Prod-Selftest

### iOS
- Bereits: Grün nur VERIFIED; Stale-Hinweis nach 24h; Polling/Progress/Auth-Fehler
- Keine kosmetischen Grade-Änderungen ohne Live-Nachweis

## CI (Stand tip `ee7e28a`, vor diesem Commit)

| Check | Ergebnis |
|-------|----------|
| Build & XCTest (iOS Simulator) | success (≈ 05:23 UTC) |
| Pytest (auth / path / diagnostics / zip / deploy-smoke) | success |
| Lokaler Full-Pytest (dieser Agent) | **395 passed, 5 skipped, 0 failed** |

Skipped: bestehende optionale/live-abhängige Tests (unverändert begründet; keine neuen Skips für C13).

## Deployment-Vorbereitung (C12-Infra)

Vorhanden und zu nutzen (keine zweite Architektur):

- `server/firmware-analysis/deploy/release-deploy.sh` — erfordert `CONFIRM_PROD_DEPLOY=YES` + `DEPLOY_SHA=<40 hex>`
- Versionierte Releases unter `/opt/scootercheck/releases/<sha>/`
- Symlink `/opt/scootercheck/firmware-analysis`
- Daten `/var/lib/scootercheck` und Secrets `/etc/scootercheck/*.env` werden nicht überschrieben

**Vor Deploy (Checkliste):**

1. Aktuelle Prod-Version/`gitSha` aus `/health` dokumentieren → Rollback-Ziel
2. Config sichern (`/etc/scootercheck/*.env` unangetastet lassen)
3. Nur den freigegebenen Commit-SHA ausrollen
4. Nach Deploy: Service, `/health`, Admin-Diagnose, Full-Selftest, Auth-Matrix, Cleanup

**Merge-Voraussetzung:** Falls CD Merge voraussetzt → **separate Merge-Freigabe** einholen; Agent merged nicht eigenmächtig.

## Hetzner-Ressourcen

| Feld | Wert |
|------|------|
| SSH von diesem Agent | **nicht verfügbar** (`~/.ssh/hetzner_scootercheck` absent) |
| Öffentliches Health | **Korrekt:** `https://api.tuningscanner.de/scootercheck-fw/health` (200, ok=true). Root `/health` = 404 (falscher Pfad, kein Ausfall). Siehe C13.1. |
| RAM-Limit Design | 4 GB; Worker-Selftest setzt `ENABLE_GHIDRA=False`; Ghidra Single-Flight-Lock vorhanden |
| Tarifänderung | **nicht** vorgenommen |

Live OS/CPU/RAM/Swap/Disk/Java/Ghidra/NinebotTEA-Versionen: **not_verified** ohne Host-Shell.

## Quality Gates (C13)

```
CI_ALL_GREEN=partial                 # tip ee7e28a green; C13-Commit CI nach Push
PR_DEPENDENCIES_VERIFIED=true        # base hetzner-deploy-cd-c12 / #139 stack
NINEBOT_TEA_HELP_NOT_TREATED_AS_VERIFIED=true
NINEBOT_TEA_REAL_FUNCTIONAL_TEST_PASSED=partial  # Unit+Shim true; Prod live not_verified
GHIDRA_REAL_HEADLESS_TEST_PASSED=not_verified    # Code path exists; no Prod host run
WORKER_REAL_PIPELINE_TEST_PASSED=partial         # Unit process_job true; Prod live not_verified
SERVER_RESOURCE_LIMITS_VERIFIED=partial          # code guards; live host not_verified
SERVER_MEMORY_USAGE_VERIFIED=not_verified
SERVER_TIMEOUTS_VERIFIED=partial                 # timeouts in TEA/Ghidra/Worker code
DIAGNOSTICS_CLEANUP_VERIFIED=partial             # Unit cleanup; Prod not_verified
DIAGNOSTICS_FALSE_POSITIVE_PREVENTION_VERIFIED=true
PRODUCTION_VERSION_VERIFIED=partial              # public health ok; gitSha not in payload
PRODUCTION_HEALTH_VERIFIED=true                  # /scootercheck-fw/health ok=true
PRODUCTION_DEPLOYMENT_SUCCESSFUL=false
PRODUCTION_ADMIN_AUTH_VERIFIED=partial           # Unit routes; Prod live not_verified
PRODUCTION_NONADMIN_DENIAL_VERIFIED=partial
PRODUCTION_FULL_SELFTEST_PASSED=false
IOS_DIAGNOSTICS_LIVE_COMPATIBILITY_VERIFIED=partial  # Unit/model; no device
ROLLBACK_AVAILABLE=true                          # release symlink model
ROLLBACK_PLAN_VERIFIED=true
IOS_BUILD_PASSED=true                            # tip ee7e28a
IOS_TESTS_PASSED=true
BACKEND_TESTS_PASSED=true
TESTFLIGHT_RC_READY=partial
TESTFLIGHT_UPLOADED=false
IPHONE_DEVICE_VERIFIED=false
APP_STORE_RELEASED=false
```

## Empfehlung

1. C13-Commit CI abwarten (iOS + Server).  
2. **Merge-Freigabe** und danach **Deploy-Freigabe** (`CONFIRM_PROD_DEPLOY=YES` + SHA) einholen.  
3. Nach Deploy: Full Selftest + Auth-Matrix auf Hetzner; erst dann TestFlight-Freigabe.

Kein TestFlight-Upload und kein App-Store-Release ohne separate Freigabe.
