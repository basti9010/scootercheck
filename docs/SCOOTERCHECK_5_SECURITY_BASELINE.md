# ScooterCheck 5.0 — Security Baseline

**Role:** QA & Security (readonly review)  
**Zeit (Europe/Berlin):** 2026-12-04  
**Baseline tip:** `cursor/shu-deep-readout-b100` @ `edbfc1be007fd281123086c2611dd2c1912b41b4`  
**Work branch:** `cursor/qa-security-test-matrix-692b`  
**Companion:** `docs/SCOOTERCHECK_5_TEST_MATRIX.md`  
**Hard rule:** ScooterCheck remains **read-only diagnosis**. Never approve enabling vehicle manipulation / flash / unlock / limit-change BLE writes.

---

## 1. Executive posture

| Control | Tip status | Automated proof |
|---------|------------|-----------------|
| **BleWriteGate** default-deny | **PASS** (code) | BleWriteGateTests · WriteDisableRegressionTests |
| **Enc2 lifecycle** (no dump reuse after disconnect) | **PASS** (code) | Enc2SessionLifecycleTests |
| **Admin auth** (role / gate / offline) | **PASS** (iOS) · **GAP** (backend sources absent on tip) | Auth* · IntegrationAuthRegressionGate · Navigation40AdminDiagnostics |
| **No-write / SoftUnlock observational** | **PASS** (code) | WriteDisableRegression · SoftUnlockComboStore · NaveeProtocol forbidden cmds |
| Tip CI green | **UNPROVEN** | Run `47361137184` **CANCELLED** (runner not acquired) — not an XCTest verdict |

---

## 2. BleWriteGate

**Source:** `ios/ScooterCheck/ScooterCheck/Ninebot/BleWriteGate.swift`

### Policy

- Central **default-deny** gate for vehicle-affecting BLE characteristic writes.
- `allowVehicleManipulation` is a **hardcoded `false` getter** — must never be backed by `UserDefaults`, remote config, or compile flags that flip in Release.
- Allowlist (only these authorize):
  1. `enc2Auth` — Enc2 handshake / session establishment (read path prerequisite)
  2. `identifyFind` — locate beep / identify sound
  3. `capabilityAlert` — GATT Immediate Alert (Find Me)
  4. `capabilityNordicLed` — documented Nordic LED blink
- Denied: `vehicleManipulation`, `unknown`, and any future purpose until explicitly reviewed (**deny by default**).

### Call-site expectations

- Callers that build `Nb.writeU16` / `Nb.writeBytes` for identify/auth/capability **must** `BleWriteGate.authorize` first (`BleClient`, `BLECapabilityService`).
- Encrypted UART **read** frames also use `CBPeripheral.writeValue` as transport; those are **not** manipulation purposes — but vehicle ops must still pass the gate.
- SoftUnlock is **observational only** (threshold evaluation). It must **not** receive a `BleWritePurpose` that authorizes vehicle-affecting writes.

### Tests (PRESENT)

- `BleWriteGateTests` — hard-false kill switch; deny manipulation/unknown; allowlist positives.
- `WriteDisableRegressionTests` — SoftUnlock observational; Navee forbidden write family; closed allowlist.

### UVI / SC5 regression risks

- Capability registries or “config” UI must not invent a write purpose.
- TelemetryRecorder / live poll must not add DFU/limit builders “for completeness”.
- Any PR that weakens `authorize(.vehicleManipulation)` is a **P0 reject**.

---

## 3. Enc2 session lifecycle

**Source:** `ios/ScooterCheck/ScooterCheck/Ninebot/Enc2SessionLifecycle.swift`  
**Wiring:** `Ninebot/BleClient.swift` (`enc2Lifecycle`, handshake, `resetSession` / disconnect)

### Policy

```
isAuthenticatedForDump ⇔ alive ∧ hasCrypto ∧ peripheralConnected
```

- Handshake success → `markingHandshakeSucceeded()`.
- Disconnect / `resetSession` → `invalidated()` — **no dump reuse** without a new handshake.
- Crypto present but peripheral disconnected ⇒ **not** authenticated for dump.

### Tests (PRESENT)

- `Enc2SessionLifecycleTests` — inactive; alive without crypto; crypto without connection; handshake mark; disconnect invalidation.
- Related: `Enc2PairingPasswordTests` (pairing UX / password handling — not a write of vehicle limits).

### Baseline requirement

UVI session models (`VehicleSessionState` / coordinator when landed) must **defer** to Enc2 lifecycle for dump authority. UI “reconnect offered” must not skip handshake.

---

## 4. Admin auth

### iOS (PRESENT on tip)

