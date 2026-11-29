# SCOOTERCHECK DESIGN SYSTEM SPECIFICATION

**Status:** Entwurf zur Freigabe — **keine UI-Implementierung ohne ausdrückliche Owner-Freigabe**  
**Zeit (Europe/Berlin):** 2026-11-29  
**Basis der Analyse:** bestehendes `Theme.swift` + `ScootDesign.swift` + App-weite SwiftUI-Ansichten  
**Marke:** Hintergrund `#12161C` / `#12171C`, Akzent `#6BDBC2`

---

## 0. Verbindliches Designprinzip

ScooterCheck muss sich auf jeder Seite gleich anfühlen: **ein Guss**.

| Soll | Nicht |
|------|--------|
| Schlicht, modern, hochwertig, technisch | Verspielt, dekorativ, überladen |
| Einheitlich und zurückhaltend | Unterschiedliche „Mini-Apps“ je Feature |
| Informationsreich, aber strukturiert | Riesige Buttons / Cards als Pseudo-Hierarchie |
| Professionell und intuitiv | Individuelle Schriftgrößen ohne Token |

Einheitlichkeit und Schlichtheit haben **Vorrang** vor dekorativer Gestaltung.

Neue Funktionen dürfen **keine** abweichenden Gestaltungsmuster einführen.

---

## 1. Typografiesystem

### 1.1 Schriftfamilie

- **System / SF Pro** (SwiftUI `.system`), optional Rounded nur wo bereits etabliert (PDF-Renderer).
- Keine Drittanbieter-Display-Fonts in der App-UI.
- Skalierung über `Theme.textScale` (AppSettings) — alle Token skalieren mit.

### 1.2 Hierarchie (verbindliche Token)

| Token | Größe (bei Scale 1.0) | Gewicht | Verwendung |
|-------|------------------------|---------|------------|
| `Theme.brandWordmark` | 22 | semibold | Nur App-Wordmark |
| `Theme.pageTitle` | 21 | semibold | Seitenüberschrift (`PageTitle`) |
| `Theme.sectionTitle` | 16 | semibold | Abschnittsüberschrift (`SectionHeader`) |
| `Theme.cardTitle` | 15 | medium | Listen-/Kartentitel |
| `Theme.button` | 15 | semibold | Primärbutton-Text |
| `Theme.fieldValue` / `Theme.body` | 14.5 | regular | Fließtext / Feldwerte |
| `Theme.buttonSecondary` | 14 | medium | Sekundäraktionen |
| `Theme.segment` | 13 | medium | Segment Controls |
| `Theme.secondary` | 13 | regular | unterstützender Text |
| `Theme.caption` | 12.5 | regular | Hinweise |
| `Theme.fieldLabel` | 12.5 | medium | Formularlabels |
| `Theme.meta` | 11.5 | regular | Meta, Timestamps |
| `Theme.badgeFont` | 11 | semibold | Badges |

### 1.3 Textfarben

| Token | Rolle |
|-------|--------|
| `textPrimary` / `textTitle` | Titel, Primärtext |
| `textBody` | längerer Fließtext |
| `textSecondary` / `textMuted` | Untertitel, Meta |
| `accent` | Marke, Links, aktive Icons |
| `danger` / `warn` / `hintOrange` | Status — sparsam |

### 1.4 Abstände Titel → Inhalt

- Titel ↔ Untertitel: `Theme.Space.titleStack` (2)
- Titel → Inhalt: `Theme.Space.titleToContent` (10)
- Abschnitte: `Theme.Space.section` / `xxl` (18)

**Regel:** Keine ad-hoc `.font(.system(size: …))` außerhalb der Token-Tabelle. Ausnahmen nur mit Kommentar + Ticket.

---

## 2. Abstandsregeln (Spacing)

| Token | pt | Verwendung |
|-------|-----|------------|
| `xs` | 4 | Mikro |
| `sm` | 8 | Inline / Icon-Text |
| `md` | 10 | kompakte Stacks |
| `lg` / `cardPadding` | 12 | Card-Innen |
| `xl` / `page` | 18 | **horizontale Seitenränder** |
| `xxl` / `section` | 18 | Abschnittsabstand |
| `hero` | 24 | selten, Startflächen |

**Regel:** Alle ScrollViews/Seiten: `.scootPagePadding()` (= horizontal `page`). Keine abweichenden 16/20/24-Ränder ohne Freigabe.

---

## 3. Farben

| Token | Hex (approx) | Rolle |
|-------|--------------|--------|
| `bg` | `#12171C` | App-Hintergrund |
| `card` | `#1D232A` | Fläche nur wenn Interaktion/Gruppierung es braucht |
| `surfaceSecondary` | white 5.5% | dezente Controls |
| `accent` | `#6BDBC2` | Marke |
| `line` / `border` | white 9% | Hairline |
| `danger` / `warn` | rot / gelb | Status |

