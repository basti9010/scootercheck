# ScooterCheck — TestFlight Readiness · Codemagic (§26 partial / publish risk)

**Role:** qa-security  
**Branch:** `cursor/testflight-readiness-rc-b100`  
**File:** `codemagic.yaml` (repo root)  
**Hard rules this pass:** **Do NOT trigger Codemagic. Do NOT upload to ASC/TestFlight.**

---

## Gate statuses

```
CODEMAGIC_TESTFLIGHT_WORKFLOW_PRESENT=true
CODEMAGIC_SUBMIT_TO_TESTFLIGHT=true
AUTOMATIC_UPLOAD_RISK=HIGH
BUILD_ONLY_WORKFLOW_AVAILABLE=PASS   # via GitHub Actions ios-release-build-only.yml
CODEMAGIC_TRIGGERED_THIS_PASS=false
ASC_UPLOAD_THIS_PASS=false
RECOMMENDED_PUBLISH_PATH=manual_owner_approval_only
```

---

## 1. What the Codemagic workflow does

Workflow id: **`testflight`** (`name: ScooterCheck TestFlight`).

| Step | Behavior |
|------|----------|
| ASC integration | `integrations.app_store_connect: ScooterCheck` |
| Signing | `ios_signing.distribution_type: app_store` · bundle `com.scootercheck.app` |
| Build number | `app-store-connect get-latest-testflight-build-number` then `agvtool new-version` |
| IPA | `xcode-project build-ipa` |
| **Publishing** | `publishing.app_store_connect.submit_to_testflight: **true**` |
| Beta groups | `beta_groups: []` (still submits binary to TestFlight processing) |

### Critical excerpt (behavior, not secrets)

```yaml
publishing:
  app_store_connect:
    auth: integration
    submit_to_testflight: true
    beta_groups: []
```

**Meaning:** Any successful Codemagic run of workflow `testflight` **automatically uploads** the IPA to App Store Connect TestFlight. That is **AUTOMATIC_UPLOAD** risk under feature freeze.

---

## 2. AUTOMATIC_UPLOAD risk assessment

| Factor | Assessment |
|--------|------------|
| Accidental workflow start in Codemagic UI | **HIGH** — single “Start build” publishes |
| Branch / tag auto-build (if enabled in CM UI) | **UNKNOWN** (UI-side; not encoded in YAML) — treat as possible |
| Secrets in git | None for ASC key material — integration lives in Codemagic |
| Feature-freeze conflict | **YES** — freeze wants deliberate owner publish, not CI auto-submit |

**Gate:** `AUTOMATIC_UPLOAD_RISK=HIGH` while `submit_to_testflight: true` remains on the only Codemagic workflow.

---

## 3. Recommendation (do not implement publish here)

1. **Do not start** Codemagic `testflight` during readiness / freeze without explicit owner publish order.  
2. Prefer a **build-only** path for CI proof:
   - **Added this pass:** `.github/workflows/ios-release-build-only.yml`  
     - Release simulator build + XCTest  
     - **Forbids** ASC/Match secrets in job env  
     - **Never** calls `upload_to_testflight` / Fastlane `beta` / Codemagic publish  
3. Optional future Codemagic change (owner/devops, not this agent): add a second workflow e.g. `ios-build-only` with **no** `publishing.app_store_connect` block (or `submit_to_testflight: false`), keep `testflight` publish workflow **manual-only**.  
4. Existing `.github/workflows/testflight.yml` also **uploads** via Fastlane `beta` — treat as publish pipeline; **not** a build-only gate. Do not dispatch it for readiness proof.

---

## 4. Related publish surfaces (inventory)

| Surface | Uploads to TF? | Use for readiness proof? |
|---------|----------------|--------------------------|
| `codemagic.yaml` → `testflight` | **YES** (`submit_to_testflight: true`) | **NO** (auto-upload) |
| `.github/workflows/testflight.yml` | **YES** (`fastlane beta`) | **NO** unless owner ordered upload |
| `.github/workflows/ios-unit-tests.yml` | No | Partial (Debug/test only) |
| `.github/workflows/ios-release-build-only.yml` | **No** | **YES** — `BUILD_ONLY_WORKFLOW_AVAILABLE` |
| `.github/workflows/ios-ui-visual-validation.yml` | No | Visual only |

---

## 5. This pass actions

| Action | Done? |
|--------|-------|
| Document Codemagic auto-submit | **YES** |
| Recommend build-only | **YES** |
| Add GHA `ios-release-build-only.yml` | **YES** |
| Trigger Codemagic | **NO** |
| Upload IPA / call ASC | **NO** |
| Edit Codemagic to disable submit | **NO** (left to owner; documenting risk is enough for freeze) |

---

## Verdict

Codemagic TestFlight workflow is an **automatic publish gun**. Readiness CI must use **build-only** (GHA workflow added). Publish remains an explicit owner decision outside this qa-security pass.
