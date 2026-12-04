# ScooterCheck 5.0 — Material Design Deviations

**Role:** UI/UX Designer  
**Worktree:** `/tmp/scootercheck-5-uvi` · branch `cursor/ui50-approved-design-b100`  
**Sources of truth (priority):** `design/ui-5.0/design-tokens.json` → module specs / `DESIGN_MASTER_SPEC.md` → screens (tokens beat image artifacts)  
**Compared:** `Theme.swift`, `ScootDesign.swift`, `SettingsView.swift`, `AdaptiveTabBar.swift`, `ContentView.startLanding`  
**Visual refs read:** `settings-admin-final.jpg`, `vehicle-tabs-matte.jpg`, `home-layout-reference.jpg`, `faq-expanded.jpg`  
**Date:** 2026-12-04

---

## Summary

| Metric | Count |
| --- | ---: |
| **Material deviations (open after this PR)** | **8** |
| Closed in this PR (Theme / ScootDesign only) | 4 |
| Aligned / intentional (not counted) | 6 |

Specs and tokens outrank mockup pixels. Mockup data values remain fictional.

---

## Closed in this PR (safe Theme / ScootDesign)

| ID | Was | Fix |
| --- | --- | --- |
| C1 | No `Theme.Effects` policy flags for `glow` / `neon` / `gradients` | Added `Theme.Effects` with all `false` |
| C2 | `StartHeroGraphic` accent blur bloom | Gated behind `Theme.Effects.glowEnabled` |
| C3 | `SonarRadarView` blip soft-glow ellipses + radial disk gradient; `AnimatedSignalWaves` mint atmosphere | Gated / matte solid fill when effects off |
| C4 | `FindSubpageHeader` defaulted to `sectionTitle` (15) vs token `pageTitle` (18); no `Icon.pageTitle = 0` | Default → `Theme.pageTitle`; `Icon.pageTitle = 0` |

No layout invention; consumers keep existing structure.

---

## Material deviations (open)

### D1 — Screenshot SHA vs `screens/manifest.json`

All on-disk JPGs disagree with manifest SHA-256. Tokens/specs still win; integrity of the visual package is broken until manifest is regenerated.

| File | Manifest SHA-256 | On-disk SHA-256 |
| --- | --- | --- |
| `settings-admin-final.jpg` | `1ce129b3…cd93713` | `89b242eb…a5e78ce` |
| `vehicle-tabs-matte.jpg` | `c6a737e3…aef5d37b` | `bfdaf755…98835f8f` |
| `faq-expanded.jpg` | `42ddebc0…f42f1de4` | `b1dc7e48…045c4b63` |
| `home-layout-reference.jpg` | `546c3c3f…66e736a1` | `a9a34d6b…f6a8d1` |
| `radar.jpg` | `71b0540e…c6b262f2` | `9183f6fc…99a6a841` |
| `signal-finder.jpg` | `729d7c6c…341903` | `940f710a…b2dd59d` |
| `inspection.jpg` | `90216f2a…886a8c18` | `7bd48b8a…3859b5b` |
| `archive.jpg` | `2b51acca…28f9ad4` | `10e73ad0…249b99353` |
| `historical-data.jpg` | `b53aea22…f1a41909` | `a6f0218f…ac13791c1` |
| `firmware-lab.jpg` | `a46c2525…433c086b` | `009f3070…6f481da9` |

**Owner:** design-package maintainer (regen manifest) — not Theme.

### D2 — Brand wordmark placement

- **Approved / settings-admin / design-system:** wordmark **left**, page title under brand, no large title icon.  
- **Implementation:** `FloatingAppBrandWordmark` / `AppChromeSheetHeader` keep wordmark **horizontally centered** (drawer animation contract).  
- **Logo version:** **aligned** — `Wordmark` has no version string (master: “Keine Versionsnummer im sichtbaren Logo”). Version appears only under “Über die App”.

**Not fixed here:** left-align would rewrite chrome motion / sheet headers (layout invention).

### D3 — Home composition vs `01-home` APPROVED

`ContentView.startLanding` ships: `ScootPageHeader("Home")`, connect card, Schnellzugriffe (Akten / Finden), copyright.

Missing vs APPROVED home spec: **letzte Fahrzeuge** (thumbnail + model / optional name) and **letzte Untersuchungen**.

Intentional (not deviations): FAQ model catalog **removed** from Home (`home-layout-reference` note + landing commit); general disconnected mode.

