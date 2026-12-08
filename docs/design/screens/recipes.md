# Tarifler (keşif + arama + filtre) — `recipes`

Kod: `Views/RecipeBrowserView.swift`, `Features/Discovery/{DiscoveryComponents,DiscoveryModels,RecipeFilterSheet}.swift`,
`Views/CategoryRecipesView.swift` · CI: `02-dolabimdakilerle`, `03-bir-malzeme-al`, `20-arama`,
`21-filtre`, `22-filtreli-liste`

## İş
305 tarif içinde **dolabıma göre** doğru tabağı bulmak: önce "şimdi yapabileceklerim", sonra
"bir malzeme alırsam", sonra her şey. Başarı: mod seçimi tek dokunuş; arama Türkçe harfsiz
yazımda bile ilk sonuçta; filtre ≤ 3 dokunuş.

## Giriş / çıkış
- Giriş: sekme; Ana Sayfa "Tümünü gör" (mod ayarlı, `RootView.recipeMode`); Ana Sayfa bekleyen
  malzeme (arama dolu).
- Çıkış: Tarif detayı (push; iPad'de sağ sütun), Filtre (sheet), AI Şef (`open_chef`,
  fullScreenCover), **Tarif defterim** (push, yeni giriş).

## Veri
`store.safeMatches` (alerjiye göre süzülmüş), `DiscoveryMode`, `DiscoveryFilters`, `RecipeFilter`,
`RecipeSearchFilter`, `RecipeCategory`, `Region`, `RecipeOrdering`, `store.preferences`.

## Yerleşim — iPhone 6.1"

```
┌──────────────────────────────────────────┐
│ Tarifler                  (📖) (Şef) (⚙) │  nav büyük başlık "Tarifler"
│                                          │  sağ: Defterim (book), AI Şef, Filtre
│ ┌ 🔍 Tarif ya da malzeme ara ─────────┐  │  ① sistem arama alanı (searchable)
│ [ Dolabımdakilerle | 1 Malzeme Al | Tüm ]│  ② sistem segmented (mod) — korunur
│                                          │
│ 12 tarif · elindekiyle                   │  ③ sonuç ifadesi (Kurşun, MarketNumeral)
│ Hızlı  Kahvaltı  Vejetaryen  Ekonomik  → │  ④ WordFilterRow: hızlı kelime filtreleri
│        ‾‾‾‾‾‾‾‾                          │     seçili = altı çizili Mürekkep
│ ──────────────────────────────────────── │
│ KAHVALTI ························· 5     │  ⑤ kategori bölüm başlığı = IndexRow
│ (○) Menemen                      5/6     │     (yapışkan, sticky header)
│     20 dk · kolay · eksik: biber ●●●●●◌  │  ⑥ RuledRow: PlateCircle 64, ad (SF
│ ─────────────────────────────────────    │     Headline), FactLine, eksik adı Mercan,
│ (○) Tereyağlı Sahanda Yumurta    6/6     │     MatchMark S sağda
│ ...                                      │
│ ÇORBA ···························· 3     │
│ ...                                      │
└──────────────────────────────────────────┘
```

**Yöresel** (bugünkü renkli kare karusel) kalkar → ④'ün ikinci satırı olarak kelime satırı
"Yöre: Ege · Karadeniz · Güneydoğu · İç Anadolu …" (yalnız mod `Tüm Tarifler` ve yöre filtresi
boşken; `region_<rawValue>`). Bayrak/harita emojisi yok.

**Filtre etkinken** ③ şu olur: "17 tarif · 2 filtre" + sağda "Temizle" (`discovery_clear_filters`,
`discovery_result_count`). ④'te etkin filtreler önce, altı çizili.

**Arama sırasında:** ④ ve kategori başlıkları gizlenir; tek bölüm "ARAMA SONUÇLARI" (başlık
eşleşmeleri önce, sonra malzemeyle bulunanlar; ikinci grubun satırında "… içinde: kıyma" Kurşun).