**Regel:** Keine Feature-eigenen Gradienten, Glow-Effekte oder zweiten Akzentfarben.

---

## 4. Corner Radius

| Token | pt |
|-------|-----|
| `small` | 10 |
| `medium` / `button` | 12 |
| `large` | 14 |
| `pill` | 999 (nur Badges/Chips, sparsam) |

---

## 5. Button-Hierarchie

### 5.1 Komponenten (nur diese)

| Stufe | Komponente | Wann |
|-------|------------|------|
| Primär | `ScootPrimaryButton` | eine Hauptaktion pro Screen/Flow |
| Sekundär | `ScootSecondaryButton` | Alternative / Fortsetzen |
| Outline | `ScootOutlineButton` | ruhige Alternativen |
| Chip / Tertiär | `ScootActionChipButton` | Fußzeilen-Nebenaktionen |
| Textaktion | `Button` + `Theme.buttonSecondary` + accent | Toolbar „Schließen“, Inline-Links |
| Icon | 44×44 Hit (`Theme.Control.backHit`) | Zurück, Menü |

### 5.2 Verbindliche Maße

- Primärhöhe: `Theme.Control.buttonMinHeight` ≥ **44**
- Sekundär min: `secondaryMinHeight` **40**
- Radius: `Theme.Radius.button`
- Primärfarbe: Accent-Fill, Text `ink`
- Disabled: Opacity ~0.35, nicht „grauer zweiter Stil“

### 5.3 Verbote

- Kein wildes `.buttonStyle(.borderedProminent)` / `.bordered` mit `.tint(Theme.accent)` als Dauerlösung — Migration auf Scoot*-Buttons nach Freigabe.
- Nicht jede Aktion als vollbreiter Primärbutton.
- Weniger wichtige Aktionen: Text, Liste, Menu, Chip.

---

## 6. Komponentenbibliothek (Soll-Zustand)

Bereits vorhanden und **bevorzugt weiterzuverwenden**:

| Komponente | Datei | Rolle |
|------------|-------|--------|
| `Theme` | Theme.swift | Tokens |
| `PageTitle` | Theme.swift | Seit Titel |
| `SectionHeader` | Theme.swift | Abschnitt |
| `FindSubpageHeader` | Theme.swift | Zurück + Titel |
| `ScootFunctionCard` | Theme.swift | Hub-Navigation |
| `ScootEmptyStateCard` | Theme.swift | Leerzustand |
| `Wordmark` / Chrome | ScootDesign.swift | Marke / Header |
| `ScootPrimary/Secondary/OutlineButton` | ScootDesign.swift | Buttons |
| `ScootAction*` | ScootDesign.swift | Ergebnis-Fußleiste |
| `VerdictBadge` | ScootDesign.swift | Status |
| `.scootCard()` / `.scootPagePadding()` / `.scootField()` | Theme.swift | Layout-Modifier |

**Regel:** Keine zweite Design-Bibliothek. Konsolidieren statt parallel bauen.

---

## 7. Seitenvorlagen

### 7.1 Root / Tab-ähnliche Flächen

- `AppChromeHeaderBar` + schwebende Wordmark
- Inhalt: `scootPagePadding`, vertikale Stacks mit `Space.section`
- Optional Bottom-Bar: kompakte Chips, nicht riesige Multi-Primärbuttons

### 7.2 Hub-Seiten (Finden, Untersuchung, FAQ)

- `PageTitle` oben
- `ScootFunctionCard`-Liste
- Keine dekorativen Hero-Collagen

### 7.3 Unterseiten (Radar, Signalfinder, Detail)

- `FindSubpageHeader` (einheitlicher Chevron)
- Gleicher horizontaler Rand
- Titel = `sectionTitle` (nicht übergroß)

### 7.4 Sheets / Modals

- `AppChromeSheetHeader` (Wordmark + Schließen)
- Bestätigungen: `confirmationDialog` / Alert — gleicher Stil
- Fehler: Caption + `Theme.danger`, kein eigenes Banner-Design je Feature

### 7.5 Ergebnis / Bericht

- Status über `VerdictBadge`
- Aktionen: ein Primär (`ScootActionPrimaryButton`) + Chips
- Export-Status: Progress + Caption (wie Investigation Export)

---

## 8. Navigationsregeln

- Zurück: immer `chevron.left`, Accent, 44×44 Hit (`FindSubpageHeader`)
- Schließen in Sheets: Textaktion Accent, `Theme.buttonSecondary`
- Menü: `MenuGlyphButton` (Kreis, surfaceSecondary)
- Modal vs Push: gleiche Entscheidungslogik appweit (Cover für Untersuchung/Analyse, Sheet für Einstellungen/FAQ)
- Ladeindikator: `ProgressView().tint(Theme.accent)` — einheitlich

