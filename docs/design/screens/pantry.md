# Dolabım — `pantry`

Kod: `Views/InventoryView.swift`, `Features/Pantry/FreshnessBadge.swift`, düzenleyici
`Views/AddItemSheet.swift` (edit modu), `Features/Pantry/CookHistoryView.swift` · CI: `09-dolabim`,
`13-dolabim-gorselli`

## İş
"Evde ne var, ne bozulmak üzere?" — bir bakışta görmek, miktarı tek dokunuşla düzeltmek, bitmek
üzere olanı kullanmaya yönelmek. Başarı: bozulacaklar en üstte; miktar ±1 tek dokunuş; arama anında.

## Giriş / çıkış
- Giriş: sekme; derin bağlantı `pantry`; Ana Sayfa "Dolabında bekleyenler · Tümü".
- Çıkış: Ürün düzenle (sheet), Dolaba ekle (sheet — sekme çubuğundaki Ekle ile aynı), Pişirdiklerim
  (push), "Bunlarla ne pişer?" → AI Şef (bozulacakları kullan modu) ya da Tarifler (arama).

## Veri
`store.inventory` (`PantryItem`: displayName, normalizedName, quantity/unit, category, storage,
expiry), tazelik (`FreshnessBadge` mantığı), `daysInPantry`, sıralama tercihi (kategori / son kullanma).

## Yerleşim — iPhone 6.1"

```
┌──────────────────────────────────────────┐
│ (⏱)           Dolabım             (⇅) (+)│  nav büyük başlık "Dolabım"
│ ┌ 🔍 Dolabında ara ───────────────────┐  │  sol: Pişirdiklerim · sağ: Sıralama, Ekle
│                                          │
│ 38 ürün · 3'ü bu hafta bitmeli           │  ① özet ifadesi (MarketNumeral rakamlar)
│ ──────────────────────────────────────── │
│ YAKINDA BOZULACAKLAR                     │  ② "fiyat kartı" listesi: sol sütunda
│ ┌────┐                                   │     BÜYÜK dar rakam + birim kelimesi
│ │yarın│ Yoğurt            1 kase  − +    │     ("yarın" / "2 gün"), Hardal; sağda ad,
│ ├────┤                                   │     miktar, InlineStepper
│ │ 2  │ Domates            4 adet − +    │     (kutu çizimi yok — sol sütun yalnızca
│ │gün │                                   │      tipografik hizalama; çizim temsilidir)
│ │ 2  │ Sivri biber        3 adet − +    │
│ │gün │                                   │
│ Bunlarla ne pişer?  →                    │  ③ Kobalt ChefVoice eylemi
│ ──────────────────────────────────────── │
│ SEBZE VE MEYVE ··················· 8     │  ④ kategori başlığı (IndexRow stili)
│ (ing) Sarımsak          1 baş     − +    │  ⑤ yoğun RuledRow: 40pt dekupe malzeme
│ (ing) Patates           1 kg      − +    │     dairesi + ad + miktar + stepper
│ ─────────────────────────────────────    │     tazelik yalnız 5 gün altıysa küçük
│ SÜT VE KAHVALTILIK ··············· 5     │     Hardal metin ("5 gün")
│ (ing) Süt               2 L       − +    │
│ ...                                      │
└──────────────────────────────────────────┘
```

Neden: ② bozulacaklar sayıyla bağırır (Pazar kartı), ⑤ geri kalan sakin ve yoğun. İki farklı
kalıp ardışık; kart yok. Miktar rakamları MarketNumeral, sağa yaslı tabular.

Sıralama "Son kullanma tarihine göre" seçilince ② ve ④ birleşir: tek ② kalıbında tüm liste,
gün sayısına göre (tarihi olmayanlar en altta "tarih yok" grubunda ⑤ kalıbında).

### SE
- ② sol rakam sütunu dar (SYSTEM); stepper 44pt hedefli, ad 1 satır + kesme yok (2 satıra iner).
- İlk görünümde ① + ② başlığı + en az 2 satır.

### Pro Max
- Malzeme dairesi 44pt; başka değişiklik yok.

### iPad
- `readableContentWidth`; 720pt kolon. Yatayda iki sütun **yok** (liste tarama işi; tek kolon
  daha hızlı). Sağda boşluk kalabilir — kabul.

## Ürün düzenleyici (sheet, `AddItemSheet` edit modu)
Tezgâh sheet: Ürün adı (`item_name`), Miktar + birim (`item_quantity`), Kategori, Saklama yeri
(`item_storage`: Dolap / Buzdolabı / Dondurucu), Tazelik: "Son kullanma tarihi" toggle
(`item_expiry_toggle`) + tarih (`item_expiry_date`) + "Tarih ürüne ve saklama yerine göre tahmin
edildi; istersen değiştir." Üst: "Vazgeç" · "Düzenle" · "Kaydet" (`item_save`). Alt: Mercan
çizgi metin "Dolabımdan çıkar".

