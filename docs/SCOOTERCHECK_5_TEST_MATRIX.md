# ScooterCheck 5.0 — Test Matrix (§26)

**Role:** QA & Security (readonly review)  
**Zeit (Europe/Berlin):** 2026-12-04  
**Baseline tip:** `cursor/shu-deep-readout-b100` @ `edbfc1be007fd281123086c2611dd2c1912b41b4`  
**Work branch:** `cursor/qa-security-test-matrix-692b`  
**Constraint:** Prefer failing tests over silent feature loss. **Never** recommend enabling vehicle BLE writes / flash / unlock / limit changes.

### Provenance of “§26 areas”

The SC5 master prompt’s **§32** (Owner-Driven Design Workflow) is referenced in-repo (`docs/SCOOTERCHECK_5_UI_NAV_CONSTRAINTS.md`, Phase A). The literal master-prompt text for **§26** is **not checked into this tip**. This matrix covers the §26-scoped QA surface used by the SC5-UVI program:

- Design package modules `design/ui-5.0/00`–`11` (IA / product surfaces)
- Security gates (BleWriteGate, Enc2 lifecycle, admin auth, no-write)
- UVI models named by Phase A (capability / quality / telemetry recorder / adaptive chrome / disconnect-stale)

Status values: **PRESENT** = dedicated automated coverage on tip · **PARTIAL** = related suites exist but named target incomplete · **MISSING** = no automated suite for the area on tip.

---

## 1. CI baseline verdict (tip `edbfc1b`)

