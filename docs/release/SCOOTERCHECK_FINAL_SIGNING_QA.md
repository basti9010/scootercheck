# ScooterCheck — Final Signing Preflight · QA-Security

**Role:** qa-security (FINAL SIGNING PREFLIGHT)  
**Branch:** `cursor/testflight-readiness-rc-b100`  
**Scan tip:** `72d4485a6238f5a9105b3990e559275163826e12`  
**Product pin:** `a4b33825988f553f01ffc24da8acb9d3d0a42ff2`  
**Date (UTC):** 2026-12-05T07:13:12Z  
**Exclusive artifacts this pass:** this file + `SCOOTERCHECK_SIGNED_PREFLIGHT_MANIFEST.json`  
**Hard bans:** no Codemagic trigger · no GHA `testflight.yml` dispatch · no Fastlane `beta` · no ASC/TestFlight upload · no secret values in docs

---

## Independent recommendation

```
RECOMMENDATION = CONDITIONAL_READY
```

**Rationale:** Security code posture remains freeze-clean (secrets PASS_WITH_NOTES; BleWriteGate SAFETY_CRITICAL hash unchanged vs `a4b3382`). Upload surfaces that publish remain **armed** if started, but **were not triggered** this pass. No signed IPA exists in this agent environment → cannot promote to unconditional READY for Final Signing.

| Option | Chosen? | Why |
|--------|---------|-----|
| **BLOCKED** | No | No committed secrets; BleWriteGate hash match; peer `ios-signed-preflight` has no publishing |
| **CONDITIONAL_READY** | **Yes** | No signed IPA in agent env; Codemagic `testflight` + GHA `testflight.yml` + Fastlane `beta` still auto-upload if started |
| Unconditional READY | No | Would require owner-held signed IPA evidence + deliberate publish path only |

### Conditions for owner promote toward READY

1. Produce signed IPA via **manual** Codemagic `ios-signed-preflight` or equivalent **non-publishing** path (never `testflight` / Fastlane `beta` for preflight).  
2. Fill manifest IPA fields from that artifact (replace `NOT_AVAILABLE`).  
3. Keep publish as **explicit owner order** only (GHA `testflight.yml` or Codemagic `testflight`).  
4. Re-confirm BleWriteGate hash still `39d7140…772e6` on the build tip.

---

## Upload-lock gate board (DO NOT TRIGGER)

| Gate | Status | Evidence |
|------|--------|----------|
| **GHA_TESTFLIGHT_YML_ARMED** | **true** | `.github/workflows/testflight.yml` → `bundle exec fastlane beta` |
| **GHA_TESTFLIGHT_RC_PUSH_TRIGGER** | **ABSENT** | `cursor/testflight-readiness-rc-b100` **not** listed under `on.push.branches` |
| **GHA_TESTFLIGHT_TRIGGERED_THIS_PASS** | **false** | Not dispatched; not started |
| **CODEMAGIC_TESTFLIGHT_SUBMIT** | **true** | `codemagic.yaml` workflow `testflight` → `submit_to_testflight: true` |
| **CODEMAGIC_TESTFLIGHT_TRIGGERED_THIS_PASS** | **false** | Not started |
| **CODEMAGIC_IOS_SIGNED_PREFLIGHT_PRESENT** | **PASS** | Peer commit `7cf4dc7` — workflow `ios-signed-preflight` |
| **CODEMAGIC_IOS_SIGNED_PREFLIGHT_PUBLISHING** | **ABSENT** | No `publishing:` / no `submit_to_testflight` / no ASC integration on that workflow |
| **CODEMAGIC_IOS_BUILD_ONLY_PUBLISHING** | **ABSENT** | `ios-build-only` intentionally no publishing block |
| **FASTFILE_BETA_UPLOADS** | **true** | `ios/ScooterCheck/fastlane/Fastfile` lane `:beta` → `upload_to_testflight` |
| **FASTLANE_BETA_TRIGGERED_THIS_PASS** | **false** | Not executed |
| **ASC_UPLOAD_THIS_PASS** | **false** | No upload performed |
| **SIGNED_IPA_IN_AGENT_ENV** | **NOT_AVAILABLE** | No `*.ipa` on disk |
| **UPLOAD_LOCK_OBSERVED** | **PASS** | All publish surfaces left idle this pass |

### Surface inventory (freeze)

| Surface | Uploads if started? | Use for Final Signing preflight? |
|---------|---------------------|----------------------------------|
| GHA `testflight.yml` | **YES** (Fastlane beta) | **NO** — publish only on owner order |
| Codemagic `testflight` | **YES** (`submit_to_testflight: true`) | **NO** — do not start during preflight |
| Codemagic `ios-signed-preflight` | **NO** | **YES** — signed IPA, no ASC transfer (peer-added; publishing confirmed absent) |
| Codemagic `ios-build-only` | **NO** | YES for compile/signing dry-run |
| GHA `ios-release-build-only.yml` | **NO** | YES for unsigned simulator Release + XCTest |
| Fastlane `beta` | **YES** | **NO** unless owner publish |

---

## SAFETY_CRITICAL — BleWriteGate hash

