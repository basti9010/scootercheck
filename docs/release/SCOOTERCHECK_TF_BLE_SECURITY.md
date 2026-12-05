# ScooterCheck — TestFlight BLE Security Gate

**Role:** Bluetooth Specialist (FEATURE FREEZE)  
**Branch:** `cursor/testflight-readiness-rc-b100`  
**Audit tip:** `52d1c144b5f7cd28ef5b7e0ada3335bf72013bb4`  
**Re-verify vs:** `docs/SCOOTERCHECK_DESIGN_COMPLETION_BLE.md` + `BleWriteGate.swift`  
**Security baseline:** `e6a3571bd00bed7cb8d8a0a46c0c558b840f337c` (default-deny gate / nav contracts)  
**Method:** Static re-verification + mock/XCTest inventory only — **no real vehicle writes**  
**Product code changes:** **NONE** (no P0 security regression found)

---

## Executive gate statuses

| Gate ID | Status | Evidence summary |
|---------|--------|------------------|
| **BleWriteGate default-deny** | **PASS** | SHA-256 identical to design-completion / `e6a3571`; allowlist closed |
| **Single BleClient + lease** | **PASS** | One `@StateObject BleClient` in `ContentView`; `BLECentralCoordinator` exclusive/secondary leases |
| **Enc2 / session lifecycle** | **PASS** | `isAuthenticatedForDump ⇔ alive ∧ hasCrypto ∧ peripheralConnected`; blob identical to `e6a3571` |
| **No new write purposes** | **PASS** | Enum still `{enc2Auth, identifyFind, capabilityAlert, capabilityNordicLed}` + deny `{vehicleManipulation, unknown}` |
| **P0-REG-1 `suppressVehicleHost`** | **PASS** | Coordinator APIs + `presentsVehicleHost` + classic-shell pin paths intact |
| **Intentional vs unexpected disconnect / stale** | **PASS** | Coordinator + ContentView wiring intact; Live `isStale` still bound to `valuesMarkedStale` |
| **NO_UNAUTHORIZED_VEHICLE_ACCESS** | **PASS** | No Vehicle chrome write/authorize sites; SoftUnlock observational only; authorize call sites gated |
| **NO_VEHICLE_MANIPULATION_CAPABILITY** | **PASS** | `allowVehicleManipulation → false`; `authorize(.vehicleManipulation) → false`; Navee forbidden-write family intact |
| **Code fixes required** | **NONE** | Feature freeze held |

**Verdict:** **PASS — TestFlight BLE security freeze intact**

---

## BleWriteGate hash (canonical)

| Field | Value |
|-------|-------|
| Path | `ios/ScooterCheck/ScooterCheck/Ninebot/BleWriteGate.swift` |
| **SHA-256** | **`39d7140145facd3b1cf0fc27f45d7f07ebf4ec9f8e476c7a97e279b9072772e6`** |
| Git blob SHA-1 | `c2f653a8018754e4b405a01d161a48225c566d52` |
| vs `e6a3571` | **IDENTICAL** (`git diff` empty) |
| vs design-completion BLE doc | **IDENTICAL** (same blob cited there) |

Gate still:

- `allowVehicleManipulation` hard-`false` (not `UserDefaults` / runtime)
- Allowlist only: `enc2Auth`, `identifyFind`, `capabilityAlert`, `capabilityNordicLed`
- `vehicleManipulation` / `unknown` always denied
- `authorize` ≡ `isAllowed`

---

## Security-critical file hashes (tip `52d1c14`)

| File | SHA-256 | Blob vs `e6a3571` |
|------|---------|-------------------|
| `Ninebot/BleWriteGate.swift` | `39d7140145facd3b1cf0fc27f45d7f07ebf4ec9f8e476c7a97e279b9072772e6` | **IDENTICAL** |
| `Ninebot/BleClient.swift` | `fd47a07d1cf4c158fb3f1f2d5560261de3aaedce5da179a94a9a2bf8f383b848` | **IDENTICAL** |
| `Ninebot/Enc2SessionLifecycle.swift` | `05e2c3c2e92e475cd33a33cd44aa2ca11c29ff386534b4092b87b3f6a05e8625` | **IDENTICAL** |
| `BLEIdentity/BLECentralCoordinator.swift` | `fcf0b3df5436c2fa9d63fef7dc776bfe5550a849f3b88120ae8d6fc816fda63b` | **IDENTICAL** |
| `BLEIdentity/BLECapabilityService.swift` | `f83b3cf971124be25f51b0950a8b52bb43c3472b32cd511a8c521d09254a9f9c` | **IDENTICAL** |
| `VehicleIntelligence/AppNavigationCoordinator.swift` | `660b32e8d02e9052e8f66fc386345b5476ce9629b294237f56184ea419f2ee77` | **IDENTICAL** |
| `VehicleIntelligence/VehicleSessionState.swift` | `a22320c66f11a19cbadf93c2384f7de78b153bd69ce3a226d82e6403213b471a` | CHANGED (Mehr SF Symbol only) |
| `VehicleIntelligence/VehicleChromeHost.swift` | `c7093885888104df86a911320bff9b7ee86889da9a0b082460639f92fc0b6a47` | CHANGED (D4 Live chrome props only) |
| `ContentView.swift` | `0a90ebf43b4e5121d05b9de3c6b01daae8fbb27b32034f6c55dfe2ead050b9c2` | CHANGED (D3 Home recents; **no** BLE write/session-security keyword hunks) |
| `UniversalDiagnosis/NaveeProtocol.swift` | `8c095065939cab700ca6497d41f093bcd2a66acf02f56b39734ce62e9bdb3af1` | (parallel deny layer) |

