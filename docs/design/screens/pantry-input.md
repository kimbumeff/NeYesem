# Dolaba ekle (hub + hızlı ekle + tarama/fiş/barkod/ses + Kontrol et) — `pantry-input`

Kod: `Views/AddItemSheet.swift` (kök + elle ekle), `Features/QuickAdd/*`, `Features/PantryInput/*`
(`PantryInputHub`, `PantryTray`, `BarcodeScanView`, `UnknownBarcodeSheet`, `VoiceAddView`),
`Features/Scan/*` (`ScanFlowView`, `ScanReviewView`, `ReceiptScanView`) · CI: `07-ekle`, `08-elle-ekle`,
`12-meyve-sebze`, `20-tarama`, `21-tarama-onay`, `40-dolaba-ekle`, `41-barkod-tepsi`,
`42-barkod-bilinmeyen`, `43-sesle-ekle`, `44-fis-onay`

## İş
Marketten dönünce **aldıklarını en az zahmetle dolaba koymak**; ilke: *önce gör, sonra onayla*.
Başarı: 5 sık ürün ≤ 20 sn (hızlı ekle); fiş → kontrol → ekle ≤ 4 dokunuş; hiçbir şey onaysız girmez.

## Giriş / çıkış
- Giriş: sekme çubuğu **Ekle** (her sekmeden), Ana Sayfa boş durum, Dolabım "+" / boş durum,
  Alışveriş "Alınanları dolabıma ekle" (doğrudan Alışverişten adımı).
- Çıkış: ekleme sonrası sheet kapanır, kullanıcı geldiği sekmede (UX §2.2).

## Akış haritası
```
Ekle (sheet: "Dolaba ekle")
 ├─ Alışverişten (N)  ──► Alışverişten Ekle (push) ──► Hepsini ekle ─► kapan
 ├─ Fotoğraf          ──► Tarama (push) ─► AI ─► Kontrol et (push) ─► N ürünü dolabıma ekle ─► kapan
 ├─ Barkod · Fiş · Ses ─► Diğer yollar (push, hub) ─┬► Barkod (push) ─► tepsi ─► ekle
 │                                                 ├► Fiş (push, tarama akışı) ─► Kontrol et
 │                                                 ├► Ses (push) ─► tepsi ─► ekle
 │                                                 └► Fotoğraf (aynı tarama)
 ├─ Yazarak           ──► Elle ekle (push form)
 └─ Hızlı ekle ızgarası (kökte) ─► N ürünü dolabıma ekle ─► kapan
```

## A. Kök — "Dolaba ekle" (sheet, `.large`, Tezgâh değil **Kâğıt** zemin; sheet tutamağı)

```
┌──────────────────────────────────────────┐
│ Kapat          Dolaba ekle               │  nav inline
│                                          │
│ ALIŞVERİŞTEN                       6 →   │  ① yalnız bekleyen varsa, en üstte:
│ Listede aldım dediğin 6 ürün bekliyor.   │     ifade + ok (Alışveriş'ten gelindiyse
│ ──────────────────────────────────────── │     vurgulu: Mürekkep başlık)
│  ◉            ▦            ✎             │  ② YOL SATIRI: 3 eşit sütun, monokrom
│ Fotoğraf    Barkod·Fiş·Ses  Yazarak       │     SF Symbol (Mürekkep) + kelime + alt
│ dolap ya da  art arda       tek tek       │     açıklama (Kurşun). Renkli daire YOK,
│ tezgâh       okut                         │     kutu YOK; aralarında dikey Cetvel çizgi
│ ──────────────────────────────────────── │
│ HIZLI EKLE                               │  ③ başlık + arama
│ ┌ 🔍 Ürün ara: peynir, kıyma… ─────────┐ │
│ Meyve-sebze  Süt-kahvaltı  Et-balık  …   │  ④ WordFilterRow (raf seçimi)
│                                          │
│  (dom)     (salt)     (biber)            │  ⑤ IZGARA: QuickAddTile — dekupe malzeme
│ Domates   Salatalık   Biber              │     dairesi 72pt + ad + "+1 adet" (Kurşun)
│ +1 adet   +1 adet     +1 adet            │     seçilince: daire altında
│                                          │     "−  2 adet  +" InlineStepper, ad Mürekkep
│  (sivri)  (patlıcan)  (soğan)            │     Medium, dairenin çevresinde 2pt Mürekkep
│  …                                       │     halka (renk değil, çizgi)
├──────────────────────────────────────────┤
│ Sivri biber 2 adet · Domates 2 adet · …  │  ⑥ seçim özeti (tek satır, kayar)
│ ┌──────── 3 ürünü dolabıma ekle ───────┐ │  ⑦ PrimaryBar Mercan (seçim yokken devre
│ └──────────────────────────────────────┘ │     dışı: "Eklemek için ürünlere dokun")
└──────────────────────────────────────────┘
```
Kalıp sırası: ifade → yol satırı → kelime satırı → ızgara. ⑤ ızgara, uygulamada **ızgaranın tek
meşru yeri** (dokunulabilir nesneler).
SE: ⑤ 3 sütun (64pt daire); katlama çizgisinde ⑤'in ilk satırı görünür. Pro Max: 3 sütun, 80pt.
iPad: sheet `.formSheet`, ⑤ 5 sütun (`AdaptiveGridColumns`).

