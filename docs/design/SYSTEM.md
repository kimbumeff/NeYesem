# SYSTEM — Ne Yesem? design system

## §v3 "Sıcak Mutfak" overrides (approved 2026-12-09, wins over everything below)

The v2 sections below stay as reference for component *behaviour* (rows, steppers, sheets,
accessibility). Where they disagree with this section on colour, type, shape, elevation or
imagery, this section wins. Token **names** are kept so screen code does not churn; their values
and meaning changed.

**Colour** (`Palette` in `Theme.swift`, light / dark). Light values are the v3.1 "Taze ve net"
palette (owner, 2026-12-11, after TestFlight testers said the linen/terracotta look "screams AI"):
near-white paper, pure white cards, vivid tomato. Dark mode followed the same day (testers said
the brown dark theme looked AI-made too): neutral charcoal, vivid tomato. New York titles stay.

| token | light | dark | use |
|---|---|---|---|
| `paper` | `#F6F6F4` | `#111111` | screen background |
| `raised` | `#FFFFFF` kart | `#1D1D1C` | cards, fields, sheets (v3: cards are allowed and expected) |
| `ink` | `#141414` | `#F2F2EF` | primary text |
| `inkSoft` | `#6B6B66` | `#9A9A94` | secondary text (4.95:1 on paper, 5.4:1 on raised) |
| `rule` / `ruleStrong` | `#E6E6E2` / `#8E8E88` | `#2C2C2A` / `#6A6A65` | hairlines / field borders, rings (ruleStrong ≥ 3:1) |
| `accent` | `#D4301F` domates | `#FF5A45` (text on it: `#111111`) | the one primary fill per screen, recipe name in headline (4.6:1 on paper) |
| `accentPressed` / `cobalt` | `#B8261C` | `#FF8A78` | pressed fill; *renamed meaning*: links, selection, tint. No blue anywhere. |
| `olive` | `#157A3F` | `#45B96F` | "var", success, done check (5.0:1) |
| `mustard` | `#946000` | `#E8A93A` | "yakında" (1–3 days) (4.9:1) |
| `shadowWarm` | `#2A2A26` | `#000000` | shadows only |

**Type**: display/title roles = system **New York** (`design: .serif`, semibold); numerals = SF Pro
semibold `monospacedDigit` at modest sizes (numeralXL 56, numeralL 34, numeralM 20, numeralS 15);
everything else unchanged (SF Pro). Archivo stays bundled but unused by roles.

**Shape and elevation**: `Radius.control` 14 (buttons, fields, steppers), `Radius.card` 22 (cards,
rows grouped in a card), `Radius.hero` 30. Cards use `cardSurface()`: `raised` fill + two soft
shadows (`0 1 2 @5%`, `0 12 26 @-18 spread`). Nested corners are concentric.

**Imagery**: every `recipe-*` / `ing-*` asset is a transparent cut-out PNG (square canvas, 3%
margin). `PlateImage` shows it `scaledToFit` with `objectShadow()` and **no circle clip**. Assets
without artwork keep the placeholder plate.

**Signatures**: `FreshnessRing` (arc = remaining shelf life, colour by urgency, word always shown);
headline sentence "Bu akşam *<tarif>* var." with the recipe name italic `accent`.

**Motion**: unchanged tokens; press = scale 0.96. Reduce Motion: fades only.

---

# v2 reference ("Kuşbakışı Sofra")

Owner: design-system-architect · Status: **Phase 2 spec, waiting for owner approval** · Date: 2026-12-08
Inputs: `DIRECTION.md` (wins on conflict), `references.md`, `illustration-brief.md`, current
`App/Sources/Design/*.swift`. Screen specs (`docs/design/screens/*.md`, `UX.md`) consume this file.

Nothing here is implemented yet. Until Phase 3 lands, `Theme.swift` is still the live truth.
Every token has **one name**, used identically here and in Swift. Symbols marked *new* do not
exist yet; symbols marked *keep* were grep-verified in `App/Sources/Design` on 2026-12-08.

---

## 0. Principles (the rules that decide edge cases)

1. **Paper, ink, rule.** Content sits directly on `paper`. Separation comes from hairlines
   (`rule`), whitespace (the spacing scale) and type hierarchy. No content cards, no shadows,
   no gradients, no glow, no blur except system bars/sheets.
2. **A container only for a real object:** text input, system sheet, paywall plan option,
   toast, the user's own chat message. Nothing else gets a fill or a border.
3. **One coral fill per screen** (the primary button). Coral elsewhere is text/glyph only
   (missing items, quantities in steps). Cobalt is never a fill.
4. **Numbers are Archivo.** Every count, time, amount, day, step number and price uses an
   Archivo numeral role with tabular figures.
5. **The circle is the only shape.** Plates, match dots, checkboxes, timers are circles or
   hairlines. No capsules/pills, no rounded tiles.
6. **Colour is never the only signal.** Match dots differ by fill vs ring; freshness has a word;
   selection has an underline or a border weight change.
7. **Designed for AX5 and Reduce Motion from the start**, not patched afterwards.

---

## 1. Colour

### 1.1 Semantic tokens

Swift: `extension Color` in `Theme.swift`, built with the existing `Color(light:dark:)`
initialiser (keep). Screen code uses only these names; no raw hex outside `Design/` (and the
mirrored palettes for widgets/watch, §8.4).

| Token | Light | Dark | Role | Allowed on | Swift status |
|---|---|---|---|---|---|
| `paper` | `#F4F1EA` | `#131210` | Every screen background ("Kâğıt" / "Ocak") | — | keep name, **value change** |
| `raised` | `#ECE7DD` | `#1D1B18` | Object surfaces only: text field, sheet background, selected plan, user chat message, skeleton block ("Tezgâh") | — | *new* (replaces `well`, `card`) |
| `ink` | `#191612` | `#EEE9E0` | Primary text, headlines, filled match dot, secondary button border, toast fill | paper, raised | keep, **value change** |
| `inkSoft` | `#6A6359` | `#A29B90` | Secondary text, meta, kicker labels, placeholder, unselected tab/filter ("Kurşun") | paper, raised | keep, **value change** |
| `rule` | `#D8D2C6` | `#33302B` | Decorative hairlines between rows/sections (non-informational) | paper, raised | keep, **value change** |
| `ruleStrong` | `#8A8378` | `#77716A` | Informational boundaries (WCAG 1.4.11 ≥ 3:1): text-field border, empty checkbox ring, placeholder plate ring, stepper border, disabled fill | paper, raised | *new* |
| `accent` | `#B8331E` | `#F0674C` | Coral ("Mercan"): primary button fill, "eksik" text, missing-dot ring, highlighted quantities in steps, destructive text | paper, raised | *new* (replaces `tomato`) |
| `accentPressed` | `#962817` | `#FF8A72` | Pressed primary fill / pressed coral text | paper, raised | *new* (replaces `tomatoDeep`) |
| `onAccent` | `#F4F1EA` | `#131210` | Label on `accent` / `accentPressed` fill | accent | *new* (replaces `onTomato`) |
| `onInk` | `#F4F1EA` | `#131210` | Text on `ink` fill (toast, offline strip) | ink | *new* |
| `cobalt` | `#24439A` | `#93A9F2` | Links/text buttons, selected tab, focus ring, Chef's voice (rule + kicker), running timer numerals. Never a fill | paper, raised | *new* (replaces `plum` for AI) |
| `olive` | `#4C6A27` | `#A6C27A` | "Dolapta" / success: small text and glyphs only | paper, raised | keep name, **value change** |
| `mustard` | `#8A5E00` | `#E6B847` | "Yarın", "2 gün kaldı": expiring soon, small text and glyphs only | paper, raised | *new* (replaces `amber`, `saffron`) |

Changed vs DIRECTION.md proposals: **`mustard` light `#9A6A00` → `#8A5E00`** (the proposed value
measured 4.20:1 on paper and 3.84:1 on raised, failing body text). **`ruleStrong`, `onAccent`,
`onInk`, `accentPressed` are new** (DIRECTION had no informational-boundary or on-fill colours).
All other DIRECTION hexes pass unchanged. `onAccent` uses paper `#F4F1EA` rather than white:
5.27:1 passes and keeps the print feel (white measured 5.95:1 — fallback if the critic finds
the label weak).

**Dark mode is designed, not inverted:** warm charcoal `#131210` (not brown, not `#000`); the
surface step is a lighter charcoal, not a lighter brown; accents are raised in lightness *and*
shifted (coral warmer/pinker `#F0674C`, cobalt to a periwinkle `#93A9F2` that does not vibrate
on charcoal); `accentPressed` goes **lighter** in dark (pressing a light fill on dark reads as
"lit"), darker in light; `onAccent` flips to charcoal because coral-dark is light.

**Cooking mode is always dark:** `CookingModeView` sets `.environment(\.colorScheme, .dark)`
on its root, so the same tokens resolve to their dark values in light mode too. No separate
"stove" tokens.

### 1.2 Category tints (muted, eight)

`RecipeCategory.tint` keeps its name; values change to muted print tones. **Allowed uses only:**
the count number in the contents list (§5.8), a 2pt category stripe/underline, a category
kicker word. Never a fill, gradient, icon tint or circle. `tintLight`, `gradient`, `emoji`
are removed from UI (§8).

| Case | Light | Dark |
|---|---|---|
| `kahvalti` | `#8A5A0B` | `#E0B061` |
| `corba` | `#A8401F` | `#EE8B67` |
| `anaYemek` | `#8E3A2A` | `#E39A85` |
| `salata` | `#46672A` | `#A4C27F` |
| `makarna` | `#7E6410` | `#D6B85C` |
| `atistirmalik` | `#6E4A7A` | `#C3A2D0` |
| `tatli` | `#9A3D5C` | `#EB9BB6` |
| `icecek` | `#25657A` | `#86C0D2` |

