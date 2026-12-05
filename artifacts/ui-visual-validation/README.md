# UI Visual Validation — Artifact Layout

**Branch:** `cursor/design-completion-visual-validation-b100`  
**Workflow:** `.github/workflows/ios-ui-visual-validation.yml`  
**GitHub Actions artifact name:** `ui-visual-validation`

## Screenshot method (chosen)

**SwiftUI `ImageRenderer` view snapshots** inside `ScooterCheckTests`  
(`ios/ScooterCheck/ScooterCheckTests/DesignVisualSnapshotTests.swift`).

These are **simulator-rendered view snapshots**, not `XCUIApplication` full-app screenshots.
A dedicated `ScooterCheckUITests` target was **not** added — wiring a new UITest native target into
`project.pbxproj` was judged too risky for this design-completion gate.

| Matrix item | Status |
|-------------|--------|
| ImageRenderer key chrome (Home header, Settings chrome, AdaptiveTabBar, FAQ collapsed, Wordmark) | **RUN** (workflow) |
| `XCUIApplication` full-app screenshots | **NOT_RUN** |
| `ScooterCheckUITests` target | **NOT_RUN** |
| Device / pixel acceptance vs `design/ui-5.0/screens` | **NOT_RUN** |
| TestFlight visual | **NOT_RUN** |

## Expected layout

```text
ui-visual-validation/                    # artifact root (also checked in as stubs + README)
├── README.md                            # this file
├── METHOD.md                            # written by CI — method + NOT_RUN note
├── matrix-status.json                   # written by CI — RUN / NOT_RUN matrix
├── snapshots/
│   ├── screenshot-manifest.json         # written by DesignVisualSnapshotTests
│   ├── wordmark.png
│   ├── home-header.png
│   ├── settings-chrome.png
│   ├── adaptive-tab-bar.png
│   └── faq-collapsed.png
└── logs/                                # optional CI copies of xcodebuild logs
    ├── build-for-testing.log
    ├── test.log
    └── xcode-version.txt
```

CI sets `SIMCTL_CHILD_UI_VISUAL_SNAPSHOT_DIR` so the simulator test process writes PNGs into
`artifacts/ui-visual-validation/` under the workspace before `actions/upload-artifact`.

## `screenshot-manifest.json` schema

```json
{
  "schemaVersion": 1,
  "kind": "simulator-imagerenderer-view-snapshots",
  "note": "ImageRenderer snapshots are SIMULATOR-RENDERED view snapshots (not XCUIApplication full-app screenshots).",
  "outputDirectory": "<absolute path to snapshots/>",
  "screenshots": [
    {
      "id": "wordmark",
      "file": "wordmark.png",
      "width": 390,
      "height": 80,
      "scale": 2,
      "byteCount": 12345,
      "method": "SwiftUI.ImageRenderer",
      "kind": "simulator-view-snapshot"
    }
  ],
  "matrix": {
    "imagerenderer_key_chrome": "RUN",
    "xcuiapplication_full_app": "NOT_RUN",
    "device_pixel_acceptance": "NOT_RUN",
    "testflight_visual": "NOT_RUN"
  }
}
```

### Field notes

| Field | Meaning |
|-------|---------|
| `schemaVersion` | Manifest format version (`1`) |
| `kind` | Always `simulator-imagerenderer-view-snapshots` for this gate |
| `screenshots[].id` | Stable key (`wordmark`, `home-header`, `settings-chrome`, `adaptive-tab-bar`, `faq-collapsed`) |
| `screenshots[].file` | PNG basename under `snapshots/` |
| `screenshots[].width` / `height` | Logical points passed to `ImageRenderer` |
| `screenshots[].scale` | Render scale (CI uses `2`) |
| `screenshots[].method` | Always `SwiftUI.ImageRenderer` |
| `matrix.*` | Explicit **RUN** / **NOT_RUN** coverage flags — do not invent PASS for NOT_RUN rows |

## Security

This artifact path is visual-only. It must not change `BleWriteGate`, BLE write purposes, or unlock/flash/limit UI.
See `docs/SCOOTERCHECK_DESIGN_COMPLETION_QA.md`.
