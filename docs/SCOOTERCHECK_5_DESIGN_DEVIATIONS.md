# ScooterCheck 5.0 — Material Design Deviations

**Role:** UI/UX Designer  
**Worktree:** `/tmp/scootercheck-5-uvi` · branch `cursor/design-completion-visual-validation-b100`  
**Sources of truth (priority):** `design/ui-5.0/design-tokens.json` → module specs / `DESIGN_MASTER_SPEC.md` → screens (tokens beat image artifacts)  
**Compared:** `Theme.swift`, `ScootDesign.swift`, `SettingsView.swift`, `AdaptiveTabBar.swift`, `ContentView.startLanding`, `VehicleSessionState.GeneralTab`, `design/ui-5.0/screens/manifest.json`  
**Visual refs:** `settings-admin-final.jpg`, `vehicle-tabs-matte.jpg`, `home-layout-reference.jpg`, `faq-expanded.jpg` (+ remaining screen pack)  
**Date:** 2026-12-05  
**Code tip for closed items:** `9a4de6e` (`feat(design): D1 manifest repair, D2 left wordmark, D8 Mehr icon`)

---

## Status board (D1–D8)

| ID | End status | Owner next |
| --- | --- | --- |
| **D1** | **CLOSED** | — (qa-security may keep CI green) |
| **D2** | **CLOSED/PARTIAL** | Optional polish of drawer X math vs device chrome |
| **D3** | **OPEN** | ios-developer (Home composition) |
| **D4** | **OPEN** | ios-developer (Live composition) |
| **D5** | **OPEN** | Asset owner (vehicle art leave PENDING) |
| **D6** | **OPEN** | Design owner (Batterie leave IN_REVIEW) |
| **D7** | **PARTIAL** | Product/copy owner if mock labels must win |
| **D8** | **CLOSED** | — |

**Open after this update:** D3, D4, D5, D6 (material); D7 partial; D2 closed/partial.  
Specs and tokens outrank mockup pixels. Mockup data values remain fictional. This document does **not** approve merge, TestFlight, or pixel sign-off.

Earlier Theme/ScootDesign closures (C1–C4: Effects flags, glow gates, pageTitle / Icon.pageTitle) remain in force from the UI 5.0 matte pass.

---

## D1 — Screenshot SHA vs `screens/manifest.json`

| Field | Content |
| --- | --- |
| **Status** | **CLOSED** |
| **Original** | All on-disk JPGs disagreed with manifest SHA-256 (schema 1 / chat package). Visual package integrity broken for automated checks. |
| **Correction** | Manifest upgraded to **schema 2.1**, `status: VALIDATED`, current SHA-256 per JPEG, `previousSha256` + `shaChanged` + `changeReason` audit trail for compression re-encodes. |
| **Files** | `design/ui-5.0/screens/manifest.json`; `ios/ScooterCheck/ScooterCheckTests/DesignReferenceManifestTests.swift`; `ios/ScooterCheck/ScooterCheck.xcodeproj/project.pbxproj` |
| **Commit** | `9a4de6e` |
| **Test evidence** | `DesignReferenceManifestTests` — `testScreenManifestSHA256MatchesOnDisk`, `testPreviousShaAuditTrailPresentForChangedFiles`. Local SHA verify (2026-12-05): 10/10 JPEG digests match manifest (`ALL_OK`). |
| **Screenshot evidence** | N/A as UI shot — integrity is byte-level vs `design/ui-5.0/screens/*.jpg`. Reference pack readable; see `docs/SCOOTERCHECK_DESIGN_VISUAL_COMPARISON.md`. |
| **Remaining limits** | Future re-encodes must update SHA + keep `previousSha256`. Schema 2.1 does not claim pixel approval. |
| **End status** | **CLOSED** |

---

## D2 — Brand wordmark placement

| Field | Content |
| --- | --- |
| **Status** | **CLOSED/PARTIAL** |
| **Original** | Approved / settings-admin / design-system: wordmark **left**, page title under brand, no large title icon. Implementation kept `FloatingAppBrandWordmark` / `AppChromeSheetHeader` **horizontally centered** (drawer animation contract). Logo version already absent from Wordmark (aligned). |
| **Correction** | Left-align floating brand (`afterHamburger` / drawer leading inset) and sheet header `HStack` with leading `Wordmark()` + trailing close. Comment documents Design Completion D2. |
| **Files** | `ios/ScooterCheck/ScooterCheck/ScootDesign.swift` (`FloatingAppBrandWordmark`, `AppChromeSheetHeader`) |
| **Commit** | `9a4de6e` |
| **Test evidence** | No dedicated XCTest for geometry; structural review of `ScootDesign.swift` + consumers (`ContentView`, `SettingsView`, `FAQView`, `PrivacyView`). Nav/regression suite restored earlier on branch (`e6a3571`). |
| **Screenshot evidence** | Structural compare to `settings-admin-final.jpg` (left Scooter/Check split). Device/Simulator chrome shots still pending qa-security workflow — do not invent pixel-% match. |
| **Remaining limits** | Brand X uses approximate half-width (`brandHalf = 72`) for `.position` anchoring; not Dynamic Type–measured text bounds. Drawer motion preserved, not rewritten. |
| **End status** | **CLOSED/PARTIAL** |

