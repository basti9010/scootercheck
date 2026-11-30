# P0 RESULT VIEW · DATA INTEGRITY · VEHICLE RECOGNITION

**Branch:** `cursor/result-integrity-recog-b100`  
**Integrationsbasis:** `cursor/hetzner-deploy-cd-c12-b100` @ `63da44f` (nach Merge #140–#142)  
**Kein Merge · kein Prod-Deploy · kein TestFlight**

---

## A. Navigation

**Ursache:** Auf der Ergebnis-Unterseite (`resultNavigationStack`) blieb das globale `FloatingAppBrandWordmark` („ScooterCheck“) aktiv. Zusätzlich hatten `ResultExtendedHubView`, `ResultFindingsListView` und verwandte Views sowohl `.navigationTitle` als auch ein Inhalts-`PageTitle` — dreifache Titelüberlagerung auf Temperatur / Erweiterte Daten.

**Korrektur (zentral):**
1. `FloatingAppBrandWordmark` nur wenn `screen != .result`
2. Doppelte `PageTitle`-Instanzen in Result-Unterseiten entfernt; eindeutiger `navigationTitle` (inline)
3. Ergebnis-Root ohne zusätzlichen Nav-Titel (Chrome-X bleibt)

**Geprüft:** Technische Befunde, Erweiterte technische Daten, Fact-Gruppen (inkl. Temperatur), Datenqualität, Methodik.

---

## B. Speichern

**Ursache:** `persistSession` nutzte `try? history.save(...)` — Fehler wurden geschluckt. Explizites „Speichern“ gab kein UI-Feedback; bei bereits auto-gespeicherter Session wirkte der Button „tot“. Teilen (Menü) blieb sichtbar und funktionierte unabhängig.

**Korrektur:**
- `persistSession(_:announce:)` / `persistCurrentSession(announce:)` mit Rückgabe `Bool`
- Fehler → sichtbare Meldung; Erfolg nur nach bestätigter Persistenz: **„Untersuchung gespeichert“**
- Speichern ≠ Teilen (Teilen persistiert still, ohne Toast-Spam)

**Persistenz:** `ProtocolHistoryStore.save` → `session.json` + Pack + Index (unverändert, Fehler jetzt surfaced).

---

## C. Temperatur

| Punkt | Befund |
|--------|--------|
| Beobachtung | Batterie 4,0 °C vs. MCU 26 °C (beheiztes Büro) |
| Parser | `DiagnosticMap.decodeBmsTempC` / neu `decodeBmsTempDetailed` |
| Alte Interpretation | Bevorzugt `(byte − 20)` → Rohbyte 24 ⇒ **4,0 °C** |
| Neue Interpretation | Wenn Offset unplausibel kalt (&lt;15 °C) und Absolutbyte 15…45 °C → **Absolutbyte** mit `confidence: uncertain` |
| Fixture Regression | `[45,48]` bleibt **25 °C** via `byte−20` (DarknessBot) |
| MCU-Austausch | **Nein** — nie MCU als Batteriewert |
| Evidenz | Heuristik + Provenienz (`method`, `rawHex`, `note`); Analyzer markiert große Spreizung als „Messwert nicht verifiziert“ |
| Verbleibende Unsicherheit | Ohne Original-Dump der Feldmessung keine 100 %-Bestätigung der Firmware-Skalierung; Unsicherheit wird ausgewiesen |

Rohdaten historischer Untersuchungen werden nicht überschrieben — nur Neuauswertung beim Lesen/Analysieren.

---

## D. Formular / Geburtsdatum

**Ursache:** Unter dem Toggle „Geburtsdatum“ wurde `subject.summaryLine` (Name · Kennzeichen · ggf. Datum) gerendert — wirkte wie falscher Feldinhalt. Bindings selbst waren KeyPath-korrekt getrennt.

**Korrektur:**
- `summaryLine` aus der Geburtsdatum-Zeile entfernt
- Datum immer `Calendar.startOfDay`
- Autofill-Hinweis / Konfliktauswahl getrennt dargestellt
- Prompt-Sheet: Summary als Abschnitt „Vorschau“

---

## E. Fahrzeugwiedererkennung

| Kriterium | Umsetzung |
|-----------|-----------|
| Identität | Bestätigte Seriennummer ≥8, `serialsMatch` — **nicht** Modell, **nicht** BLE-Name allein |
| Autofill | `suggestedSubjectForNewInvestigation` bei eindeutiger konsistenter Zuordnung |
| Widerspruch | `resolvePriorAssignment` → `.conflicting` → keine stille Übernahme, Auswahl in UI |
| Hinweis | „Zuordnung aus vorheriger Untersuchung übernommen (Protokoll, Datum)“ |
| Historie | Neue `CheckSession`-ID; Änderung überschreibt alte Session nicht |
| Berechtigung | Lokal nur Archiv des Geräts; kein Cross-User-Server-Pull in diesem Slice (`CROSS_USER_DATA_PROTECTION_VERIFIED` = partial / lokal) |

---

## F. Integration

Ablauf A→B mit gleicher SN, getrennten Session-IDs, Autofill und Historien-Schutz: Unit-Tests in `ResultIntegrityP0Tests`.

---

## G. Entwicklung

- **Branch:** `cursor/result-integrity-recog-b100`
- **Basis:** `cursor/hetzner-deploy-cd-c12-b100`
- **Tests:** `ResultIntegrityP0Tests`, erweiterte `LiveTelemetryTests`
- **CI:** Build & XCTest (iOS Simulator) — success @ `fa433c6`
- **Risiken:** Temp-Heuristik modell-/firmwareabhängig; iPhone-Feldverifikation ausstehend
- **TestFlight:** nicht freigegeben / nicht ready ohne Device-Gate

---

## Quality Gates

| Gate | Status |
|------|--------|
| RESULT_HEADER_FIXED | true |
| RESULT_NAVIGATION_VERIFIED | partial (Unit/Source; kein iPhone) |
| SAVE_BUTTON_FIXED | true |
| SAVE_PERSISTENCE_VERIFIED | true (Unit) |
| ASSIGNMENT_BINDINGS_FIXED | true |
| BATTERY_TEMPERATURE_ROOT_CAUSE_IDENTIFIED | partial (stärkste Hypothese byte−20 vs. Absolut; Feld-Dump fehlt) |
| BATTERY_TEMPERATURE_PARSER_VERIFIED | true (Fixture + Heuristik-Tests) |
| BATTERY_TEMPERATURE_UNCERTAINTY_HANDLED | true |
| KNOWN_VEHICLE_RECOGNITION_IMPLEMENTED | true |
| VEHICLE_IDENTITY_MATCH_VERIFIED | true (SN) |
| ASSIGNMENT_AUTOFILL_VERIFIED | true (Unit) |
| HISTORICAL_INVESTIGATIONS_PRESERVED | true (Unit) |
| CROSS_USER_DATA_PROTECTION_VERIFIED | partial (lokal, kein Multi-Account-Server) |
| REPEATED_INVESTIGATION_FLOW_VERIFIED | true (Unit) |
| FEATURE_PARITY_VERIFIED | true (keine Feature-Entfernung) |
| IOS_BUILD_PASSED | true (CI: Build & XCTest iOS Simulator, `fa433c6`) |
| IOS_TESTS_PASSED | true (CI: Build & XCTest iOS Simulator, `fa433c6`) |
| IPHONE_DEVICE_VERIFIED | blocked |
| TESTFLIGHT_READY | false |
| PRODUCTION_DEPLOYED | false |
