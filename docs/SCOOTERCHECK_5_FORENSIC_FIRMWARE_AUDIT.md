# ScooterCheck 5.0 — Forensic + Firmware Audit (Phase A/F Prep)

**Status:** READ-ONLY audit (docs only)  
**Date:** 2026-12-04  
**Branch intent:** `cursor/sc5-forensic-firmware-audit-96c6`  
**Roles combined:** `.cursor/agents/forensic-expert.md` + `.cursor/agents/firmware-analyst.md`  
**Scope:** Map existing Investigation / Integrity / Dual-Source / ProtocolReport / PDF and FirmwareForensics pipelines; identify reuse for Factory Intelligence + Forensic Intelligence **without new engines**.

---

## Executive verdict

ScooterCheck already has a usable dual-plane evidence stack:

1. **Live BLE integrity** → `IntegrityReading` → `EvidenceEngine` / `IntegrityAnalyzer` → `ProtocolReportDocument` (schema 2) → `ProtocolPDF` / `ForensicReportV4` → `ProtocolHistoryStore` packs.
2. **Imported firmware forensics** → `FirmwareLocalAnalysisPipeline` (+ optional server/Ghidra job) → `FirmwareForensicReport` → Investigation packs → `InvestigationCombinedPDF` / export ZIP.

**Factory Intelligence** and **Forensic Intelligence** for 5.0 should be thin merge/adapters over these surfaces — especially stock catalogs, correlators, quality layers, and export roles — **not** a second analysis engine.

---

## 1. Investigation / Integrity / Dual-Source / ProtocolReport / PDF pipeline

### 1.1 End-to-end traceability (raw → derived → PDF)

```
BleClient.dump (read-only GATT)
    │  IntegrityReading (+ rawRegisters, evidenceSha256, FunBool/live boards, fw*, speeds)
    ▼
IntegrityAnalyzer.analyze / EvidenceEngine.assess
    │  MeasuredFact[], EvidenceAssessment (markers, fingerprint, crossBoard, warnings)
    │  StockFirmwareCatalog.analyze · CustomFirmwareDiff.analyze
    ▼
IntegrityResult + CheckSession
    │
    ├─ ProtocolHistoryStore.save → pack/<protocolNumber>/
    │     session.json · PDF/JSON · PackIntegrity (integrity-manifest.json)
    │
    ├─ ProtocolReportBuilder.build → ProtocolReportDocument (schema 2, 8 Abschnitte)
    │     └─ ProtocolPDF.render / ForensicReportV4.build (projection, no 2nd verdict)
    │
    └─ InvestigationStore.attachReadout(InvestigationReadoutSummary)
          │  optional historyEntryId → later reload of full CheckSession
          ▼
     InvestigationRecord (scooterOnly | firmwareOnly | combined)
          │
          ├─ Firmware attach (FirmwareForensicReport JSON + archived binary)
          ├─ DualSourcePanicCorrelator / FirmwareReadoutMatchCorrelator
          ├─ InvestigationQualityEngine (Phase C layers)
          └─ InvestigationCombinedPDF + InvestigationExportPackage
```

### 1.2 Core modules (absolute paths)

