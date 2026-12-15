# Integrated Investigation Archive (ScooterCheck 5.1)

Erweitert die bestehende `ProtocolHistoryStore`-Pack-Architektur (kein paralleler Speicher).

## Akte öffnen

Tab **Akten** → Eintrag → `AktenDetailView` mit **Übersicht | Prüfbericht | Rohdaten**.

- Offline / ohne BLE
- PDFKit für archivierte Berichte (kein WebView, kein stilles Regenerieren)
- Rohdaten: strukturierte Register + Original-JSON
- SHA-256-Integrität über `PackIntegrity` mit klarer Hinweiszeile
- Nachträgliche Berichte → `reports/Bericht_v*.pdf` (Original bleibt)

## Layout-Previews

- `akten-overview-tab.png`
- `akten-pdf-tab.png`
- `akten-raw-tab.png`