```
BLE_WRITE_GATE_SHA256 = 39d7140145facd3b1cf0fc27f45d7f07ebf4ec9f8e476c7a97e279b9072772e6
BLE_WRITE_GATE_UNCHANGED_VS_a4b3382 = true
```

| Check | Result |
|-------|--------|
| Path | `ios/ScooterCheck/ScooterCheck/Ninebot/BleWriteGate.swift` |
| SHA-256 @ tip `72d4485` | `39d7140145facd3b1cf0fc27f45d7f07ebf4ec9f8e476c7a97e279b9072772e6` |
| SHA-256 @ pin `a4b3382` | **identical** |
| Git blob SHA-1 tip vs pin | both `c2f653a8018754e4b405a01d161a48225c566d52` |
| `git diff a4b3382 HEAD -- …/BleWriteGate.swift` | empty |
| Product tree `ios/ScooterCheck/ScooterCheck/` vs pin | **0 files changed** |

**Gate:** `SAFETY_CRITICAL_BLE_WRITE_GATE = PASS` (unchanged).

Cross-check: peer `SCOOTERCHECK_FINAL_SIGNING_BLE_CONFIRM.md` reports the same hash / UNCHANGED — independent re-hash on tip `72d4485` agrees.

---

## Secret scan (re-verify, TYPE / LOCATION / RISK only)

```
SECRET_SCAN_CLEAN = PASS_WITH_NOTES
COMMITTED_PRIVATE_KEYS = ABSENT
COMMITTED_ASC_P8 = ABSENT
```

| ID | TYPE | LOCATION | RISK | Notes |
|----|------|----------|------|-------|
| S1 | ASC API key refs | `.github/workflows/testflight.yml` → `${{ secrets.* }}` | **LOW (expected)** | Values not in git |
| S2 | Match / Fastlane env | `ios/ScooterCheck/fastlane/Fastfile` `ENV.fetch` | **LOW (expected)** | CI env only |
| S3 | Docs PEM instruction text | `docs/TESTFLIGHT.md` | **INFO** | Describes `.p8` paste into GitHub Secrets; **no key material** |
| S4 | Placeholder env | `server/firmware-analysis/.env.example` | **LOW** | `change-me*` placeholders |
| S5 | Codemagic ASC integration name | `codemagic.yaml` workflow `testflight` only | **MEDIUM (process)** | Credentials in CM UI; auto-upload if that workflow starts |
| S6 | Runtime client tokens | `AppSettings` UserDefaults (operator-entered) | **MEDIUM (client posture)** | Not repo secrets |

### Absent (good)

- Committed `.p8` / `.pem` / `AuthKey*` / `.mobileprovision`  
- Inline `AKIA…` / `ghp_` / `sk_live_` / Slack tokens  
- Hardcoded JWT (`eyJ…`) in Swift/YAML  
- Inline ASC key values in workflows  

Full prior table: `SCOOTERCHECK_TF_SECRET_SCAN.md` — re-scan on tip confirms same posture.

---

## Peer `ios-signed-preflight` publishing check

Peer commit `7cf4dc7` (`ci(codemagic): add ios-signed-preflight (no ASC publish)`).

| Check | Status |
|-------|--------|
| Workflow id `ios-signed-preflight` present | **PASS** |
| `integrations.app_store_connect` on that workflow | **ABSENT** |
| `publishing:` block | **ABSENT** |
| `submit_to_testflight` | **ABSENT** |
| Comment: “ABSOLUTE: no publishing…” | **PRESENT** |
| Triggered this pass | **false** (qa-security did not start CM) |

**Verdict:** peer addition is **publish-safe** for Final Signing preflight (build signed IPA only). Upload lock on Codemagic **`testflight`** remains: do not start it.

---

## What this agent did / did not do

| Did | Did not |
|-----|---------|
| Upload-lock inventory (GHA / Codemagic / Fastlane) | Trigger Codemagic or GHA TestFlight |
| Secret re-scan (TYPE/LOCATION/RISK) | Print secret values |
| Independent BleWriteGate SHA-256 vs `a4b3382` | Change product / BLE code |
| Confirm peer `ios-signed-preflight` has no publishing | Start `ios-signed-preflight` or produce IPA |
| Write exclusive QA + manifest (`NOT_AVAILABLE` IPA fields) | ASC upload / App Store release / prod deploy |

---

## Return summary (for orchestrator)

```
RECOMMENDATION=CONDITIONAL_READY
UPLOAD_LOCK_OBSERVED=PASS
GHA_TESTFLIGHT_TRIGGERED=false
CODEMAGIC_TESTFLIGHT_TRIGGERED=false
FASTLANE_BETA_TRIGGERED=false
ASC_UPLOAD_THIS_PASS=false
CODEMAGIC_IOS_SIGNED_PREFLIGHT_PUBLISHING=ABSENT
BLE_WRITE_GATE_SHA256=39d7140145facd3b1cf0fc27f45d7f07ebf4ec9f8e476c7a97e279b9072772e6
BLE_WRITE_GATE_UNCHANGED_VS_a4b3382=true
SECRET_SCAN_CLEAN=PASS_WITH_NOTES
SIGNED_IPA_IN_AGENT_ENV=NOT_AVAILABLE
```
