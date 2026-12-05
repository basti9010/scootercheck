# ScooterCheck TestFlight RC — Vehicle Diagnostics Catalog (§17)

**Role:** firmware-analyst  
**Branch:** `cursor/testflight-readiness-rc-b100`  
**Tip reviewed:** `6ca8a8b`  
**Feature freeze:** catalog from **code only** — no invented models or new readout methods.

---

## Status vocabulary

| Status | Meaning |
|--------|---------|
| `HARDWARE_VALIDATED` | Live device dump + SHU/field cross-check closed as a release gate |
| `FIXTURE_VALIDATED` | Unit/fixture regression against documented register/hex cases |
| `CODE_IMPLEMENTED` | Native dump/map/profile path in app; limited dedicated fixtures |
| `PARTIAL` | Implemented with known gaps (protocol, catalog, or evidence) |
| `IDENTIFIED_ONLY` | Name/BLE recognition (or codec stub); no native full dump gate |
| `NOT_VALIDATED` | Mentioned elsewhere but no code path on this tip |

**Overall hardware gate:** `HARDWARE_VALIDATED=false` — prior docs keep `IPHONE_DEVICE_VERIFIED=blocked` / SC5 hardware PENDING.

---

## 1. Native families (`ScooterFamily`)

Source of truth: `Integrity/Models.swift` (`ScooterFamily`, `ScooterProfile`), maps in `Ninebot/DiagnosticMap.swift` / `Xiaomi/XiaomiDiagnosticMap.swift`, capabilities in `VehicleCapabilityRegistry.swift`, stock lists in `StockFirmwareCatalog.swift`.

| Family (`rawValue`) | Title | Profiles | Protocol / map | Stock FW catalog | Status | Evidence |
|---------------------|-------|----------|----------------|------------------|--------|----------|
| `maxG3` | Ninebot Max G3 / MAX3 | D / E / US | Enc2 Nordic Gen2 · G3/x3 map · Deep + Live | Bundled + remote (`maxG3`) | **FIXTURE_VALIDATED** | BleModelHint, LiveTelemetry, Evidence/Protocol suites; **not** HW-closed |
| `ninebotF3` | Ninebot F3 / F3 Pro | D / E | Enc2 Nordic Gen2 · G3/x3 map · Deep + Live | Bundled F3 (+ SHU-Kreuzcheck versions) | **FIXTURE_VALIDATED** | `ForensicParserEvidenceP0Tests` (SC-20261130-4F93E7B5), `RegionShuFwIdentityP0Tests` |
| `zt3Pro` | Ninebot ZT3 Pro | D / E | Enc2 Nordic Gen2 · **G3/x3 map** · Deep + Live | Bundled incomplete (`zt3Pro`) | **PARTIAL** | `ParserValidationZT3Tests` from field case reports; original export ZIPs **not** in repo; HW PENDING |
| `gt3` | Segway SuperScooter GT3 | D / E | Enc2 Nordic Gen2 · G3/x3 map · Deep + Live | **None** (`documentedOnly`) | **CODE_IMPLEMENTED** | BleModelHint / profile flags; no dedicated fixture pack |
| `maxG2` | Ninebot Max G2 | D / E | Enc2 Nordic Gen2 · **G2 CTRL map** · Deep + Live | Shared `maxG30Family` (incomplete) | **FIXTURE_VALIDATED** | `ShuDeepReadoutTests` G2 layout + live field IDs |
| `maxG30` | Ninebot Max G30 | D / E | Proto2 preferred · Enc2 fallback · Legacy/DIS | Shared `maxG30Family` | **CODE_IMPLEMENTED** | Profile + DiagnosticMap path; fewer family-specific fixtures |
| `ninebotF` | Ninebot F2 / F-Serie | D / E | Proto2 preferred · Enc2 fallback | None | **CODE_IMPLEMENTED** | Profile / Enc2 path |
| `ninebotE` | Ninebot E-Serie | D / E | Proto2 preferred · Enc2 fallback | None | **CODE_IMPLEMENTED** | Profile / Enc2 path |
| `ninebotD` | Ninebot D-Serie | D / E | Enc2 Nordic Gen2 · **D CTRL map** · Deep + Live | None | **FIXTURE_VALIDATED** | `ShuDeepReadoutTests` D layout |
| `xiaomiClassic` | Xiaomi M365 / Pro 2 / Essential | D / E | Klartext **55 AA** ESC/BLE/BMS · Live | None | **CODE_IMPLEMENTED** | `XiaomiDiagnosticMap`; HW PENDING |
| `xiaomiRecent` | Xiaomi Scooter 3 / 4 (+ 5/6 when AA) | D / E | 55 AA like classic when present; **55 AB / Elliptic fail-closed** | None | **PARTIAL** | Capability `xiaomi55AA=partial`; FAQ matches encryption limit |

### Capability honesty (registry)

- `batterySohReported` → **unsupported** for all (no invented SoH).
- `configReadOnly` → partial where Enc2/Xiaomi classic; **never** implies writes (`configCapabilityImpliesWrite == false`).
- Live speed/battery: **supported** on maxG3 / F3 / GT3 / ZT3 / Xiaomi classic; **partial** elsewhere.
- Forensic dual-source: **supported** on G3-map families; partial on other Enc2 / Xiaomi classic.

---

## 2. Extended recognition (not `ScooterFamily`)

Sources: `ExtendedScooterModelHint`, `NaveeProtocol`, FAQ, universal detection — **no new models added in freeze**.

