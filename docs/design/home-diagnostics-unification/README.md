# Home & Diagnostics Unification (ScooterCheck 5.1)

## Navigation

- Tabs: **Prüfen | Akten | Mehr** (Home-Tab entfernt)
- Default: Prüfen = Diagnose-Startseite
- Diagnoseablauf bleibt auf Tab Prüfen: Start → Suche → Verbindung → Auslese → Ergebnis
- Fahrzeug-Chrome bei aktiver Verbindung unverändert

## Startseite (Prüfen)

- Wordmark im App-Chrome
- Dezenter Bluetooth-Status
- Zentrale Fahrzeugdiagnostik-Karte mit statischer ScooterDataTransferView
- Primärbutton „Fahrzeug verbinden“
- Max. 3 zuletzt geprüfte Fahrzeuge, dedupliziert nach SN / BLE-ID (nicht Personenname)
- „Alle anzeigen“ → Akten
- Während echter Auslese: animierte ScooterDataTransferView

## Entfernt

- Separater Home-Tab
- AnimatedSignalWaves auf der Startseite
- Sonar-/Radar-Animationen im Diagnose-Flow
- Separate „Letzte Untersuchungen“-Liste auf der Startseite

## Layout-Previews

Linux-Umgebung ohne iOS-Simulator — Anthrazit-Mint-Layout-Previews der Diagnosezustände:

- `01-start.png` — Startseite
- `02-search.png` — Fahrzeugsuche
- `03-connecting.png` — Verbindung
- `04-dump.png` — Auslesung
- `05-result.png` — Ergebnis (Tab Prüfen aktiv)

Keine historischen Daten werden gelöscht oder zusammengeführt; Deduplizierung betrifft nur die Startseitenübersicht.
