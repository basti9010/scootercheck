# ScooterCheck 5.0 — Design Token Delta (`Theme.swift`)

**Role:** UI/UX Designer  
**Status:** Spec only — **do not** apply in this PR; Swift remains unchanged.  
**Baseline:** committed `ios/ScooterCheck/ScooterCheck/Theme.swift`  
**Target:** `design/ui-5.0/design-tokens.json` (schema 2.0, APPROVED)  
**Visual primary ref:** `design/ui-5.0/screens/settings-admin-final.jpg`  
**Related:** `ScootDesign.swift` consumers (`Wordmark`, `PageTitle`/`SectionHeader` via Theme, `scootCard`)

## Verdict

Five mandatory Theme edits close the settings/admin hierarchy gap: **wordmark 24**, **pageTitle 18 medium**, **section/menu 15**, **card `#1D232A`**, **no glow**. Supporting color/type aliases follow below for a full UI 5.0 reconcile.

---

## P0 — Exact `Theme.swift` edits (must ship)

### 1. Wordmark → 24 semibold

```swift
// BEFORE
static var brandWordmark: Font { scaled(22, weight: .semibold) }

// AFTER
static var brandWordmark: Font { scaled(24, weight: .semibold) }
```

Consumed by `Wordmark` / `FloatingAppBrandWordmark` in `ScootDesign.swift`.

### 2. Page title → 18 medium

```swift
// BEFORE
static var pageTitle: Font { scaled(21, weight: .semibold) }

// AFTER
static var pageTitle: Font { scaled(18, weight: .medium) }
```

Matches settings/admin page titles (“Einstellungen”, “Administration”) in the mockup. Weight change **semibold → medium** is required, not size alone.

### 3. Section + menu → 15

```swift
// BEFORE
static var sectionTitle: Font { scaled(16, weight: .semibold) }
static var cardTitle: Font { scaled(15, weight: .medium) }

// AFTER
static var sectionTitle: Font { scaled(15, weight: .semibold) }
static var cardTitle: Font { scaled(15, weight: .medium) } // = design-tokens `menuItem`
```

| Token JSON | Theme mapping | Size | Weight |
| --- | --- | --- | --- |
| `sectionTitle` | `Theme.sectionTitle` | 16 → **15** | semibold (unchanged) |
| `menuItem` | `Theme.cardTitle` (existing name; no new symbol required) | **15** | medium (already correct) |

Optional alias for clarity (non-breaking):

```swift
static var menuItem: Font { cardTitle }
```

### 4. Card surface → `#1D232A`

```swift
// BEFORE (≈ #1D232A via rounded floats, undocumented)
static let card = Color(red: 0.115, green: 0.138, blue: 0.165)

// AFTER (exact hex; matches design-tokens + mockup cards)
static let card = Color(red: 29/255, green: 35/255, blue: 42/255) // #1D232A
```

Also mirror in `Theme.UI.card`:

```swift
// BEFORE
static let card = UIColor(red: 0.115, green: 0.138, blue: 0.165, alpha: 1)

// AFTER
static let card = UIColor(red: 29/255, green: 35/255, blue: 42/255, alpha: 1) // #1D232A
```

Visual delta is tiny; document the hex so implementers stop re-deriving floats.

### 5. No glow — Theme policy + consumers

`Theme.swift` currently has **no** effects enum. Add:

```swift
enum Effects {
    /// UI 5.0: matte surfaces only — no outer glow / neon / chrome bloom.
    static let glowEnabled: Bool = false
    static let neonEnabled: Bool = false
    static let gradientsEnabled: Bool = false
}
```

Cards already use flat `Theme.card` + hairline stroke (`scootCard`) — keep that; **do not** add `.shadow` / bloom modifiers to Theme chrome.

Out-of-Theme follow-ups (not Theme.swift, but required for “no glow” acceptance):

