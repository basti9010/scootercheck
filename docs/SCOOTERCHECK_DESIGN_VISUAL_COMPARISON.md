# ScooterCheck — Design Visual Comparison Method

**Role:** UI/UX Designer  
**Branch:** `cursor/design-completion-visual-validation-b100`  
**Date:** 2026-12-05  
**Status:** Stub — method defined; device/Simulator evidence packs filled by qa-security when available

---

## Purpose

Compare shipped UI chrome to `design/ui-5.0` APPROVED references without claiming false numerical pixel similarity.

---

## Method (structural — not % pixel match)

1. **Source of truth order**  
   `design-tokens.json` → module specs / `DESIGN_MASTER_SPEC.md` → screen notes in `screens/manifest.json` → JPEG mockups. Tokens and honesty rules beat decorative mock pixels (neon arcs, fictional stats, PENDING vehicle art).

2. **What we compare**  
   - Hierarchy: brand wordmark placement, page title under brand, absence of large title icons  
   - Grouping: section labels, matte grouped lists / cards, tab bar roles  
   - Glyph contracts: e.g. Mehr = `line.3.horizontal`  
   - Honesty markers: IN_REVIEW captions, PENDING art fallbacks, real Settings feature rows vs mock marketing labels  
   - Manifest integrity: JPEG SHA-256 vs `screens/manifest.json` schema 2.1 (byte match ≠ visual approval)

3. **What we do not claim**  
   - No “NN% pixel match”, SSIM, or perceptual-hash pass/fail as design acceptance  
   - No approval of mock neon, photoreal PENDING assets, or fictional telemetry values  
   - No merge / TestFlight / deploy sign-off from this document alone

4. **Evidence types**  
   | Type | Use |
   | --- | --- |
   | Code/structure review | Primary for D2/D7/D8 and token alignment |
   | Manifest SHA tests | D1 integrity only |
   | Reference JPGs in `design/ui-5.0/screens/` | Composition intent |
   | Simulator/device screenshots | Optional qa-security pack; annotate crop + build SHA when added |

5. **Recording a comparison**  
   For each screen under review, note: reference file, build/commit, structural pass/fail per checklist item, open deviations (link `SCOOTERCHECK_5_DESIGN_DEVIATIONS.md` IDs), and remaining limits. Prefer short tables over prose.

---

## Checklist seed (fill when shots exist)

| Screen / chrome | Reference | Structural focus | Result |
| --- | --- | --- | --- |
| Settings sheet | `settings-admin-final.jpg` | Left wordmark, groups, matte rows | Pending device shot |
| General tab bar | same / live chrome | Mehr hamburger | Code CLOSED (D8) |
| Home | `home-layout-reference.jpg` | Last vehicles / investigations | OPEN (D3) |
| Vehicle Live | `vehicle-tabs-matte.jpg` | Hero / speed / stats composition | OPEN (D4); art D5 |
| Batterie | spec IN_REVIEW | No overclaim | OPEN (D6) |

---

## Related

- `docs/SCOOTERCHECK_5_DESIGN_DEVIATIONS.md` — D1–D8 status board  
- `docs/SCOOTERCHECK_DESIGN_COMPLETION_PLAN.md` — agent ownership  
- `design/ui-5.0/screens/manifest.json` — schema 2.1 integrity  
- `design/ui-5.0/ACCEPTANCE.md` — owner boxes (unchanged by this stub)
