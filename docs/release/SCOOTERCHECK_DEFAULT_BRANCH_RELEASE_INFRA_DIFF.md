# Full diff summary — PR #155 vs `main`

**PR:** [#155](https://github.com/basti9010/scootercheck/pull/155)  
**Base:** `main` @ `92370c6`

## Files (infrastructure / docs / scripts only)

```
.github/workflows/testflight.yml
.github/workflows/ios-signed-preflight.yml
.github/workflows/ios-release-security-gates.yml
scripts/release/release_security_lib.sh
scripts/release/test_release_security_gates.sh
docs/release/SCOOTERCHECK_DEFAULT_BRANCH_RELEASE_INFRA.md
docs/release/SCOOTERCHECK_DEFAULT_BRANCH_RELEASE_INFRA_DIFF.md
docs/release/SCOOTERCHECK_DEFAULT_BRANCH_RELEASE_INFRA_SECURITY.md
```

`git diff --name-only origin/main...HEAD -- ios/` → **empty**

## Behavioral deltas (security)

| Control | Before | After |
|---------|--------|-------|
| Push auto-upload | Yes (`ios/ScootProof/**`) | **Removed** |
| SHA acceptance | Prefix/`case` match | **Exact 40-char equality** |
| Product pin | Overridable input (earlier draft) | **Hardcoded constant** |
| Fastlane/build infra | Unpinned | **Pinned to `71b935e…`** |
| Branch membership | None | **Must be on RC branch + descendant of product pin** |
| Shell input interpolation | `${{ inputs.* }}` in scripts | **Env vars only** |
| Signing secrets | Job-wide env | **Fastlane step only** |
| IPA proof | Size/hash only | **codesign + provision + bundle ID + entitlements + SHA-256** |
| Automated gates | None | **`ios-release-security-gates.yml`** |

## Verification

```bash
chmod +x scripts/release/test_release_security_gates.sh
scripts/release/test_release_security_gates.sh
# expect: ALL_RELEASE_SECURITY_GATES_PASS
```
