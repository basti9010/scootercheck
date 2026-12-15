# ScooterCheck 5.0 — iOS Feature Inventory (Phase A/C Prep)

**Branch baseline:** `cursor/hetzner-deploy-cd-c12-b100`  
**Inventory branch:** `cursor/scootercheck-5-ios-inventory-04c2`  
**Scope:** Read-only investigation. No code changes in this doc’s source snapshot.  
**Role brief:** `.cursor/agents/ios-developer.md`

---

## Executive summary

| Item | Finding |
|------|---------|
| **ContentView LOC** | **~2 293** (`ios/ScooterCheck/ScooterCheck/ContentView.swift`) |
| **Nav model today** | Side-drawer + private `AppScreen` enum; **no** `TabView`. Two primary menu rows + Settings/FAQ secondary. |
| **Proposed General tabs** | Home \| Finden \| Prüfen \| Akten \| Mehr — **not implemented**; map onto existing screens below. |
| **Proposed Vehicle tabs** | Live \| Gerät \| Daten \| Analyse \| Details — **not implemented**; live/result surfaces exist as cards + M3 nav links. |
| **Routers / Coordinators** | **None** named `AppNavigationCoordinator` / `VehicleSessionCoordinator`. Navigation is inline in `ContentView`. |
| **BLE ownership** | Single `@StateObject BleClient` in `ContentView`; Watch/Radar attach to it; `BLECentralCoordinator` leases only. |

---

## 1. ContentView — size, responsibilities, modularization

### Size & ownership

- **Path:** `ios/ScooterCheck/ScooterCheck/ContentView.swift` (~**2 293** LOC)
- **Owns:** root chrome (header, drawer, bottom bar), `AppScreen` routing, Auslesen orchestration (scan → profile confirm → connect → analyze → subject → result), Vergleichstest (unlock rescan + power-cycle), Investigation hub entry wiring, history open/restore, deep links, share sheet binding, live-telemetry card UI.
- **Does not own:** Find subpages (hub-local), Protocol history list UI (extracted), Result M3 subpages (extracted), FAQ/Settings/Firmware hub (sheets), Investigation detail/export (covers).

### `AppScreen` (private, inside ContentView)

| Case | Surface | Notes |
|------|---------|-------|
| `.home` | Start landing / scan / device list / connecting | Default; owns Auslesen CTA bottom bar |
| `.result` | Nested `NavigationStack` + `ResultOverviewView` | Header shows ✕ → overview; no drawer hamburger |
| `.overview` | `ProtocolHistoryOverviewView` | “Gespeicherte Analysen” / Prüfungen archive |
| `.find` | `ScooterFindHubView` + `findDestination` | Disconnects active scooter connection on enter |
| `.pedelec` | `PedelecEvaluationView` | Feature-flag gated |
| `.investigate` | `InvestigationHubView` | Primary menu target “E-Scooter-Analyse” |

### Existing modularization (P1-2)

Source plan: `docs/P1_CONTENTVIEW_MODULARIZATION.md`

| Extraction | Path | Status |
|------------|------|--------|
| Device cards / BLE detail leaf views | `Auslesen/AuslesenDeviceViews.swift` (~318 LOC) | **DONE** |
| Result chrome (`FactRow`, `ScoreRing`) | `Integrity/IntegrityResultChrome.swift` | **DONE** |
| Result M3 levels | `Integrity/ResultInvestigationViews.swift` (~717 LOC) | **DONE** (UX 3.1) |
| Protocol history overview | `History/ProtocolHistoryOverviewView.swift` (~499 LOC) | **DONE** (file extracted; still driven by ContentView state) |
| Side menu shell | still in ContentView | **BACKLOG** |
| Home/scan surface | still in ContentView | **BACKLOG** |
| Result + subject orchestration | still in ContentView | **BACKLOG** |
| Vergleichstest coordinator | still in ContentView | **BACKLOG** |

**Routers:** none. Routing is `screen: AppScreen` + sheet/cover flags + `navigateFromMenu(to:)`. Type-checker split: `body` → `rootChromeWithModals` → `rootWithPrimarySheets` → `rootChrome` → `rootScreenLayer`.

---

## 2. Navigation model (`ScootNavigation.swift` vs proposed 5.0 tabs)

### What `ScootNavigation.swift` actually is (~61 LOC)

