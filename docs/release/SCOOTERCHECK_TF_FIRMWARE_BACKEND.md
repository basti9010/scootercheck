# ScooterCheck TestFlight RC — Firmware Lab / Backend API (§14)

**Role:** firmware-analyst  
**Branch:** `cursor/testflight-readiness-rc-b100`  
**Tip reviewed:** `6ca8a8b` (docs tip CI green)  
**Feature freeze:** documentation only — no new firmware methods, models, production jobs, or Hetzner deploy.

---

## Verdict

Client ↔ worker API surface is **contract-compatible in code**. Auth, job create/poll, artifact downloads, admin stock routes, and diagnostics endpoints align between `FirmwareServerAnalysisClient` and `server/firmware-analysis/app.py` (+ diagnostics router). Compatibility is evidenced by **local FastAPI TestClient / unit suites**, not by live production jobs in this freeze.

```
BACKEND_API_COMPATIBILITY=COMPATIBLE
NO_PRODUCTION_JOBS=true
NO_HETZNER_DEPLOY=true
NO_NEW_FIRMWARE_METHODS=true
ARTIFACT_INTEGRITY_CLAIMS_HONEST=true
```

---

## 1. Client endpoints (iOS)

Source: `ios/ScooterCheck/ScooterCheck/FirmwareForensics/FirmwareServerAnalysisClient.swift`  
Default base: `https://api.tuningscanner.de/scootercheck-fw` (overridable via AppSettings).

| Client method | HTTP | Path | Auth |
|---------------|------|------|------|
| `submit` | POST multipart (`meta_json` + `archive`) | `/v1/firmware/jobs` | Bearer JWT and/or `X-ScooterCheck-Token` + `X-ScooterCheck-Client-Id` |
| `poll` | GET | `/v1/firmware/jobs/{jobId}` | same |
| `downloadPlaintext` | GET | `/v1/firmware/jobs/{jobId}/plaintext` | same |
| `decompilePreview` | GET | `/v1/firmware/jobs/{jobId}/decompile?preview_chars=` | same |
| `workerHealth` | GET | `/health` | optional token headers |
| `adminListJobs` | GET | `/v1/firmware/admin/jobs` | auth (admin for meaningful list) |
| `adminStats` | GET | `/v1/firmware/admin/stats` | auth |
| `adminListStock` | GET | `/v1/firmware/admin/stock` | auth |
| `adminPromoteJobToStock` | POST | `/v1/firmware/admin/jobs/{id}/promote-stock` | auth |
| `adminDeleteStock` | DELETE | `/v1/firmware/admin/stock/{refId}` | auth |
| `adminDeleteJob` | DELETE | `/v1/firmware/admin/jobs/{jobId}` | auth |
| `diagnosticsStatus` | GET | `/v1/diagnostics/status` | admin JWT or `ADMIN_API_TOKEN`; falls back to `/health` on 404/401/403 |
| `diagnosticsStartSelftest` | POST | `/v1/diagnostics/selftest` | admin only |
| `diagnosticsSelftest` | GET | `/v1/diagnostics/selftest/{jobId}` | admin only |
| `diagnosticsLastSelftest` | GET | `/v1/diagnostics/selftest/latest` | admin preferred |
| `diagnosticsReportStub` | GET | `/v1/diagnostics/report` | admin; local stub if missing |

Job artifact paths expected by server (poll summaries + full downloads) also include:

- `/functions`, `/callgraph`, `/function-diff`
- `/input-behavior`, `/input-behavior-diff`
- `/activation-forensics`, `/semantic-dataflow`

iOS primary flow uses **submit + poll** (+ optional plaintext/decompile). Extra artifact GETs are server-side complete and covered by backend tests; the app merges server JSON into `FirmwareLocalAnalysisPipeline` when present.

---

## 2. Server routes (worker)

Source: `server/firmware-analysis/app.py`, `job_auth.py`, `diagnostics_routes.py`.

### Public / health

| Method | Path | Notes |
|--------|------|-------|
| GET | `/health` | Flags: decrypt/ghidra/jwt/apiToken/adminToken, authMode, tool configured bits — **no secrets** |

### User jobs

