# Internal TestFlight upload runbook (verified IPA)

**Status:** Cursor-orchestrated after Freigabe. Owner does not Enable / dispatch / enter inputs / fetch logs.  
**Codemagic:** not used  
**External beta:** forbidden (`distribute_external: false`)  
**Release:** ScooterCheck 5.1 internal RC

## Verified Preflight identity (5.1)

| Field | Value |
|-------|-------|
| Release SHA | `f4ecd2209d188474557de1a7ac1c9987d430c86c` |
| Preflight run | `(set after Signed Preflight)` |
| Artifact | `ScooterCheck-signed-preflight-f4ecd22` |
| IPA SHA-256 | `(set after Signed Preflight)` |
| CFBundleShortVersionString | `1.0.0` |
| CFBundleVersion (TF build) | `(set after Signed Preflight)` |
| Bundle ID | `com.scootercheck.app` |
| Signing | Apple Distribution (Match readonly) |
| get-task-allow | false |

Do **not** reuse ScooterCheck 5.0 IPA `73a3653054ca4179c67118f42a60287b454f05e131a0eca6f9bc8dffbd157e35` / build `9.261205.1434`.

## Cursor path after Freigabe

1. Dispatch **iOS Signed Preflight – No Upload** on pin-updated default-branch tip with `release_sha=f4ecd2209d188474557de1a7ac1c9987d430c86c` and unused `preflight_build_number=910` (ASC latest known internal was 895; raise if a colliding upload landed).
2. After verify PASS, dispatch **TestFlight** with exact Preflight identity (`confirm_upload=UPLOAD`).
3. Approve Environment **`testflight-release`** when Required Reviewer approval is pending — Owner only for that step.
4. Optionally **iOS TestFlight Distribute Internal** to group `Tester` if upload did not auto-attach.
5. Confirm processing + installability. No external groups / public links / App Store release.

## Absolute bans

- No push/PR/schedule triggers on TestFlight workflow
- No external TestFlight groups / public link
- No Codemagic / Hetzner / production
- No rebuild between Preflight and Upload (SHA-256 continuity)
- No security-gate weakening
- No cert/secret rotation without separate incident

## Pins (5.1)

- PRODUCT_PIN `f4ecd2209d188474557de1a7ac1c9987d430c86c`
- FASTLANE_INFRA_PIN `f4ecd2209d188474557de1a7ac1c9987d430c86c`
- ALLOWED_RELEASE_BRANCH `cursor/scootercheck-51-internal-tf-b100`
