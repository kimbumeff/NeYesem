# Haftalık menü — `planner`

Kod: `Features/Planner/{MealPlannerView,MealPlannerComponents,MealPlanStore}.swift`, `AI/MealPlanAI.swift`
· CI: `70-haftalik-menu`, `71-haftalik-menu-ai`

## İş
Pazar günü haftayı planlamak: **dolabıma ve bütçeme göre bir menü, eksikleri tek listede.**
Başarı: ayarla → oluştur ≤ 3 dokunuş; tüm hafta bir kaydırmada taranır; tek öğünü değiştirmek
tek dokunuş; eksikler tek dokunuşla listeye.

## Giriş / çıkış
Giriş: Ana Sayfa "Bu hafta" (`home_meal_planner`, push); iPad kenar çubuğu. Çıkış: geri; öğün →
tarif detayı (push); eksikler → Alışveriş (onay şeridi, sekmeye otomatik geçmez).

## Veri
`MealPlanStore` (plan, options: days, servings, mealTimes, budget, light, preferPantry; slot kilitleri),
`MealPlanAI` (gün notları), `RecipeMatch` (eksikler), kcal (varsa).

## Yerleşim — iPhone 6.1" (plan var)

```
┌──────────────────────────────────────────┐
│ ‹            Haftalık Menü          (⚙)  │  nav inline; sağ: Ayarlar (paneli açar)
│                                          │
│ Bu haftanın menüsü                       │  ① Archivo display
│ 7 gün · 21 öğün · 12 eksik malzeme       │     ifade satırı (MarketNumeral)
│ AI ile dengelendi                        │     (varsa) Kobalt kelime `planner_ai_badge`
│ ──────────────────────────────────────── │
│ 1                                        │  ② GÜN BLOĞU: dev dar gün numarası solda
│ PAZARTESİ · 8 ARALIK      ≈ 1.335 kcal   │     (Archivo), yanında gün adı BÜYÜK HARF
│ Hafif başlangıç, doyurucu bir akşam.     │     + kcal; AI notu Kobalt (varsa)
│  Kahvaltı (○) Tereyağlı Sahanda Yumurta  │  ③ öğün satırları: öğün etiketi (Kurşun,
│           8 dk · hazır          ⇄  🔒    │     sabit sütun) + 44pt tabak + ad + FactLine
│  Öğle     (○) Yoğurtlu Makarna           │     + "hazır"/"2 eksik" + Değiştir ⇄, Kilitle
│           20 dk · 1 eksik       ⇄  🔒    │     (ikon düğmeler, Mürekkep)
│  Akşam    (○) Bolu Pilavı                │
│ ──────────────────────────────────────── │
│ 2                                        │
│ SALI · 9 ARALIK                          │
│ ...                                      │
│ ──────────────────────────────────────── │
│ MENÜ İÇİN EKSİKLER            12 malzeme │  ④ eksikler: virgüllü düz metin paragrafı
│ Biber, kaşar, kıyma, maydanoz, limon,    │     (ilk 8) + "+4 malzeme daha"
│ yufka, ... +4 malzeme daha               │
│ AI ile dengele  →                        │  ⑤ Kobalt metin eylem `planner_ai_refine`
├──────────────────────────────────────────┤
│ ┌──── 12 eksiği alışveriş listesine ekle ┐│  ⑥ PrimaryBar Mercan (tek)
└──────────────────────────────────────────┘
```
Kalıp: başlık ifadesi → gün blokları (numaralı defter) → düz paragraf → eylem. Bugünkü yatay gün
pager'ı (`planner_days_pager`) ve gün kartları kalkar → **dikey defter**; gün numarası rakam dili
taşır. `planner_days_pager` kimliği dikey gün listesinin kapsayıcısına taşınır.

### İlk kez (plan yok) — ayar paneli
```
│ Bu hafta ne yesek?                       │  Archivo + açıklama: "Dolabına, bütçene ve
│ Dolabına, bütçene ve damak zevkine göre  │   damak zevkine göre bir menü çıkaralım."
│ bir menü çıkaralım.                      │
│ ──────────────────────────────────────── │
│ KAÇ GÜN?            − 7 gün +            │  InlineStepper (MarketNumeral)
│ KAÇ KİŞİLİK?        − 2 kişi +           │
│ HANGİ ÖĞÜNLER?   Kahvaltı  Öğle  Akşam   │  WordFilterRow (altı çizili)
│ Bütçe dostu                      ( ○)    │  Toggle satırları + açıklama
│ Hafif                            ( ○)    │
│ Dolaptakileri öncele             ( ●)    │
│ (boş defter önizlemesi: 7 gün numarası   │  `planner_empty`: "Menün burada belirecek"
│  Cetvel çizgileriyle, içi boş)           │   — gün numaraları soluk, satırlar boş çizgi
├──────────────────────────────────────────┤
│ ┌──────────── Menümü oluştur ──────────┐ │  `planner_generate` (sonra "Tümünü yeniden oluştur")
```
Plan varken ayarlar (⚙) aynı paneli sheet olarak açar; değişince ① altında Hardal "Ayarlar
değişti, yeniden oluştur".

