**PR:** [#155](https://github.com/basti9010/scootercheck/pull/155)  
**Infra tip:** `bcf8376316d6dbf55b3ceaed8f64e88040ee6043`  

# Full diff summary — `cursor/default-branch-release-infra-b100` vs `main`

Generated against base `main` @ `92370c6`.

## Files

```
.github/workflows/testflight.yml                 | modified (disarm + pin)
.github/workflows/ios-signed-preflight.yml       | added
docs/release/SCOOTERCHECK_DEFAULT_BRANCH_RELEASE_INFRA.md
docs/release/SCOOTERCHECK_DEFAULT_BRANCH_RELEASE_INFRA_DIFF.md
```

## `testflight.yml` — behavioral delta

| Before (`main`) | After (this branch) |
|-----------------|---------------------|
| `on.push` to `main`/`master`/legacy branches when `ios/ScootProof/**` or workflow changes | **No push triggers** |
| Optional `changelog` only | Required `release_sha`, `changelog`, `confirm_upload` |
| Checkout default ref of workflow run | Checkout **exact** `release_sha` + SHA enforce step |
| `working-directory: ios/ScootProof` | `working-directory: ios/ScooterCheck` (on checked-out SHA) |
| No Environment gate | `environment: testflight-release` |
| Soft Xcode fallback | Hard fail unless Xcode 26+ / iOS 26 SDK |

## `ios-signed-preflight.yml` — new

- `workflow_dispatch` only
- Inputs: `release_sha`, `product_pin` (default product pin), optional `preflight_build_number`
- Enforces HEAD == `release_sha`
- Enforces `ios/ScooterCheck` product tree identical to `product_pin` (excludes `fastlane` / Gemfile)
- Runs `bundle exec fastlane signed_preflight` (Match `readonly: true`)
- Uploads IPA + manifest artifact; **never** calls `upload_to_testflight` / `pilot` / `deliver` / lane `beta`

## Product / Fastlane on default branch

**Zero** paths under `ios/` are modified by this infrastructure PR.

## Verification commands (local)

```bash
git fetch origin main cursor/default-branch-release-infra-b100
git diff --stat origin/main...origin/cursor/default-branch-release-infra-b100
git diff --name-only origin/main...origin/cursor/default-branch-release-infra-b100 -- ios/
# expect: empty
```
