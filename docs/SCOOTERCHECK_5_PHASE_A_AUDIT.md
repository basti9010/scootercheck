# ScooterCheck 5.0 — Phase A Audit

**Cycle lock:** `SC5-UVI`  
**Role:** Project Manager  
**Zeit (Europe/Berlin):** 2026-12-04  
**Work branch:** `cursor/scootercheck-5-uvi-b100`  
**Stack tip (product baseline):** `cursor/shu-deep-readout-b100` @ `edbfc1be007fd281123086c2611dd2c1912b41b4`  
**Repo:** `basti9010/scootercheck`  
**Constraints:** no merge · no TestFlight · no production deploy · no invented SHU/Scootbatt features · no visual redesign

---

## 1. Verdict

ScooterCheck 5.0 **Universal Vehicle Intelligence (UVI)** should start as a **capability + IA scaffolding** program on tip `#150`, not as a visual redesign.

Evidence-backed stack `#140 → #143 → #144 → #146 → #147 → #148 → #149 → #150` already carries Navigation 4.0, result integrity, forensic parser fixes, region/SHU identity, Enc2 pairing clear, ZT3 handshake, thumbs, and SHU deep readout. Docs memory (`PROJECT_STATUS`, `OPEN_ISSUES`, `AGENT_TASK_QUEUE`) is **stale** (still Cycle 5–12 language); treat **code + `gh` PR tips** as source of truth for Phase A.

**Owner-Driven Design Workflow §32 (binding):**

| Allowed now | Forbidden until APPROVED |
|-------------|--------------------------|
| Technical navigation models / TabView scaffolding | Final visual redesign of chrome / brand look |
| Capability registries, session models, quality models | Shipping “5.0 look” without `design/ui-5.0` APPROVED rows |
| Reuse Theme `#12161C`/`#12171C` + accent `#6BDBC2` + Scoot* | Second design language / glow / marketing heroes |
| Docs, audits, read-only BLE extensions of **existing** maps | Inventing undocumented Scootbatt/SHU write or flash features |

`design/ui-5.0/` exists with screen folders + `DESIGN_APPROVALS.md` → **APPROVED screens = 0** → `FINAL_VISUAL_REDESIGN = WAITING`.

Sibling Phase A artifacts already on this branch (as of PM close):

- `docs/SCOOTERCHECK_5_UI_NAV_CONSTRAINTS.md` (IA + §32 gate)
- `docs/SCOOTERCHECK_5_BLE_AUDIT.md` (write-gate / lease / live paths)
- `docs/SCOOTERCHECK_5_IOS_INVENTORY.md` (iOS surface inventory)
- `docs/SCOOTERCHECK_5_FORENSIC_FIRMWARE_AUDIT.md` (forensic/firmware pipeline)

---

## 2. Docs lag vs tip (read first)

| Doc | Claimed stand | Reality @ `edbfc1b` |
|-----|---------------|---------------------|
| `AGENT_TASK_QUEUE.md` | Cycle 6 / multi-agent `a2c9329` | Stack is Nav4 + forensic/SHU line through `#150` |
| `PROJECT_STATUS.md` | Investigation “noch nicht” / ContentView ~2196 | Investigation Hub **present**; ContentView **~2472 LOC** |
| `ARCHITECTURE.md` | Investigation only on unified branch | `Investigation/` + `FirmwareForensics/` **in tree** |
| `OPEN_ISSUES.md` | P0 CI UNVERIFIED; Investigation missing | P0 suites existed; later tips often green; stack open, not merged |
| `P1_CONTENTVIEW_MODULARIZATION.md` | Step 2 BACKLOG | `History/ProtocolHistoryOverviewView.swift` **exists** (Step 2 done); Steps 3–6 still open |
| `NAVIGATION_40_ADMIN_DIAGNOSTICS.md` | PR `#140` tip `83b36ab` | `#140` **MERGED**; merge tip `e92dee86` |

---

## 3. PR stack map (#140, #143–#150)

Base integration line after merges `#140`–`#142`: `cursor/hetzner-deploy-cd-c12-b100` @ `63da44f` (includes Navigation 4.0).

**PR `#145` does not exist** (GitHub number gap).

### 3.1 Chain

