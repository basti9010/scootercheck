# Premium Diagnostic Animation 2.0 — Asset-Spezifikation

Stand: 2026-12-06 (Europe/Berlin)

## Verbindliche Referenzen

- PNG-Mockup (visueller Mindeststandard): Designfreigabe im Ticket
- GIF (nur Bewegungsreferenz, **nicht** in der App)

## App-Assets (eingebunden)

| Asset | Catalog-Name | Ziel | Status |
|---|---|---|---|
| Scooter + Cutaway-Platinen | `diag_scooter_f3_cutaway` | ≥2048 px Breite, RGBA, Lenker rechts, F3-Pro-Optik | **Provisorisch** — generiert + auf 2048 skaliert |
| Smartphone-Gehäuse frontal | `diag_phone_bezel` | Frontal, schmale Ränder, leerer dunkler Screen | **Provisorisch** — generiert |

Native Displayinhalte (Wordmark, Steuergeräte / Fahrzeugdaten / Batteriedaten, Balken) werden **nicht** gerastert — SwiftUI.

## Fehlende / freizugebende Produktions-Assets

Die folgenden Assets müssen vom Design als finale Photoreal-Lieferung kommen, bevor die Animation als „visuell abgenommen“ gilt. Die aktuellen Catalog-Bilder sind Arbeitsplatzhalter in korrekter Architektur, **kein** Ersatz für Studio-/CGI-Finals:

1. **`diag_scooter_f3_cutaway@3x` (Final)**  
   - Photoreal Ninebot F3 Pro Seitenprofil, Lenker/Vorderrad rechts  
   - Partieller Cutaway im Trittbrett mit schematischen Platinen (#6BDBC2-Glow möglich, aber Glow-Animation nativ)  
   - Transparenter Hintergrund (RGBA PNG)  
   - Mindestbreite **3072 px** (Retina-tauglich ohne Hochskalierung)  
   - Keine Logos Dritter, keine Binary-Ziffern, kein Smartphone

2. **`diag_pcb_mask` (optional, empfohlen)**  
   - Alpha-Maske genau über dem Cutaway-Bereich für präzisere Glow-Layer  
   - Gleiche Pixelmaße wie Scooter-Asset

3. **`diag_phone_bezel@3x` (Final)**  
   - Frontal, schwarzes Gehäuse, schmale Ränder  
   - Screen-Fläche **rein schwarz / transparent** für native Overlay-Insets  
   - Höhe ≥ **2400 px**  
   - Kein UI-Inhalt auf dem Screen

## Architektur (nativ)

1. Scooter-Grafik  
2. Platinen (im Scooter-Asset oder separate Maske)  
3. Leuchtmasken (`PCBGlowOverlay` / TimelineView)  
4. Binärstrom (`BinaryDataStreamCanvas`, 3 Bézier-Bahnen, ~3,6 s)  
5. Phone-Gehäuse  
6. Native Fortschritts-UI  

Zustände: `IDLE | SCANNING | CONNECTING | READING | COMPLETED | ERROR`  
Produktiv: Balken nur aus echtem BLE-/Dump-Fortschritt (`ScooterTransferProgressMapper`).

## Nicht erlaubt

- GIF in der App  
- Hochskalierte GIF-Einzelbilder als Gerätegrafik  
- Vektor-/Comic-Scooter als finale Startseiten-Grafik  
- Erfundene Fortschrittswerte
