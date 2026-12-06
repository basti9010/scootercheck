# Premium Diagnostic Animation 2.6 — Asset-Spezifikation

Stand: 2026-12-06 (Europe/Berlin)

**Freigabestatus:** Owner-Assets 2.6 integriert — **visuelle Endfreigabe ausstehend**.  
**Paket:** `ScooterCheck_Animation_Assets_2.6.zip` (byteidentisch übernommen).

Caption: **„Schematische Darstellung — keine Werkstatt-/Teardown-Genauigkeit.“**

## Design-Lock

`diag_unified_scene.png` **unverändert** (keine Retusche, kein Upscale, kein Zuschnitt).

Ergänzende Referenz für animierte Elemente: bisherige Owner-Referenz mit Strom/UI.

## Catalog (1774×887, 2:1)

| Asset | Rolle |
|---|---|
| `diag_unified_scene` | Statische Studio-Szene, leeres Display |
| `diag_pcb_glow_mask` | Zentraler Chip |
| `diag_right_module_glow_mask` | Rechtes Metallmodul |
| `diag_phone_receive_mask` | Empfang am Displayrand |
| `diag_phone_ui_clip_mask` | Nur Clip für native UI (nicht sichtbar) |

Anker: `docs/design/premium-diagnostic-animation-2/assets-2.6/diag_scene_anchors.json`  
README: `assets-2.6/README.txt`  
QA-Hilfsbild (kein App-Asset): `assets-2.6/diag_mask_alignment_preview.jpg`

## Native

- Eine Aspect-Fit-Transformation für Scene + alle Masken + Strom + UI  
- Chip-Pulse ~2,7 s; rechtes Modul versetzt  
- 2 Bahnen aus Anchors; Digits ~`0.058·Höhe`; Arc-Length; 5 s  
- Wordmark ≈ 80 % Innenbreite; Karten ≈ 75–80 % Displayhöhe  
- Mapper unverändert; DEMO 20 s; kein GIF/WebView  

## Freigabe

Kein Merge / TestFlight / Prod vor visueller Freigabe.
