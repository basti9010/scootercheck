# SCOOTERCHECK – P0 NAVIGATION RESCUE

**Datum:** 2026-11-29 (Europe/Berlin)  
**Branch:** `cursor/nav-rescue-b100`  
**Basis:** Continuous Investigation Quality tip (`cursor/continuous-dev-review-b100`)

## Fehlerursachen (nachgewiesen)

### 1. Admin-Menü fehlte
Auth (`AuthSessionStore`, `AuthGateView`, `AdminHubView`) lag auf `cursor/p0-auth-recovery-b100` / `backend-auth`, war aber **nicht** im UX-3.2-/TestFlight-Stack verdrahtet. Das Side-Menü hatte keinen Admin-Eintrag; `ScooterCheckApp` startete direkt `ContentView()` ohne Login-Gate.

### 2. Doppelte Untersuchungseinstiege
Side-Menü listete parallel „E-Scooter untersuchen“, „E-Scooter auslesen“ und „Firmware-Forensik“, obwohl der Investigation Hub bereits BLE / Firmware / Kombiniert anbietet.

### 3. Serverdiagnose Doppel-Chrome
`FirmwareServerDiagnosticsView` setzte `navigationTitle("Serverdiagnose")` **und** einen PageTitle „Serverdiagnose“ **und** einen eigenen Leading-Chevron neben dem System-Back der NavigationStack in Settings.

### 4. HTTP 401 → „UNKNOWN“
`/v1/diagnostics/status` ist **Admin-only** (Admin-JWT oder `ADMIN_API_TOKEN`). Der Client sandte `bearerToken: nil` und behandelte 401 nicht als Auth-Fehler mit `/health`-Erreichbarkeits-Fallback → Komponenten blieben UNKNOWN.

### 5. BLE-Suche überladen
Zusätzlicher Button „Firmware-Forensik“ im Auslesen-Header trotz zentralem Hub.

## Änderungen

1. Auth-Modul wiederhergestellt und an `AuthGateView` angebunden  
2. Menü: Untersuchen · Prüfungen · Finden · FAQ · Datenschutz · Einstellungen · Admin (nur `auth.isAdmin`) · Abmelden  
3. Investigation Hub Labels vereinheitlicht  
4. Diagnose: ein Titel, System-Back only; JWT + Admin-Token; 401/403 erklärt; Stub-Export als lokaler Status-Export  
5. Firmware-Forensik-Button von BLE-Suche entfernt  

## Gates

```
ADMIN_MENU_RESTORED=true
ADMIN_AUTHORIZATION_VERIFIED=partial
MAIN_NAVIGATION_DEDUPLICATED=true
UNIFIED_INVESTIGATION_FLOW_VERIFIED=partial
BLE_READOUT_PRESERVED=partial
FIRMWARE_ANALYSIS_PRESERVED=partial
COMBINED_INVESTIGATION_PRESERVED=partial
SERVER_DIAGNOSTICS_NAV_FIXED=true
SERVER_DIAGNOSTICS_AUTH_ROOT_CAUSE_FOUND=true
SERVER_DIAGNOSTICS_AUTH_FIXED=partial
FEATURE_PARITY_VERIFIED=partial
IOS_TESTS_PASSED=not_verified
IPHONE_DEVICE_VERIFIED=false
PRODUCTION_DEPLOYED=false
```

## Bestandsschutz

Keine Änderungen an EvidenceEngine, BLE-Write-Gate, Enc2, forensischen Bewertungsregeln. Kein Merge, kein Prod-Deploy.
