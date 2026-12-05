# Default-branch release infrastructure (no product code)

**PR:** [#155](https://github.com/basti9010/scootercheck/pull/155)  
**Branch:** `cursor/default-branch-release-infra-b100`  
**Infra tip:** `bcf8376316d6dbf55b3ceaed8f64e88040ee6043`  
**Base:** `main` @ `92370c6`  
**Purpose:** Enable `workflow_dispatch` for signed preflight on the default branch and disarm auto TestFlight upload.  
**Forbidden:** Merge / TestFlight upload / ASC upload / deployment without explicit Owner approval.

## What this PR changes

| Path | Change |
|------|--------|
| `.github/workflows/testflight.yml` | Remove `push` triggers; manual-only with `release_sha` + `confirm_upload=UPLOAD` + Environment `testflight-release`; checkout pin; `ios/ScooterCheck` working dir (resolved at `release_sha`) |
| `.github/workflows/ios-signed-preflight.yml` | **Add** Match-readonly signed IPA lane runner; `release_sha` + `product_pin` tree check; artifact only; **no** upload |
| `docs/release/SCOOTERCHECK_DEFAULT_BRANCH_RELEASE_INFRA.md` | This document (diff + merge order + Owner actions) |

**Not changed:** any file under `ios/ScootProof/**`, app sources, Fastlane on `main`, server, or RC product pin tree.

## Why Fastlane is not on `main` in this PR

`main` still has legacy `ios/ScootProof`. Both workflows **check out `inputs.release_sha`**, which must be an RC commit that contains `ios/ScooterCheck` + lane `:signed_preflight`. Putting Fastfile on `main` would require product-path migration and is out of scope.

## Exact pins (Owner inputs)

| Pin | SHA |
|-----|-----|
| Product pin (app tree) | `a4b33825988f553f01ffc24da8acb9d3d0a42ff2` |
| Recommended RC tip (CI green, #154) | `71b935e6516e7b65d358469650b44da17af2ac99` |

Signed preflight inputs:

- `release_sha` = `71b935e6516e7b65d358469650b44da17af2ac99` (or later RC tip if Owner re-pins)
- `product_pin` = `a4b33825988f553f01ffc24da8acb9d3d0a42ff2`

## Safe merge order (Owner only)

1. **Optional immediate risk reduction:** GitHub → Actions → TestFlight → **Disable workflow** on `main` until step 3 merges (stops legacy push uploads).
2. Create Environment **`testflight-release`** with required reviewers (Owner). Do not reuse Hetzner `production`.
3. **Merge this infrastructure PR into `main`** (workflows + this doc only). No RC product merge required for dispatch visibility.
4. After merge: Actions → **iOS Signed Preflight – No Upload** → run with pins above. Expect IPA artifact; `upload_status=NOT_EXECUTED`.
5. Review IPA SHA-256 / `manifest.env`.
6. Only with separate explicit Owner approval: Actions → **TestFlight** with same `release_sha`, changelog, `confirm_upload=UPLOAD`, and Environment approval.
7. RC product stack (#154 and ancestors) remains separate; do **not** auto-merge #154 as part of this infra step.

## Absolute bans

- No Codemagic
- No Match nuke / cert revoke via preflight
- No push/PR/schedule restore on TestFlight
- No product-code edits in this PR
- No merge of #154 / no TestFlight upload / no ASC upload without additional Owner Freigabe
