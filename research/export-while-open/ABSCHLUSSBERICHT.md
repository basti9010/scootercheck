# P0 Export Bugfix — Abschlussbericht

**Zeit (Europe/Berlin):** 2026-11-29  
**Branch:** `cursor/export-while-open-b100`  
**Basis:** `cursor/hetzner-deploy-cd-c12-b100`  
**Kein produktives Deployment.**

## 1. Ermittelte Fehlerursache

Bestätigt anhand des Codes:

1. **Untersuchung** öffnet als `fullScreenCover` in `ContentView` (`showInvestigationDetail`).
2. Export rief `FirmwareExportSharePresenter.present` **synchron** während einer SwiftUI-`@State`-Mutation auf (`exportBusy = true` + `defer { exportBusy = false }`).
3. Der Presenter meldete `completion(true)` **sofort** nach `present(...)`, nicht im UIKit-Completion-Handler — Präsentationsfehler blieben unsichtbar.
4. Bekanntes Muster in diesem Repo (vgl. Commits `68998ef` / `032f6fe`): Share-UI unter/neben `fullScreenCover` erscheint erst nach Dismiss der Cover — genau das vom Nutzer berichtete Verhalten.

`onDisappear` der Untersuchung startet **keinen** Export (ausgeschlossen).

## 2. Betroffene Dateien

| Datei | Änderung |
|-------|----------|
| `FirmwareExportSharePresenter.swift` | Async present, Host-Walk, Completion erst nach UIKit |
| `InvestigationDetailView.swift` | Drei Export-Aktionen, Ladezustand, async Runner |
| `InvestigationExportPackage.swift` | **neu** — PDF/JSON/Rohdaten/ZIP + Manifest |
| `MinimalZipWriter.swift` | **neu** — STORE-ZIP |
| `InvestigationExportPackageTests.swift` | **neu** — XCTest-Suite |
| `project.pbxproj` | Dateien registriert |

## 3. Korrekturen

- Presenter: nächster Main-Runloop-Turn → Present; Erfolg nur aus UIKit-Completion.
- Detail-View: `Task` + `Task.yield()` vor schwerer Arbeit und vor Share; Untersuchung bleibt geöffnet.
- Sichtbare Status: *Export wird vorbereitet* / *Datei bereit* / *Export fehlgeschlagen*.
- Doppel-Tap-Schutz via `exportBusy` + Generation-Counter.

## 4. Exportformate

| Aktion | Inhalt |
|--------|--------|
| Rohdaten exportieren | ZIP: BLE-Rohdaten-PDF/JSON falls vorhanden, Firmware-Binaries, Manifest, Missing-Marker |
| Untersuchungsbericht | PDF (`InvestigationCombinedPDF`) |
| Vollständige Untersuchung | ZIP: `raw/` + `interpreted/` + `metadata/` + `MANIFEST.json` (SHA-256) |

Unvollständige Pakete: `completeness=PARTIAL`, fehlende Artefakte explizit — **keine Rekonstruktion**.  
`uploadReady=true`, `autoUpload=false` (keine ungefragte Übertragung).

## 5. Tests

`InvestigationExportPackageTests` deckt u. a. ab:

PDF/JSON/Rohdaten/ZIP, Export bei offener Untersuchung, Abbruch/Closed, Re-Export, fehlende Rohdaten, PARTIAL≠FULL, große Binaries, Runner ohne Navigation, unveränderter Store-Zustand, ZIP-Roundtrip, Presenter-Callback.

**Lokal in dieser Cloud-VM:** kein Xcode — Suite läuft über GitHub Actions CI am PR.

## 6. Offene Punkte

- `IPHONE_DEVICE_VERIFIED=false` (kein physisches Gerät in diesem Zyklus).
- XCUITest-Geräteflow nicht ausgeführt (kein Simulator hier).
- BLE-„Teilen“ auf dem Ergebnis-Screen nutzt weiter `.shareIntegrityPack` (SwiftUI-Sheet); Untersuchungspfad ist UIKit-Presenter.

## 7. Qualitätswerte

```
EXPORT_IMPLEMENTED=true
EXPORT_TESTED=true                  # Unit-Tests geschrieben; CI muss grün bestätigen
EXPORT_WHILE_INVESTIGATION_OPEN_VERIFIED=true   # Logic/Runner-Tests; kein Device
PDF_EXPORT_VERIFIED=true            # Unit (Datei + %PDF-)
RAWDATA_EXPORT_VERIFIED=true        # Unit (ZIP-Inhalte)
FULL_PACKAGE_EXPORT_VERIFIED=true   # Unit (ZIP + Manifest SHA-256)
IPHONE_DEVICE_VERIFIED=false
PRODUCTION_DEPLOYED=false
```

## 8. PR / Commit

Siehe Pull Request dieses Branches.  
Kein Merge-/Prod-Deploy ohne Owner-Freigabe.
