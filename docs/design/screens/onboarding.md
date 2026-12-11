# Onboarding — `onboarding`

Kod: `Features/Onboarding/{OnboardingGate,OnboardingView,OnboardingPages}.swift`,
`Features/Launch/LaunchAnimationView.swift` · CI: `40-onboarding-hosgeldin`, `41-onboarding-tercihler`,
`42-onboarding-dolap`, `43-onboarding-hatirlatma`

## İş
İlk 60 saniyede: **ne işe yaradığını göster, alerjileri al, dolabı birkaç dokunuşla doldur**, ki Ana
Sayfa ilk açılışta gerçek bir tabak gösterebilsin. Başarı: 4 sayfa, her sayfada tek karar; "Geç"
her an; dolap adımı sonrası Ana Sayfa'da MatchMark'lı manşet.

## Giriş / çıkış
Giriş: ilk açılış (`onboardingGate`), açılış animasyonu sonrası. Çıkış: son sayfa → uygulama
(Ana Sayfa); "Geç" → uygulama (dolap boş durumu). İlk dolum kutlaması onboarding'den sonra
tetiklenmez (zaten eklemeyi kendisi yaptı) — tek kutlama: Ana Sayfa'ya iniş anındaki MatchMark sayacı.

## Ortak çerçeve (her sayfa)
```
┌──────────────────────────────────────────┐
│ (‹)          1 / 4                  Geç  │  üst: Geri (`onboarding_back`, 1. sayfada
│                                          │  yok), sayfa göstergesi MarketNumeral
│  … sayfa içeriği (sol yaslı) …           │  "1 / 4" (`onboarding_page_indicator`),
│                                          │  Geç (`onboarding_skip`)
├──────────────────────────────────────────┤
│ ┌──────────── {birincil} ──────────────┐ │  PrimaryBar Mercan (`onboarding_next`)
│   {ikincil metin düğme, varsa}           │  (`onboarding_later`)
└──────────────────────────────────────────┘
```
Sayfa geçişi: yatay kaydırma yok (yanlış dokunuşu önler); düğmeyle ilerler; içerik `motion.fade`.
Bugünkü nokta göstergesi → "1 / 4" rakamı.

## Sayfa 1 — Hoş geldin
```
│ ┌──────────────────────────────────────┐ │  tek `sofra` sahnesi: kuşbakışı tezgâh
│ │  sofra: menemen sahanı merkezde,     │ │  kenardan kenara, üst kenara yapışık
│ │  yanında ekmek dilimi taşıyor        │ │  (bugünkü yüzen emoji/ikon kümesi kalkar)
│ └──────────────────────────────────────┘ │
│ NE YESEM?'E HOŞ GELDİN                   │  etiket
│ Dolabındakilerle ne                      │  Archivo display — metin korunur (test)
│ pişireceğini bul                         │
│ Evdeki malzemeleri ekle, hemen           │  New York
│ yapabileceğin tarifleri görelim.         │
│ 1  Dolabını saniyeler içinde doldur      │  numaralı üç satır (rakam MarketNumeral,
│ 2  Elindekilerle yapabileceğin tarifler  │   ikon/renkli daire yok)
│ 3  Eksikler reyon reyon alışveriş listende│
│ [ Başlayalım ]                           │
```

## Sayfa 2 — Neye dikkat edelim?
SANA GÖRE TARİFLER etiketi · başlık "Neye dikkat edelim?" · açıklama "Alerjilerini seçersen bu
malzemeleri içeren tarifleri sana hiç göstermeyiz. İstediğin zaman Profil'den değiştirebilirsin." ·
ALERJİLER: kelime satırı (Profil ③ ile aynı bileşen) · BESLENME TARZI: kelime satırı (Vejetaryen,
Vegan, Glutensiz…) · [ Devam ]. Hiçbiri zorunlu değil.

## Sayfa 3 — Dolabını hızlıca doldur
```
│ HIZLI BAŞLANGIÇ                          │
│ Dolabını hızlıca doldur                  │
│ Evde olanlara dokun, hepsini tek seferde │
│ dolabına ekleyelim. Miktarları sonra     │
│ Dolabım'dan ayarlayabilirsin.            │
│ 6 ürün seçili                Hepsini seç │  sayaç + `starter_toggle_all` (Temizle/Hepsini seç)
│  (tuz)✓   (sıvıyağ)✓  (zeytinyağı)       │  ızgara: QuickAddTile'ın sade hali —
│  Tuz      Sıvı yağ     Zeytinyağı        │   dekupe daire + ad + miktar ("1 L"),
│  1 paket  1 L          1 L               │   seçili = Mürekkep halka + ✓
│  ...                                     │   (4 temel ürün önceden seçili)
│ [ 6 ürünü dolabıma ekle ]                │  birincil metin sayıyla değişir
```