### Mod farkları
| Mod | Sıra | Satırın ikinci satırı | MatchMark |
|---|---|---|---|
| Dolabımdakilerle | `byAvailability` | süre · zorluk | 6/6 dolu |
| 1 Malzeme Al | `byScore` | süre · **"1 malzeme eksik: biber"** (Mercan kelime) | 5/6 |
| Tüm Tarifler | A-Z | süre · zorluk · eksik sayısı ("3 eksik") | var/yok oranı |

### SE
- ② segmented etiketleri sığmazsa (Türkçe) sistem kısaltmaz: etiketler "Dolabımdakilerle / 1 Malzeme
  Al / Tüm Tarifler" sabit; SE'de segmented `.controlSize(.small)` değil, **iki satırlı değil**;
  sığmama durumunda AX bölümündeki menü davranışı devreye girer.
- ④ yatay kaydırılır; ilk görünümde 3 kelime + kesik dördüncü.

### Pro Max
- Satır dairesi 72pt.

### iPad
- `NavigationSplitView`: sol sütun (≈ 380pt) ①-⑥ aynen; sağ sütun tarif detayı (iPad yayılımı,
  `recipe-detail.md`). Seçim yokken sağda EmptyPlate "Bir tarif seç".
- Yatay, geniş: isteğe bağlı üç sütun yok; iki sütun yeter.

## Filtre sheet'i (`RecipeFilterSheet`)

```
┌ Temizle          Filtreler            (×) ┐  sheet, .large; Tezgâh yüzey
│ KATEGORİ                                  │
│ Çorba  Kahvaltı  Ana yemek  Salata        │  WordFilterRow (sarmalanır, çip bulutu değil:
│ Makarna  Tatlı  Atıştırmalık  İçecek      │   kutusuz kelimeler, seçili altı çizili + ✓
│ ──────────────────────────────────────    │   sesli okumada "seçili")
│ NE ZAMAN                                  │
│ Hızlı  Misafir  Ramazan  Bayram …         │
│ ──────────────────────────────────────    │
│ SÜRE         Fark etmez  ≤15  ≤30  ≤45 dk │  rakamlar MarketNumeral
│ ZORLUK       Kolay  Orta  Zor             │
│ YÖRE         Ege  Karadeniz …             │
│ BESLENME     Vejetaryen  Vegan  Glutensiz │
│ ──────────────────────────────────────    │
│ Sadece dolabımdakilerle            ( o)   │  sistem Toggle satırları
│ Sevmediklerimi gizle               ( o)   │
│ Sadece favorilerim                 ( o)   │
│ ┌──────────────────────────────────────┐  │
│ │        17 tarifi göster              │  │  PrimaryBar (Mercan, tek)
└──────────────────────────────────────────┘
```
Canlı sayı: seçim değiştikçe "17 tarifi göster" sayısı sayaçla güncellenir; 0 ise düğme
"Sonuç yok — filtreleri gevşet" ve devre dışı.

## Bölüm kalıpları
① sistem arama · ② sistem segmented · ③ ifade (tek satır) · ④ kelime satırı · ⑤ indeks başlığı ·
⑥ cetvelli liste. Kart yok. Gerekçe: liste ekranı yoğun tarama ister; çeşitlilik başlıkların
indeks tipografisinden ve sabit-sticky ritimden gelir.

