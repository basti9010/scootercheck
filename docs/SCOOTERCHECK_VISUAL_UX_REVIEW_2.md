# SCOOTERCHECK VISUAL UX REVIEW 2.0

**Status:** Konzept & Analyse — **keine UI-Implementierung ohne ausdrückliche Owner-Freigabe**  
**Zeit (Europe/Berlin):** 2026-11-29  
**Priorität:** P0 — Benutzerführung, Informationsarchitektur, Designkonsistenz  
**Bezug:** PR #127 (Design Spec/Audit/A-B-C) · PR #124 (Export while open) · PR #125 (Prüfbericht 2.0)  
**Methode:** Code-Audit der aktuellen SwiftUI-App + Abgleich mit PR-#127-Docs  
**Screenshots:** Die angekündigten 20 iPhone-Ansichten waren in diesem Agent-Workspace **nicht** verfügbar → kein `SCREENSHOT_OBSERVED`. Alle Bildbefunde unten sind daher **nicht** aus Fotos abgeleitet.

### Evidenzstufen (verbindlich)

| Stufe | Bedeutung |
|-------|-----------|
| `SCREENSHOT_OBSERVED` | Anhand bereitgestellter iPhone-Screenshots gesehen |
| `CODE_CONFIRMED` | Im aktuellen SwiftUI-/Model-Code belegt |
| `HYPOTHESIS` | Plausible Ableitung, noch nicht hart belegt |
| `NOT_VERIFIED` | Behauptet, aber hier nicht prüfbar |

---

## 1. Gesamteinschätzung

Die Design-Basis (`Theme.swift` / `ScootDesign.swift`, Mint `#6BDBC2`, Dunkelgrund ≈ `#12171C`) ist tragfähig und soll bleiben. PR #127 hat Abweichungen korrekt erkannt, **unterschätzt aber die strukturellen Probleme der Untersuchungs-/Ergebnisfläche**.

**Kritische Neubewertung von Konzept A (Evolution allein):**  
Reine Token-/Button-Vereinheitlichung löst **nicht** die P0-Probleme: überlange Ergebnis-Scrollansicht, ~176 pt feste Aktionsleiste, gemischte Navigationssysteme, Radar-Statusverdichtung („Radar aktiv“ für mehrere Zustände).

**Aktualisierte fachliche Empfehlung:**  
**Konzept B-selektiv** — Designvereinheitlichung **plus** gezielte strukturelle Neuorganisation von:

1. Ergebnis-/Untersuchungs-Informationsarchitektur (3 Ebenen),  
2. Aktionsleiste,  
3. Navigationschrome,

bei Erhalt der Markenidentität und ohne Algorithmus-/BLE-Schreibänderungen.  
Vollständiges Redesign (C) bleibt unverhältnismäßig.

