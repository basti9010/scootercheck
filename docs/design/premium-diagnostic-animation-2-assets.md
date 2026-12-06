# Premium Diagnostic Animation 2.2 — Asset-Spezifikation

Stand: 2026-12-06 (Europe/Berlin)

**Freigabestatus:** technisch weiterentwickelt, **keine visuelle Freigabe**.  
Verbindlicher Qualitätsstandard: ursprüngliche fotorealistische PNG-Referenz.

Die Cutaway-Elektronik ist eine **illustrative** Diagnosedarstellung — keine exakte F3-Pro-Teardown-Dokumentation, keine Pinbelegungen, keine Reparaturanleitung.

Caption (Assets / QA): **„Schematische Darstellung — keine Werkstatt-/Teardown-Genauigkeit.“**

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

## Native Architektur 2.2

- `DiagnosticSceneSpace`: aspect-fit, gemeinsames Koordinatensystem für Scene/Masken/Strom/Display
- Kein `scaledToFill` für die Studiografik
- Scene-Anker + Phone-Fraktionen laut UI/UX-Brief 2.2 (`phoneScreen` 0.725×0.155×0.160×0.690; Karten je 0.238 H)
- DEMO-Zyklus **20 s** (Badge `DEMO`)
- Binärstrom ~**4,5 s**, COMPLETED blendet Strom aus
- Fortschritt: echte **0 % = leer** (kein Mindest-pt)

## Nicht erlaubt

- GIF / WebView / Video als Ersatzanimation  
- Freischwebende Glow-Kreise  
- Erfundene Fortschrittswerte produktiv  
- Merge / TestFlight vor visueller Freigabe  
- Provisorische Assets als „final freigegeben“ deklarieren  
