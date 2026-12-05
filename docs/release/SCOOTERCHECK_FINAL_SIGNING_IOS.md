# ScooterCheck — Final Signing & TestFlight Preflight (iOS)

**Role:** ios-developer (FINAL SIGNING & TESTFLIGHT PREFLIGHT)  
**Branch:** `cursor/testflight-readiness-rc-b100`  
**Mode:** FEATURE FREEZE — signing / build infra + docs only  
**Date:** 2026-12-05  

**Hard rules this pass:** Do **not** start Codemagic `testflight`. Do **not** upload to ASC. Do **not** run Fastlane `beta`.

Companion checklist: [`SCOOTERCHECK_OWNER_SIGNING_CHECKLIST.md`](SCOOTERCHECK_OWNER_SIGNING_CHECKLIST.md).

---

## 1. Identity preserved

| Field | Value | Status |
|-------|--------|--------|
| Bundle ID | `com.scootercheck.app` | **Preserved** (pbxproj Debug + Release) |
| Marketing version | `MARKETING_VERSION` = **1.0.0** | **Preserved** — no bump |
| Build in git | `CURRENT_PROJECT_VERSION` = `1` (placeholder) | CI/agvtool overwrites per run |
| Display name | ScooterCheck | Unchanged |
| Scheme / project | `ScooterCheck` / `ios/ScooterCheck/ScooterCheck.xcodeproj` | Unchanged |

---

## 2. Signing model — DEVELOPMENT_TEAM empty in tree

```
DEVELOPMENT_TEAM = ""   # Debug + Release app target in project.pbxproj
CODE_SIGN_STYLE = Automatic
```

| Fact | Implication |
|------|-------------|
| `DEVELOPMENT_TEAM` is **empty** in the committed pbxproj | Signing credentials are **not** baked into the Xcode project |
| Codemagic `ios_signing` (`distribution_type: app_store`, bundle `com.scootercheck.app`) | Injects certs / provisioning at CI time |
| Fastlane Match (`scootercheck-certs`) | Alternate GHA path — also CI-injected; not available to this agent |
| This agent environment | **Linux VM** — no Xcode, no Apple certs, no Match password, no `.p8` |

**Conclusion:** App Store signing for ScooterCheck is **Codemagic- (or Match-) only** from this freeze perspective. Local archive on a developer Mac requires the owner’s Apple team + profiles; the repo alone cannot produce a distributable signed IPA.

---

## 3. Codemagic workflows (preflight vs upload)

| Workflow id | Xcode | Signing | Build number | IPA | Publishing | Agent may start? |
|-------------|-------|---------|--------------|-----|------------|------------------|
| `ios-build-only` | 26 | app_store / `com.scootercheck.app` | UTC stamp via agvtool (**no** ASC get-latest) | yes | **none** | Prefer for compile dry-run |
| **`ios-signed-preflight`** | **26** | **app_store / `com.scootercheck.app`** | **UTC stamp via agvtool (**no** ASC get-latest)** | **yes** | **none** | **OWNER manual only** — intended signed-IPA proof |
| `testflight` | 26 | app_store / `com.scootercheck.app` | ASC `get-latest-testflight-build-number` + 1 | yes | `submit_to_testflight: true` | **NEVER** without Freigabe |

### 3.1 `ios-signed-preflight` (added this pass)

- Pins `xcode: 26` (ASC SDK floor since 2026-04-28).
- `ios_signing`: `distribution_type: app_store`, `bundle_identifier: com.scootercheck.app`.
- Builds IPA with `xcode-project build-ipa` (project + scheme as above).
- Local/preflight build number only (`9` + UTC `%y%m%d%H` → `agvtool`) — **no** `app-store-connect get-latest-*` (avoids ASC side effects / TF train races). Prefixed stamp is **not** the final upload build number.
- Artifacts: `build/ios/ipa/*.ipa`, `/tmp/xcodebuild_logs/*.log`.
- **No `publishing:` block at all.**
- Comment in yaml: **OWNER must start manually; never auto-trigger upload.**

### 3.2 Upload gun remains gated by process

Workflow `testflight` is **unchanged in publish behavior** (`submit_to_testflight: true`). Clarifying comments state: OWNER manual start only; agents must not start it; use `ios-signed-preflight` for signed IPA without upload.

This agent **did not** start Codemagic, ASC upload, or Fastlane `beta`.

---

## 4. Why this agent cannot produce an IPA

| Requirement | Agent host | Result |
|-------------|------------|--------|
| macOS + Xcode 26 / iOS 26 SDK | Linux cloud VM | Missing |
| Apple Distribution cert + App Store profile | Not in env / not injectable here | Missing |
| `DEVELOPMENT_TEAM` for local Automatic signing | Empty in pbxproj | Missing |
| Codemagic start / Match unlock | Explicitly forbidden this pass | Not run |

Therefore archive and IPA gates below are **NOT_VERIFIED** / **BLOCKED** with exact reasons — not speculative PASS.

---

## 5. Gate statuses (signing / archive / IPA)

| Gate | Status | Exact reason |
|------|--------|--------------|
| `APPLE_SIGNING` | **BLOCKED** | `DEVELOPMENT_TEAM=""` in pbxproj; no certs/profiles/`.p8`/Match secrets on this agent; signing only via Codemagic `ios_signing` (or Match on GHA) which was **not** executed this pass. |
| `IOS_DEVICE_ARCHIVE_VALIDATED` | **NOT_VERIFIED** | No macOS/Xcode on agent; `xcodebuild archive` / Organizer archive **not** run on tip. |
| `IOS_SIGNED_IPA_PRODUCED` | **NOT_VERIFIED** / **BLOCKED** | Agent cannot create IPA here (no Xcode + no signing material). Codemagic `ios-signed-preflight` is wired but **not started** (OWNER manual; no auto-upload path). |
| `CODEMAGIC_IOS_SIGNED_PREFLIGHT_DOCUMENTED` | **PASS** | Workflow `ios-signed-preflight` present in `codemagic.yaml`: xcode 26, app_store signing, build-ipa, local UTC build stamp, artifacts, **no publishing**. |
| `CODEMAGIC_TESTFLIGHT_STARTED` | **NOT_STARTED** | Intentional — Freigabe / auto-upload risk. |
| `ASC_UPLOAD` | **NOT_STARTED** | Intentional. |
| `FASTLANE_BETA` | **NOT_STARTED** | Intentional. |
| `BUNDLE_ID_PRESERVED` | **PASS** | `com.scootercheck.app` |
| `MARKETING_VERSION_PRESERVED` | **PASS** | `1.0.0` |

---

## 6. Owner next step (no agent action)

1. In Codemagic UI, start workflow **`ios-signed-preflight`** only (not `testflight`).  
2. Download IPA + logs from artifacts; confirm signing / bundle / marketing 1.0.0.  
3. Only after Freigabe: start `testflight` or GHA/Fastlane publish paths.  

See owner checklist for the tick-box sequence.