| Item | Value |
|------|-------|
| Workflow | `iOS Unit Tests` (`.github/workflows/ios-unit-tests.yml`) |
| Run | [47361137184](https://github.com/basti9010/scootercheck/actions/runs/47361137184) |
| Event | `pull_request` on `#150` / `cursor/shu-deep-readout-b100` |
| Workflow conclusion | **`failure`** |
| Job | `Build & XCTest (iOS Simulator)` · conclusion **`cancelled`** · **0 steps executed** |
| Annotations | *“The job was not acquired by Runner of type hosted even after multiple attempts”*; macOS arm64 capacity notice |
| Logs | **Unavailable** (`gh run view --log` / `--log-failed` → no job log) |

**Verdict:** Tip CI is **NOT a red XCTest signal**. It is an **infrastructure CANCELLED** run (runner never acquired). Do **not** claim “tests failed” or “tests passed” for `edbfc1b`. Stack tip has **no green CI proof**. Re-run via `workflow_dispatch` before trusting UVI landings on this tip (Phase A A2).

Related: `server-firmware-tests.yml` did **not** run for this PR path (iOS-only change). Backend auth pytest sources are **absent** on tip (see §3).

---

## 2. Inventory — XCTest (`ios/ScooterCheck/ScooterCheckTests`)

| Metric | Count @ `edbfc1b` |
|--------|-------------------|
| Suite files (`*Tests.swift`) | **73** |
| `func test*` methods | **605** |

### 2.1 Full suite list (alphabetical)

AppFeatureFlagsTests · AttributionEngineTests · AuthCredentialsNormalizerTests · AuthErrorMapperTests · AuthModelsTests · AuthSecurityRegressionTests · AuthSessionPolicyTests · AuthSessionStoreTests · BLEAnalysisCoreTests · BLECapabilityTests · BLECentralCoordinatorTests · BLEIdentificationTests · BleModelHintTests · BLESearchARCoreTests · BLESearchCoreTests · BLESearchMotionCoreTests · BLEWatchRadarTests · BleWriteGateTests · CheckPhotosTests · CompactReportFactsTests · CrossSourceCorrelatorTests · ElevatedLimitVerdictTests · Enc2PairingPasswordTests · Enc2SessionLifecycleTests · EvidenceExplanationEngineTests · FAQCatalogTests · FinalDiagnosticsValidationTests · FirmwareAnalysisJobUIStatusTests · FirmwareDiagnosticsGradeTests · FirmwareForensicsFlowIntegrationTests · FirmwarePackageLoaderTests · FirmwareZipAnalyzerTests · ForensicParserEvidenceP0Tests · ForensicReportV4Tests · G3OdometerScaleTests · IdentifyCommandTests · IntegrationAuthRegressionGateTests · InvestigationCombinedPDFTests · InvestigationExportPackageTests · InvestigationFlowLogicTests · InvestigationQualityEngineTests · InvestigationReviewPackageTests · InvestigationStoreTests · KnownScooterAliasTests · LiveTelemetryTests · NaveeProtocolTests · Navigation40AdminDiagnosticsTests · NavigationRescueTests · PackIntegrityTests · ParserValidationZT3Tests · PeakDisReportBugsTests · PedelecEvaluationTests · PrivacyContentTests · ProtocolHistoryArchiveTests · ProtocolRawDumpPDFTests · ProtocolReportV2Tests · ProtocolSubjectTests · RadarMapTests · RegionShuFwIdentityP0Tests · ResultIntegrityP0Tests · ScooterFinderMathTests · ScooterThumbnailAssetTests · ScooterVerificationTests · ShuDeepReadoutTests · ShuFirmwareDecodeTests · SoftUnlockComboStoreTests · StockFirmwareCatalogRemoteTests · UniversalDiagnosisTests · UXRedesign31M3Tests · UXRedesign32ConsistencyTests · UXRedesign3Tests · VehicleApprovalTests · WriteDisableRegressionTests

### 2.2 Coverage clusters (PRESENT)

| Cluster | Suites (examples) |
|---------|-------------------|
| Auth / admin gate | Auth* · IntegrationAuthRegressionGate · Navigation40AdminDiagnostics · NavigationRescue |
| BLE write deny | BleWriteGate · WriteDisableRegression · IdentifyCommand · BLECapability |
| Enc2 lifecycle | Enc2SessionLifecycle · Enc2PairingPassword |
| Live telemetry (snapshot) | LiveTelemetry · ResultIntegrityP0 (BMS temp) · ShuDeepReadout (G2 live fields) |
| SHU deep / FW decode | ShuDeepReadout · ShuFirmwareDecode · RegionShuFwIdentityP0 · ParserValidationZT3 |
| Investigation / PDF / quality | Investigation* · ForensicReportV4 · ProtocolReportV2 · PackIntegrity · CompactReportFacts |
| Firmware forensics UI/server grades | Firmware* · FinalDiagnosticsValidation · CrossSourceCorrelator |
| Find / radar / AR | BLESearch* · BLEWatchRadar · RadarMap · ScooterFinderMath · BLEIdentification |
| UX / nav contracts | UXRedesign* · Navigation40* · FAQCatalog · PrivacyContent |
| SoftUnlock observational | SoftUnlockComboStore · WriteDisableRegression |

---

## 3. Inventory — backend / server tests

| Location | On tip `edbfc1b`? | Notes |
|----------|-------------------|-------|
| `ios/ScooterCheck/ScooterCheckTests` | **PRESENT** — 73 suites | Primary automated gate (`ios-unit-tests.yml`) |
| `server/firmware-analysis/test_*.py` | **PRESENT** — **45** modules · **~403** `def test_*` | Gate: `server-firmware-tests.yml` (path-filtered; not triggered by pure iOS PR) |
| `backend/tests/` | **MISSING** on tip | Directory empty (pycache only). Sources historically on `cursor/p0-auth-recovery-b100`: `conftest.py`, `test_auth.py` (15), `test_auth_roles.py` (4), `test_secure_startup.py` (3) — **not in `edbfc1b` tree** |
| `services/ai-bridge/tests/` | **MISSING** on tip | No `test_*.py` at this SHA (pycache may exist locally from other envs) |

Server pytest themes (PRESENT): API/JWT auth · path confinement · zip safety · upload SHA-256 · diagnostics routes/worker/TEA/Ghidra · phase22*/23* quality · deploy smoke/manifest · combo policy · plaintext detect.

---

## 4. §26 area matrix (PRESENT / PARTIAL / MISSING)

| ID | §26 area | Status | Evidence / gap |
|----|----------|--------|----------------|
| T26-00 | Design system / Theme contracts | **PARTIAL** | UXRedesign* string/token contracts; no dedicated Theme snapshot suite |
| T26-01 | Home / landing | **PARTIAL** | IntegrationAuth / NavigationRescue source contracts; no home composition unit suite |
| T26-02 | Navigation chrome (Nav 4.0) | **PRESENT** | Navigation40AdminDiagnosticsTests · NavigationRescueTests |
| T26-02b | Adaptive General↔Vehicle chrome switch | **MISSING** | No `AppNavigationCoordinator` / adaptive tab tests on tip (`VehicleIntelligence/` absent @ `edbfc1b`) |
| T26-03 | Live dashboard / LiveTelemetrySnapshot | **PRESENT** | LiveTelemetryTests (+ integrity/BMS helpers) |
| T26-04 | Device / identity / recognition | **PRESENT** | ResultIntegrityP0 · BleModelHint · KnownScooterAlias · ScooterVerification · ScooterThumbnailAsset |
| T26-05 | Battery intelligence (quality-tagged) | **PARTIAL** | Battery facts via ResultIntegrity / LiveTelemetry; no `BatteryIntelligence` / SoH-honesty suite on tip |
| T26-06 | TelemetryRecorder (session + gaps) | **MISSING** | No recorder type/tests on tip; LiveTelemetry poll covered separately |
| T26-07 | Forensics / dual-source / PDF | **PRESENT** | Forensic* · Investigation* · PackIntegrity · Protocol* · CrossSourceCorrelator |
| T26-08 | Expert / deep / SHU readout | **PRESENT** | ShuDeepReadout · ShuFirmwareDecode · ElevatedLimitVerdict · ForensicParserEvidenceP0 |
| T26-09 | Discovery (BLE find / radar / AR) | **PRESENT** | BLESearch* · BLEWatchRadar · RadarMap · BLEIdentification · UniversalDiagnosis · Pedelec* |
| T26-10 | History / Akten / investigation store | **PRESENT** | ProtocolHistoryArchive · InvestigationStore · InvestigationExport* |
| T26-11 | Settings / privacy / FAQ | **PRESENT** | PrivacyContent · FAQCatalog · AppFeatureFlags · Navigation40 (Settings hosts Admin) |
| T26-SEC-1 | BleWriteGate default-deny | **PRESENT** | BleWriteGateTests · WriteDisableRegressionTests |
| T26-SEC-2 | Enc2 session invalidate on disconnect | **PRESENT** | Enc2SessionLifecycleTests |
| T26-SEC-3 | Admin auth / role separation | **PRESENT** (iOS) · **MISSING** (backend tip) | AuthModels/SessionPolicy/Store · AuthSecurityRegression · IntegrationAuth; backend pytest **not on tip** |
| T26-SEC-4 | No-write / SoftUnlock observational | **PRESENT** | WriteDisableRegression · SoftUnlockComboStore · NaveeProtocol forbidden writes |
| T26-UVI-1 | VehicleCapabilityRegistry | **MISSING** | Type + tests absent on tip |
| T26-UVI-2 | DiagnosticValue quality model | **MISSING** | No `DiagnosticValue` / quality enum tests on tip |
| T26-UVI-3 | Disconnect → mark stale | **MISSING** | No coordinator/`markStale` suite on tip; Enc2 invalidate ≠ UI stale badge |
| T26-SRV | Firmware analysis server | **PRESENT** | 45 pytest modules (separate workflow) |

---

## 5. Recommended new tests (concrete) — still no vehicle writes

### 5.1 `VehicleCapabilityRegistry` — **MISSING → add**

Suggested suite: `VehicleCapabilityRegistryTests.swift`

1. `testG3FamilyMarksEnc2NordicAndDeepShfwSupported` — profile `.maxG3` / `.zt3Pro` → `enc2NordicGen2` / `deepShfwMarker` / `liveSpeed` == `.supported`.
2. `testProto2FamilyMarksProto2PlainSupportedEnc2Unsupported` — `.maxG30` / `.ninebotF` → `proto2Plain` supported; `enc2NordicGen2` unsupported.
3. `testXiaomiMarks55AASupportedAndDeepShfwUnsupported`.
4. `testBatterySohAlwaysUnsupported` — **all** profiles → `batterySohReported == .unsupported` (no invented SoH).
5. `testIsUsableTreatsPartialAsUsableUnsupportedAsNot` — `partial` ⇒ true; `unsupported`/`unknown` ⇒ false.
6. `testConfigCapabilityNeverImpliesWritePurpose` — registry may list `configReadOnly`; assert **no** mapping to `BleWritePurpose.vehicleManipulation` (compile/doc assertion + `BleWriteGate.authorize(.vehicleManipulation) == false`).

### 5.2 `DiagnosticValue` quality — **MISSING → add**

Suggested suite: `DiagnosticValueQualityTests.swift`

1. `testLiveFactorySetsVehicleRegisterProvenance`.
2. `testDerivedFactorySetsCalculationProvenance`.
3. `testUnsupportedAndUnavailableHaveNilValue`.
4. `testIsPresentableNumericExcludesStaleUnavailableUnsupportedInvalid`.
5. `testMarkStaleKeepsValueChangesQuality` — live Int → `markStale()` keeps value, quality `.stale`.
6. `testMarkStaleOnNilValueBecomesUnavailable`.
7. `testGermanLabelsNonEmptyForAllCases` — `CaseIterable` round-trip.
8. **Never** assert a path that fabricates SoH without `.derived`/`.estimated` + note.

### 5.3 `TelemetryRecorder` — **MISSING → add**

Suggested suite: `TelemetryRecorderTests.swift` (unit; inject `LiveTelemetrySnapshot`, **no** CBCentral)

1. `testStartStopArchivesSessionWithEndedAt`.
2. `testIngestAppendsLiveSampleAndUpdatesStats`.
3. `testGapThresholdMarksGapAfterPrevious` — two samples > gap threshold ⇒ `gapAfterPrevious`.
4. `testMarkConnectionGapInsertsStaleEmptySampleAndNote` — **no** interpolated speed/V/I.
5. `testDoesNotIngestWhenNotRecording`.
6. `testSampleLimitStopsRecording` — hit max ⇒ stop + note.
7. `testRecorderDoesNotAuthorizeVehicleWrites` — still `BleWriteGate.authorize(.vehicleManipulation) == false` (regression hitch).

### 5.4 Adaptive navigation mode switch — **MISSING → add**

Suggested suite: `AppNavigationCoordinatorTests.swift` (`@MainActor`)

1. `testEnterVehicleModeSwitchesChromeToVehicleAndSelectsLive`.
2. `testSelectVehicleIgnoredWhileGeneralChrome`.
3. `testIntentionalDisconnectRestoresPreviousGeneralTab`.
4. `testIntentionalDisconnectClearsPeripheralAndStaleFlag`.
5. `testUnexpectedDisconnectKeepsVehicleChromeMarksInterruptedAndStale`.
6. `testOfferReconnectOnlyFromInterrupted`.
7. `testMarkLiveClearsStaleOnlyInVehicleMode`.

### 5.5 Disconnect-stale marking — **MISSING → add**

Suggested suite: `DisconnectStaleMarkingTests.swift` (can share file with 5.2/5.4)

1. `testBatterySnapshotMarkAllStaleFlipsPresentableValuesToStale`.
2. `testCoordinatorUnexpectedDisconnectSetsValuesMarkedStaleTrue`.
3. `testCoordinatorIntentionalDisconnectDoesNotLeaveStaleFlagTrue`.
4. `testEnc2InvalidatedImpliesNotAuthenticatedForDump` (existing Enc2 suite — keep; add UI stale **link** test when wiring exists).
5. Assert investigation/PDF artifacts are **not** cleared by stale marking (read-only integrity).

---

## 6. Top missing tests (priority)

| Prio | Gap | Why |
|------|-----|-----|
| **P0** | Tip CI green proof | Run 47361137184 CANCELLED — no XCTest result for `edbfc1b` |
| **P0** | BleWriteGate / WriteDisable stay red-line | Already PRESENT — must remain required checks on every UVI PR |
| **P1** | VehicleCapabilityRegistryTests | UVI capability model shipping without suite ⇒ silent family regressions |
| **P1** | DiagnosticValueQualityTests + disconnect `markStale` | Stale/live confusion is a forensic integrity risk |
| **P1** | TelemetryRecorderTests (gap honesty) | Fake-filled gaps would fabricate evidence |
| **P1** | AppNavigationCoordinator adaptive switch | Wrong chrome on disconnect loses session trust |
| **P2** | Restore `backend/tests` on tip or document permanent removal | Admin JWT role tests only historical |
| **P2** | Theme/home composition smoke | Weak vs design §32 WAITING state |

---

## 7. Explicit non-recommendations

- Do **not** add tests that enable, feature-flag, or “temporarily allow” `BleWritePurpose.vehicleManipulation`.
- Do **not** add SoftUnlock BLE write paths “for coverage”.
- Do **not** treat CANCELLED macOS runner jobs as XCTest failures or successes.
- Do **not** claim SHU/Scootbatt full parity from this matrix.

---

## 8. Paths (deliverables)

| Artifact | Path |
|----------|------|
| This matrix | `docs/SCOOTERCHECK_5_TEST_MATRIX.md` |
| Security baseline | `docs/SCOOTERCHECK_5_SECURITY_BASELINE.md` |
| XCTest root | `ios/ScooterCheck/ScooterCheckTests/` |
| Server pytest root | `server/firmware-analysis/test_*.py` |
| CI workflow (iOS) | `.github/workflows/ios-unit-tests.yml` |
| CI run (tip) | https://github.com/basti9010/scootercheck/actions/runs/47361137184 |
