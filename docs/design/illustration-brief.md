# Görsel üretim brief'i — "Kuşbakışı Sofra" fotoğrafları

Sahibi: art-director · Tarih: 2026-12-08 · Bağlı: `DIRECTION.md` §7
Kapsam: 305 tarif (`recipe-<id>`) + 114 malzeme (`ing-<slug>`) görselinin yerel ComfyUI Flux ile
**fotoğrafik** olarak yeniden üretimi. Bugünkü düz vektör stil (krem zemin, clip-art, sahte gölge
elipsi) emekli. Promptlar İngilizce (Flux İngilizce'de daha tutarlı), açıklamalar Türkçe.

## 1. Amaç

Tek bir çekim protokolüyle çekilmiş gibi duran, ev sofrası gerçekliğinde, tam tepeden yemek ve
malzeme fotoğrafları. Bir kullanıcı 20 görseli yan yana gördüğünde "aynı fotoğrafçı, aynı mutfak,
aynı pencere" demeli. "AI üretimi" dedirten hiçbir iz olmamalı (aşağıda red kriterleri).

## 2. Çekim protokolü (her görselde sabit)

| Parametre | Değer |
|---|---|
| Açı | Tam tepeden, 90°, kamera yere paralel. Perspektif bozulması yok. |
| Işık | Tek kaynak: soldan-üstten (saat 10) yumuşak, dağınık pencere ışığı. Gölge sağ-alta, kısa, yumuşak kenarlı. Hafif doğal kontrast. |
| Renk | Doğal, hafif sıcak beyaz dengesi (~5200K). Doygunluk gerçekçi; "Instagram filtresi" yok. |
| Odak | Tüm kare keskin (tepeden çekimde alan derinliği oyunu yok). |
| Kadraj | 1:1, 1024×1024 üretim. Ana kap merkezde, karenin %65-75'i. |
| Yardımcı nesne | En fazla 1 (ekmek dilimi, limon, tahta kaşık, keten peçete köşesi) ve kadraj kenarından **taşar**. |
| Yasak | Eller, insan, yazı, logo, marka, etiket, buhar, duman, saçılmış konfeti-garnitür, çatal-kaşık yığını. |

### Zeminler (yalnızca 3; tarif kategorisine göre)

| Zemin | Prompt ifadesi | Kategoriler |
|---|---|---|
| Mermer | `pale grey-veined white marble kitchen countertop` | Çorba, Salata, Tatlı |
| Meşe | `light natural oak wooden dining table, subtle grain` | Kahvaltı, Ana yemek, İçecek |
| Keten | `natural undyed linen tablecloth with soft creases` | Makarna, Atıştırmalık/meze |

### Kaplar (Türk ev gereçleri — tarife göre seç)

`two-handled aluminium sahan pan`, `hammered copper sahan`, `unglazed terracotta güveç dish`,
`plain white porcelain bowl`, `shallow white enamel plate`, `tulip-shaped Turkish tea glass on a
small saucer`, `rectangular dark steel oven tray`, `glazed earthenware bowl`. Desenli
(`hand-painted Kütahya rim`) kap her ~6 tarifte en fazla 1.

## 3. Çıktılar ve isimlendirme

Her tarif için **bir** üretim, **iki** dışa aktarım:

| Dosya | İçerik | Format | Kullanım |
|---|---|---|---|
| `recipe-<id>-sofra` | Zeminli tam kare sahne | JPEG/HEIC, 1024², ≤ 220 KB | Detay hero, site, App Store, büyük widget |
| `recipe-<id>` | Sadece kabın dekupe dairesi (zemin + yardımcı nesne kesilir), şeffaf | PNG alfa, 768², ≤ 250 KB | Listeler, raflar, küçük widget, watch |
| `ing-<slug>` | Dekupe malzeme, şeffaf | PNG alfa, 512², ≤ 150 KB | Dolabım, hızlı ekle, malzeme listeleri |

`recipe-<id>` adı korunuyor ki mevcut `Illustration` arama mantığı çalışmaya devam etsin; `-sofra`
varyantının eklenmesi frontend-engineer'ın işi (Faz 3). Gölge **dekupeye gömülmez**; gerekiyorsa
UI tarafında çok hafif temas gölgesi SYSTEM.md'de tanımlanır.

## 4. ComfyUI hattı

1. **Model:** Mevcut hatla aynı Flux.1 [dev] (lisans: dev ağırlıkları ticari olmayan lisanslı,
   *çıktıların* ticari kullanımına izin veriyor — yayın öncesi lisans metni tekrar okunmalı;
   yedek: Apache-2.0 lisanslı Flux.1 [schnell]).
2. **Ayarlar (başlangıç):** 1024×1024, 28-32 adım, sampler `euler`, scheduler `simple` veya
   `beta`, FluxGuidance **2.5-3.0** (3.5 üstü yemeği plastikleştiriyor). Kategori başına sabit
   seed aralığı tut; beğenilen seed'i tarif kaydına yaz.
3. **Negatif prompt:** Flux dev CFG=1 ile negatif promptu yok sayar. Aşağıdaki negatif listeyi
   yalnızca CFG>1 kullanan bir iş akışında (ör. dynamic thresholding) uygula; aksi halde aynı
   yasakları pozitif ifadeyle bastır ("no hands", "no text" yerine "an empty table around the
   dish" gibi).
4. **Dekupe:** BiRefNet (MIT lisanslı) ile maske → kenar 1-2 px yumuşatma → alfa PNG.
   (BRIA RMBG-2.0 ticari olmayan lisanslı; kullanma.) Tarifte kap dairesi dışındaki her şey
   kesilir; yardımcı nesne kaba değiyorsa ikinci üretim yap.
5. **Pilot kapısı:** Önce aşağıdaki 5 tarif + 5 malzeme + 5 rastgele tarif üretilir, sahip
   onayı alınır, sonra toplu üretim. Toplu üretimde her 20 görselde bir yan yana kontrol kağıdı
   (contact sheet).

## 5. Prompt şablonları

### Tarif (sofra sahnesi)
```
Top-down overhead food photograph, camera exactly 90 degrees above the table.
{DISH_DESCRIPTION} served in {VESSEL}, centred, filling about 70 percent of the frame.
Placed on {SURFACE}. {PROP_OPTIONAL}, partly cut off by the edge of the frame.
Soft diffused daylight from a window at the upper left, short soft shadows falling to the
lower right. Real Turkish home cooking, honest and slightly imperfect, natural colours,
no styling tricks. Everything in sharp focus. Editorial cookbook photography, shot on a
full-frame camera, 50mm, natural colour grading. Empty table around the dish.
```

### Malzeme (dekupe için)
```
Top-down overhead product photograph, camera exactly 90 degrees above.
{INGREDIENT_DESCRIPTION}, centred, filling about 60 percent of the frame, on a seamless flat
warm off-white paper background (#EFEBE3). Soft diffused daylight from the upper left, one
short soft shadow to the lower right. Fresh, real, slightly imperfect produce from a Turkish
street market. Sharp focus, natural colours, nothing else in the frame.
```
Paketli ürünler (un, şeker, süt, yoğurt, salça, yağ): **içeriği küçük bir kapta** çek
(`a small plain white porcelain bowl of ...`), paket/şişe/marka asla.

### Negatif (yalnızca CFG>1 iş akışlarında)
```
hands, fingers, people, text, letters, watermark, logo, brand, label, packaging, steam, smoke,
glossy plastic look, oversaturated, HDR, vignette, bokeh, shallow depth of field, tilted angle,
45 degree angle, perspective, dark moody background, black background, studio flash, rim light,
cartoon, illustration, vector, 3d render, clay, cutlery pile, confetti garnish, extra plates,
duplicated food, deformed vessel, warped rim
```

## 6. Örnek promptlar — 5 tarif

**recipe-menemen** (Kahvaltı → meşe)
```
Top-down overhead food photograph, camera exactly 90 degrees above the table.
Turkish menemen: soft scrambled eggs cooked with chopped tomatoes and thin green peppers,
glossy orange-red juices, a few flecks of red pepper flakes, served in a hammered copper sahan
pan with two small handles, centred, filling about 70 percent of the frame. Placed on light
natural oak wooden dining table, subtle grain. A torn piece of crusty white bread, partly cut
off by the right edge of the frame. Soft diffused daylight from a window at the upper left,
short soft shadows falling to the lower right. Real Turkish home cooking, honest and slightly
imperfect, natural colours. Everything in sharp focus. Editorial cookbook photography,
natural colour grading. Empty table around the dish.
```

**recipe-mercimek-corbasi** (Çorba → mermer)
```
Top-down overhead food photograph, camera exactly 90 degrees above the table.
Turkish red lentil soup, smooth and velvety orange, a thin swirl of melted butter with
paprika on top and a pinch of dried mint, served in a plain white porcelain bowl, centred,
filling about 70 percent of the frame. Placed on pale grey-veined white marble kitchen
countertop. A lemon wedge on the table, partly cut off by the lower right edge of the frame.
Soft diffused daylight from a window at the upper left, short soft shadows falling to the
lower right. Real Turkish home cooking, honest and slightly imperfect, natural colours.
Everything in sharp focus. Editorial cookbook photography. Empty table around the dish.
```

**recipe-karniyarik** (Ana yemek → meşe)
```
Top-down overhead food photograph, camera exactly 90 degrees above the table.
Turkish karnıyarık: four whole fried eggplants split open lengthwise and filled with minced
meat, onion and tomato, each topped with a slice of tomato and a green pepper, glossy tomato
sauce around them, arranged in a rectangular dark steel oven tray, centred, filling about
70 percent of the frame. Placed on light natural oak wooden dining table. A folded natural
linen napkin, partly cut off by the top edge of the frame. Soft diffused daylight from the
upper left, short soft shadows to the lower right. Real Turkish home cooking, slightly
imperfect, natural colours. Everything in sharp focus. Empty table around the dish.
```

**recipe-kisir** (Salata → mermer)
```
Top-down overhead food photograph, camera exactly 90 degrees above the table.
Turkish kısır: fine bulgur salad tinted red with tomato and pepper paste, mixed with chopped
parsley, spring onion and mint, glistening with olive oil and pomegranate molasses, a few
crisp lettuce leaves tucked at one side, served in a shallow glazed earthenware bowl,
centred, filling about 70 percent of the frame. Placed on pale grey-veined white marble
kitchen countertop. Half a lemon, partly cut off by the left edge of the frame. Soft diffused
daylight from the upper left, short soft shadows to the lower right. Real Turkish home
cooking, natural colours. Everything in sharp focus. Empty table around the dish.
```

**recipe-sutlac** (Tatlı → mermer)
```
Top-down overhead food photograph, camera exactly 90 degrees above the table.
Turkish oven-baked rice pudding (fırın sütlaç): creamy white surface with a few naturally
browned, caramelised spots from the oven, a light dusting of cinnamon on one side, served in
a small unglazed terracotta güveç dish, centred, filling about 65 percent of the frame.
Placed on pale grey-veined white marble kitchen countertop. A small brass teaspoon, partly cut
off by the right edge of the frame. Soft diffused daylight from the upper left, short soft
shadows to the lower right. Real Turkish home cooking, honest, natural colours. Everything in
sharp focus. Empty table around the dish.
```

## 7. Örnek promptlar — 5 malzeme

**ing-domates**
```
Top-down overhead product photograph, camera exactly 90 degrees above.
Three ripe Turkish summer tomatoes, irregular and slightly ribbed, deep red with small green
stems, one cut in half showing the juicy interior, centred, filling about 60 percent of the
frame, on a seamless flat warm off-white paper background. Soft diffused daylight from the
upper left, one short soft shadow to the lower right. Fresh, real, slightly imperfect produce
from a Turkish street market. Sharp focus, natural colours, nothing else in the frame.
```

**ing-patlican**
```
Top-down overhead product photograph, camera exactly 90 degrees above.
Two long glossy deep purple Turkish eggplants with green calyxes, lying diagonally side by
side, centred, filling about 60 percent of the frame, on a seamless flat warm off-white paper
background. Soft diffused daylight from the upper left, one short soft shadow to the lower
right. Fresh, real, slightly imperfect market produce. Sharp focus, natural colours, nothing
else in the frame.
```

**ing-sivri-biber**
```
Top-down overhead product photograph, camera exactly 90 degrees above.
A small loose bunch of five thin, long, light green Turkish sivri peppers, slightly curved,
stems attached, centred, filling about 60 percent of the frame, on a seamless flat warm
off-white paper background. Soft diffused daylight from the upper left, short soft shadows to
the lower right. Fresh, slightly imperfect market produce. Sharp focus, natural colours,
nothing else in the frame.
```

**ing-kirmizi-mercimek**
```
Top-down overhead product photograph, camera exactly 90 degrees above.
A small plain white porcelain bowl filled with dry split red lentils, bright orange, a few
lentils spilled naturally beside the bowl, centred, filling about 60 percent of the frame, on
a seamless flat warm off-white paper background. Soft diffused daylight from the upper left,
one short soft shadow to the lower right. Sharp focus, natural colours, no packaging, nothing
else in the frame.
```

**ing-yogurt**
```
Top-down overhead product photograph, camera exactly 90 degrees above.
A small plain white porcelain bowl of thick, set Turkish yogurt with a slightly glossy,
spoon-marked surface, centred, filling about 60 percent of the frame, on a seamless flat warm
off-white paper background. Soft diffused daylight from the upper left, one short soft shadow
to the lower right. Sharp focus, natural colours, no packaging, no brand, nothing else in the
frame.
```

## 8. Kabul / red kriterleri (her görsel)

Reddet ve yeniden üret, eğer:
- Açı 90° değil (kabın içi değil yanı görünüyorsa), kap kenarı oval/eğri ya da bozuksa.
- Yemek plastik/cilalı, aşırı doygun, "render" gibi; yağ parlaklığı her yerde aynı.
- Yazı, logo, el, buhar, fazladan tabak, çoğalmış nesne (iki kulp yerine üç) varsa.
- Tarif yanlış temsil ediliyorsa (menemen omlet gibi, kısır kuskus gibi, karnıyarık
  imam bayıldı gibi) — içerik doğruluğu estetikten önce gelir; şüphede `recipes.json`
  malzemeleriyle karşılaştır.
- Işık yönü protokolden farklıysa (gölge sola düşüyorsa).
- Dekupede kenar halesi, kesilmiş kulp ya da zemin kalıntısı varsa.
- 20'lik kontrol kâğıdında diğerlerinden ton/sıcaklık olarak ayrışıyorsa.
