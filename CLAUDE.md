# Ne Yesem? — project guide for Claude

"Ne Yesem?" ("What should I eat?") is a Turkish pantry + recipe iOS app. The user records what is
in their kitchen (photo scan, barcode, receipt, voice, quick add, manual), and the app shows what
they can cook **right now** from 400 bundled recipes, adds missing items to a shopping list, and
offers an AI chef (Gemini via Firebase AI Logic), a meal planner, cooking mode with timers, home
screen widgets, a Live Activity and a watch app. Free tier + Premium subscription (StoreKit 2).

Target users: Turkish home cooks, 20-45, busy, phone-first, cooking on weeknights with whatever is
in the fridge. Product background: `docs/PRODUCT_BRIEF.md`, `docs/TECHNICAL_SPEC.md`,
`docs/AI_SPEC.md`, `docs/ARCHITECTURE.md`.

## Talking to the owner

- Reply in **Turkish, casual tone**. Summaries for approval gates are in Turkish.
- Work autonomously with sensible defaults; ask only for decisions that belong to the owner
  (visual direction approval, pricing, anything public-facing or irreversible).

## Hard rules

- Work only on branch **`mvp`**. Never check out, merge into, or push to `master`.
- Never read, print or commit secrets: `App/Resources/GoogleService-Info.plist`, `*.p8`, `*.pem`,
  `*.key`, `.env*`, StoreKit/App Store Connect private keys. (`.claude/settings.json` denies them.)
- No `Co-Authored-By`, "Generated with" or any attribution lines in commits. Conventional commit
  prefixes (`feat:`, `fix:`, `docs:`, `chore:` ...), as in the existing history.
- Never put the owner's personal name or personal e-mail in docs, site or app copy. The public
  contact is **neyesem-destek@googlegroups.com**.
- No force pushes. Do not rewrite published history.

## Repo map

```
App/
  Sources/
    NeYesemApp.swift   app entry, tab shell
    Design/            Theme.swift (colour/font tokens, surfaces, button styles),
                       Motion.swift (staggeredAppear, railScrollTransition, shimmering,
                       FoodHopAnimation), Illustrations.swift (recipe-/ing- artwork lookup + fallbacks)
    Views/             core screens: HomeView, InventoryView, RecipeBrowserView, RecipeDetailView,
                       CookingModeView, ShoppingView, ProfileView, Components.swift, RecipeCards.swift
    Features/          Chef, Discovery, DishAnalysis, Growth, Household, Import, Knowledge, Launch,
                       Library, Onboarding, Pantry, PantryInput, Planner, Premium, QuickAdd,
                       Reminders, Scan
    AI/ Cloud/ Store/ Config/ Observability/ Watch/ Widgets/   (Cloud/ is the only Firebase-touching folder)
  Resources/           Assets.xcassets (AppIcon, AccentColor, Illustrations/), Localizable.xcstrings
                       (source tr, + en), InfoPlist.xcstrings, PrivacyInfo.xcprivacy
Packages/NeYesemCore/  pure Swift business logic, Swift 6 language mode, Swift Testing tests;
                       Resources/recipes.json (400 recipes), ingredient_guides, techniques, collections
AppUITests/            XCUITest suites + Support/UITestHelpers.swift (nyLaunchApp, nySnapshot ...)
Widgets/ WatchApp/ Shared/   widget extension + Live Activity, watchOS app, shared message types
firebase/              Firestore rules + emulator tests
site/                  marketing site, static HTML (TR root, English in site/en/), GitHub Pages
tools/                 python helpers: extract_strings.py, asset_report.py, frame_screenshots.py,
                       xcresult_tests.py, strings_en.json, screenshot_captions.json
docs/                  product/tech specs, app-store listing, screenshots-v1.x (historic baselines),
                       illustration-samples/, design/ (design team artifacts, see below)
project.yml            XcodeGen spec (NeYesem.xcodeproj is generated in CI, never committed)
```

Facts that bite:
- App target compiles in **Swift 5 mode**; NeYesemCore in **Swift 6** (strict concurrency).
- Deployment target **iOS 17.0**. CI builds with Xcode 27.2 (`runs-on: xcode-27`), so iOS 26+ APIs (Liquid Glass etc.)
  need `if #available(iOS 26, *)` with an iOS 17 fallback.
- The app is **universal** (`TARGETED_DEVICE_FAMILY: "1,2"` for the app, widgets and UI tests).
  iPhone is portrait only; iPad supports all four orientations and multitasking (no
  `UIRequiresFullScreen`). On regular width, screen roots (`ScrollView`/`List`/`Form`, bottom
  bars in `safeAreaInset`) use `.readableContentWidth()` (`Design/Layout.swift`, 720pt centred
  column, a no-op on compact width so iPhone is unchanged); recipe grids use
  `AdaptiveGridColumns`. New screens must apply both. Do not use `UIScreen.main` or fixed widths.