**Not** an IA / tab model. It provides:

- `NavigationInteractivePopEnabler` — restores edge-swipe back when system nav bar is hidden
- `View.scootInteractivePopGesture()`
- `View.scootPageAnimation(reduceMotion:value:)` (uses `Theme.Motion`)

Related chrome helpers live in `ScootDesign.swift` / `Theme.swift` (drawer width, header height, edge-open bridge).

### Current IA (Navigation 4.0)

| Layer | Mechanism | Entries |
|-------|-----------|---------|
| Primary | Side drawer (`sideMenuPanel`) | **E-Scooter-Analyse** → `.investigate`; **E-Scooter finden** → `.find` |
| Secondary | Same drawer | Wissensbasis (FAQ sheet), Einstellungen (Settings sheet) |
| Nested Find | `ScooterFindDestination` | `.hub` \| `.radar` \| `.radarMap` \| `.watch` \| `.signalFinder` |
| Result | Nested `NavigationStack` | Overview → Befunde / Erweiterte Daten |
| Deep links | `BLEDeepLink` | watch / radar / find → forces `.find` |

**No `TabView` anywhere** in the iOS target.

Contract tests: `Navigation40AdminDiagnosticsTests` assert exactly two primary menu areas and Settings hosting Privacy/Admin/Account (no Admin/Privacy/Logout in the drawer).

### Mapping: proposed General tabs → current

| Proposed General | Closest current surface | Gap |
|------------------|-------------------------|-----|
| **Home** | `.home` start landing + Auslesen from Investigation hub | Today “Analyse” hub is primary menu; Home is often reached via hub “auslesen” |
| **Finden** | `.find` + Find hub | Direct 1:1 |
| **Prüfen** | `.investigate` + `.home` Auslesen + `.result` | Split across hub / scan / result; no single “Prüfen” tab |
| **Akten** | `.overview` (`ProtocolHistoryOverviewView`) + Investigation records | History + InvestigationStore dual persistence; “Akten” not a first-class tab |
| **Mehr** | Settings sheet + FAQ sheet | Drawer secondary / Settings embeds Privacy & Admin |

### Mapping: proposed Vehicle tabs → current (post-connect / result)

| Proposed Vehicle | Closest current surface | Gap |
|------------------|-------------------------|-----|
| **Live** | `liveTelemetryCard` slotted into `ResultOverviewView` | Card only; no dedicated Live tab/dashboard/graphs |
| **Gerät** | Device card / profile confirm / identification block | No vehicle shell; identity scattered |
| **Daten** | M3 “Erweiterte technische Daten” (`ResultExtendedHubView`) | Nested push, not tab |
| **Analyse** | Verdict / findings / IntegrityAnalyzer facts | M3 Ebene 1–2 |
| **Details** | Subject card, raw registers, photos | Mixed into result / extended hub |

---

## Inventory table

Columns: **Feature | Path | Families | UI | Tests | Limitations | Quality**

