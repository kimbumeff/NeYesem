# Ana Sayfa — `home`

Kod: `Views/HomeView.swift` (+ `Features/Discovery/CuratedCollectionsViews.swift`) · CI: `01-ana-sayfa`
Bağlı: `UX.md` §3.1, DIRECTION §4.1-4.4, §10 ritim örneği.

## İş
"Bu akşam ne yapsam, elimde var mı?" sorusuna **3 saniyede tek bir tabakla** cevap. Başarı:
açılışta ilk ekranda tabak + MatchMark + tek dokunuşla detay; ikinci bakışta 3-5 alternatif.

## Giriş / çıkış
- Giriş: soğuk açılış (varsayılan sekme), sekme çubuğu, onboarding bitişi, kutlama sonrası.
- Çıkış: Tarif detayı (push), Tarifler sekmesi (mod ayarlı), Kategori listesi (push),
  Haftalık menü (push), Koleksiyon (push), Tarif defterim (push), Mutfak rehberi (push),
  Şefe sor (push), Profil (sheet), Dolaba ekle (sheet).

## Veri
`store.cookableNow`, `store.safeMatches` (tier `.oneMissing`), `HeroRecipePicker.pick(cookable:oneAway:hour:)`,
`store.waitingItems` + `daysInPantry` + son kullanma (Dolabım ile aynı tazelik kaynağı),
`RecipeCategory.allCases` + kategori başına tarif sayısı, `RemoteFlags.curatedCollectionsJSON`,
`flags.isMealPlannerEnabled`, `MealPlanStore` (plan var mı), `flags.isChefChatEnabled`,
`store.preferences.favoriteRecipeIds.count`.

## Yerleşim — iPhone 6.1" (öncelik numaralı)

```
┌──────────────────────────────────────────┐
│ Ne Yesem?                          (◯)   │  nav: büyük başlık değil, inline "Ne Yesem?"
│                                          │  sağ: avatar  [Profil ve tercihler]
│ SALI · AKŞAM                             │  ② küçük BÜYÜK HARF etiket (Kurşun)
│ Bu akşam                     ╭────────── │
│ Menemen                    ╭─╯  sofra    │  ① MANŞET: tabak dairesi sağ-üstten taşar
│ ━━━━━━━━━━━              │   tabak      │     (genişliğin ~%110'u, sağdan %20 kırpık)
│ 5/6  ● ● ● ● ● ◌          ╰─╮  dekupe    │     başlık Archivo dar, solda, tabağın
│ 20 dk · 2 kişi · kolay      ╰────────── │     ÜSTÜNE yazılmaz (sol kolon)
│ Eksik: biber                             │     MatchMark L + FactLine + "Eksik: biber"
│ ┌──────────────────────┐                 │
│ │  Tarife bak        → │                 │  ③ birincil: Mercan metin düğme değil →
│ └──────────────────────┘                 │     bu ekranda Mercan dolgu YOK (bkz. not)
│- - - - - - - - - - - - - - SE katlama - -│
│ ──────────────────────────────────────── │
│ DOLABINDA BEKLEYENLER          Tümü →    │  ④ RuleSectionHeader
│  (yoğ)   (dom)   (biber)  (sarım…        │     CounterShelf: dekupe malzeme daireleri
│  Yoğurt  Domates Biber    Sarımsak       │     kutusuz, altta ad + FreshnessMark
│  yarın   2 gün   2 gün    5 gün          │     ("yarın" Hardal, rakam MarketNumeral)
│ ──────────────────────────────────────── │
│ DOLABINDAKİLERLE YAPABİLECEKLERİN  12 →  │  ⑤ cetvelli liste, en fazla 4 satır
│ (○) Tereyağlı Sahanda Yumurta   6/6      │     PlateCircle 64 + ad + FactLine + MatchMark S
│     8 dk · kolay                ●●●●●●   │
│ ─────────────────────────────────────    │
│ (○) Kısır                       7/8      │
│ ...                                      │
│ ──────────────────────────────────────── │
│ KATEGORİLER                              │  ⑥ İNDEKS (IndexRow)
│ Çorba ·························· 34      │     rakam kategori renginde, 2pt çizgi solda
│ Kahvaltı ······················· 41      │     9 kategori, tamamı (kaydırma yok)
│ Ana yemek ······················ 58      │
│ ...                                      │
│ ──────────────────────────────────────── │
│ BU HAFTA                                 │  ⑦ İFADE: tek cümle + eylem (plan yoksa)
│ Haftanın menüsü daha yok.                │     plan varsa: "Bugün: Mercimek çorbası ·
│ Dolabına göre bir dakikada çıkaralım. →  │      Yarın: Karnıyarık" + "Menüyü aç →"
│ ──────────────────────────────────────── │
│ ┌──────────────────────────────────────┐ │  ⑧ TEK FOTO: öne çıkan koleksiyon
│ │        sofra sahnesi (kenardan        │ │     tam genişlik (kenar boşluğu yok),
│ │        kenara, kare değil 4:3)        │ │     köşesiz; altında 2 satır metin
│ └──────────────────────────────────────┘ │
│ KOLEKSİYON                               │
│ Yirmi dakikada akşam yemeği     12 tarif │
│ Tüm koleksiyonlar →                      │
│ ──────────────────────────────────────── │
│ Tarif defterim · 4 favori             →  │  ⑨ BAĞLANTI LİSTESİ (RuledRow, ikon yok,
│ Şefe sor                              →  │     yalnız metin + chevron)
│ Mutfak rehberi                        →  │
└──────────────────────────────────────────┘
[ Ana Sayfa | Tarifler | Ekle | Dolabım | Alışveriş ]   sistem tab bar
```

