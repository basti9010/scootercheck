# ScooterCheck – freigegebene Designspezifikation

Stand 04.12.2026 · Basis PR #151, 7da08e8f2cf6df16e836f256f7252d839a53b8f7.
Freigabe der visuellen Richtung aus dem Chat; keine technische Abnahme. Keine Versionsnummer im sichtbaren Logo. Die jüngste Referenz Einstellungen/Administration hat Vorrang vor allen älteren Mockups. Die Spezifikationen und Tokens haben Vorrang vor Bildfehlern. Alle Mockup-Daten sind fiktiv, keine Aussage über reale Fahrzeuge oder unterstützte Modelle.

## Umsetzung
Native SwiftUI, bestehende Theme-/Designkomponenten erweitern, keine zweite Designbibliothek. Ein zentraler Header, gemeinsame Listen-/Kartenkomponenten, einheitliche Tab-Bar. Keine großen Titelicons, keine leuchtenden Ränder, Verläufe oder Unterbodenbeleuchtung. SF Pro mit Dynamic Type; 44 pt Mindestbedienfläche, lange Texte umbrechen, Safe Areas einhalten. Maximal zwei reguläre Messwertkarten nebeneinander; bei großer Schrift einspaltig. Keine nicht freigegebenen Layoutänderungen.

## Modulübersicht
- [Designsystem](00-design-system/specification.md) — APPROVED
- [Startseite und FAQ](01-home/specification.md) — APPROVED
- [Navigation](02-navigation/specification.md) — APPROVED
- [Live](03-live-dashboard/specification.md) — APPROVED
- [Gerät](04-device/specification.md) — APPROVED
- [Batterie](05-battery/specification.md) — IN_REVIEW
- [Daten und Fahrten](06-telemetry/specification.md) — APPROVED
- [Analyse und Firmware-Labor](07-forensics/specification.md) — APPROVED
- [Details](08-expert/specification.md) — APPROVED
- [Finden](09-discovery/specification.md) — APPROVED
- [Akten](10-history/specification.md) — APPROVED
- [Einstellungen und Administration](11-settings/specification.md) — APPROVED

## Grenzen
Bestehende technische Funktionen und sichere Read-only-Architektur erhalten. Keine Schutzumgehung, Fahrzeugmanipulation, unbefugte Datenerfassung oder freie Schreiboperationen. Keine neue Modellunterstützung aus Mockups ableiten. Keine Merge-, Deploy- oder TestFlight-Freigabe. Fehlende Fahrzeugbilder sind ausdrücklich ausstehend; vorhandenes generisches Fallback nutzen. Siehe vehicle-assets.json, screens/README.md und ACCEPTANCE.md.

