---
name: visual-design-review
description: Phase 4 critique procedure and scoring rubric for Ne Yesem - fetch real CI simulator screenshots (light, dark, App Store) or site captures, score 8 categories 1-10 against DIRECTION.md/SYSTEM.md, audit for generic/AI-template patterns, and write a prioritized fix list to docs/design/critiques/<date>-r<N>.md. Use after every build push that produced screenshots, before calling UI work done, or when the owner says a screen looks off.
---

# Visual design review (Ne Yesem)

Owner: `design-critic`. Judge pixels, not code. Global `make-interfaces-feel-better` has a
detail checklist you may apply inside categories 2 and 6.

## 1. Get the evidence
```bash
git fetch origin ci-results
git show origin/ci-results:SUMMARY.md        # commit must equal the sha under review
git ls-tree -r --name-only origin/ci-results | grep -E '\.png$'
OUT="$(mktemp -d)"; git archive origin/ci-results ios/screenshots ios/screenshots-dark ios/screenshots-store | tar -x -C "$OUT"; cygpath -w "$OUT"
```
Then `Read` the PNGs at the printed Windows path. `ios/screenshots` = regular iPhone light,
`-dark` = same device dark, `-store` = 6.9" Pro Max light. If a pass is absent (`[skip-shots]`,
cancelled run, `git archive` error for a missing folder), archive only the folders that exist and
record the gap. Previous baselines: `docs/screenshots-v1.*`. Site: `python -m http.server 8000
--directory site`, Playwright screenshots at 375/768/1440 (TR and `/en/`).

## 2. Rubric (score 1-10, one evidence line each: file + region)
| # | Category | 8+/10 means |
|---|---|---|
| 1 | Hierarchy | one dominant element per screen; eye path obvious in 1s; primary action unmistakable |
| 2 | Layout & spacing | spacing from the scale, consistent margins, aligned edges, breathing room without emptiness, no cramped SE layout |
| 3 | Typography | clear role steps, serif/sans used as SYSTEM says, numbers tabular, no orphan/clipped lines, good Turkish line breaks |
| 4 | Colour & contrast | palette per SYSTEM, accent reserved for action/missing, dark mode warm and legible, no muddy tints |
| 5 | Imagery & illustration | illustrations large, sharp, consistently framed; fallbacks designed; imagery carries meaning |
| 6 | Originality & identity | recognisably Ne Yesem from a crop; signature moves from DIRECTION visible; not template-like |
| 7 | Consistency | same component looks/behaves the same across screens and modes; matches screen specs |
| 8 | Polish & states | empty/loading/error states designed, safe areas respected, no visual bugs, alignment/optical details |

Scoring discipline: 10 = reference-quality, 8 = shippable premium, 6 = works but generic,
4 = visibly flawed. Do not average away a weak category.

## 3. Generic-pattern audit (answer each yes/no with evidence)
- Is everything a card? (count card containers per screen; > 3 is a finding)
- Do consecutive sections repeat the same pattern (header + rail, header + rail ...)?
- Gratuitous gradient, glow, blur, glass, coloured shadow?
- Purple/blue AI clichés, sparkles, emoji used as UI icons?
- Centered-everything symmetric layouts where editorial asymmetry would read better?
- Illustrations shrunk to thumbnails or replaced by SF Symbols in tinted squares?
- Would the screen look the same with another app's logo? If yes, Originality ≤ 6.
- DIRECTION.md "Critic checklist" items: pass/fail each.

## 4. Fix list priorities
- **P0**: broken/unreadable (contrast fail on body text, clipped primary content, wrong mode
  rendering, overlapping UI).
- **P1**: breaks DIRECTION/SYSTEM or a category < 7 (generic pattern on a key screen, wrong
  hierarchy, inconsistent component).
- **P2**: noticeable polish issue (spacing off-scale, misalignment, weak empty state).
- **P3**: nitpick.
Each item: `[P1] <screen> (<screenshot>) — problem — rule broken — proposed change — route to
<agent>`. Proposed changes are concrete ("move match count into the hero as a display-size
numeral; drop the pill row") and must not contradict SYSTEM.md; if they need a new decision,
route to the owning designer.

## 5. Report file
`docs/design/critiques/<YYYY-MM-DD>-r<N>.md`: reviewed sha + passes present, score table,
generic audit, fix list, what improved vs previous round, verdict **PASS** (all ≥ 8, no open
P0/P1, light and dark both reviewed) or **ITERATE**. After round 3 without PASS, add
"Owner decision needed" with the trade-off in Turkish.