| Feature | Path | Families | UI | Tests | Limitations | Quality |
|---------|------|----------|----|-------|-------------|---------|
| ContentView shell / `AppScreen` | `ContentView.swift` | All (orchestrates) | Root chrome, drawer, bottom bars, sheets | `Navigation40AdminDiagnosticsTests`, `NavigationRescueTests`, `IntegrationAuthRegressionGateTests` (source contracts) | ~2.3k LOC god-shell; no coordinator; comparison + subject + hub wiring co-located | Solid UX contracts via string tests; hard to evolve IA without extraction |
| ScootNavigation (pop / page motion) | `ScootNavigation.swift` | n/a | Gesture helpers only | Indirect via Find edge-back | Name suggests IA; is not a nav model | Small, clear, reusable |
| Side drawer menu | `ContentView.swift` (`sideMenuPanel`, edge bridge in `ScootDesign`) | n/a | 2 primary + 2 secondary | `Navigation40*`, UX redesign tests | No TabBar; Find subpages disable edge-open | Stable Navigation 4.0 contract |
| Find hub destinations | `ScooterFindHubView.swift` | BLE scan consumers | Hub cards → Radar / Map / Watch / Signal | `BLEWatchRadarTests`, `RadarMapTests`, `BLESearch*`, `ScooterFinderMathTests` | Local destination state; disconnects scooter on enter Find | Good isolation from root stack |
| Investigation hub | `Investigation/InvestigationHubView.swift` | Scooter + FW + Combined | 3 function cards + saved analyses + resume | `NavigationRescueTests`, `InvestigationFlowLogicTests` | Creates store records then jumps to `.home` / FW sheet | Clear entry UX |
| Protocol history (“Akten” precursor) | `History/ProtocolHistoryOverviewView.swift`, `Integrity/ProtocolHistoryStore.swift` | All verified scooters | Active/Archive shelves, multi-select share/archive/delete | `ProtocolHistoryArchiveTests`, `ProtocolSubjectTests`, `ProtocolRawDumpPDFTests` | Separate from `InvestigationStore`; dual “akten” mental model | Mature persistence + share |
| Result M3 UI | `Integrity/ResultInvestigationViews.swift`, `IntegrityResultChrome.swift` | Dump families | Overview + findings + extended hub | `UXRedesign31M3Tests`, `UXRedesign32*`, `ProtocolReportV2Tests`, `CompactReportFactsTests` | Nested stack inside root; telemetry injected from ContentView | Strong structure for Vehicle **Analyse/Daten/Details** |
| LiveTelemetry snapshot | `Ninebot/LiveTelemetry.swift` (~61 LOC) | NB Enc2 G3 (+ DIS fallbacks in `apply`); Xiaomi via `XiaomiDiagnosticMap.applyLive` | `ContentView.liveTelemetryCard` → Result overview slot | `LiveTelemetryTests`, `ResultIntegrityP0Tests` (BMS temp), `ShuDeepReadoutTests` (G2 live fields) | G2/D live field IDs largely **not** handled in `LiveTelemetrySnapshot.apply` on this baseline (only G3/DIS ids); no graphs; poll stops on disconnect | Good DarknessBot KickScooter core; incomplete multi-family apply |
| Live telemetry polling | `Ninebot/BleClient.swift` (`startLiveTelemetryPolling`, Xiaomi/Navee variants) | Ninebot Enc2 (~1 s), Xiaomi/Navee (~1.2 s) | Drives `@Published liveTelemetry` / `isLiveTelemetryActive` | `LiveTelemetryTests` (field sets + apply), dump/seed paths untested as integration | Requires connected session + `phase == .done`; competes with scan for central | Correct ownership in BleClient — do not duplicate |
| BleClient (BLE session) | `Ninebot/BleClient.swift` (~2 676 LOC) | Ninebot / Xiaomi / Navee paths | Owned only by ContentView `@StateObject` | `Enc2SessionLifecycleTests`, `BleWriteGateTests`, `WriteDisableRegressionTests`, identify/capability suites | Monolith client; Find/Watch/Radar attach same instance | Single source of truth for connect/dump/live |
| BLECentralCoordinator | `BLEIdentity/BLECentralCoordinator.swift` (~80 LOC) | Lease owners: bleClient / gattDeep / capability | No UI | `BLECentralCoordinatorTests` | Lease only — not session/nav coordinator | Safe extension pattern for secondary centrals |
| AppSettings | `AppSettings.swift` (~183 LOC) | n/a | Bound in `SettingsView` | Indirect (settings source contracts in Navigation40) | Text scale, Auslesen defaults, Find audio/haptics, FW server URL/tokens/LLM | Clean singleton; Theme.textScale coupled |
| Theme tokens | `Theme.swift` (~473 LOC) | n/a | Global dark mint system | UX redesign consistency tests | Dark-only (`preferredColorScheme(.dark)`); some hard-coded fonts remain outside | Spec-aligned baseline |
| ScootDesign chrome/components | `ScootDesign.swift` (~867 LOC) | n/a | Wordmark, buttons, sonar, drawer edge bridge, action bar | UX redesign / visual tests | Large mixed chrome+hero file | Primary component library for 5.0 |
| ScooterThumbnail | `ScooterThumbnail.swift` (~92 LOC) | Mapped: ZT3, Max G2, Max G3; GT3→maxG3; others→generic | `ScooterDeviceCard` in Auslesen list | `ScooterThumbnailAssetTests` | Narrow asset map on this baseline (no F/E/D/Xiaomi dedicated assets yet) | Works for list thumbs; expand map for Vehicle **Gerät** |
| InvestigationStore | `Investigation/InvestigationStore.swift` (~596 LOC) | Readout + firmware refs | Hub / Detail / attach helpers | `InvestigationStoreTests`, quality/review/export/PDF suites | Parallel to ProtocolHistory; attach from ContentView still thin | Solid pack+index persistence |
| Investigation export | `InvestigationExportPackage.swift`, `InvestigationCombinedPDF.swift`, `InvestigationDetailView.swift` | Combined packs | Detail: Rohdaten / Untersuchungsbericht / Vollständig / single FW PDF | `InvestigationExportPackageTests`, `InvestigationCombinedPDFTests` | Export while detail open; share presentation fragile if sheet fails | Feature-complete for Phase C archives |
| Integrity export / share | `Integrity/ProtocolPDF.swift` (`shareIntegrityPack`), ContentView `showShare`, History multi-share | All profiles with result | Result overflow “Teilen”; History selection share | `ProtocolRawDumpPDFTests`, `PackIntegrityTests`, `ForensicReportV4Tests` | Share ≠ save; toast policy careful | Production path |
| Battery — live UI | `ContentView.liveTelemetryCard` metrics “Batterie”, “Batterie-Temp.” | Live poll families | Metric grid cells only | `LiveTelemetryTests` | No battery icon/gauge/SoC chrome; not a Battery screen | Adequate for Live tab seed |
| Battery — dump facts | `Integrity/Analyzer.buildBatteryFacts`, `IntegrityReading` fields, `FactCategory.battery` | Dump maps (G3/G2/D/DIS/Xiaomi) | Shown via FactRow in extended/findings paths | `ResultIntegrityP0Tests`, Compact/Protocol report tests | No dedicated Battery dashboard | Forensic-quality facts, not consumer battery UI |
| Settings / Mehr precursor | `SettingsView.swift` (~526 LOC) | n/a | Text size, Auslesen/Find defaults, FW server, Privacy, Admin, Account | `Navigation40AdminDiagnosticsTests` | Sheet from menu, not a tab | Correct place for **Mehr** contents |
| Pedelec path | `Pedelec/*`, ContentView `.pedelec` | Pedelec GATT | Separate screen + readout sheet | `PedelecEvaluationTests` | Feature-flag; menu entry not in primary drawer | Optional / gated |
| Universal diagnosis | `UniversalDiagnosis/*` | Unknown scooters | Sheet from device select | `UniversalDiagnosisTests` | Not a nav tab | Good escape hatch |

