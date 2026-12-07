---
name: design-system-builder
description: Build or revise docs/design/SYSTEM.md for Ne Yesem and map it into App/Sources/Design (Theme.swift, Motion.swift) - contrast-checked light/dark colours, Dynamic Type roles, spacing/radius/elevation, motion tokens, SwiftUI component specs. Use in Phase 2 after DIRECTION.md exists, when a screen spec requests a token/component, when the critic flags inconsistency, or in Phase 3 to implement approved token changes.
---

# Design system builder (Ne Yesem, SwiftUI)

Owner: `design-system-architect`. For generic token layering (primitive → semantic → component)
read global skill `design-system` (`references/token-architecture.md`); ignore its CSS/Tailwind
and slide parts. For radius/shadow/optical details read `make-interfaces-feel-better`.

## 0. Inventory what exists (do not start from zero)
- `Theme.swift`: `Color.paper/card/well/ink/inkSoft/rule/tomato/tomatoDeep/onTomato/olive/amber/
  saffron/plum/shadowTint`, `Color(light:dark:)`, `RecipeCategory.tint/tintLight/gradient/emoji`,
  `Font.display(_:weight:)` (serif, size → TextStyle), `Font.rounded(_:weight:)`,
  `Font.eyebrow`, `Theme.cornerRadius 20 / tileRadius 12 / buttonRadius 16`,
  `Theme.tomatoGradient / sunriseGradient`, `paperBackground()`, `cardSurface(radius:)`,
  `softShadow(strength:)`, `PaperBackdrop`, `PrimaryButtonStyle`, `SecondaryButtonStyle`,
  `PressableCardStyle`.
- `Motion.swift`: `staggeredAppear(_:)`, `railScrollTransition()`, `shimmering(active:)`,
  `FoodHopAnimation`.
- Count usage before changing anything: `Grep "cardSurface\(" App/Sources --count`, same for
  gradients and `softShadow`. High card counts are a red flag for the anti-generic rules.

## 1. Colour
- Semantic names only in screen code. Each token: light hex, dark hex, role, allowed surfaces.
- Dark mode: warm dark (not #000), raise lightness of accents, re-check every pair.
- Contrast: compute, don't guess. Save the script output in SYSTEM.md:
```python
def L(h):
    c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    c=[x/12.92 if x<=0.03928 else ((x+0.055)/1.055)**2.4 for x in c]
    return 0.2126*c[0]+0.7152*c[1]+0.0722*c[2]
def ratio(a,b):
    a,b=sorted((L(a),L(b)),reverse=True); return (a+0.05)/(b+0.05)
print(round(ratio("2B1F19","FBF6EE"),2))
```
  Body text ≥ 4.5, large text (≥ 18pt regular / 14pt bold) and glyphs ≥ 3.0, in both modes,
  on paper, card and well. Category tints used as text must pass too.
- Gradient budget: name each allowed gradient and where; default is none.

## 2. Typography (Dynamic Type mapped)
| Role | TextStyle | Design | Weight | Use |
Map every role to a `Font.TextStyle` (largeTitle … caption2) so it scales; never `.system(size:)`
without `relativeTo:`. Max two designs (e.g. serif display + default text; rounded only for
numerals/timers if kept). Specify tabular numerals for quantities and timers
(`.monospacedDigit()`), line spacing for steps, and the AX-size behaviour (which roles wrap,
which layouts flip to vertical).

## 3. Space, radius, elevation
- Spacing scale (4pt base: 4, 8, 12, 16, 24, 32, 48) with named layout constants: screen margin
  (16 on SE, may grow on Pro Max), section gap, row padding.
- Radius scale with the concentric rule (inner = outer − padding); continuous corners.
- Elevation: 0 (default, hairline or none), 1 (floating controls), 2 (sheets/overlays are system).
  State when a card is allowed at all (interactive grouped content), and when content sits
  directly on paper (lists, editorial text, hero illustrations).

## 4. Motion tokens
Name each: `tap` (press feedback), `appear`, `state` (toggle/check), `celebrate` (cooked it,
added to pantry), `hero` (matched geometry into recipe detail). For each: spring/duration,
what property moves, Reduce Motion substitute. No infinite loops on reading screens.

## 5. Components
For each: anatomy (ASCII), sizes, states (default/pressed/disabled/loading/selected/error),
min hit area 44pt, VoiceOver label pattern, Swift name and file. Minimum set: primary/secondary/
tertiary buttons, list row (pantry item with freshness), recipe hero, recipe tile (with and
without illustration), match indicator ("7/9 elinde"), chip/filter, section header, empty
state, bottom action bar, timer display, paywall plan selector.

## 6. Mapping table + migration
`token | Swift symbol | file | status (keep/new/change/remove) | call sites`. For renames/
removals, list every call site (`Grep`) for the frontend-engineer.

## 7. Implementing (Phase 3 only, after owner approval)
Edit only `App/Sources/Design/*.swift`. Keep old symbols as deprecated aliases until call
sites migrate, so one push never breaks the build. Swift 5 mode, iOS 17; gate iOS 26 APIs.
Grep-verify every symbol, push, check `ios/ios-summary.log`.
