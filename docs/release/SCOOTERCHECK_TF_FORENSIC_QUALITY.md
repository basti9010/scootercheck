# ScooterCheck — TestFlight Forensic Quality (§15–§16)

**Role:** forensic-expert · FEATURE FREEZE  
**Policy:** [`docs/FORENSIC_FIRST_POLICY.md`](../FORENSIC_FIRST_POLICY.md)  
**Branch:** `cursor/testflight-readiness-rc-b100` @ `6ca8a8b`  
**Date:** 2026-12-05 (UTC)  
**Scope:** Read-only investigation honesty — no write/tune/flash/unlock guidance

---

## Gate summary

| Gate | § | Status | Device? |
|------|---|--------|---------|
| `MISSING_NE_ZERO_HONEST` | 15 | **PASS** (unit + source) | blocked |
| `STALE_LABELING_WIRED` | 15 | **PASS** (unit + source) | blocked |
| `NO_FALSE_CONFIRMED_MANIPULATION` | 15 | **PASS** (unit + chrome) | blocked |
| `VERDICT_TAXONOMY_HONEST` | 16 | **PASS** (unit + source) | blocked |
| `IPHONE_DEVICE_VERIFIED` | — | **BLOCKED** | owner |
| `P0_INTEGRITY_BUG_FOUND` | — | **FALSE** | — |

**Overall §15–§16:** **PASS** (code/tests) · **PARTIAL** until owner device checklist.

---

## §15 — Missing ≠ 0 · Stale labeling · No false confirmed manipulation

### 15.1 Missing ≠ 0

**Contract:** Gaps stay gaps. Missing / not-read / unsupported / nil never render as numeric `0` evidence.

| Layer | Evidence |
|-------|----------|
| Live chrome | `VehicleModeViews.swift` — header comment *Honesty: missing values render as "—", never fabricated 0*; speed/battery/power/trip/temp use `?? "—"` |
| Diagnostic model | `DiagnosticValue.displayText` returns `quality.germanLabel` when `value == nil` (not `"0"`) |
| Result FactRow | `IntegrityResultChrome.FactRow` — `readingLooksMissing` forces display `"—"` and status `.nichtFeststellbar` |
| Report DQ | `ReportDataAvailability`: `NICHT AUSGELESEN` / `NICHT VERFÜGBAR` / `NICHT UNTERSTÜTZT` / `NICHT VERIFIZIERT` (never invented available) |
| PDF/JSON | `ProtocolPDF` / report document use `"—"` for absent serials and empty fields |

**Tests:** `ScooterCheck5VehicleIntelligenceTests` (`testUnsupportedAndUnavailableHaveNilValue`, `testIsPresentableNumericExcludesStale…`), `ResultIntegrityP0Tests` (temp uncertainty → `.nichtFeststellbar`).

**Status:** **PASS**

### 15.2 Stale labeling

**Contract:** Unexpected BLE drop keeps vehicle context and marks values **Veraltet**; intentional Trennen ends session without leaving a false live state.

| Path | Behavior |
|------|----------|
| `AppNavigationCoordinator.handleUnexpectedDisconnect` | `valuesMarkedStale = true`, interrupt, keep vehicle chrome |
| `intentionalDisconnect` | clear peripheral + clear stale flag → general mode |
| `markLive` | clear stale while still vehicle |
| `DiagnosticValue.markStale` | keeps last value, quality → `.stale`; nil → `.unavailable` |
| `BatteryIntelligenceSnapshot.markAllStale` | flips presentable values to `.stale` without inventing numbers |
| Live UI | subtitle *"Telemetrie veraltet"*; badge *"Veraltet"* when `isStale` |

**Tests:** `testMarkStaleKeepsValueChangesQuality`, `testMarkStaleOnNilValueBecomesUnavailable`, `testBatterySnapshotMarkAllStaleFlipsPresentableValuesToStale`, `testUnexpectedDisconnectKeepsVehicleChromeMarksInterruptedAndStale`, intentional disconnect restores general / not stale.

**Status:** **PASS** (unit). Device smoke in §33 Group B.

### 15.3 No false confirmed manipulation

**Contract:** Indicative / incomplete / not-assessable evidence must not appear as confirmed manipulation.

