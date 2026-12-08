# Tarif detayı — `recipe-detail`

Kod: `Views/RecipeDetailView.swift`, `Features/Discovery/RecipeDetailComponents.swift`,
`Features/Library/RecipeLibraryViews.swift` (favori, koleksiyon, notlar),
`Features/Knowledge/TechniqueGuidesView.swift` (teknik bölümü), `Features/Growth/RecipeShareButton.swift`
· CI: `04-tarif-detay`, `library-01-favori`, `library-03-not`

## İş
"Bunu yapabilir miyim, neyim eksik, nasıl yapılır?" — sonra **pişirmeye başla** ya da
**eksikleri listeye at**. Başarı: ilk ekranda görsel + ad + MatchMark + süre; malzeme defteri
bir kaydırmada; birincil eylem her an başparmakta.

## Giriş / çıkış
- Giriş: Ana Sayfa, Tarifler, kategori, koleksiyon, defter, planlayıcı, AI Şef sonucu (kaydedilince),
  widget derin bağlantısı (sheet içinde), tabak analizi benzerleri.
- Çıkış: Pişirme modu (fullScreenCover), İkame sheet'i, Not düzenleyici (sheet), Koleksiyona ekle
  (sheet), Paylaş (sistem), Teknik rehberi (push), Malzeme rehberi (push, malzeme adına uzun bas).

## Veri
`Recipe` (title, summary, category, region, cookingTimeMinutes, servings, difficulty, ingredients,
steps, nutrition, tags, isAiGenerated), `RecipeMatch` (owned/missing), `store.inventory`,
`AllergyGuard`, `Substitutions`, `RecipeLibrary` (favori, koleksiyon, not, puan), `KnowledgeContent`.

## Yerleşim — iPhone 6.1"

```
┌──────────────────────────────────────────┐
│ (‹)                       (♡) (⊞) (⇪)    │  nav saydam (hero üstünde), düğmeler
│┌────────────────────────────────────────┐│  sistem tarzı; kaydırınca inline başlık
││                                        ││
││     ① SOFRA SAHNESİ                    ││  ① kenardan kenara KARE `sofra`
││     (tepeden, mermer/meşe/keten,       ││     köşesiz, perde/gradient yok,
││      kap merkezde)                     ││     üstüne metin YOK
││                                        ││
│└────────────────────────────────────────┘│
│ KAHVALTI · EGE                           │  ② etiket satırı (Kurşun, BÜYÜK HARF)
│ Menemen                                  │  ③ başlık: Archivo dar ExtraBold (display)
│ Tereyağında yumuşayan biberler, suyunu   │  ④ özet: New York Regular, Kurşun
│ salmış domates. Yanına taze ekmek şart.  │
│ 20 dk  ·  2 kişi  ·  kolay               │  ⑤ FactLine (MarketNumeral rakamlar)
│- - - - - - - - - - - - - - SE katlama - -│
│ ──────────────────────────────────────── │
│ MALZEMELER                    − 2 kişi + │  ⑥ başlık + InlineStepper (porsiyon)
│ 5/6  ●●●●●◌  dolabında                   │     MatchMark M
│                                          │
│   2 adet │ yumurta                  ✓    │  ⑦ IngredientLedger: asılı iki sütun
│   3 adet │ domates                  ✓    │     miktar (MarketNumeral, sağa yaslı) │ ad
│   2 adet │ sivri biber              ◌    │     var = ✓ Zeytin küçük; eksik = boş halka
│          │ yerine: çarliston biber  →    │     + ad altında Mercan ince çizgi
│  1 y.k.  │ tereyağı                 ✓    │     ikame ipucu satır içi (Kobalt link)
│          │ tuz, karabiber                │
│ Eksik 1 malzemeyi listeye ekle  →        │  ⑧ SecondaryAction (Mürekkep metin)
│ ──────────────────────────────────────── │
│ HAZIRLANIŞI                     5 adım   │  ⑨ StepLedger: büyük dar numara + serif
│  1   Biberleri halka halka doğra,        │     metin, kutusuz; ölçü/süre Mercan
│      tereyağında 3 dk kavur.             │
│  2   …                                   │
│ ──────────────────────────────────────── │
│ BESİN DEĞERİ · porsiyon başına           │  ⑩ tipografik tablo (4 sütun rakam),
│ 310     15 g     12 g      24 g          │     kart/halka grafik yok
│ kcal    protein  karbonh.  yağ           │
│ ──────────────────────────────────────── │
│ TEKNİKLER                                │  ⑪ bağlantı listesi (RuledRow.link)
│ Domates kabuğu nasıl soyulur        →    │
│ ──────────────────────────────────────── │
│ NOTUM                         Düzenle    │  ⑫ not: New York italik, puan ★★★★☆
│ "Biraz daha az tuz"   ★★★★☆               │     (MarketNumeral değil, sistem sembolü)
│ 8 Aralık                                 │
│ Vejetaryen · Hızlı · Bütçe dostu         │  ⑬ etiketler: tek düz metin satırı (emoji yok)
├──────────────────────────────────────────┤
│ ┌──────────────────────────────────────┐ │  ⑭ PrimaryBar (safeAreaInset, pinned)
│ │        Pişirmeye başla               │ │     Mercan dolgu — ekrandaki TEK dolgu
│ └──────────────────────────────────────┘ │     arka plan: düz Kâğıt + üst Cetvel çizgi
└──────────────────────────────────────────┘     (gradient perde kalkar)
```

