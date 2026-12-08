# Paywall — `paywall`

Kod: `Features/Premium/{PaywallView,PaywallComponents,PaywallLayoutB,PaywallCopy,SubscriptionStore,UsageTracker}.swift`
· CI: `paywall-a`, `paywall-b`, `paywall-b-ozellikler`

## İş
AI özelliklerini sık kullanan birine **dürüstçe** Premium'u anlatmak: ne kazanır, ne öder, ne
ücretsiz kalır. Başarı: fiyat ve yenileme koşulu ilk ekranda; plan seçimi tek dokunuş; sahte aciliyet,
geri sayım, "son fırsat" yok (DIRECTION ve App Store kuralları).

## Giriş / çıkış
Giriş (sheet `.large`): AI kotası bitince ilgili ekrandan "Planlara göz at"; Profil `premium_upgrade`.
Asla açılışta kendiliğinden değil. Çıkış: "Kapat" (`paywall_close`, sol üst, her zaman görünür),
satın alma başarı → "Premium açık" durumu → Kapat.

## A/B
`-paywallVariant a|b` (RemoteFlags). İki varyant **aynı bileşenlerle**, yalnız içerik sırası ve
başlık metni farklı. Başlık metinleri test tarafından alt dize ile aranır; aşağıdaki başlıklar korunur.

## Yerleşim — Varyant B (görselli), iPhone 6.1"

```
┌──────────────────────────────────────────┐
│ Kapat                                    │  nav saydam; `paywall_close`
│┌────────────────────────────────────────┐│
││  ① SOFRA SAHNESİ (kenardan kenara,     ││  ① 4:3 kuşbakışı, birden çok tabak:
││     2-3 tabak, mermer)                 ││     Premium'un "her gün rahat" vaadi.
│└────────────────────────────────────────┘│     Üstüne metin yok, perde yok.
│ NE YESEM? PREMIUM                        │  ② etiket (Kurşun BÜYÜK HARF)
│ Dolabındakiler, Şef'in elinde            │  ③ Archivo display başlık (≤ 3 satır)
│ lezzete dönüşsün                         │
│ Ne Yesem? ücretsiz kalıyor. Premium;     │  ④ New York açıklama, Kurşun
│ tarama, Şef, haftalık menü ve tabak      │
│ analizini her gün rahatça kullanmak      │
│ isteyenler için.                         │
│ ──────────────────────────────────────── │
│ PLANINI SEÇ                              │  ⑤ PlanOption (konteyner istisnası):
│ ┌───────────────────┐ ┌────────────────┐ │     iki yan yana nesne, Tezgâh yüzey,
│ │ YILLIK  EN AVANTAJLI│ │ AYLIK          │ │     seçili = 2pt Mürekkep çerçeve + ✓
│ │ 899,99 ₺ / yıl     │ │ 99,99 ₺ / ay   │ │     fiyat MarketNumeral; "En avantajlı ·
│ │ aylık ≈ 75 ₺       │ │                │ │     %25 tasarruf" Zeytin küçük metin
│ │ 7 gün ücretsiz     │ │                │ │
│ └───────────────────┘ └────────────────┘ │
│ ──────────────────────────────────────── │
│ PREMIUM'DA NELER VAR?                    │  ⑥ özellik tablosu: RuledRow, her satır
│ AI fotoğraf tarama                       │     ad + tek cümle + sağda rakam sütunu
│ Buzdolabının fotoğrafını çek…  ayda 5→200│     "Ücretsiz 5 · Premium 200"
│ AI Şef · Fiş okuma · Tarif içe aktarma · │     (MarketNumeral). İkon yok.
│ Haftalık menü · Şefe sor · Tabak analizi │     Tabak analizi: "Tabağının fotoğrafını
│ ...                                      │      çek, besin değerlerine… göz at."
│ Premium'da da adil kullanım için aylık   │
│ bir üst sınır var.                       │
│ ÜCRETSİZ KALANLAR                        │  ⑦ düz virgüllü paragraf
│ Dolabım, tarif keşfi ve favoriler,       │
│ alışveriş listesi, ev grubu, alerji…     │
│ Satın alımları geri yükle                │  ⑧ metin düğmeler + yasal metin +
│ Premium, otomatik yenilenen bir          │     Kullanım Koşulları · Gizlilik Politikası
│ aboneliktir… · Kullanım Koşulları ·      │
│ Gizlilik Politikası                      │
├──────────────────────────────────────────┤
│ 7 gün ücretsiz, sonra 899,99 ₺/yıl.      │  ⑨ PrimaryBar: üstünde fiyat açıklaması
│ ┌────────── 7 gün ücretsiz dene ───────┐ │     (`paywall_price_disclosure`, tam
│ └──────────────────────────────────────┘ │      koşul metni ilk ekranda) + Mercan CTA
└──────────────────────────────────────────┘
```
Varyant A (sakin): ① yok; ② + ③ başlık **"Dolabını fotoğrafla doldur, tarifini Şef'e yazdır"** +
④ "Ne Yesem? ücretsiz kalıyor. Premium, AI özelliklerini ay boyunca dert etmeden kullanmak
isteyenler için." → ⑥ yalnız 3 öne çıkan fayda (Sınırsız AI Şef, Sınırsız tarama, Ve dahası) +
"Ay sonunu bekleme" → ⑦ → ⑤ plan seçici **CTA'nın hemen üstünde** → ⑧. Görsel yerine ③ sağında
küçük taşan tabak dairesi (`PlateCircle(.row)`, sağ kenardan %30 kırpık).

