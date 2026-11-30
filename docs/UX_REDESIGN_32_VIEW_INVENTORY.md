# ScooterCheck – UX Redesign 3.2 View-Inventur & Konsistenzmatrix

**Zeit (Europe/Berlin):** 2026-11-29  
**Branch:** `cursor/ux-redesign-32-b100`  
**Methode:** Statische SwiftUI-Inventur (`struct …View|Screen|Sheet|Hub|Panel|…`) + Code-Audit Header/Buttons/Spacing.  
**Kein iPhone-Device-Audit** in diesem Lauf.

## Typografie-Hierarchie (verbindlich)

| Stufe | Token | Verwendung |
|-------|-------|------------|
| 1 Seitentitel | `Theme.pageTitle` / `PageTitle` | Unterseiten-Header |
| 2 Abschnitt | `Theme.sectionTitle` | Abschnittsköpfe |
| 3 Unterüberschrift | `Theme.cardTitle` | Karten-/Zeilentitel |
| 4 Fließtext | `Theme.body` | Beschreibungen |
| 5 Technische Werte | `Theme.fieldValue` (+ mono wo nötig) | Register/SN |
| 6 Metadaten | `Theme.meta` | IDs, Zähler |
| 7 Hinweise/Status | `Theme.caption` / `Theme.secondary` | Qualität, Warnungen |
| 8 Kleine Labels | `Theme.badgeFont` / `Theme.fieldLabel` | Chips, Feldlabel |

## Button-Hierarchie

| Rolle | Komponente |
|-------|------------|
| Primär | `ScootPrimaryButton` |
| Sekundär | `ScootSecondaryButton` |
| Tertiär/Outline | `ScootOutlineButton` / Overflow-Menü |
| Chip | `ScootChip` |
| Modal schließen | `ScootToolbarCloseButton` |

**Ziel 3.2:** Keine `.buttonStyle(.bordered*)` in App-Sources (verifiziert: 0 Treffer).

## Spacing

Zentral: `Theme.Space` (`page`/`xl`=18, `cardPadding`/`lg`=12, `listGap`=8, `section`=18).  
Touch: `Theme.Control.buttonMinHeight`=44.

## Navigationsregel

| Kontext | Regel |
|---------|--------|
| Hauptbereich | Custom AppScreen / Hub ohne doppelten System-Titel |
| Unterseite | Zurück-Geste / Chevron; `PageTitle` oder inline `navigationTitle` |
| Modal | `ScootToolbarCloseButton` / „Schließen“ |
| Laufende Untersuchung | Result in nested `NavigationStack`; Session in ContentView |
| Ergebnis | Overview → Findings/Detail → Extended Hub |

## Inventar (Auszug – 51 SwiftUI-Structs)

| View | Datei | Header | Buttons | Spacing |
|------|-------|--------|---------|---------|
| ContentView | ContentView.swift | Custom/hidden nav | Scoot* (Firmware-Forensik) | mixed→Theme |
| ResultOverviewView | ResultInvestigationViews.swift | Score/Verdict Header | NavLinks | Theme.Space |
| ResultFindingsListView | … | PageTitle | — | Theme.Space |
| ResultFindingDetailView | … | navigationTitle (F-ID) | — | Theme.Space |
| ResultExtendedHubView | … | PageTitle | Hub-Rows | Theme.Space |
| InvestigationHubView | InvestigationHubView.swift | PageTitle | Button/Scoot | Theme.Space |
| InvestigationDetailView | InvestigationDetailView.swift | PageTitle | ScootPrimary + Export | Theme.Space |
| BLESearchScreen | BLESearchScreen.swift | Custom | Button | partial Theme |
| BLEWatchListScreen | BLEWatchRadarUI.swift | Custom | Button | Theme.Space |
| RadarMapView | RadarMapView.swift | Custom | — | partial |
| ScooterFinderView | ScooterFinderView.swift | Custom | — | partial |
| SettingsView | SettingsView.swift | PageTitle | — | Theme.Space |
| FAQView | FAQView.swift | PageTitle | — | Theme.Space |
| PrivacyView | PrivacyView.swift | PageTitle | — | Theme.Space |
| FirmwareForensicsHubView | FirmwareForensicsHubView.swift | PageTitle | — | Theme.Space |
| FirmwareForensicsAnalysisView | … | NavStack | ScootPrimary/Secondary | Theme.Space |
| FirmwareServerDiagnosticsView | … | navigationTitle | ScootPrimary/Secondary | Theme.Space |
| FirmwareZipInspectorView | … | navigationTitle | ScootPrimary | Theme.Space |
| UniversalDiagnosisView | UniversalDiagnosisView.swift | navigationTitle | Scoot* (#130) | Theme.Space |
| ProtocolHistoryOverviewView | History/… | Custom | Button | Theme.Space |
| PedelecEvaluationView / Readout | Pedelec/… | PageTitle / navTitle | Button | Theme.Space |
| BleDeviceDetailSheet | AuslesenDeviceViews.swift | toolbar | Scoot* | Theme.Space |
| FinderDeviceDetailSheet | ScooterFinderView.swift | toolbar | Scoot* | Theme.Space |
| SonarRadarView | ScootDesign.swift | — | — | dynamic size |

Vollständige Rohliste: 51 Structs (Generator 3.2). Private Panels (FAQ/Privacy Expandable) mitgezählt.

## Abweichungen (Status nach 3.2-Pass)

| ID | Befund | Status |
|----|--------|--------|
| D32-01 | bordered* in Firmware/ContentView | **behoben** → Scoot* |
| D32-02 | Privacy/FAQ ad-hoc `.system(size:)` | **behoben** → Theme-Tokens |
| D32-03 | Hardcoded chevron 12 ohne Token | **behoben** → `Theme.Icon.chevron` |
| D32-04 | Restliche `.font(.system(size:))` in BLE/Radar/AR | **offen** – teils Icon-Größen/Visuals; kein Massen-Replace |
| D32-05 | Gemischte Header (PageTitle vs navigationTitle) | **partial** – funktional ok; keine Doppel-Titel in M3 |
| D32-06 | Nested Result NavigationStack Device-Risiko | **not_verified** auf Gerät |
| D32-07 | Legacy Button{} in Radar/BLE Listen | **toleriert** – Listenrows, nicht Primäraktionen |
