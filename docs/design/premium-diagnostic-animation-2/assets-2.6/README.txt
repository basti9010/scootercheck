SCOOTERCHECK – Grafikpaket 2.6

Die neue Ausgangsgrafik wird byteidentisch und ohne nachträgliche Retusche geliefert. Native Quellauflösung: 1774 × 887 px (2:1), keine Hochskalierung. Die Darstellung ist illustrativ, keine verifizierte Modell-/Teardown-Dokumentation.

Dateien:
- diag_unified_scene.png: unveränderte neue Szene, leeres Smartphone, keine eingebrannten binären Ziffern oder Fortschrittsbalken.
- diag_pcb_glow_mask.png: ganzflächiges RGBA-Overlay, zentraler Chip.
- diag_right_module_glow_mask.png: ganzflächiges RGBA-Overlay, rechtes Metallmodul.
- diag_phone_receive_mask.png: ganzflächiges RGBA-Overlay, Empfang am linken Displayrand.
- diag_phone_ui_clip_mask.png: ganzflächige RGBA-UI-Sicherheitsmaske. Nicht als sichtbare Grafik verwenden.
- diag_scene_anchors.json: gemessene Design-Anker und vorgeschlagene Kurven (Pixel + normiert).
- diag_mask_alignment_preview.jpg: QA-Hilfsbild, nicht als App-Asset verwenden.

Integration: alle Masken sind 1774 × 887 px, im selben Koordinatensystem wie die Szene. Keine unabhängige Skalierung oder Zuschnitt. Leuchtmasken mit Screen-/Additive-Blending und animierter Deckkraft verwenden, ohne die sichtbaren Komponenten zu verdecken. Basislicht im Chip bleibt statisch sichtbar; die Masken modulieren es. Die rechte Modulmaske ist ein zusätzlicher Effekt, keine Aussage über reale Elektronik. UI-Maske nur als Clip verwenden; Kameraaussparung und Metallrahmen erhalten.

Die Asset-Masken sind visuell kalibrierte Hilfsebenen; die exakte native Darstellung und Animation müssen im Simulator geprüft werden. Keine Übernahme alter normierter Ankerwerte aus 2.4/2.5.