| Control | Location | Tests |
|---------|----------|-------|
| Auth gate / session store / keychain | `Auth/*` | AuthSessionStore · AuthSessionPolicy · AuthCredentialsNormalizer · AuthErrorMapper · AuthModels |
| Demo bypass absent | no `DemoAuthBootstrap.swift` | AuthSecurityRegressionTests |
| `authGateEnabled` not shipped false | `AppFeatureFlags.swift` | AuthSecurityRegressionTests |
| Admin API tier only when admin **and** online policy allows | `AuthSessionPolicy` | AuthSessionPolicyTests (`testAdminOfflineDoesNotElevateToAdminAPI`) |
| Admin UI behind Settings (not root tab) | Nav 4.0 | Navigation40AdminDiagnosticsTests · NavigationRescueTests · IntegrationAuthRegressionGateTests |

### Backend (MISSING on tip)

Historical pytest on `cursor/p0-auth-recovery-b100` (not in `edbfc1b`):

- `backend/tests/test_auth.py` — login codes, JWT, `/me`, refresh absent, register domain gate
- `backend/tests/test_auth_roles.py` — user forbidden on admin routes; forged role claim ignored; password change does not revoke JWT (documented limitation)
- `backend/tests/test_secure_startup.py` — refuse insecure JWT/admin defaults

**Baseline honesty:** tip has **no** checked-in backend auth pytest sources. Server firmware suite still covers firmware-job JWT paths under `server/firmware-analysis/test_*auth*.py` / phase22h2 JWT e2e — separate from app `backend/`.

### P0 auth risks to watch

- Re-introducing demo login bypass.
- Elevating offline admin cache to Admin API.
- Shipping `authGateEnabled = false`.
- Treating forged JWT `role` claims as authoritative without server check (iOS must mirror fail-closed).

---

## 5. No-write posture (product + protocol)

### Product intent

ScooterCheck is for **controls / forensics**: find, read, evaluate, PDF/JSON protocol. **Not** for tuning, unlocking, flashing, or limit changes.

### Protocol defenses (PRESENT)

| Layer | Mechanism | Tests |
|-------|-----------|-------|
| BleWriteGate | Deny `vehicleManipulation` | BleWriteGate · WriteDisableRegression |
| Navee | `isForbiddenWrite` for lock/limit/DFU/unbind/… | WriteDisableRegression · NaveeProtocolTests |
| SoftUnlock | Threshold / detection UI only | SoftUnlockComboStore · WriteDisableRegression |
| Xiaomi | 55 AB encrypted path fails closed (no decrypt unlock) | (flow messages; keep regression if expanded) |
| SHU deep | Read-only SHFW marker / UID / AirLock **raw** — no flash / no AirLock pair | ShuDeepReadoutTests |

### OUT_OF_SCOPE (never recommend / never allowlist)

- Unlock / Soft-Unlock as BLE write  
- Speed-limit / gear / mode writes  
- Firmware flash / DFU / restore / ZIPv3 flash  
- Password change beyond Enc2 session handshake  
- Xiaomi 55 AB decrypt / unlock clients  
- TEA/XTEA key override  
- Navee unbind / lock / cruise / custom speed / setParams  
- Region rewrite / serial rewrite  

---

## 6. CI security note

| Run | SHA | Conclusion | Meaning |
|-----|-----|------------|---------|
| [47361137184](https://github.com/basti9010/scootercheck/actions/runs/47361137184) | `edbfc1b` | workflow `failure` / job `cancelled` | Runner **not acquired** — **no** security suite execution proof |

Security suites above exist in tree; **execution on tip is unverified**. Re-run `ios-unit-tests` before merge confidence. Do not confuse concurrency cancel-in-progress with this capacity cancel (job steps empty).

---

## 7. UVI landing checklist (security)

Before VehicleIntelligence / adaptive chrome / TelemetryRecorder merge:

- [ ] `BleWriteGate.authorize(.vehicleManipulation) == false` still asserted  
- [ ] No new `BleWritePurpose` cases without security review (default deny)  
- [ ] Enc2 dump paths still require `isAuthenticatedForDump`  
- [ ] Disconnect marks telemetry **stale** without fabricating samples  
- [ ] Capability registry lists read capabilities only (`configReadOnly` ≠ write)  
- [ ] Admin remains under Settings / Mehr — not a root tab  
- [ ] XCTest job **completed** (not CANCELLED) on the PR tip  

---

## 8. Paths

| Item | Path |
|------|------|
| BleWriteGate | `ios/ScooterCheck/ScooterCheck/Ninebot/BleWriteGate.swift` |
| Enc2 lifecycle | `ios/ScooterCheck/ScooterCheck/Ninebot/Enc2SessionLifecycle.swift` |
| Auth module | `ios/ScooterCheck/ScooterCheck/Auth/` |
| Write deny tests | `ios/ScooterCheck/ScooterCheckTests/BleWriteGateTests.swift`, `WriteDisableRegressionTests.swift` |
| Enc2 tests | `ios/ScooterCheck/ScooterCheckTests/Enc2SessionLifecycleTests.swift` |
| Auth security tests | `ios/ScooterCheck/ScooterCheckTests/AuthSecurityRegressionTests.swift` (+ Auth* suite) |
| This baseline | `docs/SCOOTERCHECK_5_SECURITY_BASELINE.md` |
