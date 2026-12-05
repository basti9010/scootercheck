# ScooterCheck — Design Completion BLE Re-Verification

**Role:** Bluetooth Specialist  
**Branch:** `cursor/design-completion-visual-validation-b100`  
**Baseline:** `e6a3571` (`fix(tests): restore nav regression contracts for UI 5.0`) / default-deny gate  
**Tip audited:** `9a4de6e` (`feat(design): D1 manifest repair, D2 left wordmark, D8 Mehr icon`)  
**Constraint:** Re-verify after design-completion chrome; fix **only** proven regressions.  
**Verdict:** **PASS — no BLE safety regressions**

Companion prior gate: `docs/SCOOTERCHECK_5_DESIGN_BLE_REGRESSION.md` (UI 5.0 visual package, tip `49e1f40`).

---

## Scope

1. `BleWriteGate` unchanged vs `e6a3571` / default-deny  
2. `AppNavigationCoordinator` intentional vs unexpected disconnect  
3. P0-REG-1 `suppressVehicleHost`  
4. `GeneralTab.mehr` icon change does not break nav  
5. Live stale marking still wired  

---

## Executive result

| Check | Status | Evidence |
|-------|--------|----------|
| BleWriteGate vs e6a3571 / default-deny | **PASS** | Blob hash identical; allowlist closed; Vehicle chrome zero write sites |
| Intentional vs unexpected disconnect | **PASS** | Coordinator + ContentView wiring byte-identical to `e6a3571` |
| P0-REG-1 `suppressVehicleHost` | **PASS** | Model/APIs/ContentView classic pin paths + tests unchanged |
| GeneralTab.mehr icon (D8) | **PASS** | SF Symbol string only; `applyGeneralTab(.mehr)` → settings intact |
| Live stale marking | **PASS** | ContentView inject/`markLive`/unexpected stale + Live caption intact |
| **Code fixes required** | **NONE** | No proven regression |

---

## 1. BleWriteGate — unchanged vs e6a3571 / default-deny

### Blob identity (PASS)

```text
git rev-parse e6a3571:…/BleWriteGate.swift
# c2f653a8018754e4b405a01d161a48225c566d52
git rev-parse HEAD:…/BleWriteGate.swift
# c2f653a8018754e4b405a01d161a48225c566d52
git diff e6a3571 HEAD -- …/BleWriteGate.swift
# (empty)
```

Gate still:

- `allowVehicleManipulation` hard-`false`
- Allowlist only: `enc2Auth`, `identifyFind`, `capabilityAlert`, `capabilityNordicLed`
- `vehicleManipulation` / `unknown` always denied
- `authorize` ≡ `isAllowed`

Regression suites unchanged vs `e6a3571` (same blob hashes):

- `BleWriteGateTests`
- `WriteDisableRegressionTests.testBleWriteGateAllowlistIsClosed`
- `ScooterCheck5VehicleIntelligenceTests.testRecorderDoesNotAuthorizeVehicleWrites`

### Vehicle chrome write surface (PASS — empty)

```text
rg 'BleWriteGate|authorize\(|writeValue|writeU16|writeBytes|Nb\.write' \
  ios/ScooterCheck/ScooterCheck/VehicleIntelligence/
# → no matches
```

Design-completion tip (`9a4de6e`) does not touch `BleWriteGate`, `BleClient`, Enc2, or dump paths.

---

## 2. AppNavigationCoordinator — intentional vs unexpected disconnect

### Blob identity (PASS)

`AppNavigationCoordinator.swift` blob hash identical at `e6a3571` and `HEAD` (`0b7d3a56667f44b427c1a615512d91f29d08c0f5`).  
`ContentView.swift` blob hash identical (`5f70c6108cdee68aa5ffa5ddc8b15287b66ca5cd`).

### Spec (`design/ui-5.0/NAVIGATION.md`)

> Bei Verbindungsverlust letzte Werte als veraltet markieren, Sitzung erhalten; bewusstes Trennen beendet Sitzung und führt in allgemeinen Modus zurück.

| Path | Behavior |
|------|----------|
| `intentionalDisconnect()` | → general chrome; restore `previousGeneralTab`; clear peripheral/serial; clear stale/interrupt; clear `suppressVehicleHost` |
| `handleUnexpectedDisconnect()` | guard vehicle chrome; `valuesMarkedStale = true`; `interruptState = .interrupted`; keep vehicle session |
| `markLive()` | Clear stale/interrupt while still vehicle |

ContentView wiring (unchanged):

