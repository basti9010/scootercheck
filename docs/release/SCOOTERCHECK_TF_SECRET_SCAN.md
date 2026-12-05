# ScooterCheck — TestFlight Readiness · Secret Scan (§24)

**Role:** qa-security  
**Branch:** `cursor/testflight-readiness-rc-b100`  
**Tip SHA:** `6ca8a8b49bd0f983c04ed77e587340e2680dcee2` (at scan time)  
**Scope:** Swift · plist · YAML/CI · Fastlane · Codemagic  
**Hard rule:** Report **TYPE / LOCATION / RISK only**. Never print secret values.

---

## Gate

```
SECRET_SCAN_CLEAN=PASS_WITH_NOTES
COMMITTED_PRIVATE_KEYS=ABSENT
COMMITTED_ASC_P8=ABSENT
CI_SECRET_REFS_ONLY=PASS
```

---

## Method

Static ripgrep / filesystem scan over tip (no live Codemagic/ASC calls):

- Private-key PEM markers (`BEGIN … PRIVATE KEY`)
- `.p8` / `.pem` / `.env` / `AuthKey*` / provisioning profiles
- Hardcoded API/JWT/AWS/GitHub token shapes
- Swift assignments resembling secrets
- Info.plist / xcconfig secret keys
- Workflow YAML: require `${{ secrets.* }}` indirection (not inline values)

---

## Findings (TYPE / LOCATION / RISK)

| ID | TYPE | LOCATION | RISK | Notes |
|----|------|----------|------|-------|
| S1 | ASC API key material | GitHub Actions secrets refs in `.github/workflows/testflight.yml` | **LOW (expected)** | Env vars map to `secrets.APP_STORE_CONNECT_*` / `MATCH_*` — values not in git |
| S2 | ASC API key material | `docs/testflight.workflow.yml` (docs copy) | **LOW** | Same pattern — documentation mirror of workflow secrets refs |
| S3 | Match / certs repo auth | Fastlane `ios/ScooterCheck/fastlane/Fastfile` via `ENV.fetch(...)` | **LOW (expected)** | Reads CI env only; no embedded PEM/password |
| S4 | Documentation PEM marker text | `docs/TESTFLIGHT.md` (setup instructions) | **INFO** | Describes how operators paste a `.p8` into GitHub Secrets; **no key material committed** |
| S5 | Placeholder env defaults | `server/firmware-analysis/.env.example` (`API_TOKEN`, `ADMIN_API_TOKEN`, `JWT_SECRET` placeholders) | **LOW** | Explicit `change-me*` placeholders; secure defaults `API_TOKEN_GRANTS_ADMIN=0` |
| S6 | Client-stored tokens (runtime) | `AppSettings.swift` UserDefaults keys for firmware API / admin token | **MEDIUM (client posture)** | Operator-entered tokens persist on device — not repo secrets; expected for Serverdiagnose |
| S7 | Test-only credentials | `ScooterCheckTests/*` (`user@example.com` / synthetic passwords) | **LOW** | Confined to XCTest target; see `NO_TEST_DATA_IN_PRODUCTION` |
| S8 | Codemagic ASC integration name | `codemagic.yaml` `integrations.app_store_connect` + `publishing` | **MEDIUM (process)** | No key values in YAML; integration credentials live in Codemagic UI — see CODEMAGIC doc for automatic upload risk |
| S9 | Deploy SSH / smoke admin | `.github/workflows/deploy-hetzner.yml` → `secrets.HETZNER_*` / `SMOKE_ADMIN_TOKEN` | **LOW (expected)** | Masked; out of iOS TF upload path; not triggered by this readiness pass |

### Absent (good)

| Check | Result |
|-------|--------|
| Committed `.p8` / `.pem` / `AuthKey*` | **ABSENT** |
| Committed `.env` with real secrets | **ABSENT** |
| Inline AWS `AKIA…` / `ghp_` / `sk_live_` / Slack tokens | **ABSENT** |
| Hardcoded JWT (`eyJ…`) in Swift/YAML | **ABSENT** |
| Info.plist embedded API keys | **ABSENT** |
| xcconfig secret values | **ABSENT** |

---

## Residual risks (not committed secrets)

1. **Operator mis-paste** of ASC `.p8` into a PR comment or commit — process control only.  
2. **Codemagic integration store** holds ASC credentials outside git — rotation is ops-owned.  
3. **Match private certs repo** name is documented (`basti9010/scootercheck-certs`) — access control is on that repo, not a secret leak by itself.

---

## Verdict

**SECRET_SCAN_CLEAN = PASS_WITH_NOTES** — no high-risk secret values found in Swift/plist/YAML/CI on tip. Proceed under feature freeze; rotate only if ops suspects Codemagic/GitHub secret exposure outside this scan.
