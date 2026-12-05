# ScooterCheck — Versioning Strategy (TestFlight RC)

**Role:** ios-developer (§10 / versioning)  
**Branch:** `cursor/testflight-readiness-rc-b100`  
**Date:** 2026-12-05  
**Feature freeze:** no unilateral marketing bump

---

## 1. Decision — keep marketing **1.0.0**

| Field | Source of truth | Current | TF RC policy |
|-------|-----------------|---------|--------------|
| Marketing / user-facing | `MARKETING_VERSION` in `project.pbxproj` → `CFBundleShortVersionString` | **1.0.0** | **Keep 1.0.0** |
| Build / ASC uniqueness | `CURRENT_PROJECT_VERSION` → `CFBundleVersion` | `1` in git; **CI overwrites** | Increment per upload |
| Fastlane pin | `ios/ScooterCheck/fastlane/Fastfile` `MARKETING_VERSION = "1.0.0"` | 1.0.0 | Align with pbx; do not set 5.0.0 |

**Do not** change marketing version to **5.0.0** (or any other major) for this internal TestFlight readiness pass unless the product owner explicitly requests an ASC version train change. ScooterCheck “5” / design-completion naming is a **program label**, not the App Store Connect version string.

Historical ASC evidence (stabilize RC): version **1.0.0** build **822** uploaded successfully — validates the 1.0.0 + rising build-number train.

---

## 2. Internal TestFlight versioning model

```
CFBundleShortVersionString  = 1.0.0          # marketing; stable for internal TF
CFBundleVersion             = N              # monotonic ASC build; N > last TF build
```

### 2.1 How N is chosen today

| Path | Mechanism |
|------|-----------|
| GitHub Actions `testflight.yml` → Fastlane `beta` | `latest_testflight_build_number` for version `1.0.0`, then `max(latest + attempt + salt, GITHUB_RUN_NUMBER)` |
| Codemagic workflow `testflight` | `agvtool new-version -all $((LATEST + 1))` via ASC API |
| Codemagic `ios-build-only` | Local agvtool stamp only — **does not** query/upload ASC |
| Local Xcode archive | Manual; must set build &gt; last TF build before Organizer upload |

### 2.2 Rules

1. **Never reuse** a `CFBundleVersion` already accepted by ASC for the same marketing version.  
2. Prefer **ASC latest + 1** (or Fastlane’s race-safe max) over editing `CURRENT_PROJECT_VERSION` in git permanently.  
3. Leave `CURRENT_PROJECT_VERSION = 1` in the committed pbxproj as a placeholder; CI is authoritative for uploaded builds.  
4. Changelog / TestFlight notes describe the RC contents; they do not require a marketing bump.  
5. App Store customer release (if ever) is a **separate** Freigabe — may then choose 1.0.0 GA or a new marketing train; out of scope for this freeze.

---

## 3. Proposed vs rejected

| Proposal | Status |
|----------|--------|
| Internal TF on **1.0.0** + ASC build increment | **ADOPTED** |
| Unilateral marketing **5.0.0** for “ScooterCheck 5” branding | **REJECTED** for this RC |
| Separate ASC app / bundle for RC | **REJECTED** — keep `com.scootercheck.app` |
| Reset build numbers to 1 | **REJECTED** — continue above last TF build (e.g. &gt; 822) |

---

## 4. Operator checklist (before next TF upload)

1. Confirm Freigabe for upload (GHA or Codemagic `testflight`).  
2. Confirm build machine Xcode ≥ **26** / iOS **26** SDK (`XCODE_SDK_REQUIREMENTS_VALIDATED` — see release build doc).  
3. Confirm marketing still **1.0.0** in Fastfile + pbxproj.  
4. Let CI compute build number; do not hand-edit to a stale value.  
5. After processing, record ASC version/build in the RC Abschlussbericht.  
6. Owner device smoke still required — XCUI suite absent.

---

## 5. Gate

| Gate | Status |
|------|--------|
| `IOS_VERSIONING_STRATEGY` | **PASS** (1.0.0 + ASC build increment documented; 5.0.0 not applied) |
| Marketing version mutated this run | **NO** |