| Stage | Path | Role |
|-------|------|------|
| Live dump | `/agent/repos/scootercheck/ios/ScooterCheck/ScooterCheck/Ninebot/BleClient.swift` | Mutable `@Published reading`; FunBool/boards/registers |
| Diagnostic map | `.../Ninebot/DiagnosticMap.swift`, `.../Xiaomi/XiaomiDiagnosticMap.swift` | Register → `IntegrityReading` |
| Models | `.../Integrity/Models.swift` | `IntegrityReading`, `IntegrityResult`, `CheckSession`, `MeasuredFact` |
| Analyzer | `.../Integrity/Analyzer.swift` | Facts + demo; calls stock catalog |
| Evidence | `.../Integrity/EvidenceEngine.swift` | Markers, `KnowledgeSource`, fingerprint, cross-board |
| Attribution | `.../Integrity/AttributionEngine.swift` | Post-evidence attribution (not a 2nd verdict) |
| Stock catalog (BLE versions) | `.../Integrity/StockFirmwareCatalog.swift` + `StockFirmwareCatalogRemote.swift` | Serie vs custom / not-in-catalog |
| Custom FW diff | `.../Integrity/CustomFirmwareDiff.swift` | Version/parameter diffs vs stock |
| History packs | `.../Integrity/ProtocolHistoryStore.swift` | `session.json` + share artifacts |
| Pack seals | `.../Integrity/PackIntegrity.swift` | SHA-256 manifest verify |
| Report projection | `.../Integrity/ProtocolReportDocument.swift` | 8 sections; `DataQualityItem` |
| PDF / JSON | `.../Integrity/ProtocolPDF.swift` | Prosecutor-facing technical PDF |
| Layperson report | `.../Integrity/ForensicReportV4.swift` | Schema 4 projection from ProtocolReportDocument |
| UI result chrome | `.../Integrity/ResultInvestigationViews.swift` | Same document as PDF/JSON |
| Investigation models | `.../Investigation/InvestigationModels.swift` | Kind/progress/identity/refs |
| Investigation store | `.../Investigation/InvestigationStore.swift` | Index + packs; identity guards; archive |
| Quality | `.../Investigation/InvestigationQualityEngine.swift` | 5 layers; does not replace EvidenceEngine |
| Combined PDF | `.../Investigation/InvestigationCombinedPDF.swift` | §§1–8 combined report |
| Export package | `.../Investigation/InvestigationExportPackage.swift` | Raw vs interpreted roles; ZIP |
| Dual-Source | `.../FirmwareForensics/DualSourcePanicCorrelator.swift` | Phone file ↔ live pattern |
| Readout↔file match | `.../FirmwareForensics/FirmwareReadoutMatchCorrelator.swift` | Model/controller/version/speed checks |

### 1.3 ProtocolReportDocument sections (schema 2)

1. Overview  
2. Identification  
3. Technical groups  
4. Findings (`F-01…`, `ReportEvidenceTier`)  
5. Methodology  
6. **Data quality** (`DataQualityItem` + `ReportDataAvailability`)  
7. Overall assessment  
8. Integrity block (app/parser/catalog versions, evidence SHA-256, fingerprint)

`ForensicReportV4` is a layperson projection of the same document — **no second scoring logic**.

### 1.4 Dual-Source placement

| Consumer | How Dual-Source is fed |
|----------|------------------------|
| `InvestigationCombinedPDF` §6 | `FirmwareReadoutMatchCorrelator` from `InvestigationReadoutSummary` → `FirmwareVehicleContext(fromLiveReadout: true)` |
| `InvestigationCombinedPDF` §7 | Optional `DualSourcePanicAssessment` |
| `InvestigationExportPackage` | Calls `DualSourcePanicCorrelator.assess(forensic:first, reading:nil, profile:nil, …)` — **live side omitted** (see P0) |
| `DualSourceCaseStore` | Last forensic report in `UserDefaults` (global, not investigation-scoped) |

Epistemic rule already encoded in correlators: **imported file ≠ installed vehicle firmware**.

### 1.5 Investigation identity / lineage

- `InvestigationIdentity.compare` — serial / BLE peripheral / model / manufacturer.
- Conflict + `allowIdentityChange` → `comparisonStale = true` + note (append-only notes).
- Compatible re-attach merges missing fields; does not invent values.
- Firmware refs store `subjectSHA256`, archived binary, `serverJobId`, `analysisCompleteness`, `referenceTrust`.
- Quality / review / reanalysis writes are **side artifacts** (`review-package-*.json`, `reanalysis-*.json`); originals not overwritten.

---

## 2. FirmwareForensics hub, orchestrator, server jobs, stock catalog, evidence tiers

### 2.1 Hub → local pipeline → server merge

```
FirmwareForensicsHubView
  mode: fileOnly | withReadout(+ FirmwareVehicleContext)
       ▼
FirmwareForensicsAnalysisView
       ▼
FirmwareLocalAnalysisPipeline.analyze   ← acts as current “orchestrator”
  PackageLoader → CryptoAssessor → BinaryStaticAnalyzer → Scorer
  → FirmwareForensicReport (+ local deepAnalysis stubs / evidence items)
       │
       ├─ offline path: report ready
       └─ optional FirmwareServerAnalysisClient.submit/poll
              JWT / API token + clientId
              Decrypt → extract → Ghidra/functionDiff/stockDiff/YARA/…
              FirmwareLocalAnalysisPipeline.mergingServerResult
       ▼
onReportProduced → FirmwareInvestigationAttach → InvestigationStore.attachFirmwareReport
       ▼
FirmwareForensicPDF / InvestigationCombinedPDF / Export
```