Kalıp: tek foto → başlık ifadesi → nesne seçimi → cetvelli tablo → paragraf → dipnot → bar.
Bugünkü: gradient yok, glow yok, "rozetli" fayda ikonları yok.

### SE / iPad
- SE: ① yüksekliği %30; ⑤ iki plan alt alta (yan yana sığmıyorsa); ⑨ her zaman görünür.
- iPad: `.formSheet`/large sheet, 600pt kolon; ① kolon dışına taşabilir (görsel istisnası).

## Durumlar
- **Fiyat yükleniyor:** `paywall_loading` — ⑤ kutularında rakam yerine Cetvel çizgisi (statik) +
  "Fiyatlar yükleniyor". CTA devre dışı.
- **Ürün yok / hata:** `paywall_coming_soon` "Premium çok yakında" + "Abonelik seçeneklerini şu
  anda gösteremiyoruz…" + "İnternet bağlantın yoksa bağlanıp tekrar deneyebilirsin." + "Tekrar dene"
  (`paywall_retry`).
- **StoreKit kapalı (UI test):** ⑤ yerine "Satın alma bu sürümde kapalı." (metin korunur — test).
- **Satın alınıyor:** CTA içinde sistem progress, diğerleri kilitli. **Başarı:** ekran "Premium açık"
  ifadesine döner + "Tarama, AI Şef, fiş okuma… rahatça kullanabilirsin." + "Kapat"; kısa
  `.sensoryFeedback(.success)`; kutlama yok.
- **Zaten Premium:** "Premium açık" durumu doğrudan.
- **Deneme yok:** CTA "Premium'a geç · 99,99 ₺/ay"; açıklama "{fiyat}, otomatik yenilenir. İstediğin
  zaman App Store ayarlarından iptal et."
- **AX5:** ⑤ alt alta; ⑥ rakam sütunu ad'ın altına; ③ tavanlı.

## Etkileşim
Plan seçimi: haptic `.selection`, çerçeve 150 ms. Seçili plan CTA metnini ve ⑨ açıklamasını
değiştirir (`motion.fade`). Geri yükle: progress + sonuç şeridi.

## Metin
Kapat · NE YESEM? PREMIUM · (B) Dolabındakiler, Şef'in elinde lezzete dönüşsün · (A) Dolabını
fotoğrafla doldur, tarifini Şef'e yazdır · Planını seç · Yıllık · Aylık · En avantajlı · %{n}
tasarruf · aylık yaklaşık {fiyat} · {n} gün ücretsiz dene · Premium'a geç · Premium'da neler var?
· Ücretsiz: ayda {n} · Premium: ayda {n} · Yalnızca Premium · Ücretsiz kalanlar · Satın alımları
geri yükle · Kullanım Koşulları · Gizlilik Politikası · Premium açık · Satın alma bu sürümde kapalı.

## Erişilebilirlik
- PlanOption: button + `.isSelected`, label "Yıllık, 899,99 lira yılda, aylık yaklaşık 75 lira,
  7 gün ücretsiz deneme".
- ⑨ açıklama CTA'dan önce okunur.
- Kapat her zaman ilk odak öğesi.

### UI testlerinin kullandığı (korunacak)
`premium_upgrade` (Profil) · `paywall_view` · `paywall_close` · `paywall_variant_a` · `paywall_variant_b`
· `paywall_plan_<productId>` · `paywall_purchase` · `paywall_price_disclosure` · `paywall_restore` ·
`paywall_loading` · `paywall_retry` · `paywall_coming_soon` · `paywall_benefits` · metin alt dizeleri:
"Dolabını fotoğrafla doldur" (A), "lezzete dönüşsün" (B), "Satın alma bu sürümde kapalı",
"Tabağının fotoğrafını çek", "Kullanım Koşulları", "Gizlilik Politikası".

## Kabul kriterleri
1. Fiyat + yenileme koşulu ilk ekranda, CTA'nın hemen üstünde.
2. Gradient, glow, sahte aciliyet yok; tek Mercan dolgu.
3. Fayda listesi ikonsuz, rakamlı tablo.
4. Kapat her durumda görünür ve 44pt.