## Durumlar
- **Dolap boş + mod Dolabımdakilerle:** EmptyPlate "Dolabın boş, şimdilik tüm tariflere bakalım"
  + "Dolabını doldur" (Ekle sheet'i) + ikincil "Tüm tarifler" (mod değiştirir).
- **Mod boş** (hazır yok): "Şu an tam tutan tarif yok." + "1 malzeme alırsan {n} tarif açılıyor"
  (dokununca mod değişir) + Kobalt "Şef bir şey bulsun".
- **Arama/filtre sonuçsuz:** `discovery_empty` — EmptyPlate "Sonuç yok" + "Yazımı değiştir ya da
  filtreleri temizle." + "Filtreleri temizle" (filtre varsa).
- **Alerji gizlemesi:** liste sonu dipnotu "Alerjenlerini içeren tarifler gizlendi." (korunur).
- **Görsel yok:** PlateCircle baş harf.
- **Çevrimdışı:** banner; her şey yerel. AI Şef düğmesi devre dışı değil (açınca kendi ekranı açıklar).
- **AX5:** satır dikey (daire 56 üstte, metin altta); ② segmented sığmıyorsa **Menu**'ye döner
  ("Gösterilen: Dolabımdakilerle ▾") — *bu durumda segmentedControls testi AX'te koşmaz; normal
  boyutta segmented kalır*; ④ kelimeleri sarmalanır.

## Etkileşim ve hareket
- Satır dokun → detay. Uzun bas: "Favorilere ekle", "Eksikleri listeye ekle", "Paylaş".
- Sağdan kaydırma: "Favori" (kalp, Mürekkep). Soldan kaydırma yok.
- Mod/filtre değişimi: liste `motion.fade` (bugünkü `.easeOut(0.25)` ile aynı süre ailesi); satır
  kaydırma/ölçek animasyonu yok. Sonuç sayısı `motion.count`.
- Arama 250 ms debounce (bugünkü `DebouncedRecipeSearch`).

## Metin
| Yer | Metin |
|---|---|
| Nav | Tarifler |
| Arama ipucu | Tarif ya da malzeme ara |
| Modlar | Dolabımdakilerle · 1 Malzeme Al · Tüm Tarifler |
| ③ | {n} tarif · elindekiyle / {n} tarif · bir malzemeyle / {n} tarif / {n} tarif · {k} filtre |
| Temizle | Temizle |
| Satır eksik | 1 malzeme eksik: {ad} · {n} eksik |
| Filtre sheet | Filtreler · Temizle · Kategori · Ne zaman · Süre · Zorluk · Yöre · Beslenme · Sadece dolabımdakilerle · Sevmediklerimi gizle · Sadece favorilerim · {n} tarifi göster |
| Toolbar etiketleri | Tarif defterim · AI Şef · Filtreler |
| Boş | Sonuç yok · Yazımı değiştir ya da filtreleri temizle. |

## Erişilebilirlik
- Satır tek öğe: "Menemen, 20 dakika, kolay, 6 malzemeden 5'i var, eksik biber" — etiket
  **tarif adını ve "1 malzeme eksik" ifadesini içermeli** (test predicate'leri).
- `filter_button` değeri: "Filtre yok" / "{n} filtre etkin" (korunur, test eşitlik kontrolü yapıyor).
- Kelime filtresi: `.isButton` + seçiliyse `.isSelected`.
- Sticky kategori başlıkları `.isHeader`.

### UI testlerinin kullandığı (korunacak)
`navigationBars["Tarifler"]` · `segmentedControls.buttons["Dolabımdakilerle" | "1 Malzeme Al" |
"Tüm Tarifler"]` (sistem segmented **şart**) · `discovery_mode` · `searchFields.firstMatch` ·
`discovery_empty` veya staticText "Sonuç yok" · `filter_button` (+ value metinleri) ·
`filter_category_<raw>` · `filter_occasion_<raw>` · `filter_time_any` / `filter_time_<dk>` ·
`filter_difficulty_<raw>` · `filter_region_<raw>` · `filter_diet_<raw>` · `filter_only_cookable` ·
`filter_exclude_disliked` · `filter_only_favorites` · `filter_clear` · `filter_apply` ·
`discovery_result_count` · `discovery_clear_filters` (listenin **üstünde**) · `region_<raw>` ·
`open_chef` · `recipe_tags`. Yeni: `recipes_library` (Defterim düğmesi).

## Kabul kriterleri
1. Kategoriler noktalı indeks başlıklarıyla ayrılıyor; renkli daire/emoji yok.
2. Yöresel karusel yok; yöreler kelime satırı.
3. Satırlarda tabak dairesi + MatchMark S; kart yok.
4. "1 Malzeme Al" modunda eksik malzeme adı Mercan kelime olarak görünüyor.
5. Filtre sheet'inde çip bulutu yok; seçili kelimeler altı çizili; tek Mercan düğme.
6. SE'de segmented üç etiketi kesilmeden gösteriyor.
