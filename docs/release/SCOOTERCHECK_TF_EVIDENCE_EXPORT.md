# ScooterCheck — TestFlight Evidence Export (§19–§20)

**Role:** forensic-expert · FEATURE FREEZE  
**Policy:** [`docs/FORENSIC_FIRST_POLICY.md`](../FORENSIC_FIRST_POLICY.md)  
**Branch:** `cursor/testflight-readiness-rc-b100` @ `6ca8a8b`  
**Date:** 2026-12-05 (UTC)  
**Scope:** PackIntegrity · PDF · JSON · migration / no investigation data loss

---

## Gate summary

| Gate | § | Status |
|------|---|--------|
| `PACK_INTEGRITY_SEAL_VERIFY` | 19 | **PASS** (unit) |
| `PDF_EXPORT_WHILE_OPEN` | 19 | **PASS** (unit) |
| `JSON_EXPORT_LINEAGE` | 19 | **PASS** (unit) |
| `EXPORT_MANIFEST_SHA256` | 19 | **PASS** (unit) |
| `PARTIAL_EXPORT_HONEST` | 19 | **PASS** (unit) |
| `HISTORY_PACK_SEAL` | 19 | **PASS** (source + PackIntegrityTests) |
| `INVESTIGATION_MIGRATION_SAFE` | 20 | **PASS** (unit) |
| `NO_INVESTIGATION_DATA_LOSS` | 20 | **PASS** (unit) |
| `ORIGINAL_ARTIFACT_PRESERVED` | 20 | **PASS** (unit) |
| `EXPORT_DEVICE_SMOKE` | 19–20 | **BLOCKED** (§33 Group D/E) |

**Overall §19–§20:** **PASS** (code/tests) · device **BLOCKED**.  
**P0 integrity bug requiring code change:** **none found**.

---

## §19 — PackIntegrity / PDF / JSON export

### 19.1 PackIntegrity

`Integrity/PackIntegrity.swift`

| Property | Implementation |
|----------|----------------|
| Algorithm | SHA-256 hex lowercase |
| Manifest | `integrity-manifest.json` (sorted keys, atomic write) |
| Seal set | Canonical pack artifacts; **excludes** the manifest itself |
| Thumbs | `*_thumb.jpg` excluded from hash set |
| Verify | Detects mismatch + missing paths |

**Tests (`PackIntegrityTests`):** stable digest, NIST vector `"abc"`, build/verify round-trip, tamper mismatch, missing file, thumbnail exclusion, sorted-key write.

**History integration:** `ProtocolHistoryStore.sealPack` builds + writes manifest after save (`ensurePack` path). Share/export paths can verify sealed packs.

### 19.2 Investigation export package

`Investigation/InvestigationExportPackage.swift`

| Kind | Contents | Honesty |
|------|----------|---------|
| `.pdfReport` | Untersuchungsbericht PDF | Export while open flag; `%PDF-` header |
| `.jsonEvaluation` | Auswertung JSON + investigationId / firmwareFiles | No silent reconstruction |
| `.rawData` | ZIP raw/ + MANIFEST | Missing BLE marked `PARTIAL` |
| `.fullPackage` | raw/ + interpreted/ + metadata/ + MANIFEST | FULL only when complete; `autoUpload=false` |

Manifest notes (encoded): raw vs interpreted separated; missing artifacts not reconstructed; no automatic server upload.

**Tests (`InvestigationExportPackageTests`):** PDF while open, raw+manifest, JSON, full ZIP SHA match via `PackIntegrity.sha256Hex`, closed investigation flag, re-export distinct files, empty raw fails, PARTIAL never claims FULL, large binary unchanged.

### 19.3 Protocol PDF / JSON / Report 4.0