Kaydedilmemiş seçimle "Kapat": eylem sayfası "3 ürünü ekle ve kapat / Eklemeden kapat / Vazgeç".

## B. Diğer yollar — hub (push, `PantryInputHub`)

```
│ ‹           Diğer yollar                 │  nav (bugün "Dolaba Ekle")
│ Nasıl eklemek istersin?                  │  Archivo başlık
│ En kolayı hangisiyse. Birkaç saniyede    │  New York, Kurşun
│ dolabın güncel olsun.                    │
│ ──────────────────────────────────────── │
│ Barkod                                →  │  RuledRow.large: kelime (Headline) +
│ Paketleri art arda okut                  │   açıklama; sağda yalnız "AI" etiketi
│ ──────────────────────────────────────── │   gereken satırlarda (Kobalt küçük metin)
│ Fiş                          AI       →  │
│ Market fişini çek, hepsi gelsin          │
│ Ses                                   →  │
│ "İki kilo domates…" de, yeter            │
│ Fotoğraf                     AI       →  │
│ Dolabın ya da tezgâhın fotoğrafı         │
│ ──────────────────────────────────────── │
│ Hiçbir şey onayın olmadan dolabına       │  güven ifadesi (Kurşun, küçük)
│ girmez; eklemeden önce listeyi görürsün. │
```
Bugünkü renkli kare ikon karoları (2×2 kart) kalkar → cetvelli büyük satırlar.

## C. Tarama / Fiş (`ScanFlowView`)
```
│ ‹        Fotoğraftan ekle / Fişten ekle  │
│ Buzdolabının ya da tezgâhın fotoğrafını  │  tek cümle
│ çek; ürünleri bulalım, sen onayla.       │
│ [ seçilen fotoğraflar: kullanıcı foto,   │  kırpılmamış küçük önizleme şeridi
│   filtresiz, köşesiz ]                    │
│ Fotoğraf çek       (`scan_camera`)        │  iki büyük RuledRow eylemi
│ Galeriden seç      (`scan_gallery`)       │
│ Örnek fotoğrafla dene (`scan_sample`)     │  metin düğme (Kurşun)
│ Bu dönem 5 ücretsiz tarama hakkın var.    │  kota ifadesi, rakam MarketNumeral
│ ┌──────────────── Tara ────────────────┐  │  `scan_start` PrimaryBar
```
AI çalışırken: `AIWorking` — "Fotoğrafa bakıyorum…" + "Vazgeç" (`scan_cancel`).

## D. Kontrol et (`ScanReviewView`) — en kritik güven ekranı
```
│ ‹            Kontrol et           Bitti  │
│ 3 ürün bulduk                            │  Archivo başlık (fişte: "Fişte 4 gıda ürünü bulduk")
│ Eklemek istemediklerini kapat, yanlış    │
│ olanları düzelt. Onaylamadan hiçbir şey  │
│ dolabına eklenmez.                       │
│ Miktarı yalnızca pakette okunabildiyse   │  (metin aynen korunur — test)
│ doldurduk.                               │
│ ──────────────────────────────────────── │
│ Süt                               (●  )  │  RuledRow: ad + sistem Toggle (label = ad)
│ [ 1 ] [ L ▾ ]   Süt ve kahvaltılık ▾     │   altında satır içi miktar alanı + birim +
│ ──────────────────────────────────────── │   kategori menüsü (Tezgâh giriş alanları)
│ Yumurta                           (●  )  │
│ [ 10 ] [ adet ▾ ]  Kahvaltılık ▾         │
│ ──────────────────────────────────────── │
│ Domates          EMİN DEĞİLİZ     (  ○)  │  şüpheli: kapalı başlar, Hardal etiket,
│ [     ] [ kg ▾ ]  Miktar bilinmiyor,     │   satır Kurşun tonda (renk + kelime)
│                   boş bırakabilirsin.    │
├──────────────────────────────────────────┤
│ ┌──────── 2 ürünü dolabıma ekle ───────┐ │  `scan_confirm` PrimaryBar Mercan
```

