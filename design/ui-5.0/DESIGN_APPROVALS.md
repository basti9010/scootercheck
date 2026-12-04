# ScooterCheck 5.0 — Design Approvals

**Policy:** No UI implementation for a module until status is `APPROVED`.  
**Default:** all modules `DRAFT`.

| Module | Path | Status | Owner | Approved at | Notes |
| --- | --- | --- | --- | --- | --- |
| Design system | `00-design-system` | DRAFT | — | — | Tokens mirror Theme.swift |
| Home | `01-home` | DRAFT | — | — | awaiting owner APPROVED designs |
| Navigation | `02-navigation` | DRAFT | — | — | awaiting owner APPROVED designs |
| Live dashboard | `03-live-dashboard` | DRAFT | — | — | awaiting owner APPROVED designs |
| Device | `04-device` | DRAFT | — | — | awaiting owner APPROVED designs |
| Battery | `05-battery` | DRAFT | — | — | awaiting owner APPROVED designs |
| Telemetry | `06-telemetry` | DRAFT | — | — | awaiting owner APPROVED designs |
| Forensics | `07-forensics` | DRAFT | — | — | awaiting owner APPROVED designs |
| Expert | `08-expert` | DRAFT | — | — | awaiting owner APPROVED designs |
| Discovery | `09-discovery` | DRAFT | — | — | awaiting owner APPROVED designs |
| History | `10-history` | DRAFT | — | — | awaiting owner APPROVED designs |
| Settings | `11-settings` | DRAFT | — | — | awaiting owner APPROVED designs |

## Status enum

- `DRAFT` — stub only  
- `IN_REVIEW` — owner reviewing  
- `APPROVED` — implementation allowed  
- `REVISE` — changes required  
- `REJECTED` — do not implement  

## Change log

| Date | Change |
| --- | --- |
| 2026-12-04 | Scaffold created; all modules DRAFT |
