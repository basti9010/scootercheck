# Phase D — Forensic Report 4.0

**Zeit (Europe/Berlin):** 2026-11-29  
**Branch:** `cursor/forensic-report-4-b100`  
**Basis:** Phase C investigation-quality-archive (#134)

## Lieferumfang

1. **ForensicReportV4** — verständlicher Hauptbericht (Schema 4) als Projektion aus `ProtocolReportDocument` / EvidenceEngine  
2. **Sechs Abschnitte** — Untersuchung, Ergebnis, Feststellungen (Befund-IDs), Nicht feststellbar, Technisches Fazit, Nachweisführung  
3. **Plaintext** — `ForensicReportV4.plainText` ohne Markdown, kopierbar  
4. **UI** — „Prüftext kopieren“ im Ergebnis-Overflow und in `InvestigationDetailView`  
5. **Technischer Anhang** — unverändert Schema-2-Document / PDF / JSON (keine zweite Bewertungslogik)  
6. **Redundanzhinweise** — doppelte IDs / wiederholte Firmware-Texte / narrative Gleichheit

## Nicht in diesem PR

- Continuous Cursor/ChatGPT Review (Phase E)
- Historische Reanalyse-Pipeline (nur Lesepfad über Archiv)
- EvidenceEngine-Änderungen
- Automatische PDF-Layout-Neugestaltung (v4 ist Fließtext + bestehender Anhang)

## Beispielformulierung (Evidenzgrenze)

Firmware-Zahlen (z. B. 99 km/h im Code) werden als Hinweis formuliert, nicht als bestätigte Fahrzeuggeschwindigkeit — Evidenzgrad `indicative` / `notAssessable` steuert die Laiensprache.

## Gates

```
REPORT_V4_IMPLEMENTED=partial
REPORT_REDUNDANCY_CHECK_PASSED=partial
LAYPERSON_READABILITY_REVIEWED=partial
COPYABLE_REPORT_TEXT_IMPLEMENTED=true
PDF_JSON_UI_CONSISTENCY_VERIFIED=partial
IOS_TESTS_PASSED=not_verified
PRODUCTION_DEPLOYED=false
```
