# ScooterCheck iOS — Release Build / TestFlight Readiness

**Role:** ios-developer (§10, §11, §27, §28)  
**Branch tip at authoring:** `cursor/testflight-readiness-rc-b100`  
**Mode:** FEATURE FREEZE — documentation + release-config only  
**Date:** 2026-12-05  

No Codemagic / TestFlight upload was started from this agent. No marketing-version bump.

---

## 1. Project inventory

| Item | Value |
|------|--------|
| Xcode project | `ios/ScooterCheck/ScooterCheck.xcodeproj` |
| Workspace | none (`XCODE_WORKSPACE` empty in Codemagic) |
| Scheme | `ScooterCheck` (shared: `xcshareddata/xcschemes/ScooterCheck.xcscheme`) |
| Archive configuration | Release (`ArchiveAction` → Release) |
| App target | `ScooterCheck` → product `ScooterCheck.app` |
| Unit-test target | `ScooterCheckTests` → `ScooterCheckTests.xctest` (`com.scootercheck.app.tests`) |
| UITest / XCUI target | **absent** |
| Bundle ID | `com.scootercheck.app` |
| Display name | ScooterCheck |
| Deployment target | **iOS 16.0** (`IPHONEOS_DEPLOYMENT_TARGET`) |
| Device family | iPhone + iPad (`TARGETED_DEVICE_FAMILY = 1,2`) |
| Swift | 5.0 |
| `MARKETING_VERSION` | **1.0.0** (Debug + Release; do not unilaterally change) |
| `CURRENT_PROJECT_VERSION` | **1** in `project.pbxproj` (CI/agvtool/fastlane overwrite for TF uploads) |
| Info.plist | `ios/ScooterCheck/ScooterCheck/Info.plist` (`GENERATE_INFOPLIST_FILE = NO` for app) |
| Privacy Manifest | `ios/ScooterCheck/ScooterCheck/PrivacyInfo.xcprivacy` (in Resources) |
| Entitlements file | **none** — no `CODE_SIGN_ENTITLEMENTS`, no `*.entitlements` in tree |
| `DEVELOPMENT_TEAM` | empty string in pbxproj (CI injects via Match / Codemagic signing) |
| Code sign style (local pbx) | Automatic |

### 1.1 Info.plist privacy / capability keys

| Key | Purpose |
|-----|---------|
| `NSBluetoothAlwaysUsageDescription` | BLE scan / Auslesen / Radar |
| `NSBluetoothPeripheralUsageDescription` | Legacy Bluetooth string (same copy) |
| `NSLocationWhenInUseUsageDescription` | Scooter finden heatmap |
| `NSMotionUsageDescription` | Finden path / weak-GPS assist |
| `NSCameraUsageDescription` | AR Signal-Finder tracking |
| `NSPhotoLibraryUsageDescription` | Photos attached to Prüfungen |
| `NSPhotoLibraryAddUsageDescription` | Share → save to library |
| `UIBackgroundModes` = `bluetooth-central` | BLE central background |
| `ITSAppUsesNonExemptEncryption` = `false` | Export compliance |
| URL scheme | `scootercheck` (`CFBundleURLTypes`) |

### 1.2 PrivacyInfo.xcprivacy

- `NSPrivacyTracking` = false; empty tracking domains / collected data types  
- Accessed API: `NSPrivacyAccessedAPICategoryUserDefaults` reason `CA92.1`  
- Present in app target Resources (pbxproj confirmed)

### 1.3 Entitlements / signing surface

- No push, App Groups, Associated Domains, or Keychain Access Groups declared via entitlements plist.  
- Background BLE is Info.plist-only (`bluetooth-central`).  
- App Store distribution signing is expected via Fastlane Match (`basti9010/scootercheck-certs`) or Codemagic `ios_signing` + ASC integration — **not** verified in this Linux agent.

---

## 2. Codemagic (`codemagic.yaml`)

### 2.1 Existing workflow `testflight` — upload risk

```yaml
publishing:
  app_store_connect:
    submit_to_testflight: true
```

