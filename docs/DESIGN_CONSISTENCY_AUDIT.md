# ScooterCheck — Appweite Design-Konsistenzprüfung

**Zeit (Europe/Berlin):** 2026-11-29  
**Methode:** Code-Audit (`Theme` / `ScootDesign` vs. Feature-Views)  
**Keine UI-Änderungen in diesem Zyklus.**

## Checkliste 20.7

| # | Frage | Ergebnis |
|---|--------|----------|
| 1 | Seitentitel einheitlich? | **Teilweise** — `PageTitle` vs. `FindSubpageHeader` vs. `navigationTitle` vs. ad-hoc Text |
| 2 | Gleichartige Buttons identisch? | **Nein** — Mix aus `Scoot*Button` und `.borderedProminent` / `.bordered` |
| 3 | Horizontale Ränder gleich? | **Größtenteils** via `scootPagePadding`; einzelne Screens weichen ab |
| 4 | Schriftgrößen/Gewichte konsistent? | **Teilweise** — viele `.font(.system(size:))` und `.subheadline` außerhalb Token |
| 5 | Statusinformationen gleich? | **Teilweise** — `VerdictBadge` vs. eigene Caption/Farbe |
| 6 | Navigation/Zurück einheitlich? | **Teilweise** — `FindSubpageHeader` gut; Sheets/Covers inkonsistent |
| 7 | Dialoge/Fehler konsistent? | **Teilweise** — confirmationDialog ok; Fehlerbanner je Feature |
| 8 | Unnötige Cards? | **Ja** — mehrere Surfaces nur zur Dekoration |
| 9 | Optisch überladen? | **Ja** auf Ergebnis-, Firmware- und Radar-Flächen |
| 10 | Unnötig viel Platz? | **Ja** — volle Primärbutton-Stapel wo Chips/Text reichen |

---

## Konkrete Abweichungen

### A. Typografie

| ID | Ort | Abweichung | Soll |
|----|-----|------------|------|
| T-01 | `ScootActionFeatureCard` | `.font(.system(size: 15, weight: .medium))` | `Theme.cardTitle` |
| T-02 | `ScootActionChipButton` | `.font(.system(size: 13.5))` / `.caption` | `Theme.buttonSecondary` / `meta` |
| T-03 | `ScootActionPrimaryButton` | `.font(.subheadline)` für Icon | `Theme.Icon.compact` |
| T-04 | Mehrere Features | `.font(.system(size: …))` hardcodiert | Theme-Token |
| T-05 | Unterseiten | Titel mal `pageTitle`, mal `sectionTitle`, mal nur `navigationTitle` | Vorlage 7.x |

### B. Buttons

| ID | Ort | Abweichung | Soll |
|----|-----|------------|------|
| B-01 | `InvestigationDetailView` | `.borderedProminent` / `.bordered` + tint | `ScootPrimaryButton` / `ScootSecondaryButton` |
| B-02 | Firmware-/Diagnose-Views | System-Bordered Stapel | Scoot-Hierarchie; weniger Primärs |
| B-03 | Ergebnis-Bar | eigene Action-Familie neben ScootPrimary | nach Freigabe angleichen oder als dokumentierte Variante |
| B-04 | ContentView / BLE | Chip + Primary gemischt ohne klare Stufe | eine Primäraktion |

### C. Layout / Spacing

| ID | Ort | Abweichung | Soll |
|----|-----|------------|------|
| L-01 | Privacy / FAQ | abweichende leading-Paddings (`Icon.nav + md`) | `scootPagePadding` + dokumentierte Ausnahme |
| L-02 | Radar / AR | eigene Overlays ohne Page-Template | Subpage-Template |
| L-03 | Investigation Detail | lokale `sectionCard` statt `.scootCard()` | gemeinsamer Modifier |

### D. Navigation / Chrome

| ID | Ort | Abweichung | Soll |
|----|-----|------------|------|
| N-01 | fullScreenCover Untersuchung | Toolbar „Schließen“ vs. FindSubpageHeader | eine Sheet/Cover-Regel |
| N-02 | Firmware Hub | Sheet mit eigenem Close | `AppChromeSheetHeader` |
| N-03 | Modal-Stack | Sheet unter/über Cover (Export-Thema) | Präsentationsregeln + UIKit-Share |

### E. Cards / Überladung

| ID | Ort | Abweichung | Soll |
|----|-----|------------|------|
| C-01 | Ergebnis-Scroll | viele gestapelte Cards | Abschnitte + weniger Chrome |
| C-02 | Firmware Analysis | dichte Panels + große CTAs | Disclosure / eine Primäraktion |
| C-03 | Radar UI | Banner + Controls + Karte gleichzeitig dominant | Priorität Live-Signal |

### F. Status / Feedback

| ID | Ort | Abweichung | Soll |
|----|-----|------------|------|
| S-01 | Export busy | gut (Progress + Caption) | als Muster übernehmen |
| S-02 | BLE Error | eigene Banner | einheitliche `ScootInlineError` (nach Freigabe) |
| S-03 | Verdict | Badge vorhanden, aber nicht überall | VerdictBadge verpflichtend für Ampel |

---

## Priorisierung (nach Freigabe)

1. **P0** Button-Migration: bordered* → Scoot* (B-01, B-02)  
2. **P0** Seitentitel-Vorlage vereinheitlichen (T-05, N-01)  
3. **P1** Entfernen hardcodierter Font-Sizes (T-01…T-04)  
4. **P1** Card-Reduktion Ergebnis/Firmware (C-01, C-02)  
5. **P2** Inline-Error-Komponente (S-02)

---

## Hinweis

Diese Liste ist **kein** Auftrag zur sofortigen Umsetzung. Umsetzung nur nach Freigabe der Design System Specification und Wahl von Konzept A/B/C.

---

## Nachtrag — Visual UX Review 2.0

Erweiterte, priorisierte Befunde mit Evidenzstufen: `docs/SCOOTERCHECK_VISUAL_UX_REVIEW_2.md` (IDs `VUX-01` …).

Wesentliche Ergänzungen gegenüber obiger Liste:

| ID | Thema | Evidenz |
|----|-------|---------|
| VUX-01/05 | Ergebnis = eine mega-Card; keine 3-Ebenen-IA | CODE_CONFIRMED |
| VUX-10 | Aktionsleiste ≈ 176 pt idle | CODE_CONFIRMED |
| VUX-20–22 | Drei Nav-/Edge-Systeme parallel | CODE_CONFIRMED |
| VUX-30 | Doppel-Titel Firmware-Forensik | CODE_CONFIRMED |
| VUX-50–52 | „Radar aktiv“ verdichtet mehrere States; Last-Seen ≠ Scan-Alter | CODE_CONFIRMED |
| VUX-75 | „regelkonform“/Unauffällig vs. Evidenzsichtbarkeit | HYPOTHESIS + teilweise CODE |

**Konzeptempfehlung aktualisiert:** B-selektiv (nicht A allein). Siehe Konzept-Nachtrag.  
**Screenshots:** 20 iPhone-Views in diesem Zyklus nicht verfügbar.
