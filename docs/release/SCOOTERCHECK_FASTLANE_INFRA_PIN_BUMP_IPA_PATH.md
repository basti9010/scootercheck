# FASTLANE_INFRA_PIN bump — IPA path fix

**New FASTLANE_INFRA_PIN:** `b79439bc26a8152ad0708db3af4a6cbe96f3e488`  
**Previous:** `71b935e6516e7b65d358469650b44da17af2ac99`  
**PRODUCT_PIN:** unchanged `a4b33825988f553f01ffc24da8acb9d3d0a42ff2`

## Why

Signed Preflight on `71b935e6516e7b65d358469650b44da17af2ac99` archived and exported successfully but failed the Fastfile post-check (wrong IPA path under `fastlane/build`). Fix lives in commit `b79439bc26a8152ad0708db3af4a6cbe96f3e488` (`cursor/signed-preflight-ipa-path-b100`).

## Owner sequence (no upload)

1. Merge Fastlane PR (IPA path) into `cursor/testflight-readiness-rc-b100` when approved.
2. Merge **this** infra pin-bump into `main`.
3. Re-run **iOS Signed Preflight – No Upload** with:
   - `release_sha=b79439bc26a8152ad0708db3af4a6cbe96f3e488`
4. Confirm artifact + `distribution_authority=PASS` / provision / entitlements / sha256.

Until step 1, membership allows exact equality to `FASTLANE_INFRA_PIN` so the pin commit can be checked out even before it is on the RC tip.