Region tints in `Features/Discovery/DiscoveryModels.swift` (`Color(light:dark:)` per region)
follow the same rule: text/stripe only; re-measure when the screen spec uses them.

### 1.3 Measured contrast (WCAG 2.x relative luminance)

Computed with the script in Appendix A (Python, sRGB linearisation threshold 0.04045). Text
≥ 4.5:1; large text (≥ 18pt regular / 14pt bold) and UI glyphs/boundaries ≥ 3:1. Every text
token is held to **4.5:1 even where it is only used large**, so a role change never breaks it.

**Text and glyph tokens on surfaces**

| Token | Light hex | on paper | on raised | Dark hex | on paper | on raised | min |
|---|---|---|---|---|---|---|---|
| `ink` | `#191612` | 15.98 ✅ | 14.63 ✅ | `#EEE9E0` | 15.48 ✅ | 14.21 ✅ | 4.5 |
| `inkSoft` | `#6A6359` | 5.26 ✅ | 4.81 ✅ | `#A29B90` | 6.80 ✅ | 6.24 ✅ | 4.5 |
| `accent` | `#B8331E` | 5.27 ✅ | 4.83 ✅ | `#F0674C` | 6.02 ✅ | 5.52 ✅ | 4.5 |
| `accentPressed` | `#962817` | 7.13 ✅ | 6.52 ✅ | `#FF8A72` | 8.14 ✅ | 7.47 ✅ | 4.5 |
| `cobalt` | `#24439A` | 7.94 ✅ | 7.27 ✅ | `#93A9F2` | 8.20 ✅ | 7.53 ✅ | 4.5 |
| `olive` | `#4C6A27` | 5.48 ✅ | 5.01 ✅ | `#A6C27A` | 9.47 ✅ | 8.69 ✅ | 4.5 |
| `mustard` | `#8A5E00` | 5.06 ✅ | 4.63 ✅ | `#E6B847` | 10.08 ✅ | 9.26 ✅ | 4.5 |
| `ruleStrong` | `#8A8378` | 3.33 ✅ | 3.04 ✅ | `#77716A` | 3.88 ✅ | 3.56 ✅ | 3.0 (non-text only) |
| `rule` | `#D8D2C6` | 1.33 | 1.22 | `#33302B` | 1.43 | 1.31 | exempt (decorative) |

**Category tints (as text)**

| Category | Light | on paper | on raised | Dark | on paper | on raised |
|---|---|---|---|---|---|---|
| `kahvalti` | `#8A5A0B` | 5.25 ✅ | 4.80 ✅ | `#E0B061` | 9.41 ✅ | 8.63 ✅ |
| `corba` | `#A8401F` | 5.45 ✅ | 4.99 ✅ | `#EE8B67` | 7.60 ✅ | 6.97 ✅ |
| `anaYemek` | `#8E3A2A` | 6.68 ✅ | 6.11 ✅ | `#E39A85` | 8.23 ✅ | 7.55 ✅ |
| `salata` | `#46672A` | 5.76 ✅ | 5.27 ✅ | `#A4C27F` | 9.45 ✅ | 8.67 ✅ |
| `makarna` | `#7E6410` | 5.01 ✅ | 4.58 ✅ | `#D6B85C` | 9.69 ✅ | 8.89 ✅ |
| `atistirmalik` | `#6E4A7A` | 6.37 ✅ | 5.83 ✅ | `#C3A2D0` | 8.38 ✅ | 7.69 ✅ |
| `tatli` | `#9A3D5C` | 5.82 ✅ | 5.33 ✅ | `#EB9BB6` | 8.82 ✅ | 8.10 ✅ |
| `icecek` | `#25657A` | 5.78 ✅ | 5.29 ✅ | `#86C0D2` | 9.35 ✅ | 8.58 ✅ |

**Filled pairs and graphics**

| Pair | Light | Dark | Requirement |
|---|---|---|---|
| `onAccent` on `accent` (primary button label) | 5.27 ✅ | 6.02 ✅ | 4.5 |
| `onAccent` on `accentPressed` | 7.13 ✅ | 8.14 ✅ | 4.5 |
| `onInk` on `ink` (toast, offline strip) | 15.98 ✅ | 15.48 ✅ | 4.5 |
| `ink` on `raised` (selected plan/row, user message) | 14.63 ✅ | 14.21 ✅ | 4.5 |
| `accent` fill vs `paper` (button boundary) | 5.27 ✅ | 6.02 ✅ | 3.0 |
| Filled match dot `ink` vs `paper` | 15.98 ✅ | 15.48 ✅ | 3.0 |
| Missing-dot ring `accent` vs `paper` | 5.27 ✅ | 6.02 ✅ | 3.0 |
| Placeholder plate ring / empty checkbox `ruleStrong` vs `paper` | 3.33 ✅ | 3.88 ✅ | 3.0 |
| Disabled button: `paper` label on `ruleStrong` fill | 3.33 | 3.88 | exempt (disabled); ≥ 3 kept anyway |
| Watch (`#000000`): `accent` / `ink` / `inkSoft` dark values | 6.75 / 17.37 / 7.63 ✅ | — | 4.5 |
| Surface step `paper` ↔ `raised` | 1.09 | 1.09 | not a boundary → fields **must** carry a `ruleStrong` border |

Findings on the *current* palette (why some changes are not cosmetic): old `saffron #E3A21A`
on old paper measures **2.07:1** and is used as text/glyph colour in 44 files (90 hits);
old `tomato #C8432A` sits at the 4.55:1 edge. Both go.

### 1.4 Colour rules

- Coral fill ≤ 1 per screen; coral text for meaning only ("eksik", step quantities, destructive).
- Cobalt never fills; it marks *selection, links, Chef, timers*.
- Olive and mustard only in `caption`/`footnote`/`numeralS` sizes next to a word that says the
  same thing ("dolapta", "2 gün").
- No opacity tricks on colour tokens (`.opacity(0.12)` backgrounds are gone); pressed and
  disabled states have their own tokens.
- Global `AccentColor` asset → `cobalt` light/dark (system toggles, `searchable`, links,
  selected tab follow it). `PrimaryButtonStyle` sets coral explicitly.
- Gradient budget: **zero**. Shadow budget: **zero** (system sheets/menus/bars excepted).

---

## 2. Typography

### 2.1 Families (two bundled-or-system families + system UI)

| Family | Use | Source |
|---|---|---|
| **Archivo Condensed** (static, wdth 75) — **ExtraBold** and **SemiBold** | Headlines (`display`, `title1`, `title2`) and **all numerals** | Bundled, SIL OFL 1.1 |
| **New York** (`.system(design: .serif)`) Regular/Medium | Reading text: recipe intro, steps, Chef answers, empty-state body | System |
| **SF Pro** (`.system`, default design) | UI: buttons, rows, nav, forms, labels, tab bar | System |

Not used: SF Rounded (all 138 `design: .rounded` call sites go), bold New York display (the
current `Font.display`), Archivo Regular/Black/italics, any other width.

### 2.2 Archivo: files, licence, Turkish coverage (verified 2026-12-08)

- **Files to bundle (2):** from `github.com/Omnibus-Type/Archivo`, folder `fonts/ttf/`:
  `ArchivoCondensed-ExtraBold.ttf`, `ArchivoCondensed-SemiBold.ttf`
  (naming pattern `Archivo[Width]-[Weight].ttf`, widths Condensed/ExtraCondensed/SemiCondensed;
  upstream v2.000). Plus `OFL.txt` from the same repo.
  *Alternative source:* Google Fonts `ofl/archivo/Archivo[wdth,wght].ttf` (variable, v2.001,
  axes wdth 62–125, wght 100–900) instanced to statics with
  `fonttools varLib.instancer "Archivo[wdth,wght].ttf" wdth=75 wght=800 --static --update-name-table`
  (and `wght=600`). Use this only if the static files fail the acceptance check below.
  Static files are preferred over the variable TTF because SwiftUI cannot select the `wdth`
  axis of a custom font through `Font.custom` without a `UIFontDescriptor` variation hack.
- **Licence:** SIL Open Font License 1.1, © The Archivo Project Authors / Omnibus-Type.
  Embedding in the app bundle is allowed; ship `OFL.txt` next to the fonts and list
  "Archivo — SIL OFL 1.1" on the in-app licences/acknowledgements screen. Do not rename or sell
  the font files.
- **Turkish coverage:** upstream README lists codepage 1254 (Turkish) and Latin Extended-A;
  Fontsource lists Turkish (Türkçe) among 484 supported languages; Google Fonts subsets
  `latin, latin-ext`. OpenType features listed: `case, ccmp, frac, kern, liga, lnum, locl,
  mark, mkmk, numr, dnom, onum, ordn, pnum, sinf, subs, sups, tnum, zero`.
  **Default figures are proportional** → numerals must request `tnum` (§2.5).
- **File-level acceptance check (Phase 3, before the first push; not yet run because the files
  are not downloaded yet):** run Appendix B on the two TTFs. It must print every one of
  `Ç ç Ğ ğ İ ı Ö ö Ş ş Ü ü Â â Î î Û û` as present, `tnum` and `locl` in GSUB, and the PostScript
  names (expected `ArchivoCondensed-ExtraBold`, `ArchivoCondensed-SemiBold`; Swift uses whatever
  it prints). Then the DIRECTION visual test: "Ğİşı" at 34pt+ in a CI screenshot, İ dot and ğ
  breve not clipped by the line box.
- Expected size ≈ 100–150 KB per static file (to be measured; budget ≤ 400 KB total). Do not
  subset in v1 (subsetting risks dropping `locl`/`tnum`).

### 2.3 Type scale

Default sizes are at the **Large** content size. Every role scales with Dynamic Type relative to
the listed `Font.TextStyle`. Archivo roles have a **cap** (max point size at AX sizes) so
headlines do not swallow the screen; reading and UI roles are uncapped.

