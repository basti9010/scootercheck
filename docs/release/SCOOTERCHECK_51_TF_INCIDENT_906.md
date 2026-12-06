# Incident: Wrong Internal TestFlight Build 906

**Status:** Contained · recovery via Signed Preflight on PRODUCT_PIN `960a905…`  
**Europe/Berlin**

## What shipped incorrectly

| Field | Value |
|-------|-------|
| Run | [47697793683](https://github.com/basti9010/scootercheck/actions/runs/47697793683) |
| Trigger | `push` |
| Branch | `cursor/full-audit-core-stabilize-b100` |
| Commit | `1ba5eac18db1ff423ded5ee4cae7e2f72d8e6c7c` |
| Marketing | `1.0.0` |
| CFBundleVersion | **906** |
| Result | ASC upload + internal distribute succeeded |

`1ba5eac` **does not contain** `diag_unified_scene` (photoreal Premium Animation 2.9). Testers therefore see the older stylized diagnostic graphics.

## Root cause

1. Stack merge of Freigabe PRs pushed to `full-audit-core-stabilize-b100`.
2. That tip still carried the **legacy** `.github/workflows/testflight.yml` with `on.push.branches` including `cursor/full-audit-core-stabilize-b100`.
3. Push event ran `bundle exec fastlane beta` (rebuild + ASC upload) — **outside** Signed Preflight → SHA-256 continuity → `confirm_upload` → `testflight-release`.
4. Agent lacked `actions:write` to cancel the run in time.

This violated ScooterCheck 5.1 release rules (manual verified-IPA path only).

## Corrections applied

| Action | Evidence |
|--------|----------|
| `main` TestFlight = `workflow_dispatch` only + verified IPA upload | PR #173 / #175 |
| `lane :beta` fail-closed | PRODUCT_PIN `960a905…` |
| Push TF disabled on full-audit tip | `0a3a288` |
| Push TF disabled on uvi + premium tips | `39419ba` / `dfcfaf3` |
| Codemagic submit refuse | `codemagic.yaml` |
| Archived `docs/testflight.workflow.yml` | refuse stub |

**Note:** Hundreds of dormant historical branches still contain legacy push workflows. Do **not** push to those tips. Active 5.1 stack tips + `main` are manual-only.

## Correct Freigabe RC

| Field | Value |
|-------|-------|
| PRODUCT_PIN / release_sha | `960a9059db8e12f9ee2f1de476581a1e4d09b3d0` |
| User-cited tip `d79f9fa` | Pin retarget commit; **ios/ScooterCheck tree identical** to `960a905` |
| RC tip (docs) | `c9e4ec8` (docs-only; product tree still = pin) |
| Animation | 2.9 Design-Lock; `diag_unified_scene.png` = 1 808 428 bytes; glow masks present |
| Home wiring | `ContentView` → `ScooterDataTransferView` |

## Recovery Preflight (Owner dispatch — agent 403)

1. Actions → **iOS Signed Preflight – No Upload** on `main`
2. `release_sha=960a9059db8e12f9ee2f1de476581a1e4d09b3d0`
3. `preflight_build_number=910` (**not** 906)
4. Then TestFlight upload with Preflight IPA SHA-256 + `confirm_upload=UPLOAD` + env `testflight-release`
5. After correct build is installable, expire/disable **906** for internal testers in ASC (do not delete historical artifacts)

## Absolute bans (unchanged)

No push/PR/schedule TestFlight · No Codemagic · No Hetzner/prod · No external TF · No design changes · No diagnostic write path changes