### D4 — Vehicle Live composition vs `vehicle-tabs-matte`

APPROVED Live mock: vehicle hero art, large speedometer, connected pill, 2×3 stats, Fahrmodus card.  
`VehicleLiveDashboardView`: matte `ScootPageHeader` + capability grid cards only — no speedometer hero / photoreal vehicle plane.

Partial honesty: art is PENDING (see D5). Remaining gap is composition for APPROVED Live chrome without inventing a new Battery layout.

### D5 — Vehicle art PENDING

`vehicle-assets.json`: 25/25 motifs + fallback `PENDING`; `ScooterThumbnailAsset` always resolves `scooter_generic`. Mockups show photoreal side renders (ZT3 / MAX / F3 / Xiaomi). Correct honesty; visual gap until assets leave PENDING.

### D6 — Batterie IN_REVIEW

`DESIGN_APPROVALS.md`: Batterie = **IN_REVIEW**.  
`VehicleBatteryView` shows caption `IN_REVIEW — Design noch nicht freigegeben` (style-only; no final cell diagram). Not overclaimed as APPROVED — still an open module vs Live mock “Batterie / SoH” presentation.

### D7 — Settings row catalog vs settings-admin mock labels

Mock ALLGEMEIN: App-Darstellung / Datenschutz / Benachrichtigungen.  
`SettingsView`: Schriftgröße, Datenschutz, Konto, Über; VERBINDUNGEN = Auslesen / Enc2 / Finden; ANALYSE = Firmwareanalyse (+ Admin). Grouped matte chrome matches; row titles map to real features, not mock labels. Tokens + “vorhandene Funktionen erhalten” beat pixel copy.

### D8 — General “Mehr” tab glyph

Mock bottom bar: hamburger (`line.3.horizontal`).  
`GeneralTab.mehr.systemImage`: `ellipsis.circle`.  
`AdaptiveTabBar` itself is matte (Theme.meta 11 medium, accent selected, no glow) — **aligned** on effects/type; icon name remains a soft material mismatch.

---

## Aligned (not counted as deviations)

| Topic | Evidence |
| --- | --- |
| Core type scale | Wordmark 24 semibold; pageTitle 18 medium; section 15; menu/cardTitle 15; body 14; description 13; status/caption 12; tab/meta 11 medium; measurement 17; speedometer 40 |
| Colors / card / radius / page pad | `#12171C` / `#1D232A` / `#6BDBC2` / `#F4F7FA` / `#8996A3` / `#343D46` / success·warn·danger; card radius 12; page 18; cardPadding 12 |
| Title icons | `ScootPageHeader` / Settings / vehicle headers: text only (`icon.pageTitle: 0`) |
| Neon / glow on Settings + AdaptiveTabBar | Matte card + hairline; no shadow/glow on tab chrome |
| FAQ catalog honesty | Models from real catalog; expanded state is reference-only |
| Battery not APPROVED | Explicit IN_REVIEW caption retained |

---

## Soft residuals (non-material / follow-up)

- `Theme.fieldLabel` 12.5 / `fieldValue` 14.5 still slightly off body 14.  
- Accent still `0.42/0.86/0.76` floats vs exact `107/219/194` hex fractions (visually negligible).  
- Sonar sweep wedges remain soft fades (functional search chrome, not Settings list glow).  
- `SectionHeader` still *allows* optional `systemImage` (not used as page-title icon on Settings).

---

## Screenshot notes (task refs)

**settings-admin-final:** Dual phones — Einstellungen + Administration; left wordmark Scooter/Check split; large titles without icons; ALLCAPS section labels; grouped matte lists; Mehr active on general tab bar. Primary type/header reference.

**vehicle-tabs-matte:** Five vehicle tabs (Live…Details); centered wordmark + BLE; photoreal ZT3; neon-looking speed arc / active tabs in mock (tokens forbid shipping neon).

**home-layout-reference:** Connected vehicle card + Schnellzugriff + FAQ on home — layout suggestion only; strip FAQ catalog; disconnected general Home.

**faq-expanded:** FAQ & Wissensbasis with search/chips; expanded “Unterstützte Fahrzeugtypen” with renders — open-state reference; default collapsed; models from code.

---

## Acceptance impact

`ACCEPTANCE.md` boxes remain open. This document does **not** approve merge, TestFlight, or pixel sign-off. Re-check D1 after manifest regen; D3–D4 need ios-developer composition work without Battery layout invention.
