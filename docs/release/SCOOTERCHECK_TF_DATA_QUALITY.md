# ScooterCheck — TestFlight Data Quality (§15 support)

**Role:** forensic-expert · FEATURE FREEZE  
**Policy:** [`docs/FORENSIC_FIRST_POLICY.md`](../FORENSIC_FIRST_POLICY.md)  
**Branch:** `cursor/testflight-readiness-rc-b100` @ `6ca8a8b`  
**Date:** 2026-12-05 (UTC)  
**Companion:** [`SCOOTERCHECK_TF_FORENSIC_QUALITY.md`](SCOOTERCHECK_TF_FORENSIC_QUALITY.md) (§15–§16)

---

## Gate summary

| Gate | Status | Evidence class |
|------|--------|----------------|
| `DATA_QUALITY_MODEL_IMPLEMENTED` | **PASS** | `DiagnosticValueQuality` + report DQ enum |
| `DQ_MISSING_NE_ZERO` | **PASS** | Live + FactRow + DiagnosticValue |
| `DQ_STALE_QUALITY_TAG` | **PASS** | `.stale` not presentable numeric |
| `DQ_BADGE_EXPLICIT_GAPS` | **PASS** | `DataQualityBadge` / Prüfbericht 2.0 labels |
| `QUALITY_ENGINE_PERSISTED` | **PASS** (unit) | `InvestigationQualityEngine` + store |
| `PARSER_PLAUSIBILITY_BOUNDS` | **PASS** (unit) | peak/temp/region honesty tests |
| `DQ_DEVICE_SMOKE` | **BLOCKED** | §33 Group C |

**Overall data-quality readiness:** **PASS** (code/tests) · device **BLOCKED**.

---

## 1. Diagnostic quality model

`DiagnosticValueQuality` (`VehicleIntelligence/DiagnosticQuality.swift`):

| Case | DE label | Presentable numeric? |
|------|----------|----------------------|
| live / stored / derived / estimated / referenceMatched / unverified | … | **yes** |
| stale / unavailable / unsupported / invalid | Veraltet / Nicht verfügbar / … | **no** |

Rules enforced in code:

- `unavailable` / `unsupported` → `value == nil`  
- `markStale()` keeps last value + quality `.stale`; nil stays `.unavailable`  
- Battery SoH without health register → `.unsupported` (not `0`)  
- Health present → `.unverified` until validated (no greenwash)

**Tests:** `ScooterCheck5VehicleIntelligenceTests` DQ + Battery SoH honesty block.

---

## 2. Report / PDF data-quality surface

`ReportDataAvailability` (Prüfbericht 2.0, shared UI+PDF):

- `NICHT AUSGELESEN` · `NICHT UNTERSTÜTZT` · `NICHT VERFÜGBAR` · `NICHT VERIFIZIERT` · `WIDERSPRÜCHLICH` · `VERFÜGBAR`

`ProtocolReportDocument.dataQualityItems` emits explicit gap topics (empty raw registers, unknown registers, missing firmware/serial) — does **not** invent `VERFÜGBAR` when empty; only emits overall-available when no issues documented.

UI: `DataQualityBadge` + `ResultDataQualityListView`. PDF: `ProtocolPDF.drawV2DataQuality`.

---

## 3. Investigation quality engine

`InvestigationQualityEngine` — five layers (raw, parser, plausibility, reference, report). Status vocabulary includes `corrected_available` and does **not** equate auto-complete with fully validated.

Persistence: optional `InvestigationRecord.qualityReport` via `decodeIfPresent` (backward compatible). Corrupt index → backup, no silent wipe (`InvestigationStoreTests.testCorruptIndexDoesNotWipeSilently`).

**Tests:** `InvestigationQualityEngineTests`, `InvestigationStoreTests`, `InvestigationReviewPackageTests`.

---

## 4. Plausibility & false-positive data rules (freeze baseline)

| Rule | Status | Test / code |
|------|--------|-------------|
| DE stock-internal 22 ≠ manipulation alone | PASS | `ElevatedLimitVerdictTests` |
| Unverified temp spread → nicht feststellbar | PASS | `ResultIntegrityP0Tests` |
| Absolute-byte BMS temp when offset looks cold | PASS | LiveTelemetry / ResultIntegrity |
| Firmware “not in catalog” ≠ manipulated | documented | Phase B parser notes |
| Incomplete correlator sources ≠ confirmed | PASS | `CrossSourceCorrelatorTests` |
| Diagnostics grade: only verified = Funktionsfähig | PASS | `FinalDiagnosticsValidationTests` |

---

## 5. Live session DQ wiring

| Event | DQ outcome |
|-------|------------|
| Live samples flowing | `markLive` → not stale |
| Unexpected disconnect | `valuesMarkedStale` + interrupted; last values retained as stale |
| Intentional Trennen | session ends; no leftover “live” claim |
| Recording gaps | `TelemetryRecorder` gap flag after threshold |

**Honesty caption (Analyse chrome):** deviation alone ≠ manipulation proof; missing/not-read ≠ 0 (`docs/SCOOTERCHECK_5_DESIGN_FORENSIC_CHROME.md`).

---

## 6. Freeze decision

No P0 data-quality integrity bug found requiring code change under FEATURE FREEZE.

```text
FORENSIC FIRST GATE
1. Manipulationserkennung: Surfaces DQ that prevents false suspicion from gaps/stale.
2. Nachweisführung: DQ badges + quality report persist with investigations.
3. Aussagekraft: Explicit availability taxonomy; missing ≠ invented.
4. False-positive prevention: Plausibility + elevated-limit + correlator evidence.
5. Nutzen vs. Komplexität: Audit/docs only.
Decision: SHIP (documentation)
```

---

## Related

- [`SCOOTERCHECK_TF_FORENSIC_QUALITY.md`](SCOOTERCHECK_TF_FORENSIC_QUALITY.md)  
- [`SCOOTERCHECK_TF_EVIDENCE_EXPORT.md`](SCOOTERCHECK_TF_EVIDENCE_EXPORT.md)  
- [`SCOOTERCHECK_INTERNAL_TESTFLIGHT_TESTPLAN.md`](SCOOTERCHECK_INTERNAL_TESTFLIGHT_TESTPLAN.md)
