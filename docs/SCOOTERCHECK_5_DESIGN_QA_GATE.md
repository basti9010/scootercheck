# ScooterCheck 5.0 — Design Package QA & Security Gate

**Role:** QA & Security (readonly)  
**Worktree:** `/tmp/scootercheck-5-uvi` · branch `cursor/ui50-approved-design-b100`  
**Base (scootercheck-5-uvi tip):** `7da08e8f2cf6df16e836f256f7252d839a53b8f7`  
**Reviewed HEAD:** `55377c9198e8b2efac5d692c6121ffc5a7b960f6`  
**Implementation tip reviewed:** `49e1f40781003291fd65a167f921c5717536d8c3` (later commits are docs-only QA/BLE gates)  
**Range:** `7da08e8..55377c9` (design ingest → FAQ honesty → APPROVED token/chrome → Home → settings/thumbnail honesty → QA/BLE docs)  
**PR:** [#152](https://github.com/basti9010/scootercheck/pull/152)  
**Scope:** Design ingest + implementation + FAQ catalog honesty + APPROVED UI 5.0 chrome (matte tokens, Home, Settings, vehicle thumbs PENDING)  
**Hard rule:** Never approve enabling vehicle manipulation / flash / unlock / limit-change BLE writes.

---

## Verdict: **PASS** (security / honesty gate) · **ACCEPTANCE open**

Hard security and honesty checks hold through tip `55377c9` (implementation at `49e1f40`). `BleWriteGate` remains byte-identical to UVI tip and default-deny; Wordmark has no version; chrome has no SwiftUI `.shadow` / neon; APPROVED surfaces do not show `DesignPendingBanner`; vehicle art stays PENDING → `scooter_generic` via `vehicleAssetsPending`; Batterie stays **IN_REVIEW** (caption, not overclaimed).

This gate does **not** approve merge, TestFlight, or pixel acceptance — every checkbox in `design/ui-5.0/ACCEPTANCE.md` remains unchecked. Owner visual/device acceptance and XCTest on macOS/Codemagic are still required.

---

## Reviewed commits (`7da08e8..HEAD`)

| SHA | Summary |
|-----|---------|
| `92721f9` | docs(design): ingest APPROVED ScooterCheck UI 5.0 design package |
| `abc725b` | docs: ScooterCheck 5.0 design implementation plan (module→Swift map) |
| `2ff4640` | docs(ui): Theme.swift token delta for ScooterCheck 5.0 |
| `e160e72` | feat(ios): supported vehicle types in collapsed FAQ from real catalog |
| `6e69762` | docs(qa): ScooterCheck 5.0 design package QA gate (PASS) |
| `1972e8d` | feat(ios): apply APPROVED UI 5.0 tokens and matte chrome |
| `68d9dd0` | feat(ios): UI 5.0 Home landing without model catalog |
| `49e1f40` | feat(ios): UI 5.0 settings groups + pending thumbnail honesty |
| `8f75fd8` | docs(qa): refresh SC5 design QA gate vs ACCEPTANCE on 49e1f40 |
| `55377c9` | docs(ble): UI 5.0 design BLE safety regression gate (PASS) |

**Diff footprint (implementation):** `Theme.swift`, `ScootDesign.swift`, `AdaptiveTabBar.swift`, `VehicleModeViews.swift`, `ContentView.swift`, `FAQView.swift`, `SettingsView.swift`, `AdminViews.swift`, `AuthGateView.swift`, `ScooterThumbnail.swift` + thumbnail/FAQ tests. **No** `BleWriteGate.swift` / `BleClient.swift` / write-purpose changes vs UVI tip.

---

## Hard checklist (security / honesty)

| Check | Result | Evidence |
|-------|--------|----------|
| **BleWriteGate untouched / default-deny** | **PASS** | SHA-256 of `Ninebot/BleWriteGate.swift` identical tip ↔ HEAD (`39d7140145facd3b1cf0fc27f45d7f07ebf4ec9f8e476c7a97e279b9072772e6`). `allowVehicleManipulation → false`; deny `.vehicleManipulation` / `.unknown`. Allowlist only `{enc2Auth, identifyFind, capabilityAlert, capabilityNordicLed}`. `BleWriteGateTests` + `WriteDisableRegressionTests` still in ScooterCheckTests target. |
| **No fake / invented product data** | **PASS** | FAQ “Unterstützte Fahrzeugtypen” built from `ScooterFamily` / `ScooterProfile` only (`FAQCatalogTests`). Tests forbid `navee` / `soflow` / `electric scooter 5` filler. Home landing drops model catalog listing (`68d9dd0`). Mockups remain labeled non-authoritative in design package. |
| **Vehicle assets PENDING → generic** | **PASS** | `vehicle-assets.json`: `fallback.status=PENDING`, `existingAppAsset=scooter_generic`; **25/25** assets `PENDING`. Production resolvers gated by `ScooterThumbnailAsset.vehicleAssetsPending = true` (always `scooter_generic`). Symbol `approvedVehicleArtEnabled` **absent** — pending gate is `vehicleAssetsPending` (same intent: do not enable family art). `ScooterThumbnailAssetTests.testPendingAssetsAlwaysResolveGeneric`. |
| **Battery IN_REVIEW not overclaimed** | **PASS** | `DESIGN_APPROVALS.md`: Batterie = **IN_REVIEW**. `VehicleBatteryView` shows caption `IN_REVIEW — Design noch nicht freigegeben` (style/tokens only; no APPROVED claim). |

---

## Implementation hygiene greps (this review)

| Probe | Result | Evidence |
|-------|--------|----------|
| Glow / neon / `shadow.radius` abuse on chrome | **PASS** (chrome) · **NOTE** (radar) | No SwiftUI `.shadow(` / `shadowRadius` / `shadow.radius` under `ios/ScooterCheck`. Theme/AdaptiveTabBar/ScootCard comments: matte, no glow/neon. Residual soft blip halo remains in `ScootDesign.SonarRadarView` (radar viz only — flagged in token delta; not chrome bloom). |
| Version string in Wordmark | **PASS** | `Wordmark` renders only `Scooter`+`Check`; comment: “No version number in the logo”. `Theme.brandWordmark` = 24 semibold. |
| `DesignPendingBanner` on APPROVED surfaces | **PASS** | `DesignPendingBanner(` **zero call sites**. Type retained for IN_REVIEW/DRAFT. APPROVED Live/Gerät/Daten/Analyse/Details use matte chrome without banner. Batterie uses IN_REVIEW caption (honesty equivalent). |
| `approvedVehicleArtEnabled` | **N/A → PASS via equivalent** | Identifier not present. Equivalent kill-switch: `vehicleAssetsPending == true` forces generic on all production name resolvers. |
| BleWriteGate default-deny intact | **PASS** | See hard checklist. |

---

## ACCEPTANCE.md checklist vs this gate

Source: `design/ui-5.0/ACCEPTANCE.md` (Owner Cursor abnahme — all boxes still `[ ]`).

| ACCEPTANCE item | Gate status | Notes |
|-----------------|-------------|-------|
| Wortmarke 24 pt, Seitentitel 18 pt, keine großen Titelicons, gleiche Hierarchie | **STATIC PASS** · Owner box open | `Theme.brandWordmark` 24 / `pageTitle` 18; `ScootPageHeader` has no large title icon. Device screenshots still needed. |
| Matte Farben, kein Neon / weiße Bildhintergründe; Karten + 18-pt-Ränder | **STATIC PASS** · Owner box open | Card `#1D232A`, matte comments, `Space.page`/`xl` = 18. No chrome shadow/neon. Radar blip halo = residual NOTE. |
| Native SF Pro, Dynamic Type, VoiceOver, Reduce Motion, 44-pt | **PARTIAL** · Owner box open | `Theme.Control.buttonMinHeight` / UX tests assert 44. Full a11y/Reduce Motion device pass not run here. |
| Kleine/große iPhones, DE/EN, Hoch/Quer | **NOT RUN** · Owner box open | Requires Simulator / device matrix. |
| Beide Navigationsmodi + Verbindungsverlust / Reconnect / Trennen | **NOT RUN** · Owner box open | Runtime BLE/nav scenarios. |
| FAQ standardmäßig eingeklappt; Modellliste nur aus Katalog | **STATIC PASS** · Owner box open | `FAQView`: `expandedIDs = []`, `expandedCategoryID = nil`. Catalog-driven FAQ + tests. |
| Fahrzeugname nur bei Name; Bildzuordnung / neutrales Fallback | **STATIC PASS** · Owner box open | Pending → always `scooter_generic`. |
| Fehlende/alte/geschätzte/gemessene Daten unterscheiden | **STATIC PASS** (scaffolds) · Owner box open | Vehicle views render missing as `—`; quality/provenance models retained. Full data-honesty UX pass not re-audited here. |
| Keine unberechtigten Schreibfunktionen; Security gates erhalten | **PASS** | BleWriteGate default-deny; no write-purpose expansion. |
| Simulator-Screenshots vs Referenzen | **NOT RUN** · Owner box open | Pixel acceptance blocked until Owner. |
| Regressionstests und CI; Hardwarevalidierung getrennt | **PARTIAL** | Tests present in target; CI **in progress** on PR #152 (see CI). Hardware validation still separate. |
| Keine automatische Veröffentlichung oder Merge | **PASS (process)** | ACCEPTANCE + this gate forbid auto merge/TF. |

---

## Unit tests (Linux agent environment)

| Item | Status |
|------|--------|
| Swift / `xcodebuild` on this Linux VM | **Unavailable** (`swift` / `xcodebuild` not installed) |
| `FAQCatalogTests` in ScooterCheckTests | **Present** — `FAQCatalogTests.swift` referenced in `project.pbxproj` Sources (fileRef `B100…2B`) |
| `ScooterThumbnailAssetTests` | **Present** — asserts `vehicleAssetsPending` + always-generic |
| `BleWriteGateTests` / `WriteDisableRegressionTests` | **Present** in same target |
| Local XCTest execution | **NOT RUN** — must run on macOS via **GitHub Actions** (`ios-unit-tests.yml`) or **Codemagic** (`codemagic.yaml` TestFlight workflow uses same Xcode project; unit-test job is GHA) |

---

## CI status (`cursor/ui50-approved-design-b100`)

| Signal | Status |
|--------|--------|
| Open PR | [#152](https://github.com/basti9010/scootercheck/pull/152) — `feat(ios): ScooterCheck UI 5.0 APPROVED design implementation` |
| iOS Unit Tests run | [47428309494](https://github.com/basti9010/scootercheck/actions/runs/47428309494) — **in_progress** (PR event; head at start `49e1f40`) |
| Branch Actions filter | https://github.com/basti9010/scootercheck/actions?query=branch%3Acursor%2Fui50-approved-design-b100 |
| Workflow trigger note | `ios-unit-tests.yml` on **pull_request** (ios paths). Docs-only tip commits after `49e1f40` may not re-fire; green on `49e1f40` covers FAQCatalogTests / BleWriteGate / thumbnail pending tests in-tree. |
| Related green (UVI parent) | [run 47418781930](https://github.com/basti9010/scootercheck/actions/runs/47418781930) on `cursor/scootercheck-5-uvi-b100` — parent only. |

**CI verdict for this branch:** **IN_PROGRESS** on PR #152 — not yet a proven green on this tip; Linux agent cannot run XCTest locally.

---

## P0 risks in this range

| ID | Severity | Finding |
|----|----------|---------|
| **P0-SEC-1** | **None new** | BleWriteGate / BleClient unchanged; default-deny intact. |
| **P0-DATA-1** | **None new** | No shipping of PENDING vehicle art; Batterie not claimed APPROVED. |
| **P0-PROC-1** | Process | iOS CI in progress on PR #152; ACCEPTANCE Owner boxes all open; radar blip soft glow residual until SonarRadarView cleanup. |

---

## Explicit non-approvals

- Not a full VehicleIntelligence security re-audit (see `docs/SCOOTERCHECK_5_QA_SECURITY_REVIEW.md`).
- Not visual/screenshot acceptance against `design/ui-5.0/screens/`.
- Not permission to flip `vehicleAssetsPending` / ship family-specific thumbnails.
- Not permission to remove Batterie IN_REVIEW honesty caption.
- Not merge / TestFlight / production release.
- Not a claim that XCTest is green on `49e1f40` / tip until CI concludes.

---

## Summary table

| Gate | Status |
|------|--------|
| BleWriteGate untouched / default-deny | **PASS** |
| No fake data / catalog honesty | **PASS** |
| Vehicle assets PENDING → `scooter_generic` | **PASS** |
| Battery IN_REVIEW not overclaimed | **PASS** |
| Chrome: no neon / shadow.radius abuse; Wordmark no version | **PASS** |
| DesignPendingBanner absent on APPROVED surfaces | **PASS** |
| ACCEPTANCE.md Owner checkboxes | **OPEN** (all unchecked) |
| iOS XCTest / CI on this branch | **IN_PROGRESS** ([47428309494](https://github.com/basti9010/scootercheck/actions/runs/47428309494) via PR #152); Linux cannot run XCTest |
| **Overall design QA / security gate** | **PASS** |

**Follow-on:** Wait for PR #152 iOS Unit Tests to go green; keep Batterie IN_REVIEW and `vehicleAssetsPending=true` until Owner flips status; optional cleanup of SonarRadarView blip halo for full matte acceptance.