---

## D3 — Home composition vs `01-home` APPROVED

| Field | Content |
| --- | --- |
| **Status** | **OPEN** |
| **Original** | `ContentView.startLanding` ships `ScootPageHeader("Home")`, connect card, Schnellzugriffe (Akten / Finden), copyright. Missing vs APPROVED home: **letzte Fahrzeuge** (thumbnail + model / optional name) and **letzte Untersuchungen**. |
| **Correction** | None in this designer pass. ios-developer owns Swift Home composition. Intentional non-deviations: FAQ model catalog removed from Home; general disconnected mode. |
| **Files** | (expected owner work) `ContentView.swift` / Home landing; refs: `design/ui-5.0/screens/home-layout-reference.jpg`, module `01-home` |
| **Commit** | — (no Home layout commit in designer scope) |
| **Test evidence** | — pending ios-developer |
| **Screenshot evidence** | Reference only: `home-layout-reference.jpg` (layout suggestion; strip FAQ catalog). |
| **Remaining limits** | Must not invent Battery layout or fake vehicle rows. Tokens beat mock pixels. |
| **End status** | **OPEN** until Home complete (ios-developer) |

---

## D4 — Vehicle Live composition vs `vehicle-tabs-matte`

| Field | Content |
| --- | --- |
| **Status** | **OPEN** |
| **Original** | APPROVED Live mock: vehicle hero art, large speedometer, connected pill, 2×3 stats, Fahrmodus card. `VehicleLiveDashboardView`: matte `ScootPageHeader` + capability grid cards only — no speedometer hero / photoreal vehicle plane. |
| **Correction** | None in this designer pass. ios-developer owns Live composition without inventing Batterie (D6) layout. Theme `measurement` / `speedometer` weights set to semibold in `9a4de6e` for when Live ships. |
| **Files** | (expected) Live dashboard under VehicleIntelligence; ref `vehicle-tabs-matte.jpg` |
| **Commit** | Theme type weights only in `9a4de6e` — not Live layout |
| **Test evidence** | — pending ios-developer |
| **Screenshot evidence** | Reference only: `vehicle-tabs-matte.jpg` (ignore mock neon; tokens forbid shipping neon). |
| **Remaining limits** | Art still PENDING (D5). No photoreal hero until assets leave PENDING. |
| **End status** | **OPEN** until Live complete (ios-developer) |

---

## D5 — Vehicle art PENDING

| Field | Content |
| --- | --- |
| **Status** | **OPEN** (pending owner) |
| **Original** | `vehicle-assets.json`: 25/25 motifs + fallback `PENDING`; `ScooterThumbnailAsset` resolves generic fallback. Mockups show photoreal side renders. |
| **Correction** | None — honesty retained. Designer must not invent assets or claim model coverage from mocks. |
| **Files** | `design/ui-5.0/vehicle-assets.json`, `design/ui-5.0/vehicles/README.md`, thumbnail consumers |
| **Commit** | — |
| **Test evidence** | Asset status inspection only |
| **Screenshot evidence** | Mock photoreal planes are **not** shippable evidence while status is PENDING |
| **Remaining limits** | Blocked on asset owner delivery + catalog honesty rules |
| **End status** | **OPEN** |

---

## D6 — Batterie IN_REVIEW

| Field | Content |
| --- | --- |
| **Status** | **OPEN** (pending owner) |
| **Original** | `DESIGN_APPROVALS.md`: Batterie = **IN_REVIEW**. `VehicleBatteryView` shows IN_REVIEW caption (style-only; no final cell diagram). |
| **Correction** | None — must not overclaim as APPROVED or invent final Batterie chrome from Live mock “Batterie / SoH”. |
| **Files** | `design/ui-5.0/05-battery/specification.md`, `design/ui-5.0/DESIGN_APPROVALS.md`, Battery view consumers |
| **Commit** | — |
| **Test evidence** | Approval table inspection only |
| **Screenshot evidence** | N/A for approval; IN_REVIEW caption is the honesty signal |
| **Remaining limits** | Owner design review required before Live/Battery visual closure |
| **End status** | **OPEN** |

---

## D7 — Settings row catalog vs settings-admin mock labels