```
cursor/hetzner-deploy-cd-c12-b100   (#140 MERGED into this line)
  └─ #143 cursor/result-integrity-recog-b100
       └─ #144 cursor/forensic-parser-evidence-b100
            └─ #146 cursor/region-shu-fw-identity-b100
                 └─ #147 cursor/clear-enc2-pairing-ui-b100
                      └─ #148 cursor/zt3-enc2-handshake-b100
                           └─ #149 cursor/scooter-thumbs-readout-b100
                                └─ #150 cursor/shu-deep-readout-b100 @ edbfc1b
                                     └─ cursor/scootercheck-5-uvi-b100  (SC5-UVI)
```

### 3.2 Tip SHA + CI conclusions

| PR | State | Head branch | Base | Tip SHA | Check-run @ tip | Notes |
|----|-------|-------------|------|---------|-----------------|-------|
| **#140** | **MERGED** | `cursor/navigation-4-admin-diag-b100` | `cursor/hetzner-deploy-cd-c12-b100` | `e92dee869c` | **SUCCESS** | iOS `46361252340` + Server `46361252338` |
| **#143** | OPEN | `cursor/result-integrity-recog-b100` | `cursor/hetzner-deploy-cd-c12-b100` | `5b2a2a0dc3` | **SUCCESS** | iOS `46413393715` |
| **#144** | OPEN | `cursor/forensic-parser-evidence-b100` | `#143` | `91367257df` | **SUCCESS** | iOS `46458386119` |
| **#145** | — | — | — | — | — | **No PR** |
| **#146** | OPEN | `cursor/region-shu-fw-identity-b100` | `#144` | `25881fac9e` | **CANCELLED** | Job not acquired (macOS runner capacity). Workflow conclusion `failure`. Last tip-adjacent **SUCCESS:** `a07f769e3a` / `46675982842` |
| **#147** | OPEN | `cursor/clear-enc2-pairing-ui-b100` | `#146` | `20ef224dcd` | **CANCELLED** | Runner not acquired. **No SUCCESS on tip SHA.** Child `#148` later **SUCCESS** (implies compile set OK as ancestor of green tip) |
| **#148** | OPEN | `cursor/zt3-enc2-handshake-b100` | `#147` | `a9b0c7a4ce` | **SUCCESS** | iOS `47355395235` |
| **#149** | OPEN | `cursor/scooter-thumbs-readout-b100` | `#148` | `5bc6e6f57f` | **SUCCESS** | iOS `47357977042` |
| **#150** | OPEN | `cursor/shu-deep-readout-b100` | `#149` | `edbfc1be00` | **CANCELLED** | Runner not acquired. **Tip never green.** Prior SHAs on branch also cancelled |

### 3.3 CANCELLED vs SUCCESS (important)

`ios-unit-tests.yml` uses `concurrency: cancel-in-progress: true`, but the tip failures above are **not** “tests red”:

> Annotation: *“The job was not acquired by Runner of type hosted even after multiple attempts”*  
> Check-run conclusion: **`cancelled`** · Workflow conclusion: **`failure`**

Do **not** treat `#146` / `#147` / `#150` tip CANCELLED as XCTest regressions without a completed job. P0 risk: **stack tip `#150` has no green CI proof**.

---

## 4. Module inventory (paths @ tip)

Counts are Swift files under `ios/ScooterCheck/ScooterCheck/` unless noted.

