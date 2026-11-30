# SCOOTERCHECK — Final Diagnostics Validation & Release Candidate

**Datum:** 2026-11-30 (Europe/Berlin)  
**Branch:** `cursor/navigation-4-admin-diag-b100`  
**PR:** https://github.com/basti9010/scootercheck/pull/140  
**Basis:** Navigation 4.0 tip + TF RC #139 (`1304ecc`)

## Gesamtstatus

Mehrstufiges Diagnosemodell und „Vollständige Serverdiagnose“ sind im Code umgesetzt.  
CI-Simulator-Validierung folgt dem Push. **Hetzner-Live-Funktionstests** und **iPhone-Gerät** sowie **TestFlight-Upload** sind ohne Freigabe **nicht** ausgeführt.

## Änderungen

### Backend
- `diagnostics_worker.py` — synthetischer Worker-Lifecycle (queued→running→completed), Cleanup
- `diagnostics_routes.py` — asynchroner Full-Selftest mit Phasen/Progress; Worker-Funktionstest; `GET /selftest/latest`; Komponenten-Rows mit `functionalTest` / `runtimeSec`
- TEA/Ghidra-Probes unverändert epistemisch: VERIFIED nur nach echtem Probe

### iOS
- Grade-Semantik: Grün nur VERIFIED („Funktionsfähig“); Blau = Bereit; Gelb = Nicht geprüft; Orange = Eingeschränkt; Rot = Fehler; Grau = Nicht erreichbar
- Serverdiagnose: Button **„Vollständige Serverdiagnose starten“**, Progress, Polling, aufklappbare Details, Stale-Hinweis
- Health-Fallback bleibt bewusst ohne VERIFIED

## Deployment-Reihenfolge (nach Freigabe)

1. Tag/Snapshot aktuellen Prod-Stand (Image/Unit + Config)
2. Deploy `server/firmware-analysis` (inkl. `diagnostics_worker.py`, updated `diagnostics_routes.py`) auf Hetzner
3. Health-Check `GET /health` (öffentlich)
4. Admin: `GET /v1/diagnostics/status` mit Admin-JWT oder ADMIN_API_TOKEN
5. Admin: `POST /v1/diagnostics/selftest` → poll bis completed (Timeout beachten; Ghidra on-demand)
6. iOS TestFlight RC bauen (nach Freigabe) gegen deployed API
7. Manuelle Abnahme: Settings → Administration → Serverdiagnose

## Rollback

1. Vorheriges Container-/Unit-Image wieder aktivieren
2. `systemctl restart scootercheck-fw` (oder Deploy-Skript reverse)
3. Verify `/health` + Admin status
4. iOS: bei API-Inkompatibilität vorherigen TF-Build belassen (Client bleibt rückwärtskompatibel zu Flag-Status)

## Was Hetzner bereits kann vs. neuer Stand

| Fähigkeit | Vor Deploy dieses Tips | Nach Deploy |
|-----------|------------------------|-------------|
| `/health` Flags | ja | ja |
| `/v1/diagnostics/status` | wenn Cycle-11 deployed | ja |
| Full selftest async + worker lifecycle | nein / partial | ja |
| `GET …/selftest/latest` | nein | ja |

## Quality Gates (ehrlich)

Siehe Abschlussbericht im Chat / PR-Body.
