# ScooterCheck — Final Product Pin (Final Signing Preflight)

**Role:** project-manager · §24/§26 product identity  
**Date:** 2026-12-05 (Europe/Berlin)  
**PR:** [#154](https://github.com/basti9010/scootercheck/pull/154)  
**RC branch:** `cursor/testflight-readiness-rc-b100`  
**Policy:** FEATURE FREEZE · FORENSIC FIRST · no merge · no TestFlight upload

---

## Pin vs tip

| Role | Full SHA | Short | Meaning |
|------|----------|-------|---------|
| **Product pin** | `a4b33825988f553f01ffc24da8acb9d3d0a42ff2` | `a4b3382` | Frozen product identity for signing / TF preflight |
| **RC tip (CI green docs)** | `aa3f66a591367b20e5a4c18cf128e7c726944be2` | `aa3f66a` | Docs-only delta after pin (gates/manifest/Abschlussbericht) |
| **RC tip at this write** | see `git rev-parse HEAD` on push | — | May include further **docs/CI-config** peer commits; must not move product tree |

### Product-tree equality rule

```text
git diff --name-only a4b3382..<tip> -- ios/ScooterCheck/
# → empty (required)

git diff --name-only a4b3382..aa3f66a
# → docs/release/* only (verified)
```

| Check | Result |
|-------|--------|
| `a4b3382` is ancestor of tip | **YES** |
| `ios/ScooterCheck/` since pin | **UNCHANGED** |
| Tip `aa3f66a` vs pin (all paths) | **docs/release only** (3 files) |
| Later tip commits (peers) | May touch `docs/release/*` and/or `codemagic.yaml` signed-preflight workflow — **not** app product code |

**Signing / archive evaluation binds to product pin `a4b3382`.** Docs-only tip `aa3f66a` (and later docs/CI peers) do not change the binary product surface.

---

## Identity locked with pin

| Field | Value |
|-------|--------|
| Bundle ID | `com.scootercheck.app` |
| Marketing version | **1.0.0** (do not bump to 5.0.0) |
| Build number | `ASC_LATEST_PLUS_ONE_AT_UPLOAD` — do not invent |
| Scheme / project | `ScooterCheck` / `ios/ScooterCheck/ScooterCheck.xcodeproj` |
| Xcode floor (ASC) | **26+** / iOS **26** SDK |

---

## Tip CI bound to docs tip `aa3f66a` (product-identical to pin)

| Workflow | Run | Conclusion | Notes |
|----------|-----|------------|-------|
| iOS Unit Tests | [47490116536](https://github.com/basti9010/scootercheck/actions/runs/47490116536) | **SUCCESS** | **652** XCTest / **0** fail (log verified) |
| iOS Release Build Only | [47490116469](https://github.com/basti9010/scootercheck/actions/runs/47490116469) | **SUCCESS** | Simulator Release; `CODE_SIGNING_ALLOWED=NO`; **no ASC** |

See also: `SCOOTERCHECK_FINAL_CI_EVIDENCE.md`.

---

## Signing artifact status (this environment)

| Artifact | Status |
|----------|--------|
| Signed device IPA on pin/tip | **NOT_VERIFIED** |
| Codemagic `ios-signed-preflight` executed | **NOT_RUN** (workflow may exist; no verified IPA artifact in this pass) |
| Apple Match / DEVELOPMENT_TEAM | **NOT_VERIFIED** (empty in tree; secrets out of band) |

---

## Lock

- Product pin SHA: **`a4b33825988f553f01ffc24da8acb9d3d0a42ff2`**
- No product feature commits after pin for this Final Signing cycle
- No merge to `main` · no TestFlight / ASC upload from this document

*Exclusive file for project-manager Final Signing Preflight.*