## Durumlar
- **Boş (ilk açılış):** EmptyPlate "Dolabın henüz boş" + "Evdeki malzemeleri ekle, sana uygun
  tarifleri bulalım." + birincil Mercan "Malzeme ekle" (`inventory_add` davranışı; Ekle sheet'i)
  + ikincil "Barkod, fiş ya da sesle ekle" (`inventory_hub`, doğrudan hub).
- **Bozulacak yok:** ② gizli; ① "38 ürün · acil bir şey yok".
- **Süresi geçmiş:** ②'nin en üstünde "geçti" (Mercan kelime, rakam yerine). Satır kaydırma:
  "Çıkar".
- **Miktar bilinmiyor:** "Miktar yok" yerine boş + stepper yerine "Miktar ekle" metin düğme.
- **Arama sonuçsuz:** "‘{q}’ dolabında yok." + "Listeye ekle" (Alışveriş'e ekler) + "Dolaba ekle".
- **Senkron:** iCloud/Firestore yüklenirken ilk açılışta `SkeletonRule` (statik) 6 satır.
- **Çevrimdışı:** banner; tamamen çalışır.
- **AX5:** stepper ad'ın altına iner; ② rakam sütunu satırın üstüne çıkar ("Yarın" büyük, sonra
  ad); kategori başlığındaki sayı alta.

## Etkileşim ve hareket
- Satır dokun → düzenleyici. − / + anında (`inventory_minus_<slug>` / `inventory_plus_<slug>`),
  `.sensoryFeedback(.selection)`, rakam `motion.count`. 0'a inince satır kalır "bitti" ve 4 sn
  "Yoğurt bitti · Listeye ekle" şeridi (`PlacedToast`).
- Soldan kaydırma: "Çıkar" (yıkıcı; onay yerine geri al şeridi). Sağdan kaydırma: "Listeye ekle".
- Uzun bas: "Bununla ne pişer?" (Tarifler araması), "Listeye ekle", "Düzenle".
- Yeni eklenenler (Ekle sheet'i kapanınca) kendi konumlarında `motion.settle` ile oturur.

## Metin
| Yer | Metin |
|---|---|
| Nav | Dolabım · (Pişirdiklerim) · (Sıralama: Kategoriye göre / Son kullanma tarihine göre) · (Malzeme ekle) |
| Arama | Dolabında ara |
| ① | {n} ürün · {k}'ü bu hafta bitmeli / acil bir şey yok |
| ② | Yakında bozulacaklar · yarın · {n} gün · bugün · geçti |
| ③ | Bunlarla ne pişer? |
| Satır | {ad} · {miktar} · Miktar ekle |
| Şerit | {ad} bitti · Listeye ekle / {ad} çıkarıldı · Geri al |
| Boş | Dolabın henüz boş · Evdeki malzemeleri ekle, sana uygun tarifleri bulalım. · Malzeme ekle · Barkod, fiş ya da sesle ekle |

## Erişilebilirlik
- Satır tek düğme öğesi, label: "{ad}, {miktar}, {tazelik}" ör. "Yoğurt, 1 kase, Yarın" — **ad +
  miktar + tazelik kelimesi label'da** (testler `CONTAINS 'Yoğurt' AND 'Yarın'`, `'Süt' AND '2 L'`,
  `'Sivri biber' AND '5 adet'`). Stepper düğmeleri ayrı öğe: "{ad} azalt" / "{ad} artır".
- ② başlığı `.isHeader`; rakam sütunu ayrı okunmaz (satır label'ında).
- Toolbar: "Pişirdiklerim", "Sıralama", "Malzeme ekle".

### UI testlerinin kullandığı (korunacak)
`navigationBars` (Dolabım) · `searchFields.firstMatch` · `inventory_section_soon` (② kapsayıcı) ·
`inventory_section_<categoryId>` · `inventory_plus_<slug>` · `inventory_minus_<slug>` ·
`inventory_cook_history` (→ `navigationBars["Pişirdiklerim"]`, `cook_history_list`) ·
`inventory_sort` · `inventory_add` · `inventory_hub` · düzenleyici: `item_expiry_toggle` (switch),
`item_storage`, `item_name`, `item_quantity`, `item_save`, `buttons["Vazgeç"]`.

## Kabul kriterleri
1. Bozulacaklar büyük dar rakamlarla ("yarın", "2 gün") en üstte; renk dışında kelimeyle de anlaşılıyor.
2. Ürün başına kart yok; kategori başlıkları noktalı indeks; malzeme görselleri dekupe daire.
3. Miktar rakamları sağa hizalı, tabular.
4. Boş durum sol yaslı, tek birincil eylem.
5. AX5'te stepper ve ad kesilmeden alt alta.
