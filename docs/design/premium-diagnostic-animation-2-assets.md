# Premium Diagnostic Animation 2.1 — Asset-Spezifikation

Stand: 2026-12-06 (Europe/Berlin)

**Freigabestatus:** technisch verbessert, **keine visuelle Freigabe**.  
Verbindlicher Qualitätsstandard: ursprüngliche fotorealistische PNG-Referenz (Designfreigabe).

## Eingebundene Catalog-Assets (provisorisch)

| Asset | Catalog | Rolle | Status |
|---|---|---|---|
| Unified Studio-Szene | `diag_unified_scene` | Ebene 1+2+5: Scooter + Phone, gemeinsame Beleuchtung | **Provisorisch** (generiert, 2048×1152) |
| PCB-Leuchtmaske | `diag_pcb_glow_mask` | Ebene 3: Glow nur auf Bauteilen/Traces | **Provisorisch** |
| Phone-Bezel (RGBA) | `diag_phone_bezel` | Fallback / Einzelasset, transparenter Hintergrund | **Provisorisch** |
| Scooter Cutaway | `diag_scooter_f3_cutaway` | Fallback-Einzelasset | **Provisorisch** |

Native Displayinhalte (Wordmark, Steuergeräte / Fahrzeugdaten / Batteriedaten, Balken) werden **nicht** gerastert.

## Fehlende finale Lieferungen (Design)

Provisorische Assets **gelten nicht** als freigegeben. Für visuelle Freigabe benötigt:

### 1. `diag_unified_scene@3x` (Final, Pflicht)

- Eine **einzige** CGI-/Studio-Komposition: F3-Pro-Seitenprofil (Lenker rechts) + Smartphone frontal
- Identische Beleuchtung, Perspektive, Farbtemperatur, Bodenreflexion
- Cutaway-Platinen **in** das Trittbrett integriert (schematisch, nicht exakte Doku)
- Phone-Screen **leer** (reines Schwarz) für native Overlay-Insets
- Keine Binary-Ziffern, keine UI-Texte, keine Drittlogos
- RGBA oder opaker Studio-Hintergrund `#12171C`
- Mindestbreite **3072 px** (ohne Hochskalierung)

### 2. `diag_pcb_glow_mask@3x` (Final, Pflicht)

- Alpha-only / Mint-Glow **ausschließlich** auf Chips & Leiterbahnen
- Gleiche Pixelausrichtung wie Cutaway in der Unified Scene
- Keine großen freischwebenden Kreise
- Breite ≥ **2048 px**

### 3. Optional `diag_phone_bezel@3x`

- Nur falls Phone separat komponiert wird
- Transparenter Hintergrund, schmale Ränder, leerer Screen
- Höhe ≥ **2400 px**

## Native Architektur (unverändert fachlich)

1. Unified Scene  
2. Platinen (in Scene)  
3. `PCBChipGlowLayer` (Maske + Chip-Pulse + Trace-Sweep)  
4. Binärstrom (3 enge Bézier-Bahnen, ~4,0 s, größere Ziffern)  
5. Phone-Gehäuse (in Scene)  
6. Native Fortschritts-UI im Screen-Rect  

Zustände: `IDLE | SCANNING | CONNECTING | READING | COMPLETED | ERROR`  
Produktiv: nur `ScooterTransferProgressMapper`. Demo-Loop ausdrücklich mit Badge `DEMO 15s`.

## Nicht erlaubt

- GIF in der App  
- Freischwebende Glow-Kreise  
- Verstreute Binary-Ziffern außerhalb der Bahnen  
- Schwarzer Rechteck-Hintergrund hinter dem Phone  
- Erfundene Fortschrittswerte im produktiven Betrieb  
- Merge / TestFlight vor visueller Freigabe