Neden bu sıralama: ① kararı verir; ④ "bunlar bozulmadan kullan" (israf işi, en yüksek duygusal
değer); ⑤ alternatifler; ⑥ keşfe kapı; ⑦⑧⑨ haftalık/editoryal, aşağıda.
Kalıp sırası: manşet → tezgâh dizisi → cetvelli liste → indeks → ifade → tek foto → bağlantı
listesi. Ardışık tekrar yok. Kart sayısı: 0.

**Mercan kuralı:** Ana Sayfa'da Mercan dolgu yok; ③ "Tarife bak →" Mürekkep metin + ok
(SecondaryAction). Manşetin tamamı zaten dokunulabilir. Mercan yalnız MatchMark'ın eksik
halkasında ve "Eksik: biber" kelimesinde.

**Selamlama:** bugünkü emojili "Akşam yemeği vakti 🍲" kalkar → ② "SALI · AKŞAM" etiketi +
manşet üst satırı öğüne göre: "Bu sabah" / "Öğlene" / "Bu akşam" / "Gece için".

### SE (375×667)
- Kenar boşluğu compact değer. Tabak %95 genişlik, sağdan %25 kırpık; başlık 2 satır.
- SE katlama çizgisi ③'ün hemen altında: manşet + eylem tam görünür, ④ başlığı ucundan görünür.
- CounterShelf en az 3,5 öğe gösterir (kaydırılabilir olduğu belli olsun).

### Pro Max (440)
- Fazla genişlik tabağa: %115 taşma. Liste satırında daire 72pt. Başka değişiklik yok.

### iPad (regular)
- İki sayfa: **sol sayfa** ① manşet (tabak sol sayfayı doldurur, kenardan taşar) + ④ dizisi;
  **sağ sayfa** ⑤ liste (8 satır) + ⑥ indeks. ⑦⑧⑨ altta tam genişlikte, ⑧ iki koleksiyon yan yana.
- Yatayda aynı; Split View compact'ta iPhone düzeni.

