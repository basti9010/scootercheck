# ScooterCheck Marketing Website

Source of truth for https://tuningscanner.de/scootercheck/

## Layout

```
website/
  index.html          # Landing + interactive demo
  wissen/index.html   # FAQ & Wissensbasis (deep content)
  assets/
    css/site.css      # Extracted from former monolith
    css/overhaul.css  # SEO/CTA/footer/a11y additions
    js/               # Demo, PDF runtime, pdf.worker (lazy path)
    img/              # WebP models, hero, favicons, OG cover
  scripts/            # (repo) deploy helper under ../scripts/deploy-website.*
```

## Deploy

From repo root (Windows):

```powershell
.\scripts\deploy-website.ps1
```

Uses SSH key `~/.ssh/id_ed25519` as `root@api.tuningscanner.de` (write ACL on `/var/www/tuningscanner/scootercheck` is also granted to `scootercheck-deploy` after first deploy).

Does **not** touch TestFlight/ASC, Codemagic, or `/opt/scootercheck` API code.

## Notes

- App Store / TestFlight CTAs are **placeholders** until public links exist (`#app-store-placeholder`, `#testflight-placeholder`).
- nginx on tuningscanner.de already caches `.css|.js|.webp|…` for 1 day; HTML stays `no-cache`.
- Historical nginx snippet on `api.tuningscanner.de` proxies `/scootercheck/` to the API — marketing is served only on `tuningscanner.de` static root.
