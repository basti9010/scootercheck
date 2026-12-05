# Design Completion vs Forensic First — Audit

**Policy:** [`FORENSIC_FIRST_POLICY.md`](FORENSIC_FIRST_POLICY.md)  
**Branch:** `cursor/design-completion-visual-validation-b100`  
**Date:** 2026-12-05 (Europe/Berlin)

## Verdict

Design-completion work is **mostly aligned** when scoped as investigation chrome (honest missing data, compact density, evidence surfaces). It must **not** be read as a mandate to expand into a universal vehicle companion.

| Work item | Gate | Decision |
|-----------|------|----------|
| D1 Manifest integrity | Aussagekraft / Nachweisführung (design-ref chain) | **SHIP** |
| D2 Left wordmark / headers | Clarity of professional tool identity | **SHIP** (polish only) |
| D3 Home recents + investigations | Speeds return to open cases; catalog stays FAQ | **SHIP** |
| D3 Model catalog on Home | Lifestyle / discovery bloat | **REJECT** (kept out) |
| D4 Live speedometer + DQ (`—` not `0`) | False-positive prevention; readout honesty | **SHIP** |
| D5 Photoreal vehicle art (PENDING) | Identification aid only when approved; not décor | **DEFER** until owner asset approval |
| D6 Battery final UI (IN_REVIEW) | SoH/evidence unclear without design + data honesty | **DEFER** |
| D7 Settings real-function labels | Operator efficiency for investigation tools | **SHIP** when labels map to real forensic/admin actions |
| D8 Mehr icon | Nav clarity | **SHIP** |
| ImageRenderer / visual CI | Quality of investigation UI, not new product scope | **SHIP** (process) |
| XCUI full marketing screenshot matrix | Acceptance of chrome, not forensic capability | **DEFER** until owner needs visual sign-off |
| Any write / tune / unlock UI | Prohibited | **REJECT** |

## Binding for remaining stack work

1. No new modules unless they pass the five-criteria gate in the PR body.  
2. Pending vehicle art and Battery remain non-blocking and non-invented.  
3. Prefer hardening evidence honesty (DQ, dual-source, lineage) over new chrome.  
4. No merge / TestFlight without owner — and without this policy remaining intact.

---

*Audit only — does not grant release approval.*