**Note:** Research docs still mention `FirmwareForensicOrchestrator`. On this checkout the production entry is **`FirmwareLocalAnalysisPipeline`** (Cycle-8 Hub). Do not introduce a parallel orchestrator for 5.0 — extend/reuse this pipeline + server merge.

| Module | Path |
|--------|------|
| Hub | `.../FirmwareForensics/FirmwareForensicsHubView.swift` |
| Analysis UI | `.../FirmwareForensics/FirmwareForensicsAnalysisView.swift` |
| Local pipeline | `.../FirmwareForensics/FirmwareLocalAnalysisPipeline.swift` |
| Models / verdict | `.../FirmwareForensics/FirmwareForensicModels.swift` |
| Deep analysis models | `.../FirmwareForensics/FirmwareDeepAnalysisModels.swift` |
| Evidence tiers | `.../FirmwareForensics/FirmwareEvidenceTier.swift` |
| Scorer | `.../FirmwareForensics/FirmwareForensicScorer.swift` |
| PDF | `.../FirmwareForensics/FirmwareForensicPDF.swift` |
| Server client | `.../FirmwareForensics/FirmwareServerAnalysisClient.swift` |
| Job UI status | `.../FirmwareForensics/FirmwareAnalysisJobUIStatus.swift` |
| Attach helper | `.../FirmwareForensics/FirmwareInvestigationAttach.swift` |
| Diagnostics UI | `.../FirmwareForensics/FirmwareServerDiagnosticsView.swift` |

### 2.2 Server jobs (Hetzner / api.tuningscanner.de)

| Concern | Location |
|---------|----------|
| FastAPI app / jobs | `/agent/repos/scootercheck/server/firmware-analysis/app.py` |
| Stock byte-diff | `.../stock_diff.py` (`STOCK_FW_DIR`, sources oem/serial/unknown/case) |
| Reference function catalogs | `.../reference_catalog.py` (`STOCK_FW_DIR/catalogs/<sha256>/`) |
| Completeness | `.../analysis_completeness.py` (`FULL_ANALYSIS` / `PARTIAL_ANALYSIS` / `TRUNCATED` / `FAILED` / `NOT_SUPPORTED`) |
| Function diff / Ghidra | `function_diff.py`, `ghidra_decompile.py`, … |
| Rexzy/community import | `import_rexzy_stock.py`, `alias_rexzy_stock.py` |
| Auth | `job_auth.py` + iOS JWT/API-token paths |

Honesty contract: `FULL_ANALYSIS` = completed recognized function export — **not** proof of whole-firmware coverage.

### 2.3 Evidence tiers (firmware plane)

`FirmwareEvidenceTier`: `muster` | `statisch` | `emuliert` | `live` | `nichtVerifiziert`  
`FirmwareReferenceTrust`: `manufacturerVerified` | `communityLibrary` | `serialProduction` | `unknown`  
(Green identity only when `manufacturerVerified`.)

Classifier: `FirmwareEvidenceClassifier.classify(from: FirmwareDeepAnalysisResult)` — never upgrades tier without a new source.

### 2.4 Stock / reference catalog locations (Factory Intelligence inputs)

| Catalog | Path | What it compares |
|---------|------|------------------|
| Bundled BLE version sets | `ios/.../Integrity/StockFirmwareCatalog.swift` | MCU/VCU/BLE/BMS version strings vs live readout |
| Remote BLE version JSON | `catalogs/stock-firmware.json` (+ GitHub raw URL in `StockFirmwareCatalogRemote`) | Additive merge over bundled; never replaces offline core |
| Server stock images | `STOCK_FW_DIR` default `/var/lib/scootercheck/stock-fw` via `stock_diff.py` | Byte/SHA compare of **decrypted** upload vs oem/serial refs |
| Server function catalogs | `STOCK_FW_DIR/catalogs/<sha256>/` via `reference_catalog.py` | Ghidra export / callgraph beside stock bins |
| Inventory snapshots | `server/firmware-analysis/testdata/.../stock_fw_inventory_snapshot.json` | Test/fixture inventory |
| Admin promote-to-stock | iOS `Auth/AdminViews.swift` + server admin routes | Case job → trusted stock only with explicit promote |

