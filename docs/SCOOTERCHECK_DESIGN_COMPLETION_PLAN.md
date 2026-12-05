# ScooterCheck — Design Completion & Visual Validation Plan

**Date:** 2026-12-05 (Europe/Berlin)  
**Branch:** `cursor/design-completion-visual-validation-b100`  
**Base:** `cursor/ui50-approved-design-b100` @ `e6a3571` (CI green — [run 47433485997](https://github.com/basti9010/scootercheck/actions/runs/47433485997))  
**Stack parent:** PR #152  
**Design-completion PR:** [#153](https://github.com/basti9010/scootercheck/pull/153)  
**Quality gates:** `docs/SCOOTERCHECK_DESIGN_COMPLETION_QUALITY_GATES.json` (master task §30)

## Agent ownership (non-overlapping)

| Agent | Owns | Must not touch |
|-------|------|----------------|
| project-manager | Plan, quality gates JSON, Abschlussbericht, PR body | Swift UI layout files |
| ui-ux-designer | Deviations D1–D8 docs, token QA, visual comparison report | BleWriteGate / BLE client |
| ios-developer | Home (D3), Live (D4), Device/Data/Expert chrome, AdaptiveNav D8 | FAQ catalog content, Admin auth |
| bluetooth-specialist | BLE regression doc + nav session tests only | Theme / visual tokens |
| firmware-analyst | Firmware lab chrome honesty | Home / Find |
| forensic-expert | Analyse / archive result chrome | Settings / Admin |
| qa-security | Manifest test, screenshot workflow, gate evidence | Inventing UI layouts |

## Shared components (ios-developer + ui-ux, sequential)

Theme · ScootPageHeader · Wordmark · AdaptiveTabBar · ScootNavRow · ScooterThumbnail

## Evidenced so far (honest)

| Item | Status | Commit / note |
|------|--------|----------------|
| D1 manifest + `DesignReferenceManifestTests` | CLOSED / gate PASS | `9a4de6e` |
| D2 left wordmark | CLOSED/PARTIAL | `9a4de6e` |
| D8 Mehr = `line.3.horizontal` | CLOSED | `9a4de6e` |
| D3 Home / D4 Live chrome | Code landed; visual board still open | `cf90ae9` |
| D5 registry readiness / assets still PENDING | Registry PASS; art OPEN | `49c8f57` |
| D6 Batterie IN_REVIEW honesty | Respected | caption + approvals |
| BLE re-verify | PASS | `d7af43e` |
| ImageRenderer workflow | Present; XCUIApplication screenshots NOT_RUN | `d0a945a` |
| `REAL_IOS_SIMULATOR_SCREENSHOTS_CREATED` | BLOCKED until UITest/full-app artifacts | empty `artifacts/.../snapshots` |
| `OWNER_VISUAL_ACCEPTANCE_PENDING` | PENDING_OWNER_APPROVAL | ACCEPTANCE.md open |
| `NO_UNAUTHORIZED_RELEASE_ACTIONS` | PASS | no merge/TF/deploy |

## Release lock

No merge / deploy / TestFlight without owner approval.
