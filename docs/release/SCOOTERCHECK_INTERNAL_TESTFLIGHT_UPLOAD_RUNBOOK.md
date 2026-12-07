# Internal TestFlight upload runbook (verified IPA)

**Status:** Cursor tracks + verifies; `workflow_dispatch` needs **Actions: Write** on the agent GitHub token (today: HTTP 403). Until granted, Owner clicks Run workflow; env Approve stays Owner-only.  
**Codemagic:** not used  
**External beta:** forbidden (`distribute_external: false`)  
**Release:** ScooterCheck 5.1 internal RC

## Agent dispatch permission

Cloud Agent `gh workflow run` fails with:

`HTTP 403: Resource not accessible by integration`

To enable autonomous Preflight/TestFlight dispatch later:

1. Grant the Cursor Cloud Agent GitHub connection **Actions: Write** on `basti9010/scootercheck`.
2. Keep Environment **`testflight-release`** Required Reviewers if a human Approve gate after dispatch is still wanted.
3. Without Write: Owner starts workflows in the Actions UI; agent continues tracking, SHA checks, and reporting.

## Verified Preflight identity (5.1)

| Field | Value |
|-------|-------|
| Release SHA | `960a9059db8e12f9ee2f1de476581a1e4d09b3d0` |
| Preflight run | [47759214015](https://github.com/basti9010/scootercheck/actions/runs/47759214015) |
| Artifact | `ScooterCheck-signed-preflight-960a905` |
| IPA SHA-256 | `6ced94bb2428b9630e572fefd39ffe6ce77853daab6bdb56a4b2393f43faf312` |
| CFBundleShortVersionString | `1.0.0` |
| CFBundleVersion (TF build) | `910` |
| Bundle ID | `com.scootercheck.app` |
| Signing | Apple Distribution (Match readonly) |
| get-task-allow | false |

Do **not** reuse ScooterCheck 5.0 IPA `73a3653054ca4179c67118f42a60287b454f05e131a0eca6f9bc8dffbd157e35` / build `9.261205.1434`.

## Cursor path after Freigabe

1. **iOS Signed Preflight – No Upload** on pin-updated default-branch tip with `release_sha=960a9059db8e12f9ee2f1de476581a1e4d09b3d0` and unused `preflight_build_number=910` (ASC has stray internal build **906** from uncontrolled push-TF run 47697793683 on full-audit `1ba5eac` — **not** the Freigabe RC; do not treat 906 as 5.1 release). Agent dispatches when Actions: Write is granted; otherwise Owner Run workflow.
2. After verify PASS, **TestFlight** with exact Preflight identity (`confirm_upload=UPLOAD`) — same dispatch rule as step 1.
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

- PRODUCT_PIN `960a9059db8e12f9ee2f1de476581a1e4d09b3d0`
- FASTLANE_INFRA_PIN `960a9059db8e12f9ee2f1de476581a1e4d09b3d0`
- ALLOWED_RELEASE_BRANCH `cursor/scootercheck-51-internal-tf-b100`
