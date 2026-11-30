# P0 FORENSIC PARSER & EVIDENCE ENGINE VALIDATION

**Branch:** `cursor/forensic-parser-evidence-b100`  
**Basis:** `cursor/result-integrity-recog-b100` (#143) → Integrationslinie `hetzner-deploy-cd-c12-b100`  
**Referenzuntersuchung:** SC-20261130-4F93E7B5 (App 1.0.0 / Build 822, EvidenceCatalog v13, protocol-report-2.0)  
**Profil:** Ninebot F3 / F3 Pro D  

## Fehlende Originalexporte

Die drei genannten Dateien waren **im Agent-Workspace / Repository nicht vorhanden**:

1. `ScooterCheck_SC-20261130-4F93E7B5_Daten.json`
2. `ScooterCheck_SC-20261130-4F93E7B5_Rohdaten.pdf`
3. `ScooterCheck_SC-20261130-4F93E7B5_Bericht.pdf`

Es wurden **keine Rohdaten erfunden**. Regressionstests nutzen ausschließlich die im Auftrag **explizit dokumentierten** Hex-/Registerwerte als synthetische Fixtures (`ForensicParserEvidenceP0Tests`).

---

## Abhängigkeitsmatrix (Kurz)

| Rohregister | Dekodierung | Fakt | Evidenzmarker | Urteil |
|-------------|-------------|------|---------------|--------|
| `vcu_g3_maxspd` 22-46 | High-Byte km/h | speed.limit / speed.max | `speed.limit` nur wenn > Serien-Intern+1 | Score/Verdict |
| `vcu_g3_edmax` 22-45 | High-Byte km/h | speed.max (max) | — | — |
| `dis_trip_max` 1-24 | tripPeakKmh (Packed lo==0\|\|Δ≤5) | peakSpeedKmh | `speed.peak` / `speed.session` | Verdict |
| `bms_g3_temp` 7-96 | decodeBmsTempDetailed | batteryTempC | temp.battery (Analyzer) | — |
| `g3_vcu_fw` / `g3_vcu_fw4` 22-17 | firmware / firmwareBytes | fwVcu | `fw.unknown` / Katalog | Score |
| SN-Präfix | serialRegion | serial.region | `region.sn` / positive.region | — |

---

## A–E: Fehleranalyse

### 1. 22 km/h als Manipulationshinweis

| Feld | Wert |
|------|------|
| Roh | Hex `1416` → LE-Bytes `14 16` → u16 `0x1614` → High-Byte **22** |
| edmax | `0F14` / Bytes `0F 14` → **20** |
| Alte Ursache | `ratedMaxKmh=20`, Marker bei `limit > rated+1` → 22 → abweichend; Bewertungstext trotzdem „Im Sollbereich“ |
| Fix | `stockInternalLimitKmh=22` (Serie) getrennt von `ratedMaxKmh=20` (Typ); Marker erst > 23; Suspect ≥25; Clear ≥28 |
| Referenz | Commit `a52ff87` / Branch `de-stock-22kmh` (nie integriert) + Auftrag |
| Neue Klasse | 22 = Serien-Internparameter, kein Marker |
| Urteil | Kein `speed.limit` / kein negativer Score aus 22 allein |

### 2. Doppelte Bewertung / Session-Unlock

| Feld | Wert |
|------|------|
| Alte Ursache | `sessionUnlock = hidden \|\| limit≥thr \|\| peak≥thr` + `speed.limit` aus demselben Limit; `markSoftUnlock` auf maxspd |
| Fix | Session nur Peak≥thr oder Hidden ohne Limit/Peak-Erklärung; kein SoftUnlock-Flag aus Persistenz-Limit |
| Evidenz | Kein `speed.session` aus Limit allein |

### 3. Trip-Peak 67 km/h

| Feld | Wert |
|------|------|
| Roh | `36 43` → LE `0x4336` |
| Alte Ursache | High-Byte `0x43=67` ohne Packed-Form-Prüfung |
| Fix | Packed nur wenn lo==0 \|\| \|lo−hi\|≤5 (deckt 0x140F→20); 0x4336/0x3643 (Δ=13) → nil |
| Unsicherheit | Ohne Original-PDF keine Bestätigung der Registersemantik DIS vs. VCU 0x24 |

### 4. Batterietemperatur 0 °C / 4 °C

| Feld | Wert |
|------|------|
| Roh | `14001400` → Bytes `14 00 14 00` |
| Alte Ursache (822) | byte−20 → **0 °C** |
| Fix (#143 + hier) | Absolutbyte wenn Offset unplausibel kalt → **20 °C** (uncertain) |
| Unsicherheit | Dual-Sensor 20/20 hypothetisch; keine OEM-BMS-Spec im Workspace |

### 5. VCU-Firmware 85.1.82.1

| Feld | Wert |
|------|------|
| Roh | `5501` → 1.5.5; `55015201` → falsch 85.1.82.1 via Byte-als-Dezimal |
| Fix | `firmwareBytes`: wenn Komponente >32 → klassisches 2-Byte-`firmware()` der ersten Wortgruppe |
| Katalog | Unbekannt ≠ Custom; Titel „nicht zuverlässig zuordenbar“, niedrigere Confidence |

### 6–8. Region / Score / SHU

- Unknown-Region: kein `positive.region.stock`; Bewertung „Nicht feststellbar“
- SHU-Track: bei Konfidenz &lt;35 % → `trackId.unknown`, Text „Methode nicht bestimmbar“
- Echte Limits ≥25 km/h bleiben `starkerHinweis` / `eindeutig`

---

## Historisches Replay

`IntegrityAnalyzer.analyze(reading:)` / `EvidenceEngine.evaluate(reading:)` werten vorhandene Readings neu aus, ohne Rohregister zu mutieren. Originaluntersuchung SC-20261130-4F93E7B5 im Nutzerarchiv bleibt unverändert; korrigierte Bewertung = neue Auswertung derselben Rohwerte.

---

## Quality Gates

| Gate | Status |
|------|--------|
| SPEED_22_STOCK_BEHAVIOR_VERIFIED | true (Unit, DE/F3) |
| SPEED_TOLERANCE_LOGIC_VERIFIED | true (rated≠stockInternal) |
| SPEED_LIMIT_FALSE_POSITIVE_FIXED | true |
| EVIDENCE_DOUBLE_COUNTING_FIXED | true (session≠limit) |
| SESSION_UNLOCK_INDEPENDENT_EVIDENCE_VERIFIED | true (Unit) |
| TRIP_PEAK_DECODING_VERIFIED | partial (heuristisch; Original-PDF fehlt) |
| BATTERY_TEMPERATURE_DECODING_VERIFIED | partial (Absolutbyte; OEM-Spec fehlt) |
| VCU_FIRMWARE_DECODING_VERIFIED | true (55015201→1.5.5) |
| MODEL_REFERENCE_COMPATIBILITY_VERIFIED | partial (F3-Katalog um beobachtetes VCU 1.5.5 ergänzt) |
| UNKNOWN_FIRMWARE_CLASSIFICATION_FIXED | true |
| REGION_EVIDENCE_CONSISTENCY_VERIFIED | true |
| SHU_ATTRIBUTION_VALIDATED | partial (Konfidenz-Gate; Werkzeugzuordnung abgeschwächt) |
| EVIDENCE_DEPENDENCY_GRAPH_VERIFIED | partial (Dokumentmatrix) |
| OVERALL_VERDICT_RECALCULATED | true (Unit) |
| HISTORICAL_EVIDENCE_PRESERVED | true (Replay mutiert Reading-Rohdaten nicht) |
| FORENSIC_REPLAY_VERIFIED | true (Unit) |
| PDF_JSON_UI_CONSISTENCY_VERIFIED | not_verified (gleiche Engine; kein Export-Diff ohne Dateien) |
| CROSS_MODEL_REGRESSION_PASSED | partial (Max G3 + F3 Unit) |
| IOS_BUILD_PASSED | true (CI #144 @ `0e763c2`) |
| IOS_TESTS_PASSED | true (CI #144 @ `0e763c2`) |
| IPHONE_DEVICE_VERIFIED | blocked |
| PRODUCTION_DEPLOYED | false |

---

## Entwicklung

- Commit HEAD: `0e763c2`
- PR: https://github.com/basti9010/scootercheck/pull/144 (Base #143)
- CI: Build & XCTest grün
- Kein Merge / kein Deploy / kein TestFlight
