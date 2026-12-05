# ScooterCheck — TestFlight Readiness & RC Plan (§32 coordination)

**Date:** 2026-12-05 (Europe/Berlin)  
**RC branch:** `cursor/testflight-readiness-rc-b100`  
**Tip at write:** `eaef93421c1c1f501ea7c95cc37d357eb92a0597`  
**Bootstrap:** PR #153 design-completion @ `6ca8a8b`  
**RC PR:** [#154](https://github.com/basti9010/scootercheck/pull/154)  
**Policy:** [`FORENSIC_FIRST_POLICY.md`](../FORENSIC_FIRST_POLICY.md) · **FEATURE FREEZE**

---

## 1. Mission

Honest **Internal TestFlight release-candidate ledger** — not feature expansion, not App Store submission, not merge to `main`.

| Artifact | § | Path |
|----------|---|------|
| RC Manifest | 31 | [`SCOOTERCHECK_RC_MANIFEST.json`](SCOOTERCHECK_RC_MANIFEST.json) |
| Quality gates | 32 | [`SCOOTERCHECK_TESTFLIGHT_QUALITY_GATES.json`](SCOOTERCHECK_TESTFLIGHT_QUALITY_GATES.json) |
| Blockers | — | [`SCOOTERCHECK_RELEASE_BLOCKERS.md`](SCOOTERCHECK_RELEASE_BLOCKERS.md) |
| Dependency facts | — | [`SCOOTERCHECK_PR_DEPENDENCY_GRAPH.json`](SCOOTERCHECK_PR_DEPENDENCY_GRAPH.json) *(owned elsewhere; referenced only)* |

---

## 2. Coordination map

| Agent | Deliverable | Must not |
|-------|-------------|---------|
| project-manager | §31 manifest · §32 gates · blockers · this plan | Edit specialist TF reports; merge/publish |
| dependency auditor | PR graph + audit | Rewrite stack tips |
| bluetooth-specialist | `SCOOTERCHECK_TF_BLE_SECURITY.md` | Vehicle writes |
| ios-developer | Build inventory · versioning · Codemagic build-only | Marketing bump; TF upload |
| firmware-analyst | §14 backend · §17 vehicle catalog | Prod jobs / Hetzner |
| forensic-expert | §15–16 · §19–20 · §33 testplan | Invent evidence |
| ui-ux-designer | §21–23 UI stability (critical fix only) | Cosmetic redesign |
| qa-security | §18 / §24–26 secrets · auth · Codemagic risk | Trigger publish |

---

## 3. Feature freeze rules

1. **No feature bloat** — Forensic First five-criteria gate still binds.  
2. **No merge to `main`.**  
3. **No TestFlight / ASC upload** and **no Codemagic `testflight` start** from agents.  
4. **Proof CI** = build-only (`ios-release-build-only.yml` / Codemagic `ios-build-only`).  
5. Critical usability + honesty fixes that unblock Internal TF are allowed; document in blockers.  
6. PENDING vehicle art + Batterie IN_REVIEW stay non-blocking and non-invented.

---

## 4. Version / publish path

| Field | Value |
|-------|-------|
| Marketing | **1.0.0** (pbxproj + Fastfile) |
| Bundle | `com.scootercheck.app` |
| Build # | ASC **latest + 1** via Codemagic `agvtool` / Fastlane — **never invent** |
| Signing | **NOT_VERIFIED** in agent environment |
| Xcode pin (Codemagic) | **26** (ASC SDK floor) |

---

## 5. Gate snapshot (at write)

| Status | Count |
|--------|------:|
| PASS | 59 |
| PARTIAL | 20 |
| BLOCKED | 3 |
| NOT_RUN | 4 |
| NOT_VERIFIED | 6 |
| PENDING_OWNER_APPROVAL | 1 |
| FAIL | 0 |
| **TOTAL** | **93** |

**Draft recommendation:** `CONDITIONAL_READY`

Promote toward owner publish only when tip CI is green, Freigabe is explicit, signing/Match is confirmed by owner/ops, and P1 device/live-auth items are completed or waived.

---

## 6. Owner sequence (after Freigabe)

1. Confirm tip SHA + green build-only CI.  
2. Confirm live `/health` auth flags if Serverdiagnose will be trusted.  
3. Start **one** publish path only (`testflight.yml` **or** Codemagic `testflight`).  
4. Let CI compute build number from ASC latest+1.  
5. Install Internal Testing build; execute [`SCOOTERCHECK_INTERNAL_TESTFLIGHT_TESTPLAN.md`](SCOOTERCHECK_INTERNAL_TESTFLIGHT_TESTPLAN.md) Groups A–F.  
6. Set `IPHONE_DEVICE_VERIFIED=true` only if A–F pass.  
7. Merge / App Store / prod deploy remain **separate** later Freigaben.

---

## 7. Explicit non-goals

- App Store customer release  
- Production Hetzner deploy  
- Photoreal vehicle asset shipping  
- Batterie final design invention  
- Universal companion / tuning features  
- Rewriting specialist reports or dependency graph facts  

---

*Plan only — does not grant release approval.*
