# Copy proofread: every visible text (2026-12-10)

Read line by line: 305 recipes (title, summary, ingredients, steps, timers, times), all app strings
(TR + EN, 1173 keys), ingredient guides, techniques, collections, Core word lists, site and App
Store copy. A mechanical pass (double spaces, punctuation, ASCII-only Turkish words) found nothing.

## Recipes (51 findings, all applied)
- Typos/grammar: krep ("ev krepi"), patates kızartması ("yükselt"), yumurtalı ekmek, otlu kaygana,
  salep → salebin, Favayı, kahve rengine, közle, bir kap suya, sıcak suyla, erişteyi, kaselerin,
  Balkanlar'dan, "bal kabağı" (TDK), karnıyarık conjunction.
- Amounts that did not match the steps: karnıyarık sivri biber 5, pilav tuz 2 tk, ayran aşı su 6,
  Harput köftesi su 6, Malatya ekşilisi su 7,5 + yağ split, bici bici su 4,5, kereviz salatası limon 1,
  lokma şerbet şekeri, katmer fıstık, keşkül badem note, su böreği haşlama tuzu.
- Ingredients used in steps but missing from the list (added as optional): tarçın (sütlaç, iç pilav,
  kayısılı kuzu, ballı sıcak süt — required there, it is in the title), yenibahar, sumak (piyaz),
  sarımsak (mücver yoğurdu, kalamar tarator), limon (ton balıklı makarna); texts adjusted for
  muhallebi, revani, ıslak kek, muzlu süt, mercimek çorbası (karabiber now used).
- Timers matched to the text: yoğurtlu makarna 30 s, tirit 20 s, pazı sarması 30 s.
- Logic: testi kebabı no longer preheats (the pot goes into a cold oven), Hatay tepsi kebabı keeps
  whole peppers for the top, kıymalı makarna uses boiling water (not pasta water before the pasta),
  zeytinyağlı patlıcan "aynı tavada", supangle total time 150 dk (2 h chilling).
- Titles: "Kremalı Kabak Çorbası" had no cream → "Yoğurtlu Kabak Çorbası"; "Bal Kabağı Çorbası".
- Safety: tavuk ciğeri sote no longer says "içleri pembe kalmalı"; it cooks through at the end.

## App strings (17 findings applied; 41 "missing EN" were plural variants, not missing)
- "Elinize sağlık" → "Eline sağlık" (the app says "sen").
- "Şef'e sor", "Şef'in modu", "Şef'le" (Şef is the feature name, as in "AI Şef'e sor").
- "tariflerine" lower case mid-sentence; analytics footnote says "kullanım istatistikleri".
- Premium copy no longer says "sınır yok" (there is a fair-use cap): TR and EN.
- "Apple Kimliği" → "Apple Hesabı" (app, site support/terms), EN "Apple Account".
- EN grammar/meaning: "access is needed", "You've reached today's AI limit", "Use them up",
  "Pick up one more ingredient and you can make %@", "without worrying about limits".

## Guides and techniques (10 applied, 1 kept)
- Börek sauce amount is per 3-yufka tray, not per yufka; sigara böreği soaks oil in oil that is not hot
  enough; pilav holes are on the surface; kaşar taste wording; sivri biber tip; comma in the pudding
  test; salad dressing grammar; oven "ısıtma lambası".
- Kıyma: guide now says 1-2 days, matching ShelfLife.
- Raw meat, poultry and fish put in the cupboard now count as "bugün" (0 days), never "1 more day"
  (`ShelfLife.perishable`, tests added).
- Kept: domates defaults to the fridge in ShelfLife (the longer, safe estimate) while the guide says ripe
  tomatoes taste best at room temperature; both are true, no change.