## E. Tepsi (barkod / ses) — `PantryTray`
Barkod: üst yarı kamera önizlemesi (köşesiz, kenardan kenara), ortada ince Mürekkep çerçeve
nişangâh; alt yarı **tepsi**: "EKLENECEKLER · 2 ürün" + RuledRow (40pt malzeme dairesi, ad,
`tray_amount_<slug>` MarketNumeral, −/+). Kamera yoksa: "Bu cihazda canlı barkod okuma yok" +
manuel alan `barcode_manual_field` + "Ekle" (`barcode_manual_submit`). Okutunca kısa şerit
"Süt eklendi" (`barcode_toast`) + tepside satır `motion.settle` + haptic.
Bilinmeyen barkod: sheet — "Bu barkodu tanımadık" · Ürün adı (`barcode_unknown_name`) · Paket miktarı
(`barcode_unknown_quantity`) · "Kaydet ve ekle" (`barcode_unknown_save`) · "Atla" (`barcode_unknown_skip`)
· not: "Bir dahakine bu barkodu hatırlayacağız."
Ses: büyük basılı tut mikrofon düğmesi (`voice_mic`, ≥ 88pt daire **çizgi**, dolgu değil; basılıyken
Mürekkep dolgu) · durum cümlesi (`voice_status`) · "Duyduğumuz" (`voice_last_heard`) · yazarak
alanı (`voice_text_field` + "Ekle" `voice_text_submit`) · tepsi. Alt: `tray_commit`
"Dolabıma ekle · 3 ürün".

## F. Elle ekle (form, push) ve Alışverişten Ekle
- Elle: Ürün (`item_name`, örnek ipucu "ör. 2L süt" — miktar adın içinden ayrıştırılır), Miktar
  (isteğe bağlı, `item_quantity`), Birim, Kategori (otomatik), Tazelik; sağ üst "Kaydet" (`item_save`).
- Alışverişten Ekle: "Bu ürünler Dolabım'a eklenecek ve alışveriş listesinden kaldırılacak." +
  RuledRow listesi + "Hepsini ekle".

## Durumlar
- **Kamera/mikrofon izni yok:** satır içi açıklama + "Ayarları aç" + her zaman yazarak alternatifi.
- **AI kota bitti:** Tara/Fiş düğmesi yerine ifade "Bu ayki ücretsiz tarama hakkın doldu." + "Planlara
  göz at" (paywall) + "Elle ekle" alternatifi.
- **Giriş gerekli (AI):** "Taramak için giriş yap" + Apple/Google/e-posta; dönünce kaldığı yerden.
- **Çevrimdışı:** Fotoğraf/Fiş satırları devre dışı + "İnternet gelince"; barkod yerel önbellek
  + manuel; ses (cihaz üzerinde) ve hızlı ekle tam çalışır.
- **AI hiçbir şey bulamadı:** Kontrol et yerine ifade "Bu fotoğrafta ürün bulamadık." + "Başka
  fotoğraf" + "Elle ekle".
- **Tepsi boş:** `tray_empty` — "Okuttuğun ürünler burada birikir."
- **AX5:** ② yol satırı dikey cetvelli liste olur; ⑤ ızgara 2 sütun; stepper ad'ın altına; Kontrol
  et satırında toggle başlık satırında kalır, alanlar alt alta.

## Etkileşim ve hareket
- QuickAddTile dokun = +1 porsiyon (seçili değilse seçer); seçiliyken −/+ (`quick_minus_<slug>` /
  `quick_plus_<slug>`); 0'a inerse seçim kalkar. Haptic `.selection`. ⑦ sayısı `motion.count`.