## Sayfa 4 — Hiçbir şey çöpe gitmesin (isteğe bağlı)
İSTEĞE BAĞLI etiketi · başlık "Hiçbir şey çöpe gitmesin" · açıklama · üç numaralı satır ("Bekleyen
sebze ve süt ürünleri için ‘Bunları bitirelim’", "Günde en fazla bir bildirim, reklam yok", "İzni
istediğin an kapatabilirsin") · görsel: bozulmak üzere bir domates + yoğurt kâsesi, dekupe, sağdan
taşan (bugünkü zil ikonu dairesi kalkar) · [ Hatırlatmaları aç ] (sistem izin istemi) · "Şimdi
değil" (`onboarding_later`).

## SE / iPad
- SE: Sayfa 1 sahnesi ekranın %35'i; metin + 3 satır + bar sığar (3 satır gerekirse kaydırılır, bar
  pinned). Sayfa 3 ızgara 3 sütun.
- iPad: tam ekran kapak; içerik 600pt kolon; Sayfa 1 sahnesi sol yarıda, metin sağ yarıda (yatayda).

## Durumlar
- Bildirim izni reddedilirse Sayfa 4 sonrası sessizce devam; Profil'de "Bildirimler kapalı · Ayarları
  aç".
- Sayfa 3'te hiçbir şey seçilmezse birincil "Devam" olur (dolap boş başlar).
- **AX5:** başlıklar tavanlı; ızgara 2 sütun; numaralı satırlarda rakam metnin üstünde; bar düğmeleri
  alt alta.
- Reduce Motion: açılış animasyonu (`launch_animation`) yalnız opaklık; tabak dönmez.

## Açılış animasyonu (Launch)
Sahip isteği (2026-12-11, TestFlight geri bildirimi "açılış çok yavaş"): **animasyonlu logo**.
Sistem açılış ekranı (`UILaunchScreen`: `LaunchBackground` kâğıt rengi + `LaunchLogo` 120 pt
işaret, açık modda mürekkep, koyu modda krem) uygulama yüklenirken logoyu ortada gösterir.
`LaunchAnimationView` ilk karesi bununla aynıdır; işaret 0,32 s'de hafifçe oturur (ölçek 0,92),
altına "Ne Yesem?" yazısı yükselerek gelir, kısa bekleme, sonra katman 0,28 s'de hafif büyüyüp
kaybolarak uygulamaya geçer (toplam ≈ 0,9 s; eskisi ≈ 1,25 s idi). Zıplama yok.
Hareketi azalt: ölçek/yükselme yok, yalnızca opaklık.

## Metin
Geç · Geri · {n} / 4 · Ne Yesem?'e hoş geldin · Dolabındakilerle ne pişireceğini bul · Evdeki
malzemeleri ekle, hemen yapabileceğin tarifleri görelim. Eksik bir şey varsa tek dokunuşla alışveriş
listene ekleriz. · Başlayalım · Sana göre tarifler · Neye dikkat edelim? · Alerjiler · Beslenme
tarzı · Devam · Hızlı başlangıç · Dolabını hızlıca doldur · {n} ürün seçili · Hepsini seç · Temizle
· {n} ürünü dolabıma ekle · İsteğe bağlı · Hiçbir şey çöpe gitmesin · Hatırlatmaları aç · Şimdi değil.

## Erişilebilirlik
- Her sayfanın başlığı `.isHeader` ve sayfa değişince VoiceOver odağı başlığa gider.
- Sayfa göstergesi label "Adım 2 / 4".
- Starter öğesi label "{ad}, {miktar}" + `.isSelected`.

### UI testlerinin kullandığı (korunacak)
`onboarding_next` (label Sayfa 3'te "{n} ürünü dolabıma ekle", ör. "6 ürünü dolabıma ekle") ·
`onboarding_skip` · `onboarding_back` · `onboarding_later` · `onboarding_page_indicator` ·
staticText tam `Dolabındakilerle ne pişireceğini bul` · `onboarding_allergy_<raw>` ·
`onboarding_diet_<raw>` · `starter_<slug>` (ör. `starter_zeytinyagi`, `starter_patates`) ·
`starter_toggle_all` · `launch_animation`. Başlatma argümanı `-showOnboarding`.
Not: `starter_patates` kaydırarak bulunuyor — ızgara kaydırılabilir kalmalı, bar ızgarayı örtmemeli.

## Kabul kriterleri
1. Hiçbir sayfada emoji, renkli ikon dairesi, gradient yok.
2. Sayfa 1'de kuşbakışı `sofra` fotoğrafı; metin sol yaslı.
3. Sayfa göstergesi rakam ("1 / 4").
4. Her sayfada tek Mercan dolgu.
5. SE'de birincil düğme her sayfada görünür.
