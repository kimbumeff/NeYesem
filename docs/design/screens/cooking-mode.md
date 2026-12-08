# Pişirme modu — `cooking-mode`

Kod: `Views/CookingModeView.swift`, `Views/CookingComponents.swift`, `Features/Pantry/CookingTimers.swift`,
`Features/Pantry/CookReviewSheet.swift`, `Widgets/CookingLiveActivityController.swift` · CI: `05-pisirme-modu`

## İş
Ocak başında, ıslak/yağlı elle, 1,5 m'den: **şu an ne yapacağım, ne kadar süre?** Sonunda
kullandıklarımı dolaptan düş. Başarı: adım numarası ve metin kol mesafesinden okunur; ileri =
büyük hedef; zamanlayıcı tek dokunuş; ekran kapanmaz (`isIdleTimerDisabled`, bugünkü gibi).

## Giriş / çıkış
- Giriş: Tarif detayı `start_cooking` (fullScreenCover); detayda adıma dokunma (o adımdan);
  Live Activity / derin bağlantı `cooking`.
- Çıkış: "Kapat" (çalışan zamanlayıcı varsa onay: "Zamanlayıcılar duracak. Çıkılsın mı?"),
  "Pişirdim" → CookReviewSheet → detaya dönüş.

## Yüzey kuralı
**Her zaman `StoveSurface` (Ocak zemini, koyu)** — açık modda da. Metin Mürekkep'in koyu karşılığı,
ölçü/süre Mercan (koyu değer), zamanlayıcı Kobalt (koyu değer). Görsel yok. Status bar açık içerik.

## Yerleşim — iPhone 6.1"

```
┌──────────────────────────────────────────┐
│ Kapat          Menemen            (🧺)   │  nav inline, Ocak zemini; sağ: Malzemeler
│ ▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁░░░░░░░░░░░░░░░░░░░      │  ① ince ilerleme çizgisi (Cetvel/Mürekkep)
│ ⏱ Adım 2 · 04:12      ⏱ Adım 4 · 11:30  │  ② RunningTimersStrip (yalnız çalışan
│                                          │     başka adım zamanlayıcısı varsa)
│ 3                                        │  ③ DEV adım numarası (Archivo dar Black,
│   / 7                                    │     ekranın üst ~%30'u), "/ 7" küçük Kurşun
│                                          │
│ BU ADIMDA                                │  ④ malzeme şeridi: 40pt dekupe daireler +
│ (dom) 3 domates  (biber) 2 sivri biber   │     ad, yatay, kutusuz
│                                          │
│ Domatesleri rendele, biberlerin üstüne   │  ⑤ adım metni: New York Regular, okuma
│ ekle ve kısık ateşte **8 dakika**        │     boyutu (SYSTEM type.reading.large),
│ suyunu çekene kadar pişir.               │     ölçü/süre Mercan + Medium
│                                          │     (ekranı dolduran kalın paragraf YOK)
│ ──────────────────────────────────────── │
│ 08:00                       ▶ Başlat     │  ⑥ InlineTimer: rakam MarketNumeral büyük,
│                             ↺ Sıfırla    │     Kobalt; düğmeler metin + ikon
├──────────────────────────────────────────┤
│ ┌──────────┐ ┌─────────────────────────┐ │  ⑦ alt bar (safeAreaInset):
│ │  ‹ Geri  │ │        İleri  ›         │ │     Geri = ikincil çerçevesiz,
│ └──────────┘ └─────────────────────────┘ │     İleri = Mercan dolgu, ≥ 60pt yükseklik
└──────────────────────────────────────────┘
```

