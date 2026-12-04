# ScooterCheck 5.0 Design — BLE Safety Regression Gate

**Role:** Bluetooth Specialist  
**Branch:** `cursor/ui50-approved-design-b100`  
**Audit base:** UI 5.0 visual commits (`1972e8d` tokens/chrome → `49e1f40` settings/thumbnails)  
**Constraint:** Prove regressions only; no feature expansion.  
**Verdict:** **PASS — no BLE safety regressions found**

---

## Scope

Confirm UI 5.0 visual work did **not** break:

1. `BleWriteGate` default-deny; no new writes from Vehicle chrome  
2. `AppNavigationCoordinator` intentional vs unexpected disconnect vs `design/ui-5.0/NAVIGATION.md`  
3. P0-REG-1 `suppressVehicleHost` classic Prüfung path  
4. LiveTelemetry injection / stale marking still wired from `ContentView`

---

## Executive result

| Check | Status | Notes |
|-------|--------|-------|
| BleWriteGate default-deny | **PASS** | Gate unchanged; Vehicle chrome has zero write/authorize call sites |
| Intentional vs unexpected disconnect | **PASS** | Matches NAVIGATION.md; ContentView wiring intact |
| P0-REG-1 `suppressVehicleHost` | **PASS** | Pin/resume/menu paths + tests intact |
| LiveTelemetry inject / stale | **PASS** | Host injection + `markLive` / unexpected stale still from ContentView |
| **Code fixes required** | **NONE** | Visual-only diffs; BLE/session cores untouched |

**UI 5.0 files that changed vs BLE cores (since P0-REG-1 `a75ec07`):**

| Path | UI 5.0 visual delta | BLE safety impact |
|------|---------------------|-------------------|
| `ContentView.swift` | Home landing / Prüfen header chrome only (`68d9dd0`) | None — sync/suppress/disconnect blocks unchanged |
| `VehicleModeViews.swift` | Matte headers/cards (`1972e8d`) | None — still read-only; stale caption retained |
| `AdaptiveTabBar.swift` | Matte tab styling (`1972e8d`) | None — selection binding only |
| `SettingsView.swift` / `ScooterThumbnail.swift` | Settings groups / PENDING art (`49e1f40`) | None |
| `BleWriteGate.swift` | **0 lines** | Intact |
| `AppNavigationCoordinator.swift` | **0 lines** | Intact |
| `VehicleSessionState.swift` | **0 lines** | Intact |
| `VehicleChromeHost.swift` | **0 lines** | Intact |
| `LiveTelemetry.swift` / BleClient live poll | **0 lines** | Intact |

---

## 1. BleWriteGate — default-deny; no Vehicle chrome writes

### Gate (PASS)

`ios/ScooterCheck/ScooterCheck/Ninebot/BleWriteGate.swift`:

- `allowVehicleManipulation` hard-`false` (`:32–33`)
- Allowlist only: `enc2Auth`, `identifyFind`, `capabilityAlert`, `capabilityNordicLed` (`:38–44`)
- `vehicleManipulation` / `unknown` always denied (`:42–43`)
- `authorize` ≡ `isAllowed` (`:47–49`)

Regression suites still assert the closed allowlist:

- `BleWriteGateTests` — deny manipulation/unknown; allowlist positives  
- `WriteDisableRegressionTests.testBleWriteGateAllowlistIsClosed` (`:39–48`)  
- `ScooterCheck5VehicleIntelligenceTests.testRecorderDoesNotAuthorizeVehicleWrites` (`:225–227`)

### Vehicle chrome write surface (PASS — empty)

Ripgrep over `VehicleIntelligence/*` for `BleWriteGate`, `authorize(`, `writeValue`, `writeU16`, `writeBytes`, `Nb.write`: **no matches** (only unrelated `authorizedReferenceReadout` enum case in `FactoryIntelligence.swift:8`).

`VehicleChromeHost` / `VehicleModeViews` / `AdaptiveTabBar` remain display + navigation callbacks only — no BLE client, no characteristic writes. UI 5.0 restyle (`1972e8d`) swapped banners/cards/fonts; did not add write controls.

Authorize call sites remain outside Vehicle chrome (`BleClient` Enc2/identify, `BLECapabilityService` alert/LED) and still gate through `BleWriteGate.authorize`.

---

## 2. Intentional vs unexpected disconnect ↔ NAVIGATION.md

### Spec (`design/ui-5.0/NAVIGATION.md`)

> Bei Verbindungsverlust letzte Werte als veraltet markieren, Sitzung erhalten; bewusstes Trennen beendet Sitzung und führt in allgemeinen Modus zurück.

### Coordinator (`AppNavigationCoordinator.swift`)

| Path | Behavior | Lines |
|------|----------|-------|
| `intentionalDisconnect()` | → general chrome; restore `previousGeneralTab`; clear peripheral/serial; **clear** stale/interrupt; clear `suppressVehicleHost` | `:64–75` |
| `handleUnexpectedDisconnect()` | **guard** vehicle chrome; set `valuesMarkedStale = true`; `interruptState = .interrupted`; keep vehicle session | `:77–83` |
| `markLive()` | Clear stale/interrupt while still vehicle | `:90–95` |

Tests:

- `testIntentionalDisconnectRestoresPreviousGeneralTab` — chrome → general, not stale (`ScooterCheck5VehicleIntelligenceTests.swift:250–258`)  
- `testUnexpectedDisconnectKeepsVehicleChromeMarksInterruptedAndStale` (`:262–268`)

### ContentView wiring (PASS)

