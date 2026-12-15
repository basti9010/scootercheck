# SCOOTERCHECK – Navigation 4.0 · Admin Redesign · Server Diagnostics Recovery

**Datum:** 2026-11-29 (Europe/Berlin)  
**Branch:** `cursor/navigation-4-admin-diag-b100`  
**Basis:** PR #139 TestFlight RC tip (`1304ecc`)

## A. Navigation

### Geändert
| Vorher | Nachher |
|--------|---------|
| Untersuchen | **E-Scooter-Analyse** (primär) |
| Prüfungen | → Hub „Gespeicherte Analysen“ |
| E-Scooter finden | **E-Scooter finden** (primär, Untertitel) |
| FAQ & Wissensbasis | **Wissensbasis** (sekundär) |
| Datenschutz | → Einstellungen |
| Einstellungen | **Einstellungen** (sekundär) |
| Admin | → Einstellungen → Administration |
| Abmelden | → Einstellungen → Konto |

### Endgültige Struktur
1. E-Scooter-Analyse → Auslesen / Firmware / Kombiniert + Gespeicherte Analysen  
2. E-Scooter finden → Radar / Wächter / Signalfinder  
3. Wissensbasis  
4. Einstellungen → Datenschutz · Administration (Admin) · Konto/Abmelden · bestehende Optionen  

Funktionen bleiben; nur Navigationsverknüpfungen wurden konsolidiert.

## B. Administration

- Admin-Hauptbereich: **Push** aus Settings (kein Sheet / fullScreenCover / Fertig-Button).
- AuthGate Pending: `NavigationLink` statt Sheet.
- Design: Theme `#12161C` / `#6BDBC2`, gleiche Card-/List-Rows wie Rest der App.
- Seiten: Übersicht, Benutzerverwaltung, Domains, Firmware-Uploads, **Serverdiagnose**.

## C. Benutzerverwaltung

- Kompakte Zeilen: Name, E-Mail, Rolle, Status.
- Aktionen im **⋯-Menü**; bei Pending kleine Aktion **Freigeben**.
- Bearbeiten = Push auf `AdminUserEditView`.
- Bestätigungen für Sperren, Löschen, Admin-Rechte.

## D. Serverdiagnose – Ursachen „Unavailable“ / unklare Grades

### Nachgewiesen
1. **HTTP 401/403** auf `/v1/diagnostics/status` wurde früher wie Ausfall/UNKNOWN gelesen (PR #137/#138). Health-Fallback liefert nur Flags → keine VERIFIED-Aussage.
2. **Dekodierungsfehler:** Server sendet Komponenten mit `id` (`decrypt`, `ghidra`, `workers`); Client las nur `component`/`name` → Zeilen fielen auf `server`, TEA/Ghidra/Worker erschienen als **Nicht geprüft / Unbekannt**.
3. **Label „Unbekannt“** und Wire-Token `UNAVAILABLE` wirkten wie Dienstausfall.
4. **Worker** ist in-process BackgroundTasks; Idle ≠ Ausfall.
5. **Ghidra** startet on-demand; fehlender Dauerprozess ≠ Fehler.

### Korrekturen
- `id`/`generatedAt`/`notes` dekodieren; Aliase `decrypt`→NinebotTEA, `workers`→Worker.
- Grades: Nicht geprüft · Installation erkannt · Funktionsfähig · Funktionstest erfolgreich · …
- Health-Fallback: klare deutsche Details; nie VERIFIED aus Flags.
- Serverdiagnose nur unter Administration; Worker-Probe: AVAILABLE + Idle-Erklärung.

### Statusprüfung (Code-Ebene)
| Dienst | Leichtgewichtiger Status | Funktionstest |
|--------|--------------------------|---------------|
| NinebotTEA | DECRYPT_CMD / health decryptConfigured | Admin-Selftest (`diagnostics_tea`) |
| Ghidra | ghidra_configured / Pfad | Admin-Selftest (`diagnostics_ghidra`) |
| Worker | /health ok + in-process ready | Jobannahme; Idle = bereit |

## E. Sicherheit

- Diagnose-Routen: `enforce_diagnostics_admin` (JWT admin oder ADMIN_API_TOKEN).
- Shared API-Token allein: kein Diagnose-Admin.
- Client: Menü/Settings nur bei `auth.isAdmin`; Server liefert 403 sonst.

## F. Tests

- `Navigation40AdminDiagnosticsTests.swift`
- Anpassungen: `IntegrationAuthRegressionGateTests`, `NavigationRescueTests`
- Backend: bestehende `test_diagnostics_*` (lokal OK)
- CI auf Tip `83b36ab` (Europe/Berlin 29.11.2026, 23:45): **iOS Unit Tests + Server Firmware Tests grün**
  - https://github.com/basti9010/scootercheck/actions/runs/46318150289 (erster Lauf failed — Compile)
  - Nachfix: Branch-CI all green (2/2)

## G. Release

- PR: https://github.com/basti9010/scootercheck/pull/140
- Branch: `cursor/navigation-4-admin-diag-b100`
- Tip: `83b36ab`
- Feature-Commit: `26e78d3`
- Integrationsbasis: #139 / `1304ecc` (Stack-Basis `cursor/hetzner-deploy-cd-c12-b100`)
- Kein Merge, kein Prod-Deploy, kein TestFlight ohne Freigabe.

## Quality Gates

```
MAIN_MENU_RESTRUCTURED=true
PRIMARY_NAVIGATION_REDUCED=true
ESCOOTER_ANALYSIS_HUB_COMPLETE=true
SAVED_ANALYSES_ACCESSIBLE=true
SETTINGS_RESTRUCTURED=true
PRIVACY_MOVED_TO_SETTINGS=true
ADMIN_MOVED_TO_SETTINGS=true
ADMIN_MODAL_NAVIGATION_REMOVED=true
ADMIN_NAVIGATION_CONSISTENT=true
ADMIN_DESIGN_SYSTEM_UNIFIED=true
ADMIN_USER_LIST_REDESIGNED=true
ADMIN_ACTIONS_PRESERVED=true
ADMIN_AUTHORIZATION_VERIFIED=partial
SERVER_DIAGNOSTICS_ADMIN_ONLY=true
SERVER_DIAGNOSTICS_AUTH_VERIFIED=partial
SERVER_DIAGNOSTICS_STATUS_MODEL_FIXED=true
NINEBOT_TEA_STATUS_VERIFIED=partial
GHIDRA_STATUS_VERIFIED=partial
WORKER_STATUS_VERIFIED=partial
UNAVAILABLE_ROOT_CAUSE_IDENTIFIED=true
FEATURE_PARITY_VERIFIED=partial
IOS_BUILD_PASSED=true
IOS_TESTS_PASSED=true
IPHONE_DEVICE_VERIFIED=false
TESTFLIGHT_READY=false
PRODUCTION_DEPLOYED=false
```
