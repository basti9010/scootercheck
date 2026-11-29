# Phase B — Parser & Interpretation Validation (ZT3)

**Zeit (Europe/Berlin):** 2026-11-29  
**Branch:** `cursor/parser-validation-b100`  
**Bezug:** SC-20261116-8CAC802E / SC-20261116-ABF3F88A (Ninebot ZT3 Pro)  
**Original-Exports:** im Repo **nicht** vorhanden → Analyse aus Code + gemeldeten Werten; Roh-ZIPs nachliefern für End-to-End-Bestätigung.

---

## 1. Vergleich der beiden Auslesungen (Ursachenhypothesen)

| Aspekt | 8CAC802E (14:43) | ABF3F88A (15:18) | Bewertung |
|--------|------------------|------------------|-----------|
| Urteil | auffällig | Serienzustand | Unterschied **nachgewiesen möglich** durch Software |
| Seriennähe | 98/100 | 100/100 | Folge der Marker |
| FW-Katalog | 4 Versionen „nicht im Katalog“ | dieselben Versionen „im Katalog“ | **Sehr wahrscheinlich Software:** Remote-Katalog-Refresh (`StockFirmwareCatalogRemote`) erweitert den Bundled-Katalog zwischen den Läufen |
| vcu_g3_gear | 4 | 3 | Fahrzeug **oder** nur aktueller Modus |
| Speed-Limit | 22 km/h | 22 km/h | unverändert |

### Bestätigt (Code)

1. **`vcu_g3_gear` setzte bisher `gearMode` und `gearMax`.**  
   Aktueller Modus 4 → `gearMax=4` → EvidenceMarker `gear.max` („Zusätzliche Leistungsstufen“), obwohl nur der Betriebsmodus wechselte.  
   → **Softwareinterpretationsfehler (bestätigt).**

2. **`stockMaxGear` für ZT3 Pro war `1` (default).**  
   Jeder Modus ≥2 wirkte als Freigabe-Überschreitung.  
   → **Softwarefehler (bestätigt).** ZT3 hat ab Werk mehrere Stufen → Serien-Max **3**.

3. **Firmware „nicht im Katalog“ ≠ manipuliert.**  
   Katalog ist unvollständig; Remote kann Versionen nachliefern. Urteil darf nicht allein darauf beruhen — Status bleibt `abweichend` in der FW-Faktenzeile, Custom nur bei Custom-/SHU-/WebApp-Kennung.

### Nicht bestätigt ohne Rohdaten

- Ob zwischen 14:43 und 15:18 am Fahrzeug tatsächlich der Modus geändert wurde (4→3): **möglich**, aber nicht zwingend für den Urteilswechsel nötig.  
- Exakte App-/Parser-/Katalog-Versionen der beiden Exports: **not_verified** (Exports fehlen).

**Unterscheidung:** Der beobachtete Urteilswechsel ist **mindestens** durch Softwareinterpretation erklärbar; eine tatsächliche Fahrzeugänderung ist **nicht** als alleinige Ursache nachgewiesen.

---

## 2. Registerkorrekturen

| Register | Problem | Korrektur |
|----------|---------|-----------|
| `dis_speed` / `dis_trip_avg` / rated | Tenths-Skalierung kann Artefakte wie **1413 km/h** erzeugen und Peak verfälschen | Plausibilitätsgrenze ≤99 km/h; sonst „Nicht zuverlässig interpretierbar“; kein Peak-Update |
| `vcu_g3_gear` | Mit Freigabe (`gearMax`) vermischt | Nur `gearMode` |
| `vcu_g3_sgear/egear/dgear` | Freigabe-Quellen | unverändert → `gearMax` |
| `vcu_g3_remain` | Restreichweite | weiterhin `remainKm` |
| `vcu_g3_precise` | fälschlich wie Remaining behandelt | → `odometerKm` (PreciseMileage) |
| ZT3 `stockMaxGear` | 1 | **3** |

EvidenceEngine / BLE-Write / Enc2: **nicht** geändert. Eingriffe nur in Mapping/Skalierung/Profil-Metadaten und Anzeige.

---

## 3. Firmware-Katalog

- Bundled ZT3-Liste bewusst unvollständig.  
- Remote-Merge: **nur additiv**.  
- Gate: `FIRMWARE_CATALOG_CONSISTENCY_VERIFIED=partial` — Konsistenzregel dokumentiert; historische Reanalyse folgt Phase E.

---

## 4. Regressionstests

`ParserValidationZT3Tests` — Speed-Artefakt, Gear-Trennung, ZT3 stockMax, Precise≠Remain, Katalog≠Custom.

---

## Gates (Phase B)

```
PARSER_VALIDATION_COMPLETE=partial
INVALID_SPEED_VALUES_DETECTED=true
REGISTER_MAPPING_VERIFIED=partial
FIRMWARE_CATALOG_CONSISTENCY_VERIFIED=partial
HISTORICAL_VERDICT_DIFF_EXPLAINED=partial
IOS_TESTS_PASSED=not_verified
```