---

## 3. LiveTelemetry — fields, polling, consumers

### `LiveTelemetrySnapshot` fields

`updatedAt`, `speedKmh`, `batteryPercent`, `voltageV`, `currentA`, `powerW`, `remainKm`, `tripKm`, `tripMinutes`, `controllerTempC`, `batteryTempC`, `rawRegisterCount`, `hasAnyValue`.

`apply(spec:data:)` on this baseline handles **G3 + classic DIS** ids (speed/battery/voltage/current/power/range/trip/runtime/temps). Power derived from \|U·I\| when both present.

### Polling (in `BleClient`, not ContentView)

| Path | Interval | Trigger |
|------|----------|---------|
| Ninebot Enc2 | ~**1.0 s** loop; ~40 ms between registers | After dump success → `seedLiveTelemetryFromReading()` + `startLiveTelemetryPolling()` |
| Xiaomi / alternate | ~**1.2 s** | Parallel start helpers in BleClient |
| Specs | `DiagnosticMap.liveTelemetryFields(for:)` | G3/G2/D/DIS-specific sets |
| Stop | `stopLiveTelemetry()` | Disconnect / new scan / phase leave `.done` |

### UI consumers

1. **Only** `ContentView.liveTelemetryCard` — injected into `ResultOverviewView` via `telemetry:` when `ble.liveTelemetry.hasAnyValue || ble.isLiveTelemetryActive`.
2. FAQ documents parity (`FAQContent.swift`).
3. No Find/Radar/Home consumer.

Reference: `docs/DARKNESSBOT_PARITY.md`.

---

## 4. AppSettings / Theme / ScootDesign

