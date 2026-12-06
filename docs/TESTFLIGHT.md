# Internal TestFlight (GitHub Actions only)

ScooterCheck ships internal TestFlight builds via the **hardened GitHub Actions path** only.
**Codemagic is forbidden** for ScooterCheck 5.1+ releases.

Canonical runbook: `docs/release/SCOOTERCHECK_INTERNAL_TESTFLIGHT_UPLOAD_RUNBOOK.md`

## Required path (do not shortcut)

1. **iOS Signed Preflight – No Upload** on `main` with exact `release_sha` (full 40-char pin).
2. Verify IPA artifact + SHA-256 in the Preflight run.
3. **TestFlight** workflow on `main` with:
   - `release_sha` (same as Preflight)
   - `preflight_run_id`
   - `expected_ipa_sha256`
   - `preflight_artifact_name`
   - `changelog`
   - `confirm_upload=UPLOAD`
4. Approve Environment **`testflight-release`** if Required Reviewers are configured.
5. Optionally **iOS TestFlight Distribute Internal** to group `Tester`.

There is **no** push/PR/schedule trigger for TestFlight uploads.
Do **not** restore push-based uploads to “match older docs.”

## Pins (enforced)

See `scripts/release/release_security_lib.sh` and workflow env on `main`:

- `PRODUCT_PIN`
- `FASTLANE_INFRA_PIN`
- `ALLOWED_RELEASE_BRANCH`
- Bundle ID `com.scootercheck.app`

## Secrets (Actions)

| Secret | Purpose |
|--------|---------|
| `APPLE_TEAM_ID` | Team ID |
| `APP_STORE_CONNECT_API_KEY_ID` | ASC API key id |
| `APP_STORE_CONNECT_API_ISSUER_ID` | ASC issuer |
| `APP_STORE_CONNECT_API_KEY_P8` | ASC `.p8` (or Base64) |
| `APP_STORE_CONNECT_API_KEY_IS_BASE64` | `true` if key is Base64 |
| `MATCH_PASSWORD` | Fastlane Match |
| `MATCH_GIT_BASIC_AUTHORIZATION` | Match git auth |
| `MATCH_GITHUB_TOKEN` | Match repo token |

## Signing

Fastlane Match (readonly in Signed Preflight) against `basti9010/scootercheck-certs`.

## Absolute bans

- No Codemagic upload
- No external TestFlight groups / public links
- No App Store production release from this path
- No Hetzner / production deploy from this path
- No rebuild between Preflight and Upload (SHA-256 continuity)
