# SCOOTERCHECK 5.0 — UI / Navigation Constraints

**Status:** Constraints only (docs) — **no visual redesign implementation**  
**Zeit (Europe/Berlin):** 2026-12-04  
**Basis:** `Theme.swift`, `ScootDesign.swift`, `docs/SCOOTERCHECK_DESIGN_SYSTEM_SPECIFICATION.md`, `docs/NAVIGATION_40_ADMIN_DIAGNOSTICS.md`, `ContentView.AppScreen` / Side Menu  
**Owner-Driven Design Workflow §32:** Final visual redesign **WAITING** for `design/ui-5.0` **APPROVED** artifacts. Technical `TabView` scaffolding with **existing tokens only** is allowed.

---

## 0. Binding decision (read first)

| Allowed now | Forbidden until APPROVED |
|-------------|--------------------------|
| Document IA mapping (this file) | New brand look / second accent / glow / marketing heroes |
| Technical TabView / root scaffolding using `Theme` + existing Scoot* components | Inventing VehicleDashboard visuals not backed by approved mockups |
| Reuse of listed components for Identity / Battery / Live metrics | Pixel redesign of chrome, wordmark motion, or result action bar |
| Mapping current screens → conceptual tabs | Shipping “5.0 look” without entries in `design/ui-5.0/DESIGN_APPROVALS.md` |

**Approved design count today:** **0** — see `design/ui-5.0/DESIGN_APPROVALS.md`.

Tokens remain: background `#12161C` / `#12171C`, accent `#6BDBC2`, compact professional density (UI/UX designer brief).

---

## 1. CURRENT navigation IA (shipped)

### 1.1 Root model — `ContentView.AppScreen`

| Case | Role today |
|------|------------|
| `.home` | BLE Auslesen / Start-Landing / Geräteliste / Scan-Flow |
| `.investigate` | Hub „E-Scooter-Analyse“ (`InvestigationHubView`) |
| `.overview` | „Gespeicherte Analysen“ (`ProtocolHistoryOverviewView`) |
| `.result` | Integrity-Ergebnis (M3: Overview → Findings → Extended) |
| `.find` | Hub + Unterziele Radar / Karte / Wächter / Signalfinder |
| `.pedelec` | Pedelec-Auswerten (Feature-Flag) |

Chrome: `AppChromeHeaderBar` + `FloatingAppBrandWordmark` + left drawer (`sideMenuPanel`). Not a system `TabView`.

### 1.2 Side menu (Navigation 4.0)

**Primary**

1. **E-Scooter-Analyse** — selected for `.investigate` \| `.overview` \| `.home` \| `.result`  
   Subtitle: Auslesen · Firmware · Berichte → opens `.investigate`
2. **E-Scooter finden** — selected for `.find`  
   Subtitle: Radar · Gerätewächter · Signalfinder

**Secondary („Weitere Bereiche“)**

3. **Wissensbasis** → FAQ sheet  
4. **Einstellungen** → Settings sheet (Datenschutz · Administration · Konto/Abmelden)

**Footer:** optional **Trennen** when connected; `AppCopyrightFooter`.

### 1.3 Hub drill-downs (unchanged feature set)

| Hub | Children |
|-----|----------|
| E-Scooter-Analyse | Auslesen · Firmware · Kombiniert · Gespeicherte Analysen · Resume |
| E-Scooter finden | Radar (+ Karte) · Geräte-Wächter · Signal-Finder |
| Einstellungen | Privacy · Admin (push) · Konto · Auslesen-Defaults · Radar options |

Functions stay; only presentation may later map to tabs.

---

## 2. APPROVED conceptual tabs (IA target — not yet visual)

Conceptual information architecture for ScooterCheck 5.0. Labels are Owner-approved **names**; visuals are **not** approved.

### 2.1 General (app root)

| Tab | Intent | Current surfaces to map |
|-----|--------|-------------------------|
| **Home** | Orientierung / Start / letzte Arbeit | Start-Landing, resume rows, entry to Analyse/Finden |
| **Finden** | Geräte in der Nähe suchen | `.find` hub + Radar / Wächter / Signalfinder |
| **Prüfen** | Auslesen & Untersuchung starten | `.investigate` + `.home` Auslesen-Flow + Firmware/Kombiniert |
| **Akten** | Gespeicherte Analysen / Historie | `.overview` / Protocol History / Investigation store |
| **Mehr** | Wissensbasis, Einstellungen, Admin, Konto | FAQ · Settings · Admin · Abmelden |

