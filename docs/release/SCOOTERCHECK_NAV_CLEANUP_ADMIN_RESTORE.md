# Navigation Cleanup & Admin Access Restoration

**Branch:** `cursor/nav-cleanup-admin-restore-b100`  
**Base:** `cursor/core-diagnostics-refocus-b100`

## Changes

- Hamburger / Side-Drawer / Edge-Open-Menü entfernt
- Zentraler Header: Wordmark links (Scooter weiß, Check mint #6BDBC2), 24 pt semibold
- Bottom Navigation allein: Home | Prüfen | Akten | Mehr
- Tab-Selection leitet aus `screen` ab (`generalTab(for:)`) — aktiver Tab = angezeigte Seite
- Tab Mehr = `MehrHubView` (FAQ, Einstellungen, Administration bei `auth.isAdmin`)
- Admin-Sichtbarkeit: `role == admin` (case-insensitive Decode); `refreshMe()` beim Öffnen von Mehr
- Firmware-Admin-Module weiter feature-gated

## Nicht geändert

- Lesende Fahrzeugdiagnostik
- Server-Autorisierung für Admin-APIs
- Native Back-Gesten in NavigationStacks
