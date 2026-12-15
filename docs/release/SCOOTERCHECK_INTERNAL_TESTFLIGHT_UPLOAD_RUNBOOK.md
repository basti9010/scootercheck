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
| Release SHA | `528b26c618ca4fb730cf1b369aed62d6310082a2` |
| Preflight run | [47784738595](https://github.com/basti9010/scootercheck/actions/runs/47784738595) |
| Artifact | `ScooterCheck-signed-preflight-528b26c` |
| IPA SHA-256 | `72ff21ba92eb3f35b281959bb629ae9ec159da6945e2424b53b465a32ec63a61` |
| CFBundleShortVersionString | `1.0.0` |
| CFBundleVersion (TF build) | `911` |
| Bundle ID | `com.scootercheck.app` |
| Signing | Apple Distribution (Match readonly) |
| get-task-allow | false |

Do **not** reuse ScooterCheck 5.0 IPA `73a3653054ca4179c67118f42a60287b454f05e131a0eca6f9bc8dffbd157e35` / build `9.261205.1434`.

## Cursor path after Freigabe

1. **iOS Signed Preflight – No Upload** on pin-updated default-branch tip with `release_sha=528b26c618ca4fb730cf1b369aed62d6310082a2` and unused `preflight_build_number=911` (ASC has stray internal build **906** from uncontrolled push-TF run 47697793683 on full-audit `1ba5eac` — **not** the Freigabe RC; do not treat 906 as 5.1 release). Agent dispatches when Actions: Write is granted; otherwise Owner Run workflow.
2. After verify PASS, **TestFlight** with exact Preflight identity (`confirm_upload=UPLOAD`) — same dispatch rule as step 1.
3. Approve Environment **`testflight-release`** when Required Reviewer approval is pending — Owner only for that step.
4. Optionally **iOS TestFlight Distribute Internal** to group `TE` if upload did not auto-attach.
5. Confirm processing + installability. No external groups / public links / App Store release.

## Absolute bans

- No push/PR/schedule triggers on TestFlight workflow
- No external TestFlight groups / public link
- No Codemagic / Hetzner / production
- No rebuild between Preflight and Upload (SHA-256 continuity)
- No security-gate weakening
- No cert/secret rotation without separate incident

## Pins (5.1)

- PRODUCT_PIN `528b26c618ca4fb730cf1b369aed62d6310082a2`
- FASTLANE_INFRA_PIN `528b26c618ca4fb730cf1b369aed62d6310082a2`
- ALLOWED_RELEASE_BRANCH `cursor/scootercheck-51-internal-tf-b100`
