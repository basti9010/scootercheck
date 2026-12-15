# SCOOTERCHECK – P0 INTEGRATION & AUTHENTICATION REGRESSION GATE

**Datum:** 2026-11-29 (Europe/Berlin)  
**Branch:** `cursor/integration-auth-gate-b100`  
**Basis:** Navigation Rescue (#137 / `cursor/nav-rescue-b100`)

## 1. PR-/Branch-Integrationsmatrix

| PR | Branch | Inhalt | In Tip #137? | CI (Stand Gate) |
|----|--------|--------|--------------|-----------------|
| #117 | `cursor/p0-auth-recovery-b100` | Auth recovery | **portiert** in #137 | green (eigen) |
| #131 | `cursor/ux-redesign-32-b100` | UX 3.2 | ja (Stack) | green |
| #132 | `cursor/testflight-rc-quality-b100` | TF RC 807 | ja | TF upload OK |
| #133 | `cursor/parser-validation-b100` | Parser ZT3 | ja | green |
| #134 | `cursor/investigation-quality-archive-b100` | Quality Engine | ja | green |
| #135 | `cursor/forensic-report-4-b100` | Report 4.0 | ja | re-run |
| #136 | `cursor/continuous-dev-review-b100` | Phase E | ja | re-run |
| #137 | `cursor/nav-rescue-b100` | Nav + Auth wire | Basis dieses Gates | re-run |
| Gate | `cursor/integration-auth-gate-b100` | Regression Gate | dieser PR | pending |

Keine eigenmächtigen Merges. Kein Prod-Deploy. TestFlight-Upload **nicht** freigegeben in diesem Auftrag (nur Bereitschaft prüfen).

## 2. Bestätigte Fehlerursachen (Vorgänger)

1. Auth fehlte im UX-Stack → Admin-Menü weg  
2. Doppelte Untersuchungseinträge im Side-Menü  
3. Serverdiagnose Doppel-Chrome + 401 als UNKNOWN  
4. Admin-API-Token-Feld für alle User sichtbar (Client)  

## 3. Korrekturen in diesem Gate

- `DiagnosticsAuthOutcome`: SERVER_REACHABLE / DIAGNOSTICS_AUTHORIZED / FORBIDDEN / UNAVAILABLE  
- `/health`-Fallback ≠ autorisierte Diagnose  
- Admin-API-Token-Feld nur bei `auth.isAdmin`  
- XCTest: `IntegrationAuthRegressionGateTests`  
- Source-Contracts: Menü-Dedup, AuthGate, kein Demo-Bypass  

## 4. Authentifizierung (Tests)

| Prüfung | Ergebnis |
|---------|----------|
| AuthGate immer App-Root | source + regression tests |
| Kein DemoAuthBootstrap | true |
| Admin-Tier nur online Admin | policy tests |
| Offline-Admin ≠ requireAdmin | policy tests |
| Shared API-Token ≠ Diagnose-Admin | client tests |
| Session clear on expiry/forbidden | bestehende AuthSessionStoreTests |
| Geräte-E2E Login/Restart | **not_verified** |

## 5. Gates

```
ADMIN_AUTHORIZATION_VERIFIED=partial
AUTHENTICATION_BYPASS_ABSENT=true
SESSION_PERSISTENCE_VERIFIED=partial
SERVER_DIAGNOSTICS_AUTH_VERIFIED=partial
NAVIGATION_VERIFIED=partial
BLE_READOUT_VERIFIED=partial
FIRMWARE_ANALYSIS_VERIFIED=partial
COMBINED_INVESTIGATION_VERIFIED=partial
EXPORT_REGRESSION_VERIFIED=partial
FEATURE_PARITY_VERIFIED=partial
IOS_BUILD_PASSED=not_verified
IOS_TESTS_PASSED=not_verified
IPHONE_DEVICE_VERIFIED=false
TESTFLIGHT_READY=partial
PRODUCTION_DEPLOYED=false
```

## 6. TestFlight-Bereitschaft

Voraussetzungen dokumentiert (Auth + Nav + Quality-Stack).  
**Upload:** nicht ausgeführt — gesonderte Freigabe erforderlich.  
Letzter bekannter Upload: Build **807** (Phase A, vor Auth-Wiedereinführung).

## 7. Offene Risiken

- Neuer TF-Build mit AuthGate noch nicht hochgeladen  
- Live 401/403 gegen Prod-Diagnose in diesem Agentenlauf nicht E2E geprüft  
- Server `apiTokenGrantsAdmin` Prod-Posture (ops) unverändert  