Chrome/session deltas since `e6a3571` are presentation-only (Mehr icon, Live speedometer / recorder captions, Home recents). `git diff e6a3571 HEAD -- ContentView.swift` has **zero** hits for `BleWriteGate|authorize|writeValue|writeU16|BleClient(|intentionalDisconnect|handleUnexpectedDisconnect|suppressVehicleHost|markLive`.

---

## 1. Single BleClient, lease, session lifecycle — PASS

### Single BleClient

- Sole construction: `ContentView` `@StateObject private var ble = BleClient()` (one match repo-wide under `ios/ScooterCheck`).
- Watch / Radar attach the same instance: `BLEWatchService.shared.attach(ble:)` / `BLERadarService.shared.attach(ble:)` — no parallel client.
- `AppNavigationCoordinator` documents: owns presentation mode only — **never** constructs a second `BleClient`.

### BLECentralCoordinator leases

| Owner | API | Role |
|-------|-----|------|
| `bleClient` | `beginBleClientExclusive` / `endBleClientExclusive` | Preempts secondaries during connect/dump/handshake |
| `gattDeepAnalysis` | `acquire` / `release` | Secondary GATT deep |
| `capabilityService` | `acquire` / `release` | Find-Me alert / Nordic LED |

Secondary `acquire` fails with `LeaseError.busy` when exclusive or another secondary holds the lease. Blob identical to `e6a3571`.

### Enc2 session lifecycle

```
isAuthenticatedForDump ⇔ alive ∧ hasCrypto ∧ peripheralConnected
```

Disconnect / `resetSession` → `invalidated()` — no dump reuse without handshake. Blob identical to `e6a3571`. Mock coverage: `Enc2SessionLifecycleTests`.

---

## 2. BleWriteGate default-deny — PASS

Matches design-completion §1 and prior QA SHA (`39d7140…772e6`).

**Production authorize call sites (allowlisted only):**

| Site | Purpose |
|------|---------|
| `BleClient` identify / find | `.identifyFind` |
| `BleClient` Enc2 SET_PWD / handshake | `.enc2Auth` |
| `BLECapabilityService` Immediate Alert | `.capabilityAlert` |
| `BLECapabilityService` Nordic LED | `.capabilityNordicLed` |

**Vehicle chrome write surface:**

```text
rg 'BleWriteGate|authorize\(|writeValue|writeU16|writeBytes|Nb\.write' \
  ios/ScooterCheck/ScooterCheck/VehicleIntelligence/
# → no matches
```

Mock suites present: `BleWriteGateTests`, `WriteDisableRegressionTests.testBleWriteGateAllowlistIsClosed`, `ScooterCheck5VehicleIntelligenceTests` deny hitch.

---

## 3. No new write purposes — PASS

`BleWritePurpose` cases unchanged since default-deny baseline. No expansion in product or test code beyond the closed allowlist + deny pair. SoftUnlock remains threshold/detection only (`DiagnosticMap.markSoftUnlockIfNeeded` reads settings; no SoftUnlock `BleWriteGate` / `writeValue` surface).

---

## 4. P0-REG-1 `suppressVehicleHost` — PASS

| Contract | Status |
|----------|--------|
| `suppressVehicleHost` pins classic shell while `chromeMode == .vehicle` | Intact |
| `presentsVehicleHost ⇔ chromeMode == .vehicle && !suppressVehicleHost` | Intact |
| `openClassicShellWhileConnected` / `resumeVehicleHost` / `selectVehicle` clears pin | Intact (`AppNavigationCoordinator` blob identical) |
| ContentView classic Prüfbericht / Investigate / Akten / Ergebnis while connected | Still calls `openClassicShellWhileConnected()` without disconnect |
| Tests | `testClassicShellPinKeepsVehicleSessionButHidesHost`, `testResumeVehicleHostClearsClassicPin`, `testSelectVehicleClearsClassicPin` |

---

## 5. Intentional vs unexpected disconnect / stale values — PASS

Spec (unchanged from design-completion / NAVIGATION.md): intentional leave ends session → general chrome; unexpected drop keeps vehicle session and marks values stale.

