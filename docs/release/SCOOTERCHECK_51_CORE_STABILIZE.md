# ScooterCheck 5.1 — Core Stabilization & Full Application Audit

**Branch:** `cursor/full-audit-core-stabilize-b100`  
**PR:** https://github.com/basti9010/scootercheck/pull/171  
**Stack:** `#168` → `#169` → `#171`  
**Historischer TF-RC:** `b79439bc26a8152ad0708db3af4a6cbe96f3e488` · Signed Preflight `47531240826`  
**Hinweis:** Merge-Basis ist der aktuelle Stack-Tip, nicht der ältere TF-SHA.

## 1. Executive Summary

ScooterCheck 5.1 reduziert die App auf lesende Diagnostik mit vier Tabs (Home | Prüfen | Akten | Mehr), stellt Admin unter Mehr wieder her, bereinigt Navigation/Persistenz/Evidenz-Heuristiken und vereinheitlicht Fahrzeugbilder (Seitenprofil, Lenker rechts, transparente Hintergründe). Finden/Firmware-Lab bleiben feature-gated aus.

**TestFlight-Readiness: NO-GO** bis Owner-Freigabe, grünes iOS-CI und Mac-Simulator-Screenshots.

## 2. Fehlerregister (Auszug + 5.1-Erweiterungen)

| ID | Prio | Status | Kurz |
|----|------|--------|------|
| NAV-01…03, DATA-01, AUTH-01, BUILD-01 | P0 | Behoben | Trennen, Tab-Mapping, Classic-Tabs, Persist-Guard, requireAdmin, pbx-IDs |
| EVID-01/02, PRIV-01 | P1 | Behoben | FW/Region-Heuristik, BLE-Usage-Text |
| FAQ-01 | P0 | Behoben | FAQCatalogTests an Finden-Flags angepasst (#168 CI) |
| SWIFT-01 | P0 | Behoben | Exhaustive switch `.mehr` |
| IMG-01 | P1 | Behoben | Alle 12 Assets: Flip Lenker rechts + Flood-Fill Transparenz |
| IMG-02 | P1 | Behoben | `Theme.ScooterThumb` + `ScooterModelThumbnail` Presets |
| AKTEN-01 | P1 | Behoben | Modell als Headline, Protokollnr. sekundär, größeres Modellbild |
| SEARCH-01 | P1 | Behoben | Sonar 220→≤96 pt; Start-Hero kompakter |
| MODEL-01 | P1 | Bestätigt (kein stilles Überschreiben) | Akten zeigen `entry.profile` (gespeichert); Widersprüche = historische Parser-Stände |
| UI-01 | P2 | Offen | Vollständige Simulator-Screenshots (Linux-VM) |
| TEST-01 | P1 | Offen | XCUITest-Target fehlt |
| HW-01 | P1 | Offen | Hardware-BLE |
| AUTH-UI-01 | P1 | Behoben | Admin-Entry nutzt `requireAdmin()` (Mehr + Settings) |
| EVID-03 | P0 | Behoben | `WA`/`SH` nicht mehr als Tuning-Marker (Stock-Suffix-Kollision) |
| NAV-P1-HOME | P1 | Behoben | Home-Tab startet keinen Auto-Scan |
| AUTH-FW-01 / SEC-TOK-01 / AUTH-DIAG-01 | P1 | Offen (latent) | Firmware-Admin-Flags aus — vor Re-Enable schließen |
| BLE-RESTORE-01 / BLE-LIVE-RACE-01 | P1 | Offen | CB-Restore-Stop / Live↔Dump-Race |
| EVID-04/05/06 | P1 | Offen | Spekulative Tool-Claims / Report-Tier-Mapping |
| TF-833 | — | Erledigt | Internal TF 1.0.0 (833), Run 47574511773 |

### Zählung (kumulativ 5.1)

| Prio | Behoben | Offen | Bestätigt OK |
|------|---------|-------|--------------|
| P0 | 8 | 0 | 2 |
| P1 | 7 | 2 | 1 |
| P2 | 0 | 1 | 0 |

## 3. Navigationsstruktur

Home | Prüfen | Akten | Mehr · Vehicle: Live | Gerät | Daten | Analyse | Details  
Kein Side-Menu, kein Finden-Tab, Analyse = Datenbewertung (kein Firmware-Lab).

## 4. Deaktiviert / Erhalten

**Aus:** Radar, Signalfinder, Wächter, Heatmap/AR, Firmware-Lab/Import/Serveranalyse.  
**An:** BLE-Auslesen, Identifikation, FW-Versionen, Akten, Export, Auth, AdminHub.

## 5. Fahrzeugbild-Standard

- Lenker/Vorderrad **rechts** (Assets gespiegelt; ohne lesbare Logos auf der Silhouette)
- Transparente Hintergründe (Kanten-Flood-Fill)
- Größen: List 88×72, Akten 96×80, Overview 132×110, Hero 168×140
- Inventar: 12 `scooter_*.imageset` — Preview `/opt/cursor/artifacts/scooter_asset_inventory_dark.png`

## 6. Modellidentifikation

Aktenkarte bindet **gespeichertes** `entry.profile` — keine Live-Neuauflösung beim Listen-Render. Unterschiedliche Modelle bei gleicher SN in Historie sind erwartbar bei früheren Parserständen; stillschweigendes Überschreiben unterbleibt.

## 7. CI

- `#168` rot: FAQ Finden-Erwartung (FAQ-01)  
- `#169` rot: pbx Enc2-Kollision (BUILD-01, auf `#171` gefixt)  
- `#171`: nach SWIFT-01/FAQ-01/IMG-Fixes erneut anstoßen

## 8. Owner-Freigaben nötig

1. Merge-Stack `#168`→`#169`→`#171`  
2. TestFlight-Upload (nach Signed Preflight)  
3. Kein Prod/Hetzner/Codemagic ohne gesonderte Freigabe
