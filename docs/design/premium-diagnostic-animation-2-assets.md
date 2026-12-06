# Premium Diagnostic Animation 2.3 — Asset-Spezifikation

Stand: 2026-12-06 (Europe/Berlin)

**Freigabestatus:** technisch weiterentwickelt (Display-Clipping + Datenstrom), **keine visuelle Freigabe**.  
Verbindlicher Qualitätsstandard: ursprüngliche fotorealistische PNG-Referenz.

Die Cutaway-Elektronik ist eine **illustrative** Diagnosedarstellung — keine exakte F3-Pro-Teardown-Dokumentation, keine Pinbelegungen, keine Reparaturanleitung.

Caption (Assets / QA): **„Schematische Darstellung — keine Werkstatt-/Teardown-Genauigkeit.“**

## 2.3 — Display-Fix & Datenstrom (Änderungen gegenüber 2.2)

Fahrzeug-Cutaway aus 2.2 **beibehalten** (keine erneute Neugestaltung).

| Thema | Umsetzung |
|---|---|
| Displayglas-BBox | Gemessen am Asset: `0.7197×0.1591×0.1735×0.6956` |
| Clipping | `clipShape(RoundedRectangle)` mit `cornerRadius = screen.width × 0.16` + `.clipped()` |
| Innenabstand | ≥ 7–9 % seitlich (`screenInsetX = 0.09`), Top/Bottom 0.07 / 0.05 |
| Wordmark | `Scooter` weiß + `Check` mint `#6BDBC2`, `HStack(spacing: 0)`, zentriert, skaliert auf `innerW` |
| Statuskarten | Kompakt (Höhe max. 44 pt), abgerundet, CPU / DB / Batterie-SF-Symbols |
| Datenstrom | 3 eng benachbarte Bahnen, ~4,6 s, soft fade + harter Cut vor `receive` (0.7175, links vom Glas) |
| Platinenlicht | Stärkere Controller-/BMS-Impulse (2,5–3,0 s), Batterie nur Kante |
| Studio | Dezente Mint-Reflexion unter Scooter + Empfangsschein am Phone |

## Komponenten-Plausibilität (F-Klasse / Ninebot-Deck-Tendenz)

Quelle: Firmware-Analysten-Briefing. Nur Kategorien und Lagetendenzen — keine gemessene F3-Pro-Geometrie.

| Gruppe | Lage-Tendenz | Confidence | Darstellung |
|---|---|---|---|
| Batteriepack | Längliche Masse im Trittbrett, parallel zur Deckfläche | CONFIRMED_GENERAL | Dunkles Gehäuse; Zellen nur als Textur, keine Zellenzahl als Fakt |
| BMS | Am Pack / Pack-Elektronikzone, nicht frei schwebend | CONFIRMED_GENERAL (Zuordnung); Pose ILLUSTRATIVE_ONLY | Kleine schematische Platine am Packende |
| VCU / Controller | Deck-Hohlraum, eher heckseitig / Motorkabel-Austritt (Lenker rechts ⇒ Heck links) | CONFIRMED_GENERAL (Tendenz); XY ILLUSTRATIVE_ONLY | Eine klar erkennbare Modul-Platine, kein Fantasie-Wald |
| Nabenmotor | Hinterrad-Nabe | CONFIRMED_GENERAL | Äußere Form andeuten; keine Phasenleitungs-Doku |
| Display / BLE | Lenkerkopf / Dashboard | CONFIRMED_GENERAL; Chip-Layout ILLUSTRATIVE_ONLY | Nur Silhouette / dezente Radio-Metapher |

**Verboten:** Pinouts, Steckerbelegungen, Chip-Teilenummern als „echt“, Seidenmasken als Messgenauigkeit, „exakter F3-Pro-Aufbau“.

## Eingebundene Catalog-Assets (provisorisch)

| Asset | Catalog | Rolle | Status |
|---|---|---|---|
| Unified Studio-Szene | `diag_unified_scene` | Ebene 1+2+5, 3072×1728 (hochskaliert aus Generierung) | **Provisorisch** |
| Komponenten-Glow-Maske | `diag_pcb_glow_mask` | Controller/BMS-Impulse, kein Vollakku-Grün | **Provisorisch** |
| Phone-Bezel RGBA | `diag_phone_bezel` | Fallback | **Provisorisch** |
| Scooter Cutaway | `diag_scooter_f3_cutaway` | Fallback | **Provisorisch** |

Native Displayinhalte bleiben ungerastert (SwiftUI).

## Fehlende finale Lieferungen (Design)

### 1. `diag_unified_scene@3x` (Final, Pflicht)

- Native Ausgangsauflösung ≥ **3072 px** Breite (**ohne** Hochskalierung)
- F3-Pro-Seitenprofil, Lenker/Vorderrad rechts
- Partieller Cutaway: länglicher Hauptakku horizontal im Deck, ein Controller-Modul, BMS an Batterie, wenige Kabel, Hubmotor-Andeutung
- Weniger Komponenten, glaubwürdigere Proportionen
- Phone leer (Screen schwarz), gleiche Studiobeleuchtung
- Keine Binary-Ziffern, keine UI, keine Drittlogos
- Hintergrund `#12171C`

### 2. `diag_pcb_glow_mask@3x` (Final, Pflicht)

- Alpha/Mint nur auf Controller-Chips + BMS + dünne Traces
- **Keine** vollständige Akku-Einfärbung
- Pixelgenau zum Cutaway der Unified Scene
- Breite ≥ **2048 px**

### 3. Optional `diag_component_masks`

- Separate Alpha-Masken: `battery`, `controller`, `bms` für präzisere Impulse

## Native Architektur 2.3

- `DiagnosticSceneSpace`: aspect-fit, gemeinsames Koordinatensystem für Scene/Masken/Strom/Display
- Kein `scaledToFill` für die Studiografik
- Display-UI ausschließlich innerhalb der Glas-Maske (kein Überstand über den Bezel)
- DEMO-Zyklus **20 s** (Badge `DEMO`)
- Binärstrom ~**4,6 s**, COMPLETED blendet Strom aus; Ziffern enden am linken Glasrand
- Fortschritt: echte **0 % = leer** (kein Mindest-pt); Quelle `ScooterTransferProgressMapper`

## QA-Artefakte (2.3)

Unter `docs/design/premium-diagnostic-animation-2/`:

- `diag23_full_reading.png` — Gesamtansicht (Layout-Overlay)
- `diag23_phone_detail.png` — Display-Detail
- `diag23_stream_detail.png` — Datenstrom-Detail
- `diag23_vs_png_reference.jpg` — Vergleich zur PNG-Referenz

Native Simulator-Snapshots liefert CI (`diag_snapshot_*.png` via `ImageRenderer`). Layout-Overlays ersetzen die native Bewertung nicht.

## Nicht erlaubt

- GIF / WebView / Video als Ersatzanimation  
- Freischwebende Glow-Kreise  
- Erfundene Fortschrittswerte produktiv  
- Merge / TestFlight vor visueller Freigabe  
- Provisorische Assets als „final freigegeben“ deklarieren  
