# SCOOTERCHECK – CONTINUOUS INVESTIGATION QUALITY & FORENSIC REPORT 4.0

**Datum:** 2026-11-29 (Europe/Berlin)  
**Priorität:** P0  
**Produktives Deployment:** nicht freigegeben / nicht durchgeführt

---

## 1. GitHub-Stand

| PR | Branch | Inhalt | Hinweis |
|----|--------|--------|---------|
| #124 | `cursor/export-while-open-b100` | Export while open | Stack-Basis UX |
| #125 | `cursor/pruefbericht-2-b100` | Prüfbericht 2.0 | |
| #129 | `cursor/ux-redesign-3-b100` | UX Redesign 3.0 | |
| #130 | `cursor/ux-redesign-31-b100` | UX Redesign 3.1 | |
| #131 | `cursor/ux-redesign-32-b100` | UX Redesign 3.2 | Tip vor Phase A: `fa1b067` |
| #132 | `cursor/testflight-rc-quality-b100` | Phase A TestFlight RC | |
| #133 | `cursor/parser-validation-b100` | Phase B Parser | Tip `04a0de9` |
| #134 | `cursor/investigation-quality-archive-b100` | Phase C Quality Engine | Tip `d04254e` · CI green (run 46312403203) |
| #135 | `cursor/forensic-report-4-b100` | Phase D Report 4.0 | Tip `9c050ef` · CI in progress |
| #136 | `cursor/continuous-dev-review-b100` | Phase E Review-Prep | Tip `327612c` · dieser Abschluss |

Keine eigenmächtigen Merges. Kein produktives Serverdeployment.

---

## 2. TestFlight

| Feld | Wert |
|------|------|
| Build | **807** |
| Upload | erfolgreich (ASC) |
| Actions-Run | `46311638649` |
| Gerätetest | **nicht** durchgeführt → `IPHONE_DEVICE_VERIFIED=false` |
| App Store | nicht veröffentlicht |

Details: `docs/TESTFLIGHT_RC_QUALITY_PHASE_A.md`

---

## 3–6. Ursachenanalyse & Parser (Phase B)

### 8CAC vs ABF3 (ZT3 Pro)

- **Fahrzeugänderung:** nicht als bestätigt nachgewiesen für den Urteilswechsel.  
- **Softwareinterpretation (nachgewiesen):** `vcu_g3_gear` wurde als `gearMax` missbraucht; `stockMaxGear(zt3Pro)` war `1` statt `3`; Firmware-Katalogstand (remote) erklärte „unbekannt vs. Serie“ bei gleichen Versionsstrings.  
- **Korrigiert:** gear nur als `gearMode`; stockMaxGear=3; unplausible Speed >99 km/h nicht als gültige Messung.

### Register

| Register | Befund |
|----------|--------|
| dis_speed / dis_trip_avg (1413 / 1387.5) | unplausibel → nicht als gültige Geschwindigkeit; Rohwert erhalten |
| vcu_g3_gear | Betriebsmodus, nicht freigeschaltete Max-Stufe |
| vcu_g3_precise / remain | Mapping nur mit belastbarer Skalierung; precise→odometerKm im validierten Pfad |
| Firmwarekatalog | „nicht im Katalog“ ≠ manipuliert |

Docs: `docs/PARSER_VALIDATION_ZT3_PHASE_B.md`

---

## 7–8. Archiv & Quality Engine (Phase C)

- `InvestigationQualityEngine` — 5 Ebenen, Statuswerte inkl. `corrected_available`  
- Persistenz auf `InvestigationRecord.qualityReport`  
- UI in Untersuchungsdetail  
- Docs: `docs/INVESTIGATION_QUALITY_ARCHIVE_PHASE_C.md`

---

## 9–13. Prüfbericht 4.0 (Phase D)

- `ForensicReportV4` — 6 Abschnitte, Laiensprache nach Evidenzgrad  
- Technischer Anhang = bestehendes Schema-2-Document  
- „Prüftext kopieren“ (Ergebnis-Overflow + Archiv)  
- Docs: `docs/FORENSIC_REPORT_4_PHASE_D.md`

---

## 12–15. Cursor / ChatGPT / Historie (Phase E)

- Review-Paket + AI-Bridge-Task-Entwurf (`approval_required`)  
- HistoricalReanalysis Diff (ZT3-Beispiel) ohne Original-Overwrite  
- Bridge-Code bleibt auf #119/#123 — **kein** E2E ChatGPT in diesem Zyklus  
- Docs: `docs/CONTINUOUS_DEVELOPER_REVIEW_PHASE_E.md`

---

## 16–17. Sicherheit & CI

- Auth/EvidenceEngine/BLE-Write/Enc2: **nicht** geändert  
- Keine Secrets in Review-Paketen  
- Kein Prod-Deploy  
- CI: siehe jeweilige PR-Checks (zum Zeitpunkt der Erstellung ggf. noch laufend)

---

## 18. Pull Requests / Commits

Siehe Tabelle Abschnitt 1. Phase-E-Commit folgt auf diesem Branch.

---

## 19. Offene Risiken

- Device-TestFlight auf physischem iPhone ausstehend  
- ChatGPT MCP E2E und Cursor live API nicht in diesem Stack verifiziert  
- Firmware-Forensik-Berichtssprache (99 km/h) in Server-PDFs ggf. noch nicht vollständig an v4-Wording angeglichen  
- AI-Bridge-Merge in diesen Stack bewusst zurückgestellt

---

## 20. Manuelle Schritte

1. iPhone: TestFlight 807 installieren und Checkliste abarbeiten  
2. PR-Stack #132–E reviewen / mergen (nur nach Freigabe)  
3. Optional: AI Bridge (#119/#123) mit Review-Paket manuell koppeln  
4. ChatGPT-Connector erst nach Owner-OAuth und E2E als integriert melden

---

## Qualitäts-Gates

```
TESTFLIGHT_BUILD_CREATED=true
TESTFLIGHT_UPLOADED=true
IPHONE_DEVICE_VERIFIED=false
PARSER_VALIDATION_COMPLETE=partial
INVALID_SPEED_VALUES_DETECTED=true
REGISTER_MAPPING_VERIFIED=partial
FIRMWARE_CATALOG_CONSISTENCY_VERIFIED=partial
HISTORICAL_VERDICT_DIFF_EXPLAINED=partial
INVESTIGATION_ARCHIVE_IMPLEMENTED=partial
BLE_RESULTS_PERSISTED=true
FIRMWARE_RESULTS_PERSISTED=true
RAW_DATA_INTEGRITY_VERIFIED=partial
QUALITY_ENGINE_IMPLEMENTED=partial
REPORT_V4_IMPLEMENTED=partial
REPORT_REDUNDANCY_CHECK_PASSED=partial
LAYPERSON_READABILITY_REVIEWED=partial
COPYABLE_REPORT_TEXT_IMPLEMENTED=true
PDF_JSON_UI_CONSISTENCY_VERIFIED=partial
HISTORICAL_REANALYSIS_IMPLEMENTED=partial
CURSOR_REVIEW_INTEGRATED=partial
CHATGPT_REVIEW_INTEGRATED=partial
CHATGPT_REVIEW_E2E_VERIFIED=false
FEATURE_PARITY_VERIFIED=partial
DATA_PROTECTION_REVIEWED=partial
IOS_TESTS_PASSED=not_verified
SERVER_TESTS_PASSED=not_verified
PRODUCTION_DEPLOYED=false
```
