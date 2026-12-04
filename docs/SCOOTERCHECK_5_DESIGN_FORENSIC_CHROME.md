# ScooterCheck 5.0 — Forensic / Analyse chrome (light)

**Scope:** `Integrity/ResultInvestigationViews.swift`, `Integrity/IntegrityResultChrome.swift`  
**Spec:** `design/ui-5.0/07-forensics/specification.md` (APPROVED) · Analyse pattern in `VehicleModeViews`  
**Branch:** `cursor/ui50-approved-design-b100`

## What changed

- **ScootPageHeader** on Ergebnis overview (`Analyse`) and finding detail (replaces `Theme.pageTitle`). Nested list hubs keep inline `navigationTitle` only — no double headers.
- **Matte surfaces:** `Theme.card` + hairline `Theme.line` on verdict/header cards, finding rows, hub links, KV/DQ cards, fact-group list. No neon, glow, or bloom.
- **ScoreRing:** track uses `Theme.line`; score text uses `Theme.textPrimary` (not white-on-glow).
- **Nav row icons:** compact SF symbols in `Theme.textSecondary` (no large title icons / accent glow).

## Semantics preserved (no new findings)

- Evidence tiers, strength labels, marker IDs, methodology / integrity hashes unchanged.
- Data-quality honesty: missing / not-read / not-supported stay explicit (`minus.circle` / muted); **missing ≠ 0**.
- `FactRow` still surfaces `.nichtFeststellbar` (no silent “Unauffällig”).
- Copy reminders: “fehlende Daten ≠ 0”, “Fehlende Daten werden nicht erfunden.”

## Out of scope

Firmware-Labor hub views, analyzer/parser logic, BleWriteGate, vehicle art.
