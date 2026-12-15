# UX Redesign 3.0 — M3 Ergebnisarchitektur (Konzept)

**Status:** Entwurf zur Freigabe — **`M3_IMPLEMENTED=false`**  
**Zeit (Europe/Berlin):** 2026-11-29  
**Bezug:** Visual UX Review 2.0 · Prüfbericht 2.0 (#125) · M1/M2 Umsetzung  
**Keine Implementierung ohne ausdrückliche Owner-Freigabe.**

---

## 1. Ziel

Die aktuelle Ergebnisfläche (`ContentView.resultCard`) mischt Urteil, Klartext, Zuordnung, Fotos und bis zu 15 Fact-Gruppen in einer Scroll-Card.

M3 trennt **drei Informationsebenen**, ohne Daten oder Bewertungslogik zu entfernen.

| Ebene | Zweck | Datenquellen (bestehend) |
|-------|--------|---------------------------|
| 1 Übersicht | Urteil Entscheidung | `IntegrityResult.verdict`, `score`, `evidence.problemBullets`, Datenqualitäts-Hints |
| 2 Befunde | Strukturierte Auffälligkeiten | `ProtocolReportDocument.findings` (F-01…) **oder** gefilterte `MeasuredFact` / justifying markers |
| 3 Erweitert | Vollständige Technik | Alle `factGroups`, Rohregister, Fotos, Zuordnung, Vergleichsbanner, Export |

**Keine neue EvidenceEngine. Keine parallele Score-Logik.**

---

## 2. SwiftUI-View-Hierarchie (Soll)

```
ResultScreen (ContentView screen == .result)
├── AppChrome (Wordmark + X → Übersicht)     // bereits M1/M2
├── ScrollView
│   ├── ResultOverviewSection               // Ebene 1
│   │   ├── ScoreRing + VerdictBadge
│   │   ├── TopFindingsSummary (≤5)
│   │   ├── DataQualityChipRow
│   │   └── NavigationLink → ResultFindingsList
│   ├── (optional banners: Vergleichstest)  // kontextabhängig
│   └── deep links only — kein Fact-Dump
├── safeAreaInset → ResultActionBar         // M2 kompakt
│
├── ResultFindingsList (Ebene 2)            // NavigationStack push oder sheet
│   └── ForEach FindingRow → FindingDetail
│
└── ResultExtendedHub (Ebene 3)
    ├── TechnicalFactsByGroup
    ├── ConfigurationRegisters
    ├── HardwareIdentifiers
    ├── ComparisonHistory
    ├── SubjectAndPhotos
    └── RawExportEntryPoints (#124)
```

---

## 3. Komponentenstruktur

| Komponente | Rolle | Baut auf |
|------------|-------|----------|
| `ResultOverviewSection` | Ebene 1 Viewport | `ScoreRing`, `VerdictBadge` |
| `TopFindingsSummary` | Max. 5 Kurzbefunde mit F-ID | `ProtocolReportBuilder` findings |
| `FindingRow` / `FindingDetail` | Ebene 2 | Erweiterung `FactRow` |
| `ResultExtendedHub` | Ebene-3 Index | `PageTitle` + `ScootSecondaryButton` |
| `TechnicalFactsByGroup` | Alle FactGroups | bestehend |
| `ResultActionBar` | M2 (bereits umgesetzt) | `ScootActionPrimaryButton` + Menu |

Bevorzugt bestehende Dateien erweitern (`IntegrityResultChrome.swift`, `ContentView` split später).

---

## 4. Datenfluss

```
IntegrityAnalyzer.analyze → IntegrityResult
        │
        ├─ UI Ebene 1: verdict, score, problemBullets, quality summary
        ├─ ProtocolReportBuilder.build → findings[F-01…]  → UI Ebene 2
        └─ factGroups / reading / photos / subject       → UI Ebene 3 + Export
```

PDF/JSON (#125) bleiben unverändert die 8-Abschnitts-Projektion.  
App-UI spiegelt Findings, dupliziert die Engine nicht.

---

## 5. Navigationskonzept

- Ebene 1 bleibt Root des Ergebnis-Screens.  
- Ebene 2: Push in lokalem `NavigationStack` **oder** Sheet mit `FindSubpageHeader`-äquivalent „Technische Befunde“.  
- Ebene 3: Unterseiten vom Extended-Hub (ein Thema pro View).  
- Zurück: einheitlicher Chevron / „Schließen“ laut M1-Chrome.  
- Export: weiter aus Investigation Detail (#124) und Teilen-Menü (M2).

---

## 6. Darstellung technischer Befunde (Ebene 2)

Pro Zeile:

1. Finding-ID (`F-01`)  
2. Kurzbezeichnung  
3. Technischer Wert (kompakt)  
4. Status (`FactStatus` / EvidenceClass)  
5. Evidenzgrad (ReportEvidenceTier)  

Detail (Tap): Begründung, Datenbasis, Quelle/Register, Rohhex, Persistenz — wie heutiges `FactRow` Disclosure, aber als eigene Seite für Lesbarkeit.

---

## 7. Zugriff auf sämtliche Rohdaten

| Daten | Zugang nach M3 |
|-------|----------------|
| Alle FactGroups | Extended → Technische Fakten |
| Register / rawHex | Extended → Konfiguration & Register + Export Rohdaten |
| Fotos / Zuordnung | Extended → Dokumentation |
| Dual-Source / Firmware | Extended + bestehende Forensik-Flows / PDF |
| Voll-ZIP / PDF / JSON | Export (#124/#125) unverändert |

**Forensic Guardrail:** Checkliste „jedes Feld erreichbar“ vor Merge von M3-Code.

---

## 8. Teststrategie (nach Freigabe)

1. Unit: Overview zeigt nur Top-N Findings; Extended listet alle Groups.  
2. Parity: `ProtocolReportBuilder` Finding-IDs == UI Ebene 2.  
3. Regression: Export while open, Share, Vergleichstest-Phasen, PDF schema 2.  
4. a11y: VoiceOver Reihenfolge Urteil → Findings → Extended.  
5. Layout: kleine Geräte, lange Serien, Dynamic Type.  
6. `IPHONE_DEVICE_VERIFIED` nur nach echtem Gerätetest.

---

## 9. Migrationsplan (nach Freigabe)

| Schritt | Inhalt | Risiko |
|---------|--------|--------|
| M3.1 | `ResultOverviewSection` extrahieren, Fact-Dump aus Viewport entfernen, Link zu Findings | mittel |
| M3.2 | Findings-Liste aus ReportDocument | mittel |
| M3.3 | Extended-Hub + Group-Unterseiten | mittel |
| M3.4 | Fotos/Zuordnung verschieben | niedrig |
| M3.5 | Aufräumen ContentView | mittel |

Feature-Flags optional: `uxResultIA_v3` für schrittweises Rollout.

---

## 10. Gates

```
M3_DESIGN_READY=true
M3_IMPLEMENTED=false
NO_ALGORITHM_CHANGE=true
FEATURE_PARITY_REQUIRED=true
OWNER_APPROVAL_REQUIRED=true
```
