# ScooterCheck — GHA Final Signing / Forensic Confirm (FEATURE FREEZE)

**Role:** forensic-expert · GitHub Final Signing confirmation only  
**Policy:** [`docs/FORENSIC_FIRST_POLICY.md`](../FORENSIC_FIRST_POLICY.md)  
**Branch:** `cursor/testflight-readiness-rc-b100`  
**Product pin:** `a4b33825988f553f01ffc24da8acb9d3d0a42ff2` (`a4b3382`)  
**Parent tip at confirm:** `271fce7ce012b15fb4069c6d22ea0bf1cb18cdcf`  
**Date:** 2026-12-05T07:55:35Z  
**Exclusive deliverable:** this file only — **no product code changes**

---

## Verdict

```text
UNCHANGED
```

| Field | Value |
|-------|-------|
| **UNCHANGED** | **true** |
| Verdict / evidence / export / pack-integrity product | byte-identical to `a4b3382` |
| Integrity + Investigation trees vs pin | **IDENTICAL** (`git diff --quiet`) |
| Product mutation this pass | **none** |

---

## Scope confirmed

| Surface | Product locus | Status vs `a4b3382` |
|---------|---------------|---------------------|
| Verdict taxonomy / engine | `Integrity/Models.swift` (`VerdictLevel`), `EvidenceEngine.swift`, chrome | **UNCHANGED** |
| Evidence / Report 4.0 | `EvidenceExplanationEngine.swift`, `ForensicReportV4.swift`, `ProtocolPDF.swift` | **UNCHANGED** |
| Export packaging | `Investigation/InvestigationExportPackage.swift` | **UNCHANGED** |
| Pack integrity seal | `Integrity/PackIntegrity.swift`, `ProtocolHistoryStore.sealPack` | **UNCHANGED** |
| Investigation persistence / migration | `InvestigationStore.swift`, review / reanalysis side files | **UNCHANGED** |
| Unit gates | `PackIntegrityTests`, `InvestigationExportPackageTests`, `ElevatedLimitVerdictTests`, `ResultIntegrityP0Tests`, `ForensicReportV4Tests`, `EvidenceExplanationEngineTests` | **UNCHANGED** |

```text
git diff --quiet a4b3382 HEAD -- \
  ios/ScooterCheck/ScooterCheck/Integrity \
  ios/ScooterCheck/ScooterCheck/Investigation
# exit 0
```

---

## Evidence

### Diff vs product pin (non-product)

Post-pin RC tip movement is **docs/release** + allowed **`.github/`** / **`fastlane/`** infra (Match signed preflight / TestFlight disarm) + peer `codemagic.yaml`. **No** Integrity / Investigation / evidence / export Swift product edits.

```text
git diff --name-only a4b3382..HEAD -- \
  ios/ScooterCheck/ScooterCheck/Integrity \
  ios/ScooterCheck/ScooterCheck/Investigation
# (empty)
```

### Core blob identity (pin blob == tip blob)

| Path | Blob (12) |
|------|-----------|
| `Integrity/PackIntegrity.swift` | `14dc4341e8e2` |
| `Integrity/EvidenceEngine.swift` | `5a027e7a59b1` |
| `Integrity/EvidenceExplanationEngine.swift` | `4d6728207200` |
| `Integrity/ForensicReportV4.swift` | `1386ee73e159` |
| `Integrity/IntegrityResultChrome.swift` | `1f8e91de72e5` |
| `Integrity/ProtocolPDF.swift` | `51d0e7b5666f` |
| `Integrity/ProtocolHistoryStore.swift` | `e154b17a9f27` |
| `Integrity/Models.swift` | `196fec3d65ee` |
| `Integrity/AttributionEngine.swift` | `ad78374e2a63` |
| `Investigation/InvestigationExportPackage.swift` | `e07a9576b54d` |
| `Investigation/InvestigationStore.swift` | `6379d17b3d7b` |
| `Investigation/InvestigationReviewPackage.swift` | `1aca7022ddb4` |
| `Investigation/HistoricalReanalysis.swift` | `ad1907503c85` |

### Allowed infra (not forensic product)

| Path | Note |
|------|------|
| `.github/workflows/ios-signed-preflight.yml` | GHA Match preflight |
| `.github/workflows/testflight.yml` | manual-only disarm |
| `ios/ScooterCheck/fastlane/Fastfile` | `signed_preflight` lane |
| `codemagic.yaml` | peer path; unused for GHA signing |

---

## Signing note (non-blocking for this confirm)

RC / preflight signing remains owner/CI-bound. This confirmation does **not** claim ASC upload, Match runtime, or GHA TestFlight workflow success. It confirms forensic product surfaces only.

No fabricated evidence · no write/tune surfaces · FORENSIC FIRST respected.

---

## FORENSIC FIRST gate

```text
FORENSIC FIRST GATE
1. Manipulationserkennung: No detector / verdict code change since pin.
2. Nachweisführung: Blob-identical PackIntegrity + export + evidence engines.
3. Aussagekraft: Freeze confirm only; no new claims invented.
4. False-positive prevention: No product edits that could soften honesty chrome.
5. Nutzen vs. Komplexität: Exclusive docs/release GHA confirm file; no feature work.
Decision: UNCHANGED — SHIP documentation confirm
```

---

## Related

- [`SCOOTERCHECK_TF_FORENSIC_QUALITY.md`](SCOOTERCHECK_TF_FORENSIC_QUALITY.md)  
- [`SCOOTERCHECK_TF_EVIDENCE_EXPORT.md`](SCOOTERCHECK_TF_EVIDENCE_EXPORT.md)  
- [`SCOOTERCHECK_GHA_FIRMWARE_CONFIRM.md`](SCOOTERCHECK_GHA_FIRMWARE_CONFIRM.md) · [`SCOOTERCHECK_GHA_UI_CONFIRM.md`](SCOOTERCHECK_GHA_UI_CONFIRM.md) · [`SCOOTERCHECK_GHA_BLE_CONFIRM.md`](SCOOTERCHECK_GHA_BLE_CONFIRM.md)  
- [`SCOOTERCHECK_RC_MANIFEST.json`](SCOOTERCHECK_RC_MANIFEST.json) · product pin / signing  

**Return: UNCHANGED**
