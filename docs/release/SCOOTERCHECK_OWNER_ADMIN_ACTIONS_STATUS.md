# Owner admin actions — current status (2026-12-05, Europe/Berlin)

**Agent operating identity for Actions write:** Owner secret **`GH_TOKEN`** (`basti9010`)  
**Fallback App token:** `cursor[bot]` — `contents:write` yes; `actions:write` still 403  
**Repo:** `basti9010/scootercheck`  
**Rules:** `.cursor/rules/release-orchestration.mdc` (alwaysApply)

## Binding Owner expectation

Owner does **not** merge PRs, Enable/Run workflows, enter workflow inputs, or fetch CI logs.  
Cursor does those after Freigabe. Owner is interrupted only for missing/ambiguous Freigabe or proven permission gaps. Protected Environment gates are used, never removed.

## Current verified facts

| Fact | Value |
|------|-------|
| Default branch | **`main`** |
| PR #159 | **Merged** (`8867d919…`) |
| TestFlight workflow id | `341584906` |
| TestFlight workflow state | **`active`** (enabled under Freigabe) |
| Environment `testflight-release` | **Exists** + Required Reviewers |
| Security Gates permission proof | Run `47561060920` **success** via `GH_TOKEN` |
| Internal TF dispatch | Run `47561781958` (env gate) |
| Cursor App `actions:write` | Still **not** effective (optional cleanup) |

## Still forbidden without Freigabe

ASC upload, Codemagic, Hetzner deploy, product changes, external TestFlight, App Store release, uncontrolled retries under unclear ASC status.
