# ScooterCheck — GHA Final Signing / Firmware Confirm (FEATURE FREEZE)

**Role:** firmware-analyst · GitHub Final Signing confirmation only  
**Branch:** `cursor/testflight-readiness-rc-b100`  
**Product pin:** `a4b33825988f553f01ffc24da8acb9d3d0a42ff2` (`a4b3382`)  
**Parent tip at confirm:** `271fce7ce012b15fb4069c6d22ea0bf1cb18cdcf`  
**Date:** 2026-12-05T07:55:35Z  
**Exclusive deliverable:** this file only — **no product code changes**  
**Mode:** FEATURE FREEZE — no Hetzner, no production firmware jobs

---

## Verdict

```text
FIRMWARE_ANALYSIS_PRODUCT=UNCHANGED
BACKEND_CLIENT_PRODUCT=UNCHANGED
HETZNER_DEPLOY=NOT_PERFORMED
PRODUCTION_FIRMWARE_JOBS=NOT_RUN
```

**UNCHANGED** since product pin `a4b3382`: no firmware-analysis server changes, no iOS firmware/backend-client product changes.

---

## Evidence

| Check | Result |
|-------|--------|
| `git merge-base --is-ancestor a4b3382 HEAD` | **true** |
| `git diff --quiet a4b3382 HEAD -- server/` | **exit 0** |
| `git diff --quiet a4b3382 HEAD -- server/firmware-analysis/ ios/.../FirmwareForensics/` | **exit 0** |
| Diff on `server/firmware-analysis/` | **empty** |
| Diff on `ios/.../FirmwareForensics/` | **empty** |
| Diff on Swift product under `ios/ScooterCheck/ScooterCheck/` | **empty** |

### Core blob identity (pin blob == tip blob)

| Path | Blob (12) |
|------|-----------|
| `FirmwareForensics/FirmwareServerAnalysisClient.swift` | `74df1026ad1c` |
| `FirmwareForensics/FirmwareLocalAnalysisPipeline.swift` | `4079be5b8ca0` |
| `FirmwareForensics/FirmwareForensicModels.swift` | `25938016df4a` |
| `server/firmware-analysis/app.py` | `dacf10bf5419` |
| `server/firmware-analysis/diagnostics_models.py` | `6f121713215c` |
| `server/firmware-analysis/combo_policy.py` | `a1087fb3e6fc` |

### Non-product delta after pin (allowed under freeze)

| Path | Scope |
|------|-------|
| `.github/workflows/ios-signed-preflight.yml` | GHA Match signed preflight (no upload) |
| `.github/workflows/testflight.yml` | disarm auto-push; manual `workflow_dispatch` only |
| `ios/ScooterCheck/fastlane/Fastfile` | Match readonly / `signed_preflight` lane |
| `codemagic.yaml` | peer Codemagic preflight (not used for GHA path) |
| `docs/release/*` | Final Signing / GHA confirms + gates |

No firmware methods, models, routes, client API surface, YARA/Ghidra assets, or Hetzner deploy in that delta.

---

## Explicit non-actions

- No Hetzner deploy / CD trigger.
- No production firmware job submit/poll.
- No changes to `FirmwareServerAnalysisClient` or `server/firmware-analysis/`.
- No new decrypt / analysis methods.
- No product edits in this pass (docs-only exclusive file).

---

## Notes

1. RC product pin remains `a4b3382`; post-pin tip commits are docs + allowed `.github` / `fastlane` infra only — **not** firmware analysis / backend client product.
2. Prior freeze assessment in `SCOOTERCHECK_TF_FIRMWARE_BACKEND.md` remains the API compatibility reference.
3. Apple signing / ASC upload remain out of scope for this confirm.
4. Sibling GHA confirms: `SCOOTERCHECK_GHA_FORENSIC_CONFIRM.md`, `SCOOTERCHECK_GHA_UI_CONFIRM.md`, `SCOOTERCHECK_GHA_BLE_CONFIRM.md`.

**Return: UNCHANGED**