| Field | Content |
| --- | --- |
| **Status** | **PARTIAL** |
| **Original** | Mock ALLGEMEIN: App-Darstellung / Datenschutz / Benachrichtigungen. Implementation maps to **real features**, not mock marketing labels. |
| **Correction** | Settings **groups** exist and match chrome direction: **Allgemein** / **Verbindungen** / **Analyse & Prüfung** with matte grouped lists, left sheet wordmark (D2), no title icons. Row titles remain feature-true: Schriftgröße, Datenschutz, Konto, Über; Auslesen / Enc2 / Finden; Firmwareanalyse (+ Admin). |
| **Files** | `ios/ScooterCheck/ScooterCheck/SettingsView.swift`; ref `settings-admin-final.jpg` |
| **Commit** | Grouped matte Settings from prior UI 5.0 chrome commits; D2 sheet header in `9a4de6e` |
| **Test evidence** | Structural code review of `allgemeinGroup` / `verbindungenGroup` / `analysePruefungGroup` |
| **Screenshot evidence** | Structural vs `settings-admin-final.jpg` (section chrome, not copy-pixel). Simulator pack pending qa-security. |
| **Remaining limits** | Mock labels (App-Darstellung / Benachrichtigungen) are **not** shipped — intentional if product keeps real feature names. Tokens + “vorhandene Funktionen erhalten” beat pixel copy. Remains PARTIAL until owner decides mock label parity vs feature honesty. |
| **End status** | **PARTIAL** |

---

## D8 — General “Mehr” tab glyph

| Field | Content |
| --- | --- |
| **Status** | **CLOSED** |
| **Original** | Mock bottom bar: hamburger (`line.3.horizontal`). `GeneralTab.mehr.systemImage` was `ellipsis.circle`. AdaptiveTabBar matte chrome already aligned. |
| **Correction** | `GeneralTab.mehr` → `line.3.horizontal`. |
| **Files** | `ios/ScooterCheck/ScooterCheck/VehicleIntelligence/VehicleSessionState.swift` |
| **Commit** | `9a4de6e` |
| **Test evidence** | Symbol string asserted by code review / compile; AdaptiveTabBar binds `GeneralTab.allCases` system images. |
| **Screenshot evidence** | Structural vs settings-admin / general tab bar “Mehr” active state. Device shot pending qa-security — icon name is the material fix. |
| **Remaining limits** | None material for glyph name. |
| **End status** | **CLOSED** |

---

## Aligned (not counted as open deviations)

| Topic | Evidence |
| --- | --- |
| Core type scale | Wordmark 24 semibold; pageTitle 18 medium; section 15; menu/cardTitle 15; body 14; description 13; status/caption 12; tab/meta 11 medium; measurement/speedometer 17/40 **semibold** (owner 2026-12-05) |
| Colors / card / radius / page pad | `#12171C` / `#1D232A` / `#6BDBC2` / `#F4F7FA` / `#8996A3` / `#343D46` / success·warn·danger; card radius 12; page 18; cardPadding 12 |
| Title icons | `ScootPageHeader` / Settings / vehicle headers: text only (`icon.pageTitle: 0`) |
| Neon / glow on Settings + AdaptiveTabBar | Matte card + hairline; `Theme.Effects` gates |
| FAQ catalog honesty | Models from real catalog; expanded state is reference-only |
| Battery not APPROVED | Explicit IN_REVIEW caption retained |

---

## Soft residuals (non-material / follow-up)

- `Theme.fieldLabel` 12.5 / `fieldValue` 14.5 still slightly off body 14.  
- Accent Color/UIColor aligned to exact `#6BDBC2` = `107/255`, `219/255`, `194/255` (designer token polish).  
- Sonar sweep wedges remain soft fades (functional search chrome, not Settings list glow).  
- `SectionHeader` still *allows* optional `systemImage` (not used as page-title icon on Settings).  
- D2 brandHalf approximation (see D2 remaining limits).

---

## Screenshot / comparison notes

See **`docs/SCOOTERCHECK_DESIGN_VISUAL_COMPARISON.md`** for the structural comparison method (no fake % pixel match).

**settings-admin-final:** Dual phones — Einstellungen + Administration; left wordmark; large titles without icons; ALLCAPS/section labels; grouped matte lists; Mehr hamburger on general tab bar.

**vehicle-tabs-matte:** Five vehicle tabs; photoreal ZT3 + speed arc in mock (tokens forbid shipping neon; art PENDING).

**home-layout-reference:** Layout suggestion only; strip FAQ catalog; disconnected general Home.

**faq-expanded:** Open-state reference; default collapsed; models from code.

---

## Acceptance impact

`ACCEPTANCE.md` boxes remain open. Re-check device chrome after ios-developer closes D3/D4. D5/D6 stay owner-gated. No merge / deploy / TestFlight without owner approval.