- New Swift files under `App/Sources` are picked up automatically (folder source); no project edit.
- Language: the app has its own Türkçe/English choice (`Store/LanguageSettings.swift`, onboarding page 1
  and Profile). Interface strings come from `Localizable.xcstrings`; bundled content (recipes, techniques,
  ingredient guides, collections, ingredient names) has English in
  `Packages/NeYesemCore/Sources/NeYesemCore/Resources/content_en.json`. Data and matching stay Turkish:
  show text through `recipe.displayTitle`, `displayInstruction(at:)`, `ingredient.localizedName`,
  `IngredientNames.display(_:)` / `displayStored(_:)`, never the raw Turkish fields. New or edited
  recipes need their entry in `content_en.json` (`ContentLanguageTests` fails otherwise).
- Illustrations: `Assets.xcassets/Illustrations` has 400 `recipe-<id>` (one per recipe) and 114 `ing-<slug>` image
  sets (flat style, generated locally with ComfyUI Flux; samples in `docs/illustration-samples/`).
  Recipes without artwork fall back to the category symbol/tint (`Illustration` in Illustrations.swift).
- `docs/DESIGN.md` describes v1.2 "Sade iOS" and is **stale**: the live tokens in `Theme.swift`
  are warmer (cream paper, espresso ink, tomato/saffron/olive/plum, serif display titles). Treat
  `Theme.swift` as truth until `docs/design/SYSTEM.md` exists.

## Build and CI loop (there is no Mac here)

This is a Windows machine: **no Xcode, no Swift compiler**. GitHub Actions is the only compiler.
`gh` is not installed; use plain git.

1. Commit on `mvp`, `git push origin mvp`. CI (`.github/workflows/ci.yml`) runs on every push to
   `mvp` **except** pushes that only touch `docs/**`, `site/**` or `*.md` (paths-ignore).
   `site/**` pushes trigger `.github/workflows/pages.yml` (site deploy) instead.
2. Jobs: `core-tests` (Linux `swift test` + coverage), `rules-tests` (Firestore emulator),
   `ios` (XcodeGen → build-for-testing → UI tests on an iPhone simulator, then a dark-mode pass and
   a 6.9" Pro Max App Store pass, an iPad Pro 13" App Store pass (subset: `IPAD_TESTS` in
   ci.yml), framed screenshots, watch build), `publish-results`.
3. Put `[skip-shots]` in the commit message to skip the dark, App Store and iPad screenshot passes
   (faster; use for non-visual changes).
4. Results are force-pushed to branch `ci-results` (only the latest run is kept):

```bash
git fetch origin ci-results
git show origin/ci-results:SUMMARY.md            # commit sha, job results, coverage, timings
git show origin/ci-results:ios/ios-summary.log   # compiler errors, failing tests
git show origin/ci-results:ios/ios-tests.txt     # per-test pass/fail (light pass)
git show origin/ci-results:ios/ios-tail.log      # last 400 lines of the build log
git show origin/ci-results:core/core-tests.log
git show origin/ci-results:rules/rules-tests.log
git ls-tree -r --name-only origin/ci-results     # what this run produced
```

   Check that `SUMMARY.md`'s `commit:` equals your pushed sha before trusting results; a newer push
   cancels the older run (`ios: cancelled`).
