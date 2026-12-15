# Scooter thumbnail normalization

Reproducible pipeline for the 12 vehicle PNGs in `Assets.xcassets`.

```bash
# Dry metrics / quality gate on current assets
python3 tools/scooter_assets/normalize_scooter_thumbnails.py --audit-only --fail-on-quality

# Normalize in place (crop, scale, ground line, visibility lift, GT3 bar repair)
python3 tools/scooter_assets/normalize_scooter_thumbnails.py --write --fail-on-quality \
  --report docs/design/scooter-asset-normalization/normalize-report.json
```

Targets:

- Canvas 900×900, transparent
- ≈5 % safety margin (4–6 % band)
- Shared wheel ground line near bottom
- Shadow/midtone lift for `#12171C` / `#1D232A`
- No neon outlines / white borders / background squares