| Call site | Role | Lines |
|-----------|------|-------|
| `ui50IntentionalDisconnect` flag | Distinguishes user leave vs drop before `ble.disconnect()` | `:15–16` |
| Side-menu **Trennen** | `performIntentionalDisconnect(navigateHome: true)` | `:2315`, `:2432–2447` |
| `syncUi50SessionFromBle` | `.done` → enter/markLive; `.idle/.failed/.scanning` → intentional **or** `handleUnexpectedDisconnect` | `:187–188`, `:2449–2483` |
| Find / Pedelec while connected | Sets flag + `intentionalDisconnect()` then `ble.disconnect()` | `:2536–2564` |

Matches NAVIGATION.md: unexpected drop keeps vehicle context + marks stale; conscious Trennen ends session → general mode.

**Note (pre-existing, not UI 5.0):** `handleDeepLink` (`:542–564`) calls `ble.disconnect()` without the intentional flag. Unchanged by visual commits; out of scope for this gate (no proven UI 5.0 regression).

---

## 3. P0-REG-1 — `suppressVehicleHost` classic Prüfung path

### Model

- `VehicleSessionState.suppressVehicleHost` (`:86–88`)  
- `presentsVehicleHost` ⇔ `chromeMode == .vehicle && !suppressVehicleHost` (`:92`)

### Coordinator APIs (`AppNavigationCoordinator.swift`)

| API | Effect | Lines |
|-----|--------|-------|
| `openClassicShellWhileConnected()` | Pin classic shell; keep vehicle session / BLE | `:51–55` |
| `resumeVehicleHost(tab:)` | Clear pin; select tab | `:57–62` |
| `selectVehicle(_:)` | Any vehicle tab clears pin | `:25–29` |

### ContentView classic Prüfung path (PASS)

| Surface | Behavior | Lines |
|---------|----------|-------|
| Root host vs classic | `presentsVehicleHost` → `VehicleChromeHost`; else classic `rootScreenLayer` | `:298–314` |
| Bottom chrome while pinned | Vehicle tab bar; tab set → `resumeVehicleHost` (return Live **without** disconnect) | `:341–349` |
| Analyse → Prüfbericht | `openClassicResultFromVehicleMode` → `openClassicShellWhileConnected` + `.result` | `:2486–2494` |
| Analyse → Untersuchungs-Hub | `openClassicInvestigateFromVehicleMode` | `:2496–2498` |
| Side menu Prüfen / Akten / Ergebnis | Opens classic shell while vehicle chrome | `:2507–2532` |
| Analyse UI callbacks | `VehicleAnalysePlaceholderView` → `onOpenResult` / `onOpenInvestigate` (“Bleibt verbunden”) | `VehicleModeViews.swift:371–384`; wired in `VehicleChromeHost.swift:60–65`, `ContentView.swift:308–309` |

Tests unchanged: `testClassicShellPinKeepsVehicleSessionButHidesHost`, `testResumeVehicleHostClearsClassicPin`, `testSelectVehicleClearsClassicPin` (`ScooterCheck5VehicleIntelligenceTests.swift:341–375`).

UI 5.0 Analyse restyle kept the same callbacks; did not introduce disconnect on Prüfbericht open.

---

## 4. LiveTelemetry injection / stale marking from ContentView

### Injection into Vehicle chrome (PASS)

`ContentView.rootChrome` (`:298–310`):

```swift
VehicleChromeHost(
    …
    telemetry: ble.liveTelemetry,
    isLiveTelemetryActive: ble.isLiveTelemetryActive,
    …
)
```

Host passes snapshot into Live dashboard and combines live flag with nav stale (`VehicleChromeHost.swift:44–48`):

- `isLive: isLiveTelemetryActive && !navigation.valuesMarkedStale`  
- `isStale: navigation.valuesMarkedStale`  

UI 5.0 Live view still shows **“Telemetrie veraltet”** when `isStale` (`VehicleModeViews.swift:18–21`).

Classic result overview still injects the live card when active/has values (`ContentView.swift:891–892`, card `:1206`).

### Stale / live marking from ContentView (PASS)

| Trigger | Action | Lines |
|---------|--------|-------|
| `onChange(of: ble.liveTelemetry)` | If vehicle chrome + live active + `hasAnyValue` → `ui50Nav.markLive()`; optional `telemetryRecorder.ingest` | `:190–197` |
| BLE phase `.done` + connected | `markLive()` or `enterVehicleMode(...)`; start recorder; ingest if values | `:2452–2468` |
| BLE phase idle/failed/scanning (unexpected) | `telemetryRecorder.markConnectionGap()` + `handleUnexpectedDisconnect()` | `:2477–2479` |

No UI 5.0 commit altered these blocks (`git diff a75ec07..HEAD` on ContentView BLE keywords: empty).

---

## Diff evidence (visual vs BLE)

Commands used:

```text
git diff a75ec07..HEAD --stat -- \
  ContentView.swift VehicleIntelligence/ Ninebot/BleWriteGate.swift
# → ContentView (home chrome), AdaptiveTabBar, VehicleModeViews only
# → BleWriteGate / AppNavigationCoordinator / VehicleSessionState / VehicleChromeHost: 0

rg 'BleWriteGate|writeValue|writeU16|authorize\(' VehicleIntelligence/
# → no write/authorize hits
```

UI 5.0 visual commits reviewed: `1972e8d`, `68d9dd0`, `49e1f40` (+ docs/FAQ-only siblings). None touch write gate, Enc2, dump, or disconnect classifiers.

---

## Fixes applied

**None.** No proven BLE safety regression from UI 5.0 visual work.

---

## Sign-off

| Item | Value |
|------|-------|
| Gate | ScooterCheck 5.0 Design BLE Regression |
| Result | **PASS** |
| Fixes | 0 |
| Audit tip at write time | `49e1f40781003291fd65a167f921c5717536d8c3` |
