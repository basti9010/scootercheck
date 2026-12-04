# ScooterCheck 5.0 — Design Implementation Abschlussbericht

**Datum:** 2026-12-04 (Europe/Berlin)  
**Rolle:** project-manager  
**Worktree:** `/tmp/scootercheck-5-uvi`  
**Branch:** `cursor/ui50-approved-design-b100`  
**Bericht-HEAD:** `4b84325018860531e3cd42eabdc9160f66214b11`
**PR:** [#152](https://github.com/basti9010/scootercheck/pull/152) (stacked on #151)

---

## Explicit gate — NO merge / deploy / TestFlight

| Action | Status |
|--------|--------|
| Merge to main / stack base | **NO** — not requested; `ACCEPTANCE.md` open |
| Hetzner / production deploy | **NO** |
| TestFlight / App Store | **NO** |
| Pixel / technical Owner acceptance | **NO** — visual APPROVED ≠ tech Abnahme |

Design package + partial Swift chrome land on this feature branch only. Owner + full `ACCEPTANCE.md` checklist required before any release path.

---

## 1. Binding dependency — PR #151

| Item | Value |
|------|-------|
| **PR** | [#151](https://github.com/basti9010/scootercheck/pull/151) — *feat(ios): ScooterCheck 5.0 — Universal Vehicle Intelligence (scaffold)* |
| **PR tip (design basis)** | `7da08e8f2cf6df16e836f256f7252d839a53b8f7` |
| **PR head ref** | `cursor/scootercheck-5-uvi-b100` |
| **PR base** | `cursor/shu-deep-readout-b100` @ `edbfc1be007fd281123086c2611dd2c1912b41b4` |
| **PR state** | open, mergeable (scaffold still separate from this design branch) |
| **What #151 provides** | Adaptive General/Vehicle chrome, `VehicleIntelligence/*`, capability + data-quality models, live/battery/identity/expert scaffolds, Theme `Radius.medium`, P0-REG-1 (`suppressVehicleHost`), iOS CI green on `f018d97` |
| **Rule** | Do **not** re-scaffold UVI. Visual work sits **on top of** #151 tip. No second BLE stack / design library. |

`git merge-base HEAD 7da08e8` = `7da08e8` — this branch contains #151 tip and adds design + Swift chrome commits above it.

---

## 2. Commit SHAs on this branch (`7da08e8..HEAD`)

| SHA (short) | Full SHA | Summary |
|-------------|----------|---------|
| `92721f9` | `92721f94d8848ef284a9aadc3e194248e5858344` | docs(design): ingest APPROVED ScooterCheck UI 5.0 design package |
| `abc725b` | `abc725b549f9ab38a3f3bf504b1b07b7dfed3d1f` | docs: ScooterCheck 5.0 design implementation plan (module→Swift map) |
| `2ff4640` | `2ff4640be21fa590f2557d219851526fa0f766a5` | docs(ui): Theme.swift token delta for ScooterCheck 5.0 |
| `e160e72` | `e160e727e97c57ea257a774cedcb732c9185a194` | feat(ios): supported vehicle types in collapsed FAQ from real catalog |
| `6e69762` | `6e69762bf2f126c55d0ac91f7664b69ad4d67bd0` | docs(qa): ScooterCheck 5.0 design package QA gate (PASS) |
| `1972e8d` | `1972e8d4052e977eba755bd5177bf54fe30056f7` | feat(ios): apply APPROVED UI 5.0 tokens and matte chrome |
| `68d9dd0` | `68d9dd0e1c1c2c4f082b46bef8f6c109e90be549` | feat(ios): UI 5.0 Home landing without model catalog |
| `49e1f40` | `49e1f40781003291fd65a167f921c5717536d8c3` | feat(ios): UI 5.0 settings groups + pending thumbnail honesty |
| `8f75fd8` | `8f75fd8ad561c9426aceda971ed4fc05be4f8896` | docs(qa): refresh SC5 design QA gate vs ACCEPTANCE on 49e1f40 |
| `55377c9` | `55377c9198e8b2efac5d692c6121ffc5a7b960f6` | docs(ble): UI 5.0 design BLE safety regression gate (PASS) |

**Diff footprint vs #151 tip:** design package (`design/ui-5.0/**`), plan/token/QA/BLE-regression docs, FAQ honesty, Theme/ScootDesign matte chrome, AdaptiveTabBar + VehicleModeViews, Home landing, Settings groups, thumbnail → `scooter_generic` only. **No** `BleWriteGate` / `BleClient` write-path changes in this range.

---

## 3. Module status table

Source of truth: `design/ui-5.0/DESIGN_APPROVALS.md` + `DESIGN_MASTER_SPEC.md` (Stand 04.12.2026).

| Modul | Design status | Swift on this branch | Notes |
|-------|---------------|----------------------|-------|
| Designsystem | **APPROVED** | Partial — shipped | Tokens in `Theme.swift`; shared chrome in `ScootDesign.swift` (`ScootPageHeader`, matte cards/lists) |
| Startseite und FAQ | **APPROVED** | Partial — shipped | Home without model catalog (`ContentView`); FAQ collapsed + real catalog families (`FAQContent` / tests) |
| Navigation | **APPROVED** | Partial — shipped | Matte AdaptiveTabBar chrome; IA labels preserved; #151 session/P0-REG-1 retained |
| Live | **APPROVED** | Partial — shipped | Matte Live dashboard chrome in `VehicleModeViews`; no DesignPendingBanner on APPROVED surfaces |
| Gerät | **APPROVED** | Partial — shipped | Matte identity chrome; thumbnail honesty → generic |
| Batterie | **IN_REVIEW** | Style-only | Caption `IN_REVIEW — Design noch nicht freigegeben`; **no** final cell-diagram / layout invention |
| Daten und Fahrten | **APPROVED** | Partial — shipped | Matte Daten hub chrome (scaffold content from #151) |
| Analyse und Firmware-Labor | **APPROVED** | Partial — shipped | Matte Analyse chrome; forensics hub wiring from #151 |
| Details | **APPROVED** | Partial — shipped | Matte Expert Inspector chrome |
| Finden | **APPROVED** | Partial — shipped | `ScooterFindHubView` + related chrome (`9ef4a43`) |
| Akten | **APPROVED** | Partial — shipped | History/Privacy chrome pass (`9ef4a43`); imagery stays generic |
| Einstellungen und Administration | **APPROVED** | Partial — shipped | Grouped Settings + Admin matte pass (`SettingsView`, `AdminViews`) |
| **Fahrzeugbilder** | **PENDING** | Forced generic | `vehicle-assets.json`: fallback PENDING; **25/25** motifs PENDING → display **`scooter_generic` only** |

APPROVED = visual direction + rules, **not** pixel-perfect or technical Abnahme.

---

## 4. What shipped in Swift (this branch)

### 4.1 Foundation / tokens

- `Theme.swift` — map APPROVED `design-tokens.json` onto existing Theme names (dark `#12161C`, accent `#6BDBC2`, matte surfaces; no neon/glow/underglow).
- `ScootDesign.swift` — extended `ScootPageHeader` / shared list+card chrome; wordmark hierarchy without large title icons.
- Docs: `docs/SCOOTERCHECK_5_DESIGN_TOKEN_DELTA.md`, `docs/SCOOTERCHECK_5_DESIGN_IMPLEMENTATION_PLAN.md`.

### 4.2 Navigation + vehicle tabs

- `AdaptiveTabBar.swift` — matte General/Vehicle tab chrome.
- `VehicleModeViews.swift` — Live / Gerät / Daten / Analyse / Details / Batterie use `ScootPageHeader` + matte surfaces; Battery keeps explicit **IN_REVIEW** caption.

### 4.3 General-mode surfaces

- `ContentView.swift` — Home landing without full model catalog (connect / last vehicles / last investigations / quick actions pattern).
- `FAQContent.swift` + `FAQView.swift` + `FAQCatalogTests` — supported types from real `ScooterFamily` / catalog only; collapsed-by-default.
- `SettingsView.swift` + `Auth/AdminViews.swift` + `AuthGateView.swift` — grouped Settings/Admin toward final mockup authority.

### 4.4 Vehicle imagery honesty

- `ScooterThumbnail.swift` (+ asset tests) — resolvers force `scooter_generic` while `vehicle-assets.json` remains PENDING.
- No family-specific art wired for UI 5.0 chrome.

### 4.5 Explicitly not shipped

- Final Battery layout / cell diagram.
- Per-model vehicle PNGs.
- Full Finden / Akten visual redesign pass.
- Simulator screenshot Abnahme vs `design/ui-5.0/screens/`.
- Merge, deploy, TestFlight.

---

## 5. Design package + QA references

| Artifact | Role |
|----------|------|
| `design/ui-5.0/DESIGN_MASTER_SPEC.md` | Cross-cutting rules; #151 @ `7da08e8` basis |
| `design/ui-5.0/DESIGN_APPROVALS.md` | Module APPROVED / Batterie IN_REVIEW / images PENDING |
| `design/ui-5.0/ACCEPTANCE.md` | Owner Cursor Abnahme checklist (all open) |
| `design/ui-5.0/design-tokens.json` | Token input |
| `design/ui-5.0/vehicle-assets.json` | 25 PENDING motifs |
| `design/ui-5.0/screens/` | Mockup references (Settings/Admin final wins) |
| `docs/SCOOTERCHECK_5_DESIGN_QA_GATE.md` | Design QA gate **PASS** (refreshed); does not approve merge/TF |
| `docs/SCOOTERCHECK_5_DESIGN_BLE_REGRESSION.md` | BLE safety regression gate **PASS** on design range |
| Prior UVI report | `docs/SCOOTERCHECK_5_ABSCHLUSSBERICHT.md` (scaffold on `cursor/scootercheck-5-uvi-b100`) |

---

## 6. Open ACCEPTANCE.md items (all unchecked)

From `design/ui-5.0/ACCEPTANCE.md`:

- [ ] Wortmarke 24 pt, Seitentitel 18 pt, keine großen Titelicons, gleiche Hierarchie
- [ ] Matte Farben; keine weißen Bildhintergründe / Neon; konsistente Karten und 18-pt-Ränder
- [ ] Native SF Pro, Dynamic Type, VoiceOver, Reduce Motion, 44-pt-Bedienflächen
- [ ] Kleine/große iPhones, DE/EN, Hoch/Quer; keine Überlagerung / abgeschnittene IDs
- [ ] Beide Navigationsmodi; Verbindungsverlust / Wiederverbindung / bewusstes Trennen
- [ ] FAQ standardmäßig eingeklappt; Modellliste nur aus belegtem Katalog
- [ ] Fahrzeugname nur bei vorhandenem Namen; korrekte Bildzuordnung oder neutrales Fallback
- [ ] Fehlende/alte/geschätzte/gemessene Daten klar unterscheiden; Quellen/Zeitstempel
- [ ] Keine unberechtigten Datenzugriffe / Fahrzeug-Schreibfunktionen; Sicherheitsprüfungen erhalten
- [ ] Simulator-Screenshots je Ansicht vs Referenzen; Abweichungen dokumentieren
- [ ] Regressionstests und CI; Hardwarevalidierung getrennt ausweisen
- [ ] **Keine automatische Veröffentlichung oder Merge**

---

## 7. Remaining work (implementation plan WPs)

| WP | Status on this branch |
|----|------------------------|
| WP-D0 Designsystem + Navigation chrome | Largely landed (tokens + tab/header chrome) |
| WP-D1 Home, FAQ, Mehr/Settings | Partially landed |
| WP-D2 Live, Gerät, Daten, Analyse, Details | Chrome landed; content/scaffold from #151 |
| WP-D3 Akten | Open |
| WP-D4 Battery | Style-only + IN_REVIEW caption; layout still open |
| WP-QA Screenshot / a11y / CI Abnahme | Open (design package QA PASS only; full ACCEPTANCE open) |

---

## 8. Safety carry-forward

- Single `BleClient`; `BleWriteGate` default-deny untouched in design range.
- Read-only; no flash / tune / unlock / limit-change UI from mockups.
- Mockup numbers remain fictional; SoH only when reading quality supports it.
- Vehicle art PENDING → `scooter_generic` only until Owner clears PENDING.

---

## 9. Verdict

**PARTIAL — design unlocked, Swift chrome in progress, release blocked.**

APPROVED visual direction is ingested and partially applied on top of PR #151 (`7da08e8`). Batterie remains **IN_REVIEW**; vehicle images remain **PENDING**. All `ACCEPTANCE.md` boxes open.

**NO merge. NO deploy. NO TestFlight.**


---

## 9. Visual evidence (this host)

Linux Cloud Agent has **no iOS Simulator**. Evidence package:

- Design references: `design/ui-5.0/screens/*.jpg` (also `/opt/cursor/artifacts/ui50-design-refs/`)
- Token-faithful HTML mocks (not Simulator): `/opt/cursor/artifacts/ui50-screenshots/settings-chrome-mock.png`, `home-chrome-mock.png`
- Side-by-side refs: `REF-settings-admin-final.jpg`, `REF-home-layout-reference.jpg`, `REF-vehicle-tabs-matte.jpg`

**Owner must still run Simulator screenshots vs refs for ACCEPTANCE.** Codemagic Build & XCTest is the CI gate for Swift.