- Tepsiye/ızgaraya ekleme `motion.settle`. Ekle sonrası sheet iner + `PlacedToast` "3 ürün dolabında".
- Ses kaydı sırasında mikrofon çevresinde tek ince çizgi döner (Reduce Motion: "Dinliyorum…" metni).

## Metin
| Yer | Metin |
|---|---|
| Kök nav | Dolaba ekle · Kapat |
| ① | Alışverişten · Listede aldım dediğin {n} ürün bekliyor. |
| ② | Fotoğraf · dolap ya da tezgâh / Barkod · Fiş · Ses · art arda okut / Yazarak · tek tek |
| ③ | Hızlı ekle · Ürün ara: peynir, kıyma… |
| ⑦ | {n} ürünü dolabıma ekle · Eklemek için ürünlere dokun |
| Kapat sayfası | {n} ürünü ekle ve kapat · Eklemeden kapat · Vazgeç |
| Hub | Diğer yollar · Nasıl eklemek istersin? · Barkod · Paketleri art arda okut · Fiş · Market fişini çek, hepsi gelsin · Ses · "İki kilo domates…" de, yeter · Fotoğraf · Dolabın ya da tezgâhın fotoğrafı |
| Kontrol et | Kontrol et · {n} ürün bulduk · Emin değiliz · Miktar bilinmiyor, boş bırakabilirsin. · {n} ürünü dolabıma ekle |
| Ses | Söyle, biz yazalım · Basılı tut ve konuş · Dinliyorum… bırakınca eklerim · Duyduğumuz |
| Toast | {n} ürün dolabında |

## Erişilebilirlik
- QuickAddTile: düğme, label "Domates" (+ seçiliyse değer "2 adet"); −/+ ayrı: "Domates azalt/artır".
- Kontrol et toggle'ları **label = ürün adı** (testler `switches` label eşitliği + value "1"/"0").
- Mikrofon: "Basılı tut ve konuş" + VoiceOver için çift dokun = başlat/durdur (basılı tutma
  alternatifi).
- Kamera önizlemesi `accessibilityLabel` "Barkod kamerası".

### UI testlerinin kullandığı (korunacak)
Sekme `Ekle` · `add_manual` · `add_scan` · `add_hub` · `add_purchased` · `quick_<slug>` ·
`quick_plus_<slug>` · `quick_minus_<slug>` · `quick_commit` (label "3 ürünü dolabıma ekle",
`isEnabled`) · `quick_search` · `item_name` · `item_save` · `hub_photo` · `hub_barcode` ·
`hub_receipt` · `hub_voice` · `hub_close` · `tray_amount_<slug>` (staticText, label "1 L" vb.) ·
`tray_plus_<slug>` · `tray_minus_<slug>` · `tray_item_<slug>` · `tray_commit` · `tray_empty` ·
`barcode_manual_field` · `barcode_manual_submit` · `barcode_toast` · `barcode_unknown_name` ·
`barcode_unknown_quantity` · `barcode_unknown_save` · `barcode_unknown_skip` · `barcode_close` ·
`voice_text_field` · `voice_text_submit` · `voice_mic` · `voice_status` · `scan_sample` ·
`scan_camera` · `scan_gallery` · `scan_start` · `scan_cancel` · `scan_confirm` (label "{n} ürünü
dolabıma ekle") · `scan_item` · staticText "Miktarı yalnızca pakette okunabildiyse doldurduk."

Test göçü (isteğe bağlı, bu tur **yapılmaz**): ileride kök yol satırına Barkod/Fiş/Ses ayrı
konursa `PantryInputUITests.openHub()` doğrudan `hub_*` kimliklerine dokunacak şekilde güncellenir.

## Kabul kriterleri
1. Kökte renkli daire/kare ikon karosu yok; yollar monokrom sembol + kelime.
2. Hızlı ekle ızgarasında dekupe malzeme daireleri; seçili durum çizgi + stepper ile, renge bağlı değil.
3. Ekranda tek Mercan dolgu (alt bar).
4. Kontrol et'te şüpheli satır "Emin değiliz" kelimesiyle ve kapalı başlıyor.
5. Barkod ekranında kamera kenardan kenara, tepsi cetvelli.
6. SE'de alt bar ve ızgaranın ilk satırı birlikte görünüyor.