**Policy already present:** `source=case` must not become a stock reference; community/rexzy → `FirmwareReferenceTrust.communityLibrary`.

---

## 3. Reuse points — Factory Intelligence & Forensic Intelligence (no new engines)

### 3.1 Factory Intelligence (stock / OEM baselines)

Reuse as **inputs + trust labels**, not a new matcher:

1. **`StockFirmwareCatalog.analyze`** — already used by Analyzer, EvidenceEngine, Tracks, InvestigationQualityEngine (`Q-REF-*`), CustomFirmwareDiff.  
2. **`StockFirmwareCatalogRemote` + `catalogs/stock-firmware.json`** — online extension with `provenanceLabel`.  
3. **Server `stock_diff.compare_to_stock`** — binary identity vs oem/serial; surface via existing `FirmwareDeepAnalysisResult.stockDiff` / `referenceTrust`.  
4. **`reference_catalog` / `referenceCatalogCoverage`** — already on deep-analysis models + Forensic PDF.  
5. **`FirmwareReferenceTrust` / `allowsGreenIdentity`** — Ampel policy for factory match UI.  
6. **Admin stock promote path** — keep human gate; Factory Intelligence should **read** promoted refs, not auto-trust case uploads.

**Do not build:** a second version catalog, a second stock-diff service, or a “factory score” that bypasses EvidenceEngine.

### 3.2 Forensic Intelligence (merge plane)

Reuse as **thin correlator / packaging layer**:

| Existing | Reuse as |
|----------|----------|
| `DualSourcePanicCorrelator` | Panic/reset pattern facet |
| `FirmwareReadoutMatchCorrelator` | File↔readout facet |
| `CustomFirmwareDiff` | Live custom signals |
| `EvidenceEngine` + `AttributionEngine` | BLE verdict / attribution (unchanged) |
| `InvestigationQualityEngine` | Archive/quality facet (5 layers) |
| `ProtocolReportDocument` / `ForensicReportV4` | Prosecutor document projection |
| `InvestigationExportPackage` roles | Continuous-Intelligence upload prep (`uploadReady`, never auto-upload) |
| `PackIntegrity` | Sealed BLE history packs |
| Designed `CrossSourceCorrelator` (`docs/P1-3_BLE_FIRMWARE_CORRELATION.md`) | Optional facade wrapping the two correlators — still not a new engine |

**Merge rule:** Forensic Intelligence = snapshot of immutable engine outputs + epistemic tags (`confirmed` vs `hypothesis`) + caveats. ZIP/file findings must not raise the main integrity verdict alone.

### 3.3 Explicit non-goals (Phase A/F)

- No second EvidenceEngine / AttributionEngine / LocalAnalysisPipeline.  
- No flash / decrypt-key invention / unlock writes.  
- No silent promotion of community stock to manufacturerVerified.  
- No claiming `InvestigationReadoutSummary` equals full `IntegrityReading` (summary is lossy).

---

## 4. Integrity / data-quality types already present

### 4.1 Protocol / report plane

| Type | File | Purpose |
|------|------|---------|
| `ReportDataAvailability` | `ProtocolReportDocument.swift` | NICHT AUSGELESEN / NICHT UNTERSTÜTZT / NICHT VERFÜGBAR / NICHT VERIFIZIERT / WIDERSPRÜCHLICH / VERFÜGBAR |
| `ReportEvidenceTier` | same | LIVE / VALIDIERTE REFERENZ / INDIZIELL / NICHT BEWERTBAR |
| `ProtocolReportDocument.DataQualityItem` | same | `{ topic, status, detail }` — Abschnitt 6 |
| `ProtocolReportDocument.IntegrityBlock` | same | investigationId, versions, sha256Evidence, sha256Fingerprint, raw refs |
| `KnowledgeSource` | `EvidenceEngine.swift` | manufacturer / referenceVehicle / verifiedModSample / heuristic / unknown |
| `EvidenceClass` | same | Info → starker Manipulationshinweis |
| `EvidenceFact.knownStockMatch` | same | Stock hit flag on facts |
| `EvidenceAssessment.crossBoardIssues` / `unknownRegisters` / `fingerprint` / `warnings` | same | Feed DataQualityItem builder |
| `IntegrityReading.evidenceSha256` | `Models.swift` | Dump integrity hash |
| `PackIntegrityManifest` / `PackIntegrity.VerifyResult` | `PackIntegrity.swift` | History pack seal |
| `ForensicReportV4.MainReport` | `ForensicReportV4.swift` | Layperson + `notDeterminable` from dataQuality |