**Schutz bestehender Arbeit:** Export-Fix (#124) und Prüfbericht 2.0 (#125) sind **nicht** Gegenstand einer Designmigration und dürfen nicht regressieren. UI-IA und PDF-Projektion bleiben getrennt: PDF behält 8 Abschnitte; die App-Oberfläche braucht eine eigene 3-Ebenen-Hierarchie.

---

## 2. Screenshot-Status

| Quelle | Status |
|--------|--------|
| 20 iPhone-App-Screenshots (Anmeldung … Zuordnung/Fotos) | `NOT_VERIFIED` — Dateien im Workspace nicht vorhanden |
| PDF-Proben Prüfbericht 2.0 (Store-Artefakte) | vorhanden, aber **kein** App-UI |
| Ältere Mockups / Radar-Asset-Previews | vorhanden, **nicht** als Review-Basis der laufenden App verwendet |

**Regel:** Keine erfundenen Bildbefunde. Sobald die 20 Screenshots nachgeliefert werden, ist ein Delta-Addendum mit `SCREENSHOT_OBSERVED`-IDs nachzuziehen.

---

## 3. Befunde (mit ID und Evidenz)

### 3.1 P0 — Untersuchungs-/Ergebnisansicht

| ID | Befund | Evidenz | Priorität |
|----|--------|---------|-----------|
| VUX-01 | Ergebnis ist **eine** mega-`resultCard` mit Header, Klartext, Bannern, Telemetrie, Zuordnung, Fotos und bis zu **15** `FactGroup`-Blöcken in einem ScrollView | `CODE_CONFIRMED` · `ContentView.resultCard` | P0 |
| VUX-02 | `IntegrityResult.findings` und `ProtocolReportDocument` (8 Abschnitte) werden **nicht** in SwiftUI gerendert — nur PDF/JSON; App und Bericht 2.0 sind IA-mäßig entkoppelt | `CODE_CONFIRMED` | P0 |
| VUX-03 | Register-/Rohwerte erscheinen in der App nur hinter „Technische Details“ pro `FactRow`, Rohregister-Listen nur im Export-PDF | `CODE_CONFIRMED` · `FactRow` / `ProtocolPDF` | P0 |
| VUX-04 | Klartext-Auffälligkeiten und Detail-Facts wurden teilweise entdoppelt (`compactDetailFacts`), können aber weiterhin inhaltlich überlappen | `CODE_CONFIRMED` | P1 |
| VUX-05 | Dreistufige IA (Ergebnis · Befunde · Rohdaten) fehlt in der App; alles ist Ebene-1+2+3 vermischt | `CODE_CONFIRMED` | P0 |
| VUX-06 | Dual-Source-/Hardware-Forensik-Bewertung hat **keine** eigene Ergebnis-UI — nur PDF/Export | `CODE_CONFIRMED` | P1 |

**Konzeptvorschlag dreistufige IA (keine Implementierungsentscheidung):**

| Ebene | Inhalt | Vorschlag Darstellung |
|-------|--------|------------------------|
| 1 Ergebnisübersicht | Urteil, Top-Befunde, Datenqualität, Einschränkungen, Deep-Links | Erste Viewport-Höhe; kein Fact-Dump |
| 2 Technische Befunde | ID, Kurzname, Wert, Status, Begründung, Quelle/Evidenzgrad | Liste / thematische Unterseiten; Anbindung an Report-Finding-IDs (F-01…) wo vorhanden |
| 3 Erweiterte Daten | Firmware, Register, Hardware-IDs, Vergleich, Rohdaten, Metadaten | Disclosure-Gruppen **oder** Unterseiten; Export unverändert |

**Empfehlung Darstellung (Konzept):** Ebene 1 fest; Ebene 2 als fokussierte Liste (nicht 15 Gruppen gleichzeitig offen); Ebene 3 als thematische Unterseiten (besser navigierbar als endlose Disclosures). Disclosures allein lösen den Scrollweg nicht.

---

### 3.2 P0 — Aktionsleiste

| ID | Befund | Evidenz | Priorität |
|----|--------|---------|-----------|
| VUX-10 | Feste Bottom-Bar auf Ergebnis: Primär „Bericht speichern“ (48) + Feature-Card „Vergleichstest“ (48) + Chip-Reihe Teilen/Übersicht (42) + Padding ≈ **~176 pt** Inhalt | `CODE_CONFIRMED` · `resultActionPanel` | P0 |
| VUX-11 | „Zur Übersicht“ ist Navigation, keine Primäraktion — nimmt dauerhaft Chip-Platz | `CODE_CONFIRMED` | P0 |
| VUX-12 | Vergleichstest ist situativ wertvoll, aber idle immer als große Feature-Card präsent | `CODE_CONFIRMED` | P0 |
| VUX-13 | InvestigationDetailView hat **keine** Bottom-Bar; Export scrollt mit (Rohdaten/PDF/Voll) — gut für #124, aber inkonsistent zur Ergebnis-Bar | `CODE_CONFIRMED` | P1 |
| VUX-14 | Export-while-open (#124) und Share-Presenter dürfen durch Bar-Redesign nicht gebrochen werden | `CODE_CONFIRMED` / Anforderung | P0 |

**Konzept kompaktere Leiste:**

```
[ Primär: Speichern / Teilen ▾ ]     [ … Mehr ]
```

- Primär: Speichern (oder kontextabhängig Vergleichstest-Continue).  
- Sekundär im Menü: Teilen, Vergleichstest starten, Export-Varianten (wo zutreffend).  
- „Zur Übersicht“ → Header-Schließen / System-Back (bereits X auf Result).  
- Vergleichstest-Phase: Leiste wechselt kontextabhängig (bereits teilweise so).

---

### 3.3 P0 — Navigation

| ID | Befund | Evidenz | Priorität |
|----|--------|---------|-----------|
| VUX-20 | Root = Custom-`AppScreen`-Enum + versteckte System-NavBar; Sheets = `NavigationStack` | `CODE_CONFIRMED` | P0 |
| VUX-21 | Close-Mix: Text „Schließen“, „Fertig“, xmark, Chevron 44×44, Outline „Suche beenden“ | `CODE_CONFIRMED` | P0 |
| VUX-22 | Drei Edge-Systeme: Menu-Edge, `scootEdgeBackGesture`, ungenutztes `scootInteractivePopGesture` | `CODE_CONFIRMED` | P0 |
| VUX-23 | Radar-Karte baut eigenen Header statt `FindSubpageHeader` | `CODE_CONFIRMED` | P1 |
| VUX-24 | fullScreenCover nur Investigation Detail; Firmware = Sheet — Präsentationsregeln uneinheitlich | `CODE_CONFIRMED` | P1 |

**Verbindliche Navigationshierarchie (Konzept):**

| Kontext | Chrome | Zurück/Schließen |
|---------|--------|------------------|
| Root-Hubs | Floating Wordmark + Hamburger | Menü |
| Push-Unterseite (Find/Auslesen-Kind) | `FindSubpageHeader` + Funktionsname | Chevron + Edge-Back |
| Modal Sheet (FAQ/Settings/Firmware) | `AppChromeSheetHeader` oder Toolbar einheitlich „Schließen“ | Text/X laut Modal-Regel |
| fullScreenCover (Untersuchung) | Eigenes Header-Template „Schließen“ | kein Hamburger |
| Ergebnis | Wordmark + X → Übersicht | kein doppeltes „Zur Übersicht“ in Bar |

---

### 3.4 P1 — Header / Titel

| ID | Befund | Evidenz | Priorität |
|----|--------|---------|-----------|
| VUX-30 | Firmware-Hub: `PageTitle("Firmware-Forensik")` **und** `.navigationTitle("Firmware-Forensik")` | `CODE_CONFIRMED` | P1 |
| VUX-31 | Investigation Detail: `PageTitle(rec.title)` + `navigationTitle("Untersuchung")` | `CODE_CONFIRMED` | P1 |
| VUX-32 | Floating Wordmark auf Root immer; Sheets FAQ/Settings wiederholen Wordmark in `AppChromeSheetHeader` | `CODE_CONFIRMED` | P1 |
| VUX-33 | ScoreRing nutzt ad-hoc `.font(.system(size: 8))` statt Theme-Token | `CODE_CONFIRMED` | P2 |

**Header-System (Konzept):** Start = Brand hero; Unterseite = Funktionsname in Nav; Wordmark nur Root/Modal-Chrome, nicht als zweiten Seitentitel.

---

### 3.5 P1 — BLE-Suche / Listen

| ID | Befund | Evidenz | Priorität |
|----|--------|---------|-----------|
| VUX-40 | Auslesen-Sonar: 220 pt ohne Treffer, **168 pt** mit Treffern — Verkleinerung existiert bereits | `CODE_CONFIRMED` · `PulsingSearchGraphic` | P1 (Feinschliff) |
| VUX-41 | Auslesen-Karten ~78×66 Thumb + Pad → relativ hoch; Finder-Rows kompakter | `CODE_CONFIRMED` | P1 |
| VUX-42 | UI zeigt Signalstufen („Sehr nah…“), **keine** Meter aus RSSI; FAQ/Copy verneinen Präzision | `CODE_CONFIRMED` | behalten |
| VUX-43 | Unbekannte Geräte: „Unbekanntes BLE-Gerät“ / „BLE-Gerät“ / „Möglicher Scooter“ — nicht als bestätigter E-Scooter | `CODE_CONFIRMED` | behalten |
| VUX-44 | Sortierung Signal/Name mit Stale nach 8 s | `CODE_CONFIRMED` | behalten |

---

### 3.6 P1 — Scooter-Radar / Gerätewächter

| ID | Befund | Evidenz | Priorität |
|----|--------|---------|-----------|
| VUX-50 | `compactTitle` mappt `radarActive`, `bleScanActive`, `backgroundScanLimited`, `restoring` alle auf **„Radar aktiv“** | `CODE_CONFIRMED` · `BLERadarScanState` | P1 |
| VUX-51 | Differenzierung steckt in `compactSubtitle` / `headerCapabilityLine` / `detail` — Hauptzeile verdichtet zu stark | `CODE_CONFIRMED` | P1 |
| VUX-52 | „vor X Min.“ = letzte Sichtung (`zuletzt vor …`), **nicht** Session-Alter der Suche | `CODE_CONFIRMED` · `BLEWatchRadarUI` | P1 |
| VUX-53 | Hintergrund: ehrliche Caps via `UIBackgroundModes` / `backgroundScanLimited.detail` — keine uneingeschränkte Dauer-Suche behauptet | `CODE_CONFIRMED` | behalten, UI klarer machen |
| VUX-54 | Session endet nicht durch Back von Browse — nur „Radar beenden“ | `CODE_CONFIRMED` | dokumentieren in UI |

**Zustandsmapping (technisch belegbar → UI-Soll):**

| Code-State | UI-Soll (Konzept) |
|------------|-------------------|
| `bleScanActive` | AKTIV SUCHEND |
| `radarActive` | SESSION AKTIV (Scan ggf. eingeschränkt) |
| `backgroundScanLimited` | HINTERGRUND EINGESCHRÄNKT |
| `radarPaused` | PAUSIERT |
| `restoring` | WIEDERHERSTELLUNG |
| `radarEnded` / kein Scan | KEINE AKTUELLE SUCHE |
| Last-seen Timestamp | LETZTE SICHTUNG (getrennt vom Scan-Status) |

---

### 3.7 P1 — Firmware-Forensik

| ID | Befund | Evidenz | Priorität |
|----|--------|---------|-----------|
| VUX-60 | Hub ist action-first (2 Karten) — gut | `CODE_CONFIRMED` | behalten |
| VUX-61 | Analysis-View führt mit längerem Explainer vor dem Picker | `CODE_CONFIRMED` | P1 |
| VUX-62 | Doppel-Titel Firmware-Forensik (siehe VUX-30) | `CODE_CONFIRMED` | P1 |

---

### 3.8 P1 — Bewertung / Datenqualität (Fachsprache)

| ID | Befund | Evidenz | Priorität |
|----|--------|---------|-----------|
| VUX-70 | `FactStatus`: regelkonform / abweichend / erheblich abweichend / nicht feststellbar | `CODE_CONFIRMED` | — |
| VUX-71 | UI-Phrase mappt abweichend→„Auffällig“, erheblich→„Deutlich abweichend“, regelkonform→„Unauffällig“ | `CODE_CONFIRMED` · `FactRow.statusPhrase` | P1 |
| VUX-72 | `VerdictLevel`: Serienzustand / auffällig / Manipulationshinweise / technisch eindeutige Abweichung; Badge-Titel weichen leicht ab („Manipulationshinweis“, „Eindeutige Abweichung“) | `CODE_CONFIRMED` · `Theme.verdictBadgeTitle` | P1 |
| VUX-73 | Parallel: `EvidenceClass` (Info/Abweichung/Indiz/starker Hinweis) und Report-Tiers LIVE/…/NICHT BEWERTBAR | `CODE_CONFIRMED` | P1 |
| VUX-74 | Score = „Seriennähe“; Copy sagt: Urteil folgt Regeln, nicht Score | `CODE_CONFIRMED` | behalten |
| VUX-75 | `regelkonform` kann bei fehlender/heuristischer Interpretation fachlich zu stark wirken, wenn Evidenzklasse nicht sichtbar ist (bei regelkonform oft keine Statuszeile) | `HYPOTHESIS` + teilweise `CODE_CONFIRMED` (Sichtbarkeitslogik) | P1 |
| VUX-76 | Keine neue Bewertungslogik einführen — nur Darstellung/Zuordnung zu Rohdaten schärfen | Anforderung | P0 Guardrail |

**Darstellungssoll (Konzept, ohne Algorithmusänderung):**

| Fachlich | UI-Label |
|----------|----------|
| Bestätigte Feststellung | Evidenzklasse + Finding-ID |
| Validierte Referenzabweichung | „Abweichung“ + Quelle Referenz |
| Indiz | „Manipulationsindiz“ |
| Teilweise interpretierbar | „eingeschränkt bewertbar“ + warum |
| Nicht bewertbar | `nicht feststellbar` / NICHT BEWERTBAR — **kein** Häkchen „Unauffällig“ |

---

### 3.9 P1 — Prüfungsarchiv

| ID | Befund | Evidenz | Priorität |
|----|--------|---------|-----------|
| VUX-80 | Rows: Cover 64 + protocolNumber (2 Zeilen) + VerdictBadge + Serial + Subject + Date | `CODE_CONFIRMED` | P1 |
| VUX-81 | Lange Badge-Titel `lineLimit(1)` → Abschneiden möglich | `CODE_CONFIRMED` | P1 |
| VUX-82 | Entry-UUID nicht in Row (gut); Subject kann PII betonen | `CODE_CONFIRMED` | P1 |

**Konzept kompakte Row:** Zeile 1: Datum · Kurz-Protokollnr. · Verdict-Chip; Zeile 2: Modell/Serial optional; Subject nur Icon/sekundär.

---

## 4. Multi-Agent-Review (7 Rollen)

### Project Manager
Priorität klar: zuerst Ergebnis-IA + Aktionsleiste + Nav-Chrome; Design-Tokens parallel. PRs #124/#125 nicht mergen-blockieren, aber Design-PRs darauf stacken/regressionstesten. Kein Prod-Deploy.

### UI/UX Designer
Marke und Farbwelt behalten. Konzept A allein reicht nicht. Visuell: weniger Cards, eine Primäraktion, Header-System, Radar-Status entflechten. Vorher-Nachher unten.

### iOS Developer
Machbarkeit hoch für B-selektiv: `resultCard` splitten, `safeAreaInset`-Bar schlanken, Header-Komponenten vereinheitlichen. Risiko: `ContentView`-Größe, Custom-Nav vs. NavigationStack, Edge-Gesten. Export-Presenter (`DispatchQueue.main.async` + Completion) unangetastet lassen. Migration inkrementell.

### Bluetooth Specialist
Signalstufen und Non-Distance-Copy sind korrekt — nicht verwässern. Radar-State-Machine ist ehrlich im Code; UI-Titel „Radar aktiv“ ist zu grob. Background-Limits müssen sichtbar bleiben.

### Firmware Analyst
Hub-Einstieg (Datei allein / kombinieren) klar lassen. Lange Explainer in Analysis optional („Mehr erfahren“). Dual-Source weiterhin exportierbar; optional später Ebene-2-UI, ohne PDF-Logik zu duplizieren.

### Forensic Expert
**Veto gegen Informationsverlust:** Vereinfachung ≠ Weglassen. Alle Facts, Register, Rohdaten, Evidenzklassen bleiben erreichbar (Ebene 3 + Export). Kein „regelkonform“-Häkchen ohne sichtbaren Bewertungspfad, wenn Quelle Heuristik/unbekannt. Keine konkurrierende Score-Logik. Report 2.0 Finding-IDs sollten mittelfristig in App-Ebene 2 gespiegelt werden.

### QA / Security
Regression: Export while open, Share-Completion, Vergleichstest-Phasen, Radar-Background-Copy, PII in Archiv-Rows, VoiceOver auf kompakter Bar, Dynamic Type mit Theme-Scale. Keine BLE-Write-Änderungen. Accessibility: Statusfarben nicht allein farbcodiert.

---

## 5. Architekturkonzepte — aktualisierter Vergleich

| | A Evolution | B-selektiv (empfohlen) | C Full Redesign |
|--|-------------|------------------------|-----------------|
| Einheitlichkeit | hoch | sehr hoch | maximal |
| IA Untersuchung | unverändert schwach | gezielt repariert | neu |
| Risiko | niedrig | mittel | sehr hoch |
| Nutzen P0 | gering–mittel | hoch | hoch, spät |
| Feature-Erhalt | voll | voll | gefährdet |
| Passung Owner-Präferenz | teilweise | **ja** | nein als Start |

**Abweichung von PR #127:** Dort war A „empfohlener Start“. Nach Code-Review der Ergebnisfläche und Navigation ist **A allein unzureichend**.  
**Nicht** C. **B-selektiv** = Spec-Tokens + IA der genannten P0-Flächen.

---

## 6. Visuelle Vorher–Nachher-Konzepte (12 Flächen)

*Technische Dichte realistisch gehalten. Keine leeren Mockups. Screenshots fehlen → Konzepte aus Code-Ist.*

### 6.1 Startseite
**Vorher:** Floating Wordmark + Hub-Aktionen + ggf. große Flächen.  
**Nachher:** Brand bleibt dominant; eine klare Primäraktion „Untersuchen/Auslesen“; Sekundärchips Finden/Prüfungen. Keine Extra-Cards ohne Interaktion.

### 6.2 Hauptnavigation
**Vorher:** Hamburger-Drawer + gemischte Sheet-Einstiege.  
**Nachher:** Gleicher Drawer, aber Zielseiten öffnen mit einheitlichem Subpage-/Sheet-Chrome; keine Feature-spezifischen Close-Varianten.

### 6.3 BLE-Suche (Auslesen)
**Vorher:** Sonar 220→168 bei Treffern (bereits gut).  
**Nachher:** Bei ≥1 Treffer Sonar weiter sekundär (optional ≤140); Liste dominant; Statuszeile „Suche läuft · N Geräte“.

### 6.4 Geräteliste
**Vorher:** Hohe Auslesen-Cards vs. kompakte Finder-Rows.  
**Nachher:** Eine `SCDeviceRow`-Dichte; Signalstufe + Kurz-ID; Unbekannt-Label unverändert klar.

### 6.5 Firmware-Forensik
**Vorher:** Doppel-Titel + Hub OK + Analysis-Explainer lang.  
**Nachher:** Ein Titel; Hub unverändert action-first; Explainer hinter „So funktioniert’s“.

### 6.6 Scooter-Radar
**Vorher:** „Radar aktiv“ + „vor 5764 Min.“ möglich nebeneinander ohne klare Semantik.  
**Nachher:**
```
Status: HINTERGRUND EINGESCHRÄNKT
Suche: keine Vordergrund-Suche
Letzte Sichtung: vor 4 T. 1 Std.   ← formatierter Last-Seen, getrennt
```

### 6.7 Gerätewächter
**Vorher:** Watch-Rows mit relativem Timestamp.  
**Nachher:** Gleiche Daten, kompaktere Row; Alarmzustände als `SCStatus`.

### 6.8 Prüfungsübersicht
**Vorher:** Hohe Rows, lange Badges, viele Meta-Felder.  
**Nachher:** Zwei-Zeilen-Row; Subject abgeschwächt; Badge Kurzform.

### 6.9 Ergebnisübersicht (Ebene 1)
**Vorher:** Alles in einer Card.  
**Nachher:**
```
[Urteil]  Seriennähe nn   Datenqualität: …
Top-Befunde (max 3–5) mit F-IDs
Einschränkungen (1–2 Zeilen)
[ Alle technischen Befunde → ]
```

### 6.10 Technische Befunde (Ebene 2)
**Vorher:** ≤15 Gruppen inline.  
**Nachher:** Flat Finding-List oder thematische Tabs; jede Zeile = ID · Name · Status · Wert; Tap → Begründung/Quelle.

### 6.11 Konfigurationsdetails (Ebene 3)
**Vorher:** Versteckt in FactRow-Disclosure / nur PDF-Rohregister.  
**Nachher:** Eigene Unterseite „Konfiguration & Register“ mit vollständiger Liste + Link Export Rohdaten.

### 6.12 Untersuchungsaktionen
**Vorher:** ~176 pt Dreifach-Stapel.  
**Nachher:** Eine Primärfläche + Overflow; Export aus geöffneter Untersuchung bleibt (#124); Vergleichstest kontextabhängig.

---

## 7. Aktualisierte Design-Spezifikation (Deltas zu PR #127)

Bestehende Spec in `docs/SCOOTERCHECK_DESIGN_SYSTEM_SPECIFICATION.md` bleibt Basis. **Ergänzungen:**

1. **Informationsarchitektur Ergebnis** — 3 Ebenen (Abschnitt 3.1).  
2. **Aktionsleiste** — max. eine Primäraktion sichtbar; Höhe-Budget ≤ ~72 pt idle (+SafeArea).  
3. **Navigationstabelle** — Abschnitt 3.3.  
4. **Status-Taxonomie Radar** — Abschnitt 3.6.  
5. **Bewertungssprache** — FactStatus / Verdict / EvidenceClass / ReportTier Mapping-Tabelle; keine stillen „Unauffällig“-Defaults bei nicht bewertbar.  
6. **Komponenten-Vorrang:** bestehende `PageTitle`, `FindSubpageHeader`, `ScootPrimaryButton`, `ScootSecondaryButton`, `VerdictBadge`, `scootCard` erweitern vor neuen Namen. Optionale Aliase: `SCPage`→Page-Template, `SCHeader`→FindSubpageHeader/AppChrome, `SCFinding`→FactRow-v2, `SCStatus`→einheitliche Statuszeile.

Farben: Akzent `#6BDBC2` behalten; Hintergrund-Token ≈ `#12171C` (Code) — Spec `#12161C` als Alias dokumentieren (1/255 Differenz).

---

## 8. SwiftUI-Migrationsplan (nur nach Freigabe)

| Phase | Inhalt | Risiko | Abhängigkeit |
|-------|--------|--------|--------------|
| M0 | Spec-Freigabe Owner | — | dieser Review |
| M1 | Nav-Chrome + Titel-Dedup (Firmware, Sheets) | niedrig | — |
| M2 | Aktionsleiste kompakt; Export/Share Regressionstests #124 | mittel | #124 gemerged oder stacked |
| M3 | Ergebnis Ebene 1/2 Split (ContentView); Facts bleiben vollständig erreichbar | mittel–hoch | #125 für Finding-IDs optional |
| M4 | Ebene-3 Unterseiten (Register/Roh) | mittel | M3 |
| M5 | Radar-Status-Entflechtung + Last-Seen Label | niedrig | — |
| M6 | Archiv-Rows kompakt | niedrig | — |
| M7 | Token-Härte (ad-hoc Fonts, bordered*) | niedrig | parallel ab M1 |
| — | **Nicht** in Scope: Analyzer, EvidenceEngine Regeln, BLE Writes, Prod-Deploy, Auto-Merge #124/#125/#127 | — | — |

---

## 9. Regressionstestplan

| ID | Test | Gate |
|----|------|------|
| RT-01 | Export Rohdaten/PDF/Voll aus geöffneter Untersuchung; Share erscheint ohne Cover-Dismiss | #124 |
| RT-02 | PDF 8 Abschnitte + JSON `reportSchemaVersion=2` unverändert inhaltlich | #125 |
| RT-03 | Vergleichstest Start/Continue/Cancel Phasen | UI |
| RT-04 | Radar: State-Titel matchen echte `BLERadarScanState`; Background-Copy ehrlich | BLE |
| RT-05 | Unbekanntes BLE nicht als bestätigter Scooter | BLE |
| RT-06 | Signalstufe ohne Meter-Claim | BLE |
| RT-07 | Alle FactGroups/Rohdaten über UI oder Export erreichbar (Forensic Checklist) | Forensik |
| RT-08 | Kein `regelkonform`-Häkchen für `nichtFeststellbar` | UI |
| RT-09 | Archiv: Verdict lesbar; PII nicht dominant | Privacy |
| RT-10 | VoiceOver: Urteil, Top-Findings, Primäraktion | a11y |
| RT-11 | iPhone-Device manuell (noch ausstehend) | `IPHONE_DEVICE_VERIFIED` |
| RT-12 | Kein Prod-Deploy | `PRODUCTION_DEPLOYED=false` |

---

## 10. Seitenklassifikation (Antworten Abschlussfragen)

### 1. Unverändert lassen (Funktion/IA)
- Evidenz-/Analyzer-Kern, Dual-Source-Korrelator, BLE-Identify-Engine  
- Export-Packaging/Presenter (#124), ProtocolReportBuilder (#125)  
- Signalstufen-Semantik (keine Meter)  
- Unbekannt-Geräte-Labeling-Logik  

### 2. Nur einheitliche Gestaltung
- FAQ, Privacy, Settings (Chrome)  
- Find-Hub Einstiegskarten  
- Gerätewächter-Rows (Kompaktheit + Status-Token)  
- Login/Auth-Flächen (sofern vorhanden; hier nicht tief auditiert → `NOT_VERIFIED` Detailtiefe)

### 3. Strukturell überarbeiten
- Ergebnis/`resultCard` (P0)  
- Aktionsleiste Ergebnis (P0)  
- Navigationschrome gesamt (P0)  
- Radar-Statusanzeige (P1)  
- Prüfungsarchiv-Rows (P1)  
- Firmware Analysis Explainer (P1)  

### 4. Untersuchungsansicht vereinfachen
Dreistufig: Viewport = Urteil+Top-Findings+Qualität; Rest über „Technische Befunde“ / Unterseiten — nicht alles in einer Card.

### 5. Technische Infos erhalten
Nichts streichen: Ebene 3 + bestehende Exports (Roh-ZIP, PDF, JSON, Full Package). Forensic Expert-Checkliste RT-07.

### 6. Gemeinsame Komponenten (bevorzugt bestehend)
`PageTitle`, `FindSubpageHeader`, `AppChromeSheetHeader`, `ScootPrimary/Secondary/Outline/Chip`, `VerdictBadge`, `FactRow`→Finding-Row, neu: kompakte `ResultActionBar`, `RadarStatusHeader`, Page-Template-Modifier.

### 7. Größter Nutzen / geringstes Risiko
1. Titel-Dedup + Nav-Close-Vereinheitlichung  
2. Aktionsleiste kompakt  
3. Radar-Status-Entflechtung  
4. Dann Ergebnis-IA-Split  

### 8. Reihenfolge
M0 Freigabe → M1 Nav/Titel → M2 Action Bar → M5 Radar → M6 Archiv → M3/M4 Ergebnis-IA → M7 Token-Härte parallel.

---

## 11. Gates (dieser Zyklus)

```
VISUAL_UX_REVIEW_2_COMPLETE=true
SCREENSHOTS_AVAILABLE=false
SCREENSHOT_OBSERVED_COUNT=0
CODE_CONFIRMED_FINDINGS=true
CONCEPT_A_ALONE_REJECTED=true
CONCEPT_B_SELECTIVE_RECOMMENDED=true
CONCEPT_C_REJECTED_AS_START=true
NO_UI_IMPLEMENTATION=true
NO_ALGORITHM_CHANGE=true
NO_BLE_WRITE_CHANGE=true
NO_PR_AUTO_MERGE=true
PRODUCTION_DEPLOYED=false
IPHONE_DEVICE_VERIFIED=false
PR_124_125_127_CONSIDERED=true
```

---

## 12. Nächste Owner-Entscheidung

1. Screenshots der 20 iPhone-Views nachliefern → Delta `SCREENSHOT_OBSERVED`.  
2. Freigabe **B-selektiv** (oder Abweichung dokumentieren).  
3. Freigabe Migrationsphasen M1–M2 als erstes Implementierungsfenster.  
4. Explizit: **keine** Implementierung vor Freigabe.
