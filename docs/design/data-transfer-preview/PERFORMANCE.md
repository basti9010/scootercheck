# ScooterDataTransferView — Visual / Performance Report

Date: 2026-12-05 (Europe/Berlin)

## Environment note
This Linux Cloud Agent host has **no Xcode / iOS Simulator**.
Artifacts below are **design-token-faithful layout previews** that reimplement the same
Canvas Bézier particle math and color tokens as `ScooterDataTransferView.swift`.
They are **not** Simulator screenshots. True Simulator captures require a macOS runner
(or local Xcode) after Freigabe for a TestFlight/dev build.

## Design tokens verified
- Background `#12171C`
- Phone display `#1D232A`
- Accent / stream `#6BDBC2`
- Primary text `#F4F7FA`
- Secondary `#93A1AE`
- Labels: Steuergeräte / Fahrzeugdaten / Batteriedaten
- Wordmark: Scooter (white) + Check (mint)
- No radar rings, neon, floor reflections, matrix background

## Animation rules (source)
- Scooter + phone static; only binary stream + progress bars animate
- `TimelineView` @ 1/60s; Reduce Motion + inactive `scenePhase` pause stream
- Progress from `BleClient.dumpProgressCurrent/Total` only — no fabricated values
- Shown only when `phase == .dumping && dumpProgressTotal != nil`
- BLE search uses `CompactBluetoothSearchIndicator` (no Sonar)

## Performance (Python reference of particle loop, N=90 frames)
- Avg frame render: 2.73 ms
- p95: 3.09 ms
- 60 FPS budget: 16.67 ms
- Headroom vs budget: 13.93 ms (reference host; iOS Canvas is GPU-backed)

## Artifacts
- `/opt/cursor/artifacts/data-transfer-demo/transfer-animation-still.png`
- `/opt/cursor/artifacts/data-transfer-demo/transfer-progress-mid.png`
- `/opt/cursor/artifacts/data-transfer-demo/compact-ble-search.png`
- `/opt/cursor/artifacts/data-transfer-demo/transfer-animation-demo.mp4`
