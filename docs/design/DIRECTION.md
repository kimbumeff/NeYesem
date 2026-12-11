# DIRECTION — Ne Yesem? v3 "Sıcak Mutfak"

Durum: **sahip onayladı (2026-12-09)** · Önceki yön v2 "Kuşbakışı Sofra" (gazete düzeni, kart yok,
dar Archivo rakamlar, kobalt link) bu belgeyle **terk edildi**; git geçmişinde duruyor.
Görsel kaynak: Claude Design taslağı "Ne Yesem — v3 tasarım yönü" (9 ekran: Ana Sayfa, Tarifler,
Tarif detay, Pişirme modu, Dolabım, Alışveriş, karanlık mod, kilit ekranı, tasarım sistemi).
Kesin token'lar: `SYSTEM.md` §v3 (bu belgeyle çelişen eski SYSTEM bölümleri geçersiz).

## 1. Tek cümle

> Mutfak tezgâhına bakıyormuşsun gibi: gerçek yemekler ve malzemeler, arka planı silinmiş nesneler
> olarak sıcak keten zemin üstünde durur; etraflarında sakin bir serif ve kısa, samimi cümleler.

## 2. Neden v2 tutmadı (sahibin geri bildirimi: "hâlâ berbat")

- Görseller arka planlı JPG idi; daireye kırpılınca "çıkartma" gibi durdu. Hiçbir düzen bunu kurtaramadı.
- Üç yazı ailesi (Archivo dar, New York, SF) yarıştı; dev "4/4", "2 gün", "0/1" rakamları skorbord gibiydi.
- Kart/konteyner yasağı yüzünden dokunulabilir şeyler düz metin gibi göründü.
- Sıcak palete karşı mavi link ve seçili sekme.

## 3. Beş imza hamlesi

1. **Dekupe nesne.** 488 görselin hepsi arka planı silinmiş PNG (BiRefNet). Daire kırpma yok;
   nesne yumuşak, sıcak, aşağı düşen bir gölgeyle zemine oturur. Ana sayfa ve detayda tencere ekrandan taşar.
2. **Tazelik halkası.** Malzeme görselinin etrafında kalan raf ömrü oranı kadar bir yay:
   yarın = kısa domates kırmızısı, birkaç gün = hardal, taze = yeşil. Yanında her zaman sözcük ("yarın").
3. **Cümleyle konuşan manşet.** "Bu akşam *menemen* var." Tarif adı italik serif ve domates kırmızısı;
   alt satır nedenini söyler ("Domatesler 2 gün içinde bitiyor").
4. **Gerçek mekân.** Dolabım bir liste değil, raflı bir buzdolabı (raflar + sebzelik); kiler ve dondurucu sekmeleri.
5. **Tek vurgu.** Ekran başına tek domates kırmızısı dolgu (ana eylem). Yeşil ve hardal yalnızca durum. Mavi yok.

## 4. His

| Sıfat | Ne demek | Ne değil |
|---|---|---|
| İştah açan | Nesneler gerçek, büyük, gölgeli | Stok fotoğraf kutuları, daire kırpma |
| Sakin | Serif başlık, bol nefes, tek eylem | Rozet yağmuru, dev rakamlar |
| Evden | Keten, tezgâh, buzdolabı rafı; "sen" dili | Turistik süs, bürokratik dil |
| Elle tutulur | Kartlar, yumuşak gölge, basınca küçülme | Düz metin gibi duran butonlar |

## 5. Yazı ve renk (özet; kesin değerler SYSTEM §v3)

- Başlıklar: sistem **New York** (serif, ek font yok). Metin ve arayüz: **SF Pro**. Rakamlar SF Pro, tabular.
- **v3.1 (sahip, 2026-12-11):** açık temada keten/terrakota bırakıldı; TestFlight testçileri "yapay zekâ
  diye bağırıyor" dedi. Zemin `#F6F6F4`, kart `#FFFFFF`, mürekkep `#141414`, canlı domates `#D4301F`,
  var `#157A3F`, yakında `#946000`. Serif başlıklar aynen kalır (sahip: "yazı tarzı şu anki daha iyi").
  Koyu tema da aynı gün nötr kömüre döndü: zemin `#111111`, kart `#1D1D1C`, domates `#FF5A45`.
- Karanlık: ocak `#16120F`, kart `#241E19`, domates `#F08A6C`.

## 6. Ekranlar (öncelik sırası)

Ana Sayfa → Tarif detay → Pişirme modu → Dolabım → Alışveriş → Tarifler → Ekle → Profil/Paywall/Onboarding.
Her ekran ayrı push; CI ekran görüntüsüyle kontrol.
