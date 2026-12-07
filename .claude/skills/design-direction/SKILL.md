---
name: design-direction
description: Phase 1 procedure for setting or revising the Ne Yesem creative direction and writing docs/design/DIRECTION.md. Use when starting a redesign or new visual area, when DIRECTION.md is missing or older than the current screens, when the critic scores Originality/identity below 8, or before App Store screenshot / site look changes.
---

# Design direction (Ne Yesem)

Owner: `art-director` agent. Output: `docs/design/DIRECTION.md` (Turkish). Gate: nothing in
Phase 2 starts until this file exists and is internally consistent.

Generic direction questions (purpose, audience, tone, memorable detail, constraints) come from
global skill `frontend-design-direction`; read its "Design Direction" and "Anti-Patterns"
sections, then answer them **for this product** below. Do not load `taste` /
`taste-application` (those are music-video skills).

## 1. Audit first (30 minutes, evidence not opinion)
- Current tokens: `App/Sources/Design/Theme.swift` (cream paper, espresso ink, tomato accent,
  saffron/olive/plum/amber, serif display titles, soft warm shadows, tomato gradient CTA),
  `Motion.swift`, `Illustrations.swift`.
- History: `docs/DESIGN.md` (v1.2 "Sade iOS": v1.1 "Taze mutfak" was judged childish — rounded
  fonts, big colour blocks). Do not swing back there.
- Real pixels: latest CI screenshots (CLAUDE.md, "Screenshots") and `docs/screenshots-v1.3*`.
  List the 5 strongest and 5 weakest things you see, each with a file name.
- Assets: `docs/illustration-samples/*.png`, a sample of `Assets.xcassets/Illustrations`.
- Site: `site/index.html`, `site/assets/style.css`, `site/assets/hero.svg`.
- Run `design-reference-research` and attach its `docs/design/references.md`.

## 2. DIRECTION.md structure (fixed headings)
1. **Tek cümle konsept** — one sentence a stranger could picture (e.g. a metaphor from Turkish
   kitchens: the handwritten recipe notebook, the pazar stall, the kitchen-paper shopping note).
2. **Kime, hangi anda** — the user in context (weeknight 18:30, fridge open, one hand busy).
3. **His (3-5 sıfat) + karşıtları** — "sıcak, iştah açan, kendinden emin" and what each is *not*
   ("sıcak ≠ turuncu her yer").
4. **İmza hamleleri (3)** — specific, screenshot-visible moves that make it ours, e.g.
   - illustrations shown large, edge-to-edge or bleeding off a column, not thumbnails in boxes;
   - an editorial serif headline voice with tight, ink-heavy hierarchy;
   - one recurring "pantry match" visual (how "you have 7/9 ingredients" is shown everywhere).
5. **Yasaklar** — at minimum: everything-in-cards; identical section rhythm down a screen;
   decorative gradients, glow, blur, glassmorphism beyond system bars; purple/blue AI clichés
   (AI features use the product's own palette); emoji as icons in primary UI; stock food photos;
   centered-everything symmetric layouts where an asymmetric one reads better.
6. **Görsel dil** — illustration rules (scale, crop, background, fallback when missing,
   ingredients vs recipes), iconography (SF Symbols weight/rendering), photography (user scans
   only), texture (paper? none?).
7. **Renk ve tipografi niyeti** — intent only; tokens are the design-system-architect's job.
8. **Hareket karakteri** — e.g. "kısa, yaylı, mutfak aleti gibi tok" + what never moves.
9. **Yüzeyler** — app, widgets, Live Activity, watch, App Store screenshots, site: what carries
   over, what adapts.
10. **Referanslar** — link to `references.md`, 6-12 entries with "take this / avoid this".
11. **Critic checklist** — 8-12 yes/no checks derived from the above that the
    `design-critic` will apply to screenshots.

## 3. Quality bar
- Every statement is falsifiable from a screenshot. "Modern and clean" is banned wording.
- Native iOS compatible: system navigation, sheets, Dynamic Type, dark mode (warm, not pure black).
- Recipe illustrations are the hero asset; say how they are used on Home, Discovery, Recipe
  detail, Cooking mode, widgets and the site.
- Max ~2 pages. End with "Sahibe sorular" (owner questions), at most 3.
