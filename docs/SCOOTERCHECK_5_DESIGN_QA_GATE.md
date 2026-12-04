# ScooterCheck 5.0 — Design Package QA & Security Gate

**Role:** QA & Security (readonly)  
**Worktree:** `/tmp/scootercheck-5-uvi` · branch `cursor/ui50-approved-design-b100`  
**Base (scootercheck-5-uvi tip):** `7da08e8f2cf6df16e836f256f7252d839a53b8f7`  
**Reviewed HEAD:** `e160e727e97c57ea257a774cedcb732c9185a194`  
**Range:** `7da08e8..e160e72` (4 sibling commits after ~2 min wait + fetch)  
**Scope:** Design ingest + implementation plan + token delta + FAQ catalog honesty  
**Hard rule:** Never approve enabling vehicle manipulation / flash / unlock / limit-change BLE writes.

---

## Verdict: **PASS**

All four design-gate hard checks hold on this branch vs UVI tip. `BleWriteGate` is byte-identical and default-deny; mockup/fictional data are explicitly non-authoritative and FAQ coverage is catalog-driven; all 25 vehicle motifs remain **PENDING** with `scooter_generic` fallback only; Batterie stays **IN_REVIEW** (style-only, not overclaimed as APPROVED). This gate does **not** approve merge, TestFlight, or pixel acceptance (`ACCEPTANCE.md` still open).

---

## Reviewed commits (`7da08e8..HEAD`)

| SHA | Summary |
|-----|---------|
| `92721f9` | docs(design): ingest APPROVED ScooterCheck UI 5.0 design package |
| `abc725b` | docs: ScooterCheck 5.0 design implementation plan (module→Swift map) |
| `2ff4640` | docs(ui): Theme.swift token delta for ScooterCheck 5.0 |
| `e160e72` | feat(ios): supported vehicle types in collapsed FAQ from real catalog |

**Diff footprint:** `design/ui-5.0/**`, `docs/SCOOTERCHECK_5_DESIGN_*.md`, FAQ + `ScooterFamily` manufacturer helpers + `FAQCatalogTests`. **No** `BleWriteGate.swift` / `BleClient.swift` / write-purpose changes.

---

## Hard checklist

| Check | Result | Evidence |
|-------|--------|----------|
| **BleWriteGate untouched / default-deny** | **PASS** | Not in branch file list. SHA-256 of `Ninebot/BleWriteGate.swift` identical tip ↔ HEAD (`39d7140145facd3b1cf0fc27f45d7f07ebf4ec9f8e476c7a97e279b9072772e6`). `allowVehicleManipulation → false`; deny `.vehicleManipulation` / `.unknown`. Design master + ACCEPTANCE + implementation plan reaffirm read-only / no free writes. |
| **No fake / invented product data** | **PASS** | `DESIGN_MASTER_SPEC.md`: mockup data are **fiktiv**, no claim of real vehicles/support from mockups. Every module `specification.md` + `screens/README.md`: mockups are visual examples; values not real. FAQ rewrite removes hard-coded “full model list” prose; builds “Unterstützte Fahrzeugtypen” from `ScooterFamily` / `ScooterProfile` only; tests forbid `navee` / `soflow` / `electric scooter 5` filler and require every real family. Collapsed-by-default FAQ matches ACCEPTANCE. |
| **Vehicle assets PENDING → generic** | **PASS** | `vehicle-assets.json`: `fallback.status=PENDING`, `existingAppAsset=scooter_generic`; **25/25** assets `status=PENDING`, `path=null`, `manufacturerReferenceVerified=false`, `hardwareValidated=false`. `vehicles/` contains README only (no PNGs). `vehicles/README.md`, `DESIGN_APPROVALS.md`, implementation plan: use **`scooter_generic` only** until PENDING clears. |
| **Battery IN_REVIEW not overclaimed** | **PASS** | `DESIGN_APPROVALS.md` + `05-battery/specification.md` + master overview: **Batterie = IN_REVIEW**. Spec: style released; final layout still open; SoH only with belastbarer Quelle else nicht verfügbar. Implementation plan §3.6 / out-of-scope / WP-D4: **style tokens only**, keep pending banner, no invented cell-diagram layout / SoH. Not listed among APPROVED modules. |

---

## Supporting honesty signals (non-blocking)

| Area | Status | Notes |
|------|--------|-------|
| Visual APPROVED vs tech acceptance | Correctly separated | APPROVED = visual direction + rules, not pixel/tech sign-off (`DESIGN_APPROVALS.md`). |
| Merge / TF / prod | Still blocked | ACCEPTANCE unchecked; CURSOR_START + master forbid merge/deploy without Owner. |
| Token delta | Docs only | `SCOOTERCHECK_5_DESIGN_TOKEN_DELTA.md` maps tokens; no Theme.swift mutation in this range. |
| Screens JPGs | Mockups | Labeled generated; Settings/Admin final + tokens beat image artifacts. |

---

## P0 risks in this range

| ID | Severity | Finding |
|----|----------|---------|
| **P0-SEC-1** | **None new** | No BleWriteGate / BleClient / write-purpose change; FAQ helpers are read-only catalog presentation. |
| **P0-DATA-1** | **None new** | No shipping of PENDING vehicle art; no Batterie APPROVED claim. |
| **P0-PROC-1** | Process (carry) | This gate does not re-run XCTest / iOS CI on `e160e72`. FAQ tests added in-tree; CI green for HEAD remains to be proven on the PR. |

---

## Explicit non-approvals

- Not a full VehicleIntelligence security re-audit (see `docs/SCOOTERCHECK_5_QA_SECURITY_REVIEW.md`).
- Not visual/screenshot acceptance against `design/ui-5.0/screens/`.
- Not permission to remove `DesignPendingBanner` on Batterie or to wire family-specific thumbnails.
- Not merge / TestFlight / production release.

---

## Summary table

| Gate | Status |
|------|--------|
| BleWriteGate untouched / default-deny | **PASS** |
| No fake data / catalog honesty | **PASS** |
| Vehicle assets PENDING → `scooter_generic` | **PASS** |
| Battery IN_REVIEW not overclaimed | **PASS** |
| **Overall design QA gate** | **PASS** |

**Follow-on:** ios-developer may implement APPROVED modules on top of #151 with the constraints above; Batterie remains style-only until status flips; keep BleWriteGateTests + WriteDisableRegressionTests required on every UVI/design PR.
