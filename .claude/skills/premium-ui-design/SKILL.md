---
name: premium-ui-design
description: Ne Yesem's concrete rules for making SwiftUI screens feel premium and distinctive instead of generic/template - composition, imagery, typography hierarchy, section variety, motion and micro-interactions, with the anti-generic rules. Use when writing screen specs (ui-ux-designer) or implementing/fixing screens (frontend-engineer), and whenever a screen "works but looks like every other AI-made app".
---

# Premium UI design (Ne Yesem, native iOS)

This skill is the project layer. For generic polish details (concentric radius, optical
alignment, hit areas, shadows vs borders) load global `make-interfaces-feel-better`; for
SwiftUI structure load `swiftui-patterns`; for iOS 26 glass load `liquid-glass-design` (system
bars/controls only, behind `#available(iOS 26, *)`). Do not load `taste` (music video).
`docs/design/DIRECTION.md` and `SYSTEM.md` override anything here.

## Anti-generic rules (each is checked by the critic)
1. **Not everything is a card.** Cards only for grouped interactive content that must read as one
   object. Lists sit on the paper with hairlines; editorial text sits on the paper; hero imagery
   is full-bleed or column-bleed. A screen with > 3 card-wrapped sections needs a reason in the spec.
   Never nest a card in a card.
2. **Vary the section pattern.** Down one screen, consecutive sections must not share the same
   pattern (header + horizontal rail of identical tiles, repeated). Mix: hero, list, rail, grid,
   single statement, inline text.
3. **Imagery is large and real.** Recipe illustrations are the brand: at least one screen-width
   illustration on Home, Recipe detail and the site hero; tiles show the dish, not a tinted box
   with an SF Symbol. Ingredients use `ing-*` art where available. Missing art → typographic
   fallback designed on purpose (dish name set large on the category tint), not a placeholder icon.
4. **No gratuitous effects.** No decorative gradients (CTA gradient only if SYSTEM.md keeps it),
   no glow, no blur behind content, no coloured drop shadows on everything, no glassmorphism
   cards. Depth comes from type scale, space and imagery.
5. **Typographic hierarchy does the work.** One dominant element per screen (display serif or a
   big number), clear second level, quiet metadata. Size jumps ≥ 1.25×; weight contrast, not
   colour, for emphasis. Numbers that matter ("7/9 elinde", "20 dk") are set large and tabular.
6. **Asymmetry where it helps.** Left-aligned editorial layouts, image bleeding off one edge,
   offset grids for recipe browsing. Centered stacks only for empty states and celebrations.
7. **Identity in details.** Category tints, the pantry-match indicator, Turkish copy voice and the
   illustration style recur consistently so a cropped screenshot is recognisably Ne Yesem.
8. **AI is not purple.** AI Chef uses the product palette (plum is the existing AI accent); no
   sparkles-on-gradient clichés; show what the AI used from the pantry.

## Composition recipes per surface
- **Home**: one decision first ("Bu akşam ne pişirsen?") with the single best-match recipe as a
  large illustrated hero + match count, then a short varied mix (list of 3 quick wins, expiring
  ingredients as a compact text row, one rail at most).
- **Recipe detail**: illustration hero bleeding to the top edge under the nav bar; title in
  display serif; key facts as a typographic line (süre · porsiyon · zorluk), not three pills;
  ingredients with have/missing state shown by olive/tomato marks + one "Eksikleri listeye ekle".
- **Pantry (Dolabım)**: dense, scannable list grouped by category, freshness as a small badge,
  swipe actions; no card per item.
- **Cooking mode**: huge step text, one step per page, timer as the dominant number, high
  contrast, screen stays awake; minimal chrome.
- **Paywall**: benefit statements with real screenshots/illustrations, plan selector per SYSTEM.md,
  no fake urgency.
- **Empty states**: one illustration + one sentence + one action.

## Motion and micro-interactions
- Purposeful only: feedback (press), continuity (tile → detail with `matchedGeometryEffect` or
  zoom navigation transition on iOS 18+ gated), state (checkmark draws when an item is bought),
  reward (subtle `celebrate` when a recipe is cooked).
- Use SYSTEM.md motion tokens; springs ~0.3-0.5s response; stagger lists once (existing
  `staggeredAppear`), never on every scroll.
- Reduce Motion: replace movement/scale with opacity or nothing; `FoodHopAnimation` already
  pauses. Haptics via `.sensoryFeedback` on success/selection, never on scroll.

## Layout mechanics
- Margins from SYSTEM.md; content width capped for readability on large screens.
- AX sizes: `ViewThatFits` or `dynamicTypeSize`-based `AnyLayout` (HStack → VStack); never clip.
- Bottom primary actions in a `safeAreaInset(edge: .bottom)` bar; reachable on SE.
- Every illustrated element has a defined aspect ratio so lists do not jump while loading.

## Self-check before handing off
Count cards, gradients, shadows on the screen; name the dominant element; list the section
patterns top to bottom; confirm the illustration is visible above the fold. If any rule above is
broken, fix it or justify it in the spec.
