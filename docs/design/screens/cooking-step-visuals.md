# Cooking mode: step visuals (v1.1 proposal)

Status: **proposal, waiting for owner approval** (CLAUDE.md design gate). Ships after the first
TestFlight build, as an update. Extends `cooking-mode.md`; DIRECTION > SYSTEM > this spec.

## Why

The cooking step screen is where people spend the most time, and today it is text on an empty
dark page. A small, calm moving picture of *what the hands are doing right now* ("dilimle",
"sotele", "tuz serp") makes the step readable from across the counter and makes the app feel
alive, without a video per step.

## Scale and the approach

305 recipes have 2,335 steps. One hand-made animation (or one generated photo) per step does not
scale and would drift from the text. Instead:

1. **Parse each step** into an *action* (the verb) and a *subject* (the ingredient it acts on).
2. **One looping vector animation per action** (about 18), drawn in SwiftUI.
3. **The subject is one of the 182 bundled ingredient photos** (`ing-*`), placed inside the
   animation (on the board, in the pan, in the bowl). So "mantarları dilimle" shows *mushrooms*
   being sliced, "soğanı kavur" shows *onion* in the pan.
4. Steps the parser cannot place show the subject photo alone, still and centred. No step is an
   empty page.

## Action set (from the step corpus)

Counts are sentence-final verbs across all 2,335 steps.

| Action | Verbs (examples) | Steps | Picture (loop, 2–3 s) |
|---|---|---|---|
| chop | doğra 111, kes 49, kıy 36, böl 21, dilimle 23, ayıkla 8 | ~250 | Overhead board, subject photo; a knife drops and lifts, pieces separate |
| grate | rendele 27 | 27 | Grater over a plate, shreds fall |
| peel | soy, kabuğunu soy | ~15 | Peel curls away from the subject |
| saute | kavur 186, sotele 13, kızart 27, cızırdat 15, "yağı ısıt" | ~320 | Overhead pan, subject pieces nudge and hop, a few oil glints |
| simmer | pişir 296 (on hob), "kısık ateşte" | ~250 | Pot from above, lid slightly ajar, slow steam |
| boil | kaynat 28, haşla 34 | ~60 | Pot with rising bubbles |
| oven | "fırında pişir", fırınla, "fırına ver" | ~80 | Oven window, warm glow pulses |
| stir | karıştır 123, harmanla 15 | ~140 | Spoon circles in a bowl/pot |
| whisk | çırp 70 | 70 | Whisk loops in a bowl |
| add | ekle 219, ilave et 14, dök 44, koy 43, at 12 | ~330 | Subject drops from above into the pot/bowl |
| season | serp 33, tuz/baharat/"tatlandır", gezdir 42 | ~100 | Grains fall from a pinch, light scatter |
| drain | süz 86, süzdür 5 | ~90 | Colander, drops fall |
| flip | çevir 86 | 86 | Subject flips once in the pan |
| rest | dinlendir 72, beklet 47, bırak 73, demlendir 25, soğut 19, mayalandır 14 | ~250 | Still subject, a thin progress ring if the step has a timer, slow steam if hot |
| dough | yoğur 48, aç/yay 45, şekillendir 6, sar 8 | ~100 | Dough ball presses and stretches |
| melt | erit 14 | 14 | Butter cube softens into a pool |
| char | közle 6, köz 5 | 11 | Subject over a flame, edges darken |
| plate | servis et 298, diz 48, paylaştır 12, yerleştir 12 | ~350 | Plate from above, subject arrives, small garnish |

Unknown verb → **still** (subject photo only). Unknown subject → the recipe's own photo.

## Parsing rules (NeYesemCore, pure, tested)

- Split the step into sentences; Turkish is verb-final, so take the **last verb of the first
  sentence** (the step's main action); compound verbs read the word before `et` / `yap`.
- Match the verb by stem with Turkish case folding (`Normalization`), e.g. `doğra`, `doğrayıp`,
  `doğradığın` → chop. Negatives (`karıştırma`, `kaynatma`) are not actions.
- Subject: the first recipe ingredient (by name and alias, `ingredientAliases`) mentioned in that
  sentence; else in the step; else none.
- Context words refine the action: `fırın` + pişir → oven; `ateş`/`tava`/`tencere` + pişir →
  simmer; `yağ` + ısıt → saute.
- Output: `StepVisual(action: CookAction, subject: String?)`, computed once per recipe and cached.
- Tests: a table of real step strings → expected action/subject, plus a corpus test that every
  one of the 2,335 steps parses without crashing and ≥ 85 % get a non-`still` action.

## Look (SYSTEM.md)

- Lives in the cooking step's upper half, square, max 280 pt, centred; text stays below and keeps
  its current size. On iPad it sits beside the text.
- Flat vector props (board, pan, pot, bowl, whisk, grater) drawn in `inkSoft` hairlines on the dark
  cooking surface, **not** illustrations: the only real picture is the ingredient photo.
  No gradients, no shadows; steam and bubbles are `ink` at low opacity.
- Motion: slow and calm (`Motion.swift` curves), loops forever while the step is on screen,
  pauses when the app is in the background.
- **Reduce Motion**: no movement; the end frame is shown still (subject on the board, in the pan …).
- VoiceOver: hidden (decorative); the step text already says it.
- Performance: one `TimelineView(.animation)` per visible step, no per-frame layout, photos at
  plate size; must hold 60 fps on iPhone SE (3rd gen).

## Build order

1. `CookAction` + parser + tests in NeYesemCore (no UI).
2. `StepVisualView` with the four most common actions (add, plate, saute, chop) + still fallback.
3. Remaining actions, Reduce Motion end frames, iPad layout.
4. UI test snapshots: one cooking step per action family for critique (light/dark n/a: cooking is
   always dark).
5. Critique + QA round, fixes, ship as an update.
