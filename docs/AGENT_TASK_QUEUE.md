# ScooterCheck – Agent Task Queue

**Cycle:** `SC5-UVI` (ScooterCheck 5.0 Universal Vehicle Intelligence — Phase A)  
**Branch:** `cursor/scootercheck-5-uvi-b100`  
**Stack tip:** `cursor/shu-deep-readout-b100` @ `edbfc1be007fd281123086c2611dd2c1912b41b4`  
**Lock:** `SC5-UVI` · Phase A audit  
**Zuletzt gelesen:** 2026-12-04 (Europe/Berlin)

---

## Cycle Lock

```
cycle_id: SC5-UVI
phase: A (Repository / PR-Stack / Architecture audit)
status: PHASE_A_PM_COMPLETE
branch: cursor/scootercheck-5-uvi-b100
stack_tip: edbfc1be007fd281123086c2611dd2c1912b41b4
base_line: cursor/hetzner-deploy-cd-c12-b100 (@ 63da44f incl. #140–#142)
constraints: no_merge · no_testflight · no_prod_deploy · no_visual_redesign · no_invented_shu_features
design_gate: design/ui-5.0 APPROVED=0 → FINAL_VISUAL_REDESIGN=WAITING
```

**Do not start a competing autonomy cycle** while `SC5-UVI` is locked. Parallel specialist docs on the same branch are OK if they respect §32 and the write-gate.

---

## SC5-UVI / Phase A

| ID | Status | Owner | Artifact |
|----|--------|-------|----------|
| A0 PM audit | **DONE** | project-manager (parent) | `docs/SCOOTERCHECK_5_PHASE_A_AUDIT.md` |
| A1 UI/Nav constraints | **DONE** (sibling) | ui-ux-designer brief | `docs/SCOOTERCHECK_5_UI_NAV_CONSTRAINTS.md` · `design/ui-5.0/` |
| A2 BLE safety audit | **DONE** (sibling) | bluetooth-specialist brief | `docs/SCOOTERCHECK_5_BLE_AUDIT.md` |
| A2b iOS inventory | **DONE** (sibling) | ios-developer brief | `docs/SCOOTERCHECK_5_IOS_INVENTORY.md` |
| A2c Forensic/FW audit | **DONE** (sibling) | forensic-expert brief | `docs/SCOOTERCHECK_5_FORENSIC_FIRMWARE_AUDIT.md` |
| A3 CI re-verify `#150` tip | **OPEN** P0 | qa-security | tip check-run currently **CANCELLED** (runner not acquired) |
| A4 Capability/session models | **NEXT** | ios-developer | technical only; mirror existing DiagnosticMap/ShuDeep |
| A5 TabView scaffold | **BLOCKED** on Owner IA confirm | ios-developer | Theme tokens only |
| A6 Visual redesign | **WAITING** | ui-ux + Owner | needs `design/ui-5.0` APPROVED ≥ 1 |

### Agent invocations (Phase A)

| Role | Task type | Result |
|------|-----------|--------|
| project-manager | parent | Phase A audit + queue lock |
| ui-ux-designer | sibling parallel | Nav constraints + empty approvals package |
| bluetooth-specialist | sibling parallel | BLE read-only safety audit |
| ios-developer | sibling parallel | iOS feature inventory |
| forensic-expert | sibling parallel | Forensic/firmware pipeline audit |

---

## PR stack (frozen base for SC5)

| PR | Tip CI @ head SHA |
|----|-------------------|
| #140 MERGED Nav 4.0 | SUCCESS `e92dee86` |
| #143 Result integrity | SUCCESS `5b2a2a0d` |
| #144 Forensic parser | SUCCESS `91367257` |
| #145 | **does not exist** |
| #146 Region/SHU identity | **CANCELLED** tip `25881fac` (runner); prior SUCCESS `a07f769e` |
| #147 Enc2 clear UI | **CANCELLED** tip `20ef224d` (runner); no tip SUCCESS |
| #148 ZT3 Enc2 handshake | SUCCESS `a9b0c7a4` |
| #149 Scooter thumbs | SUCCESS `5bc6e6f5` |
| #150 SHU deep readout | **CANCELLED** tip `edbfc1be` (runner); **no tip SUCCESS** |

Full table: `docs/SCOOTERCHECK_5_PHASE_A_AUDIT.md` §3.

---

## Historical — CYCLE5-CI / P0 VERIFIED (archived)

| Feld | Wert |
|------|------|
| Green run (P0) | `45239479743` @ `1a0012e` — 324/0 |
| Post-P1 CI | **GREEN** `45245015142` @ `a2c9329` — **350** executed · **0** failures |
| Branch (then) | `cursor/multi-agent-system-b100` |

### P0 suites (CI-executed, Cycle 5)

| Suite | Result |
|-------|--------|
| BLECentralCoordinatorTests | PASSED |
| Enc2SessionLifecycleTests | PASSED |
| PackIntegrityTests | PASSED |
| BleWriteGateTests | PASSED |
| WriteDisableRegressionTests | PASSED |

**P0 status (Cycle 5): VERIFIED** — does **not** replace tip verification for `#150`.

---

## P1 – freigegeben (carry-forward)

| ID | Status | Agent |
|----|--------|-------|
| P1-1 Investigation Flow 1.1 | Foundation + Hub/UI in tip · modern attach residual | historical ports |
| P1-2 ContentView modularization | Steps 1–2 **DONE** · Steps 3–6 BACKLOG (~2472 LOC) | SC5 A6 overlap |
| P1-3 BLE/Firmware correlation | MVP in tip | `Correlation/` |
| P1-4 Regression tests | PARTIAL | attach/hub e2e still pending |

---

## Older cycle notes (not active)

- Cycle 6 Firmware Lab / PR #104 — research archive  
- Cycle 11 Server diagnostics — shipped into Nav 4.0 / admin line  
- Cycle 12 Hetzner CD — `deploy-hetzner.yml` workflow_dispatch; **no autonomous prod deploy**