| Location | Current | Action |
| --- | --- | --- |
| `ScootDesign.StartHeroGraphic` | `Theme.accent.opacity(0.07)` + `.blur(radius: 28)` | Remove blur bloom when applying tokens |
| `ScootDesign.SonarRadarView` blip pass | soft glow ellipse under dots | Drop glow fill; keep solid blip only |

---

## P1 — Supporting Theme reconcile (same PR preferred)

Aligned with `design-tokens.json` v2; not in the five mockup headlines but needed for consistency.

### Typography

| Theme member | Before | After | JSON key |
| --- | --- | --- | --- |
| `body` | 14.5 regular | **14** regular | `body` |
| `secondary` | 13 regular | 13 regular (no change) | `description` |
| `caption` | 12.5 regular | **12** regular | `status` |
| `meta` | 11.5 regular | **11** medium | `tab` |
| `fieldValue` | 14.5 regular | **14** regular | follow `body` |

Optional new tokens (add only if call sites need them):

```swift
static var measurement: Font { scaled(17, weight: .medium) }
static var speedometer: Font { scaled(40, weight: .medium) }
```

### Color

| Theme member | Before | After |
| --- | --- | --- |
| `bg` | `#12171C` (0.071/0.090/0.110) | keep |
| `accent` | `#6BDBC2` | keep |
| `textPrimary` | ~white floats | `#F4F7FA` → `244/255, 247/255, 250/255` |
| `textSecondary` | 0.561/0.588/0.612 | `#8996A3` → `137/255, 150/255, 163/255` |
| `line` / `border` | `Color.white.opacity(0.09)` | prefer solid `#343D46` (`52/255, 61/255, 70/255`) **or** keep opacity line if hairlines regress — verify against mockup |
| `danger` | 0.95/0.42/0.40 | `#D97575` |
| `warn` | 0.98/0.78/0.28 | `#D9B66F` (JSON `warning`) |
| *(new)* `success` | — | `#81C995` |

Update matching `Theme.UI.*` UIColors in the same edit.

### Icon / spacing / radius

| Member | Before | After |
| --- | --- | --- |
| `Icon.standard` | 18 | **20** |
| `Icon.function` | 20 | keep (menu row icons in mockup) |
| `Space.page` / `xl` | 18 | keep |
| `Space.cardPadding` / `lg` | 12 | keep |
| `Radius.medium` (cards) | 12 | keep (`radius.card` = 12) |
| `Control.buttonMinHeight` | 44 | keep |

`icon.pageTitle: 0` in JSON means **no large title glyphs** beside page titles — enforce in headers (`FindSubpageHeader` / settings), not a Theme CGFloat.

---

## Explicit non-goals for Theme edit

- Do not invent purple/cream/broadsheet palettes.
- Do not raise wordmark above 24 or pageTitle above 18.
- Do not reintroduce card outer shadows or accent glow on list chrome.
- Do not change drawer motion / `Chrome.headerHeight` in this token pass unless a nav module PR owns it.

---

## Apply checklist (implementer)

1. Edit only the Theme members listed above (P0 first).  
2. Build; fix compile if `Theme.UI` mirrors diverge.  
3. Spot-check: Settings + Admin vs `settings-admin-final.jpg` (wordmark, title weight, row type, matte cards).  
4. Confirm no new `.shadow` / blur bloom on cards.  
5. Leave `design-tokens.json` as source of truth; refresh any stale docs that still say wordmark 22 / pageTitle 21.

## Sources

- `design/ui-5.0/DESIGN_MASTER_SPEC.md`
- `design/ui-5.0/design-tokens.json`
- `design/ui-5.0/screens/settings-admin-final.jpg` + `screens/README.md`
- `design/ui-5.0/00-design-system/specification.md` (APPROVED: no neon/glow)
- `design/ui-5.0/ACCEPTANCE.md` (wordmark 24 / page title 18)
- `ios/ScooterCheck/ScooterCheck/Theme.swift` (baseline)
- `ios/ScooterCheck/ScooterCheck/ScootDesign.swift` (Wordmark + residual glow)