## Bölüm kalıpları ve gerekçe
| # | Kalıp | Bileşen | Neden |
|---|---|---|---|
| ① | manşet | `PlateCircle(.heroBleed)`, `MatchMark(.large)`, `FactLine`, `SecondaryAction` | Tek karar, büyük gerçek görsel |
| ④ | tezgâh dizisi | `RuleSectionHeader`, `CounterShelf`, `FreshnessMark` | Malzemeler nesne gibi dizilir, kutu değil |
| ⑤ | cetvelli liste | `RuledRow` + `PlateCircle(.row)` + `MatchMark(.small)` | Tarama hızı |
| ⑥ | indeks | `IndexRow` | İmza hamlesi 4 |
| ⑦ | ifade | `RuleSectionHeader`, metin + `SecondaryAction` | Tek cümle, kalabalık yapmaz |
| ⑧ | tek foto | `CollectionPlate` (sofra, full-bleed) | Editoryal nefes |
| ⑨ | bağlantı listesi | `RuledRow(.link)` | Araçlara sessiz kapı; renkli daire-ikon karoları kalkar |

## Durumlar
- **İlk açılış / dolap boş:** ① → `EmptyPlate` manşeti: boş Cetvel tabak (taşan, aynı yerde) +
  "Dolabın henüz boş" + "Elindekileri ekle, ne pişireceğini hemen gösterelim." + birincil
  **Mercan dolgu** "Dolabını doldur" (`home_onboarding_add`; bu durumda ekrandaki tek Mercan dolgu).
  ④ ⑤ gizli. ⑥ ⑦ ⑧ ⑨ görünür (keşif dolap olmadan da çalışır).
- **Dolap var, hazır tarif yok:** ① 1-eksik tarifle dolar ("Bir malzemeyle: Kısır", MatchMark 7/8);
  dokununca Tarifler `1 Malzeme Al` modunda. Altına Kobalt `ChefVoice` satırı: "Ya da Şef
  elindekilerden bir şey bulsun →" (AI Şef'i açar).
- **Hiç uygun tarif yok** (alerji/sevmediklerle hepsi elendi): ① EmptyPlate "Tercihlerinle uygun
  tarif kalmadı" + "Tercihlerini gözden geçir" (Profil).
- **Bekleyen yok:** ④ gizlenir (boş bölüm başlığı gösterilmez).
- **Plan özelliği kapalı (flag):** ⑦ gizli. **Şefe sor kapalı:** ⑨'dan satır düşer.
- **Koleksiyon JSON yok/bozuk:** ⑧ gizli (yerel varsayılan koleksiyon varsa o).
- **Görsel yok:** `PlateCircle` baş harf fallback'i.
- **Yükleniyor:** yerel; iskelet yok.
- **Çevrimdışı:** `OfflineBanner`; ekran tamamen çalışır.
- **AX5:** ① tabak manşetin **üstüne** ayrı satır olarak (taşma korunur, yükseklik ekranın %40'ı
  tavan), metin altta tam genişlik; MatchMark noktasız; ④ dikey liste olur (en fazla 3 öğe +
  "Tümü"); ⑥ satırlarında noktalı dolgu kalkar, sayı ad altına iner.

## Etkileşim ve hareket
- ① dokun → tarif detayı (tabak dairesi zoom geçişi, iOS 18+). Uzun bas: context menu
  "Favorilere ekle / Eksikleri listeye ekle / Paylaş".
- ④ öğe dokun → Tarifler sekmesi, arama = malzeme adı, mod Tüm Tarifler. Uzun bas: "Dolabımda
  göster".
- ⑤ satır → detay; sağdan kaydırma yok (liste kısa, gereksiz).
- ⑥ satır → `CategoryRecipesView` (push).
- Açılışta yalnız ① opaklık (`motion.fade`). Dolap değişince ① MatchMark sayaç (`motion.count`) +
  `.sensoryFeedback(.impact(.soft))` (bugünkü tetik korunur).