| Module | Path | Role |
|--------|------|------|
| **AppSettings** | `AppSettings.swift` | `@MainActor` singleton: text size → `Theme.textScale`; Auslesen scooters-only/sort/hide-nameless; Find proximity audio/haptics defaults; firmware analysis server URL, API token, admin token, allowLLM |
| **Theme** | `Theme.swift` | Colors (bg `#12171C`, accent mint), typography scales, Space/Radius/Icon/Control/Motion/Chrome, verdict/fact colors, UIKit `Theme.UI`, shared chrome views (`PageTitle`, `FindSubpageHeader`, `ScootFunctionCard`, …) |
| **ScootDesign** | `ScootDesign.swift` | Brand wordmark + floating overlay, header bar, buttons (primary/secondary/outline/action), verdict badge, sonar/hero, copyright, menu edge-open UIKit bridge |

**5.0 note:** Keep tokens; do not introduce a second design system. Tab chrome should reuse `Theme.Chrome` / `Scoot*` buttons.

---

## 5. ScooterThumbnail usage

- **API:** `ScooterThumbnailAsset` (name resolution) + `ScooterModelThumbnail` (SwiftUI view).
- **Call site:** `Auslesen/AuslesenDeviceViews.swift` → `ScooterDeviceCard` only (plus G3 `1C…` serial prefix shortcut).
- **Baseline assets:** `scooter_generic`, `scooter_zt3pro`, `scooter_max_g2`, `scooter_max_g3` (GT3 mapped to maxG3).
- **Tests:** `ScooterThumbnailAssetTests`.
- **Gap for Vehicle Gerät:** unused on result/overview/investigation cards; family coverage incomplete vs newer branches.

---

## 6. InvestigationStore / history / export entry points

| Entry | Where | What |
|-------|-------|------|
| Create scooter-only / FW-only / combined | ContentView hub actions → `InvestigationStore.create` | Starts flow; FW opens `FirmwareForensicsHubView` sheet |
| Resume / open detail | Hub → fullScreenCover `InvestigationDetailView` | Append FW/scooter, export |
| Saved analyses shortcut | Hub → `navigateFromMenu(to: .overview)` | Protocol history, not Investigation index |
| Attach FW report | `FirmwareInvestigationAttach` / ContentView `attachFirmwareReportFromHub` | Opens detail on success |
| Investigation exports | Detail buttons → `InvestigationExportRunner.exportAndShare` | JSON/PDF/combined packages |
| Integrity pack share | Result overflow → `showShare` + `shareIntegrityPack` | PDF/raw pack while result open |
| History share/archive/delete | `ProtocolHistoryOverviewView` selection bar | Multi-id share items |
| Persist session | ContentView `persistSession` / `persistCurrentSession` | Writes `ProtocolHistoryStore` |

Dual store hazard for **Akten**: history sessions vs investigation records must be explicitly unified or labeled in 5.0 IA.

---

## 7. Safe extension points (no BLE client duplication)

### Recommended: `AppNavigationCoordinator`

**Place:** new type owned by `ContentView` (or thin `@StateObject`), **replacing** private `screen` / `findDestination` / menu progress / sheet flags over time.

Safe responsibilities:

- Map General tabs ↔ `AppScreen` / sheets
- `navigateFromMenu` / deep-link / disconnect-on-Find policy
- Drawer progress + edge-open enablement rules
- **Must accept** existing `BleClient` by reference — never construct a second one

Unsafe:

- Starting a second `CBCentralManager` / `BleClient`
- Owning dump/handshake (stays in BleClient)

### Recommended: `VehicleSessionCoordinator`

**Place:** extract Vergleichstest + result/session/subject/live presentation state from ContentView; observe the **same** `BleClient`.

Safe responsibilities:

- `CheckSession` / `IntegrityResult` / subject prompt
- Unlock-rescan + power-cycle phases
- When to show Live card vs stop telemetry (`ble.stopLiveTelemetry` only via BleClient API)
- Bridge to `InvestigationStore.attachReadout` / history persist

Unsafe:

- Parallel live-poll loops
- Competing connects while `BLECentralCoordinator.isBleClientExclusive`

### Existing coordinator to reuse

- `BLECentralCoordinator` — exclusive/secondary lease; Watch/Radar already `attach(ble:)`.
- Keep `BLEWatchService.shared` / `BLERadarService.shared` attached from the shell once.

### Extraction order (aligned with P1-2 backlog)

1. Side menu → feed `AppNavigationCoordinator`
2. Home/scan surface
3. Result + subject + live card → `VehicleSessionCoordinator`
4. Vergleichstest into VehicleSessionCoordinator
5. Only then introduce TabView chrome mapping General/Vehicle tabs