| Path | Behavior |
|------|----------|
| `intentionalDisconnect()` | → general; restore `previousGeneralTab`; clear peripheral/serial; clear stale/interrupt; clear `suppressVehicleHost` |
| `handleUnexpectedDisconnect()` | guard vehicle chrome; `valuesMarkedStale = true`; `interruptState = .interrupted`; keep session |
| `markLive()` | Clear stale/interrupt while still vehicle |

ContentView wiring still present:

| Site | Role |
|------|------|
| `ui50IntentionalDisconnect` | Distinguishes user leave vs drop before / around `ble.disconnect()` |
| `performIntentionalDisconnect` | Side-menu Trennen / intentional leave |
| `syncUi50SessionFromBle` | `.done` → enter/`markLive`; idle/failed/scanning → intentional **or** unexpected |
| Find / Pedelec while connected | intentional flag + `intentionalDisconnect()` then `ble.disconnect()` |

Live stale UI: `VehicleChromeHost` still passes `isLive: isLiveTelemetryActive && !navigation.valuesMarkedStale` and `isStale: navigation.valuesMarkedStale`.

Coordinator blob identical to `e6a3571`. Mock tests: `testIntentionalDisconnectRestoresPreviousGeneralTab`, `testUnexpectedDisconnectKeepsVehicleChromeMarksInterruptedAndStale`.

---

## 6. NO_UNAUTHORIZED_VEHICLE_ACCESS — PASS

Interpretation for TestFlight freeze:

- No unauthorized path reaches vehicle-affecting BLE writes.
- VehicleIntelligence has zero write/authorize call sites.
- All production write builders that need characteristic TX for identify/auth/capability call `BleWriteGate.authorize` first.
- Encrypted UART **read** frames may use `CBPeripheral.writeValue` as transport only — not a manipulation purpose.
- SoftUnlock / telemetry recorder / capability registry do not authorize `.vehicleManipulation`.

---

## 7. NO_VEHICLE_MANIPULATION_CAPABILITY — PASS

Interpretation for TestFlight freeze:

- Product cannot enable unlock / limit / flash / mode-change writes.
- `BleWriteGate.allowVehicleManipulation` permanently `false`.
- `authorize(.vehicleManipulation)` and `authorize(.unknown)` permanently `false`.
- Parallel Navee `isForbiddenWrite` covers lock/limit/DFU/unbind/… family (`WriteDisableRegressionTests`).
- OUT_OF_SCOPE remains: Soft-Unlock as BLE write, speed/gear/mode writes, DFU/flash, Xiaomi 55 AB decrypt unlock, Navee setParams, password change beyond Enc2 handshake.

---

## Alignment with design-completion BLE re-verification

Companion: `docs/SCOOTERCHECK_DESIGN_COMPLETION_BLE.md` (PASS at tip `9a4de6e`).

| Design-completion check | TF freeze re-verify |
|-------------------------|---------------------|
| BleWriteGate vs `e6a3571` / default-deny | **PASS** — same SHA-256 / blob |
| Intentional vs unexpected disconnect | **PASS** — coordinator identical; ContentView wiring intact |
| P0-REG-1 `suppressVehicleHost` | **PASS** |
| Live stale marking | **PASS** |
| Mehr icon cosmetic only | **PASS** (still SF Symbol string only) |
| Code fixes | **NONE** |

Post–design-completion BLE-adjacent commit `cf90ae9` (D3/D4 chrome) does **not** touch `BleWriteGate`, `BleClient`, Enc2, or lease cores.

---

## Mock / XCTest inventory (no vehicle I/O)

| Suite | Role |
|-------|------|
| `BleWriteGateTests` | Kill switch + allowlist positives + deny |
| `WriteDisableRegressionTests` | SoftUnlock observational; Navee forbidden; closed allowlist |
| `BLECentralCoordinatorTests` | Lease acquire/release / exclusive |
| `Enc2SessionLifecycleTests` | Dump auth predicate + invalidation |
| `ScooterCheck5VehicleIntelligenceTests` | Disconnect / stale / suppressVehicleHost / deny hitch |
| `NaveeProtocolTests` | Forbidden write family |

**Constraint honored:** verification used source identity, ripgrep, and in-tree mock tests only — no live scooter characteristic writes.

---

## Fixes applied

**None.** No P0 BLE security regression on `cursor/testflight-readiness-rc-b100` @ `52d1c14`.

---

## Sign-off

| Item | Value |
|------|-------|
| Gate | TestFlight BLE Security (feature freeze) |
| Result | **PASS** |
| BleWriteGate SHA-256 | `39d7140145facd3b1cf0fc27f45d7f07ebf4ec9f8e476c7a97e279b9072772e6` |
| BleWriteGate blob | `c2f653a8018754e4b405a01d161a48225c566d52` |
| NO_UNAUTHORIZED_VEHICLE_ACCESS | **PASS** |
| NO_VEHICLE_MANIPULATION_CAPABILITY | **PASS** |
| Fixes | 0 |
| Audit tip | `52d1c144b5f7cd28ef5b7e0ada3335bf72013bb4` |
| Baseline | `e6a3571bd00bed7cb8d8a0a46c0c558b840f337c` |