| Role (`TypeRole`) | Family / weight | Size | `relativeTo:` | Cap | Line height | Tracking | Use |
|---|---|---|---|---|---|---|---|
| `display` | Archivo Cond ExtraBold | 40 | `.largeTitle` | 60 | natural (≈1.1), lineSpacing 0 | −0.4 | Home masthead dish name, recipe detail title, paywall headline |
| `title1` | Archivo Cond ExtraBold | 30 | `.title` | 48 | natural, 0 | −0.3 | Screen titles (nav large title), empty-state headline |
| `title2` | Archivo Cond ExtraBold | 24 | `.title2` | 40 | natural, 0 | −0.2 | `SectionHeader.headline`, sheet titles |
| `numeralXL` | Archivo Cond ExtraBold, `tnum` | 96 | `.largeTitle` | 140 | 1.0 (single line) | −1 | Cooking step number, running timer |
| `numeralL` | Archivo Cond ExtraBold, `tnum` | 48 | `.largeTitle` | 72 | single line | −0.5 | Hero match "5/6", paywall price, shopping progress "7/12" |
| `numeralM` | Archivo Cond SemiBold, `tnum` | 22 | `.title3` | 34 | single line | 0 | Row match "5/6", contents-list counts, stepper value, pantry amount |
| `numeralS` | Archivo Cond SemiBold, `tnum` | 15 | `.subheadline` | 26 | single line | +0.2 | Meta numerals "20 dk", "2 gün", "4 kişi" inside meta lines |
| `lede` | New York Regular | 19 | `.title3` | — | lineSpacing 5 | 0 | Recipe intro paragraph, Chef first answer |
| `reading` | New York Regular | 17 | `.body` | — | lineSpacing 6 (≈1.45) | 0 | Steps on detail, Chef answers, technique guides, empty-state body |
| `readingLarge` | New York Regular | 22 | `.title2` | — | lineSpacing 7 | 0 | Cooking-mode step text (calm, not bold — DIRECTION ban #10) |
| `rowTitle` | SF Pro Semibold | 17 | `.headline` | — | default | 0 | Recipe/pantry/shopping row titles |
| `body` | SF Pro Regular | 17 | `.body` | — | default | 0 | General UI text, field input |
| `callout` | SF Pro Regular | 16 | `.callout` | — | default | 0 | Secondary descriptions in rows |
| `button` | SF Pro Semibold | 17 | `.headline` | — | default | 0 | All button labels |
| `meta` | SF Pro Regular | 15 | `.subheadline` | — | default | 0 | Meta lines ("20 dk · 2 kişi · kolay" — numbers in `numeralS`) |
| `footnote` | SF Pro Regular | 13 | `.footnote` | — | default | 0 | Legal, helper text under fields |
| `kicker` | SF Pro Semibold, **uppercase with `tr_TR`** | 12 | `.caption` | — | default | +0.8 (≈6.5%) | Section kickers ("ELİNDEKİYLE"), Chef label, "EN AVANTAJLI" |
| `caption` | SF Pro Regular | 12 | `.caption` | — | default | 0 | Image credits, tiny helper only; minimum text size in the app |

`caption2` (11pt) is not used. No text smaller than 12pt at Large.

### 2.4 Swift shape (for Phase 3)

```swift
enum TypeRole { case display, title1, title2, numeralXL, numeralL, numeralM, numeralS,
                lede, reading, readingLarge, rowTitle, body, callout, button, meta, footnote, kicker, caption }
extension View { func typeStyle(_ role: TypeRole) -> some View }   // applies font, tracking,
                                                                   // lineSpacing, cap, tnum
```

- Archivo roles: a `ViewModifier` with `@ScaledMetric(relativeTo:)` (same pattern as the existing
  `ScaledSystemFont` in `AccessibilitySupport.swift`) → `Font.custom(name, fixedSize: min(scaled, cap))`
  plus `.monospacedDigit()` for numeral roles.
- System roles: `Font.system(style, design: .serif|.default, weight:)`; no `.system(size:)`
  without a text style (123 current call sites of `.system(size:` are audited during
  migration; glyph-only uses go through `scaledFont(size:relativeTo:maximum:)`, keep).
- `kicker` text is uppercased in code with `.uppercased(with: Locale(identifier: "tr_TR"))`,
  never with `.textCase(.uppercase)` (which is not Turkish-aware for i/İ).
- **Fallback:** if `UIFont(name:)` returns nil (font missing), Archivo roles fall back to
  `.system(style, weight: .heavy).width(.condensed)` (iOS 16+) and a `assertionFailure` fires in
  DEBUG. UI tests catch it via a screenshot diff, not a crash.

### 2.5 Numerals

- Tabular (`tnum`) for every numeral role: `.monospacedDigit()` on the Archivo `Font`; if CI
  screenshots show proportional digits (timer jitters), fall back to a `UIFontDescriptor` with
  `.featureSettings [[.type: kNumberSpacingType, .selector: kMonospacedNumbersSelector]]`.
- Turkish formatting always: `1,5 kg`, `20 dk`, `₺49,99` via `FormatStyle` with
  `Locale(identifier: "tr_TR")` (English locale follows its own).
- Fractions "5/6": set as three runs (`5` ink, `/` inkSoft, `6` ink) in the same role; never the
  `frac` feature (it shrinks digits).
- Changing numbers animate with `.contentTransition(.numericText())` (iOS 17) under
  `Motion.count`; Reduce Motion → `.opacity`.

### 2.6 Line length and AX behaviour

- Reading roles: max measure **600pt** (`Theme.readingWidth`, *new*) ≈ 65 characters at 17pt
  New York. On iPhone the screen is narrower than that, so it only matters on iPad.
- Headline roles: `lineLimit(3)` at Large, `nil` at AX sizes; never truncate a recipe name with
  an ellipsis on the detail screen.
- At `dynamicTypeSize.isAccessibilitySize`:
  - Rows switch to `AdaptiveStack` (keep) vertical: plate on top-left at `plateM`, text below.
  - Meta lines wrap to one item per line; dot separators disappear.
  - Contents-list dot leaders disappear; count moves under the category name.
  - Match mark: dots wrap onto a second line (max 6 per line) instead of shrinking.
  - Numeral roles hit their caps; `numeralXL` timer uses `minimumScaleFactor(0.6)` single line.
  - Bottom action bar buttons stack vertically, full width.
- Never clip: no fixed heights on text containers; use `minHeight`.

---

## 3. Space, layout, shape

### 3.1 Spacing scale (4-pt)

Swift: `enum Space` (*new*) in `Theme.swift`. Only these values appear as padding/spacing in
screen code.

| Token | pt | Typical use |
|---|---|---|
| `Space.s1` | 4 | Dot gaps in match mark, icon–text gap in tight labels |
| `Space.s2` | 8 | Kicker → content, meta item gap |
| `Space.s3` | 12 | Row vertical padding, plate → text gap (small) |
| `Space.s4` | 16 | Plate → text gap, field padding, compact margin |
| `Space.s5` | 20 | Standard screen margin |
| `Space.s6` | 24 | Between related blocks inside a section |
| `Space.s8` | 32 | Small section gap |
| `Space.s10` | 40 | Section gap (default) |
| `Space.s12` | 48 | Masthead → first section |
| `Space.s16` | 64 | iPad page gutter, end-of-scroll breathing room |

Named layout constants (*new*, in `Layout.swift` next to `readableWidth`):

| Constant | Value | Note |
|---|---|---|
| `Theme.screenMargin` | 20 (16 when container width < 390, i.e. iPhone SE/mini) | resolved by a `screenMargin()` modifier reading the container width, no `UIScreen` |
| `Theme.sectionGap` | `Space.s10` (40) | between sections on a scrolling screen |
| `Theme.rowPadding` | `Space.s3` (12) vertical | list rows; min row height 56 (≥ 44 hit) |
| `Theme.readableWidth` | 720 | keep — screen column on regular width |
| `Theme.readingWidth` | 600 | *new* — max text measure for reading roles |
| `Theme.hairline` | `1 / displayScale` | *new* — use `@Environment(\.displayScale)` |
| `Theme.minHit` | 44 | *new* — every tappable control |

### 3.2 Grid

- **iPhone (compact):** 4 columns, margin 20 (16 on < 390), gutter 16. Text left-aligned;
  no centred screens (empty states included). Plates bleed past the trailing/top margin (§3.6).
- **iPad (regular):** screen root keeps `.readableContentWidth()` (keep) for lists/forms.
  Two-page spreads (recipes, home) use `NavigationSplitView` or a 2-column `HStack`: 12-column
  grid, margin 40, gutter 24, each "page" ≤ 600 text measure.
  **Image exception:** `PlateImage(.hero)` and `SofraImage` may extend outside the 720 column
  (they are placed in a background layer of the screen root, not inside the readable column).
  Text never leaves the column.
- `AdaptiveGridColumns` (keep) remains only for the few true grids left (counter shelf on iPad,
  collections); most current grids become lists.

### 3.3 Radius

Swift: `enum Radius` (*new*). The direction is square print; corners are an exception.

| Token | pt | Use |
|---|---|---|
| `Radius.none` | 0 | Default for everything: images in rows, sections, toasts' edges on iPhone full-width strips, offline strip |
| `Radius.control` | 6 (continuous) | Buttons, text fields, stepper, plan option, user chat message, toast block |
| circle | `Circle()` | Plates, match dots, checkbox, radio, placeholder plate |
| system | — | Sheets, menus, alerts, tab bar (do not override `presentationCornerRadius`) |

No `Capsule()` anywhere in content (90 current call sites). No concentric nesting needed
because containers never nest.

### 3.4 Rules (hairlines)

| Style | Spec | Use |
|---|---|---|
| `Rule.hair` | 1px (`Theme.hairline`), `rule` | Between list rows (inset to text leading), under nav bar when scrolled |
| `Rule.section` | 1px, `ink` | Full-width over-rule of `SectionHeader.kicker` |
| `Rule.heavy` | 2pt, `ink` | Over-rule of `SectionHeader.headline`, masthead top |
| `Rule.double` | 1px + 2pt gap + 1px, `ink` | Paywall price block top only (newspaper "box score") |
| `Rule.category` | 2pt, category tint, 24pt long | Under contents-list counts / category kicker |
| `Rule.chef` | 2pt vertical, `cobalt` | Leading edge of Chef answers |

Swift: `struct Rule: View` (*new*) with `style` + `axis`; replaces ad-hoc `Divider()` styling.

### 3.5 Elevation

**None.** Levels: 0 = everything. System surfaces (sheets, menus, alerts, nav/tab bars, iOS 26
Liquid Glass) keep their own material/shadow — we neither add nor remove. Removed: `softShadow`,
`cardSurface`, every `.shadow(` (14 sites), coloured button shadow. A floating element (toast)
separates by `ink` fill, not by shadow.

### 3.6 Imagery containers

| Token | Size | Content | Where |
|---|---|---|---|
| `Plate.xs` | 40 | ingredient cut-out | shopping row, chat ingredient mention |
| `Plate.s` | 56 | ingredient cut-out | pantry row, counter shelf item |
| `Plate.m` | 72 | dish `tabak` cut-out | recipe row (DIRECTION 64–72) |
| `Plate.l` | 160 | dish cut-out | Chef suggestion, planner day, iPad list header |
| `Plate.hero` | 110% of container width, offset so 15–30% bleeds off trailing/top | dish cut-out | Home masthead, recipe detail on iPad left page |
| `SofraImage` | full width, 1:1, edge-to-edge (`Radius.none`) | `sofra` scene | Recipe detail hero (iPhone), collection |

- Plates scale with Dynamic Type up to 1.3× via `@ScaledMetric(relativeTo: .body)`, then stop.
- Cut-outs are drawn as-is (alpha) and also clipped by `Circle()` as a guard; no border, no shadow.
- **No image:** placeholder plate = 1pt `ruleStrong` circle + first letter of the title in
  `title2` Archivo, `inkSoft`. Never a symbol, emoji or tint fill.
- **Transitional rule (until the photo set exists):** the current flat illustrations
  (`recipe-<id>`, `ing-<slug>`) are shown inside the same circle, `scaledToFill`. Same API, so the
  asset swap is invisible to screen code.
- Text is never placed on an image. No gradient scrims.
- User photos (scan, dish analysis): `Radius.none`, aspect-fit, no filter.

### 3.7 Iconography

- SF Symbols only, `.symbolRenderingMode(.monochrome)`, colour `ink` (primary actions) or
  `inkSoft` (secondary). Never coloured, hierarchical, palette or multicolour (2 current sites).
- Weight matches adjacent text: `.regular` with body/meta, `.medium` with `rowTitle`/`button`,
  `.semibold` max. Size follows the text style (`.imageScale(.medium)` or `scaledFont`).
- Outline variants in content (`cart`, `refrigerator`); `.fill` only where the system does it
  (selected tab item).
- No icon in a coloured circle; no icon for time/servings/difficulty (they are words + numerals).
- Icon-only buttons: 44×44 hit area, `accessibilityLabel` required.
- Allowed functional symbols list (keep small): `plus`, `minus`, `xmark`, `checkmark`,
  `magnifyingglass`, `barcode.viewfinder`, `camera`, `mic`, `doc.text.viewfinder`, `cart`,
  `refrigerator`, `book`, `house`, `timer`, `ellipsis`, `chevron.right`, `arrow.uturn.backward`,
  `exclamationmark.circle`, `wifi.slash`, `heart`/`heart.fill` (favourite — the one fill toggle).

### 3.8 Motion tokens

Character: "lid settling" — short, decisive, damped; no bounce. Swift: `enum Motion` (*new*) in
`Motion.swift`, each token exposes `animation(reduceMotion:)`.

| Token | Animation | Moves | Reduce Motion substitute |
|---|---|---|---|
| `Motion.press` | `.easeOut(duration: 0.12)` | opacity 1 → 0.6 (buttons, rows). **No scale.** | same (opacity only already) |
| `Motion.state` | `.easeOut(duration: 0.18)` | checkbox fill, filter underline slide, toggle | `.linear(duration: 0.12)` opacity |
| `Motion.appear` | `.easeOut(duration: 0.24)` | sheet content, toast in (opacity + 8pt rise) | opacity only, 0.2 |
| `Motion.settle` | `.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.28)` | item "sits" into pantry/list (2pt drop + opacity) + `.sensoryFeedback(.success)` | opacity only; haptic kept |
| `Motion.strike` | `.easeOut(duration: 0.28)` | shopping strike-through draws leading → trailing (`trim`) | line appears with 0.15 fade |
| `Motion.count` | `.easeOut(duration: 0.24)` + `.contentTransition(.numericText())` | match/progress numerals | `.opacity` transition |
| `Motion.plateTurn` | scroll-linked (`scrollTransition` / `visualEffect`), no timing | detail plate rotates up to 8° and scales to 0.92 over the first 240pt of scroll | **off** |
| `Motion.hero` | `.easeOut(duration: 0.28)` + `matchedTransitionSource`/`navigationTransition(.zoom)` on iOS 18+, plain push on iOS 17 | plate from row into detail | plain push, no zoom |

Removed: `staggeredAppear` (31 sites), `railScrollTransition` (5), `shimmering` (2 → static
`SkeletonBlock`), `FoodHopAnimation` (9 → `LoadingLine`), every `.spring(...)` (35 sites) and
`scaleEffect` press (10). No infinite animations on any screen except the system
`ProgressView` and the timer's own ticking numerals.

---

## 4. Accessibility baseline (applies to every component)

- Hit target ≥ 44×44 (`Theme.minHit`); `expandedHitArea` (keep) for small glyph buttons.
- Every component works at AX5 (§2.6) and in both appearances.
- VoiceOver: composite rows are one element (`.accessibilityElement(children: .combine)` or an
  explicit label), with actions exposed via `.accessibilityAction(named:)`; headers carry
  `.isHeader`; selected states carry `.isSelected`; numerals read as words through the label
  ("6 malzemeden 5'i elinde"), not "5 slash 6".
- `accessibilityIdentifier` on everything a UI test taps (names in the screen specs).
- Increase Contrast (`colorSchemeContrast == .increased`): `rule` → `ruleStrong`, `inkSoft` →
  `ink` for meta text. (Token-level, implemented once in `Theme.swift`.)
- Bold Text: system roles follow automatically; Archivo roles already heavy — no change.

---

## 5. Components

Format: **Swift name** (file) · status · replaces. Anatomy in ASCII, then sizes, states, tokens,
accessibility.

### 5.1 Buttons

```
Primary            Secondary           Text            Destructive (text)     Icon
┌──────────────┐   ┌──────────────┐
│  Tarifi aç   │   │  Listeye ekle│    Hepsini gör      Dolaptan çıkar          [ + ]
└──────────────┘   └──────────────┘    (cobalt)         (accent)               44×44
 accent fill        1pt ink border
```

| | Primary | Secondary | Text | Destructive | Icon |
|---|---|---|---|---|---|
| Swift | `PrimaryButtonStyle` (keep name, **new body**) | `SecondaryButtonStyle` (keep name, **new body**) | `TextButtonStyle` *new* | `TextButtonStyle(role: .destructive)` | `IconButtonStyle` *new* |
| Height | min 52, full width in bars; hugging (min width 120) inline | min 52 | min 44 | min 44 | 44×44 |
| Shape | `Radius.control` | `Radius.control`, 1pt `ink` border | none | none | none |
| Label | `button`, `onAccent` | `button`, `ink` | `button`, `cobalt` | `button`, `accent` | glyph `.medium`, `ink` |
| Pressed | fill `accentPressed` + `Motion.press` | fill `raised` | `accentPressed`/opacity 0.6 | `accentPressed` | opacity 0.6 |
| Disabled | fill `ruleStrong`, label `paper`/`onAccent` | border+label `ruleStrong` | `ruleStrong` | `ruleStrong` | `ruleStrong` |
| Loading | label → `ProgressView().tint(onAccent)`, width kept, not re-tappable | same with `ink` tint | — | — | — |

Rules: one Primary per screen. Destructive actions always confirm with
`confirmationDialog` using `role: .destructive` (system red there is fine — it is system UI).
Label is verb-first Turkish ("Dolaba ekle"). VoiceOver: label = visible text; loading adds
`.accessibilityValue("Yükleniyor")`. No icons inside primary/secondary labels unless the screen
spec asks (then leading, `.medium`).

### 5.2 Tab bar

- System `TabView` (keep the 5 tabs in `NeYesemApp.swift`). iOS 26: default Liquid Glass; iOS 17:
  standard opaque bar with `paper` background and top `rule` hairline.
- Selected tint `cobalt` (via `AccentColor`), unselected `inkSoft`
  (`UITabBar.appearance().unselectedItemTintColor`, keep). Labels SF Pro system.
- "Ekle" tab: same style as others — no coral, no bigger glyph (currently `plus.circle.fill`;
  use `plus.circle`, system fills when selected).
- The custom floating pill tab bar, if any screen still draws one, is removed.

### 5.3 Navigation / headers (three variants)

| Variant | Where | Spec |
|---|---|---|
| `nav.large` | Tab roots (Tarifler, Dolabım, Alışveriş, Profil) | System large title, font Archivo `title1` via `UINavigationBarAppearance.largeTitleTextAttributes` + `UIFontMetrics(forTextStyle: .largeTitle)`; inline title SF Pro Semibold 17. Scroll-edge: transparent; scrolled: `paper` background + `rule` shadow line (iOS 17). iOS 26: leave glass default, only fonts/colours. |
| `nav.inline` | Pushed screens (detail, settings, guides) | Inline title SF Pro Semibold, `ink`; back button system, tint `ink`. Recipe detail: title hidden until the in-content `display` title scrolls away. |
| `Masthead` *new* | Home only | No nav title. Top: `Rule.heavy`, then kicker row (`kicker`: "SALI · 8 ARALIK" left, profile icon button right), `Space.s4`, then the dish `display` + `MatchMark(.large)` beside `Plate.hero` bleeding top-right. |

`Theme.applyAppearance()` (keep name) is rewritten: Archivo large title, SF title, no serif.

### 5.4 List rows

All rows: `paper` background (no card), `Rule.hair` separator inset to text leading, min height
56, vertical padding `Space.s3`, screen margins from `Theme.screenMargin`. Pressed: row content
opacity 0.6 (`PressableRowStyle` *new*, replaces `PressableCardStyle`). Swipe actions: system
`swipeActions`, tint `accent` for delete, `cobalt` for secondary.

**RecipeRow** (`Views/Components.swift`, keep name, new body)
```
(plate 72)  Menemen                          5/6
            20 dk · 2 kişi · kolay           ●●●●●◌
```
- Leading `PlateImage(.m)`; `Space.s4`; title `rowTitle` `ink`, 2 lines max (AX: unlimited);
  meta line `meta` `inkSoft` with numerals in `numeralS`; trailing `MatchMark(.compact)`.
- AX: vertical stack (plate, title, meta, match mark left-aligned).
- VO: one element: "Menemen, 20 dakika, 2 kişilik, kolay, 6 malzemeden 5'i elinde, eksik: süt".
  Action "Tarifi aç" (default), custom action "Favorilere ekle".

**PantryRow** (replaces `InventoryRow`, `Views/InventoryView.swift`)
```
(plate 56)  Domates                    2 gün   ·   4 adet
```
- Name `body` `ink`; freshness word + numeral right-aligned: `mustard` for ≤ 2 days ("2 gün",
  "yarın"), `accent` for expired/today ("bugün", "geçti"), `inkSoft` otherwise; the word always
  present (colour not the only signal). Amount `numeralM` tabular, `ink`.
- Tap → edit sheet; swipe → delete (confirm only for bulk). `QuantityStepper` appears in the
  edit sheet, not inline (keeps rows calm).
- VO: "Domates, 4 adet, 2 gün içinde tüketilmeli".

**ShoppingRow** (in `Views/ShoppingView.swift`)
```
( ○ )  Süt                                  1 L
( ● )  ~~Yumurta~~                          10
```
- Leading checkbox: 24pt circle, unchecked 1.5pt `ruleStrong` ring, checked `ink` fill +
  `checkmark` in `onInk`; 44×44 hit. Optional `PlateImage(.xs)` after checkbox only if the
  screen spec wants it. Name `body`; quantity `numeralS`.
- Checked: text → `inkSoft`, strike-through drawn with `Motion.strike`, row moves to "Alındı"
  group after 0.6s (no move under Reduce Motion — it stays, greyed, until list refresh).
- VO: checkbox merged into the row; trait `.isButton`; value "alındı"/"alınmadı";
  `accessibilityAction` toggles.

### 5.5 MatchMark (`Views/MatchMark.swift`, *new*; replaces `AvailabilityBadge`)

```
.large                       .compact            .inline
5/6                          5/6                 5/6 elinde
●●●●●◌  eksik: süt           ●●●●●◌
```
- Numeral: `numeralL` (large) / `numeralM` (compact) / `numeralS` + word (inline); `have` and
  `total` in `ink`, slash in `inkSoft`. All-have: numeral plus word "tamam" in `olive` (large only).
- Dots: one per **required** ingredient (optional ones excluded). Have = filled `ink` circle;
  missing = 1.5pt **dashed** `accent` ring (dash 2/2). Size 10pt (large) / 6pt (compact), gap
  `Space.s1`. > 10 required ingredients: show the first 10 dots + `numeralS` "+3" in `inkSoft`.
- Large variant may append "eksik: süt, yumurta" in `meta`, `accent`, max 2 names + "+1".
- Grey-scale test (DIRECTION checklist #6): fill vs dashed ring must read without colour.
- Animation: numeral `Motion.count` when the pantry changes; dots cross-fade.
- VO: single element, label "6 malzemeden 5'i elinde", value "eksik: süt". Never read the dots.

### 5.6 PlateImage (`Design/Illustrations.swift`, *new*; replaces `IllustrationTile`, `IngredientThumbnail`, `RecipeThumbnail`, `RecipeArtwork`, `CategoryArtwork`)

- `PlateImage(recipe:size:)`, `PlateImage(ingredient:size:)`; sizes from §3.6.
- Resolves the asset through `Illustration.recipe(_:)` / `Illustration.ingredient(_:)` (keep);
  missing → placeholder plate (ring + initial).
- `.hero` variant takes a `bleed: Edge.Set` (default `[.top, .trailing]`) and a bleed fraction
  0.15–0.30; it is laid out in the screen root background layer so it can leave the readable
  column on iPad.
- `accessibilityHidden(true)` always (the row/title carries the name).
- `Motion.plateTurn` is applied by the detail screen, not by the component.

### 5.7 SectionHeader (`Views/Components.swift`, *new*; replaces `SectionHeading`, `AisleHeading`)

Five variants; **the same variant may not appear twice in a row on a screen** (DIRECTION §10).

| Variant | Anatomy | Use |
|---|---|---|
| `.kicker` (default) | `Rule.section` full width → `Space.s2` → `KICKER` (`kicker`, `inkSoft`) left, optional trailing `TextButton` ("Hepsi") or `numeralS` count | Most sections, shopping aisles |
| `.headline` | `Rule.heavy` → `Space.s3` → `title2` Archivo `ink`, optional `meta` subline | The screen's primary section (max one per screen) |
| `.numbered` | `numeralM` "01" in `accent` + `Space.s3` + `rowTitle` title, `Rule.hair` under | Recipe detail "Malzemeler", "Hazırlanış"; onboarding steps |
| `.inline` | `kicker` text only, no rule | Inside sheets/forms |
| `.category` | category name `title2` + `Rule.category` under in category tint | Top of a category recipe list |

`Masthead` (§5.3) is the sixth heading form, Home only. Every variant carries `.isHeader`.
No SF Symbol in any header (current `symbol:` parameter is dropped).

### 5.8 ContentsList (`Views/ContentsList.swift`, *new*; replaces `HomeCategoryTile`, `RegionTile`, `CategoryChip` grids)

```
Çorba ································· 34
─────────────────────────────────────────
Kahvaltı ······························ 41
```
- Row: name `lede` (New York 19) `ink`; dot leader = repeating "·" in `rule` colour filling
  the gap (drawn with `Canvas`, decorative, hidden from VO); count `numeralM` in the category
  tint (or `inkSoft` for regions without a tint). `Rule.hair` between rows; min height 52.
- Optional leading number ("01 …") when the screen spec wants a numbered index.
- Pressed: opacity 0.6. AX: leader hidden, count drops below the name.
- VO: "Çorba, 34 tarif", trait `.isButton`.

### 5.9 Filters: FilterWordBar (`Features/Discovery/FilterWordBar.swift`, *new*; replaces `DiscoveryFilterChip`, `TagChip`, `RecipeTagCloud`)

```
Hepsi   Elindekiyle   30 dk altı   Vejetaryen   Tatlı
        ‾‾‾‾‾‾‾‾‾‾‾
```
- Horizontal `ScrollView` of words, `button` role in SF Pro; unselected `inkSoft`, selected `ink`
  + 2pt `ink` underline (matched-geometry slide, `Motion.state`). Spacing `Space.s5`; each word
  44pt tall hit area. Leading/trailing inset = screen margin.
- Multi-select filters (in `RecipeFilterSheet`) use the checkbox row pattern from ShoppingRow
  inside the sheet, not chips.
- VO: each word is a button with `.isSelected`; the bar has `accessibilityLabel("Filtre")`.

### 5.10 QuantityStepper (`Views/QuantityStepper.swift`, *new*; replaces `InventoryAmountStepper`, `RecipeServingsStepper`)

```
┌────┬────────┬────┐
│ −  │   4    │ +  │   kişi
└────┴────────┴────┘
```
- Height 44; 1pt `ruleStrong` border, `Radius.control`, internal `Rule.hair` separators;
  minus/plus are 44×44 `IconButtonStyle`; value `numeralM` tabular centred, min width 56;
  unit word after in `meta` `inkSoft`.
- At min/max the glyph turns `ruleStrong` and is disabled. Value change: `Motion.count` +
  `.sensoryFeedback(.selection)`.
- VO: one adjustable element (`.accessibilityAdjustableAction`), label "Porsiyon", value
  "4 kişi".

### 5.11 InlineTimer (`Views/CookingComponents.swift`, *new*; replaces `TimerRing`, `StepTimerCard`; `RunningTimersStrip` restyled)

```
12:30                         (numeralXL, cobalt while running)
━━━━━━━━━━━━━━━━──────────    (2pt progress hairline: cobalt elapsed / rule remaining)
Duraklat    +1 dk    Sıfırla  (TextButtons)
```
- States: idle (`ink` numerals, "Başlat" text button), running (`cobalt`), paused (`ink` +
  kicker "DURDU"), done (`accent` numerals "0:00" + kicker "HAZIR" + `.sensoryFeedback(.warning)`
  + Live Activity alert). No ring, no card; it sits in the step's text column.
- `RunningTimersStrip`: one line per timer — step label `meta` + `numeralM` time in cobalt —
  separated by `Rule.hair`, pinned in the cooking-mode bottom inset.
- Progress hairline updates once per second with no animation (no Reduce Motion issue).
- VO: `.updatesFrequently`, label "Zamanlayıcı", value "12 dakika 30 saniye kaldı"; actions
  Başlat/Duraklat/1 dakika ekle.
- Live Activity / Dynamic Island: step number + time in Archivo, `cobalt` (fonts must be in the
  widget target, §8.3).

### 5.12 Cooking step (`Views/CookingComponents.swift`, *new* `CookingStep`)

- Top half: `numeralXL` step number in `ink` + "/7" `numeralL` `inkSoft`; below,
  `readingLarge` New York step text; quantities and durations inside the text in `accent`
  (`AttributedString` runs). `CookingProgressBar` → a 2pt `Rule` progress segment row at top.
- Always dark (§1.1). iPad landscape: number + timer left, text right.

### 5.13 Text field and search

```
Miktar                        (label: footnote Semibold, ink)
┌──────────────────────────┐
│ 2 su bardağı             │  (raised fill, 1pt ruleStrong border, Radius.control, min h 48)
└──────────────────────────┘
Ölçüyü yaz, biz çeviririz.    (footnote, inkSoft)  — error: accent + exclamationmark.circle
```
- Swift: `NYTextFieldStyle` *new* (`TextFieldStyle`). Padding `Space.s4` horizontal.
- States: default; focused → 2pt `cobalt` border; error → 1pt `accent` border + message in
  `accent` with glyph (not colour-only); disabled → text `inkSoft`, border `rule`.
- Placeholder `inkSoft` (4.81:1 on raised — passes).
- **Search:** system `.searchable` (keep; 5 sites) with `AccentColor` cobalt. A custom inline
  search field (e.g. in quick add) uses `NYTextFieldStyle` + leading `magnifyingglass` `inkSoft`
  + trailing clear button 44×44.
- VO: the visible label is the accessibility label; error message is announced on submit
  (`AccessibilityNotification.Announcement`).

### 5.14 Empty / error / offline

**EmptyBlock** (`Views/Components.swift`, replaces `EmptyStateView` body, keep name as alias)
```
(placeholder plate 72, ruleStrong ring)
Dolabın boş görünüyor            title1 Archivo, ink, left-aligned
Bir fotoğraf çek, ne olduğunu    reading, inkSoft, ≤ readingWidth
biz yazalım.
[ Fotoğrafla ekle ]  Elle ekle   Primary (or Secondary if the screen has one) + TextButton
```
- Left-aligned, top-third of the free space, never centred. No symbol, no `FoodHopAnimation`.
- `.error` variant: kicker "BİR SORUN ÇIKTI" in `accent` above the title; action "Tekrar dene"
  (Secondary). Copy says what happened and what still works.
- `.offline` variant: kicker "ÇEVRİMDIŞI" `inkSoft`; replaces `OfflineNoticeCard`.

**OfflineBanner** (keep name, new body): full-width strip at the top safe-area inset, `ink`
fill, `onInk` text `meta`: "İnternet yok — dolabın ve tariflerin burada." `Radius.none`, height
≥ 44, leading `wifi.slash` glyph. Appears with `Motion.appear`. VO announces once.

**SkeletonBlock** *new* (replaces `shimmering`): static `raised` rectangles at the size of the
text lines they stand for, `Radius.none`, no animation. Used only where load > 300 ms is
expected (Chef, dish analysis, import).

**LoadingLine** *new* (replaces `FoodHopAnimation`): kicker-style text "BAKIYORUM…" `inkSoft`
+ system `ProgressView()` tinted `ink`, left-aligned.

### 5.15 Toast / banner (`Views/Toast.swift`, *new*)

```
┌──────────────────────────────────────────┐
│ 3 malzeme alışveriş listesine eklendi  Geri al │   ink fill, onInk text
└──────────────────────────────────────────┘
```
- Bottom, above tab bar / bottom action bar, inset by screen margin, `Radius.control`, padding
  `Space.s4`; text `meta` `onInk`; optional action as underlined `button` text in `onInk`.
- Duration 4 s, extended to 8 s when VoiceOver is running; swipe down to dismiss; posts an
  accessibility announcement. One toast at a time (new replaces old).
- Motion: `Motion.appear` in, opacity out. No shadow.

### 5.16 Sheets

- System sheets: `.presentationBackground(Color.raised)`, `.presentationDragIndicator(.visible)`,
  detents per screen spec (`.medium, .large` default). Do not override corner radius.
- Content: title `title2` (`SectionHeader.inline` for sub-sections), body on `raised` — every
  text token above passes on `raised`. Fields inside sheets use `paper` fill instead of `raised`
  (so they stand off the sheet) with the same `ruleStrong` border.
- One Primary in a sheet's bottom action bar.

### 5.17 Bottom action bar (`Views/Components.swift`, *new* `BottomActionBar`)

- In `safeAreaInset(edge: .bottom)`, `paper` background (or `raised` inside sheets), top
  `Rule.hair`, padding `Space.s4` vertical / screen margin horizontal; one Primary, optionally a
  TextButton to its left. AX sizes: stacked vertically. `.readableContentWidth()` applied.

### 5.18 Paywall plan selector (`Features/Premium/PaywallComponents.swift`, `PlanOption` replaces `PlanOptionRow`)

```
┌───────────────────────────────────────┐  selected: 2pt ink border, raised fill
│ (●) Yıllık              EN AVANTAJLI  │  kicker in accent (text, no pill)
│     ₺599 / yıl          ₺49,92 / ay   │  price numeralL; per-month numeralS inkSoft
└───────────────────────────────────────┘
┌───────────────────────────────────────┐  unselected: 1pt ruleStrong border, paper fill
│ ( ) Aylık                             │
│     ₺69 / ay                          │
└───────────────────────────────────────┘
```
- Stack of options with `Space.s3` gap; radio = 22pt circle (1.5pt `ruleStrong` ring; selected
  `ink` ring + 10pt `ink` dot). Whole option is the hit area (min 72 high).
- Prices come from StoreKit (`displayPrice`), never hard-coded; per-month figure only if
  StoreKit provides the data to compute it honestly.
- Paywall headline `display`; feature list = `Rule.hair`-separated rows with `checkmark` in
  `olive` + `body` text (replaces `OliveCheckLabelStyle` look, symbol keeps text pairing).
- CTA = the screen's one Primary in `BottomActionBar`; legal footer `footnote` `inkSoft` with
  TextButtons for terms/privacy/restore.
- VO: each option one element, `.isSelected`, label "Yıllık, yılda 599 lira, ayda 49,92 lira,
  en avantajlı".

### 5.19 Chef chat (`Features/Chef/ChefChatView.swift`, `ChefChatBubble` restyled)

```
                         ┌──────────────────────────┐
                         │ Elimde tavuk ve pirinç var│   user: raised fill, Radius.control,
                         └──────────────────────────┘   body ink, trailing, max 80% width
┃ ŞEF                                                   chef: no bubble; 2pt cobalt Rule.chef
┃ Tavuklu pilav yapabilirsin. 4 kişilik için            on the leading edge, kicker "ŞEF"
┃ 2 su bardağı pirinç…                                  cobalt (first message in a run),
                                                        reading (New York) ink
```
- Recipe suggestions inside an answer: `RecipeRow` (no container) separated by `Rule.hair`.
- Typing indicator: `LoadingLine` with text "YAZIYOR…" (no bouncing dots).
- Error inside chat: `accent` kicker "GÖNDERİLEMEDİ" + TextButton "Tekrar dene" under the user
  message.
- AI disclosure line (`footnote`, `inkSoft`) stays wherever the AI spec requires it.
- No sparkle symbol, no plum/purple — Chef's colour is cobalt.
- VO: each message one element; label prefix "Sen:" / "Şef:".

### 5.20 Counter shelf (Home "Dolabında bekleyenler"; replaces `WaitingItemRow`)

- Horizontal row of `PlateImage(.s)` ingredient cut-outs on paper, no tiles; under each: name
  `meta` `ink` (1 line) and days `numeralS` in `mustard`/`accent` + word. Spacing `Space.s5`.
  iPad: wraps via `AdaptiveGridColumns`. VO: "Domates, 2 gün kaldı".

---

## 6. Screen-level composition rules (for screen specs)

- Section rhythm: no two consecutive sections with the same `SectionHeader` variant or the same
  content pattern (row list, shelf, contents list, sofra image).
- Card vs list vs full-bleed: **never card**; lists for collections of things; full-bleed
  `SofraImage` only for recipe detail hero and collections; `Plate.hero` only Home masthead and
  iPad detail.
- Primary button: one per screen, in the `BottomActionBar` or directly under the masthead.
- Empty/loading/error/offline variants are mandatory per screen (§5.14).

---

## 7. Token → Swift mapping summary

| Token / component | Swift symbol | File | Status |
|---|---|---|---|
| Colours §1.1 | `Color.paper/raised/ink/inkSoft/rule/ruleStrong/accent/accentPressed/onAccent/onInk/cobalt/olive/mustard` | `Design/Theme.swift` | mixed (see §1.1) |
| Category tints | `RecipeCategory.tint` | `Design/Theme.swift` | change values |
| Type roles | `TypeRole`, `View.typeStyle(_:)` | `Design/Typography.swift` | new |
| Spacing | `Space.s1…s16` | `Design/Theme.swift` | new |
| Layout constants | `Theme.screenMargin/sectionGap/rowPadding/readingWidth/hairline/minHit`, `Theme.readableWidth` | `Design/Layout.swift` | new / keep |
| Radius | `Radius.none/control` | `Design/Theme.swift` | new |
| Rules | `Rule` view (`hair/section/heavy/double/category/chef`) | `Design/Rule.swift` | new |
| Motion | `Motion.press/state/appear/settle/strike/count/plateTurn/hero` | `Design/Motion.swift` | new |
| Buttons | `PrimaryButtonStyle`, `SecondaryButtonStyle`, `TextButtonStyle`, `IconButtonStyle`, `PressableRowStyle` | `Design/Theme.swift` → `Design/Buttons.swift` | keep×2 (new body) / new×3 |
| Plate | `PlateImage`, `Plate` sizes, `SofraImage` | `Design/Illustrations.swift` | new |
| Components §5 | `MatchMark`, `SectionHeader`, `Masthead`, `ContentsList`, `FilterWordBar`, `QuantityStepper`, `InlineTimer`, `CookingStep`, `NYTextFieldStyle`, `EmptyBlock`, `SkeletonBlock`, `LoadingLine`, `Toast`, `BottomActionBar`, `PlanOption`, `PantryRow` | `Views/…`, `Features/…` (frontend-engineer) | new |
| Kept as-is | `Color(light:dark:)`, `UIColor(hex:)`, `Illustration` lookup, `readableContentWidth()`, `AdaptiveGridColumns`, `scaledFont(...)`, `expandedHitArea(_:)`, `AdaptiveStack` | `Design/*` | keep |

---

## 8. Migration plan

### 8.1 Every existing token/component → new (usage counts: occurrences / files, grep over `App/Sources`, `Widgets`, `WatchApp` on 2026-12-08; regex counts are approximate where the name is generic)

| Existing | Uses | → New | Action |
|---|---|---|---|
| `Color.paper` | 41 / 23 | `paper` | value change only |
| `Color.card` | 41 / 27 | — (`paper`; content loses its container) | deprecated alias → `paper`, then remove |
| `Color.well` | 41 / 25 | `raised` | rename (deprecated alias) |
| `Color.ink` | 191 / 60 | `ink` | value change |
| `Color.inkSoft` | 214 / 59 | `inkSoft` | value change |
| `Color.rule` | 35 / 25 | `rule` (+ `ruleStrong` where it bounds a control) | value change; audit field borders |
| `Color.tomato` | 218 / 66 | `accent` (fills/missing) — many decorative uses → `ink` or removed | rename + audit each site |
| `Color.tomatoDeep` | 5 / 4 | `accentPressed` | rename |
| `Color.onTomato` | 13 / 8 | `onAccent` | rename |
| `Color.olive` | 134 / 50 | `olive` (text/glyph only; fills/backgrounds removed) | value change + audit |
| `Color.amber` | 22 / 18 | `mustard` | rename |
| `Color.saffron` | 90 / 44 | `mustard` for time/freshness meaning; otherwise `ink`/`inkSoft`/remove | remove token (fails contrast) |
| `Color.plum` | 61 / 32 | `cobalt` (AI/Chef), else `ink` | remove token |
| `Color.shadowTint` | 5 / 4 | — | remove |
| `RecipeCategory.tint` | 53 / 32 | `tint` (muted values, text/stripe only) | value change + remove fill/icon uses |
| `RecipeCategory.tintLight` | 1 / 1 | — | remove |
| `RecipeCategory.gradient` | 9 / 9 | — | remove |
| `RecipeCategory.emoji` | 30 / 17 | — (UI); keep the property only if share text needs it | remove from UI |
| `Font.display(_:weight:)` | 48 / 33 | `typeStyle(.display/.title1/.title2)` or `.rowTitle` | replace, then remove |
| `Font.rounded(_:weight:)` | 15 / 12 | numeral roles or SF roles | remove |
| `design: .rounded` (inline) | 138 / 38 | SF default or Archivo numeral role | remove all |
| `design: .serif` (inline) | 26 / 22 | `reading`/`lede` (body) or Archivo headline roles (titles) | audit |
| `Font.eyebrow` | 10 / 9 | `typeStyle(.kicker)` | rename |
| `.system(size:` | 123 sites | `typeStyle` or `scaledFont(size:relativeTo:)` | audit |
| `Theme.cornerRadius` (20) | 29 / 16 | `Radius.none` (most) / `Radius.control` (objects) | remove |
| `Theme.tileRadius` (12) | 16 / 11 | `Radius.none` / circle plates | remove |
| `Theme.buttonRadius` (16) | 8 / 7 | `Radius.control` | remove |
| `RoundedRectangle(cornerRadius:` | 117 / 47 | `Radius` tokens or removed shape | audit |
| `Capsule()` | 90 / 33 | removed (pills) / `Circle` | remove |
| `Theme.tomatoGradient` | 13 / 11 | — (`accent` fill on primary only) | remove |
| `Theme.sunriseGradient` | 6 / 6 | — | remove |
| `LinearGradient` (all) | 46 / 22 | — | remove all |
| `Theme.applyAppearance()` | 1 | same name, Archivo/SF fonts, paper bar | rewrite |
| `paperBackground()` | 46 / 39 | same name: `paper` only, no glow | keep name, new body |
| `PaperBackdrop` | 9 / 8 | `Color.paper` | remove |
| `cardSurface(radius:)` | 67 / 36 | nothing (row on paper + `Rule.hair`), or `NYTextFieldStyle`/`PlanOption`/`Toast` where it is a real object | remove |
| `softShadow(strength:)` | 26 / 18 | — | remove |
| `.shadow(` | 14 / 11 | — | remove |
| `PrimaryButtonStyle` | 24 / 22 | same name, §5.1 | new body (drop `color:` parameter → callers passing a colour are audited) |
| `SecondaryButtonStyle` | 23 / 13 | same name, §5.1 | new body |
| `PressableCardStyle` | 61 / 28 | `PressableRowStyle` | rename (alias first) |
| `staggeredAppear(_:)` | 31 / 8 | — | make no-op, then delete calls |
| `railScrollTransition()` | 5 / 5 | — | make no-op, then delete |
| `shimmering(active:)` | 2 / 2 | `SkeletonBlock` | remove |
| `FoodHopAnimation` | 9 / 8 | `LoadingLine` / nothing in empty states | remove |
| `.spring(` | 35 / 22 | `Motion.*` | replace |
| `scaleEffect` (press) | 10 / 7 | `Motion.press` opacity | remove |
| `IllustrationTile` | 7 / 6 | `PlateImage` / `SofraImage` | replace |
| `IngredientThumbnail` | 16 / 15 | `PlateImage(ingredient:size:)` | replace |
| `Illustration` (enum) | 18 / 13 | keep; add `plate`/`sofra` asset names per `illustration-brief.md` | keep |
| `scaledFont`, `expandedHitArea`, `AdaptiveStack`, `readableContentWidth`, `AdaptiveGridColumns` | 8 / 10 / 65 / — | keep | keep |
| `EmptyStateView` | — | `EmptyBlock` | restyle (alias) |
| `SectionHeading` | — | `SectionHeader(.kicker…)` | replace |
| `AvailabilityBadge` | — | `MatchMark` | replace |
| `RecipeRow` | — | `RecipeRow` | new body |
| `RecipeMeta`, `RecipePills`, `MetaPill`, `RecipeInfoChip`, `RecipeTagCloud` | — | `MetaLine` (text + numerals, dot separators) | replace |
| `RecipeThumbnail`, `RecipeArtwork`, `CategoryArtwork` | — | `PlateImage` | replace |
| `TagChip`, `CategoryChip`, `DiscoveryFilterChip` | — | `FilterWordBar` | replace |
| `RecipeCard`, `HomeHeroCard` | — | `RecipeRow` / `Masthead` | replace |
| `RegionBadge`, `CategoryTag` | — | category kicker text | replace |
| `RegionTile`, `HomeCategoryTile` | — | `ContentsList` | replace |
| `FavoritesEntryCard` | — | `ContentsList` row or `SectionHeader.kicker` + TextButton | replace |
| `WaitingItemRow` | — | counter shelf item (§5.20) | replace |
| `InventoryRow` | — | `PantryRow` | replace |
| `InventoryAmountStepper`, `RecipeServingsStepper` | — | `QuantityStepper` | replace |
| `ShoppingProgressCard` | — | `numeralL` "7/12" + kicker line, no card | replace |
| `AisleHeading` | — | `SectionHeader(.kicker)` | replace |
| `TimerRing`, `StepTimerCard` | — | `InlineTimer` | replace |
| `CookingProgressBar` | — | segmented 2pt rule | restyle |
| `RunningTimersStrip` | — | restyle §5.11 | restyle |
| `ChefChatBubble`, `ChefTypingIndicator` | — | §5.19, `LoadingLine` | restyle |
| `PlanOptionRow` | — | `PlanOption` | replace |
| `PaywallHero`, `PremiumComingSoonCard`, `PremiumActiveCard` | — | `display` headline + `EmptyBlock`-style text, no card | restyle |
| `OliveCheckLabelStyle` | — | feature row §5.18 | restyle |
| `OfflineBanner`, `OfflineNoticeCard` | — | `OfflineBanner` (new body), `EmptyBlock(.offline)` | restyle / replace |
| Widget palette `wPaper…wSaffron` | `Widgets/Sources/WidgetSupport.swift` | mirror new values; `wSaffron/wAmber` → `wMustard`; add `wCobalt`, `wAccent` | change |
| `WatchPalette` | `WatchApp/Sources/WatchTheme.swift` | dark values of §1.1 on `#000000`; `tomato`→`accent`, `saffron`→`mustard`, `plum`→`cobalt`, remove `tomatoDeep` | change |
| `RecipeShareCard.Palette` (8 hard-coded hexes) | `Features/Growth/RecipeShareCard.swift` | light values of §1.1 | change |
| Region colours | `Features/Discovery/DiscoveryModels.swift` | re-measure, text/stripe only | audit |
| `AccentColor` asset | `Assets.xcassets/AccentColor.colorset` | `cobalt` light/dark | change |

### 8.2 Order (one push per step; each step compiles on its own)

Rule for every step (from `design-system-builder` §7): **add new symbols first, keep old ones as
`@available(*, deprecated, renamed:)` aliases until their last call site is gone**, so no push
breaks the build.

1. **Foundation (design-system-architect, `Design/` only):** bundle Archivo (§8.3); add all new
   tokens (`Color` new names, `TypeRole`/`typeStyle`, `Space`, `Radius`, `Rule`, `Motion`,
   `PlateImage`, button styles); add deprecated aliases (`well`→`raised`, `tomato`→`accent`,
   `onTomato`→`onAccent`, `amber`→`mustard`, `PressableCardStyle`→`PressableRowStyle`).
   *Visible change: none.*
2. **Global flip (`Design/` only, big visible jump, cheap):** change values of
   `paper/ink/inkSoft/rule/olive/tint`; `paperBackground()` without glow; new bodies for
   `PrimaryButtonStyle`/`SecondaryButtonStyle`/`PressableCardStyle`; `staggeredAppear`,
   `railScrollTransition`, `shimmering` become no-ops; `cardSurface`/`softShadow` become
   no-ops (cards vanish everywhere at once — expect layout gaps that step 3+ fixes);
   `applyAppearance()` rewritten; `AccentColor` → cobalt. Dark + light screenshots reviewed.
3. **Shared components** (frontend-engineer): `Views/Components.swift`, `Views/RecipeCards.swift`,
   new `MatchMark`, `SectionHeader`, `ContentsList`, `FilterWordBar`, `QuantityStepper`,
   `EmptyBlock`, `BottomActionBar`, `Toast`, `NYTextFieldStyle`.
4. **Screens, one flow per push, in user-value order:**
   1. Home — `HomeView`, `Features/Discovery/DiscoveryComponents.swift`
   2. Recipes — `RecipeBrowserView`, `CategoryRecipesView`, `RecipeFilterSheet`, `FavoritesView`
   3. Recipe detail — `RecipeDetailView`, `Features/Discovery/RecipeDetailComponents.swift`
   4. Cooking mode — `CookingModeView`, `Views/CookingComponents.swift`
   5. Pantry — `InventoryView`, `AddItemSheet`, `Features/PantryInput/*`, `QuickAdd`, `Scan/*`
   6. Shopping — `ShoppingView`
   7. Chef — `ChefView`, `ChefChatView`, `ChefModeSection`
   8. Paywall — `PaywallComponents`, `PaywallLayoutB`, `PremiumStatusView`
   9. Onboarding + Launch — `OnboardingPages`, `OnboardingView`, `LaunchAnimationView`
   10. Planner — `MealPlannerView`, `MealPlannerComponents`
   11. Knowledge — `TechniqueGuidesView`, `CuratedCollectionsViews`, `IngredientDetailView`,
       `IngredientEncyclopediaView`, `KitchenConverterView`, `KitchenGuideHub`
   12. Library / Import / DishAnalysis / Growth — `RecipeLibraryViews`, `CustomRecipeEditor`,
       `RecipeImportView`, `RecipeImportPreviewView`, `DishAnalysisView`, `DishNutritionCard`,
       `RecipeShareCard`
   13. Profile, Household, Reminders and remaining files (grep for any deprecated symbol).
5. **Extensions:** widgets + Live Activity palette and Archivo numerals; watch palette.
6. **Cleanup:** delete deprecated aliases, `tintLight`, `gradient`, `PaperBackdrop`,
   `FoodHopAnimation`, `Shimmer`, `StaggeredAppear`, `RailScrollTransition`, `cardSurface`,
   `softShadow`, gradients. Grep must return zero for each removed name. Update
   `docs/DESIGN.md` pointer → this file. Marketing site (`site/assets/style.css`) follows the
   same tokens in a separate push.

### 8.3 Bundling Archivo (Phase 3)

1. Put `ArchivoCondensed-ExtraBold.ttf`, `ArchivoCondensed-SemiBold.ttf`, `OFL.txt` in
   `App/Resources/Fonts/` (picked up as resources by the existing `- path: App/Resources`
   source; XcodeGen copies `.ttf` into the bundle root, so `UIAppFonts` lists bare file names).
2. `project.yml`, target `NeYesem` → `info.properties`:
   ```yaml
   UIAppFonts:
     - ArchivoCondensed-ExtraBold.ttf
     - ArchivoCondensed-SemiBold.ttf
   ```
3. Widgets (Live Activity, widget numerals) need the same files: target `NeYesemWidgets` →
   `sources:` add `- path: App/Resources/Fonts` and the same `UIAppFonts` block under its
   `info.properties`. (Watch keeps SF Compact; no Archivo on watch in v2.0.)
4. Registration: `UIAppFonts` registers at launch; no `CTFontManagerRegisterFontsForURL` needed.
   Add a DEBUG check in `NeYesemApp` init: `assert(UIFont(name: "ArchivoCondensed-ExtraBold",
   size: 12) != nil)` with the PostScript names printed by Appendix B.
5. Licences screen: add "Archivo — Copyright 2020 The Archivo Project Authors, SIL Open Font
   License 1.1" (+ OFL text) wherever third-party notices live.
6. UI test: a snapshot of a screen with Turkish headline glyphs ("Ğİşı" in a fixture title) in
   light/dark and at AX3, reviewed for clipping.

### 8.4 Size estimate

- Code touching design tokens: ~1,400 call sites across ~100 of 123 Swift files in
  `App/Sources` (heaviest: `OnboardingPages`, `HomeView`, `MealPlannerComponents`, `ChefView`,
  `RecipeCards`, `CookingComponents`, `DishAnalysisView`, `DiscoveryComponents`, `Components`,
  `RecipeDetailView` — 17–29 hits each), plus `Widgets/Sources/WidgetSupport.swift`,
  `WatchApp/Sources/WatchTheme.swift`, `project.yml`.
- ~25 components replaced/restyled, ~16 new.
- **~20 CI pushes** (1 foundation + 1 flip + 2 shared components + 13 screen flows + 1
  extensions + 1 cleanup + fix rounds), roughly 3–5 working days of build/critique loop,
  not counting the photo-set production in `illustration-brief.md` (independent; the
  `PlateImage` API hides it).

---

## Appendix A — contrast script (exact code that produced §1.3)

```python
"""WCAG 2.x contrast for Ne Yesem SYSTEM.md. Run: python contrast.py"""
def L(h):
    c = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]

def ratio(a, b):
    a, b = sorted((L(a), L(b)), reverse=True)
    return (a + 0.05) / (b + 0.05)

P = {'light': dict(paper='F4F1EA', raised='ECE7DD'), 'dark': dict(paper='131210', raised='1D1B18')}
FG = {  # token: (light, dark, min)
    'ink': ('191612', 'EEE9E0', 4.5), 'inkSoft': ('6A6359', 'A29B90', 4.5),
    'accent': ('B8331E', 'F0674C', 4.5), 'accentPressed': ('962817', 'FF8A72', 4.5),
    'cobalt': ('24439A', '93A9F2', 4.5), 'olive': ('4C6A27', 'A6C27A', 4.5),
    'mustard': ('8A5E00', 'E6B847', 4.5), 'ruleStrong': ('8A8378', '77716A', 3.0),
    'rule': ('D8D2C6', '33302B', None),
}
CAT = {'kahvalti': ('8A5A0B', 'E0B061'), 'corba': ('A8401F', 'EE8B67'), 'anaYemek': ('8E3A2A', 'E39A85'),
       'salata': ('46672A', 'A4C27F'), 'makarna': ('7E6410', 'D6B85C'), 'atistirmalik': ('6E4A7A', 'C3A2D0'),
       'tatli': ('9A3D5C', 'EB9BB6'), 'icecek': ('25657A', '86C0D2')}
for k, (l, d, m) in FG.items():
    print(k, [round(ratio(l, P['light'][s]), 2) for s in ('paper', 'raised')],
             [round(ratio(d, P['dark'][s]), 2) for s in ('paper', 'raised')], m)
for k, (l, d) in CAT.items():
    print(k, round(ratio(l, 'F4F1EA'), 2), round(ratio(l, 'ECE7DD'), 2),
             round(ratio(d, '131210'), 2), round(ratio(d, '1D1B18'), 2))
print('onAccent/accent', round(ratio('F4F1EA', 'B8331E'), 2), round(ratio('131210', 'F0674C'), 2))
print('onAccent/accentPressed', round(ratio('F4F1EA', '962817'), 2), round(ratio('131210', 'FF8A72'), 2))
print('onInk/ink', round(ratio('F4F1EA', '191612'), 2), round(ratio('131210', 'EEE9E0'), 2))
print('watch on #000', [round(ratio(x, '000000'), 2) for x in ('F0674C', 'EEE9E0', 'A29B90')])
```

Any hex change in Phase 3 re-runs this script and updates §1.3 in the same commit.

## Appendix B — Archivo file acceptance check (run before bundling)

```python
# pip install fonttools ; python -I check_archivo.py ArchivoCondensed-ExtraBold.ttf ArchivoCondensed-SemiBold.ttf
import sys
from fontTools.ttLib import TTFont
NEED = "ÇçĞğİıÖöŞşÜüÂâÎîÛû0123456789/·₺"
for path in sys.argv[1:]:
    f = TTFont(path)
    cmap = f.getBestCmap()
    missing = [ch for ch in NEED if ord(ch) not in cmap]
    feats = sorted({r.FeatureTag for r in f["GSUB"].table.FeatureList.FeatureRecord}) if "GSUB" in f else []
    print(path, "postscript:", f["name"].getDebugName(6))
    print("  missing glyphs:", missing or "none")
    print("  tnum:", "tnum" in feats, " locl:", "locl" in feats, " features:", feats)
```

Pass = no missing glyphs (if `₺` is missing, prices use "TL" text or fall back to SF for the
symbol only — decide in the paywall spec), `tnum` and `locl` present.

## Sources (font verification, 2026-12-08)

- Omnibus-Type/Archivo repository (README: OFL 1.1, codepage 1254, Latin Ext-A; `fonts/ttf`
  naming): https://github.com/Omnibus-Type/Archivo
- Google Fonts `ofl/archivo` (`Archivo[wdth,wght].ttf`, METADATA axes and subsets):
  https://github.com/google/fonts/tree/main/ofl/archivo
- Fontsource Archivo (Turkish listed, OpenType feature list incl. `tnum`, `locl`):
  https://fontsource.org/fonts/archivo/about
- Beautiful Web Type, Archivo (default figures proportional lining; tabular via `tnum`):
  https://beautifulwebtype.com/archivo
