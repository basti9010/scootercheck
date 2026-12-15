# ScooterCheck — Core Diagnostics Refocus

**Branch:** `cursor/core-diagnostics-refocus-b100`  
**Stand:** 2026-12-05 Europe/Berlin  
**Ziel:** Fokussierte lesende E-Scooter-Diagnostik; Finden/Firmware-Lab über Feature Flags ausgeblendet (Code erhalten).

## Feature Flags (`AppFeatureFlags`)

| Flag | Default | Wirkung |
|------|---------|---------|
| `coreDiagnosticsFocus` | `true` | Produktmodus dokumentiert |
| `findenTabVisible` | `false` | Tab/Drawer/Deep-Links Finden |
| `scooterRadarEnabled` | `false` | Radar-UI + Session |
| `geraetewaechterEnabled` | `false` | Wächter-UI + Hintergrund-Scan |
| `signalFinderEnabled` | `false` | Signal-Finder / Heatmap / AR |
| `radarMapEnabled` | `false` | Radarkarte / Location-Recorder |
| `firmwareLabVisible` | `false` | Firmware-Import/Hub-Karten |
| `firmwareServerAnalysisEnabled` | `false` | Server-Analyse-Settings |
| `firmwareServerDiagnosticsVisible` | `false` | Admin-Serverdiagnose |
| `pedelecAuslesenVisible` | `false` | unverändert |
| `ui50AdaptiveNavigation` | `true` | unverändert |

Wiederaktivieren: einzelne Flags auf `true` setzen (Finden-Tab zusätzlich `findenTabVisible`).

## Navigation

**General:** Home | Prüfen | Akten | Mehr *(Finden entfernt)*  
**Vehicle (unverändert):** Live | Gerät | Daten | Analyse | Details  
Analyse = Bewertung ausgelesener Fahrzeugdaten (nicht Firmware-Datei-Labor).

## Deaktiviert in der produktiven UI

Finden, Radar, Signalfinder, Gerätewächter, Hintergrundortung/Heatmap/Kartenortung, Firmware-Labor, Firmware-Import, Server-Firmware-Analyse, erweiterte Firmware-Forensik-Entry, Emulations-/Serverdiagnose-Oberfläche, zugehörige FAQ/Shortcuts/Deep Links.

## Erhalten

BLE-Verbindung, Identifikation, Modell/SN, Steuergeräte, FW-Versionen (gelesen), Region, Speed-Parameter, Batterie, Zustand, Auffälligkeiten, Plausibilität, Evidenz, Protokolle, Akten, PDF/JSON. Bestehende gespeicherte Untersuchungen bleiben lesbar.

## Berechtigungen / Hintergrund

- Kein Attach von Watch/Radar bei Flags aus; Radar-Session wird beendet.
- `enableWatcher` / `ensureWatchScanRunning` / `ensureRadarScanRunning` / BLE `willRestoreState` respektieren Flags.
- Deep Links `scootercheck://find|radar|watch` werden ignoriert.
- Notification-Taps für bleWatch/bleRadar öffnen keine Finden-UI.
- CTAs „Gerät beobachten“ / „Signal suchen“ / Watcher-Karten nur bei Flags.
- Info.plist-Nutzungsbeschreibungen unverändert (Deklarationen); Runtime-Requests für Find-Module entfallen mit den Flags.
- Keine Löschung von Server-Infrastruktur oder historischen Daten.

## Tests

- `AppFeatureFlagsTests` — Flags und sichtbare Tabs.
- Manuell / CI: Unit-Tests iOS; UI-Validierung wo verfügbar.

## Nächster interner TestFlight

Voraussetzung: Merge dieses Branches nach Freigabe + Signed Preflight mit aktuellem Produkt-SHA. **Kein Upload ohne Owner-Freigabe.**