### 2.2 Vehicle (session / connected scooter context)

| Tab | Intent | Current surfaces to map |
|-----|--------|-------------------------|
| **Live** | Live-Telemetrie während Verbindung | `liveTelemetryCard` / `LiveTelemetrySnapshot` in ContentView |
| **Gerät** | Geräteidentität & Verbindung | `ScooterDeviceCard`, SN/Modell, BLE-Detail, Disconnect |
| **Daten** | Roh-/Messdaten, Register, Fact-Gruppen | Extended Hub FactGroups, dump/raw, quality rows |
| **Analyse** | Urteil, Findings, Methodik | `ResultOverviewView`, Findings list/detail, score/verdict |
| **Details** | Erweiterte Identifikation, Firmware, Fotos, Export | `ResultExtendedHubView`, export/action bar, photos |

### 2.3 Mapping notes (constraints)

- Do **not** delete Navigation-4.0 entry points until tabs cover the same jobs.
- Admin remains under **Mehr → Einstellungen → Administration** (not a root tab).
- `.result` / vehicle tabs activate only with an active reading/session — empty states use `ScootEmptyStateCard`.
- Technical scaffolding may introduce a `TabView` (or equivalent) whose items mirror §2.1 / §2.2, but chrome must stay Theme-token based until APPROVED mockups land.

---

## 3. Visual redesign gate (Owner-Driven §32)

```
FINAL_VISUAL_REDESIGN = WAITING_FOR design/ui-5.0 APPROVED artifacts
TECHNICAL_TABVIEW_SCAFFOLDING = ALLOWED (existing Theme / Scoot* tokens only)
NEW_BRAND_LOOK = FORBIDDEN
APPROVED_SCREEN_COUNT = 0
```

Before any UI PR claims “5.0 redesign”:

1. Screen mockup or written layout exists under `design/ui-5.0/`.
2. Owner marks it **APPROVED** in `DESIGN_APPROVALS.md`.
3. Implementation reuses §4 components; no parallel design library.

---

## 4. Reusable components (VehicleDashboard / Identity / Battery)

Reuse only — **do not invent a new brand look**. Prefer composition of existing tokens.

### 4.1 Chrome & navigation

| Component | Source | Use for |
|-----------|--------|---------|
| `Wordmark` / `FloatingAppBrandWordmark` | ScootDesign.swift | App brand |
| `AppChromeHeaderBar` / `AppChromeSheetHeader` | ScootDesign.swift | Root / sheet chrome |
| `MenuGlyphButton` | ScootDesign.swift | Drawer open (until tabs replace) |
| `PageTitle` / `SectionHeader` / `FindSubpageHeader` | Theme.swift | Titles / back |
| `ScootFunctionCard` | Theme.swift | Hub entries (Finden / Prüfen / Mehr) |
| `ScootEmptyStateCard` | Theme.swift | Empty Live/Akten/Vehicle |
| `.scootPagePadding()` / `.scootCard()` / `.scootField()` | Theme.swift | Layout |

### 4.2 Actions & status

| Component | Source | Use for |
|-----------|--------|---------|
| `ScootPrimaryButton` / `ScootSecondaryButton` / `ScootOutlineButton` | ScootDesign.swift | CTAs |
| `ScootActionPrimaryButton` / `ScootActionChipButton` / `ScootActionFeatureCard` | ScootDesign.swift | Result / Vehicle action strip |
| `ScootToolbarCloseButton` | ScootDesign.swift | Sheets |
| `VerdictBadge` | ScootDesign.swift | Analyse status chip |
| `ScoreRing` | IntegrityResultChrome.swift | Seriennähe on Analyse / Dashboard header |
| `Theme.verdict` / `Theme.fact` | Theme.swift | Status color only |

### 4.3 Identity / Gerät

| Component | Source | Use for |
|-----------|--------|---------|
| `ScooterDeviceCard` | AuslesenDeviceViews.swift | Device row (thumb · ID · model · RSSI) |
| `ScooterModelThumbnail` | ScooterThumbnail.swift | Vehicle silhouette |
| `BleDeviceListSortFilterBar` | Theme.swift | Finden lists |
| Result `identificationCard` pattern (`kv` rows in `ResultExtendedHubView`) | ResultInvestigationViews.swift | Structured identity fields |
| `InvestigationIdentity` (logic) | InvestigationModels.swift | Conflict/compatible — UI must confirm identity change |

