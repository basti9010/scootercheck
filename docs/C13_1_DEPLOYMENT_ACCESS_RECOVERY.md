# SCOOTERCHECK — C13.1 Deployment Access Recovery & Final Release Gates

**Datum:** 2026-11-30 (Europe/Berlin)  
**Branch:** `cursor/navigation-4-admin-diag-b100`  
**PR:** [#140](https://github.com/basti9010/scootercheck/pull/140)

## Health-Endpunkt — Root Cause

| URL | Ergebnis |
|-----|----------|
| `https://api.tuningscanner.de/health` | HTTP **404** (falscher Pfad — nginx kennt `/health` nicht an Root) |
| `https://api.tuningscanner.de/scootercheck-fw/health` | HTTP **200**, `ok: true` |
| Intern (Host) | `http://127.0.0.1:8088/health` (systemd/uvicorn) |

Nginx: `location /scootercheck-fw/` → `proxy_pass http://127.0.0.1:8088/`  
(`deploy/nginx-scootercheck-fw.conf`).

**404 ≠ Backend-Ausfall.** Korrekter öffentlicher Pfad: `/scootercheck-fw/health`.

## Deployment-Zugang

Cursor Cloud Agent hat **keinen** lokalen SSH-Key — das ist **kein** fehlender Deploy-Weg.

Autorisierter Weg: GitHub Actions **Deploy Hetzner (firmware-analysis)**  
(`.github/workflows/deploy-hetzner.yml`)

- Environment `production` mit Required Reviewer (`basti9010`)
- Secrets: `HETZNER_SSH_*` (Werte nie ausgeben)
- Historische erfolgreiche `workflow_dispatch`-Läufe vorhanden
- Live: `confirm_deploy=true` + Environment-Approval + voller 40-char SHA
- Dry-run: `confirm_deploy=false`, optional `remote_dry_run=true`
- Smoke: `deploy/post-deploy-smoke.sh`; Rollback: `deploy/release-rollback.sh`

## TEA C13.1

- `--help` → höchstens AVAILABLE  
- `tea_diag_passthrough.sh` → **unit-only**; kein Prod-VERIFIED  
- Marker-Passthrough aus `decrypt-firm.example.sh` **entfernt**  
- Prod-VERIFIED: in-process TEA Known-Answer-Test + non-shim Wrapper bereit  
- Provenance in Selftest-Ergebnis

## Freigaben (Nutzer)

1. **Merge** PR #140 → base `cursor/hetzner-deploy-cd-c12-b100` (nach CI grün)  
2. **Deploy**: Actions → Deploy Hetzner → `git_sha=<40 hex tip>` → `confirm_deploy=true` → Environment approve  
3. **TestFlight**: separate Freigabe nach Deploy + Smoke  
4. **App Store**: nicht vorgesehen ohne weitere Freigabe

Nach Freigabe automatisierbar: Validate → rsync Release → `release-deploy.sh` → Smoke → optional Rollback.
