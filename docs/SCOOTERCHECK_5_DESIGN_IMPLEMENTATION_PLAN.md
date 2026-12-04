# ScooterCheck 5.0 — Design Implementation Plan

**Status:** Ready for ios-developer / ui-ux implementation (docs only)  
**Date:** 2026-12-04  
**Branch:** `cursor/ui50-approved-design-b100`  
**Design package:** `design/ui-5.0/` (ingested; `DESIGN_APPROVALS.md` Stand 04.12.2026)  
**Owner:** project-manager  

---

## 0. Binding dependency — PR #151

| Item | Value |
|------|-------|
| **PR** | [#151](https://github.com/basti9010/scootercheck/pull/151) — *feat(ios): ScooterCheck 5.0 — Universal Vehicle Intelligence (scaffold)* |
| **Head SHA (design basis)** | `7da08e8f2cf6df16e836f256f7252d839a53b8f7` |
| **What #151 provides** | Adaptive General/Vehicle chrome, `VehicleIntelligence/*`, capability + data-quality models, live/battery/identity/expert scaffolds, `DesignPendingBanner`, Theme token extensions (`Theme.Radius.medium`), P0-REG-1 (`suppressVehicleHost`) |
| **Rule** | **Do not re-scaffold UVI.** Implement APPROVED visuals **on top of** #151. Land visual work on a branch that includes #151 tip (or rebase onto it). No second BLE stack, no second design library. |

Visual redesign was previously **WAITING** (`APPROVED=0`). Design package now unlocks APPROVED modules below. Final merge / TestFlight / production still require separate Owner gate (`ACCEPTANCE.md`).

---

## 1. Global constraints (all modules)

| Constraint | Implementation rule |
|------------|---------------------|
| Tokens | Extend existing names in `Theme.swift` from `design/ui-5.0/design-tokens.json`; do not invent a parallel palette. Keep dark `#12161C` / accent `#6BDBC2`. |
| Components | Extend `ScootDesign.swift` (`ScootPageHeader`, lists, cards, wordmark). Matte surfaces; no neon, glow, glass, underglow, large title icons. |
| Typography / a11y | SF Pro + Dynamic Type; 44 pt min hit target; long IDs wrap; Safe Areas; Reduce Motion via existing `Theme.Motion` / `scootPageAnimation`. |
| Layout density | Max **two** regular metric cards side-by-side; collapse to one column at large Dynamic Type. |
| Data honesty | Missing ≠ 0; SoH only when reading exists; mockup numbers are fictional — never ship as live values. |
| Safety | Read-only; preserve `BleWriteGate` default-deny; no write/tuning/flash UI. |
| **Vehicle images** | All motifs in `vehicle-assets.json` are **PENDING**. Until assets are APPROVED and landed, **use only** `scooter_generic` (`ScooterThumbnailAsset.generic`). Do not wire family-specific assets for 5.0 chrome, Home recents, Akten rows, or Live vehicle cards. |
| **Battery** | Module status **IN_REVIEW**. Apply **style tokens only** to existing scaffold; **do not invent** a final battery layout, cell diagram chrome, or new composition. |

Remove / retire `DesignPendingBanner` only on surfaces that have an APPROVED visual pass implemented and QA’d; keep it on Battery until APPROVED.

---

## 2. Priority file list (implement in this order)

Paths relative to `ios/ScooterCheck/ScooterCheck/`.

### P0 — Foundation (blocks every screen)

1. `Theme.swift` — map `design-tokens.json` → existing Theme color/space/radius/type tokens; keep names stable.
2. `ScootDesign.swift` — `ScootPageHeader` / wordmark / shared list+card chrome per Designsystem + Settings final reference.
3. `VehicleIntelligence/AdaptiveTabBar.swift` — replace scaffold look with APPROVED tab chrome (General + Vehicle); retire banner when chrome matches.
4. `VehicleIntelligence/VehicleChromeHost.swift` — single header + tab host shell.
5. `VehicleIntelligence/AppNavigationCoordinator.swift` + `VehicleSessionState.swift` — IA labels/behavior only (Home\|Finden\|Prüfen\|Akten\|Mehr / Live\|Gerät\|Daten\|Analyse\|Details); no Admin/Fahrten tab renames.
6. `ContentView.swift` — wire General/Vehicle chrome, Home landing, session interrupt/stale marking, intentional disconnect → general mode; preserve P0-REG-1 classic Prüfung path.

### P1 — APPROVED product surfaces

7. `ContentView.swift` (Home surface) + `Auslesen/AuslesenDeviceViews.swift` — connect CTA, last vehicles (**`scooter_generic` only**), last investigations, quick actions; no full model catalog on Home.
8. `FAQView.swift` + `FAQContent.swift` — Mehr → FAQ; collapsed-by-default; manufacturer/model groups; real capability scope only.
9. `ScooterFindHubView.swift` (+ `BLEWatchRadarUI.swift`, `RadarMap/RadarMapView.swift`, `BLESearchScreen.swift` / `BLESearchARView.swift`, `ScooterFinderView.swift`) — Find hub + children; General **Finden** active.
10. `SettingsView.swift` (+ `Auth/AdminViews.swift`, `Auth/AdminUserEditView.swift`, `PrivacyView.swift`) — Settings/Admin final dual mockup is authoritative; grouped compact lists; Admin only when authorized.
11. `VehicleIntelligence/VehicleModeViews.swift` — `VehicleLiveDashboardView`, `VehicleIdentityView`, Daten/Analyse placeholders → real surfaces; `DashboardConfigurationStore.swift` for local card presets.
12. `Integrity/ResultInvestigationViews.swift` + `Integrity/IntegrityResultChrome.swift` + `FirmwareForensics/FirmwareForensicsHubView.swift` (+ analysis/server diag views as needed) — Analyse / Firmware-Labor.
13. `VehicleIntelligence/ExpertInspectorStore.swift` + `VehicleExpertInspectorView` in `VehicleModeViews.swift` — Details tab.
14. `History/ProtocolHistoryOverviewView.swift` + `Investigation/InvestigationHubView.swift` / `InvestigationDetailView.swift` — Akten; **`scooter_generic`** for row imagery until PENDING clears.

### P2 — IN_REVIEW / deferred

15. `VehicleIntelligence/BatteryIntelligence.swift` + `VehicleBatteryView` in `VehicleModeViews.swift` — **style-only** token pass; no new layout invention.
16. `ScooterThumbnail.swift` — force display path to `scooter_generic` for UI 5.0 surfaces until `vehicle-assets.json` entries leave PENDING (keep existing catalog code; do not claim new model art).

---

## 3. Module → Swift file map

### 3.1 Designsystem — APPROVED

| Spec | Primary files to change | Notes |
|------|-------------------------|-------|
| `00-design-system/` | `Theme.swift`, `ScootDesign.swift` | Central tokens + `ScootPageHeader`; wordmark left, title below, no large title icon. Cross-cut every screen. |

**Owner:** ios-developer (+ ui-ux-designer for token/visual QA).

---

### 3.2 Startseite und FAQ — APPROVED

| Spec | Primary files | Supporting |
|------|---------------|------------|
| `01-home/` | `ContentView.swift` (Home / general `.home` landing), `ScootDesign.swift` (shared cards/header) | `Auslesen/AuslesenDeviceViews.swift`, `Investigation/InvestigationHubView.swift` (last investigations), `ScooterThumbnail.swift` → **`scooter_generic` only** |
| FAQ | `FAQView.swift`, `FAQContent.swift` | Entry from Mehr / Settings; catalog honesty (`VehicleApprovalCatalog.swift` / capability registry — content only, no fake coverage) |

---

### 3.3 Navigation — APPROVED

| Spec | Primary files | Supporting |
|------|---------------|------------|
| `02-navigation/` | `VehicleIntelligence/AdaptiveTabBar.swift` (`GeneralChromeTabBar`, `VehicleChromeTabBar`), `VehicleIntelligence/AppNavigationCoordinator.swift`, `VehicleIntelligence/VehicleSessionState.swift`, `VehicleIntelligence/VehicleChromeHost.swift`, `ContentView.swift` | `ScootNavigation.swift` (pop/motion helpers only — not IA), `ScootEdgeBackGesture.swift`, `AppFeatureFlags.swift` (`ui50AdaptiveNavigation`) |

**Behavior contracts:** unexpected disconnect → mark values stale, keep session; intentional disconnect → end session → general mode; never rename tabs to Admin or Fahrten.

---

### 3.4 Live — APPROVED

| Spec | Primary files | Supporting |
|------|---------------|------------|
| `03-live-dashboard/` | `VehicleIntelligence/VehicleModeViews.swift` (`VehicleLiveDashboardView`), `VehicleIntelligence/DashboardConfigurationStore.swift` | `Ninebot/LiveTelemetry.swift`, `ContentView.swift` (telemetry injection / stale), `ScooterThumbnail.swift` → **`scooter_generic`**, `VehicleCapabilityRegistry.swift` / `DiagnosticQuality.swift` for missing-value display |

Compact vehicle card, side profile facing right, model + optional name, connection status, speedo, available metrics only. Local dashboard presets; no vehicle control.

---

### 3.5 Gerät — APPROVED

| Spec | Primary files | Supporting |
|------|---------------|------------|
| `04-device/` | `VehicleIntelligence/VehicleModeViews.swift` (`VehicleIdentityView`) | `VehicleCapabilityRegistry.swift`, dump/profile sources already on session; thumbnail → **`scooter_generic`**. Copyable IDs, wrap long values; version ≠ stock proof (`FactoryIntelligence.swift` for reference hits only). |

---

### 3.6 Batterie — IN_REVIEW (style only)

| Spec | Primary files | Hard limit |
|------|---------------|------------|
| `05-battery/` | `VehicleIntelligence/BatteryIntelligence.swift`, `VehicleModeViews.swift` (`VehicleBatteryView`) | **Style tokens / typography / matte surfaces only.** Do **not** invent final cell-diagram layout, gauge composition, or new section structure. Keep `DesignPendingBanner` (or equivalent) until status → APPROVED. SoH remains “nicht verfügbar” unless reading quality supports it. |

Supporting data already in `Integrity/Analyzer` battery facts / `IntegrityReading` — no new invented SoH.

---

### 3.7 Daten und Fahrten — APPROVED

| Spec | Primary files | Supporting |
|------|---------------|------------|
| `06-telemetry/` | `VehicleModeViews.swift` (`VehicleDatenPlaceholderView` → real Daten hub), `VehicleIntelligence/TelemetryRecorder.swift` | Extended dump UI: `Integrity/ResultInvestigationViews.swift`; battery subsection links to Battery view (style-only). Separate vehicle-cumulative vs app-recorded vs authorized import. No GPS track without consent + real recording. |

---

### 3.8 Analyse und Firmware-Labor — APPROVED

| Spec | Primary files | Supporting |
|------|---------------|------------|
| `07-forensics/` | `VehicleModeViews.swift` (`VehicleAnalysePlaceholderView` → Analyse), `Integrity/ResultInvestigationViews.swift`, `Integrity/IntegrityResultChrome.swift`, `FirmwareForensics/FirmwareForensicsHubView.swift` | `FirmwareForensicsAnalysisView.swift`, `FirmwareServerDiagnosticsView.swift`, `FirmwareZipInspectorView.swift`, `Investigation/*` export/PDF as needed. Neutral uncertain findings; no activation/tuning/flash UI. |

---

### 3.9 Details — APPROVED

| Spec | Primary files | Supporting |
|------|---------------|------------|
| `08-expert/` | `VehicleIntelligence/ExpertInspectorStore.swift`, `VehicleModeViews.swift` (`VehicleExpertInspectorView`) | `FactoryIntelligence.swift` for reference compare; searchable values with provenance/unit/freshness via `DiagnosticQuality.swift`. No free commands, keys, or writes. |

---

### 3.10 Finden — APPROVED

| Spec | Primary files | Supporting |
|------|---------------|------------|
| `09-discovery/` | `ScooterFindHubView.swift` | `BLEWatchRadarUI.swift`, `RadarMap/RadarMapView.swift`, `BLESearchScreen.swift`, `BLESearchARView.swift`, `ScooterFinderView.swift`, `BLEMultiDeviceScreen.swift`. General tab **Finden** selected while here. RSSI ≠ distance/direction; no manipulation verdict from ads alone. |

---

### 3.11 Akten — APPROVED

| Spec | Primary files | Supporting |
|------|---------------|------------|
| `10-history/` | `History/ProtocolHistoryOverviewView.swift` | `Investigation/InvestigationHubView.swift`, `InvestigationDetailView.swift`, `Integrity/ProtocolHistoryStore.swift`, `Investigation/InvestigationStore.swift`. Row imagery → **`scooter_generic`**. Keep role/access gates. |

---

### 3.12 Einstellungen und Administration — APPROVED

| Spec | Primary files | Supporting |
|------|---------------|------------|
| `11-settings/` | `SettingsView.swift` | `Auth/AdminViews.swift`, `Auth/AdminUserEditView.swift`, `Auth/ChangePasswordView.swift`, `Auth/AuthGateView.swift`, `PrivacyView.swift`, `AppSettings.swift`. **Latest Settings/Admin mockup wins** over older screens. Grouped compact lists; FAQ + About reachable; Admin under Mehr only when permitted. Preserve existing functions. |

---

## 4. Explicitly out of scope until unlocked

| Item | Status | Action now |
|------|--------|------------|
| Per-model vehicle art (`vehicle-assets.json`, 25 motifs) | **PENDING** | Display **`scooter_generic` only** on all new/redesigned surfaces |
| Battery final layout | **IN_REVIEW** | Style-only; no layout invention |
| Merge to main / TestFlight / prod | Blocked | Owner + `ACCEPTANCE.md` checklist |
| Second design system / second BLE client | Forbidden | Reuse Theme/ScootDesign + single `BleClient` |

---

## 5. Suggested work packages (owners)

| WP | Modules | Agent | Deliverable |
|----|---------|-------|-------------|
| WP-D0 | Designsystem + Navigation chrome | ios-developer | Tokens + AdaptiveTabBar + VehicleChromeHost without banners on APPROVED chrome |
| WP-D1 | Home, FAQ, Mehr/Settings, Find hub | ios-developer | General-mode surfaces match APPROVED specs |
| WP-D2 | Live, Gerät, Daten, Analyse, Details | ios-developer | Vehicle tabs use APPROVED layouts; data quality preserved |
| WP-D3 | Akten | ios-developer | Archive list chrome + `scooter_generic` |
| WP-D4 | Battery | ios-developer | Token/style pass only; leave IN_REVIEW banner |
| WP-QA | All APPROVED | qa-security | Simulator screenshots vs `design/ui-5.0/screens/`; regression + a11y; no write-path regressions |

Parallelize WP-D1 and WP-D2 after WP-D0 lands on the same feature branch.

---

## 6. Acceptance pointers

Follow `design/ui-5.0/ACCEPTANCE.md` and module `specification.md` files. Specs and tokens beat mockup image artifacts. Compare screenshots to `design/ui-5.0/screens/` (Settings/Admin final image is authoritative for Mehr). Document any intentional deviation; do not auto-merge.

---

## 7. Traceability

| Source | Role |
|--------|------|
| `design/ui-5.0/DESIGN_MASTER_SPEC.md` | Cross-cutting rules |
| `design/ui-5.0/DESIGN_APPROVALS.md` | Module gate status |
| `design/ui-5.0/design-tokens.json` | Token input for `Theme.swift` |
| `design/ui-5.0/vehicle-assets.json` | PENDING → fallback `scooter_generic` |
| PR #151 @ `7da08e8` | Technical scaffold dependency |
| `docs/SCOOTERCHECK_5_UI_NAV_CONSTRAINTS.md` | Prior IA constraints (APPROVED count now updated by design package) |
