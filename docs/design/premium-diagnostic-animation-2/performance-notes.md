# Performance / Abnahme 2.3

- Unified Scene ~1.3 MB @ 3072×1728 (provisorisch hochskaliert — nicht final freigegeben)
- Glow mask ~0.4 MB
- DiagnosticSceneSpace aspect-fit — Overlays bleiben ausgerichtet
- Display: gemessene Glas-BBox + RoundedRectangle-Clip; UI-Insets ≥ 8,5 % seitlich
- TimelineView 60 Hz nur aktiv; COMPLETED blendet Stream aus
- Binärstrom ~4,6 s, soft fade vor Empfangspunkt (kein Overdraw auf Statuskarten)
- CI Snapshots: idle/reading/reading_zero/completed/error/demo + iPhone sizes
- Layout-Overlays (`diag23_*.png`) zur Zwischenabnahme; native Bewertung = Simulator/CI
- Visuelle Freigabe ausstehend — kein Merge / kein TestFlight
