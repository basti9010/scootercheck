# ScooterCheck — TestFlight Readiness · QA-Security Summary (§18 / §24–§26 / §29 partial)

**Role:** qa-security (feature freeze)  
**Branch:** `cursor/testflight-readiness-rc-b100`  
**Tip (scan):** `6ca8a8b49bd0f983c04ed77e587340e2680dcee2`  
**Date:** 2026-12-05  
**Hard bans this pass:** no Codemagic trigger · no ASC/TestFlight upload · no prod deploy · no secret values in docs

### Exclusive sibling artifacts

| Doc | Scope |
|-----|-------|
| [`SCOOTERCHECK_TF_SECRET_SCAN.md`](./SCOOTERCHECK_TF_SECRET_SCAN.md) | §24 secret scan |
| [`SCOOTERCHECK_TF_AUTH_ACCESS.md`](./SCOOTERCHECK_TF_AUTH_ACCESS.md) | §25 auth/admin/owner |
| [`SCOOTERCHECK_TF_CODEMAGIC.md`](./SCOOTERCHECK_TF_CODEMAGIC.md) | §26 Codemagic / publish risk |

**CI addition (build-only):** `.github/workflows/ios-release-build-only.yml`

---

## Independent release recommendation

```
RECOMMENDATION = CONDITIONAL_READY
```

**Not BLOCKED** on security code posture for an *internal* TestFlight RC *once owner explicitly publishes*.  
**Not unconditional READY** because: (1) Codemagic + GHA `testflight.yml` remain automatic-upload paths if someone starts them; (2) live prod `API_TOKEN_GRANTS_ADMIN` / `authSecurityOk` not re-verified from this agent; (3) device E2E admin/user isolation not owner-signed (`IPHONE_DEVICE_VERIFIED`).

| If… | Then… |
|-----|--------|
| Owner needs CI proof without publish | Use **`ios-release-build-only`** only |
| Owner orders Internal TF binary | Use **manual** publish (GHA `testflight.yml` or Codemagic) with explicit approval — **not** this readiness agent |
| Live health shows `apiTokenGrantsAdmin=true` | Treat server admin collapse as **ops BLOCKER** for diagnostics trust (app TF binary may still ship with auth gate) |

---

## Gate board

| Gate | Status | Evidence |
|------|--------|----------|
| **SECRET_SCAN_CLEAN** | **PASS_WITH_NOTES** | No committed PEM/P8/JWT/cloud keys; CI uses `secrets.*` |
| **COMMITTED_PRIVATE_KEYS** | **ABSENT** | Filesystem + content scan |
| **NO_TEST_AUTH_BYPASS_IN_RELEASE** | **PASS** | No DemoAuthBootstrap; AuthGate always on; flags clean |
| **NO_TEST_DATA_IN_PRODUCTION** | **PASS** | Fixtures in XCTest/pytest/`.env.example` only |
| **ADMIN_UI_HIDE_PRESENT** | **PASS** | Settings + AuthGate `if auth.isAdmin` |
| **ADMIN_SERVER_AUTHZ_PRESENT** | **PASS** | JWT admin / `ADMIN_API_TOKEN`; diagnostics stricter gate |
| **OWNER_ISOLATION_CODE_PRESENT** | **PASS** | `job_auth` + API auth security tests |
| **CLIENT_HIDE_EQUALS_AUTHZ** | **FAIL** (required honesty) | Hide ≠ authz — server must enforce (and does in code) |
| **CODEMAGIC_SUBMIT_TO_TESTFLIGHT** | **true** | `codemagic.yaml` publishing block |
| **AUTOMATIC_UPLOAD_RISK** | **HIGH** | Codemagic + Fastlane beta paths |
| **BUILD_ONLY_WORKFLOW_AVAILABLE** | **PASS** | `.github/workflows/ios-release-build-only.yml` |
| **CODEMAGIC_TRIGGERED_THIS_PASS** | **false** | Not started |
| **ASC_UPLOAD_THIS_PASS** | **false** | Not performed |
| **LIVE_PROD_AUTH_POSTURE_VERIFIED** | **NOT_VERIFIED** | Ops `/health` not probed here |
| **IPHONE_DEVICE_VERIFIED** | **false** | Owner checklist |
| **FEATURE_FREEZE_SECURITY** | **CONDITIONAL_READY** | See recommendation |

---

## §18 — Security posture (freeze)

ScooterCheck remains **read-only diagnosis** on the BLE write path (`BleWriteGate` default-deny — out of band for this exclusive doc set but unchanged by this pass). Auth recovery controls remain: AuthGate root, no demo bypass, offline admin cannot elevate to Admin API, shared API token is not diagnostics admin.

Freeze-compatible actions taken: **documentation + build-only workflow only**. No publish, no Codemagic edit that would require live CM credentials.

---

## §24 — Secret scan (summary)

See full table in `SCOOTERCHECK_TF_SECRET_SCAN.md`.

- **PASS_WITH_NOTES:** no high-risk secret values in Swift/plist/YAML/CI.  
- Notes: runtime UserDefaults token storage; Codemagic integration secrets outside git; docs describe `.p8` handling without embedding keys.

---

## §25 — Auth / access (summary)

See `SCOOTERCHECK_TF_AUTH_ACCESS.md`.

- Bypass absent; test data not in production app sources.  
- UI hide present; **server authz present** for admin + job ownership.  
- Explicit: **client hide ≠ authz**.

---

## §26 — Codemagic / CI publish (summary)

See `SCOOTERCHECK_TF_CODEMAGIC.md`.

- `submit_to_testflight: true` ⇒ **AUTOMATIC_UPLOAD_RISK=HIGH**.  
- Mitigated for readiness proof by **GHA build-only** workflow (no ASC secrets, no upload).  
- Recommend owner keep Codemagic publish **manual-only**; optional future CM build-only workflow.

---

## §29 partial — Independent draft

| Option | Chosen? | Why |
|--------|---------|-----|
| **BLOCKED** | No | No committed secrets; auth bypass absent; ownership/admin authz coded + tested |
| **CONDITIONAL_READY** | **Yes** | Auto-upload surfaces still armed; live prod auth flags + device E2E unverified |
| Unconditional READY | No | Would ignore AUTOMATIC_UPLOAD_RISK and live ops gap |

### Conditions to promote toward READY (owner)

1. Confirm live `/health`: `apiTokenGrantsAdmin=false`, `authSecurityOk=true`.  
2. Use only **build-only** CI for freeze validation runs.  
3. Any TF upload: explicit owner order + changelog; prefer single controlled workflow.  
4. Device checklist: admin vs user isolation, Serverdiagnose forbidden for user.  
5. Prefer disabling or isolating Codemagic auto-submit (ops) before broad branch builds.

---

## What this agent did / did not do

| Did | Did not |
|-----|---------|
| Secret scan (TYPE/LOCATION/RISK) | Print any secret values |
| Auth/owner isolation review from code/tests | Live login against production |
| Document Codemagic auto-submit risk | Trigger Codemagic |
| Add `ios-release-build-only.yml` | Upload IPA / call ASC |
| Draft CONDITIONAL_READY | Merge, App Store release, prod deploy |