5. Screenshots (written by `nySnapshot("<name>")` in AppUITests, `<name>.png`):
   - `ios/screenshots/` light, regular iPhone simulator (non-Pro, newest runtime)
   - `ios/screenshots-dark/` same device, dark appearance
   - `ios/screenshots-store/` light, largest Pro Max (6.9" App Store size)
   - `ios/screenshots-framed/` store shots framed with captions (`tools/screenshot_captions.json`)
   - `ios/screenshots-ipad/` light, largest iPad Pro 13" (App Store iPad size, not framed)
   Names follow the tests: `01-ana-sayfa`, `04-tarif-detay`, `05-pisirme-modu`, `09-dolabim`,
   `30-ai-sef`, `paywall-a`, `40-onboarding-hosgeldin` ... (grep `nySnapshot(` / `shot(` in AppUITests).
   Extract to a folder outside the repo to view them:

```bash
OUT="$(mktemp -d)"; git archive origin/ci-results ios/screenshots ios/screenshots-dark ios/screenshots-store | tar -x -C "$OUT"; cygpath -w "$OUT"
```

**Compiler-less discipline:** every symbol used across files must be grep-verified to exist with
that exact signature (`Grep "func nySnapshot"`, `Grep "static let tomato"` ...). Check `@MainActor`
isolation, iOS 17 availability, and exhaustive `switch`es by reading, not guessing. One failed CI
round costs ~20-40 minutes.

## Design team and mandatory process

Design work (any new screen, visual redesign, or "make it look better") follows these phases in
order. **Never mix phases. Design decisions are written down before code. The first working
design is not a finished design.**

| Phase | Who (agent / skill) | Output |
|---|---|---|
| 1 Direction | `art-director` + skills `design-direction`, `design-reference-research` | `docs/design/DIRECTION.md`, `docs/design/references.md` |
| 2 UX + System | `ui-ux-designer` (+ `premium-ui-design`), `design-system-architect` (+ `design-system-builder`) | `docs/design/UX.md`, `docs/design/screens/*.md`, `docs/design/SYSTEM.md` |
| **Gate** | main session | Turkish summary to owner: direction, palette/type, key screens, what changes. **Stop and wait for explicit approval.** |
| 3 Build | `frontend-engineer` (+ `premium-ui-design`), one screen/flow per push | SwiftUI in `App/Sources`; token changes in `App/Sources/Design` |
| 4 Critique + QA | `design-critic` (+ `visual-design-review`), `qa-engineer` (+ `responsive-design-review`) | `docs/design/critiques/<YYYY-MM-DD>-r<N>.md`, `docs/design/qa/<YYYY-MM-DD>-r<N>.md` |
| Fix loop | back to Phase 3 (or 2 if a spec is wrong) | until exit criteria |

Authority (non-overlapping):
- `art-director` owns *why/what it feels like*; `ui-ux-designer` owns *structure and flow*;
  `design-system-architect` owns *tokens and component specs*; `frontend-engineer` owns *code*
  and may not invent visual decisions; `design-critic` judges *visual quality* from real
  screenshots; `qa-engineer` verifies *correctness across devices/settings*. Critic and QA report,
  they do not edit code.
- Conflicts: DIRECTION > SYSTEM > screen spec > code. If the engineer finds a spec gap, it goes
  back to the owning designer, not patched ad hoc.

**Exit criteria (critique loop):** every rubric category ≥ 8/10 on the latest CI screenshots
(light and dark), no open P0/P1 findings from critic or QA, CI green. If three rounds do not
converge, stop and bring the trade-off to the owner in Turkish.

Phase gates are skipped only for trivial fixes (a typo, a wrong colour token, a broken
constraint) that do not change the design; say so explicitly when you skip.

## Definition of done for UI work

- Matches `docs/design/screens/<screen>.md` and uses only tokens/components from `SYSTEM.md`
  (`Theme.swift`, `Motion.swift`); no raw hex, no magic spacing numbers outside the scale.
- Light + dark, Dynamic Type up to AX5 (layouts switch to vertical stacks, nothing clipped),
  VoiceOver labels on every icon-only control, `accessibilityIdentifier` on anything a UI test
  taps, hit targets ≥ 44pt, Reduce Motion respected (no movement; fades only).
- Works on iPhone SE (3rd gen, 375×667) through the largest Pro Max, and on iPad (13" full screen,
  landscape, Split View) with `.readableContentWidth()` at the screen root.
- Empty, loading, error and offline states designed and implemented (see `OfflineBanner`).
- Turkish and English copy fit; new strings run through `python tools/extract_strings.py` (`--check` = report only) and get
  an English entry in `tools/strings_en.json`.
- A UI test in `AppUITests/` reaches the screen and calls `nySnapshot` so CI produces a screenshot.
- CI green on the pushed sha; critic + QA reports exist for the round with exit criteria met.

## Turkish copy guidance

- Voice: warm, short, "sen" form, like a friend in the kitchen; never bureaucratic ("Lütfen ...
  işlemini gerçekleştiriniz" is wrong). Verbs first on buttons: "Dolaba ekle", "Tarifi aç".
- Correct Turkish characters always (ç ğ ı İ ö ş ü); case-fold with Turkish rules (`i/İ`, `ı/I`):
  use `.uppercased(with: Locale(identifier: "tr_TR"))` and the helpers in NeYesemCore Normalization.
- Turkish words run ~30% longer than English: design for the Turkish string, then check English.
- Units and numbers Turkish style: "2 su bardağı", "1,5 kg", "20 dk".
- Never invent quantities or nutrition facts in copy or AI output displays.
- No emoji in body copy unless the spec calls for it (category emoji exist in `RecipeCategory.emoji`).

## Marketing site (`site/`)

Plain static HTML/CSS (`site/assets/style.css`), Turkish at the root, English under `site/en/`.
Serve locally with `python -m http.server 8000 --directory site` and check it with the Playwright
MCP (`.mcp.json`) at 375 / 768 / 1440 widths; zero console errors. The site must share the app's
visual identity (DIRECTION.md applies to both).

## Global skills worth loading

`swiftui-patterns` (SwiftUI architecture/state), `accessibility` (iOS traits/labels),
`liquid-glass-design` (iOS 26 glass, behind availability checks), `make-interfaces-feel-better`
(spacing/radius/motion polish), `frontend-design-direction` (anti-generic rules), `design-system`
(token layering), `browser-qa` (site). Note: the global `taste` / `taste-application` skills are
about music-video editing, **not** UI taste; do not load them for app design.
