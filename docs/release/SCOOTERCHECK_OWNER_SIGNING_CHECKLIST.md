# Owner Checklist — GitHub Actions + Fastlane Match (only release path)

**Codemagic is NOT required** for this release. Prefer GitHub Actions.

**Date:** 2026-12-05 (Europe/Berlin)  
**PR:** [#154](https://github.com/basti9010/scootercheck/pull/154)  
**Product pin:** `a4b33825988f553f01ffc24da8acb9d3d0a42ff2`

---

## A — Disarm default-branch auto-upload (P0)

`origin/main` still has `.github/workflows/testflight.yml` with **push** triggers (legacy `ios/ScootProof/**`).

RC (#154) removes push triggers on this branch — **that does not disarm main**.

Owner action (separate explicit approval; agents must not merge to main):

1. Open GitHub → Actions → **TestFlight** on `main`.
2. Either merge the RC disarm once approved, or temporarily **Disable workflow** for TestFlight on the default branch until RC lands.
3. Confirm no in-progress TestFlight jobs.

---

## B — Create protected Environment (recommended)

1. Repo → Settings → Environments → **New**: `testflight-release`
2. Required reviewers: Product Owner
3. Deployment branches: only RC / release branches you trust
4. Do **not** reuse `production` (Hetzner)

Until this exists, the manual TestFlight workflow still requires typing `UPLOAD`, but lacks reviewer gates.

---

## C — Signed Preflight (no upload)

1. Ensure workflow file `.github/workflows/ios-signed-preflight.yml` is on a branch GitHub can dispatch (may require presence on default branch — see note below).
2. Actions → **iOS Signed Preflight – No Upload** → Run workflow
3. Inputs:
   - `release_sha` = exact RC commit (after infra lands)
   - `product_pin` = `a4b33825988f553f01ffc24da8acb9d3d0a42ff2`
4. Expect artifact `ScooterCheck-signed-preflight-<short-sha>` with IPA + SHA-256
5. **Do not** start workflow **TestFlight**

### workflow_dispatch visibility note

GitHub only lists `workflow_dispatch` workflows that exist on the **default branch** for the Actions UI in some cases. If the new workflow is missing from the UI:

- Do **not** merge #154 without owner approval
- Option: temporary owner-approved cherry-pick of **only** `.github/workflows/ios-signed-preflight.yml` (+ Fastfile lane) to a protected path, or wait for RC merge
- Document the blocker; do not use `beta` as a substitute

---

## D — After successful preflight IPA

1. Verify IPA SHA-256 vs run logs / artifact `manifest.env`
2. Decide final TF build number via ASC read (`latest + 1`) at upload time
3. Only then: Actions → **TestFlight** → Run workflow with:
   - `release_sha` = same product-approved SHA (rebuild may mint new build number)
   - `changelog` = text
   - `confirm_upload` = exactly `UPLOAD`
4. Approve `testflight-release` environment if configured

---

## Absolute bans

- No Codemagic start
- No Match nuke / cert revoke outside existing `beta` lane policy
- No Hetzner / main merge without separate approval
- No automatic push-triggered uploads
