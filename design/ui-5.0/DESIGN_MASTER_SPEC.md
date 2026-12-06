# ScooterCheck 5.0 — Design Master Spec

**Status:** DRAFT — awaiting owner APPROVED designs  
**Rule:** Do **not** invent final UI layouts in this scaffold. Implementation follows only modules marked APPROVED in `DESIGN_APPROVALS.md`.  
**Token source of truth:** `ios/ScooterCheck/ScooterCheck/Theme.swift` (see `design-tokens.json` mirror).  
**Prior design docs:** `docs/SCOOTERCHECK_DESIGN_SYSTEM_SPECIFICATION.md`, `docs/DESIGN_BRIEF_SCOOTERCHECK.md`.

## Intent

ScooterCheck 5.0 keeps a **forensic / diagnostic** product voice: one composition, brand-first, restrained motion, no consumer-dashboard clutter in the first viewport of diagnostic flows. Competitor apps (SHU, Scootbatt, DarknessBot) set feature *expectations*; they do not dictate ScooterCheck chrome.

## Modules (00–11)

| Dir | Module | Purpose (spec only) |
| --- | --- | --- |
| `00-design-system` | Design system | Tokens, principles, approval gates |
| `01-home` | Home / landing | Entry composition |
| `02-navigation` | Navigation chrome | Drawer, tabs, transitions |
| `03-live-dashboard` | Live telemetry | Optional live strip — not SHU tile clone |
| `04-device` | Device / identity | SN, boards, recognition |
| `05-battery` | Battery | Pack metrics; future cells/health |
| `06-telemetry` | Telemetry dump | Register / history presentation |
| `07-forensics` | Forensics | Dual-source, integrity, PDF |
| `08-expert` | Expert / raw | Raw registers, deep flags |
| `09-discovery` | Discovery | BLE scan, universal diagnosis |
| `10-history` | History | Investigations / Prüfungen |
| `11-settings` | Settings / admin | App settings, diagnostics |

Each module contains `specification.md` with status **DRAFT**.

## Non-goals for this scaffold

- Pixel layouts, mock markup, or invented component trees presented as final  
- Purple-gradient / cream-serif / broadsheet AI-default looks  
- Parity cloning of SHU / Scootbatt dashboards  
- Implementing UI before APPROVED  

## Approval workflow

1. Owner reviews module `specification.md`.  
2. Owner sets row in `DESIGN_APPROVALS.md` to `APPROVED` (or `REJECTED` / `REVISE`).  
3. Only then may implementation PRs cite the module.