| Module | Primary paths | Scale / role |
|--------|---------------|--------------|
| **ContentView** | `ContentView.swift` (~2472 LOC) | App shell: `AppScreen` (home/result/overview/find/pedelec/investigate), BLE auslesen orchestrator, side menu, live card |
| **ScootNavigation** | `ScootNavigation.swift` (~61 LOC) | Interactive pop + page animation helpers — **not** the screen router |
| **LiveTelemetry** | `Ninebot/LiveTelemetry.swift` | `LiveTelemetrySnapshot` — speed/batt/V/I/W/temps from `DiagnosticMap` |
| **BleClient** | `Ninebot/BleClient.swift` (~2676 LOC) | Sole Enc2/NB session client; dumps + live poll |
| **BleWriteGate** | `Ninebot/BleWriteGate.swift` | Default-deny; allowlist: enc2Auth / identifyFind / capabilityAlert / NordicLed; `allowVehicleManipulation = false` |
| **BLECentralCoordinator** | `BLEIdentity/BLECentralCoordinator.swift` | Central lease vs secondary scanners |
| **DiagnosticMap** | `Ninebot/DiagnosticMap.swift` (~873 LOC) | Register maps / specs for G3·G2·D·Proto2 families |
| **ShuDeepReadout** | `Ninebot/ShuDeepReadout.swift` (~252 LOC) + tests | Read-only SHFW marker, UIDs, AirLock raw, FunBool, cells — **no flash / no AirLock pair / no writes** |
| **Investigation** | `Investigation/*` (11 files, ~3.2k LOC) | Hub/Detail/Store/CombinedPDF/Quality/Export/Review |
| **Integrity** | `Integrity/*` (23 files, ~11.4k LOC) | Analyzer, Evidence, PDF, PackIntegrity, History store, ForensicReportV4, SoftUnlock observational |
| **FirmwareForensics** | `FirmwareForensics/*` (23 files, ~7.8k LOC) | Hub, local/server pipeline, DualSource + ReadoutMatch correlators, diagnostics UI |
| **Correlation** | `Correlation/CrossSourceCorrelator.swift` (+ models) | P1-3 ZIP↔BLE MVP |
| **RadarMap** | `RadarMap/*` (+ `BLEWatchRadar*`, `BLERadarSession`) | Map recorder/store/view; watch radar |
| **Auth / Administration** | `Auth/*` (11+ files) | Gate, session, keychain; Admin push from Settings (Nav 4.0); Serverdiagnose |
| **UniversalDiagnosis** | `UniversalDiagnosis/*` (8 files) | Profile registry, detection, GATT reader, read-only engine, Navee |
| **Pedelec** | `Pedelec/*` (3 files) | Evaluation core + views (feature-flagged) |
| **BLEIdentity** | `BLEIdentity/*` (10 files) | Identify + capability + GATT deep analysis |
| **History extract** | `History/ProtocolHistoryOverviewView.swift` | P1-2 Step 2 done |
| **Auslesen leaves** | `Auslesen/AuslesenDeviceViews.swift` | P1-2 Step 1 done |
| **VehicleIntelligence (WIP)** | untracked sibling WIP on disk | Not part of tip; do not invent features here without PM intake |

Hard reuse rules for UVI: **one** `BleClient`, **one** write gate, **no** second CBCentralManager diagnosis stack, ZIP ≠ installed FW.

---

## 5. Architecture snapshot (5.0 target layering)

```
SwiftUI chrome (Nav 4.0 today → optional TabView scaffold under §32)
        │
        ├── Find / Radar / AR / Map          (discovery)
        ├── BleClient + BleWriteGate         (single session, read-only policy)
        ├── DiagnosticMap + LiveTelemetry + ShuDeepReadout
        ├── Integrity + Investigation + FirmwareForensics + Correlation
        ├── UniversalDiagnosis + Pedelec
        └── Auth / Administration / Server diagnostics
```

UVI Phase A does **not** replace these engines. It adds coordination models (capability / session / quality) and documents IA mapping — visual VehicleDashboard waits for `design/ui-5.0` APPROVED.

---

## 6. Phase A workplan (concrete)

### A0 — Cycle hygiene (PM) — **this deliverable**

- [x] Lock cycle `SC5-UVI` on `cursor/scootercheck-5-uvi-b100`
- [x] PR stack + CI CANCELLED/SUCCESS table
- [x] Module inventory
- [x] §32 gate explicit
- [ ] Keep docs memory from overwriting stack truth in later cycles

### A1 — Design gate (ui-ux-designer / Owner) — **blocked on Owner**

1. Keep `design/ui-5.0/DESIGN_APPROVALS.md` at **0 APPROVED** until Owner signs.
2. Accept IA names from `SCOOTERCHECK_5_UI_NAV_CONSTRAINTS.md` (§2 General/Vehicle tabs) as **conceptual only**.
3. No chrome/token redesign PRs.

### A2 — CI truth on tip (qa-security) — **P0**

1. Re-run iOS Unit Tests on `#150` tip `edbfc1b` (workflow_dispatch or empty commit **only if Owner allows**).
2. Distinguish runner CANCELLED from XCTest failure in all SC5 reports.
3. Do not merge stack; report green/red only.

### A3 — Capability model (ios-developer) — **technical, §32 OK**