| Method | Path |
|--------|------|
| POST | `/v1/firmware/jobs` |
| GET | `/v1/firmware/jobs/{job_id}` |
| GET | `/v1/firmware/jobs/{job_id}/plaintext` |
| GET | `/v1/firmware/jobs/{job_id}/decompile` |
| GET | `/v1/firmware/jobs/{job_id}/functions` |
| GET | `/v1/firmware/jobs/{job_id}/callgraph` |
| GET | `/v1/firmware/jobs/{job_id}/function-diff` |
| GET | `/v1/firmware/jobs/{job_id}/input-behavior` |
| GET | `/v1/firmware/jobs/{job_id}/input-behavior-diff` |
| GET | `/v1/firmware/jobs/{job_id}/activation-forensics` |
| GET | `/v1/firmware/jobs/{job_id}/semantic-dataflow` |

### Admin

| Method | Path |
|--------|------|
| GET | `/v1/firmware/admin/jobs` |
| GET | `/v1/firmware/admin/stats` |
| GET/POST/DELETE | `/v1/firmware/admin/stock` (+ `/{ref_id}`) |
| POST | `/v1/firmware/admin/jobs/{job_id}/promote-stock` |
| DELETE | `/v1/firmware/admin/jobs/{job_id}` |
| GET | `/v1/firmware/admin/reference-catalogs` |
| GET | `/v1/firmware/admin/reference-inventory` |
| POST | `/v1/firmware/admin/reference-catalogs/batch-test` |
| POST | `/v1/firmware/admin/reference-catalogs/build` |

### Diagnostics (Cycle 11 — included from `app.py`)

| Method | Path | Gate |
|--------|------|------|
| GET | `/v1/diagnostics/status` | true admin only |
| POST | `/v1/diagnostics/selftest` | true admin; single-flight |
| GET | `/v1/diagnostics/selftest/{job_id}` | true admin |
| GET | `/v1/diagnostics/selftest/latest` | true admin |

`diagnostics_routes.py` header still says “draft — NOT wired”; **code fact:** `APP.include_router(create_diagnostics_router(...))` is present in `app.py`. Client still treats 404 as `routeNotAvailable` with `/health` fallback — honest UI if an older deploy lacks the router.

---

## 3. Auth model (honest)

| Mechanism | Header | Job ownership | Admin |
|-----------|--------|---------------|-------|
| ScooterCheck login JWT | `Authorization: Bearer …` | `user:<sub>` (preferred) | JWT `role=admin` |
| Shared API token | `X-ScooterCheck-Token` | **No** unique owner unless `TRUST_API_TOKEN_CLIENT_ID=1` (legacy, spoofable) | Only if `API_TOKEN_GRANTS_ADMIN=1` (**CRITICAL** on `/health`; default off) |
| Admin API token | `X-ScooterCheck-Token` == `ADMIN_API_TOKEN` | admin access | yes |
| Client id | `X-ScooterCheck-Client-Id` | metadata; not crypto identity by default | — |

Rules encoded in `job_auth.py` / `require_auth`:

- Unauthorized job access → **404** (no metadata leak).
- Prefer JWT when both JWT and shared token are sent.
- Diagnostics refuse open auth and shared-token-admin CRITICAL path.

iOS: `hasAuthCredential` = JWT **or** API token **or** admin token; `loginRequired` if none. Diagnostics require `isDiagnosticsAdmin` (admin token or admin JWT).

---

## 4. Job flow (freeze-compatible description)

```
App offline local pipeline (FirmwareLocalAnalysisPipeline)
        │ optional
        ▼
POST /v1/firmware/jobs  →  state=queued (upload stored)
        ▼
Background process_job: extract → DECRYPT_CMD → optional Ghidra/r2/YARA/…
        ▼
GET /v1/firmware/jobs/{id}  until completed|failed
        ▼
Optional GET …/plaintext|decompile|functions|…
        ▼
FirmwareLocalAnalysisPipeline.mergingServerResult → FirmwareForensicReport
```

**This freeze audit:** no `POST /v1/firmware/jobs` against production, no Hetzner deploy, no Ghidra production run. Compatibility claim rests on:

- Route/auth parity (client vs `app.py`)
- Server suites: `test_phase22h_e2e.py`, `test_phase22h2_jwt_e2e.py`, `test_cycle9_server_validation.py`, `test_job_auth.py`, `test_upload_integrity_sha256.py`, `test_path_confinement.py`, `test_diagnostics_routes.py`, phase 23x JWT artifact tests

App remains offline-capable when base URL/auth absent (`notConfigured` / local-only report).

---

## 5. Integrity of analysis artifacts (honesty)

| Claim | Code reality | Freeze posture |
|-------|--------------|----------------|
| Upload SHA-256 recorded | `archiveSHA256` on job; `test_upload_integrity_sha256.py` | Honest |
| Subject fingerprint | `subjectSHA256` on deep analysis / investigation refs | Honest |
| Pack seals (BLE sessions) | `PackIntegrity` → `integrity-manifest.json` SHA-256 | Honest; verify on load |
| `analysisCompleteness` | `analysis_completeness.py`: `FULL_ANALYSIS` = completed **function catalog/export**, **not** proof of whole-firmware coverage; `PARTIAL_ANALYSIS` / `TRUNCATED` / `FAILED` / `NOT_SUPPORTED` | Honest — limitations arrays required |
| Stock / OEM reference | `stockDiff`: `identical` \| `different` \| `noReference`; cross-model fallback refused | Honest |
| Imported file = installed FW | **Never** — `FirmwareForensicModels` / Dual-Source / PDF disclaimer | Honest |
| Catalog miss = manipulation | Stock catalog incomplete → `notInCatalog` / `abweichend`, not automatic custom | Honest |
| Reference trust | `referenceTrust` / community vs OEM surfaced in PDF/UI | Honest |
| Ghidra / LLM | Optional; LLM default off (`allowLLM`); health flags only | Honest |

Gate: **`ARTIFACT_INTEGRITY_CLAIMS_HONEST=true`** for TF chrome — do not market FULL_ANALYSIS as “entire binary proven”.

---

## 6. FAQ vs firmware-lab claims

| FAQ claim | Code | Status |
|-----------|------|--------|
| Firmware-ZIP auswerten, no flash | `FirmwareForensicsHubView` + local pipeline; BleWriteGate blocks flash | ALIGNED |
| Treffer = file hints; gesture needs BLE/Vergleichstest | Dual-Source / correlators; imported ≠ installed | ALIGNED |
| Board FW versions + stock catalog | `StockFirmwareCatalog` (+ remote additive merge) | ALIGNED |
| Custom markers textual, not full binary proof | Scorer / TrackClassifier regex; deep analysis optional | ALIGNED |
| Not chip lab / not every bytecode | Local static + optional server deep; completeness limitations | ALIGNED |
| Server deep analysis always available | Requires configured base URL + auth + worker tools (`decryptConfigured`, etc.) | ALIGNED if UI shows grades; do not claim always-on |

See also `docs/release/SCOOTERCHECK_TF_VEHICLE_DIAGNOSTICS.md` §FAQ for Auslese-depth wording issues.

---

## 7. Explicit non-actions (freeze)

- No production firmware jobs submitted from this agent.
- No Hetzner deploy / CD trigger.
- No new decrypt methods, models, YARA rules, or Ghidra scripts.
- No invented OEM stock references.

---

## Gate block (§14)

```
BACKEND_API_COMPATIBILITY=COMPATIBLE
CLIENT_SERVER_ROUTE_PARITY=true
AUTH_JWT_PREFERRED=true
AUTH_SHARED_TOKEN_OWNERSHIP_DEFAULT=false
DIAGNOSTICS_ADMIN_ONLY=true
JOB_FLOW_DOCUMENTED=true
PRODUCTION_JOBS_RUN=false
HETZNER_DEPLOY_PERFORMED=false
NEW_FIRMWARE_METHODS_ADDED=false
ARTIFACT_INTEGRITY_CLAIMS_HONEST=true
FULL_ANALYSIS_WHOLE_FW_CLAIM=false
IMPORTED_FILE_EQUALS_INSTALLED_CLAIM=false
FIRMWARE_LAB_OFFLINE_CAPABLE=true
FAQ_FIRMWARE_LAB_ALIGNED=true
```
