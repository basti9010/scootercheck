# ScooterCheck — TestFlight UI Stability (§21–§23)

**Role:** ui-ux-designer  
**Mode:** FEATURE FREEZE — **no** new design, **no** cosmetic redesign  
**Date:** 2026-12-05 (Europe/Berlin)  
**RC branch:** `cursor/testflight-readiness-rc-b100`  
**Scope:** Critical layout / usability only for **internal** TestFlight  

---

## Binding rules (this pack)

| Rule | Status |
|------|--------|
| New brand / layout invention | **FORBIDDEN** |
| Cosmetic polish (spacing, color, type) | **FORBIDDEN** |
| Code fix for **critical** clipping / nav blockers | **ALLOWED** |
| PENDING vehicle art + Batterie IN_REVIEW | **Non-blocking** for internal TF |
| ImageRenderer ≠ full-app screenshots | **Documented honestly** |

---

## §21 — Critical layout / clipping

### Verdict

| Gate | Status | Notes |
|------|--------|-------|
| `CRITICAL_LAYOUT_BLOCKERS` | **PASS_WITH_FIX** | One critical nav/layout blocker found and fixed (see §22). No additional clipping inventories from device shots. |
| `NO_TEXT_CLIPPING` | **NOT_RUN** | No small/large Dynamic Type + long DE string matrix on Simulator/device this cycle. |
| `NO_LAYOUT_OVERLAP` | **NOT_RUN** | No owner-usable full-app contact sheet; cannot claim overlap-free. |
| `ACTION_BAR_HEIGHT_BUDGET` | **PASS** (code) | `ScootResultActionBarMetrics.idleContentHeightBudget ≤ 72` asserted in UX redesign tests. Stacking with AdaptiveTabBar is intentional for classic Ergebnis while connected. |

### Code-confirmed risk surface (not redesign)

| Surface | Evidence | TF risk |
|---------|----------|---------|
| AdaptiveTabBar labels | `lineLimit(1)` + `minimumScaleFactor(0.8)` | Residual truncation under XL Dynamic Type — **non-blocking** for internal TF |
| Result action Speichern + Overflow | M2 compact bar restored into UI 5.0 bottom chrome (§22) | Was **blocking**; fixed |
| Home scan CTA + GeneralChromeTabBar | Stacked by design when scanning | Usable; denser on SE — owner smoke |
| VehicleChromeHost + tab bar | Host owns bottom bar when `presentsVehicleHost` | No double-chrome |

### Explicit non-goals (§21)

- No pixel acceptance vs `design/ui-5.0/screens/*.jpg`
- No D2 brandHalf polish, D7 Settings label rename, D3/D4 visual tweaks
- No Batterie layout invention

---

## §22 — Navigation usability / critical blockers

### Verdict

| Gate | Status | Notes |
|------|--------|-------|
| `CRITICAL_NAV_BLOCKERS` | **PASS_WITH_FIX** | Ergebnis Speichern/Export overflow was orphaned under `ui50AdaptiveNavigation`; restored. |
| `NAVIGATION_4_ENTRY_PARITY` | **PASS** (code contracts) | Analyse / Finden / Akten / Settings / Admin push remain; UX + SC5 vehicle tests cover chrome contracts. |
| `P0_REG_1_CLASSIC_SHELL` | **PASS** | Classic Ergebnis/Untersuchung while connected keeps session; vehicle tabs remain to return to Live (`suppressVehicleHost`). |
| `MENU_DEAD_ENDS` | **PASS** (code) | Side menu + General tabs map to existing hubs; Pedelec remains flag-off. |

### Critical fix (code only)

**Bug:** With `AppFeatureFlags.ui50AdaptiveNavigation == true`, `ui50BottomChrome` never mounted `resultActionPanel` on `.result`:

- Vehicle classic pin (`suppressVehicleHost`) → only `VehicleChromeTabBar`
- General chrome → `bottomBar` only for Home scan, not Ergebnis

**Impact:** Speichern / Teilen / Vergleichstest overflow unreachable on Ergebnis — **internal TF blocker**.

**Fix:** Wire `showsResultActionChrome` (`screen == .result && result != nil`) above:

1. `VehicleChromeTabBar` when classic shell is pinned  
2. `GeneralChromeTabBar` when general chrome shows Ergebnis  

**Files:**

- `ios/ScooterCheck/ScooterCheck/ContentView.swift`
- `ios/ScooterCheck/ScooterCheckTests/ScooterCheck5VehicleIntelligenceTests.swift` (`testUi50BottomChromeWiresResultActionPanel`)

**Not changed:** Theme tokens, AdaptiveTabBar visuals, VehicleBattery layout, vehicle assets.

### Non-blocking honesty items (internal TF)