---

## 9. Animationsregeln

| Token | Dauer | Verwendung |
|-------|-------|------------|
| `Motion.standard` | 0.22s | UI-Zustände |
| `Motion.page` | 0.28s | Seitenpush |
| `Motion.rootCrossfade` | 0.22s | Root-Wechsel |
| `Motion.drawer` | 0.30s | Menü |
| `Motion.reduced` | 0.01s | Reduce Motion |

Dezent und flüssig. Keine Bounce-/Glow-/Parallax-Spielereien.

---

## 10. Icon-Größen

| Token | pt |
|-------|-----|
| `Icon.compact` | 16 |
| `Icon.standard` / `nav` | 18 |
| `Icon.function` | 20 |

---

## 11. Component States

Jeder interaktive Control definiert:

- **enabled / disabled** (Opacity, nicht Farbe erfinden)
- **busy** (Progress im Button, Hit disabled)
- **selected** (Accent, keine zweite Border-Sprache)
- **error** (danger Caption unter dem Control)

---

## 12. Regeln gegen Überladung

1. **Default: keine Card.** Cards nur bei Interaktion oder klarer Gruppierung (`.scootCard` / `ScootFunctionCard`).
2. Eine Primäraktion pro Viewport-Kontext.
3. Keine Icon-Reihen ohne Funktion.
4. Keine verschachtelten Cards in Cards.
5. Keine großen Leerflächen „für Luft“ — Spacing aus der Token-Tabelle.
6. Technische Tiefe hinter Disclosure / Folge-Screen, nicht alles auf einmal.
7. PDF/Export: schlicht, A4, Marke dezent — Lesbarkeit vor Dekoration (Prüfbericht 2.0).

---

## 13. Beispiele konsistenter Ansichten (Soll)

| Ansicht | Titel | Header | Aktionen |
|---------|-------|--------|----------|
| Untersuchung Hub | `PageTitle` | App Chrome | Function Cards |
| Untersuchung Detail | NavigationTitle + PageTitle | Sheet Schließen | Scoot Primary/Secondary — **nicht** system bordered |
| Finden Hub | PageTitle | App Chrome | Function Cards |
| Signalfinder | FindSubpageHeader | Chevron | kompakte Controls |
| Einstellungen | Sheet Chrome | Schließen | Listen + Toggle |
| Ergebnis | PageTitle / Verdict | Chrome | ein Primär + Chips |

---

## 14. Freigabe und Umsetzung

1. Owner prüft diese Spezifikation **und** Visual UX Review 2.0.
2. Nach Freigabe: Migration gemäß **Konzept B-selektiv** (siehe Review 2.0 / Konzept-Nachtrag) — nicht nur Token-Evolution.
3. CI/UX-Audit-Checkliste (Abschnitt 20.7) bei jedem UI-PR.
4. **Keine Implementierung ohne ausdrückliche Owner-Freigabe.**
5. Export (#124) und Prüfbericht 2.0 (#125) sind Guardrails — Design-PRs dürfen sie nicht regressieren.

---

## 15. Deltas aus Visual UX Review 2.0

Volltext: `docs/SCOOTERCHECK_VISUAL_UX_REVIEW_2.md`.

Kurz:

- **Ergebnis-IA:** drei Ebenen (Übersicht · Befunde · erweiterte Daten); keine Informationslöschung.
- **Aktionsleiste:** eine Primäraktion; Sekundäres im Menü; Höhe-Budget idle ≤ ~72 pt (+ Safe Area).
- **Navigation:** Root-Hub / Push-Unterseite / Modal Sheet / fullScreenCover — je ein Chrome-Muster.
- **Radar:** Scan-Status und „Letzte Sichtung“ getrennt; keine unehrliche Dauer-Hintergrundsuche.
- **Bewertungssprache:** FactStatus / Verdict / EvidenceClass / ReportTier sichtbar zuordnen; `nicht feststellbar` ≠ „Unauffällig“.
- **Hintergrund-Token:** Code ≈ `#12171C`; Spec-Alias `#12161C` akzeptiert (1/255).

---

## Anhang A — Abweichungsliste (Ist-Zustand)

Siehe `docs/DESIGN_CONSISTENCY_AUDIT.md`.

## Anhang B — Konzepte A / B / C

Siehe `docs/DESIGN_CONCEPTS_ABC_EVALUATION.md` (inkl. Nachtrag Visual UX Review 2.0).

## Anhang C — Visual UX Review 2.0

Siehe `docs/SCOOTERCHECK_VISUAL_UX_REVIEW_2.md`.
