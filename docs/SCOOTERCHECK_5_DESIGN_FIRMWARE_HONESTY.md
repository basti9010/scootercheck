# ScooterCheck 5.0 — Analyse / Firmware-Labor UI honesty

**Status:** PASS (chrome/copy confirmation + minimal honesty fixes)  
**Date:** 2026-12-04  
**Branch:** `cursor/firmware-honesty-chrome-302c` (from `cursor/ui50-approved-design-b100`)  
**Role:** `.cursor/agents/firmware-analyst.md`  
**Scope:** Analyse tab, Factory Intelligence stock hits, Firmware-Forensik hub chrome — **no new engines**.

---

## Executive verdict

**PASS.** Analyse / Firmware-Labor UI 5.0 chrome preserves epistemic honesty:

1. Factory Intelligence stock hits remain **trust-labeled**; catalog version membership is **not** treated as stock/OEM installation proof.
2. `FirmwareForensicsHubView` uses `ScootPageHeader` and states file ≠ installed firmware; no fabricated SoH / flash / activation claims.
3. `VehicleAnalysePlaceholderView` still routes to the existing result / investigate shells via `openClassicShellWhileConnected()` — **no BLE disconnect**.

---

## 1. Factory Intelligence — trust labels; version ≠ stock proof

| Check | Result | Evidence |
|-------|--------|----------|
| Stock hits reuse `StockFirmwareCatalog` only | PASS | `FactoryIntelligence.stockHits` → `StockFirmwareCatalog.analyze` (no second reference system) |
| Every hit carries `FactoryReferenceTrust` | PASS | Catalog row + per-component hits |
| UI shows trust in German | PASS | `FactoryReferenceTrust.germanLabel` + Analyse copy `Vertrauen: …` |
| Match labels are human German, not raw enum | PASS | `component.match.label` (e.g. `im Serienkatalog`) |
| Version / Katalogtreffer ≠ Originalfirmware proof | PASS | Shared `FactoryIntelligence.versionIsNotStockProof` on Analyse section, Gerät firmware block, and hit notes |
| Catalog hit ≠ Manipulationsnachweis | PASS | Notes: „Nicht automatisch als Manipulationsnachweis werten“ + version≠proof line |
| `validatedOriginalFirmware` wording | PASS | German label clarified to **„Katalogtreffer (Serienliste)“** so UI does not overclaim OEM origin |

**Rule encoded for chrome:** a listed version string proves catalog membership only — not that the image is OEM-authentic, currently installed as stock, or free of other manipulation.

---

## 2. Firmware-Forensik hub / related headers

| Surface | Header | Honesty copy |
|---------|--------|--------------|
| `FirmwareForensicsHubView` | `ScootPageHeader` (UI 5.0) | „Importierte Datei ≠ installierte Fahrzeug-Firmware… Abweichung allein ist kein Manipulationsbeweis.“ |
| Modes | Existing cards | File-only / Dual-Source; no flash / activation / tuning UI |
| Analysis / server diag | Existing `navigationTitle` shells | Unchanged; still evidence-tier language in pipeline docs/models |
| Analyse tab | `ScootPageHeader("Analyse", …)` | Factory Intelligence disclaimer + trust labels |
| Gerät tab (related) | `ScootPageHeader("Gerät", …)` | Same version≠stock proof caption under Serien & Firmware |

No SoH inventing, no „Serienzustand garantiert“ from version alone, no fabricated firmware health claims in this chrome.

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

## 4. Chrome/copy fixes applied (this pass)

1. `FactoryIntelligence.swift` — `germanLabel`, `versionIsNotStockProof`, German `matchLabel`, honesty notes on every hit.
2. `VehicleModeViews.swift` — Analyse trust UI + visible disclaimer/notes; Gerät firmware honesty caption.
3. `FirmwareForensicsHubView.swift` — `ScootPageHeader` + file≠installed / no-flash honesty line.
4. Tests — assert German trust label, match label, and version≠proof copy.

**Out of scope (intentionally unchanged):** analysis engines, Dual-Source correlators, PDF scorers, server/Ghidra jobs, Battery IN_REVIEW SoH layout.

---

## 5. Spec alignment

- `design/ui-5.0/07-forensics/specification.md` — deviation alone ≠ manipulation proof; no invented evidence.
- `design/ui-5.0/04-device/specification.md` — „Versionsangabe allein beweist keine Originalfirmware.“
- Implementation plan §3.8 / §3.5 — Analyse APPROVED; version ≠ stock proof via Factory Intelligence.

---

## Verdict

**PASS** — Analyse / Firmware-Labor UI 5.0 chrome is honesty-preserving after the chrome/copy fixes above.
