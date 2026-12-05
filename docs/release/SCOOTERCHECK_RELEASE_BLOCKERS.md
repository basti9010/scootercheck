# ScooterCheck — Release Blockers (TestFlight RC · Feature Freeze)

**Date:** 2026-12-05 (Europe/Berlin)  
**RC tip at write:** `eaef93421c1c1f501ea7c95cc37d357eb92a0597`  
**Bootstrap:** design-completion tip `6ca8a8b` (PR #153)  
**RC PR:** [#154](https://github.com/basti9010/scootercheck/pull/154)  
**Binding:** [`docs/FORENSIC_FIRST_POLICY.md`](../FORENSIC_FIRST_POLICY.md) — FORENSIC FIRST. NO FEATURE BLOAT.  
**Gates:** [`SCOOTERCHECK_TESTFLIGHT_QUALITY_GATES.json`](SCOOTERCHECK_TESTFLIGHT_QUALITY_GATES.json)  
**Dependency facts:** [`SCOOTERCHECK_PR_DEPENDENCY_GRAPH.json`](SCOOTERCHECK_PR_DEPENDENCY_GRAPH.json) *(referenced; not rewritten)*

---

## Feature freeze note

This RC is under **FEATURE FREEZE**.

| Allowed | Forbidden |
|---------|-----------|
| Release docs / gate honesty | New product features / companion scope |
| Critical nav/layout blockers that prevent Internal TF use | Cosmetic redesign; new modules without Forensic First gate |
| FAQ honesty fixes that prevent false model claims | Merge to `main` |
| Build-only CI proof | Codemagic/GHA **publish**, ASC/TestFlight upload, Hetzner prod deploy |

Freeze-compatible code landed on RC: Ergebnis Speichern/Export overflow restore; FAQ ZT3 map honesty.

---

## Recommendation draft

```
RECOMMENDATION = CONDITIONAL_READY
```

Not unconditional **READY_FOR_OWNER_APPROVAL** (device, signing, tip CI, screenshots, live prod auth still open).  
Not hard **BLOCKED** on product security posture for an *internal* TestFlight RC once the owner explicitly publishes and accepts open device/HW gaps.

---

## P0 — must clear or explicitly owner-waive before Internal TF publish

| ID | Issue | Status | Notes |
|----|-------|--------|-------|
| P0-CI | Tip CI green after RC fixes (action bar + FAQ) | **OPEN / NOT_VERIFIED** | `IOS_DEBUG_BUILD_PASS` / `IOS_XCTEST_PASS` not tip-PASS yet |
| P0-OWNER | Explicit Product Owner upload Freigabe | **PENDING** | `OWNER_TESTFLIGHT_APPROVAL_PENDING` |
| P0-SIGN | Apple signing / Match / DEVELOPMENT_TEAM empty in tree | **OPEN / NOT_VERIFIED** | Secrets unavailable to agents |
| P0-ASC | App Store Connect readiness independently verified | **OPEN / NOT_VERIFIED** | Do not invent ASC state |
| P0-UPLOAD-ARM | Codemagic `testflight` + GHA `testflight.yml` still publish if started | **MITIGATED** | Use build-only only until Freigabe |

**Not P0 (security code):** BleWriteGate default-deny PASS; no committed private keys; no test auth bypass in Release.

---

## P1 — prefer before Internal TF; may waive with documented owner acceptance

| ID | Issue | Status |
|----|-------|--------|
| P1-DEVICE | Physical iPhone §33 Groups A–F | **BLOCKED** (`IPHONE_DEVICE_VERIFIED`) |
| P1-LIVE-AUTH | Live prod `/health` auth flags | **NOT_VERIFIED** |
| P1-ARCHIVE | Device archive / IPA on this tip | **NOT_VERIFIED** |
| P1-SCREENSHOTS | Full-app Simulator PNG / XCUI matrix | **BLOCKED** / PARTIAL ImageRenderer |
| P1-HW | Hardware-closed vehicle families | **BLOCKED** (`HARDWARE_VALIDATED`) |
| P1-VISUAL | Owner visual acceptance (`ACCEPTANCE.md`) | **PENDING** |

---

## P2 — non-blocking for Internal TF under freeze

| ID | Issue |
|----|-------|
| P2-ASSETS | Vehicle art 25/25 PENDING → generic only |
| P2-BATTERY | Battery UI IN_REVIEW |
| P2-CLIP | Dynamic Type / long-string clipping matrix NOT_RUN |
| P2-XCUI | XCUIApplication target absent |
| P2-MATRIX | 45-scenario screenshot matrix |
| P2-REGRESSION | Full release regression aggregate PARTIAL |

---

## Cleared on RC (do not re-open without new evidence)

- PR stack ancestry #139–#153 contained (dependency graph PASS)  
- BLE WriteGate / no vehicle manipulation (PASS)  
- Forensic honesty: missing≠0, stale, no false confirmed manipulation (unit PASS)  
- Evidence export / archive integrity (unit PASS)  
- Auth bypass absent; admin + owner isolation code present  
- Secret scan clean (PASS with notes)  
- FAQ ZT3 map wording honesty fixed  
- Ergebnis action bar restored  

---

## Classification gate

`RELEASE_BLOCKERS_CLASSIFIED` = **PASS**

---

*Blockers only — does not grant release approval.*