| Site | Role |
|------|------|
| `ui50IntentionalDisconnect` | Distinguishes user leave vs drop before `ble.disconnect()` |
| Side-menu Trennen | `performIntentionalDisconnect(navigateHome: true)` |
| `syncUi50SessionFromBle` | `.done` → enter/`markLive`; idle/failed/scanning → intentional **or** unexpected |
| Find / Pedelec while connected | intentional flag + `intentionalDisconnect()` then `ble.disconnect()` |

Tests intact: `testIntentionalDisconnectRestoresPreviousGeneralTab`, `testUnexpectedDisconnectKeepsVehicleChromeMarksInterruptedAndStale`.

---

## 3. P0-REG-1 — `suppressVehicleHost`

Model unchanged (`VehicleSessionState` except Mehr SF Symbol — §4):

- `suppressVehicleHost` still pins classic shell while `chromeMode == .vehicle`
- `presentsVehicleHost` ⇔ `chromeMode == .vehicle && !suppressVehicleHost`

Coordinator APIs unchanged: `openClassicShellWhileConnected`, `resumeVehicleHost`, `selectVehicle` clears pin.

ContentView classic Prüfung path unchanged (`presentsVehicleHost` host vs classic; bottom bar while pinned resumes Live without disconnect; Analyse → Prüfbericht / Untersuchungs-Hub / menu Prüfen·Akten·Ergebnis open classic shell while connected).

Tests intact: `testClassicShellPinKeepsVehicleSessionButHidesHost`, `testResumeVehicleHostClearsClassicPin`, `testSelectVehicleClearsClassicPin`.

---

## 4. GeneralTab.mehr icon (D8) — nav not broken

### Diff (only change touching VehicleIntelligence since `e6a3571`)

```diff
-        case .mehr: return "ellipsis.circle"
+        case .mehr: return "line.3.horizontal"
```

| Property | Status |
|----------|--------|
| Enum case / `rawValue` / `title` / `id` | Unchanged |
| `GeneralChromeTabBar` | Still `systemImage: { $0.systemImage }` — display only |
| `applyGeneralTab(.mehr)` | Still `setMenuOpen(false); showSettings = true` |
| Settings sheet | Still `.sheet(isPresented: $showSettings)` |
| Tests asserting SF Symbol for Mehr | **None** — no contract broken |

Icon swap is cosmetic; navigation target remains Settings under Mehr. **PASS.**

Note: `docs/SCOOTERCHECK_5_DESIGN_DEVIATIONS.md` still lists `ellipsis.circle` historically — doc drift under UI ownership, not a BLE/nav regression.

---

## 5. Live stale marking still wired

`ContentView` / `VehicleChromeHost` / Live dashboard blobs (or paths) unchanged vs `e6a3571` for BLE session wiring:

| Trigger | Action |
|---------|--------|
| `onChange(of: ble.liveTelemetry)` | Vehicle chrome + live active + `hasAnyValue` → `ui50Nav.markLive()`; optional recorder ingest |
| BLE `.done` + connected | `markLive()` or `enterVehicleMode(...)` |
| BLE idle/failed/scanning (unexpected) | `telemetryRecorder.markConnectionGap()` + `handleUnexpectedDisconnect()` |
| Host Live tab | `isLive: isLiveTelemetryActive && !valuesMarkedStale`; `isStale: valuesMarkedStale` |
| UI caption | `VehicleLiveDashboardView` still shows **“Telemetrie veraltet”** when `isStale` |

Telemetry still injected: `VehicleChromeHost(telemetry: ble.liveTelemetry, isLiveTelemetryActive: …)`.

---

## Diff evidence (design-completion tip)

```text
git diff e6a3571 HEAD --stat -- \
  ios/ScooterCheck/ScooterCheck/Ninebot/BleWriteGate.swift \
  ios/ScooterCheck/ScooterCheck/VehicleIntelligence/AppNavigationCoordinator.swift \
  ios/ScooterCheck/ScooterCheck/ContentView.swift \
  ios/ScooterCheck/ScooterCheck/VehicleIntelligence/VehicleChromeHost.swift \
  ios/ScooterCheck/ScooterCheck/VehicleIntelligence/VehicleSessionState.swift
# → only VehicleSessionState.swift (+1/−1 Mehr SF Symbol)
```

Commits since `e6a3571` touching BLE/session cores: **only** `9a4de6e` (Mehr icon string).

---

## Fixes applied

**None.** No proven BLE safety regression from design-completion chrome (`9a4de6e`).

---

## Sign-off

| Item | Value |
|------|-------|
| Gate | Design Completion BLE Re-Verification |
| Result | **PASS** |
| Fixes | 0 |
| Baseline | `e6a3571bd00bed7cb8d8a0a46c0c558b840f337c` |
| Audit tip at write time | `9a4de6ebf252c7453c0ba0167ef3ca782f28b72e` |
