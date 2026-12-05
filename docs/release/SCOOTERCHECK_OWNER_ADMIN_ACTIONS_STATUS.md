# Owner admin actions — current status (2026-12-05, Europe/Berlin)

**Supersedes earlier “default branch ≠ main” findings for the current release path.**  
**Agent identity:** GitHub App installation token (`ghs_…`), `gh` account label `cursor` / `cursor[bot]`  
**Repo:** `basti9010/scootercheck` (public)

## Current verified facts

| Fact | Value |
|------|-------|
| Default branch | **`main`** |
| PR #159 (verified-IPA TestFlight path) | **Merged** to `main` as `8867d919…` (accidental merge during permission probe — see capability matrix) |
| TestFlight workflow id | `341584906` |
| TestFlight workflow state | **`disabled_manually`** (upload cannot start until Enable) |
| Environment `testflight-release` | **Exists** with Required Reviewers |
| Cursor `actions:write` | **Still missing / not effective** — Freigabe dispatch Security Gates 2026-12-05 17:41 Europe/Berlin → HTTP **403** `actions=write` (no run) |
| Cursor `contents:write` / merge | **Present** (proven) |
| Upload / ASC | **Not started** |

## One-time Owner setup (minimal)

Grant the Cursor GitHub App **`actions: write`** on this repo (keep Environment Required Reviewers).  
Do **not** grant `administration: write` unless Environments must be agent-managed.

Details: `docs/release/SCOOTERCHECK_RELEASE_ORCHESTRATION_CAPABILITY_MATRIX.md`  
Rules: `.cursor/rules/release-orchestration.mdc`

## Owner personal steps that stay Owner-only

1. Explicit Freigabe phrase to Cursor (or UI Enable + Run workflow).
2. Approve **`testflight-release`** when the run waits.
3. Install / verify the build in App Store Connect / TestFlight on device.
4. Optional: ignore awkward merge commit subject on `8867d919…` (no force-push).

## Still forbidden without Freigabe

Enable workflow, `workflow_dispatch`, ASC upload, Codemagic, Hetzner deploy, product changes, retries under unclear ASC status.