### 4.4 Battery / Live metrics

| Component / pattern | Source | Use for |
|---------------------|--------|---------|
| `liveTelemetryCard` + `liveMetric` grid | ContentView.swift | Live tab scaffolding (extract later; keep token fonts/colors) |
| `LiveTelemetrySnapshot` | LiveTelemetry.swift | Data only |
| Battery-related `MeasuredFact` via `FactRow` | IntegrityResultChrome / Analyzer | Battery facts on Daten/Analyse |
| `FactRow` | IntegrityResultChrome.swift | One measurement row (status icon · found · expected) |
| `ResultFactGroupView` | ResultInvestigationViews.swift | Grouped Daten sections |

### 4.5 Explicit non-goals for these surfaces

- No new gradient “dashboard” skins, pill-stat strips, or decorative hero cards.
- Cards only where interaction/grouping already requires `.scootCard` / `ScootFunctionCard` (Design Spec §12).
- Battery UI = values + FactRow status language; not a new gauge brand unless APPROVED.

---

## 5. Accessibility & responsive risks (ContentView density)

ContentView remains a large root coordinator (scan, result, menus, sheets, comparison flows). Density risks for 5.0 scaffolding:

| Risk | Why | Constraint |
|------|-----|------------|
| **Touch targets** | Compact lists + chip bars; Primary already ≥44 via `Theme.Control.buttonMinHeight` | Keep 44×44 for menu/back/chips; don’t shrink for TabBar items |
| **Dynamic Type** | Most UI uses `Theme.*` fonts × `textScale`; Live metrics still use ad-hoc `.caption2` / `.footnote` | When extracting Live tab, migrate metrics to Theme tokens |
| **VoiceOver hierarchy** | Drawer + Floating wordmark + nested result NavigationStack | Tab scaffolding must not stack duplicate headers; hide inert layers (`accessibilityHidden`) like Find hub |
| **Focus / reduce motion** | Drawer + push transitions honor `accessibilityReduceMotion` in Find hub | Tab switches: `Theme.Motion.rootCrossfade` or `.reduced` |
| **Information overload on `.result`** | Overview packs score, limitations, quality, findings, telemetry, action bar | Vehicle tabs must **split** jobs (Live vs Analyse vs Details) — don’t paste full ContentView stack into one tab |
| **Small phones / landscape** | Drawer uses 76% width; result action bar height budget idle ≤ ~72 pt (+ safe area) per Visual UX Review 2.0 | Tab bar + action bar must not stack to obscure primary CTA |
| **Contrast** | Dark bg + mint accent; danger/warn sparingly | No light surfaces or low-contrast muted-on-muted for identity/battery values |
| **German copy** | Primary labels DE | Tab titles: Home / Finden / Prüfen / Akten / Mehr and Live / Gerät / Daten / Analyse / Details |

---

## 6. Implementation checklist (engineers)

- [ ] Any TabView uses only Theme + §4 components  
- [ ] No screen marked “redesigned” unless listed APPROVED in `design/ui-5.0/DESIGN_APPROVALS.md`  
- [ ] Feature parity with Navigation 4.0 hubs preserved  
- [ ] Admin stays behind Settings (Mehr)  
- [ ] Destructive / identity-changing actions keep confirmation dialogs  
- [ ] A11y: labels on tabs, combine on metric cells, Reduce Motion on root crossfade  

---

## 7. References

- `ios/ScooterCheck/ScooterCheck/Theme.swift`
- `ios/ScooterCheck/ScooterCheck/ScootDesign.swift`
- `ios/ScooterCheck/ScooterCheck/ContentView.swift` (`AppScreen`, `sideMenuPanel`, `liveTelemetryCard`)
- `docs/NAVIGATION_40_ADMIN_DIAGNOSTICS.md`
- `docs/SCOOTERCHECK_DESIGN_SYSTEM_SPECIFICATION.md`
- `docs/SCOOTERCHECK_VISUAL_UX_REVIEW_2.md` (result IA / action-bar budget)
- `design/ui-5.0/DESIGN_APPROVALS.md`
- `.cursor/agents/ui-ux-designer.md`
