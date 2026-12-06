# Premium Diagnostic Animation 2.4 — Asset-Spezifikation

Stand: 2026-12-06 (Europe/Berlin)

**Freigabestatus:** Owner-Design-Lock hinterlegt — **visuelle Endfreigabe der nativen Animation ausstehend**.  
**Verbindliche Referenz:** `docs/design/premium-diagnostic-animation-2/diag24_owner_approved_reference.jpg`

Die Cutaway-Elektronik ist eine **illustrative** Diagnosedarstellung — keine Teardown-Dokumentation.

Caption: **„Schematische Darstellung — keine Werkstatt-/Teardown-Genauigkeit.“**

## Design-Lock 2.4

Die Owner-Grafik definiert verbindlich Fahrzeug, Perspektive, Chip, Smartphone, Beleuchtung, Farben, Datenstrom und Komposition. Keine gestalterische Neuinterpretation.

## Catalog-Assets

| Asset | Größe | Rolle | Status |
|---|---|---|---|
| `diag_unified_scene` | **1774×887** (nativ aus Referenz, **nicht** hochskaliert) | Studio + Cutaway, Screen schwarz, Stream weitestgehend entfernt | **Aus Referenz abgeleitet** |
| `diag_pcb_glow_mask` | 1774×887 RGBA | Chip-Leuchtmaske | **Aus Referenz abgeleitet** |

Aspect: **2:1** (`DiagnosticSceneSpace` / `Layout.sceneAspect = 2.0`).

### Asset-Nachforderung (Qualität)

Falls die Streaming-Bahn-Reinigung oder die Auflösung für die Abnahme nicht ausreicht, bitte **nativ** liefern (ohne Upscale):

1. `diag_unified_scene@3x` ≥ **3072 px** Breite — gleiche Komposition, **ohne** binäre Ziffern, **ohne** UI/Balken, Phone-Screen schwarz  
2. `diag_pcb_glow_mask@3x` — Alpha nur auf dem sichtbaren Chip, pixelgenau zur Scene  
3. Optional: getrennte Chip-/Pfad-Hilfslinien als Vektor

Keine weiteren minderwertigen Ersatzgrafiken erzeugen.

## Native Anker (normiert)

| Anker | Wert |
|---|---|
| `streamOrigin` (Chip) | `(0.431, 0.689)` |
| `receive` | `(0.740, 0.455)` |
| `screen` | `(0.748, 0.085, 0.200, 0.780)` |
| Bahnen | 2 parallele Cubics (upper/lower) |
| Digit-Travel | **5.0 s** |
| Chip-Pulse | **~2.7 s** |
| DEMO | **20 s** — 0–3 Chip, 3–9 ECU, 7–14 Fahrzeug, 12–18 Batterie, 18–20 Hold |

## Architektur

- SwiftUI + `Canvas` / `TimelineView`, gemeinsames `DiagnosticSceneSpace`
- Kein GIF / WebView / Video-Ersatz
- Live-Fortschritt: `ScooterTransferProgressMapper`
- DEMO klar gekennzeichnet

## QA

- Owner-Referenz: `diag24_owner_approved_reference.jpg`
- Clean vs Ref: `diag24_ref_vs_clean.jpg`
- CI: native `ImageRenderer` Snapshots (`diag_snapshot_*.png`)

## Nicht erlaubt

- Merge / TestFlight vor visueller Freigabe  
- Fachliche Diagnostik ändern  
- Upscaled Assets als „final“ deklarieren  
