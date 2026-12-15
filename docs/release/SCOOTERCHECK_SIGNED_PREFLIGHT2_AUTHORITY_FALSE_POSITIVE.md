# Signed Preflight #2 — Authority false positive

**Run:** https://github.com/basti9010/scootercheck/actions/runs/47529664013  
**Duration:** 5m32s  
**Fastlane signed_preflight:** PASS (Match, archive, export)  
**Verify step:** FAIL (false positive)

## Exact cause

`scripts/release/release_security_lib.sh` used:

```bash
grep -Eqi 'Authority=.+(Apple Distribution|iPhone Distribution)'
```

The `.+` requires ≥1 character **between** `Authority=` and `Apple Distribution`.

Real codesign leaf from run #2:

```text
Authority=Apple Distribution: Bastian Ellinghausen (***)
Authority=Apple Worldwide Developer Relations Certification Authority
Authority=Apple Root CA
```

That leaf is valid App Store distribution, but the buggy regex rejects it.

Also observed: `work: unbound variable` from EXIT trap + `local work` under `set -u` after early `return`.

## Fix

- Leaf check: first `Authority=` must match  
  `^Authority=(Apple Distribution|iPhone Distribution):[[:space:]]+`
- Keep mandatory `codesign --verify --deep --strict`
- EXIT cleanup via `SC_IPA_WORK_DIR` (no unbound local)
- Fixture pos/neg tests under `scripts/release/fixtures/codesign/`
- On verify fail: upload **redacted diagnostics only** (no IPA)

## Pins (unchanged)

- PRODUCT_PIN: `a4b33825988f553f01ffc24da8acb9d3d0a42ff2`
- FASTLANE_INFRA_PIN: `b79439bc26a8152ad0708db3af4a6cbe96f3e488`

## Preflight #3 prerequisites

1. Owner merges this infra PR into `main`
2. Re-run **iOS Signed Preflight – No Upload** with  
   `release_sha=b79439bc26a8152ad0708db3af4a6cbe96f3e488`  
   (or RC tip `49c1c65fa1b1242d1f892b014f0f1efb4eb2d64e`)
3. Expect verify PASS + IPA artifact; `upload_status=NOT_EXECUTED`
