# Phase C — Investigation Archive & Quality Engine

**Zeit (Europe/Berlin):** 2026-11-29  
**Branch:** `cursor/investigation-quality-archive-b100`  
**Basis:** Phase B parser-validation (#133)

## Lieferumfang

1. **InvestigationQualityEngine** — fünf Prüfebenen (Rohdaten, Parser, Plausibilität, Referenz, Bericht)
2. **Qualitätsstatus** — pending / auto_complete / no_known_conflicts / review_recommended / error_confirmed / corrected_available  
   (keine Gleichsetzung „auto geprüft“ = „vollständig validiert“)
3. **Persistenz** — `InvestigationRecord.qualityReport` (optional, rückwärtskompatibel)
4. **Store** — erste Qualitätsprüfung beim Speichern gültiger Artefakte; `refreshQuality` für erneute Läufe
5. **UI** — Abschnitt in `InvestigationDetailView` (Status, Findings, Digest, Neu-Prüfung)
6. **Lokal** — kein automatischer Server-Upload; Offline-Archiv bleibt Quelle der Wahrheit

## Nicht in diesem PR

- Forensic Report 4.0 (Phase D)
- Cursor/ChatGPT Continuous Review (Phase E)
- EvidenceEngine-Änderungen
- Historische Reanalyse-Pipeline (nur vorbereitet über qualityReport-Feld)

## Gates

```
INVESTIGATION_ARCHIVE_IMPLEMENTED=partial
BLE_RESULTS_PERSISTED=true
FIRMWARE_RESULTS_PERSISTED=true
RAW_DATA_INTEGRITY_VERIFIED=partial
QUALITY_ENGINE_IMPLEMENTED=partial
DATA_PROTECTION_REVIEWED=partial
IOS_TESTS_PASSED=not_verified
PRODUCTION_DEPLOYED=false
```
