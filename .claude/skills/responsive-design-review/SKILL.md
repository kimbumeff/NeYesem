---
name: responsive-design-review
description: QA procedure for Ne Yesem layouts across the iOS device matrix (iPhone SE 3rd gen, iPhone 17, 17 Pro Max, iPad compatibility), light/dark, Dynamic Type to AX5, VoiceOver, TR/EN overflow and UI-test coverage, plus Playwright checks of site/ at 375/768/1440. Use in Phase 4 with the qa-engineer, after any layout/copy change, and before release or App Store screenshot updates.
---

# Responsive design review (Ne Yesem)

Owner: `qa-engineer`. Output: `docs/design/qa/<YYYY-MM-DD>-r<N>.md`. For accessibility
semantics load global `accessibility` (iOS section); for the site, global `browser-qa` has the
generic browser procedure (ignore its Core Web Vitals thresholds for this tiny static site
unless asked).

## 1. Matrix
| Device | Points | How we see it |
|---|---|---|
| iPhone SE (3rd gen) | 375×667, home button, no notch | code review of layout + any SE simulator shots if a CI pass adds them |
| iPhone 17 (regular) | ~402×874 | CI `ios/screenshots` (light) + `ios/screenshots-dark` |
| iPhone 17 Pro Max | 440×956 | CI `ios/screenshots-store` |
| iPad | iPhone-only build in compatibility mode (`TARGETED_DEVICE_FAMILY: "1"`, portrait) | code review; flag anything assuming phone idiom wrongly |

Modes per changed screen: light, dark, Dynamic Type default / xxxLarge / AX3 / AX5, Reduce
Motion, VoiceOver, Turkish and English.

CI only runs the regular and Pro Max simulators. For SE and AX sizes, review code and, if a gap
is risky, propose (do not write) a UI test variant: launch arguments
`-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` or
`-AppleLanguages (en) -AppleLocale en_US`, routed to the frontend-engineer.

## 2. Per-screen checklist
- **Coverage**: an AppUITests path reaches it and calls `nySnapshot`; result present in
  `ios/ios-tests.txt` as passed; screenshot present in every pass.
- **Fit**: no clipped/truncated primary text, no overlapping elements, bottom actions above the
  home indicator and keyboard, scroll where content can exceed the SE height.
- **Code smells** (grep the changed files): `.frame(width:` / `.frame(height:` on text containers,
  `UIScreen.main.bounds`, `.lineLimit(1)` on titles, fixed `HStack`s with long Turkish labels,
  `.font(.system(size:` without `relativeTo:`, raw hex colours, `Color.black/white` for text.
- **Dynamic Type**: rows flip to vertical at AX sizes; icons scale (`@ScaledMetric` or symbol fonts).
- **VoiceOver**: icon buttons labelled (Turkish), decorative images `accessibilityHidden`, rows
  combined, logical order, values for toggles/steppers, identifiers on tested elements.
- **Localization**: every new literal in `App/Resources/Localizable.xcstrings` with `en`
  (`python tools/extract_strings.py --check` reports missing translations without writing); Turkish
  casing correct; units Turkish style.
- **Dark mode**: no hard-coded light colours, illustrations legible on dark paper, shadows not
  grey halos.
- **States**: empty, loading, error, offline (`OfflineBanner`), premium-locked, no-illustration
  fallback.

## 3. Site (site/, Playwright MCP)
```bash
python -m http.server 8000 --directory site
```
For `/`, `/destek.html`, `/gizlilik.html`, `/kosullar.html`, `/hesap-silme.html`, `/en/*.html`,
`/tarif/` (recipe page): resize to 375×812, 768×1024, 1440×900; check console messages (0 errors),
network (no 404), no horizontal overflow (`document.documentElement.scrollWidth <= innerWidth`),
images have `alt`, tap targets ≥ 44px, `<html lang>` correct (tr / en), meta viewport present,
contact is only neyesem-destek@googlegroups.com, no personal names.

## 4. Report
Matrix table (screens × checks, ✓ / ✗ / n.a. / not-verifiable), then defects P0 → P3 with
evidence (screenshot name or file:line), repro, expected vs actual, suggested owner. End with
"Not verifiable without new CI coverage" list. Never redesign: describe the defect, not a new look.