| Brand / hint | Code surface | Native dump | Status |
|--------------|--------------|-------------|--------|
| Xiaomi Electric Scooter 6 (`xiaomi.scooter.6`) | Name hint → Xiaomi 6 / Xiaomi E-Scooter | Via `xiaomiRecent` only if 55 AA; else encrypted | **IDENTIFIED_ONLY** (name) / **PARTIAL** if AA path |
| Navee (N65, XT5, UT5, ST3, …) | `ExtendedScooterModelHint` + `NaveeProtocol` read-frame codec | Live dump **not** productized / not freigegeben | **IDENTIFIED_ONLY** |
| SoFlow (SO4, SO ONE, …) | Name recognition only | None | **IDENTIFIED_ONLY** |
| KuKirin / Kugoo (G2/G3/G4/Master) | Name recognition only | None | **IDENTIFIED_ONLY** |
| Bosch Pedelec / eBike (feature flag) | GATT Device Information / GAP read | No proprietary Smart System dump | **IDENTIFIED_ONLY** (GATT) / FAQ honest |

FAQ „Fahrzeuge → Unterstützte Fahrzeugtypen“ lists **only** `ScooterFamily` / `ScooterProfile` (tests assert Navee/SoFlow absent there). Correct.

---

## 3. FAQ support claims vs code

| Claim (FAQ) | Code | Gate |
|-------------|------|------|
| Fahrzeuge list = real catalog only | `FAQCatalog.fahrzeuge` driven by `ScooterFamily.groupedByManufacturer` | **ALIGNED** |
| Read-only; no flash/tune/region write; Identify beep exception | `BleWriteGate` / write-disable regressions | **ALIGNED** |
| Max G3 / F3 / GT3 Enc2 + G3/x3 map | `usesG3RegisterMap` | **ALIGNED** |
| ZT3 grouped with „Registerkarte ähnlich G30/Legacy“ (`auslesen` / `tiefe`) | Code: ZT3 **`usesG3RegisterMap`** + Nordic Gen2; FAQ bullet corrected on RC (G3/x3, not G30/Legacy) | **ALIGNED** (fixed) |
| Max G2 / G30 / F / E / D Enc2; catalog ggf. eingeschränkt | Matches maps + catalog presence | **ALIGNED** (coarse) |
| Xiaomi classic 55 AA; 3/4/5/6 often 55 AB limited | Matches fail-closed encrypted path | **ALIGNED** |
| Navee codec + dump not freigegeben; SoFlow recognition | Matches | **ALIGNED** |
| Livedaten after Enc2 dump (speed/batt/…) | LiveTelemetry strong on G3-map / Xiaomi classic; **partial** on G2/D/legacy | **PARTIAL** (FAQ over-generalizes DarknessBot parity) |
| Stock FW catalog local + optional online | `StockFirmwareCatalog` + `StockFirmwareCatalogRemote` additive | **ALIGNED** |
| Firmware ZIP / SHU params = file hints | Firmware ZIP inspector + forensic hub | **ALIGNED** |
| Not a chip lab | Completeness + Dual-Source policy | **ALIGNED** |

**FAQ_SUPPORT_CLAIMS_ALIGNED=partial** — fix candidate (post-freeze or owner-approved): rewrite `tiefe` ZT3 bullet to match `ScooterFamily.zt3Pro.supportNote` (G3/x3 + Nordic Enc2). No code change in this freeze doc-only pass.

---

## 4. Integrity claims tied to vehicle diagnostics

| Claim | Honesty |
|-------|---------|
| SN recognition / prior investigation autofill | SN-based (`ResultIntegrity`); not model-name alone |
| Region from SN ≠ active region register | `REGION_SHU` docs: active region register not verified |
| `notInCatalog` ≠ Custom | Analyzer / EvidenceEngine |
| Pack `integrity-manifest.json` | Seals history pack files; does not prove scooter OEM purity |
| Dual-Source file↔live | Correlator; imported file never equals installed |
| Overall TF hardware proof | **Absent** — do not claim HARDWARE_VALIDATED for any family |

---

## 5. Counts (freeze snapshot)

| Bucket | Count |
|--------|-------|
| `ScooterFamily` cases | 11 |
| `ScooterProfile` cases | 23 |
| FIXTURE_VALIDATED | 4 (`maxG3`, `ninebotF3`, `maxG2`, `ninebotD`) |
| CODE_IMPLEMENTED | 4 (`gt3`, `maxG30`, `ninebotF`, `ninebotE`) + `xiaomiClassic` |
| PARTIAL | 2 (`zt3Pro`, `xiaomiRecent`) |
| IDENTIFIED_ONLY (extended) | KuKirin, Navee, SoFlow, Bosch GATT, Xiaomi-6 name path |
| HARDWARE_VALIDATED | **0** |

---

## Gate block (§17)

```
VEHICLE_FAMILY_CATALOG_FROM_CODE=true
SCOOTER_FAMILY_COUNT=11
SCOOTER_PROFILE_COUNT=23
HARDWARE_VALIDATED=false
FIXTURE_VALIDATED_FAMILIES=maxG3,ninebotF3,maxG2,ninebotD
PARTIAL_FAMILIES=zt3Pro,xiaomiRecent
IDENTIFIED_ONLY_EXTENDED=true
NO_INVENTED_MODELS=true
NO_NEW_FIRMWARE_METHODS=true
FAQ_SUPPORT_CLAIMS_ALIGNED=partial
FAQ_ZT3_MAP_WORDING_MISMATCH=true
FAQ_FAHRZEUGE_CATALOG_ALIGNED=true
ARTIFACT_INTEGRITY_CLAIMS_HONEST=true
IPHONE_DEVICE_VERIFIED=blocked
```
