# PR #155 — Final infrastructure security fix evidence

**Status:** `READY_FOR_INFRA_MERGE_APPROVAL`  
**Product / PR #154:** unchanged  
**Uploads performed:** none  
**Codemagic:** not used  

## Controls mapped to requirements

| # | Requirement | Implementation |
|---|-------------|----------------|
| 1 | Full 40-char SHA, exact equality | `sc_require_full_sha` + `sc_enforce_exact_head` |
| 2 | Immutable product pin | Hardcoded `PRODUCT_PIN`; no input |
| 3 | Branch + product + Fastlane stand | `sc_enforce_release_membership` / `product_tree` / `fastlane_infra` |
| 4 | No direct input interpolation in shell | Env-only; static scanner in gate tests |
| 5 | Secrets only on signing steps | Step `env` on Fastlane only |
| 6 | IPA signature / provision / bundle / entitlements / SHA-256 | `sc_verify_signed_ipa` |
| 7 | Static + negative tests, no uploads | `test_release_security_gates.sh` + gates workflow |
| 8 | Disable old TestFlight before merge | Documented **MANDATORY / VERBINDLICH** |
| 9 | `testflight-release` + residual risks | Documented in INFRA.md |
| 10 | Update PR #155 + report | This file + PR body |

## Local gate evidence command

```bash
scripts/release/test_release_security_gates.sh
```

Expected trailer: `ALL_RELEASE_SECURITY_GATES_PASS`

## Merge recommendation

**READY_FOR_INFRA_MERGE_APPROVAL** after Owner completes:

1. Disable legacy TestFlight workflow on `main` (MANDATORY)
2. Ensure Environment `testflight-release` exists with required reviewers
3. Explicit approval to merge **#155 only** (not #154)

Do **not** run TestFlight upload as part of approving this infra merge.


## Gate run evidence (local, no upload)

```
passed=29 failed=0
ALL_RELEASE_SECURITY_GATES_PASS
```

Executed: `scripts/release/test_release_security_gates.sh` on the infra branch before push.
