# Owner admin actions — Cursor attempt status (2026-12-05, Europe/Berlin)

**PR:** [#155](https://github.com/basti9010/scootercheck/pull/155)  
**Agent identity:** GitHub App installation token (`ghs_…`), `gh` account label `cursor`  
**Repo:** `basti9010/scootercheck` (public user-owned)  
**production Environment:** left **unchanged**

## 1) Agent permissions (actual)

| Capability | Result |
|------------|--------|
| List workflows / read workflow state | **Yes** (`actions=read`) |
| List Environments / read `production` | **Yes** |
| Disable workflow | **No** — HTTP **403** `Resource not accessible by integration`; header `X-Accepted-Github-Permissions: actions=write` |
| Create/update Environment | **No** — HTTP **403** `Resource not accessible by integration`; header `X-Accepted-Github-Permissions: administration=write` |
| Read Actions permissions settings | **No** — HTTP **403** |
| Branch protection write | **No** — HTTP **403** |
| `GET /user` (token subject) | **No** — HTTP **403** (installation token) |
| Repo `permissions` from GET repo | `admin/maintain/push/triage/pull` all **false** for this integration |

**Conclusion:** Cursor cannot perform the authorized admin steps with the current integration. Owner must execute them in the GitHub UI (or with a PAT that has `actions:write` + `administration:write`).

## 2) TestFlight workflow disable — NOT executed

| Field | Value |
|-------|-------|
| Workflow | **TestFlight** |
| ID | `341584906` |
| Path | `.github/workflows/testflight.yml` |
| Attempt | `PUT /repos/basti9010/scootercheck/actions/workflows/341584906/disable` |
| API error | `403 Resource not accessible by integration` (needs `actions=write`) |
| **Verified state after attempt** | **`active`** (unchanged) |

Push triggers remain live on the workflow definition present on the **repository default branch** (see §4).

### MANDATORY Owner step

1. Open [Actions → TestFlight](https://github.com/basti9010/scootercheck/actions/workflows/testflight.yml)
2. `…` → **Disable workflow**
3. Re-check state shows disabled (API: `state=disabled`)

## 3) Environments page HTTP 404 — diagnosis

### Facts from API (not a plan block)

- `GET /repos/.../environments` → **200**, `total_count=1`
- Existing Environment: **`production`** with protection `required_reviewers` → reviewer **`basti9010`**
- Therefore: deployment Environments **are supported** on this public repo; Required Reviewers already work for the Owner
- **`testflight-release` does not exist yet**

### Why the Owner may see HTTP 404 in the browser

| Hypothesis | Assessment |
|------------|------------|
| Missing Owner login / wrong GitHub user | **Likely** — `/settings/*` returns **404** to unauthenticated or non-admin viewers (GitHub hides settings behind 404) |
| Repo visibility | **Unlikely** — repo is **public**; Environments API works |
| GitHub Free-tier block for Environments | **Ruled out** — `production` already exists with `required_reviewers` |
| Wrong URL | Use exactly: `https://github.com/basti9010/scootercheck/settings/environments` while logged in as **`basti9010`** |
| Navigate via Deployments | `https://github.com/basti9010/scootercheck/deployments` → Environments filter / settings link |

Unauthenticated probe from this agent: `GET …/settings/environments` → **404** (expected without Owner session). This is **not** evidence that Environments are unavailable to the Owner.

## 4) Critical default-branch finding (Owner decision)

GitHub reports:

```text
default_branch = cursor/testflight-ci-133a
```

not `main`.

Consequences:

1. Actions workflow registration / `workflow_dispatch` catalog follows the **default branch**.
2. Default-branch `testflight.yml` still has **push** triggers (`ios/ScootProof/**`, branches including `main` and `cursor/testflight-ci-133a`).
3. `ios-signed-preflight.yml` is **absent** on the default branch (Contents API 404).
4. Merging #155 **only into `main`** does **not** by itself make Signed Preflight dispatchable, and does **not** replace the default-branch TestFlight definition, until `main` is the default branch **or** the hardened workflows are present on the current default branch.

**Owner must choose one (before relying on dispatch after merge):**

- **A (recommended):** Settings → General → Default branch → set to **`main`**, then merge #155 into `main`, **after** disabling TestFlight; or  
- **B:** Keep default branch, but land the hardened workflow files onto `cursor/testflight-ci-133a` via a **separate** Owner-approved infra PR (not done here; no merge authorized).

## 5) Environment `testflight-release` — NOT created

| Attempt | `PUT /repos/.../environments/testflight-release` |
|---------|--------------------------------------------------|
| API error | `403 Resource not accessible by integration` (needs `administration=write`) |
| `production` | **Not modified** |

### MANDATORY Owner step (same pattern as existing `production`)

1. Open Environments settings (as `basti9010`)
2. **New environment:** `testflight-release`
3. Protection: **Required reviewers** → `basti9010` (mirror `production`)
4. Optional: limit deployment branches to trusted release refs
5. Do **not** reuse `production` for TestFlight

## 6) Equivalent approval strategy until Environment exists

Do **not** weaken gates. Until `testflight-release` exists:

1. Keep legacy TestFlight workflow **Disabled** (P0)
2. Keep `confirm_upload == UPLOAD` (already in #155 workflow)
3. Keep full-SHA / product / Fastlane pins (already in #155)
4. Owner-only manual dispatch; no bot `actions=write`
5. After Environment exists, #155’s `environment: testflight-release` adds reviewer wait — **stronger**, not weaker

Forbidden alternatives: routing TestFlight through `production`, removing `environment:`, restoring push triggers, or using Codemagic.

## 7) PR #155 merge readiness (re-check; **no merge performed**)

| Check | Result |
|-------|--------|
| State | `open`, `draft=false` |
| Base | `main` |
| Head | `9614b8bad0f0e7440d21b5132e0d6b3e4d9b7b79` |
| `mergeable` | `true` |
| `mergeable_state` | `clean` |
| CI on tip | Security gates **success** |
| Legacy TestFlight disabled | **NO** (still `active`) — **blocks Owner merge approval per policy** |
| `testflight-release` exists | **NO** |
| Default branch is `main` | **NO** (`cursor/testflight-ci-133a`) — **blocks post-merge dispatch goals** |

**GitHub merge button may be green, but release-policy merge is NOT recommended until Owner completes Disable + Environment (+ default-branch decision).**

## 8) Zwingend verbleibende Owner-Schritte (Checklist)

1. Disable workflow **TestFlight** (verify `state=disabled`)
2. Create Environment **`testflight-release`** with Required reviewer `basti9010` (`production` untouched)
3. Decide default branch: restore **`main`** (A) or separate default-branch infra landing (B)
4. Explicit Freigabe to merge **#155 only** (not #154)
5. After merge + default-branch correctness: run Signed Preflight with full SHA `b79439bc26a8152ad0708db3af4a6cbe96f3e488`
6. Separate Freigabe before any TestFlight upload

## Absolute bans observed this run

- No merge #155 / #154  
- No TestFlight upload  
- No deployment  
- No product code changes  
- No new secrets  
- No Codemagic  
- No modification of `production`
