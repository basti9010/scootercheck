# ScooterCheck — Full Application Audit & Core Diagnostics Stabilization

**Branch:** `cursor/full-audit-core-stabilize-b100`  
**Stack:** `#168` core-diagnostics-refocus → `#169` nav-cleanup-admin-restore → this PR  
**Baseline tip at branch start:** `e20f9b8` (nav cleanup) atop feature-flag refocus  
**Historischer TF-RC-Bezug:** `b79439bc26a8152ad0708db3af4a6cbe96f3e488` (älter; nicht als Merge-Basis verwendet)

## 1. Executive Summary

ScooterCheck wird auf lesende Fahrzeugdiagnostik mit vier Haupt-Tabs (Home | Prüfen | Akten | Mehr) stabilisiert. Finden-/Radar-/Firmware-Lab bleiben feature-gated aus. Dieser Audit-Stand behebt bestätigte P0/P1-Lücken am Stack-Tip: fehlendes Trennen, Persistenz-Ignoranz beim Verlassen des Berichts, falsche Tab-Zuordnung Auslese→Home, Vehicle-Tabs im Classic-Shell, spekulative FW-/Regionsheuristik, Admin-API-Gates ohne `requireAdmin`.

**TestFlight-Readiness: NO-GO** bis Owner-Freigabe + grünes iOS-CI + manuelle Hardware-/Simulator-Screenshots.

## 2. Fehlerregister

| ID | Prio | Datei | Funktion | Repro | Nachweis | Ursache | Korrektur | Regression | Status |
|----|------|-------|----------|-------|----------|---------|-----------|------------|--------|
| NAV-01 | P0 | ContentView / VehicleChromeHost | Trennen | Verbunden → kein Disconnect in UI | Code: Side-Menu entfernt, kein Ersatz | Intentional disconnect nur im Drawer | Trennen in Header (Classic) + VehicleChromeHost | FullAuditCoreStabilizeTests | **Behoben** |
| NAV-02 | P0 | ContentView | generalTab(for:) | Auslese auf screen.home → Home aktiv | Binding nutzte `.home` | screen.home für Scan-UI | Landing→Home, aktive Suche→Prüfen; phase-Sync | FullAudit… | **Behoben** |
| NAV-03 | P0 | ContentView | ui50BottomChrome | Classic Shell zeigte Vehicle-Tabs | suppressVehicleHost + VehicleChromeTabBar | Falsche Chrome-Wahl | GeneralChromeTabBar im Classic Shell | FullAudit… | **Behoben** |
| DATA-01 | P0 | ContentView | persistCurrentSession / navigateFromMenu | Speichern schlägt fehl, UI verlässt Bericht | persist Rückgabe ignoriert | Fehlender Guard | `announce: true` + `guard … else { return }` | FullAudit… | **Behoben** |
| AUTH-01 | P0 | AdminViews | reload/act/… | Token ohne Admin-Rolle | Nur `auth.token` geprüft | UI-Gate ≠ Call-Site | `requireAdmin()` + `requireServerAuth()` | FullAudit… | **Behoben** |
| EVID-01 | P1 | Tracks.swift | webappFwRegex | FW `1.2.3_X` als Web-Tuning | Regex `…\|X)(` | Lone-X False Positive | Nur `XFW` u. a. | FullAudit unit | **Behoben** |
| EVID-02 | P1 | Tracks.swift | serialRegion | Beliebige `1EF*` → DE | Prefix `1EF` | Spekulative Region | Nur `1EFH`/`1EFC` | FullAudit unit | **Behoben** |
| PRIV-01 | P1 | Info.plist | Usage strings | BLE-Text nennt Radar/Wächter | Plist-Strings | Veraltete Copy | Diagnostik-Text; Location/Camera Keys behalten (Binary) | FullAudit plist | **Behoben** |
| FEAT-01 | P0 | AppFeatureFlags | finden/firmware | — | Flags false + Gates | — | Bereits #168 | AppFeatureFlagsTests | **Bestätigt OK** |
| NAV-00 | P0 | ContentView | Side menu | — | sideMenu entfernt #169 | — | — | NavCleanup… | **Bestätigt OK** |
| UI-01 | P2 | — | Screenshots | Layout-Overlays | Linux-VM ohne iOS-Simulator | Umgebung | Manuell auf Mac | — | **Offen / nicht verifizierbar** |
| TEST-01 | P1 | — | XCUITest | E2E-Szenarien | Kein UITest-Target im Projekt | Historisch nur Unit | Plan dokumentiert; Target fehlt | — | **Offen** |
| HW-01 | P1 | — | BLE Hardware | Echte Geräte | Kein Gerät in Cloud-VM | — | Hardware-Checkliste | — | **Offen** |
| BUILD-01 | P0 | project.pbxproj | Enc2SessionLifecycle ID | CI: missing Enc2SessionLifecycle.swift under Tests | ID-Kollision C2 mit NavCleanupTests (#169) | Doppelte PBX-IDs | Eindeutige IDs E2C2/NAV2/AUD1 | iOS Unit Tests CI | **Behoben** |

### Zählung

| Prio | Gesamt | Behoben | Offen | Bestätigt OK (kein Fix nötig) |
|------|--------|---------|-------|-------------------------------|
| P0 | 7 | 5 | 0 | 2 |
| P1 | 5 | 3 | 2 | 0 |
| P2 | 1 | 0 | 1 | 0 |

## 3. Neue App-Struktur

- **Home** — Idle-Landing / Wiedereinstieg  
- **Prüfen** — Untersuchungs-Hub + aktive Auslese (screen.home ohne Landing) + Ergebnis  
- **Akten** — Archiv  
- **Mehr** — FAQ, Einstellungen, AdminHub (nur `auth.isAdmin`)  
- **Vehicle Chrome** — Live | Gerät | Daten | Analyse | Details bei aktiver Verbindung  

## 4. Erhaltene Kernfunktionen

Lesende BLE-Diagnostik, Geräteidentifikation, Firmwareversionsanzeige, Regionen (bekannte Präfixe), Akten, PDF/JSON-Export, Login/Session, AdminHub unter Mehr.

## 5. Deaktivierte Module (Flags)

Radar, Signalfinder, Gerätewächter, Heatmap/Standort-UI, AR, Firmware-Lab, FW-Import, Server-FW-Analyse — Quellcode erhalten, UI/Deep-Links/Notifications geblocked.

## 6. Sicherheitsprüfung

- Admin-UI: `isAdmin` + Call-Sites `requireAdmin`/`requireServerAuth`  
- Keine Admin-Rechte aus lokalem Flag allein  
- BleWriteGate / Write-Disable Regression bleiben  
- Offline: Server-Calls verweigert mit verständlicher Meldung  

## 7. Performance

Kein neuer Start-Hot-Path. Find-Dienste starten nicht ohne Flag (`configureFindBackgroundServices`, App-Delegate Notification Guards). Keine Mac-Instruments-Messung in dieser VM.

## 8. CI / Tests

- Neue Suite: `FullAuditCoreStabilizeTests`  
- Bestehend: `NavCleanupAdminRestoreTests`, `AppFeatureFlagsTests`, Auth-/BLE-Write-Gates  
- **Simulator-Screenshots:** nicht ausgeführt (Linux Cloud Agent)  
- **Hardware:** nicht ausgeführt → nicht als bestanden markiert  
- **XCUITest:** kein Target — Szenarien in `FULL_AUDIT_XCUI_PLAN.md`

## 9. TestFlight

**NO-GO** — Freigabe Owner + CI grün + visuelle Mac-Validierung erforderlich. Kein Upload, kein Codemagic, kein Prod-Deploy.
