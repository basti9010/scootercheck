# P0 REGION DETECTION · SHU CROSS-VALIDATION · FIRMWARE IDENTITY

**Branch:** `cursor/region-shu-fw-identity-b100`  
**Basis:** `cursor/forensic-parser-evidence-b100` (#144) → `#143` → Integrationslinie `hetzner-deploy-cd-c12-b100`  
**Referenzuntersuchung:** SC-20261201-2902D108 (App 1.0.0 / Build 822)  
**Profil:** Ninebot F3 / F3 Pro D  

## Fehlende Originalexporte

Die drei genannten Dateien waren **im Agent-Workspace / Repository nicht vorhanden**:

1. `ScooterCheck_SC-20261201-2902D108_Daten.json`
2. `ScooterCheck_SC-20261201-2902D108_Bericht.pdf`
3. `ScooterCheck_SC-20261201-2902D108_Rohdaten.pdf`

Es wurden **keine Rohdaten erfunden**. Regressionstests nutzen die im Auftrag **explizit dokumentierten** Hex-/SHU-Werte als synthetische Fixtures (`RegionShuFwIdentityP0Tests`).

---

## A. Regionserkennung

| Aussage | Status | Quelle |
|---------|--------|--------|
| Ursprüngliche Region DE (SN 1EFH…/1EFC…) | LIVE SN + VALIDIERTE Präfix-Referenz | `TrackClassifier.serialRegion` |
| Aktive Region „Europa“ | **Nicht verifiziert** | Kein dokumentiertes lesendes Regionsregister in der F3 Enc2-Karte |
| Konfigurierte Geschwindigkeit 35 km/h | LIVE | `vcu_g3_maxspd` Hex `0023` → 35 |
| Regionsabweichung bestätigt | **Nein** | Aktive Region fehlt → Status „Nicht bestätigt“ |

**Regel:** 35 km/h ≠ Europa. Keine heuristische Regionszuordnung aus dem Limit.

Darstellung: getrennte Facts `serial.region` / `serial.region.active` / `config.speed.limit` / `serial.region.deviation` + Protokollgruppe „Region und Konfiguration“.

---

## B. SHU-Vergleich

| Steuergerät | ScooterCheck (vorher) | SHU | Neu |
|-------------|----------------------|-----|-----|
| VCU | 97.1.87.1 | 1.6.1 | **1.6.1** (2-Byte Preferenz; 4-Byte absurd abgelehnt) |
| MCU | 2.4.0 (bzw. überschrieben durch FB) | 1.5.7 | Primär **2.4.0**; Feedback **1.5.7** getrennt (`fwMcuFeedback`) |
| BLE | 0.4.5 | 0.4.5 | unverändert |
| BMS | 4.1.6.8 | 4.1.6.8 | unverändert |

Board-UIDs / TEA-Cipher aus SHU: **nicht ausgelesen** (keine Flash-/UID-Register in der Read-Map). Darstellung nur, wenn LIVE verfügbar.

---

## C. Firmware

- `g3_mcu_fw` (MCU-Board) = Primärversion  
- `g3_mcu_fw_fb` (VCU 22-18) = Feedback, überschreibt Primär nicht  
- Katalog F3: MCU enthält 2.4.0 und 1.5.7; absurdes `97.1.87.1` entfernt  
- `fw.unknown` nur bei Katalog-Miss — nicht bei Speed/SafeLock  

---

## D. Evidence Engine

- Speed 35 → `speed.limit` (Abweichung) bleibt  
- Kein `fw.unknown` / `fw.custom` bei katalogisierten Versionen  
- Kein `speed.session` aus Limit allein  
- Keine SHU-Methodenattribution ohne unabhängige Marker  
- SN 1EFH↔1EFC: „Technisch kompatibel“, nicht blind „Konsistent/Identisch“  

---

## E. Quality Gates

| Gate | Status |
|------|--------|
| ORIGINAL_REGION_IDENTIFIED | true (Unit) |
| ACTIVE_REGION_READ_VERIFIED | false — kein Register; UI „Nicht verifiziert“ |
| REGION_SOURCE_PROVENANCE_VERIFIED | true (SN vs. nicht aktiv) |
| REGION_CHANGE_DETECTION_VERIFIED | partial (Hinweis ohne Bestätigung) |
| REGION_UNKNOWN_HANDLED | true |
| REGION_SPEED_INDEPENDENCE_VERIFIED | true |
| VCU_VERSION_MAPPING_VERIFIED | true (6101 / 61015701→1.6.1) |
| MCU_VERSION_MAPPING_VERIFIED | true (4002→2.4.0, FB 5701→1.5.7) |
| BLE_VERSION_MAPPING_VERIFIED | true (passt SHU) |
| BMS_VERSION_MAPPING_VERIFIED | true (passt SHU) |
| SHU_CROSS_VALIDATION_PASSED | partial (Versionen; UIDs nicht LIVE) |
| COMPOSITE_VERSION_DECODING_VERIFIED | true |
| BOARD_IDENTIFICATION_VERIFIED | partial (SN/Board-Typen; keine Chip-UID) |
| SERIAL_NUMBER_CONSISTENCY_VERIFIED | true (1EFH↔1EFC) |
| MODEL_CONFIDENCE_HANDLED | partial (keine Confidence-Inflation) |
| FIRMWARE_STATUS_CONSISTENCY_VERIFIED | true |
| SPEED_CONFIGURATION_EVIDENCE_VERIFIED | true |
| METHOD_ATTRIBUTION_GUARDED | true (Unit) |
| EVIDENCE_DOUBLE_COUNTING_PREVENTED | true |
| PDF_JSON_UI_CONSISTENCY_VERIFIED | partial (gleiche Engine / Report-Keys) |
| HISTORICAL_EVIDENCE_PRESERVED | true (Replay mutiert Rohdaten nicht) |
| CROSS_MODEL_REGRESSION_PASSED | partial |
| IOS_BUILD_PASSED | true (CI #146 @ `a07f769`) |
| IOS_TESTS_PASSED | true (CI #146 @ `a07f769`) |
| IPHONE_DEVICE_VERIFIED | blocked |

---

## F. Entwicklung

- Commit HEAD: `a07f769`
- PR: https://github.com/basti9010/scootercheck/pull/146 (Stack auf #144)
- CI: Build & XCTest grün
- Kein Merge / kein Deploy / kein TestFlight  
- Keine Fahrzeugparameter-Schreiben  
