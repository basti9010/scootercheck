# ScooterCheck 5.0 — Analyse / Firmware-Labor UI honesty

**Status:** PASS (design-completion chrome honesty)  
**Date:** 2026-12-05  
**Branch:** `cursor/design-completion-visual-validation-b100`  
**Role:** `.cursor/agents/firmware-analyst.md`  
**Scope:** Analyse tab, Factory Intelligence stock hits, Firmware-Forensik hub **and** analysis chrome — **no new engines**.

---

## Executive verdict

**PASS.** Analyse / Firmware-Labor UI 5.0 chrome preserves epistemic honesty:

1. Factory Intelligence stock hits remain **trust-labeled**; catalog version membership is **not** treated as stock/OEM installation proof (`versionIsNotStockProof` retained on Analyse, Gerät, Hub, Analysis „Mehr erfahren“).
2. `FirmwareForensicsHubView` **and** `FirmwareForensicsAnalysisView` use `ScootPageHeader` + matte `Theme.card` / hairline cards; file ≠ installed; no fabricated SoH / flash / unlock / write UI.
3. SHA-256 / MD5 integrity rows and server progress stay measurement-backed; empty evidence is stated, not invented.
4. `VehicleAnalysePlaceholderView` still routes to the existing result / investigate shells via `openClassicShellWhileConnected()` — **no BLE disconnect**.

---

## Design-completion notes (2026-12-05)

| Surface | Change | Honesty gate |
|---------|--------|--------------|
| `FirmwareForensicsHubView` | Keep `ScootPageHeader`; reinforce no Flash/Unlock/Write; surface `versionIsNotStockProof` | Matte `ScootFunctionCard` only; no write actions |
| `FirmwareForensicsAnalysisView` | Replace `navigationTitle` + `Theme.surfaceSecondary` with `ScootPageHeader` + matte `Theme.card`/`Theme.line` | Integrity digests labeled as measured; empty evidence → „nicht erfunden“; progress from wire `progressPercent` |
| Factory Intelligence / Analyse / Gerät | **Unchanged** trust labels + version≠stock proof | Catalog hit ≠ OEM install proof |
| Flash / Unlock / Write | **Absent** from hub + analysis chrome | Spec `07-forensics` APPROVED |

**Out of scope (unchanged):** Dual-Source correlators, PDF scorers, server/Ghidra job engines, Battery IN_REVIEW SoH layout, inventing Firmware-Labor mock findings from `firmware-lab.jpg`.

Source contracts: `UXRedesign32ConsistencyTests.testUI50ApprovedChromeSourceContracts` asserts ScootPageHeader, SHA-256 copy, version≠proof, and no flash/unlock chrome strings on hub + analysis.

---

## 1. Factory Intelligence — trust labels; version ≠ stock proof

| Check | Result | Evidence |
|-------|--------|----------|
| Stock hits reuse `StockFirmwareCatalog` only | PASS | `FactoryIntelligence.stockHits` → `StockFirmwareCatalog.analyze` (no second reference system) |
| Every hit carries `FactoryReferenceTrust` | PASS | Catalog row + per-component hits |
| UI shows trust in German | PASS | `FactoryReferenceTrust.germanLabel` + Analyse copy `Vertrauen: …` |
| Match labels are human German, not raw enum | PASS | `component.match.label` (e.g. `im Serienkatalog`) |
| Version / Katalogtreffer ≠ Originalfirmware proof | PASS | Shared `FactoryIntelligence.versionIsNotStockProof` on Analyse, Gerät, Hub, Analysis disclosure |
| Catalog hit ≠ Manipulationsnachweis | PASS | Notes: „Nicht automatisch als Manipulationsnachweis werten“ + version≠proof line |
| `validatedOriginalFirmware` wording | PASS | German label clarified to **„Katalogtreffer (Serienliste)“** so UI does not overclaim OEM origin |

**Rule encoded for chrome:** a listed version string proves catalog membership only — not that the image is OEM-authentic, currently installed as stock, or free of other manipulation.

---

## 2. Firmware-Forensik hub / analysis headers

| Surface | Header | Honesty copy |
|---------|--------|--------------|
| `FirmwareForensicsHubView` | `ScootPageHeader` (UI 5.0) | File ≠ installed; no Flash/Unlock/Aktivierung/Tuning; version≠stock proof |
| Modes | Matte `ScootFunctionCard` | File-only / Dual-Source; read/analyse only |
| `FirmwareForensicsAnalysisView` | `ScootPageHeader` („Datei allein“ / „Mit Auslese“) | Same posture; SHA-256 integrity; empty evidence not invented; wire progress honest |
| Analyse tab | `ScootPageHeader("Analyse", …)` | Factory Intelligence disclaimer + trust labels |
| Gerät tab (related) | `ScootPageHeader("Gerät", …)` | Same version≠stock proof caption under Serien & Firmware |

No SoH inventing, no „Serienzustand garantiert“ from version alone, no fabricated firmware health claims, **no flash/unlock/write UI**.

---

## 3. VehicleAnalysePlaceholderView routing (no disconnect)

```
VehicleChromeHost (.analyse)
  → VehicleAnalysePlaceholderView
       onOpenResult     → ContentView.openClassicResultFromVehicleMode()
       onOpenInvestigate → ContentView.openClassicInvestigateFromVehicleMode()
            → AppNavigationCoordinator.openClassicShellWhileConnected()
                 suppressVehicleHost = true
                 chromeMode stays .vehicle  (BLE session kept)
            → screen = .result | .investigate
```

| Check | Result |
|-------|--------|
| P0-REG-1 classic shell pin | Covered by `testClassicShellPinKeepsVehicleSessionButHidesHost` |
| Result with existing `IntegrityResult` | Opens `.result` without disconnect |
| No result yet | Falls through to investigate hub |
| Resume | `resumeVehicleHost` / `selectVehicle` clears pin |

Nav row subtitle already states: „Bleibt verbunden — öffnet Untersuchung/Ergebnis“.

---

## 4. Chrome/copy fixes applied

**Prior pass (`cursor/firmware-honesty-chrome-302c` / #152 tip):**

1. `FactoryIntelligence.swift` — `germanLabel`, `versionIsNotStockProof`, German `matchLabel`, honesty notes on every hit.
2. `VehicleModeViews.swift` — Analyse trust UI + visible disclaimer/notes; Gerät firmware honesty caption.
3. `FirmwareForensicsHubView.swift` — `ScootPageHeader` + file≠installed / no-flash honesty line.
4. Tests — assert German trust label, match label, and version≠proof copy.

**Design-completion pass (this branch):**

1. `FirmwareForensicsAnalysisView.swift` — `ScootPageHeader`, matte cards, honesty strip, empty-evidence copy, measured SHA-256 caption, honest server progress.
2. `FirmwareForensicsHubView.swift` — version≠stock proof line + Unlock/Write denial in mode subtitles.
3. `UXRedesign32ConsistencyTests` — source contracts for hub + analysis APPROVED chrome.

---

## 5. Spec alignment

- `design/ui-5.0/07-forensics/specification.md` — deviation alone ≠ manipulation proof; no invented evidence; no activation/tuning/flash.
- `design/ui-5.0/04-device/specification.md` — „Versionsangabe allein beweist keine Originalfirmware.“
- Implementation plan §3.8 / §3.5 — Analyse APPROVED; version ≠ stock proof via Factory Intelligence.
- Design completion plan — firmware-analyst owns Firmware lab chrome honesty only.

---

## Verdict

**PASS** — Analyse / Firmware-Labor UI 5.0 APPROVED chrome is honesty-preserving after design-completion hub + analysis matte/header fixes.
