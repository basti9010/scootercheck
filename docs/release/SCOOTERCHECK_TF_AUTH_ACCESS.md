# ScooterCheck — TestFlight Readiness · Auth / Admin / Owner Isolation (§25)

**Role:** qa-security  
**Branch:** `cursor/testflight-readiness-rc-b100`  
**Hard rule:** **Client hide ≠ authorization.** UI gating is necessary but never sufficient.

---

## Gate statuses

```
NO_TEST_AUTH_BYPASS_IN_RELEASE=PASS
NO_TEST_DATA_IN_PRODUCTION=PASS
ADMIN_UI_HIDE_PRESENT=PASS
ADMIN_SERVER_AUTHZ_PRESENT=PASS
OWNER_ISOLATION_CODE_PRESENT=PASS
CLIENT_HIDE_EQUALS_AUTHZ=FAIL (by design — must stay FAIL)
AUTH_ACCESS_OVERALL=PASS_WITH_NOTES
```

---

## 1. NO_TEST_AUTH_BYPASS_IN_RELEASE

| Control | Evidence | Status |
|---------|----------|--------|
| `DemoAuthBootstrap.swift` absent | `AuthSecurityRegressionTests` · `IntegrationAuthRegressionGateTests` | **PASS** |
| `ScooterCheckApp` always hosts `AuthGateView` | `ScooterCheckApp.swift` — no `authGateEnabled` / `skipLogin` branch | **PASS** |
| `AppFeatureFlags.authGateEnabled = false` absent | Flag not present; regression forbids `= false` | **PASS** |
| `#if DEBUG` auth bypass in `Auth/` | Scan: none | **PASS** |

**Conclusion:** Release path cannot skip login via the historical PR #114 demo bypass. Gate **PASS**.

---

## 2. NO_TEST_DATA_IN_PRODUCTION

| Surface | Finding | Status |
|---------|---------|--------|
| XCTest fixtures (`user@example.com`, synthetic passwords) | Test target only (`ScooterCheckTests`) | **OK** |
| Server pytest JWT helpers | Issue tokens from ephemeral `JWT_SECRET` in test env | **OK** |
| `.env.example` placeholders | `change-me*` — not production values | **OK** |
| App bundle seed users / hardcoded admin password | Not found in app sources | **OK** |

**Conclusion:** Test credentials are confined to tests/examples. Gate **PASS**.

---

## 3. Client hide (necessary, not sufficient)

| UI control | Location | What it does |
|------------|----------|--------------|
| Admin hub entry | `AuthGateView` → `if auth.isAdmin { AdminHubView }` | Hides Administration nav for non-admin |
| Admin-API-Token field | `SettingsView` → `if auth.isAdmin` | Hides dedicated admin token field |
| Diagnostics client gate | `FirmwareServerAnalysisClient.isDiagnosticsAdmin` + `guard` before diagnostics calls | Client refuses to call admin diagnostics without claim |

**Explicit finding:** These are **presentation / client pretenses**. A modified client or crafted HTTP request can still hit the API. Therefore:

```
CLIENT_HIDE_EQUALS_AUTHZ = FAIL   # intentional: hide ≠ authz
```

---

## 4. Real authorization (must hold)

### iOS session policy

- `AuthSessionPolicy.accessTier`: offline admin → `.localOnly` (not `.adminAPI`).
- `AuthSessionStore.requireAdmin()` = `isAdmin && allowsAdminAPI(tier)` — offline admin **cannot** elevate to Admin API.
- Tests: `IntegrationAuthRegressionGateTests.testAdminAPIRequiresAdminTier`, `testNormalUserNeverGetsAdminTier`, `AuthSessionStoreTests` requireAdmin cases.

### Firmware-analysis server

| Rule | Implementation | Tests |
|------|----------------|-------|
| Shared `API_TOKEN` ≠ admin by default | `job_auth.api_token_grants_admin()` default `"0"` | `test_job_auth`, `test_api_auth_security` |
| Admin = JWT `role=admin` **or** `ADMIN_API_TOKEN` | `job_auth.is_admin` / `require_admin` | JWT user denied; admin JWT + admin token allowed |
| Diagnostics stricter than `require_admin` | `diagnostics_routes.enforce_diagnostics_admin` refuses open auth + shared-token-admin | cycle11 / diagnostics route tests |
| Job ownership | `ownerPrincipal` / JWT `user:<sub>`; unauthorized → 404 | `test_owner_jwt_can_read_job`, non-owner denied, `test_shared_api_token_does_not_bypass_ownership` |
| Spoofable Client-Id | `TRUST_API_TOKEN_CLIENT_ID` default `0` | phase 2.2H.1 tests |

### Health CRITICAL posture

If ops sets `API_TOKEN_GRANTS_ADMIN=1`, `/health` reports `authMode=shared_token_admin`, `authSecurityOk=false`, `authSecurityCritical=true`. **Diagnostics must still refuse** shared-token-admin. Live prod flag is **ops-owned** and was historically lagged (see `docs/DEPLOY_SECURITY.md`) — **not re-probed in this TF readiness pass**.

---

## 5. Isolation matrix (code/tests)

| Actor | Admin UI | Admin API | Other user jobs | Diagnostics |
|-------|----------|-----------|-----------------|-------------|
| Signed-out | hidden | denied | denied | denied |
| Active user (online) | hidden | 403 | own only | denied (no admin claim) |
| Admin offline | may see local chrome | **no Admin API tier** | n/a | no live admin API |
| Admin online + JWT | shown | allowed | all (admin) | allowed if role=admin |
| Shared API token only | n/a | denied (default) | not unique owner | **denied** even if grants=1 |
| Dedicated `ADMIN_API_TOKEN` | n/a | allowed | admin | allowed |

---

## 6. Notes / residual

1. **CLIENT_HIDE_EQUALS_AUTHZ stays FAIL** — do not “fix” by adding more UI-only gates.  
2. Live `/health` `apiTokenGrantsAdmin` / `authSecurityOk` not verified from this agent → contributes to **CONDITIONAL_READY**, not code BLOCKED.  
3. Device E2E login (admin vs user) remains owner checklist (`IPHONE_DEVICE_VERIFIED`).

---

## Verdict

**AUTH_ACCESS_OVERALL = PASS_WITH_NOTES** for feature-freeze code posture. Server ownership + admin separation are present in tree with automated tests; UI hide correctly treated as non-authz.