Bugünden farklar: hero üstündeki beyaz başlık + siyah gradient perde kalkar; üst üste binen
yuvarlak köşeli "kâğıt sayfa" kalkar; üç renkli StatTile → FactLine; emojili etiket bulutu →
⑬ düz satır; malzeme/adım/besin kartları → cetvel; "AI tarifi" mor kapsül → ② etiketinde
"AI TARİFİ" Kobalt kelime.

### Hareket — tek ifade anı
Kaydırırken ① sahnedeki tabak (dekupe katman ayrıysa yalnız tabak; değilse tüm kare) ilk 200 pt
kaydırma boyunca **6° döner ve %94'e küçülür** (`motion.turn`, scroll-bağlı). Reduce Motion: yok.

### SE
- ① kare ama yükseklik ekranın %45'iyle sınırlı (yanlardan kırpılır, kap merkezde kalır).
- Katlama çizgisi ⑤'in altında; ⑭ her zaman görünür.

### Pro Max
- ① kare, değişiklik yok (zaten ekran genişliği). ⑦ miktar sütunu genişliği sabit (SYSTEM).

### iPad (regular) — "açık yemek kitabı"
- İki sütun: **sol** ① `sofra` sabit (kaymaz), altında ②③④⑤; **sağ** ⑥-⑬ kayar, okuma ölçüsü
  ≤ ~600pt. ⑭ sağ sütunun altında pinned.
- Tarifler split view içinde gösterildiğinde sağ sütun içinde aynı iki sütun değil, tek sütun +
  ① üstte (genişlik < 700pt kuralı).

