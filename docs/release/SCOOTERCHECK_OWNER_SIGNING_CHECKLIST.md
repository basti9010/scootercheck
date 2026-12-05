# ScooterCheck — Owner Signing Checklist (Internal TestFlight)

**Audience:** Product Owner / release operator  
**Branch:** `cursor/testflight-readiness-rc-b100`  
**Related:** [`SCOOTERCHECK_FINAL_SIGNING_IOS.md`](SCOOTERCHECK_FINAL_SIGNING_IOS.md)  
**Date:** 2026-12-05  

Agents under feature freeze **must not** start Codemagic `testflight`, ASC upload, or Fastlane `beta`. This checklist is for **human OWNER** actions.

---

## A. Identity (confirm before any CI start)

- [ ] Bundle ID is **`com.scootercheck.app`**
- [ ] Marketing version remains **`1.0.0`** (do not bump to 5.0.0 for this RC)
- [ ] Project: `ios/ScooterCheck/ScooterCheck.xcodeproj`, scheme **`ScooterCheck`**
- [ ] Understood: `DEVELOPMENT_TEAM` is **empty** in git — signing happens in Codemagic / Match, not from the committed pbx alone

---

## B. Signed IPA preflight (no upload)

Use workflow id **`ios-signed-preflight`** (*ScooterCheck iOS Signed Preflight*).

- [ ] Codemagic connected to this repo / tip branch
- [ ] Codemagic iOS signing configured: **App Store** distribution for `com.scootercheck.app`
- [ ] Xcode image **26** selected by yaml (do not revert to 16.2)
- [ ] Start **`ios-signed-preflight` only** — do **not** start `testflight`
- [ ] Confirm workflow has **no publishing** block (IPA + logs artifacts only)
- [ ] Build number is local/preflight UTC stamp with `9` prefix (no ASC get-latest on this workflow)
- [ ] Download `*.ipa` and xcodebuild logs from artifacts
- [ ] Spot-check IPA: bundle id, short version **1.0.0**, signed for App Store distribution

**Gate after success:** treat `IOS_SIGNED_IPA_PRODUCED` / archive proof as owner-verified for this tip.  
**Until then:** agent gates remain **NOT_VERIFIED** / **BLOCKED** (Linux agent cannot archive).

Optional dry-run without treating as “signed preflight proof”: workflow `ios-build-only` (also no publishing).

---

## C. Do not start until Freigabe

- [ ] Explicit Product Owner Freigabe recorded for **ASC / TestFlight upload**
- [ ] Tip CI / readiness gates acceptable for Internal TF
- [ ] Prefer publishing only after `ios-signed-preflight` IPA looks correct

---

## D. Upload path (OWNER only — after Freigabe)

Pick **one** publish path; both upload.

### D1. Codemagic `testflight`

- [ ] Freigabe confirmed  
- [ ] Start workflow **`testflight`** manually (never auto-trigger)  
- [ ] Accept that `submit_to_testflight: true` **uploads** the IPA  
- [ ] Confirm ASC processing / TestFlight build appears for **1.0.0** + new build number  
- [ ] Record ASC version/build in Abschlussbericht  

### D2. GitHub Actions + Fastlane `beta`

- [ ] Freigabe confirmed  
- [ ] Secrets / Match / ASC API key available on GHA  
- [ ] Dispatch `.github/workflows/testflight.yml` only with Freigabe  
- [ ] Confirm Xcode ≥ 26 / iOS 26 SDK on runner  
- [ ] Record ASC version/build  

---

## E. After Internal TF build is available

- [ ] Invite / notify internal testers  
- [ ] Device smoke (login → Auslesen → Export → Radar / Finden) — XCUI suite absent  
- [ ] Tick `IPHONE_DEVICE_VERIFIED` only after real device pass  

---

## F. Absolute prohibitions (feature freeze / agents)

| Action | Allowed? |
|--------|----------|
| Start Codemagic `ios-signed-preflight` (OWNER) | Yes — preferred for IPA proof |
| Start Codemagic `ios-build-only` | Yes — dry-run |
| Start Codemagic `testflight` without Freigabe | **No** |
| Agent starts any Codemagic / ASC / Fastlane beta | **No** |
| Change marketing version unilaterally | **No** |
| Change bundle id | **No** |

---

## Gate snapshot agents leave for OWNER

| Gate | Agent status (until OWNER runs B) |
|------|-----------------------------------|
| `APPLE_SIGNING` | **BLOCKED** — empty `DEVELOPMENT_TEAM`; no secrets on agent |
| `IOS_DEVICE_ARCHIVE_VALIDATED` | **NOT_VERIFIED** — no Xcode on agent |
| `IOS_SIGNED_IPA_PRODUCED` | **NOT_VERIFIED** / **BLOCKED** — agent cannot create IPA; preflight workflow not started |
| `CODEMAGIC_IOS_SIGNED_PREFLIGHT_DOCUMENTED` | **PASS** |
| `CODEMAGIC_TESTFLIGHT_STARTED` | **NOT_STARTED** |
