# Final CI Evidence — PR #154

**Date:** 2026-12-05 (Europe/Berlin)  
**RC tip:** `aa3f66a591367b20e5a4c18cf128e7c726944be2`  
**Product pin:** `a4b33825988f553f01ffc24da8acb9d3d0a42ff2`  
**Delta tip↔pin:** docs/release JSON+Abschlussbericht only (no product code)

## iOS Unit Tests #191

| Field | Value |
|-------|--------|
| Run | [47490116536](https://github.com/basti9010/scootercheck/actions/runs/47490116536) |
| Conclusion | SUCCESS |
| Head SHA | `aa3f66a` |
| Xcode | **26.3** (Build 17C529) — artifact `xcode-version.txt` |
| iPhoneSimulator SDK | **26.2** |
| XCTest executed | **652** |
| Failures | **0** |
| Skipped | not separately reported in suite summary (0 failures) |
| Evidence | Artifact `test-results/test.log` → `Executed 652 tests, with 0 failures` |

## iOS Release Build Only #10

| Field | Value |
|-------|--------|
| Run | [47490116469](https://github.com/basti9010/scootercheck/actions/runs/47490116469) |
| Conclusion | SUCCESS |
| Head SHA | `aa3f66a` |
| Xcode path | `/Applications/Xcode_26.3.0.app` |
| Configuration | **Release** |
| Destination | iOS Simulator iPhone 16 / OS 18.5 |
| Codesign | `CODE_SIGNING_ALLOWED=NO` (unsigned simulator Release — **not** device archive) |
| ASC upload | **none** |

## Product freeze

`git diff --name-only a4b3382..aa3f66a` → only `docs/release/*` gate/manifest/Abschlussbericht updates.

BleWriteGate blob unchanged: SHA-256 `39d7140145facd3b1cf0fc27f45d7f07ebf4ec9f8e476c7a97e279b9072772e6`.