| Item | Status | TF impact |
|------|--------|-----------|
| Vehicle images | **PENDING** → always `scooter_generic` (`vehicleAssetsPending = true`) | **Non-blocking** — honesty fallback ships |
| Batterie module | **IN_REVIEW** — caption `IN_REVIEW — Design noch nicht freigegeben` | **Non-blocking** — no APPROVED claim |
| D5 / D6 design boards | OPEN | Owner post-TF; do not invent art/layout for RC |

---

## §23 — Screenshot / visual evidence honesty

### Method reality

| Method | What it is | What it is **not** |
|--------|------------|--------------------|
| SwiftUI `ImageRenderer` (`DesignVisualSnapshotTests`) | Simulator-rendered **view** snapshots of key chrome | Full-app `XCUIApplication` screenshots |
| Workflow `ios-ui-visual-validation.yml` | Runs ImageRenderer suite; uploads artifact | Owner visual acceptance matrix |
| HTML / JPEG mocks under `design/ui-5.0/screens` | Design reference pack | Runtime app evidence |

**Rule:** Do **not** equate ImageRenderer PNGs (or a green visual workflow) with full-app Simulator/device screenshots.

### Gates

| Gate | Status | Evidence |
|------|--------|----------|
| `INTERNAL_BETA_SCREENSHOT_EVIDENCE` | **PARTIAL** | ImageRenderer path + workflow exist on tip ancestry (`d0a945a` / design-completion); artifact historically lacked owner PNG pack (`REAL_IOS_SIMULATOR_SCREENSHOTS_CREATED=BLOCKED`). Sufficient to **document** chrome contracts for internal beta; **not** sufficient for pixel sign-off. |
| `IMAGERENDERER_KEY_CHROME` | **RUN** (prior tip CI) | Wordmark / Home header / Settings / AdaptiveTabBar / FAQ — see `artifacts/ui-visual-validation/README.md` |
| `XCUIAPPLICATION_FULL_APP_SCREENSHOTS` | **NOT_RUN** | No `ScooterCheckUITests` target |
| `DEVICE_PIXEL_ACCEPTANCE` | **NOT_RUN** | Owner device gallery absent |
| `TESTFLIGHT_VISUAL_SIGN_OFF` | **NOT_RUN** | Requires Owner iPhone checklist after TF upload |

### Honesty statement for PM / Owner

Internal TestFlight may proceed **without** APPROVED vehicle photoreal art and **without** Batterie design approval, provided:

1. Generic thumbnails remain forced (`PENDING`).  
2. Batterie remains captioned **IN_REVIEW**.  
3. Screenshot gates stay honest: ImageRenderer ≠ full-app; `INTERNAL_BETA_SCREENSHOT_EVIDENCE=PARTIAL`.  
4. Critical Speichern/Export nav blocker remains fixed on this RC tip.

---

## Gate summary (return)

```
CRITICAL_LAYOUT_BLOCKERS=PASS_WITH_FIX
CRITICAL_NAV_BLOCKERS=PASS_WITH_FIX
NO_TEXT_CLIPPING=NOT_RUN
NO_LAYOUT_OVERLAP=NOT_RUN
ACTION_BAR_HEIGHT_BUDGET=PASS
NAVIGATION_4_ENTRY_PARITY=PASS
P0_REG_1_CLASSIC_SHELL=PASS
PENDING_VEHICLE_ASSETS=NON_BLOCKING_INTERNAL_TF
BATTERY_IN_REVIEW=NON_BLOCKING_INTERNAL_TF
INTERNAL_BETA_SCREENSHOT_EVIDENCE=PARTIAL
IMAGERENDERER_KEY_CHROME=RUN
XCUIAPPLICATION_FULL_APP_SCREENSHOTS=NOT_RUN
DEVICE_PIXEL_ACCEPTANCE=NOT_RUN
TESTFLIGHT_VISUAL_SIGN_OFF=NOT_RUN
COSMETIC_REDESIGN=FORBIDDEN_NOT_DONE
```

---

## References

- `docs/SCOOTERCHECK_DESIGN_COMPLETION_QA.md` — ImageRenderer method  
- `artifacts/ui-visual-validation/README.md` — artifact contract  
- `docs/SCOOTERCHECK_DESIGN_COMPLETION_QUALITY_GATES.json` — `REAL_IOS_SIMULATOR_SCREENSHOTS_CREATED=BLOCKED`  
- `design/ui-5.0/DESIGN_APPROVALS.md` — Batterie IN_REVIEW  
- `ios/ScooterCheck/ScooterCheck/ScooterThumbnail.swift` — PENDING → generic  
- `docs/release/SCOOTERCHECK_PR_DEPENDENCY_AUDIT.md` — RC ancestry  

**Explicitly not done here:** App Store visual acceptance, landscape matrix, VoiceOver full pass, merge to `main`, ASC upload.