| Risk ID | Severity | Detail |
|---------|----------|--------|
| `RISK-IOS-CM-SUBMIT-TF-TRUE` | **P0 process** | Starting workflow `testflight` uploads IPA to ASC / TestFlight. **Do not start** without owner Freigabe. |
| `RISK-IOS-CM-XCODE-16.2-BELOW-ASC-SDK-FLOOR` | **P0 build/config (mitigated in yaml)** | Was `xcode: 16.2`. Since **2026-04-28**, ASC requires **Xcode 26+ / iOS 26 SDK** (Apple: [SDK minimum requirements](https://developer.apple.com/support/upcoming-requirements/requirement-20260428a), [News 2026-02-03](https://developer.apple.com/news/?id=ueeok6yw), [Upload builds](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/)). **Release-config fix this run:** both workflows now pin `xcode: 26`. A 16.2-built binary remains ASC-ineligible if anyone reverts the pin. |

Other notes on `testflight` workflow:

- Project/scheme/bundle match repo: `ios/ScooterCheck/ScooterCheck.xcodeproj`, scheme `ScooterCheck`, `com.scootercheck.app`
- Build number: `agvtool` ← `get-latest-testflight-build-number + 1`
- Artifacts: IPA + xcodebuild logs
- This agent **did not** start Codemagic

### 2.2 Build-only separation (added)

Workflow **`ios-build-only`** (name: *ScooterCheck iOS Build Only*):

- Builds IPA via `xcode-project build-ipa`
- Pins **`xcode: 26`** (Codemagic has 26.x images; meets ASC SDK floor for a future upload)
- Sets build number from `GITHUB_RUN_NUMBER`-style local stamp / `agvtool` without requiring ASC latest when API unavailable — uses timestamp fallback so dry builds still number
- **No `publishing:` block** — no App Store Connect submit, no `submit_to_testflight`
- Intended for compile/sign dry-runs and IPA artifact inspection without TF side effects

**Operator rule:** Prefer `ios-build-only` for readiness dry-runs. Use `testflight` only after Freigabe **and** after confirming Codemagic Xcode ≥ 26 on that workflow.

GitHub Actions parallel path: `.github/workflows/testflight.yml` already refuses upload if iOS SDK major &lt; 26; Fastlane `beta` uploads via API (also Freigabe-gated by secrets + branch list).

---

## 3. XCODE_SDK_REQUIREMENTS_VALIDATED

| Field | Status |
|-------|--------|
| Gate | **`XCODE_SDK_REQUIREMENTS_VALIDATED=PARTIAL`** |
| Apple floor (in force since 2026-04-28) | iOS apps uploaded to ASC must be built with **Xcode 26+** using **iOS 26 SDK+** |
| Sources checked | Apple Upcoming Requirements `requirement-20260428a`; Apple News `ueeok6yw` (2026-02-03); ASC Help “Upload builds” supported Xcode table (Built using Xcode 26+) |
| Repo GHA TestFlight | Selects Xcode 26.x when present; **fails** if SDK &lt; 26 — aligned with Apple floor |
| Codemagic `testflight` workflow | Pin raised **16.2 → 26** this run (yaml only; Codemagic not executed) |
| Codemagic `ios-build-only` | `xcode: 26`, no `publishing:` → **aligned** for dry IPA |
| This agent | Linux VM — cannot execute `xcodebuild` / prove a local 26 SDK archive |

**Verdict:** Apple floor documented; GHA already SDK-gated; Codemagic yaml pins updated to 26. Status remains **PARTIAL** until a Mac/Codemagic run proves an iOS 26 SDK archive on this tip (not done here).

---

## 4. Device archive / signing gates

| Gate | Status | Reason |
|------|--------|--------|
| `IOS_DEVICE_ARCHIVE_VALIDATED` | **`NOT_VERIFIED`** | Agent host is Linux; no Xcode, no `generic/platform=iOS` archive executed here. No IPA produced by this run. |
| `APPLE_SIGNING` | **`BLOCKED`** | `DEVELOPMENT_TEAM` empty in pbxproj; no Apple certs/profiles/`.p8`/Match password available to this agent; Match repo `scootercheck-certs` not accessible from this environment. Prior TF success (e.g. build **822** / version 1.0.0 on stabilize RC) is historical evidence only — not re-verified on this tip. |

### 4.1 How a human/Mac would archive (reference only)

1. Open `ios/ScooterCheck/ScooterCheck.xcodeproj`, scheme `ScooterCheck`, destination Any iOS Device.  
2. Set Team / use Match App Store profile.  
3. Product → Archive (Release).  
4. Or: `bundle exec fastlane beta` with ASC + Match secrets (uploads — Freigabe required).  
5. Or: Codemagic `ios-build-only` for IPA without TF submit.

---

## 5. Smoke / XCUI gaps (honest)

| Layer | Status |
|-------|--------|
| XCTest unit / integration (`ScooterCheckTests`, ~70+ files) | Present; CI via `.github/workflows/ios-unit-tests.yml` |
| Design ImageRenderer snapshots | Present; **not** full-app XCUI |
| **XCUIApplication / XCUITest target** | **Missing** — no UI test target, no UI smoke suite |
| Device smoke (install TF → login → Auslesen → Export → Radar) | Owner checklist only (`IPHONE_DEVICE_VERIFIED=false` until ticked) |
| Codemagic / GHA TF upload this run | **Not started** |

`IOS_UI_SMOKE_XCUI=NOT_PRESENT`  
`IOS_DEVICE_SMOKE=NOT_RUN`

---

## 6. Gate summary (ios-developer return)

| Gate | Status |
|------|--------|
| `IOS_PROJECT_DOCUMENTED` | **PASS** |
| `XCODE_SDK_REQUIREMENTS_VALIDATED` | **PARTIAL** (Apple floor known; Codemagic pin → 26; archive not executed here) |
| `IOS_DEVICE_ARCHIVE_VALIDATED` | **NOT_VERIFIED** |
| `APPLE_SIGNING` | **BLOCKED** |
| `CODEMAGIC_BUILD_ONLY_SEPARATION` | **DOCUMENTED + workflow `ios-build-only` added (no publish)** |
| `CODEMAGIC_TF_UPLOAD` | **NOT_STARTED** (intentional) |
| `IOS_UI_SMOKE_XCUI` | **NOT_PRESENT** |
| Marketing version change to 5.0.0 | **NOT_DONE** (correct — keep 1.0.0) |

See also: `docs/release/SCOOTERCHECK_VERSIONING.md`.
