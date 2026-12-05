# ScooterCheck — FORENSIC FIRST POLICY

**Status:** BINDING  
**Effective:** 2026-12-05 (Europe/Berlin)  
**Scope:** All product, design, firmware, BLE, and investigation work

---

## Mission

ScooterCheck is **not** a universal e-scooter app and **not** a tuning application.

The primary and overriding development goal is:

1. **Technical detection** of e-scooter manipulations  
2. **Robust evidence** that withstands scrutiny  
3. **Traceable documentation** of findings for investigators

Everything else is secondary. Compact · professional · investigation-specialized.

---

## Hard prohibitions

| Forbidden | Why |
|-----------|-----|
| Vehicle manipulation (write/tune/flash/unlock) | Out of mission; safety & legal risk |
| Circumventing protection mechanisms | Not investigation; enables abuse |
| Activation / pairing “how-to” for illicit use | Feature bloat + misuse |
| Fabricated or speculative evidence presented as fact | Destroys evidentiary value |
| Features without clear investigation utility | Complexity without proof value |

All investigation methods must remain:

- **Read-only** (authorized BLE/firmware inspection only)  
- **Authorized** (operator identity / access gates where required)  
- **Traceable** (raw → derived → report lineage)  
- **Evidence-based** (source cited; gaps labeled as gaps)

`BleWriteGate` default-deny and related safety locks are non-negotiable.

---

## Pre-implementation gate (mandatory)

Before implementing any new function, answer **all five** questions in writing (PR description, design note, or agent task brief). If any answer is weak or “none”, **do not implement**.

| # | Criterion | Pass when… |
|---|-----------|------------|
| 1 | **Manipulationserkennung** | Concrete contribution to detecting technical deviation from stock / expected state |
| 2 | **Nachweisführung** | Improves capture, correlation, integrity, or presentation of evidence |
| 3 | **Aussagekraft der Daten** | Underlying signals are understood; uncertainty/DQ is surfaced; missing ≠ invented |
| 4 | **False-positive prevention** | Reduces wrong suspicion (sanity bounds, dual-source, honesty labels) |
| 5 | **Nutzen vs. Komplexität** | Investigation value clearly outweighs UI/code/maintenance cost |

**Rule:** Functions without nachvollziehbaren Untersuchungsnutzen are not implemented.

**Slogan:** FORENSIC FIRST. NO FEATURE BLOAT.

---

## Decision outcomes

| Outcome | Meaning |
|---------|---------|
| **SHIP** | Passes all five; advances detection, proof, or documentation |
| **DEFER** | Useful later only after a higher-value forensic gap is closed |
| **REJECT** | Convenience, lifestyle, tuning-adjacent, cosmetic-only, or ungrounded “universal” scope |

UI polish is allowed **only** when it serves investigation clarity (readability of evidence, honest empty/missing states, prosecutor-facing structure) — not for app-store “universal scooter companion” ambition.

---

## Relationship to UI 5.0 / Vehicle Intelligence

- Design chrome and navigation may improve investigation workflows.  
- They must **not** expand ScooterCheck into a general vehicle companion, consumer dashboard, or tuning surface.  
- Live metrics, catalogs, and asset art ship only where they support identification, readout honesty, or report quality — never as decorative feature surface.  
- Owner visual acceptance does not override this policy.

---

## Agent & review obligation

Every specialist agent (project-manager, ios-developer, ui-ux-designer, bluetooth-specialist, firmware-analyst, forensic-expert, qa-security) must:

1. Cite this policy when proposing scope  
2. Apply the five-criteria gate before code or design expansion  
3. Flag any stacked work that fails the gate (REJECT / DEFER) in the PR or quality ledger

Primary owner of policy integrity reviews: **forensic-expert** + **qa-security**.

---

## Template (copy into PR / task)

```text
FORENSIC FIRST GATE
1. Manipulationserkennung: …
2. Nachweisführung: …
3. Aussagekraft: …
4. False-positive prevention: …
5. Nutzen vs. Komplexität: …
Decision: SHIP | DEFER | REJECT
```

---

*End of policy*
