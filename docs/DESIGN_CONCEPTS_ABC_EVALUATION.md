# Bewertung der drei Designkonzepte (A / B / C)

**Gegen:** Abschnitt 20 — Einheitlichkeit und Minimalismus  
**Zeit (Europe/Berlin):** 2026-11-29  
**Keine Implementierung ohne Freigabe.**

---

## Gemeinsame Muss-Kriterien

Jedes Konzept muss:

1. Dieselbe Design System Specification verwenden.  
2. Keine zweite Komponentenbibliothek einführen.  
3. Typografie, Spacing, Buttons, Navigation vereinheitlichen.  
4. Überladung reduzieren, nicht Funktionen streichen.  
5. Auf iPhone und in der bestehenden Feature-Breite tragfähig bleiben.

---

## A — Evolution

**Idee:** Bestehende App-Struktur (Hubs, Chrome, Flows) beibehalten; Tokens und Komponenten konsequent durchziehen; bordered*-Buttons und ad-hoc Fonts migrieren; Cards ausdünnen.

| Kriterium | Bewertung |
|-----------|-----------|
| Einheitlichkeit | Hoch erreichbar |
| Minimalismus | Hoch (gezielte Entrümpelung) |
| Risiko / Eingriff | Niedrig–mittel |
| Feature-Erhalt | Vollständig |
| Zeitliche Komplexität | Gering–mittel (inkrementelle PRs) |
| Passt zu Field Lab / CI später | Ja — Spec als Guardrail |

**Stärken:** Nutzt `Theme` / `ScootDesign` bereits; schnell sichtbare Konsistenz; geringes Regressionsrisiko.  
**Schwächen:** Informationsarchitektur bleibt historisch gewachsen (Menü-Tiefe, doppelte Einstiege).

**Urteil:** **Empfohlener Start** nach Freigabe der Spec. Erfüllt 20.x ohne die App komplexer zu machen.

---

## B — Strukturelle Neuorganisation

**Idee:** Neue Informationsarchitektur (klare Primärbereiche: Auslesen · Finden · Untersuchen · Berichte · Einstellungen), aber dasselbe Designsystem. Navigation und Einstiege neu schneiden; visuelle Sprache wie Spec.

| Kriterium | Bewertung |
|-----------|-----------|
| Einheitlichkeit | Sehr hoch |
| Minimalismus | Hoch, wenn IA diszipliniert |
| Risiko / Eingriff | Mittel–hoch (Navigation, Deep Links, Gewohnheiten) |
| Feature-Erhalt | Vollständig, aber umgeordnet |
| Komplexität | Mittel–hoch |
| Field Lab / CI | Gut — neue Bereiche als Module |

**Stärken:** Weniger doppelte Einstiege; klarere mentale Modelle.  
**Schwächen:** Größerer Migrationsaufwand; Trainings-/Gewohnheitsbruch.

**Urteil:** Sinnvoll **nach** oder **parallel gestaffelt** zu A (erst Tokens/Buttons, dann IA). Allein gestartet erhöht Kurzfrist-Risiko.

---

## C — Vollständiger UX-Neuentwurf

**Idee:** Grundlegend neue Benutzerführung und Screens, konsequent minimalistisch, Spec von Tag 1.

| Kriterium | Bewertung |
|-----------|-----------|
| Einheitlichkeit | Maximal (grüne Wiese) |
| Minimalismus | Maximal möglich |
| Risiko / Eingriff | Sehr hoch |
| Feature-Erhalt | Gefährdet ohne strenges Mapping |
| Komplexität | Sehr hoch |
| Field Lab / CI | Attraktiv, aber teuer |

**Stärken:** Ein Guss ohne Altlasten.  
**Schwächen:** Verstößt leicht gegen „nicht komplexer machen“, wenn parallel alte und neue Surfaces leben; langer Zeitraum ohne Nutzen; hohes Regressionsrisiko für BLE/Export/Radar.

**Urteil:** Nur vertretbar mit **expliziter Owner-Freigabe**, Feature-Parity-Matrix und ohne parallele Designsprachen. Nicht als erster Schritt empfohlen.

---

## Vergleich

| | A Evolution | B Neuorganisation | C Neuentwurf |
|--|-------------|-------------------|--------------|
| Einheitlichkeit | ●●●●○ | ●●●●● | ●●●●● |
| Minimalismus | ●●●●○ | ●●●●○ | ●●●●● |
| Risiko | ●●○○○ | ●●●○○ | ●●●●● |
| Nutzen/Aufwand | ●●●●● | ●●●○○ | ●●○○○ |
| Spec-Konformität | Ja | Ja | Ja (wenn diszipliniert) |

---

## Empfehlung an den Owner

1. **Spec freigeben** (`docs/SCOOTERCHECK_DESIGN_SYSTEM_SPECIFICATION.md`).  
2. **Konzept A** als verbindlichen Umsetzungsmodus starten (P0-Abweichungen aus dem Audit).  
3. **Konzept B** als Phase-2-IA planen (nach messbarer Konsistenz).  
4. **Konzept C** nur bei strategischem Reset mit Freigabe.

Keines der Konzepte darf die App optisch überladener oder technisch fragmentierter machen.
