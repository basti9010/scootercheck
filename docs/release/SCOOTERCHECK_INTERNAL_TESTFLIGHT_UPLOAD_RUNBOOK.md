# Internal TestFlight upload runbook (verified IPA)

**Status:** ready for Owner Freigabe — **no upload until explicit Owner start**  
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
- If ASC rejects the dotted build as duplicate/invalid, stop and request a new Signed Preflight with a fresh unused CFBundleVersion (new SHA) — do not weaken checks.

## Preconditions (Owner)

1. Workflow **TestFlight** was previously `disabled_manually` to stop legacy push uploads.  
   **Re-enable** it for manual `workflow_dispatch` only (push triggers are already removed in YAML).  
   Actions → TestFlight → Enable workflow.
2. Environment **`testflight-release`** exists with required reviewers (already created).
3. Explicit Freigabe to run upload (this document is not Freigabe).

## Exact manual steps

1. Open Actions → **TestFlight** → **Run workflow** (branch: `main`).
2. Inputs:

```text
release_sha=b79439bc26a8152ad0708db3af4a6cbe96f3e488
preflight_run_id=47531240826
expected_ipa_sha256=73a3653054ca4179c67118f42a60287b454f05e131a0eca6f9bc8dffbd157e35
preflight_artifact_name=ScooterCheck-signed-preflight-b79439b
changelog=ScooterCheck internal TestFlight RC b79439b (Preflight #3)
confirm_upload=UPLOAD
```

3. Approve **`testflight-release`** environment review when prompted.
4. Wait for job **Verify pinned IPA & upload internal TestFlight**.
5. Confirm logs: `sha256_match=PASS`, `distribute_external=false`, upload success.
6. App Store Connect → TestFlight → internal build `9.261205.1434` → install on iPhone (Internal Testing / App Store Connect users). **Do not** enable external groups in this release.

## Absolute bans

- No push/PR/schedule triggers
- No external TestFlight groups / public link
- No Codemagic
- No Hetzner deploy
- No product code changes in this path
- No cert/secret rotation without separate incident

## Pins (unchanged)

- PRODUCT_PIN `a4b33825988f553f01ffc24da8acb9d3d0a42ff2`
- FASTLANE_INFRA_PIN `b79439bc26a8152ad0708db3af4a6cbe96f3e488`
