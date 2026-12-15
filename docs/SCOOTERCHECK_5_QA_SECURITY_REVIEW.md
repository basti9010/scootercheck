# ScooterCheck 5.0 — QA & Security Review (VehicleIntelligence + ContentView)

**Role:** QA & Security (readonly)  
**Worktree:** `/tmp/scootercheck-5-uvi` · branch `cursor/scootercheck-5-uvi-b100`  
**Range:** `edbfc1b..HEAD` (`edbfc1be` → `1f48767`)  
**Focus:** VehicleIntelligence modules + ContentView wiring  
**Hard rule:** Never approve enabling vehicle manipulation / flash / unlock / limit-change BLE writes.

---

## Verdict: **PARTIAL**

Security hard gates in scope **hold** (BleWriteGate untouched + default-deny; single BleClient; SoH not invented; design-pending banners present; dedicated XCTest suite landed).  
Not a full **PASS**: ContentView chrome occlusion of classic Untersuchung/Ergebnis while vehicle mode is active is untested; Reconnect is a UI stub; FactoryIntelligence has no dedicated tests; tip CI green for HEAD is **unproven** in this review.

---

## Checklist

| Check | Result | Evidence |
|-------|--------|----------|
| **BleWriteGate untouched / default-deny** | **PASS** | `BleWriteGate.swift` + `BleClient.swift` byte-identical to `edbfc1b` (SHA-256 match). `allowVehicleManipulation → false`; deny `.vehicleManipulation` / `.unknown`. New code only asserts deny (`configCapabilityImpliesWrite == false`, suite + WriteDisableRegression still present). |
| **No second BleClient** | **PASS** | Sole `BleClient()` construction remains `ContentView` `@StateObject`. `AppNavigationCoordinator` documents presentation-only ownership; no new central. |
| **SoH not invented** | **PASS** | `BatteryIntelligenceSnapshot.from` surfaces SoH **only** when `reading.batteryHealth` exists → quality `.unverified`; else `.unsupported` / `.unavailable`. Registry forces `.batterySohReported == .unsupported` for all profiles. Live SoH card shows placeholder text, not a fabricated %. Tests: `testBatterySoh*`, `testBatterySohAlwaysUnsupported`. |
| **Design pending banners** | **PASS** | `DesignPendingBanner` on Live / Gerät / Daten / Analyse / Batterie / Expert. `design/ui-5.0/DESIGN_APPROVALS.md` all **DRAFT**. Scaffold-only Theme tokens; no claim of §32 APPROVED UI. |
| **Tests exist** | **PASS (with gaps)** | `ScooterCheck5VehicleIntelligenceTests` (~31 cases) in app target + `project.pbxproj`. Covers capability registry, diagnostic quality, SoH honesty, telemetry gaps, nav coordinator, dashboard presets, expert filter, write-deny hitch. **Gaps:** no `FactoryIntelligence` unit tests; no ContentView ↔ chrome integration tests. |

---

## Covered / not covered

### Covered (automated on tip)

- Capability matrix honesty (Enc2 / Proto2 / Xiaomi / SoH unsupported / config≠write)
- DiagnosticValue quality/provenance + presentable numeric rules
- Battery SoH / cells / stale flip
- TelemetryRecorder gap markers (no interpolation / no invented fills)
- AppNavigationCoordinator enter / intentional disconnect / unexpected disconnect / reconnect-offered state
- Dashboard preset persistence; Expert filter
- BleWriteGate deny hitch from UVI suite (+ pre-existing BleWriteGateTests / WriteDisableRegression)

### Not covered / thin

- `FactoryIntelligence.stockHits` trust mapping vs `StockFirmwareCatalog.analyze`
- ContentView `syncUi50SessionFromBle` / intentional-disconnect flag races
- Vehicle chrome **replacing** `rootScreenLayer` (Untersuchung / Ergebnis / Find hidden while connected)
- End-to-end Enc2 handshake after UI “Reconnect” (button does **not** call BLE)
- Visual / snapshot tests for DesignPendingBanner
- CI XCTest green proof for HEAD of this branch (not verified in this pass)

---

## P0 risks

| ID | Severity | Finding | Notes |
|----|----------|---------|-------|
| **P0-SEC-1** | **None new** | No BleWriteGate weakening, no second BleClient, no SoH fabrication, no new write purpose in VehicleIntelligence. | Gate files untouched vs `edbfc1b`. |
| **P0-REG-1** | **P0 regression (product)** | With `AppFeatureFlags.ui50AdaptiveNavigation == true`, `rootChrome` swaps to `VehicleChromeHost` whenever `ui50Nav.isVehicleChrome` — classic **Untersuchung / Ergebnis / Find** layers are not reachable until disconnect. | After `.done`, `syncUi50SessionFromBle` auto-enters vehicle mode. Core forensic/result UX can be silently occluded. Prefer fail-closed nav tests or keep a path back to result without disconnect. |
| **P0-PROC-1** | **Process** | HEAD iOS CI green not established in this review. | Do not treat UVI landings as CI-proven without a completed `ios-unit-tests` job on this SHA. |

### Non-P0 (flagged)

- **P1 — Reconnect affordance:** `ConnectionInterruptedBanner` → `offerReconnect()` only sets `.reconnectOffered`. No `BleClient` reconnect and **no Enc2 handshake skip** (safe). Misleading UX until wired through lifecycle.
- **P1 — FactoryIntelligence coverage:** trust labels reuse catalog correctly in code; missing dedicated XCTest.
- **P2 — Design policy tension:** modules DRAFT / WAITING while adaptive chrome flag defaults **true**; mitigated by banners, still a ship-risk for “looks final”.

---

## Recommended tests before merge

1. **Nav occlusion:** after simulated `.done` + enter vehicle mode, assert result/investigate remain reachable **or** document intentional replacement + add “Zur Prüfung” exit that does not require BLE disconnect.
2. **`FactoryIntelligence.stockHits`:** catalog present / absent; `.listedStock` → `.validatedOriginalFirmware`; `.customMarked` → `.communityInformation`; never implies manipulation proof.
3. **Reconnect contract:** assert `offerReconnect` does not call connect/write; when real reconnect lands, require Enc2 lifecycle re-auth (`isAuthenticatedForDump` false until handshake).
4. Keep **BleWriteGateTests** + **WriteDisableRegressionTests** required on every UVI PR.

---

## CI notes

- Pre-existing tip `edbfc1b` matrix documented CANCELLED runner acquisition on run `47361137184` (not an XCTest fail).
- This review did **not** re-run simulator XCTest; treat HEAD CI as **UNPROVEN**.

---

## Summary table (scope gates)

| Gate | Status |
|------|--------|
| BleWriteGate default-deny / untouched | PASS |
| Single BleClient | PASS |
| SoH honesty | PASS |
| Design-pending banners | PASS |
| UVI XCTest suite present | PASS (gaps) |
| **Overall** | **PARTIAL** |


---

## Follow-up (P0-REG-1 FIX)

Landed after this review: `suppressVehicleHost` / `presentsVehicleHost` — Analyse + Side-Menu can open classic Untersuchung/Ergebnis **without BLE disconnect**; vehicle tab bar remains to return to Live. Tests: `testClassicShellPin*`, `testResumeVehicleHost*`, `testSelectVehicleClearsClassicPin`.
