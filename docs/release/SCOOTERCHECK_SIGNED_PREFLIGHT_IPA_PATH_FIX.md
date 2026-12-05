# Signed Preflight IPA path fix

## Root cause

`lane :signed_preflight` checked `File.expand_path("./build/ScooterCheck.ipa")` after `build_app`.
Fastlane’s cwd is `ios/ScooterCheck/fastlane/`, so the check looked for:

`ios/ScooterCheck/fastlane/build/ScooterCheck.ipa` (missing)

while gym exported:

`ios/ScooterCheck/build/ScooterCheck.ipa` (actual)

Match, signing, archive, and export all succeeded; only the post-export existence check failed.

## Fix

- Resolve IPA via `lane_context[SharedValues::IPA_OUTPUT_PATH]` first
- Fallback to `../build/*.ipa` from Fastfile `__dir__` (project root)
- `build_signed_ipa!` writes to absolute `project_root/build`
- `beta` passes explicit `ipa:` into `upload_to_testflight` using the same resolver
- Temporary CFBundleVersion: Apple-compatible `9.<YYMMDD>.<HHMM>` (or validated env override)

## Product pin

Unchanged: `a4b33825988f553f01ffc24da8acb9d3d0a42ff2`

## Swift compiler warnings

Observed in the successful archive log (not fixed in this change — product freeze):

- Document separately; do **not** treat as release blockers for this IPA-path fix.
- Typical noise from prior Release builds (unused values / deprecated API) may appear; they did not fail the archive.

## Re-run Signed Preflight (after merges)

1. Merge this Fastlane PR into the RC branch (Owner Freigabe).
2. Merge the companion infra pin-bump PR into `main` (updates `FASTLANE_INFRA_PIN` to this commit).
3. Actions → **iOS Signed Preflight – No Upload**
4. Input `release_sha` = **full 40-char SHA of this Fastlane tip** (`24b031ff700a883425ea1885be195c405100621c`)
5. Leave `preflight_build_number` empty (auto) or digits/`x.y.z` only
6. Expect artifact `ScooterCheck-signed-preflight-<short>` with `upload_status=NOT_EXECUTED` and IPA verify PASS

No TestFlight upload in this flow.

## Release SHA (this tip)

`24b031ff700a883425ea1885be195c405100621c`
