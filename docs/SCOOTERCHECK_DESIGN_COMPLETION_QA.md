# ScooterCheck — Design Completion QA & Security Gate

**Role:** qa-security  
**Worktree:** `/tmp/scootercheck-5-uvi`  
**Branch:** `cursor/design-completion-visual-validation-b100`  
**Base plan:** `docs/SCOOTERCHECK_DESIGN_COMPLETION_PLAN.md`  
**Hard rule:** Never approve enabling vehicle manipulation / flash / unlock / limit-change BLE writes.  
**Release lock:** No merge / deploy / TestFlight without owner approval.

---

## Verdict (this gate)

| Gate | Result |
|------|--------|
| DesignReferenceManifestTests in pbxproj | **PASS** (already correctly wired; no repair needed) |
| ImageRenderer visual snapshot suite | **PRESENT** (`DesignVisualSnapshotTests`) |
| CI workflow `ios-ui-visual-validation.yml` | **PRESENT** (branch + `workflow_dispatch`) |
| Artifact docs `artifacts/ui-visual-validation/` | **PRESENT** |
| BleWriteGate untouched / default-deny | **PASS** |
| XCUIApplication full-app screenshots | **NOT_RUN** |
| Merge / deploy / TestFlight | **NOT requested / NOT done** |

---

## 1. DesignReferenceManifestTests (pbxproj)

Verified on HEAD before visual-validation commit:

| Wiring | Status |
|--------|--------|
| `PBXBuildFile` `9271462DABA349F2B3621CEA` | Present |
| `PBXFileReference` `9CD0D7AC11EA41F283C101AC` | Present |
| Group `ScooterCheckTests` child | Present |
| `PBXSourcesBuildPhase` (ScooterCheckTests) | Present |
| On-disk `ScooterCheckTests/DesignReferenceManifestTests.swift` | Present |

**No pbxproj repair required** for the manifest suite. D1 SHA checks remain in ScooterCheckTests.

---

## 2. Screenshot path chosen

**Chosen:** SwiftUI **`ImageRenderer`** snapshots inside **`ScooterCheckTests`**  
→ `ios/ScooterCheck/ScooterCheckTests/DesignVisualSnapshotTests.swift`

**Not chosen:** `ios/ScooterCheck/ScooterCheckUITests` XCUIApplication target  
**Reason:** Adding a new UITest native target + scheme wiring to `project.pbxproj` was judged too risky for this gate; ImageRenderer covers the required chrome surfaces without a second product type.

### What the PNGs are

- **SIMULATOR-RENDERED view snapshots** via `ImageRenderer` (scale 2, logical width 390).
- **Not** `XCUIApplication` full-app screenshots.
- Surfaces: Wordmark, Home header, Settings chrome, AdaptiveTabBar labels (`GeneralTab` incl. Mehr → `line.3.horizontal`), FAQ collapsed categories.

### Matrix gaps (explicit)

| Item | Status |
|------|--------|
| ImageRenderer key chrome | RUN (workflow) |
| XCUIApplication full-app | **NOT_RUN** |
| ScooterCheckUITests target | **NOT_RUN** |
| Device pixel acceptance vs `design/ui-5.0/screens` | **NOT_RUN** |
| TestFlight visual | **NOT_RUN** |

Artifact name: **`ui-visual-validation`**. Layout + `screenshot-manifest` schema: `artifacts/ui-visual-validation/README.md`.

---

## 3. CI workflow

`.github/workflows/ios-ui-visual-validation.yml`

- Triggers: push/PR on `cursor/design-completion-visual-validation-b100`, plus `workflow_dispatch`
- Runner: `macos-15`
- Xcode selection: copy pattern from `ios-unit-tests.yml` (prefer 26.x / 16.x with simulator destinations)
- Actions: `build-for-testing` + `test-without-building` for scheme `ScooterCheck` (full **ScooterCheckTests**, including manifest + ImageRenderer suite)
- Snapshot dir: `SIMCTL_CHILD_UI_VISUAL_SNAPSHOT_DIR` → `artifacts/ui-visual-validation/`
- Uploads Actions artifact **`ui-visual-validation`**

---

## 4. Security — BleWriteGate

**Grep / hash check (qa-security):**

| Check | Evidence |
|-------|----------|
| File | `ios/ScooterCheck/ScooterCheck/Ninebot/BleWriteGate.swift` |
| SHA-256 | `39d7140145facd3b1cf0fc27f45d7f07ebf4ec9f8e476c7a97e279b9072772e6` |
| Diff vs HEAD tree | **0 bytes** (unchanged this gate) |
| `allowVehicleManipulation` | hardcoded `false` |
| Deny | `.vehicleManipulation`, `.unknown` |
| Allowlist | `{enc2Auth, identifyFind, capabilityAlert, capabilityNordicLed}` only |
| Tests still present | `BleWriteGateTests`, `WriteDisableRegressionTests` |

**Security note:** Design-completion visual validation (manifest SHA tests, ImageRenderer chrome PNGs, workflow/docs) must **not** expand `BleWritePurpose`, weaken default-deny, or add unlock / flash / limit-change write UI. This QA gate does **not** authorize any BLE write-policy change.

Visual/docs agents must keep treating `BleWriteGate` / `BleClient` write paths as **out of scope**.

---

## 5. Ownership reminder

| Agent | Owns | Must not touch |
|-------|------|----------------|
| qa-security | Manifest test wiring, screenshot workflow, gate evidence, BleWriteGate verification | Inventing UI layouts |
| ui-ux-designer | Deviations / visual comparison | BleWriteGate / BLE client |
| ios-developer | Chrome implementation | Expanding write allowlist |

---

## 6. Follow-ups (owner)

1. Run `ios-ui-visual-validation` via `workflow_dispatch` or push; download artifact `ui-visual-validation`.
2. Human/pixel acceptance vs `design/ui-5.0/ACCEPTANCE.md` remains open (**NOT_RUN** here).
3. Optional later: dedicated `ScooterCheckUITests` + XCUIApplication matrix (separate PR; not this gate).