Ek dokunma alanı: ③-⑤ bölgesinin **sağ yarısına** dokunmak = İleri; sol kenardan sağa kaydırma =
Geri; sola kaydırma = İleri. (VoiceOver'da kapalı; düğmeler yeterli.)

Uzun adım metni: ⑤ kendi içinde kayar; ③ sabit kalır ama metin 6 satırı geçerse ③ %60 boyuta küçülür
(tavan). Glow, gradient, renkli gölge yok.

### Bitiş ekranı
```
│ (tabak dairesi, ortada değil sol-üstte,  │  PlateCircle(.row büyük) — tarifin dekupe
│  sağdan taşan)                            │   tabağı; yoksa EmptyPlate
│ Afiyet olsun.                             │  Archivo display
│ Pişirdiysen kullandıklarını dolabından    │  New York, Kurşun
│ düşelim, yemeği de pişirdiklerine ekleyelim.
│ [ ⏱ çalışan zamanlayıcılar şeridi ]       │
│ ┌──────────── Pişirdim ────────────────┐ │  Mercan dolgu (tek)
│   ‹ Adımlara dön                          │  metin düğme
```
Kutlama (`celebration`): tabak sağdan kayıp oturur; "Harika iş çıkardın 🎉" → emoji kalkar:
"Elinize sağlık." (2 sn, kendiliğinden).

### Dolaptan düş (`CookReviewSheet`) — Kâğıt/Tezgâh sheet (normal tema, koyu değil)
```
│ Vazgeç       Afiyet olsun!                │
│ KAÇ KİŞİLİK PİŞİRDİN?        − 2 kişi +   │  InlineStepper (`cook_servings`)
│ DOLABINDAN DÜŞÜLECEK                      │  RuledRow: ad | önce → sonra (MarketNumeral)
│ Yumurta          6 → 4 adet               │
│ Domates          4 → 1 adet               │
│ Sivri biber      bitti                    │  "bitti" Hardal
│ ELLE KONTROL ET                           │  hesaplanamayanlar: InlineStepper satırları
│ Tereyağı         − ? +                    │  (`cook_manual_<slug>`)
│ ┌──────────── Kaydet ──────────────────┐  │  `cook_apply` (Mercan)
│   Dolaba dokunma, sadece kaydet           │  `cook_log_only`
```

### SE
- ③ yüksekliği ekranın %22'si; ⑥ ve ⑦ her zaman görünür; ⑤ kayar.

### iPad / yatay
- Yatay (iPad, iPhone yatay yok): **iki sütun** — sol: ③ dev numara + ⑥ zamanlayıcı + ②;
  sağ: ④ + ⑤ (okuma ölçüsü ≤ 600pt). ⑦ sağ sütunun altında.
- Dikey iPad: iPhone düzeni, `readableContentWidth`.

## Durumlar
- **Adım yok:** EmptyPlate "Bu tarifin adımları yok" + "Malzemelere bakarak kendi yöntemini
  izleyebilirsin." + "Pişirdim".
- **Adımda süre yok:** ⑥ gizli. **Zamanlayıcı çalışıyor:** ⑥ geri sayar, düğme "Duraklat".
  **Bitti:** rakam Mercan "00:00", "Süre doldu" + haptic `.success` + bildirim (arka planda).
- **Başka adımda çalışan zamanlayıcı:** ② şeridinde; dokun → o adıma atla.
- **İlk adımda:** Geri devre dışı (görünür, soluk). **Son adım:** İleri → "Bitir" (Mercan).
- **Dolapta kayıt yok (CookReview):** "Bu tarifin malzemeleri dolabında kayıtlı değil. Yine de
  pişirdiklerine ekleyebilirsin." + Kaydet.
- **AX5:** ③ numara tavanlı (SYSTEM), "/7" alta iner; ⑤ sınırsız büyür ve kayar; ⑦ düğmeler alt
  alta; ④ şerit dikey listeye döner; dokunma bölgesi kuralı aynen.

## Etkileşim ve hareket
- Adım değişimi: ③ `numericText` sayaç (`motion.count`), ⑤ opaklık + 8pt yukarı (`motion.fade`);
  yatay kayma geçişi (bugünkü move+spring) kalkar. Reduce Motion: yalnız opaklık.
- `.sensoryFeedback(.selection)` adım değişince; `.success` zamanlayıcı bitince (korunur).
- Live Activity / Dynamic Island: "3/7" + zamanlayıcı rakamı, Kobalt, Archivo dar.

## Metin
| Yer | Metin |
|---|---|
| Nav | Kapat · {tarif adı} · (Malzemeler) |
| ③ erişilebilir etiket | Adım {n} / {toplam} |
| ④ | Bu adımda |
| ⑥ | Başlat · Duraklat · Sıfırla · Süre doldu |
| ⑦ | Geri · İleri · Bitir |
| Bitiş | Afiyet olsun. · Pişirdiysen kullandıklarını dolabından düşelim, yemeği de pişirdiklerine ekleyelim. · Pişirdim · Adımlara dön |
| Çıkış onayı | Zamanlayıcılar duracak. Çıkılsın mı? · Çık · Devam et |
| CookReview | Afiyet olsun! · Vazgeç · Kaç kişilik pişirdin? · Dolabından düşülecek · Elle kontrol et · Bu ürünlerin ne kadar kullanıldığını hesaplayamadık. Kalanı sen ayarla. · {ad} bitti · Kaydet · Dolaba dokunma, sadece kaydet |

## Erişilebilirlik
- ③ + "/7" tek staticText, **label "Adım 3 / 7"** (test `BEGINSWITH 'Adım 1 /'`).
- ⑤ adım metni okuma sırasında ③'ten hemen sonra; ④ sonra; ⑥ sonra.
- Malzemeler düğmesi etiketi "Malzemeler"; zamanlayıcı düğmeleri "Zamanlayıcıyı başlat, 8 dakika".
- Dokunma bölgesi jesti VoiceOver açıkken devre dışı (çakışmasın).

### UI testlerinin kullandığı (korunacak)
staticText label `Adım {n} / {toplam}` · `cooking_next` (son adımda da aynı id) · `buttons["Kapat"]`
· `cooking_cooked` · `cooking_back_to_steps` · `cooking_timer_toggle` · `cooking_timer_reset` ·
`cooking_timer_chip_<n>` · `cook_apply` · `cook_log_only` · `cook_servings` · `cook_manual_<slug>`
· CookReview içinde "düşülecek" geçen metin · `celebration_card`.

## Kabul kriterleri
1. Açık modda bile zemin koyu kömür; görsel yok.
2. Adım numarası dev ve dar; adım metni okuma boyutunda, kalın serif paragraf değil.
3. Metindeki ölçü ve süreler Mercan.
4. Zamanlayıcı ayrı kart değil, satır içi büyük rakam (Kobalt).
5. İleri düğmesi ≥ 60pt yüksek; gradient/glow yok.
6. Bitiş ekranında emoji ve ortalanmış ikon yığını yok.
