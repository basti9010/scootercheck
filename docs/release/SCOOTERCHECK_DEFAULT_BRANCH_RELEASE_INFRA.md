# Default-branch release infrastructure (no product code)

**PR:** [#155](https://github.com/basti9010/scootercheck/pull/155)  
**Branch:** `cursor/default-branch-release-infra-b100`  
**Base:** `main` @ `92370c6`  
**Zielstatus:** `READY_FOR_INFRA_MERGE_APPROVAL`  
**Forbidden without Owner Freigabe:** Merge / TestFlight upload / ASC upload / deployment / Codemagic.

## Hardcoded pins (not workflow inputs)

| Pin | Value |
|-----|-------|
| `PRODUCT_PIN` | `528b26c618ca4fb730cf1b369aed62d6310082a2` |
| `FASTLANE_INFRA_PIN` | `528b26c618ca4fb730cf1b369aed62d6310082a2` |
| `ALLOWED_RELEASE_BRANCH` | `cursor/scootercheck-51-internal-tf-b100` |
| `EXPECTED_BUNDLE_ID` | `com.scootercheck.app` |

`product_pin` is **not** a workflow input and cannot be overridden at dispatch time.

## What this PR changes

| Path | Change |
|------|--------|
| `.github/workflows/testflight.yml` | Disarm push; full-SHA exact pin; branch/product/Fastlane gates; env-only inputs; secrets only on Fastlane step; Environment `testflight-release` |
| `.github/workflows/ios-signed-preflight.yml` | Same gates + Match readonly + IPA signature/provision/bundle/entitlement/SHA-256 verify; artifact only |
| `.github/workflows/ios-release-security-gates.yml` | Static + negative security tests (no upload) |
| `scripts/release/release_security_lib.sh` | Shared validators |
| `scripts/release/test_release_security_gates.sh` | Automated gate tests |
| `docs/release/*` | Merge order, mandatory disarm, residual risks |

**Not changed:** any path under `ios/**` product sources. PR #154 / product pin tree unchanged.

## P0 — VERBINDLICH vor Merge von #155

### 1) Alten TestFlight-Workflow auf `main` deaktivieren (MANDATORY)

Solange #155 nicht gemerged ist, enthält `origin/main` weiterhin `.github/workflows/testflight.yml` mit **push**-Triggern auf `ios/ScootProof/**`.

**Owner MUSS vor dem Merge von #155:**

1. GitHub → Actions → Workflow **TestFlight**
2. `...` → **Disable workflow**
3. Bestätigen: keine laufenden TestFlight-Jobs

Dies ist **kein optionaler Hinweis**, sondern ein verbindlicher Sicherheitsschritt. Merge von #155 ohne vorheriges Disable lässt die Push-Trigger bis zum Merge-Commit aktiv.

### 2) Environment `testflight-release` (MANDATORY vor Upload; empfohlen vor Merge)

1. Repo → Settings → Environments → **New**: `testflight-release`
2. Required reviewers: Product Owner
3. Deployment branches: nur freigegebene Release-/RC-Refs
4. **Nicht** Environment `production` (Hetzner) wiederverwenden

Ohne dieses Environment kann der gehärtete TestFlight-Job nach Merge nicht erfolgreich gegen die Environment-Protection laufen (bzw. blockiert bewusst).

## Safe merge order (Owner only)

1. **MANDATORY:** Disable legacy TestFlight workflow on `main` (see above).
2. **MANDATORY before any upload:** Create Environment `testflight-release` with required reviewers.
3. Merge **#155 only** into `main` (infra + docs + scripts). Do **not** merge #154 in this step.
4. Confirm Actions lists **iOS Signed Preflight – No Upload**.
5. Run signed preflight with `release_sha=528b26c618ca4fb730cf1b369aed62d6310082a2` (full 40 hex). Expect IPA artifact + verify env; `upload_status=NOT_EXECUTED`.
6. Separate explicit Owner Freigabe required before **TestFlight** dispatch (`confirm_upload=UPLOAD`).

## Security controls implemented

1. Full 40-char SHA only; exact `HEAD == release_sha` (no prefix match).
2. Hardcoded `PRODUCT_PIN` (not an input).
3. Release must be on `origin/cursor/scootercheck-51-internal-tf-b100` and descendant of product pin; Fastlane/Gemfile must match `FASTLANE_INFRA_PIN`.
4. Workflow inputs reach shell only via env vars (no `${{ inputs.* }}` inside `run: |` blocks).
5. Signing secrets scoped to Fastlane steps only.
6. Signed preflight verifies codesign, provisioning profile, bundle ID, entitlements extract, SHA-256.
7. `ios-release-security-gates.yml` + `test_release_security_gates.sh` for static/negative tests (no uploads).

## Restrisiken alter Publishing-Pfade

| Risiko | Status nach Disable + #155 Merge | Owner-Hinweis |
|--------|-----------------------------------|---------------|
| Legacy `testflight.yml` push on `main` | Entschärft nach Disable + Merge | Vor Merge Disable ist P0 |
| `codemagic.yaml` still on `main` | **Residual** — not used by this path | Do not start Codemagic; consider Owner disable/delete later |
| `docs/testflight.workflow.yml` | **Residual** documentation/legacy artifact | Not an Actions workflow trigger by itself |
| Secrets still present in repo Settings | Expected for Match/ASC | Bound only to signing steps in new workflows |
| #154 RC product stack | Unchanged / not merged | Separate Freigabe |

## Absolute bans

- No Codemagic start
- No Match nuke / cert revoke via preflight
- No push/PR/schedule restore on TestFlight
- No product-code edits in this PR
- No merge of #154 / no TestFlight upload / no ASC upload without additional Owner Freigabe
