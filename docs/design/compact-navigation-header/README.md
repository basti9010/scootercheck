# Compact Navigation Header (ScooterCheck 5.1)

## Spec

- Chevron / action icons: **18 pt**, mint `#6BDBC2`
- No circular backgrounds, shadows, or heavy frames
- Invisible hit target **≥ 44 × 44 pt**
- Page title: **18 pt medium**, centered independently of side actions
- Header height: **46 pt** (band 44–48) without Safe Area
- Native iOS edge-swipe back retained (system back button, `.minimal`)

## Central API

| Component | Role |
|-----------|------|
| `ScootNavIconButton` | 18 pt mint icon + 44 hit |
| `ScootCompactNavHeader` | Centered title + leading/trailing |
| `scootCompactNavigationBar(_:)` | Inline nav for pushed screens |
| `ScootNavigationChrome.applyGlobalAppearance()` | UIKit bar: chevron, title font, no shadow |

`FindSubpageHeader` wraps `ScootCompactNavHeader`. Applied on Settings, FAQ, Privacy, Admin, Akten-Detail-Pushes, Fahrzeug-/Ergebnis-Unterseiten u. a.
