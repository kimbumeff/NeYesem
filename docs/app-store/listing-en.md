# App Store Connect metadata (English) — Ne Yesem? 1.0

English (U.S.) localization. The app UI is Turkish; the description says so to set expectations. Character counts were verified with the script at the bottom of `listing-tr.md` (`python verify_listing.py docs/app-store/listing-en.md`).

- Bundle ID: `com.neyesem.app`
- Primary language: Turkish (`tr`); this file is an additional localization.

---

## App name (≤ 30) — 9 characters

<!-- field:name max:30 -->
Ne Yesem?
<!-- /field -->

## Subtitle (≤ 30) — 28 characters

<!-- field:subtitle max:30 -->
Recipes from what you've got
<!-- /field -->

## Promotional text (≤ 170) — 159 characters

<!-- field:promo max:170 -->
Scan a barcode, snap a receipt or just say it, and your pantry is up to date. See what you can cook with what you have, ask AI Chef and plan your week's meals.
<!-- /field -->

## Keywords (≤ 100, comma-separated, no spaces) — 100 characters / 100 bytes

<!-- field:keywords max:100 -->
kitchen,pantry,fridge,cooking,meal,planner,grocery,shopping,list,ai,chef,dinner,barcode,receipt,food
<!-- /field -->

Name words ("ne", "yesem") and subtitle words ("recipes", "from", "what", "you've", "got") are indexed already and are not repeated. No brand or competitor names, no spaces.

## Description (≤ 4000) — 3,975 characters

<!-- field:description max:4000 -->
Ne Yesem? ("What should I eat?") is a kitchen assistant that knows your pantry. It remembers what you have at home, shows what you can cook with it and puts the missing ingredients on your shopping list.

Answer "what's for dinner?" without opening the fridge.

UPDATE YOUR PANTRY IN SECONDS
• Quick add: add your staples in one go.
• Barcode: scan packages one after another.
• Receipt: snap your grocery receipt and your purchases are listed.
• Voice: say "two kilos of tomatoes, a litre of milk" and we'll write it down.
• Photo: snap your fridge or counter, up to 5 photos.
• Nothing goes into your pantry without your approval; you always see the list first.

MY PANTRY
• Keep everything at home in one list with quantities and categories.
• See what's close to its expiry date in time and waste less.
• Mark a dish as cooked and its ingredients come off your pantry.

RECIPES
• From 400 recipes, see what you can make right now and what you're only a few ingredients away from.
• Send missing ingredients to your shopping list in one tap.
• Follow along step by step in cooking mode; keep an eye on timers from the Lock Screen.

AI CHEF AND ASK THE CHEF
• Set the time, servings and what you feel like; AI Chef writes a recipe from your pantry.
• Ask any cooking question and get answers based on your pantry and preferences.
• Your allergies (14 allergens to choose from) and disliked ingredients are respected. Recipes containing your allergens are not shown. AI can make mistakes, so always check labels.

WEEKLY MENU AND PLATE ANALYSIS
• Plan the week's meals in a few taps and add what's missing to your shopping list.
• Take a photo of your meal and see its name, portion and estimated nutrition. Values are estimates, not medical or dietary advice.

MY RECIPE BOOK
• Save favorites, build your own collections and write your own recipes.
• Paste a link to a recipe you like and add it to your recipe book.
• Kitchen guide: cooking techniques, a unit converter and an ingredient encyclopedia.

SHOPPING LIST
• Missing ingredients and your own items in one list.
• Tick off what you bought and it moves to your pantry.

MY HOME: SHARED KITCHEN
• Create a home and invite your household with a code.
• Pantry, shopping list and saved recipes update for everyone at once.
• Your allergies and personal preferences stay private.

WIDGETS AND REMINDERS
• See what you can cook today, what's about to go off and your shopping list on the Home Screen.
• Expiry, dinner and shopping reminders. Only the ones you turn on, all prepared on your device.

PRIVACY FIRST
• Use it without an account and your pantry and lists stay on your device.
• Sign in with Apple, Google or email to back up and sync across your devices.
• No ads, no tracking.
• Delete your account and cloud data from inside the app at any time.

FREE AND PREMIUM
Ne Yesem? is free. Every month the free plan includes 5 photo scans, 5 receipt scans, 3 AI Chef recipes, 5 plate analyses, 10 Ask the Chef replies, 1 AI menu refinement and 3 AI recipe imports. AI requires internet access, sign-in (Apple, Google or email) and permission to share data with Google Gemini.

Premium lets you use the AI features all month without worrying (fair-use limits apply). Premium is a monthly or yearly auto-renewable subscription. Eligible users may be offered a free trial on the yearly plan; the paid subscription starts unless cancelled at least 24 hours before the trial ends. Payment is charged to your Apple Account at confirmation of purchase. The subscription renews automatically for the same period and price unless cancelled at least 24 hours before the end of the current period. Manage or cancel it in your App Store account settings.

Note: the app is currently available in Turkish.

Terms of Use: https://kimbumeff.github.io/NeYesem/en/terms.html
Apple Standard EULA: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://kimbumeff.github.io/NeYesem/en/privacy.html
<!-- /field -->

## What's new in this version (1.0) — 329 characters

<!-- field:whatsnew max:4000 -->
Ne Yesem? is here! Update your pantry in seconds by barcode, receipt, voice or photo; find recipes with what you have and add the missing bits to your shopping list. Ask AI Chef for a recipe or a cooking tip, plan your weekly menu and analyse your plate. Home Screen widgets and a shared kitchen for your household are ready too.
<!-- /field -->

## URLs

| Field | Value |
|---|---|
| Support URL | `https://kimbumeff.github.io/NeYesem/en/support.html` |
| Marketing URL | `https://kimbumeff.github.io/NeYesem/en/` |
| Privacy Policy URL | `https://kimbumeff.github.io/NeYesem/en/privacy.html` |
| Terms of Use | `https://kimbumeff.github.io/NeYesem/en/terms.html` (refers to Apple's Standard EULA) |
| Account deletion | `https://kimbumeff.github.io/NeYesem/en/delete-account.html` |

## Verification

Last measured with Python on December 8, 2026. Sign-in is Apple, Google or email + password via Firebase Authentication; the Apple Watch app is not embedded in the iOS app yet, so it is not mentioned.

```
name           9 / 30    OK
subtitle      28 / 30    OK
promo        159 / 170   OK
keywords     100 / 100   OK  (100 bytes UTF-8)
description 3975 / 4000  OK
whatsnew     329 / 4000  OK
```
