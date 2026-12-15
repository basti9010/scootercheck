# Auth API — Client Force-Update

`GET /client/update?version=&build=` muss auf dem Auth-Host laufen, bevor ein iOS-Build
mit `AppUpdateGateView` installiert wird. Sonst blockiert der Start-Gate (Prüfung fehlgeschlagen).

## Deploy (Hetzner Auth, nicht Firmware-CD)

```bash
# Auf dem Build-Host / lokal mit Deploy-Key:
rsync -a --delete \
  backend/app/ backend/requirements.txt backend/deploy/scootercheck-auth.service \
  deploy@HOST:/opt/scootercheck/
ssh deploy@HOST 'sudo systemctl restart scootercheck-auth'
curl -sS 'https://api.tuningscanner.de/scootercheck/client/update?version=1.0.0&build=1'
```

Default-Policy: `latest_build=0` → kein Pflicht-Update, Prüfung aber erfolgreich.

Nach jedem TestFlight-Upload unter Administration → **App-Update** den
`latest_build` (und ggf. `minimum_build`) auf die neue Build-Nummer setzen.
