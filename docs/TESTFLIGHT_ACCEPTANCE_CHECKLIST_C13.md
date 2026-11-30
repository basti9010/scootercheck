# iPhone / TestFlight Abnahmecheckliste — PR #140 RC (C13.1)

**Voraussetzung:** CI grün; optional Backend bereits mit Tip deployed.  
**Kein Upload ohne separate TestFlight-Freigabe.**

## Build

- [ ] Bundle `com.scootercheck.app`, Build-Nummer aktuell
- [ ] TestFlight-Build installiert
- [ ] Login mit Test-Admin und Test-User (keine Prod-Konten ändern)

## Navigation 4.0

- [ ] Zwei Primär-Hubs erreichbar
- [ ] E-Scooter-Analyse-Hub
- [ ] Gespeicherte Analysen
- [ ] E-Scooter finden
- [ ] Einstellungen (Privacy / Admin / Logout)
- [ ] Administration als Push (kein Modal-Sheet)
- [ ] Benutzerverwaltung (Admin)
- [ ] Einheitliches Designsystem (Theme)

## Serverdiagnose (Admin)

- [ ] Nur Admin: Status sichtbar
- [ ] Nicht-Admin: Zugriff verweigert
- [ ] „Vollständige Serverdiagnose starten“
- [ ] Progress + Polling
- [ ] Grün nur bei VERIFIED / Funktionsfähig
- [ ] Blau = Bereit; Gelb = nicht geprüft; Orange = eingeschränkt; Rot = Fehler; Grau = unerreichbar
- [ ] Veralteter Test (>24h) zeigt Stale-Hinweis
- [ ] Aufklappbare Details / Provenance ohne Secrets

## Fachlich (Regression)

- [ ] BLE Auslesen / Analyse unverändert nutzbar
- [ ] Prüfbericht Export
- [ ] Forensik-Flow nach Auslesen
- [ ] Keine Navigation-/Design-Regressionen

## Gerät

- [ ] iPhone physisch getestet
- [ ] Offline/401-Verhalten verständlich
- [ ] Kein Crash beim Selftest-Timeout