### SE
- Öğün etiket sütunu kalkar; etiket ad'ın üstünde küçük satır. Değiştir/Kilitle satırın altına.
### iPad
- Yatay: gün blokları 2 sütun (Pzt-Prş sol, Cum-Paz sağ), ④⑤⑥ sağda yapışkan yan panel.
- Dikey: tek kolon, `readableContentWidth`.

## Durumlar
- **Uygun tarif yok** (alerji/sevmediklerle): `planner_no_recipes` — "Uygun tarif bulamadık" + "Alerji
  ve sevmediklerin tüm tarifleri eledi. Profil'den tercihlerini gözden geçirmeyi dene."
- **Slotta tarif kalmadı:** satırda "Uygun tarif kalmadı" + "Daha az gün seçmeyi ya da tercihleri
  esnetmeyi dene."
- **Kilitli slot:** kilit ikonu dolu, Değiştir devre dışı (görünür, soluk).
- **Alerjen olası:** satırda Mercan kelime "Alerjen içerebilir, değiştir".
- **Eksik yok:** ④ yerine `planner_shopping_none` "Bu menü için eksik yok, dolabın hazır." ⑥ gizli.
- **AI çalışıyor:** ⑤ yerine AIWorking satırı; plan dokunulabilir kalır. **AI hata/çevrimdışı:**
  banner `planner_banner` "{sebep} Menün olduğu gibi duruyor."
- **Eksikler eklendi:** `planner_banner` "{n} malzeme alışveriş listene eklendi." (label "alışveriş
  listen" içermeli) / "Hepsi zaten alışveriş listende."
- **Kota (AI dengele):** Premium özelliği; ücretsiz kota bitince ⑤ → "Planlara göz at".
- **AX5:** gün numarası gün adının üstünde; öğün satırları dikey; ikon düğmeler etiketli metin
  düğmeye döner ("Değiştir", "Kilitle").

## Etkileşim ve hareket
- Değiştir: yalnız o satırın tabağı + adı `motion.fade` ile yer değiştirir; haptic `.selection`.
- Kilitle: ikon dolar, haptic `.impact(.light)`.
- Oluştur: gün blokları **kademesiz** tek opaklık geçişiyle gelir.
- Satır dokun → tarif detayı.

## Metin
Haftalık Menü · Bu hafta ne yesek? · Dolabına, bütçene ve damak zevkine göre bir menü çıkaralım. ·
Kaç gün? · Kaç kişilik? · Hangi öğünler? · Kahvaltı · Öğle · Akşam · Bütçe dostu · Ekonomik tarifler
öne çıksın · Hafif · Daha az kalorili, hafif tabaklar · Dolaptakileri öncele · Daha az eksik, daha
kısa alışveriş · Menümü oluştur · Tümünü yeniden oluştur · Bu haftanın menüsü · {g} gün · {ö} öğün ·
{e} eksik malzeme · AI ile dengelendi · AI ile dengele · {n}. gün → gün bloğunda yalnız rakam +
gün adı · Değiştir · Kilitle · Kilidi aç · hazır · {n} eksik · Menü için eksikler · +{n} malzeme daha ·
{n} eksiği alışveriş listesine ekle.

## Erişilebilirlik
- Gün başlığı `.isHeader`: "1. gün, Pazartesi 8 Aralık, yaklaşık 1335 kilokalori".
- Öğün satırı button label: "{öğün}: {tarif}, {süre}, {durum}" — slot label değişimi testte
  izleniyor (Değiştir sonrası farklı olmalı).
- Kilitle düğmesi label "Kilitle" / "Kilidi aç" (test eşitliği).

### UI testlerinin kullandığı (korunacak)
`navigationBars["Haftalık Menü"]` · `home_meal_planner` · `planner_screen` · `planner_generate`
(label sonradan "yeniden" içerir) · `planner_empty` · `planner_slot_<gün>-<öğün>` (ör. `0-aksam`,
`0-kahvalti`) · `planner_swap_<slot>` (`isEnabled` kilitliyken false) · `planner_lock_<slot>` ·
`planner_ai_refine` · `planner_ai_badge` · `planner_day_note_<i>` · `planner_day_<i>` ·
`planner_add_shopping` · `planner_shopping_none` · `planner_banner` · `planner_no_recipes` ·
`planner_days_pager` · `planner_meal_<rawValue>`. Geri: `navigationBars.buttons.element(boundBy: 0)`
(sol ilk nav düğmesi sistem geri olmalı; ⚙ sağda).

## Kabul kriterleri
1. Günler dikey defter; dev dar gün numaraları; kart yok.
2. Öğün satırında 44pt tabak dairesi.
3. AI dokunuşu Kobalt metin; gradient/mor yok.
4. Eksikler düz paragraf; tek Mercan dolgu alt barda.