## Durumlar
- **Hepsi var:** ⑥ "6/6 · hepsi dolabında"; ⑧ gizli.
- **Eksik var:** ⑧ "Eksik {n} malzemeyi listeye ekle"; dokununca alert (korunur, test bekliyor):
  "{n} malzeme alışveriş listene eklendi." / "Eksik malzemeler zaten alışveriş listende." + Tamam.
  (İleride `PlacedToast`'a dönüşebilir — test göçü gerekir; bu tur alert kalır.)
- **Alerjen çakışması:** ⑥'nın üstünde Mercan sol çizgili 2-3 satır metin (kutu değil):
  "Alerjen listendekileri içeriyor: gluten" + ikame cümleleri.
- **Görsel yok** (AI/içe aktarılan/kendi tarifim): ① yerine kare Kâğıt alan içinde EmptyPlate
  (Cetvel daire + baş harf). Kendi tarifimde kullanıcı fotoğrafı varsa olduğu gibi, kare kırpılmış.
- **Adım yok:** ⑨ "Bu tarifin adımları yok" Kurşun; ⑭ yine "Pişirmeye başla" (pişirme modu
  kendi boş durumunu gösterir).
- **Besin yok:** ⑩ gizli. **Teknik yok:** ⑪ gizli. **Not yok:** ⑫ "Kendine küçük bir not bırak" +
  "Not ekle" (`recipe_note_edit`).
- **Kaydedilmiş (AI/içe aktarılmış) tarif:** toolbar `…` menüsü "Kayıtlı tariflerimden sil" (onay).
- **Widget'tan sheet içinde:** sol üst "Kapat".
- **AX5:** ⑦ iki sütun → tek sütun (miktar ad'ın üstünde küçük satır); ⑨ numara metnin üstünde;
  ⑩ dört rakam 2×2; ⑭ yüksekliği büyür, metin kesilmez; MatchMark noktasız.

## Etkileşim
- Toolbar: favori kalp (`favorite_toggle`, haptic `.selection`), koleksiyon (`add_to_collection`),
  paylaş (`recipe_share`), `…`.
- ⑦ satır uzun bas: "Malzeme rehberi", "Listeye ekle", "Dolabımda göster". Eksik satır dokun →
  ikame sheet'i (`substitution_hint` → `substitutions_done`).
- Porsiyon −/+ miktarları anında ölçekler (`motion.count`); "Tarif 2 kişilik · sıfırla"
  (`servings_reset`) yalnız değiştiyse ⑥ altında.
- ⑨ adıma dokun → pişirme modu o adımdan açılır.
- Detayda **Şefe sor** girişi: ⑨ başlığının sağında Kobalt "Şefe sor" (chef chat, tarif bağlamıyla).

## Metin
| Yer | Metin |
|---|---|
| ② | {KATEGORİ} · {YÖRE} · (AI TARİFİ) |
| ⑤ | {n} dk · {n} kişi · {kolay/orta/zor} |
| ⑥ | Malzemeler · {n} kişi · "{a}/{b} dolabında" / "hepsi dolabında" |
| ikame | yerine: {ad} · ( · dolabında var) |
| ⑧ | Eksik {n} malzemeyi listeye ekle |
| ⑨ | Hazırlanışı · {n} adım · Şefe sor |
| ⑩ | Besin değeri · porsiyon başına · kcal · protein · karbonhidrat · yağ · "Tahmini değerlerdir." |
| ⑪ | Teknikler |
| ⑫ | Notum · Düzenle · Kendine küçük bir not bırak · Not ekle |
| ⑭ | Pişirmeye başla |

## Erişilebilirlik
- Okuma sırası: geri → başlık ③ (header) → ② → ⑤ → ④ → toolbar düğmeleri → ⑥ … → ⑭.
- ① `accessibilityHidden` değil: "Menemen'in fotoğrafı: sahan içinde" (kısa, `Recipe` görsel
  açıklaması yoksa yalnız "Tarif fotoğrafı").
- ⑦ satırı: "2 adet sivri biber, dolabında yok. Yerine çarliston biber kullanabilirsin." 
- Toolbar etiketleri: "Favorilere ekle"/"Favorilerden çıkar" (test eşitliği), "Koleksiyona ekle",
  "Paylaş", "Diğer seçenekler".

### UI testlerinin kullandığı (korunacak)
`navigationBars["<tarif adı>"]` (ör. "Menemen" — `navigationTitle(recipe.title)` kalır, büyük
başlık olmasa da) · `start_cooking` · `add_missing_to_shopping` (+ ardından `alerts` + "Tamam") ·
`favorite_toggle` (label "Favorilere ekle" ⇄ "Favorilerden çıkar") · `add_to_collection` ·
`recipe_note_edit` · `recipe_note_editor` · `recipe_note_star_<1-5>` · `recipe_note_save` ·
`recipe_note_text` (staticText, label = not metni) · `servings_value` · `servings_reset` ·
`nutrition_card` (⑩ kapsayıcı) · `substitution_hint` · `substitutions_done` · `recipe_share` ·
`recipe.technique.<id>` · `recipe_tags` (⑬).

## Kabul kriterleri
1. Hero kenardan kenara kuşbakışı foto; üstünde gradient ve beyaz başlık yok.
2. Başlık görselin altında kâğıtta, Archivo dar; süre/porsiyon/zorluk tek metin satırı.
3. Malzemeler asılı iki sütun, kutusuz; eksik satır boş halka + Mercan ile, renksiz de anlaşılır.
4. Ekranda tek Mercan dolgu (Pişirmeye başla); emoji yok.
5. Kaydırınca tabak hafifçe dönüyor (Reduce Motion'da dönmüyor).
6. iPad'de görsel solda sabit, metin sağda kayıyor.