| Artifact | Tests |
|----------|-------|
| Schema-2 report document | `ProtocolReportV2Tests`, UX redesign consistency |
| Forensic Report 4.0 plaintext | `ForensicReportV4Tests` (6 sections, finding IDs) |
| PDF ↔ JSON ↔ UI finding parity | `testPdfJsonUiFindingParityWithV4` |
| Combined investigation PDF | `InvestigationCombinedPDFTests` |
| Limits text | Combined PDF: non-checkable properties must not count as confirmed findings |

### 19.4 Auth / write safety (export-adjacent)

Exports are read-only packaging of already-captured evidence. `BleWriteGate` remains default-deny for vehicle-affecting purposes (`BleWriteGateTests`) — export must never introduce flash/tune paths.

---

## §20 — Migration / no investigation data loss

### 20.1 Codable migration & legacy verdicts

| Mechanism | Evidence |
|-----------|----------|
| `VerdictLevel` decode | Accepts legacy `watch` / `tuned` / old DE strings → current taxonomy; encode current only |
| `InvestigationRecord` | `decodeIfPresent` for readout, firmwareRefs, notes, progress, comparisonStale, qualityReport |
| Quality report optional | Older archives load without `qualityReport`; engine can attach later |
| Auth token | One-shot UserDefaults → Keychain migration; legacy key string stable (`AuthSecurityRegressionTests`) |

### 20.2 No silent data loss

| Guard | Test / code |
|-------|-------------|
| Corrupt `index.json` → backup, surface `lastLoadError`, do not wipe | `InvestigationStoreTests.testCorruptIndexDoesNotWipeSilently` |
| Identity conflict on attach readout → keep prior serial; explicit replace marks `comparisonStale` | `testIdentityConflictPreventsSilentMerge` |
| Progress never falls behind secured artifacts | `testProgressDoesNotFallBehindArtifacts` |
| Historical session A preserved when B saved for same SN | `ResultIntegrityP0Tests.testSavePersistenceAndSuggestedSubjectAutofill` |
| Reanalysis writes side artifact; `originalArtifactPreserved=true` | `InvestigationReviewPackageTests` + `HistoricalReanalysis` |
| Export does not mutate archived firmware bytes | `testLargeFirmwareBinaryInPackage` |
| Review package is side file only | `writeReviewPackage` |

### 20.3 Persistence floor for TF

- BLE history packs: `session.json` + PDF/JSON/raw + photos + integrity manifest  
- Investigation store: index + per-id packs (firmware binaries, reports, reanalysis/review side files)  
- Quality refresh may update `qualityReport` status to `corrected_available` **without** overwriting original readout/firmware

---

## FORENSIC FIRST gate

```text
FORENSIC FIRST GATE
1. Manipulationserkennung: N/A new detectors — preserves evidence lineage for detection already shipped.
2. Nachweisführung: SHA-256 seals + PDF/JSON parity + missing markers.
3. Aussagekraft: PARTIAL packages labeled; originals not rewritten.
4. False-positive prevention: Export honesty prevents fabricating missing BLE/PDF as complete.
5. Nutzen vs. Komplexität: Freeze docs only; no new export features.
Decision: SHIP (documentation)
```

---

## Residual

- Device share-sheet smoke (AirDrop / Files) not run in this agent environment.  
- Store-level PackIntegrity integration beyond unit seal/verify remains residual (historical OPEN_ISSUES note); unit seal/verify + history seal call path evidenced.  
- Server-side firmware PDF wording alignment out of §19 iOS export scope.

---

## Related

- [`SCOOTERCHECK_TF_FORENSIC_QUALITY.md`](SCOOTERCHECK_TF_FORENSIC_QUALITY.md)  
- [`SCOOTERCHECK_TF_DATA_QUALITY.md`](SCOOTERCHECK_TF_DATA_QUALITY.md)  
- [`SCOOTERCHECK_INTERNAL_TESTFLIGHT_TESTPLAN.md`](SCOOTERCHECK_INTERNAL_TESTFLIGHT_TESTPLAN.md) · Groups D–E