- `staggeredAppear`, `railScrollTransition`, `PressableCardStyle` ölçeği kalkar.

## Metin (TR, son hali)
| Yer | Metin |
|---|---|
| Nav başlığı | Ne Yesem? |
| ② etiket | `GÜN · ÖĞÜN` ör. "SALI · AKŞAM" (tr_TR büyük harf) |
| ① üst satır | Bu sabah / Öğlene / Bu akşam / Gece için |
| ① eksik | Eksik: {ad} · Hepsi dolabında |
| ③ | Tarife bak |
| ④ başlık | Dolabında bekleyenler · sağ: Tümü |
| ⑤ başlık | Dolabındakilerle yapabileceklerin · sağ: "{n}" + ok (etiket "Tümünü gör, {n} tarif") |
| ⑥ başlık | Kategoriler |
| ⑦ | BU HAFTA · "Haftanın menüsü daha yok." · "Dolabına göre bir dakikada çıkaralım." |
| ⑦ (plan var) | "Bugün: {tarif}" · "Menüyü aç" |
| ⑧ | KOLEKSİYON · {koleksiyon adı} · {n} tarif · Tüm koleksiyonlar |
| ⑨ | Tarif defterim · Şefe sor · Mutfak rehberi |
| Boş | Dolabın henüz boş · Elindekileri ekle, ne pişireceğini hemen gösterelim. · Dolabını doldur |
| Hazır yok | Bir malzemeyle: {tarif} · Ya da Şef elindekilerden bir şey bulsun |
EN ipucu: "Tonight" / "Waiting in your pantry" / "Cook with what you have" — Türkçe ~%30 uzun,
⑤ başlığı SE'de 2 satıra kırılabilir; sağdaki sayı başlıkla aynı satırda kalmazsa alta iner.

## Erişilebilirlik
- Okuma sırası: nav → ② + ① (tek öğe) → ④ başlık → öğeler → ⑤ … → ⑨.
- ① etiketi (korunur): "{n} tarif şimdi hazır, {m} tarif bir malzeme uzakta" + değer:
  "Öneri: Menemen, 20 dakika, 6 malzemeden 5'i var". `.isButton`.
- Bölüm başlıkları görsel olarak BÜYÜK HARF, **accessibilityLabel cümle düzeninde** (`.isHeader`).
- Avatar: "Profil ve tercihler". CounterShelf öğesi: "Yoğurt, yarın bozuluyor".

### UI testlerinin kullandığı (korunacak)
- `navigationBars["Ne Yesem?"]` — nav başlığı tam bu metin.
- `home_cta` (① düğmesi) · `home_onboarding_add` · `home_category_<rawValue>` · `home_favorites`
  (⑨ "Tarif defterim" satırı) · `home_meal_planner` (⑦) · `home_kitchen_guide` · `home_chef_chat`
  · `home.collectionsRail` (⑧ kapsayıcı) · `collection.<id>`.
- Etiketi tam `Dolabındakilerle yapabileceklerin` olan bir öğe (⑤ başlığı; görsel büyük harf
  olsa da label bu metin).
- `buttons["Profil ve tercihler"]`.

## Kabul kriterleri (ekran görüntüsünden)
1. İlk ekranda (6.1" ve SE) tabak dairesi sağ kenardan taşıyor, başlık sol kolonda, görselin üstünde metin yok.
2. MatchMark "5/6" Archivo rakam + nokta dizisi; gri tonlamada dolu/boş ayırt ediliyor.
3. Ekranda yuvarlak gölgeli içerik kartı yok; Mercan dolgu yok (boş durumda tam bir tane).
4. Kategoriler noktalı indeks; emoji, renkli daire yok.
5. Ardışık iki bölüm aynı kalıpta değil; selamlamada emoji yok.
6. Koyu modda zemin kömür, tabak dekupe olduğu için kutusuz.
7. AX5'te hiçbir metin kesilmiyor, MatchMark noktasız.