### 4.2 Investigation quality plane (Phase C)

| Type | Purpose |
|------|---------|
| `InvestigationQualityStatus` | pending → corrected_available (auto ≠ fully validated) |
| `InvestigationQualityLayer` | raw_integrity / parser_validation / plausibility / reference_compare / report_consistency |
| `InvestigationQualitySeverity` | info / warning / error |
| `InvestigationQualityFinding` | Q-RAW / Q-PAR / Q-PLA / Q-REF / Q-REP ids |
| `InvestigationQualityReport` | Persistable; `integrityDigest`; catalogProvenance |

### 4.3 Firmware plane

| Type | Purpose |
|------|---------|
| `FirmwareEvidenceTier` | muster…live / nichtVerifiziert |
| `FirmwareReferenceTrust` | OEM vs community |
| `FirmwareClassifiedFinding` | Tiered finding list |
| `FirmwareEvidenceItem.Verifiability` | confirmed / indicative (package evidence) |
| `FirmwareForensicVerdict` | File-side verdict (not BLE IntegrityResult) |
| `FirmwareAnalysisJobUIStatus` | Local/server job UX |
| Server `analysisCompleteness` | FULL / PARTIAL / TRUNCATED / FAILED / NOT_SUPPORTED |
| `InvestigationExportCompleteness` | FULL / PARTIAL package |
| `InvestigationExportRole` | ble_raw_pdf, firmware_binary_raw, json_evaluation, … |
| `FirmwareVehicleContext.fromLiveReadout` | Epistemic flag for correlators |
| `InvestigationRecord.comparisonStale` | Lineage mutation flag |

### 4.4 Stock match enums

`StockFirmwareCatalog.Match`: `unknownComponent` | `listedStock` | `notInCatalog` | `customMarked` | `documentedOnly`  
(`notInCatalog` ≠ automatic manipulation — QualityEngine already states this.)

---

## 5. Risks if Live session coexists with investigation dumps (P0 forensic)

### P0 — Must harden before Live + Investigation parallel UX

1. **Mutable live `BleClient.reading` vs archived dumps**  
   Single `@Published reading` is reset on new dump (`reading = IntegrityReading()`). A mid-investigation second dump can overwrite the live object while InvestigationStore still points at an older `historyEntryId` / summary. Risk: UI shows live values that no longer match the investigation pack used for PDF.

2. **`DualSourceCaseStore` is global UserDefaults**  
   Last forensic report only; not keyed by investigation/serial. Parallel cases → cross-contamination of Dual-Source UI / nextSteps.

3. **Export Dual-Source called with `reading: nil, profile: nil`**  
   In `InvestigationExportPackage`, Combined PDF §7 Dual-Source is assessed **phone-only** even when a readout summary exists. Prosecutor export can understate panic-reset patterns that §6 file↔readout partially covers. Fix by loading `CheckSession` via `historyEntryId` (or persisted reading) before `assess` — still no new engine.

4. **Lossy `InvestigationReadoutSummary`**  
   Combined PDF builds `FirmwareVehicleContext` without `peakSpeedKmh` / `speedMaxKmh`. Live session has them; archived investigation correlation weakens speed checks while appearing “fromLiveReadout: true”.

5. **Identity switch + stale comparison still renders correlators**  
   `comparisonStale` is labeled in PDF, but ReadoutMatch/Dual-Source still run on new readout + old firmware refs. Risk of presenting a confident §6 match after scooter swap unless UI/export **blocks or forces recompute with explicit stale verdict**.

6. **BLE central exclusivity**  
   `BLECentralCoordinator` exclusive BleClient vs Find/Radar/capability sessions. Live dump + background radar + investigation attach races → partial dumps, empty `rawRegisters`, DataQuality “NICHT VERFÜGBAR” misread as vehicle state.

