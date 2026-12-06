# Premium Diagnostic Animation 2.5 — Asset-Spezifikation

Stand: 2026-12-06 (Europe/Berlin)

**Freigabestatus:** Owner Design-Lock + Chip-Aktivierung technisch umgesetzt — **visuelle Endfreigabe ausstehend**.  
**Referenz:** `diag24_owner_approved_reference.jpg` (unverändert verbindlich).

Caption: **„Schematische Darstellung — keine Werkstatt-/Teardown-Genauigkeit.“**

## Design-Lock

Fotorealistischer Scooter, Perspektive, Batterie, Smartphone-Position, Studio und Komposition **unverändert**. Nur Korrekturen: rechter Chip-Glow, Strom-Ursprung, Digit-Größe, Ghost-Digits, volle Labels.

## Catalog-Assets

| Asset | Größe | Rolle | Status |
|---|---|---|---|
| `diag_unified_scene` | 1774×887 | Clean Scene (ohne eingebrannte Ziffern, Screen schwarz) | Aus Referenz bereinigt |
| `diag_pcb_glow_mask` | 1774×887 RGBA | Zentraler Chip + Spuren | Neu kalibriert |
| `diag_right_chip_glow_mask` | 1774×887 RGBA | **Primärer** rechter Chip-Glow (P0) | Neu |

Aspect **2:1**. Kein Upscale als „Final“ deklarieren.

### Nachforderung

Falls Ghost-Digits/Retusche sichtbar bleiben oder Retina-Schärfe fehlt:

1. Native `diag_unified_scene` ≥ 3072 px — ohne Ziffern/UI  
2. Pixelgenaue Chip-Masken (zentral + rechts)  
3. Optional `diag_phone_receive_mask`

## Anker 2.5

| Anker | Wert |
|---|---|
| `streamOrigin` | `(0.431, 0.689)` |
| `rightChip` | `(0.455, 0.590, 0.070, 0.095)` |
| `receive` | `(0.740, 0.455)` |
| `screen` | `(0.748, 0.085, 0.200, 0.780)` |
| Digits | ~50 % kleiner, 5–7/Bahn, Arc-Length |
| Chip-Pulse | ~2,65–2,8 s Envelope |

## Native Architektur

SwiftUI Canvas/TimelineView, `DiagnosticSceneSpace`, Mapper unverändert, DEMO 20 s, kein GIF/WebView.
