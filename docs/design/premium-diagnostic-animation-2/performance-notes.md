# Performance / Speicher (Cloud-QA, Linux)

iOS-Simulator war in dieser Cloud-Umgebung nicht verfügbar (kein macOS/Xcode).
Messungen daher:

## Asset-Größe (eingebunden)
- diag_scooter_f3_cutaway.png: ~1.2 MB, 2048×1345 RGBA
- diag_phone_bezel.png: ~0.1 MB, 827×1600 RGBA
- Summe Catalog ~1.3 MB (unkomprimiert im Speicher je nach Decode höher)

## Runtime-Erwartung (SwiftUI)
- TimelineView @ 60 Hz nur bei sichtbarer aktiver Szene (`scenePhase == .active`)
- Gestoppt bei Reduce Motion und Hintergrund
- Canvas Binary-Stream: 3 Bahnen × 8 Partikel = 24 Text-Draws/Frame (leicht)
- PCB-Glow: 3 Radial-Gradients/Frame

## Empfehlung vor Freigabe
Auf Gerät/Simulator messen: Instruments Time Profiler + Allocations während READING 30 s.
Ziel: stabile 60 FPS auf iPhone 12+, RSS-Delta der Animation < 15 MB.