1. Inventory existing capabilities from `DiagnosticMap`, `ShuDeepLayout`, `UniversalDiagnosis` support grades, `BLECapability*`.
2. Propose `VehicleCapabilityRegistry`-style **read models** that **mirror** current maps — no new SHU registers without evidence in existing code/tests.
3. Wire later; Phase A = model + tests design, not dashboard UI.

### A4 — Session / quality model (ios-developer + forensic-expert)

1. Formalize session states already implied by ContentView / Enc2Lifecycle / Investigation resume.
2. Map Integrity verdict / EvidenceClass / ReportTier language (no new juridical labels).
3. Attach ShuDeep snapshot fields as **optional evidence**, not a second verdict engine.

### A5 — Navigation scaffolding (ios-developer) — **optional after A1 IA freeze**

1. Technical TabView / coordinator using **existing** Theme/Scoot components only.
2. Preserve Nav 4.0 entry points until feature parity proven.
3. Admin stays under Settings — never a root tab.

### A6 — ContentView modularization Steps 3–6 (ios-developer) — **P1**

1. Side menu shell → Home/scan → Result/subject (no UX change).
2. Keeps UVI scaffolding from fighting a 2.4kLOC god-object.

### A7 — Explicitly out of Phase A

- Merge to `main` / stack squash
- TestFlight / Hetzner prod deploy
- Visual 5.0 redesign
- BleWriteGate allowlist expansion for vehicle manipulation
- Invented Scootbatt cloud features, AirLock pairing, flash, limit writes
- Second BLE stack or second firmware analysis engine

---

## 7. Prioritized backlog after Phase A

### P0

1. **No green CI on `#150` tip** (CANCELLED / runner capacity) — re-verify before any UVI code lands on assumptions.
2. **Stack not merged** — long open chain `#143`–`#150`; rebase/conflict risk grows with every parallel SC5 branch.
3. **Write-policy integrity** — keep `BleWriteGate` default-deny; UVI must not add manipulation purposes (see BLE audit).
4. **Docs drift** — agents reading Cycle-5 queue will re-implement DONE work; queue lock must stick.

### P1

1. Capability + session models from existing maps (A3/A4).
2. ContentView Steps 3–6.
3. Investigation attach/resume + modern forensics hub wiring (still partial per older progress notes).
4. Owner APPROVED designs in `design/ui-5.0/` before any visual pass.

### P2

1. ENC2 password → Keychain (roadmap residue).
2. Stock-catalog hygiene; Pedelec flag decision.
3. UI/Nav smoke tests once TabView scaffold exists.

---

## 8. Agent invocations (Phase A)

| Role | Actual invocation | Artifact |
|------|-------------------|----------|
| project-manager | Parent / this agent | `docs/SCOOTERCHECK_5_PHASE_A_AUDIT.md` (this file) |
| ui-ux-designer (sibling) | parallel agent on same program | `docs/SCOOTERCHECK_5_UI_NAV_CONSTRAINTS.md`, `design/ui-5.0/*` |
| bluetooth-specialist (sibling) | parallel agent | `docs/SCOOTERCHECK_5_BLE_AUDIT.md` |
| ios / forensic / firmware | **not** required for PM Phase A close | deferred to A3–A6 |

Honest runtime: Phase A PM work is **document + `gh` evidence**, not multi-hour continuous coding. Parallel sibling agents produced BLE + UI constraint docs on the same branch tip.

---

## 9. Open questions (Owner)

1. Confirm conceptual tab names (Home / Finden / Prüfen / Akten / Mehr + vehicle Live/Gerät/Daten/Analyse/Details) before scaffolding.
2. Priority: re-run CI on `#150` tip vs start capability models immediately.
3. Whether stack `#143`–`#150` should stay stacked or be frozen as the sole SC5 base (recommend: **freeze tip `edbfc1b` as base**, no mid-stack merges without PM).

---

## 10. Quality gates (Phase A)

```
PHASE_A_DOCS_READ=true
PR_STACK_MAPPED=true
CI_CANCELLED_VS_SUCCESS_NOTED=true
MODULE_INVENTORY_DONE=true
DESIGN_UI_50_APPROVED_COUNT=0
FINAL_VISUAL_REDESIGN=WAITING
TECHNICAL_NAV_MODELS_ALLOWED=true
NO_MERGE=true
NO_TESTFLIGHT=true
NO_PROD_DEPLOY=true
NO_INVENTED_SHU_FEATURES=true
CYCLE_LOCK=SC5-UVI
```
