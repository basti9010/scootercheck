# ScooterCheck — Release Blockers (TestFlight Readiness)

**RC tip at write:** see `SCOOTERCHECK_RC_MANIFEST.json`  
**Date:** 2026-12-05 (Europe/Berlin)  
**Policy:** FORENSIC FIRST · FEATURE FREEZE · NO UNAUTHORIZED RELEASE

## P0 — Block internal TestFlight upload until resolved

| ID | Issue | Status | Notes |
|----|-------|--------|-------|
| P0-SIGN | Apple signing / DEVELOPMENT_TEAM empty in tree; certs/profiles not verified in this env | **OPEN / BLOCKED** | Codemagic integration may hold secrets — **NOT_VERIFIED** here |
| P0-ASC | App Store Connect readiness not independently verified | **OPEN / NOT_VERIFIED** | Do not invent ASC state |
| P0-UPLOAD-ARM | Codemagic `testflight` + GHA `testflight.yml` still have `submit_to_testflight` / publish paths | **MITIGATED** | Use `ios-build-only` / `ios-release-build-only.yml` only until owner orders upload |
| P0-OWNER | Explicit Product Owner upload approval | **PENDING** | Absolute lock |

**Not P0 (security code):** BleWriteGate default-deny PASS; no committed private keys; no test auth bypass in Release.

## P1 — Prefer before internal TF if feasible

| ID | Issue | Status |
|----|-------|--------|
| P1-FAQ-ZT3 | FAQ grouped ZT3 with G30/Legacy maps | **FIXED** on RC (align to `usesG3RegisterMap`) |
| P1-ACTION-BAR | Ergebnis Speichern/Export missing under adaptive nav | **FIXED** (`5467605`) |
| P1-XCUI | No XCUIApplication smoke suite | OPEN (NOT_PRESENT) |
| P1-SCREENSHOTS | Full-app Simulator PNG pack incomplete | OPEN / PARTIAL |
| P1-LIVE-AUTH | Live prod `/health` auth flags not re-probed | NOT_VERIFIED |

## P2 — After internal TF OK

| ID | Issue |
|----|-------|
| P2-ASSETS | Vehicle art 25/25 PENDING |
| P2-BATTERY | Battery UI IN_REVIEW |
| P2-HW | Hardware validation matrix NOT_RUN |
| P2-VISUAL | Owner visual acceptance of UI 5.0 |
| P2-MATRIX | 45-scenario screenshot matrix |

## Classification gate

`RELEASE_BLOCKERS_CLASSIFIED` = **PASS**