---

## 8. Battery UI (existing)

| Layer | Exists? | Where |
|-------|---------|-------|
| Live % / V / A / W / temp metrics | **Yes** | `liveTelemetryCard` |
| Dedicated battery screen / gauge | **No** | — |
| Dump facts (SoC, V, SOH, temp, alarms) | **Yes** | `Analyzer.buildBatteryFacts` → FactRows |
| BMS register maps | **Yes** | `DiagnosticMap` battery/live categories; Xiaomi ESC battery |
| Home/Find battery chip | **No** | — |

Phase A/C can promote live metrics into Vehicle **Live** and dump facts into **Daten** without new BLE reads.

---

## 9. Test coverage (navigation / telemetry relevant)

| Suite | Path | Relevance |
|-------|------|-----------|
| Navigation 4.0 contracts | `Navigation40AdminDiagnosticsTests.swift` | Menu labels, Settings hosting, Admin push |
| Navigation Rescue | `NavigationRescueTests.swift` | Admin gate + hub label contract |
| Live telemetry | `LiveTelemetryTests.swift` | Field sets, BMS temp decode, U·I→power |
| Thumbnails | `ScooterThumbnailAssetTests.swift` | Family/label → asset |
| Investigation store/export/PDF/flow/quality | `Investigation*Tests.swift` | Akten/export readiness |
| BLE central leases | `BLECentralCoordinatorTests.swift` | Safe multi-consumer BLE |
| UX redesign | `UXRedesign3*`, `UXRedesign31M3Tests`, `UXRedesign32*` | Result chrome / action bar |
| Auth/integration gate | `IntegrationAuthRegressionGateTests.swift` | ContentView/auth wiring |
| Result integrity / battery temp | `ResultIntegrityP0Tests.swift` | Battery temp provenance |
| History archive | `ProtocolHistoryArchiveTests.swift` | Akten precursor |

**Gaps:** no UI/unit tests for `AppScreen` transitions; no TabView tests (n/a); live poll loop itself not integration-tested; no coordinator tests (types absent).

---

## Top extension points (priority)

1. **`AppNavigationCoordinator`** — wrap `AppScreen` + `findDestination` + drawer/sheets; map future General tabs without new BLE clients.
2. **`VehicleSessionCoordinator`** — session/result/subject/Vergleichstest/live card; observe shared `BleClient`.
3. **Extract side menu + home scan** from ContentView (P1-2 steps 3–4) before TabView.
4. **Promote `liveTelemetryCard`** to Vehicle **Live** surface; keep polling inside BleClient.
5. **Unify Akten entry** — ProtocolHistory overview + InvestigationStore under one General **Akten** tab with clear subsections.
6. **Expand `ScooterThumbnailAsset`** for Vehicle **Gerät** identity chrome.
7. **Reuse `BLECentralCoordinator` + `attach(ble:)`** for any new Find/Live tools — never spawn parallel `BleClient`.

---

## Nav model summary (one screen)

```
TODAY:  Drawer[ Analyse→investigate | Finden→find ] + secondary[ FAQ | Settings ]
        AppScreen: home | result | overview | find | pedelec | investigate
        Find nested: hub → radar | radarMap | watch | signalFinder
        Result nested: overview → Befunde | Erweiterte Daten
        BLE: single BleClient in ContentView; live poll after dump → card on result

5.0 PROPOSED:
  General TabBar: Home | Finden | Prüfen | Akten | Mehr
  Vehicle TabBar (connected/session): Live | Gerät | Daten | Analyse | Details
  → Implement via coordinators over existing screens; do not duplicate BleClient.
```

---

## LOC reference (baseline)

| File | LOC (approx.) |
|------|----------------|
| `ContentView.swift` | **2 293** |
| `Ninebot/BleClient.swift` | 2 676 |
| `ScootDesign.swift` | 867 |
| `Investigation/InvestigationStore.swift` | 596 |
| `Theme.swift` | 473 |
| `AppSettings.swift` | 183 |
| `ScooterThumbnail.swift` | 92 |
| `ScootNavigation.swift` | 61 |
| `Ninebot/LiveTelemetry.swift` | 61 |
| `BLEIdentity/BLECentralCoordinator.swift` | 80 |
