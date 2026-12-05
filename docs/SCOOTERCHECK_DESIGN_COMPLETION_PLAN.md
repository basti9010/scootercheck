# ScooterCheck — Design Completion & Visual Validation Plan

**Date:** 2026-12-05 (Europe/Berlin)  
**Branch:** `cursor/design-completion-visual-validation-b100`  
**Base:** `cursor/ui50-approved-design-b100` @ `e6a3571` (CI green)  
**Stack parent:** PR #152  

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

## Release lock

No merge / deploy / TestFlight without owner approval.
