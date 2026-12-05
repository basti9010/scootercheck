# ScooterCheck 5.0 — Forensic / Analyse + Akten chrome

**Scope:**  
- Analyse: `Integrity/ResultInvestigationViews.swift`, `Integrity/IntegrityResultChrome.swift`  
- Akten: `History/ProtocolHistoryOverviewView.swift`, `Investigation/InvestigationHubView.swift` (+ `InvestigationModels` / `ProtocolHistoryStore` search helpers)

**Spec:** `design/ui-5.0/07-forensics/specification.md` (APPROVED) · `design/ui-5.0/10-history/specification.md` (APPROVED)  
**Branch:** `cursor/design-completion-visual-validation-b100`

## Analyse / Ergebnis chrome

- **ScootPageHeader** on Ergebnis overview (`Analyse`) and finding detail (replaces `Theme.pageTitle`). Nested list hubs keep inline `navigationTitle` only — no double headers.
- **Honesty caption:** „Abweichung allein ist kein Manipulationsbeweis. Fehlende oder nicht gelesene Werte werden nicht als 0 dargestellt.“
- **Verdict chrome:** uses `Theme.verdictBadgeTitle` (no unsupported „Manipuliert“ wording). Compact Akten badges stay Serie / Auffällig / Hinweis / Abweichung.
- **DQ labels:** `DataQualityBadge` shows Prüfbericht 2.0 `ReportDataAvailability` raw labels (VERFÜGBAR / NICHT AUSGELESEN / …) as matte capsules — missing / not-read / not-supported stay explicit.
- **Finding strength chrome:** `FindingChrome` softens non-assessable / indicative tiers (`Nicht belastbar`, `Indiziell · Prüfung nötig`) so unsupported manipulation verdicts are not shown as proven. Engine `strengthLabel` / marker IDs remain in detail (traceable).
- **FactRow:** missing / placeholder readings (`—`, n/a, nicht ausgelesen…) force **Nicht feststellbar** display; evidence-class chrome softens Manipulation* labels; Marker-ID in technical details.
- **Matte surfaces:** `Theme.card` + hairline `Theme.line` on verdict/header cards, finding rows, hub links, KV/DQ cards, fact-group list. No neon, glow, or bloom.
- **ScoreRing:** track uses `Theme.line`; score text uses `Theme.textPrimary`.

## Akten / History chrome

- **ScootPageHeader** on Prüfungen / Archiv shelf; **search field** + **verdict filter** menu (APPROVED `10-history`: Suche, Filtern, Datum, Modellbild, Name, Untersuchungs-ID, belastbarer Prüfstatus).
- **Generic thumbs:** row imagery via `ScooterThumbnailAsset` → `scooter_generic` while vehicle assets PENDING.
- **Matte list rows:** `Theme.card` + border; selection chrome unchanged.
- **InvestigationHubView:** ScootPageHeader; matte function cards; resume list with search/filter by kind; generic thumbs on resume rows; matte `Theme.card` / `Theme.line`.

## Semantics preserved (no new findings)

- Evidence tiers, marker IDs, methodology / integrity hashes unchanged.
- Data-quality honesty: missing / not-read / not-supported stay explicit; **missing ≠ 0**.
- `FactRow` still surfaces `.nichtFeststellbar` (no silent “Unauffällig”).
- Copy reminders: “fehlende Daten ≠ 0”, “Fehlende Daten werden nicht erfunden.”
- Deviation alone ≠ manipulation proof (chrome + forensics spec).

## Out of scope

Firmware-Labor hub views (firmware-analyst), analyzer/parser logic, BleWriteGate, vehicle art APPROVAL, Settings/Admin.