| Control | Evidence |
|---------|----------|
| Chrome strength | `FindingChrome` — `.notAssessable` → *"Nicht belastbar"*; `.indicative` softens Manipulation wording → *"Indiziell · Prüfung nötig"* |
| FactRow | Missing reading → `.nichtFeststellbar`; never silent Unauffällig |
| Verdict badges | `Theme.verdictBadgeTitle` — no unsupported *"Manipuliert"* string (`ResultInvestigationViews` comment) |
| Elevated limits | DE stock-internal **22 km/h** alone does **not** create limit marker / `.eindeutig` (`ElevatedLimitVerdictTests`) |
| Attribution | Compact facts omit fabricated summary/attribution verdict findings; attribution detail marked heuristisch |
| Correlation | `CorrelationEpistemics` — incomplete sources never `.confirmed` (`CrossSourceCorrelatorTests`) |
| Dual-source / panic | Filename *"panic"* stays unverified hint, not confirmed behavior |

**False-positive prevention suite:** `ElevatedLimitVerdictTests`, `FinalDiagnosticsValidationTests` (diagnostics grades never greenwash), `CompactReportFactsTests`, `ForensicParserEvidenceP0Tests`, `EvidenceExplanationEngineTests`.

**Status:** **PASS** · No P0 false-positive bug found on tip (code change not required).

---

## §16 — Verdict taxonomy honesty

### Taxonomy (engine)

| `VerdictLevel` | Badge / label | Layman intent |
|----------------|---------------|---------------|
| `.stock` | Serienzustand | Nothing conspicuous among checked values |
| `.auffaellig` | Auffällig | Single anomalies — **not** clear proof of change |
| `.hinweise` | Manipulationshinweis(e) | Several converging hints |
| `.eindeutig` | Eindeutige Abweichung / technisch eindeutige Abweichung | Clear technical deviation — still not a legal conviction |

**Legacy decode (migration-safe, no silent invent):** `watch` → `.auffaellig`; `tuned` / `"Manipuliert / getunt"` → `.eindeutig`. Encode uses current raw values only.

### Honesty rules verified

1. Score is Seriennähe (high = unauffällig); verdict follows fixed rules, not score alone.  
2. Forensic Report 4.0 projects engine labels; stock summary avoids manipulation claim (`ForensicReportV4Tests.testStockDemoSummaryAvoidsManipulationClaim`).  
3. Finding IDs match between UI / PDF / JSON (`testPdfJsonUiFindingParityWithV4`).  
4. Evidence tiers `LIVE` / `VALIDIERTE REFERENZ` / `INDIZIELL` / `NICHT BEWERTBAR` remain distinct from overall verdict.  
5. Chrome never upgrades indicative → confirmed.

**Status:** **PASS**

---

## FORENSIC FIRST gate (this deliverable)

```text
FORENSIC FIRST GATE
1. Manipulationserkennung: Documents detection honesty for TF freeze (no new detectors).
2. Nachweisführung: Maps missing/stale/verdict controls to code + XCTest evidence.
3. Aussagekraft: Gaps labeled; missing ≠ 0; indicative ≠ confirmed.
4. False-positive prevention: Elevated-limit / chrome / correlator tests cited; no P0 FP found.
5. Nutzen vs. Komplexität: Docs-only under freeze; no feature expansion.
Decision: SHIP (documentation)
```

---

## Residual / not claimed

- Physical iPhone TestFlight verification (`IPHONE_DEVICE_VERIFIED=false`).  
- Disconnect→stale UI badge on every live tile beyond coordinator + battery snapshot (covered by chrome subtitle + DQ model).  
- Unknown `VerdictLevel` decode string falling through to `.stock` is conservative against false confirmed manipulation; garbage strings remain a residual honesty note (not a TF blocker).

---

## Related artifacts

- `docs/release/SCOOTERCHECK_TF_DATA_QUALITY.md`  
- `docs/release/SCOOTERCHECK_TF_EVIDENCE_EXPORT.md`  
- `docs/release/SCOOTERCHECK_INTERNAL_TESTFLIGHT_TESTPLAN.md` (§33)  
- `docs/SCOOTERCHECK_5_DESIGN_FORENSIC_CHROME.md`
