# Internal TestFlight upload runbook (verified IPA)

**Status:** Cursor-orchestrated after Freigabe. Owner does not Enable / dispatch / enter inputs / fetch logs.  
**Codemagic:** not used  
**External beta:** forbidden (`distribute_external: false`)

## Verified Preflight #3 identity

| Field | Value |
|-------|-------|
| Release SHA | `b79439bc26a8152ad0708db3af4a6cbe96f3e488` |
| Preflight run | `47531240826` |
| Artifact | `ScooterCheck-signed-preflight-b79439b` |
| IPA SHA-256 | `73a3653054ca4179c67118f42a60287b454f05e131a0eca6f9bc8dffbd157e35` |
| Size | `17112932` bytes |
| CFBundleShortVersionString | `1.0.0` |
| CFBundleVersion (TF build) | `9.261205.1434` |
| Bundle ID | `com.scootercheck.app` |
| Team ID | `UFB5VA2Q43` |
| Profile expiry | 2027-08-24 UTC |
| Signing | Apple Distribution |
| get-task-allow | false |
| beta-reports-active | true |

This IPA already passed full `sc_verify_signed_ipa` in Preflight #3. The TestFlight workflow **re-validates the same bytes** and refuses upload on SHA mismatch (no rebuild → SHA continuity).

## Build number decision

- **Use embedded** `9.261205.1434` from the verified IPA (do not rebuild).
- Workflow probes ASC `latest_testflight_build_number` for marketing `1.0.0` and fails only on exact string collision.
- If ASC rejects the dotted build as duplicate/invalid, stop — new Signed Preflight with a fresh unused CFBundleVersion (new SHA). Do not weaken checks. No uncontrolled retries.

## Cursor path after Freigabe (preferred)

1. Enable workflow **TestFlight** if `disabled_manually` (YAML remains `workflow_dispatch` only).
2. Dispatch on `main` with exact inputs below (`confirm_upload=UPLOAD`).
3. Approve Environment **`testflight-release`** through the pending-deployment API when the active token is an allowed Required Reviewer (`current_user_can_approve`). Do **not** remove Required Reviewers.
4. Monitor the run; verify `sha256_match=PASS`, `distribute_external=false`, upload success.
5. Report when internal build `9.261205.1434` is installable. No external groups / public links / App Store release.

Ask Owner only if Freigabe is missing/ambiguous, approval API is denied, or a required secret/permission is missing.

## Dispatch inputs

```text
release_sha=b79439bc26a8152ad0708db3af4a6cbe96f3e488
preflight_run_id=47531240826
expected_ipa_sha256=73a3653054ca4179c67118f42a60287b454f05e131a0eca6f9bc8dffbd157e35
preflight_artifact_name=ScooterCheck-signed-preflight-b79439b
changelog=ScooterCheck 5.0 – Internal TestFlight Release
confirm_upload=UPLOAD
```

## Absolute bans

- No push/PR/schedule triggers
- No external TestFlight groups / public link
- No Codemagic
- No Hetzner deploy
- No product code changes in this path
- No cert/secret rotation without separate incident
- No blind re-upload

## Pins (unchanged)

- PRODUCT_PIN `a4b33825988f553f01ffc24da8acb9d3d0a42ff2`
- FASTLANE_INFRA_PIN `b79439bc26a8152ad0708db3af4a6cbe96f3e488`