7. **Live FunBool / boards vs file-only Dual-Source**  
   FunBool and live board probes are dump-time only. If Dual-Source uses a stale forensic + a later “stock-looking” live reading after panic/reset, pattern `panicResetSuspected` is correct — but a concurrent second dump mid-correlation can flip `liveLooksTuned` without versioning the assessment timestamp.

### P1 — Important

- QualityEngine on upsert often runs **without** full `IntegrityReading`/`IntegrityResult` → weak parser/plausibility layers until `refreshQuality`.  
- Server job reuse vs re-run: prefer existing `serverJobId` / archived report JSON (firmware-analyst rule).  
- Remote stock catalog refresh between exams can change `notInCatalog` → listedStock (documented in Phase B); Factory Intelligence must stamp `catalogProvenance` on every assessment (QualityReport already does).  
- Architecture.md still claims Investigation modules “noch nicht” — **stale**; this checkout has them.

### P2 — Hygiene

- `FirmwareForensicOrchestrator` naming drift in research vs `FirmwareLocalAnalysisPipeline` in code.  
- GT3 / some families: `documentedOnly` (no stock entry) — Factory Intelligence must not invent coverage.  
- Community rexzy imports remain untrusted until promote + provenance flags.

---

## 6. Strengths (keep)

- Clear epistemic caveats in correlators, pipeline limits, and Combined PDF.  
- Append-oriented investigation notes; identity guards; SHA archival of firmware.  
- Single report projection path for BLE (`ProtocolReportDocument` → PDF/V4/UI).  
- PackIntegrity seals for history packs.  
- Server completeness vocabulary already honest (`PARTIAL` / unknown true totals).  
- Export roles prepared for Continuous Intelligence without auto-upload.

## 7. Gaps (Phase A/F backlog, reuse-first)

| Gap | Reuse path |
|-----|------------|
| Dual-Source in export ignores live reading | Load session from `historyEntryId` into existing correlator |
| Summary lossy vs full reading | Persist reading snapshot in investigation pack or always resolve history session |
| Global DualSourceCaseStore | Key by investigationId/serial or drop store in favor of investigation refs |
| CrossSource facade not landed | Implement thin wrapper per `docs/P1-3_BLE_FIRMWARE_CORRELATION.md` |
| Live/investigation concurrent UX | Snapshot `IntegrityReading` at attach time; freeze vehicleContext for open investigation |
| Factory trust UI | Drive Ampel from `FirmwareReferenceTrust` + stock_diff provenance only |

---

## 8. Recommended Phase A/F prep order (technical, not calendar)

1. **Freeze evidence snapshots** at investigation attach (reading JSON + firmware report already archived).  
2. **Fix export Dual-Source** to pass reconstructed reading/profile when history pack exists.  
3. **Scope DualSourceCaseStore** or replace with investigation firmwareRefs.  
4. **Factory Intelligence adapter**: read-only facade over StockFirmwareCatalog + server stock_diff/reference_catalog trust fields.  
5. **Forensic Intelligence adapter**: compose DualSource + ReadoutMatch + QualityReport + ProtocolReportDocument integrity block into one assessment DTO (no new scoring).  
6. Only then: Live-session coexistence UX with explicit “live vs archived” banners.

---

## 9. Quick return card

| Item | Answer |
|------|--------|
| **Doc path** | `/agent/repos/scootercheck/docs/SCOOTERCHECK_5_FORENSIC_FIRMWARE_AUDIT.md` |
| **Reuse points** | `StockFirmwareCatalog`(+Remote/JSON), server `stock_diff`/`reference_catalog`, `FirmwareReferenceTrust`, `CustomFirmwareDiff`, `DualSourcePanicCorrelator`, `FirmwareReadoutMatchCorrelator`, `InvestigationQualityEngine`, `ProtocolReportDocument`/`ForensicReportV4`, `InvestigationExportPackage`, `PackIntegrity`, designed `CrossSourceCorrelator` |
| **P0 forensic risks** | Live `BleClient.reading` overwrite; global DualSourceCaseStore; export Dual-Source with `reading:nil`; lossy readout summary (no peak/max); stale comparison after identity change; BLE central races |
| **Stock catalog locations** | `ios/.../StockFirmwareCatalog.swift`; `catalogs/stock-firmware.json`; server `STOCK_FW_DIR` (`stock_diff.py`); `STOCK_FW_DIR/catalogs/<sha256>/` (`reference_catalog.py`) |
