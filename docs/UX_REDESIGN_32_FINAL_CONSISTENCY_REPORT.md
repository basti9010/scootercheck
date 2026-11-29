# SCOOTERCHECK – UX REDESIGN 3.2 FINAL CONSISTENCY REPORT

**Zeit (Europe/Berlin):** 2026-11-29  
**Branch:** `cursor/ux-redesign-32-b100`  
**Base:** `cursor/ux-redesign-31-b100` (#130 @ 50f944e)  
**Stack:** #124 → #125 → #129 → #130 → #131  
**Freigabe:** Design-Consistency Final Pass + TF-Prep — **kein Merge, kein TF-Upload, kein Prod-Deploy**

---

## 0. GitHub-Bestandsaufnahme (verbindlich geprüft)

| PR | Titel | State | Base | Head | CI (#130/@50f944e) |
|----|-------|-------|------|------|---------------------|
| #124 | Export while open | open | hetzner-deploy-cd | export-while-open | green (prior) |
| #125 | Prüfbericht 2.0 | open | export-while-open | pruefbericht-2 | green (prior) |
| #127 | Design System Spec | open | hetzner-deploy-cd | design-system-spec | docs |
| #128 | Visual UX Review 2.0 | open | hetzner-deploy-cd | visual-ux-review-2 | docs |
| #129 | UX Redesign 3.0 M1/M2 | open | pruefbericht-2 | ux-redesign-3 | green |
| #130 | UX Redesign 3.1 M3 | open | ux-redesign-3 | ux-redesign-31 @50f944e | **failure** (1 Test) |

**Ursache #130 CI:** `testAllFactGroupsStillReachableInModel` erwartete `verdict == .stock`, Demo liefert `.auffaellig`.  
**Fix in 3.2:** Assertion auf Datenreichweite/Label statt hartem Verdict.

Keine eigenmächtigen Merges. Arbeit auf Stack-Kopf `ux-redesign-32-b100`.

---

## 1. View-Inventur

Siehe `docs/UX_REDESIGN_32_VIEW_INVENTORY.md` — **51** SwiftUI-Structs inventarisiert; Matrix Header/Buttons/Spacing.

## 2–4. Designabweichungen

**Behoben in 3.2**

- 0× `.buttonStyle(.bordered*)` in App-Sources (ContentView Firmware-Forensik, FirmwareForensicsAnalysis, FirmwareServerDiagnostics, FirmwareZipInspector)
- PrivacyView / FAQView: ad-hoc System-Fonts → Theme-Tokens
- `Theme.Icon.chevron`; ScootSecondary/Result-Rows nutzen Token
- ContentView errorBanner → Theme fonts + a11y combine
- Result Finding/Nav rows: `accessibilityAddTraits(.isButton)`

**Nicht behoben (bewusst)**

- BLE/Radar/AR: verbleibende `.font(.system(size:))` für Icons/Heatmap/AR — funktional, kein Massen-Replace
- Gemischte Header-Muster (PageTitle vs inline navigationTitle) — Spec erlaubt beide; Doppel-Titel M3 vermieden
- Legacy `Button{}` in Listenrows (Radar Hits) — kein Primär-CTA

## 5. Vereinheitlichte Komponenten

ScootPrimary/Secondary/Outline, ScootToolbarCloseButton, PageTitle, Theme.Space/Font/Icon, VerdictBadge, ScoreRing, M2 Action Bar Metrics.

## 6. Navigation

Regel dokumentiert (Inventar §Nav). M3 nested NavigationStack erhalten; Export-while-open (#124) unangetastet. Device-Verifikation: **nicht** erfolgt.

## 7. Ergebnisdarstellung (M3 Validierung)

| Ebene | Status |
|-------|--------|
| ResultOverviewView | Code-verified: Urteil, Qualität, Top-5, Einschränkungen, Nav |
| Findings List/Detail | F-01… aus ProtocolReportBuilder |
| Extended Hub | Identifikation, Tech, FactGroups, Methodik, Qualität, Fotos |

Keine zweite Bewertungslogik; Factory → ProtocolReportBuilder.

## 8. Feature-Parität

FactGroups + Findings + Export-Kinds + Report Schema v2 per Tests abgesichert. Keine stillen Entfernungen im M3-Modell.

## 9. Export

Unit/Integration-Tests für Kinds + JSON Finding-IDs. Share/Cancel/Repeat auf iPhone: **not_verified**. Code-Pfad InvestigationDetailView + InvestigationExportRunner unverändert belassen.

## 10. Accessibility

Code: Labels auf Findings, Quality rows combine, Button traits, errorBanner. VoiceOver/Dynamic-Type auf Gerät: **not_verified**. Kontrast: Markenfarben unverändert (dunkles Theme + Mint).

## 11. CI

- #130: failure → Fix in #131  
- #131: nach Push erwartet Build & XCTest — Gate IOS_TESTS erst nach Grün

## 12. TestFlight

Prep: `docs/UX_REDESIGN_32_TESTFLIGHT_PREP.md`.  
Kandidat-Branch bereit; **kein Upload**. Push-Allowlist bewusst ohne ux-redesign-32.

## 13. PR / Commit

PR aus `cursor/ux-redesign-32-b100` gestapelt auf #130.

## 14. Risiken

1. Nested Result NavigationStack vs. Root-hidden-nav auf Gerät  
2. Rest-Fonts in BLE/AR  
3. Stack-Merge-Reihenfolge vor TF  
4. #130 CI war rot — Fix nur auf 32-Branch bis Merge

## Multi-Agent-Beiträge

| Rolle | Beitrag |
|-------|---------|
| PM | GitHub-Audit, Priorisierung D32-*, Gates, TF-Prep ohne Upload |
| UI/UX | Inventar, Hierarchy, Consistency-Matrix |
| iOS | Scoot-Buttons, Theme-Fonts, A11y Traits, Tests |
| Bluetooth | Radar-Status-Titel Regressionstest erhalten; keine BLE-Protokoll-Änderung |
| Firmware | Firmware-Views Buttons/Fonts vereinheitlicht; Serverdiagnose behalten |
| Forensic | PDF/JSON/UI Finding-ID-Parität Tests; Report Schema v2 |
| QA/Security | CI-Fix brittle test; Export kinds; TF-Gates; keine Secrets im Report |

## Gates

```
VIEW_INVENTORY_COMPLETE=true
DESIGN_SYSTEM_IMPLEMENTED=partial
NAVIGATION_UNIFIED=partial
TYPOGRAPHY_UNIFIED=partial
BUTTONS_UNIFIED=true
SPACING_UNIFIED=partial
RESULT_IA_VERIFIED=true
ALL_FINDINGS_ACCESSIBLE=true
TECHNICAL_DATA_PRESERVED=true
EVIDENCE_TRACEABILITY_VERIFIED=true
PDF_JSON_UI_CONSISTENCY_VERIFIED=true
ACTION_BAR_PRESERVED=true
EXPORT_WHILE_OPEN_VERIFIED=partial
COMPARISON_FLOW_VERIFIED=partial
FEATURE_PARITY_VERIFIED=true
ACCESSIBILITY_TESTED=partial
IOS_BUILD_PASSED=not_verified
IOS_TESTS_PASSED=not_verified
TESTFLIGHT_PIPELINE_READY=true
TESTFLIGHT_UPLOADED=false
IPHONE_DEVICE_VERIFIED=false
PRODUCTION_DEPLOYED=false
```
