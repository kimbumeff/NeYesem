# Ne Yesem? — sonraki 100 adım

Hazırlandı: 2026-12-10, build 121 (testflight-21) sonrası. Sıra öncelik sırasıdır; her blok kendi
içinde de yukarıdan aşağı yapılır. `[Sahip]` = senin yapman gereken (hesap, onay, cihaz testi).
Kalanını ben yaparım; tasarım değişiklikleri v3 "Sıcak Mutfak" yönüne bağlı kalır.

## Durum (2026-12-11)

İşaretler: **✅ kodda** (yazıldı, CI doğrulaması bekliyor) · **☑️ vardı** (uygulamada zaten
vardı, kontrol edildi) · **🔶 kısmen** · **⏳ kalan** · **👤 sahip** (senin hesabınla yapılacak).

| Blok | Durum |
|---|---|
| A 1–20 | ✅ (1–19) · ✅ 20 (critique + QA r2 → düzeltmeler → r3 doğrulandı: docs/design/qa/2026-12-10-r3.md) |
| B 21–32 | ✅ 21–26, 28–31 · ✅ 27 (13 kâsenin hepsi yeniden üretildi; son 4'ü koyu toprak kâseyle) · ✅ 32 (sessiz hata + Swift inceleme r2: docs/design/qa/2026-12-10-*) |
| C 33–50 | ✅ 50 (1.0, build 128, Xcode 27.2; iki abonelikle birlikte 2026-12-13'te App Review'a gönderildi, elle yayın) · 👤 36 · ✅ 38 (iki cihazda hane paylaşımı ve Google girişi sahip tarafından denendi) · ✅ 33 (Paid Apps sözleşmesi aktif, banka aktif, W-8BEN ve yabancı statü sertifikası aktif, DSA tacir beyanı incelemede; kalan isteğe bağlı: hesap adresindeki Türkçe harfler) · ✅ 34 (App Store Connect: "Ne Yesem Premium" grubu; yıllık 399,99 ₺ + 7 gün ücretsiz deneme, aylık 49,99 ₺; TR/EN adlar, inceleme notları, paywall inceleme ekran görüntüleri, tüm ülkeler) · ✅ 37 (Remote Config yayında: ai_vision_model ve ai_fallback_chef_model gemini-3.8-flash, ai_chef_model gemini-3.5-flash-lite) · ✅ 43 (29 sn 886×1920 önizleme videosu CI kaydından kesildi, sürüm sayfasına yüklendi) · 🔶 48 (dış grup "Arkadaşlar", build 122 beta incelemede, herkese açık link 100 kişi sınırıyla açık) · ☑️ 39, 40, 41, 46, 47 (belgeler güncel, 46'ya maliyet freni notu eklendi; sürüm sayfasına açıklama, anahtar kelimeler, URL'ler, inceleme notları ve iPhone/iPad ekran görüntüleri girildi) · ✅ 42, 44, 45 · ☑️ 35 (NeYesem.storekit kimlikleri PremiumConfig ve App Store Connect ürünleriyle birebir) · ⏳ 49 (dış test geri bildirimine bağlı) |
| D 51–65 | ✅ 51, 52, 53, 55, 59, 61, 62, 63, 64, 65 · ☑️ 54, 57, 58 · ✅ 56 (MarketNameMapper: fiş kısaltmaları + ASCII yazımlar + ters sözcük sırası, AI normalize edemezse devreye girer) · ✅ 60 (LowStock eşikleri; Alışveriş'te kalan miktarla "Bitiyor" satırı, dolap satırında "azalıyor") |
| E 66–78 | ✅ 67, 70, 71, 75, 77, 78 · ☑️ 68, 69, 72, 73, 74, 76 · ✅ 66 (305 → 400 tarif: 47 vegan, 24 çocuk, 24 tek kişilik; "Tek kişilik" ve "Vegan sofra" koleksiyonları; yeni 95 tarifin fotoğrafı aynı ComfyUI Flux hattıyla üretildi ve dekupe edildi) |
| F 79–86 | ☑️ 79, 80, 81, 83, 84 · ✅ 82, 85, 86 |
| G 87–94 | ✅ 87, 88 · ☑️ 89, 90, 91, 92, 94 · ✅ 93 (uygulama içi Türkçe/English seçimi: açılışın ilk sayfası + Profil; 400 tarif, teknik ve malzeme rehberleri, koleksiyonlar ve malzeme adları İngilizceye çevrildi, content_en.json; Şef ve tabak analizi seçilen dilde cevap verir) |
| H 95–100 | ✅ 95, 96, 97 (AX5 testi), 98 (CI ölçüm testi) · ☑️ 99 · ✅ 100 (CI ve TestFlight Xcode 27.2 ile, runs-on: xcode-27; iOS 27 simülatörleri) |

## A. v3 tasarım geçişini bitir (1–20)

1. Ekle sayfası (sheet): kaynak kartları cut-out görselli, serif başlık, tek kolon.
2. Hızlı ekle: malzeme ızgarası cut-out ikonlarla, seçili olan zeytin halkası.
3. Elle ekle formu: v3 alanları (kart yüzeyi, kontrol yarıçapı 14), tarih satırı sadeleşir.
4. Barkod / fiş / ses tepsileri: aynı sheet başlık dili, toast'lar v3 renkleri.
5. Tarama onay ekranı: bulunan malzemeler tazelik halkalı satırlarla.
6. Profil: hesap kartı, ayar grupları kart yüzeyinde, serif bölüm başlıkları.
7. Paywall A/B: cut-out tabak kompozisyonu, fiyat kartları v3, abonelik maddeleri cümleyle.
8. Onboarding 4 ekran: her ekranda tek büyük cut-out sahne + cümle başlık.
9. AI Şef giriş: "Bu akşam ne var?" sahnesi, mod seçici özel kapsül.
10. AI Şef sonuç kartı: tarif kartı diliyle aynı (IngredientStack dahil).
11. Şefe sor sohbet: balonlar kart yüzeyi, yazıyor göstergesi domates noktaları.
12. Haftalık menü: gün kartları, her günde küçük tabak cut-out.
13. Tarif detay: malzeme listesine "var / eksik" halkası, porsiyon stepper v3.
14. Kategori ve koleksiyon ekranları: kapak sahnesi cut-out kolajı.
15. Arama ve filtre sayfası: filtre çipleri v3 kapsül, boş durum çizimi.
16. Dolabım raf görünümü (opsiyonel mod): buzdolabı rafı düzeni, liste modu varsayılan kalır.
17. Özel segment kontrolü (UISegmentedControl yerine), Tarifler ve AI Şef'te ortak.
18. Boş durumlar: boş dolap, boş liste, sonuç yok — hepsi cut-out sahne + tek eylem.
19. Yükleme / hata / çevrimdışı durumları v3 bileşenleriyle (OfflineBanner dahil).
20. Design critique + QA turu 2 (r2): tüm ekranlar ışık+koyu, çıkış kriteri ≥ 8/10.

## B. Güvenilirlik ve kalan QA (21–32)

21. QA #8: alışverişten dolaba taşıma birimi çevirir ve mevcut satırla birleştirir.
22. QA #12: çökme sonrası kilit ekranında kalan Live Activity'yi açılışta temizle.
23. QA #13: kullanım sayacı 3 sn zaman aşımı gerçekten çalışsın.
24. QA #19: "birleşti" sayısı doğru hesaplansın.
25. Çevrimdışı silme için tombstone (bulut eşitlemesinde silinen ürün geri gelmesin).
26. "Tarih yok" ile "tahmini tarih" ayrımı: modelde ayrı alan, UI'da farklı etiket.
27. Kaynakta kırpık çorba kâsesi görsellerini yeniden üret (ComfyUI) ve cut-out'la.
28. Firestore kuralları için ek emülatör testleri (hane paylaşımı kenar durumları).
29. Crashlytics/analitik olaylarını gözden geçir: ölü olaylar, eksik hata bağlamı.
30. KitchenStore birleştirme mantığına çakışma testleri (iki cihaz aynı anda düzenler).
31. UI test kararsızlıklarını tara: tüm `waitForExistence` noktaları, yeniden deneme yok.
32. Silent-failure + swift-reviewer agent taraması 2. tur, bulgular düzeltilir.

## C. App Store'a çıkış (33–50)

33. [Sahip] Paid Apps Agreement + vergi/banka bilgileri.
34. [Sahip] App Store Connect'te abonelik grubu ve ürünler (aylık/yıllık, deneme süresi).
35. StoreKit yapılandırma dosyasını gerçek ürün kimlikleriyle eşle, satın alma testleri.
36. [Sahip] `GOOGLE_SERVICE_INFO_PLIST_BASE64` secret'ını CI'a ekle.
37. [Sahip] Remote Config'te `ai_vision_model` değerini ayarla.
38. [Sahip] İki cihazda hane paylaşımı testi.
39. Gizlilik etiketi (App Privacy) yanıtlarını PrivacyInfo.xcprivacy ile karşılaştırıp hazırla.
40. Mağaza açıklaması TR + EN son hali (docs/app-store).
41. Anahtar kelimeler ve alt başlık TR + EN.
42. v3 ile yeni mağaza ekran görüntüleri ve çerçeve yazıları (6.9" + iPad 13").
43. Uygulama önizleme videosu (15–30 sn, pişirme modu + dolap akışı).
44. Destek ve gizlilik sayfaları sitede güncel, v3 kimliğiyle.
45. Site ana sayfasını v3 görselleriyle yenile (TR + EN).
46. İnceleme notları: demo hesap gerekmediğini, AI özelliklerini açıklayan not.
47. Yaş derecelendirme anketi yanıtları.
48. [Sahip] TestFlight dış test grubu (5–20 kişi) ve geri bildirim toplama.
49. Dış test geri bildirimlerinden P0/P1 düzeltmeleri.
50. [Sahip] İncelemeye gönder; ret gelirse düzelt ve tekrar gönder.

## D. Dolap zekâsı (51–65)

51. Malzeme başına gerçekçi raf ömrü tablosu (dolap / buzdolabı / dondurucu).
52. Saklama yeri alanı: ürün dondurucuya taşınınca süre uzasın.
53. Açıldıktan sonra süre: "açıldı" işaretiyle tarih yeniden hesaplansın.
54. Kısmi kullanım: tarif pişirilince miktarlar otomatik düşsün (onaylı).
55. Birim dönüşümleri genişlesin (gram ↔ adet tahmini, su bardağı ↔ ml).
56. Fiş taramada market ürün adı → malzeme eşleme sözlüğü büyüsün.
57. Barkod veritabanı eşleşmeyen ürünler için yerel öğrenme (kullanıcı düzeltmesi hatırlanır).
58. Fotoğraf taramada miktar tahmini (adet sayımı).
59. Tekrar eden alışverişler: sık alınanlar listesi.
60. "Bitiyor" uyarısı: temel ürün azalınca alışveriş listesine öneri.
61. Bozulma bildirimi zamanlaması kullanıcı alışkanlığına göre (akşam yemeği saati).
62. İsraf istatistiği: bu ay kurtarılan / atılan ürün, sade bir kart.
63. Dolap geçmişi ekranı v3 (eklenen, kullanılan, atılan).
64. Toplu düzenleme: çoklu seçim ile sil / taşı / tarih değiştir.
65. Dolap dışa aktarma (paylaşılabilir liste metni).

## E. Tarif ve pişirme (66–78)

66. Tarif sayısını 305 → 400: eksik kategoriler (vegan, çocuk, tek kişilik).
67. Her yeni tarif için cut-out görsel üretim hattı (ComfyUI → rembg → pngquant) betiği.
68. Porsiyon ölçekleme kesirleri Türkçe ("1,5 su bardağı") her yerde tutarlı.
69. İkame önerileri: eksik malzeme için "yerine şunu kullan".
70. Pişirme modunda sesli adım okuma (AVSpeech, TR ses).
71. Pişirme modunda eller serbest "ileri" (ses komutu).
72. Paralel zamanlayıcılar için tek bakışta özet şeridi.
73. Adım görsellerine yeni animasyon türleri (kızartma, haşlama, fırın).
74. Tarif notları ve "pişirdim" geçmişi, puanla.
75. Benzer tarifler: malzeme örtüşmesine göre.
76. Besin değeri yalnızca kaynaklı veriyle (uydurma yok), yoksa gösterme.
77. Tarif içe aktarmada (URL) daha fazla site formatı.
78. Tarif paylaşım kartı v3 tasarımıyla.

## F. AI Şef (79–86)

79. Şef yanıtlarında dolaptaki malzemeleri önceliklendirme ağırlığı ayarı.
80. Alerji / diyet kurallarının prompt'ta ve sonuç doğrulamasında çift kontrolü.
81. Şef sonucunu tek dokunuşla tarif kütüphanesine kaydet.
82. Yanıt akışı (streaming) ve iptal, yarım yanıtta kurtarma.
83. Haftalık menüde AI önerisi + alışveriş listesine toplu ekleme.
84. Kullanım hakkı sayacının bulutla tutarlılığı (cihaz değişince).
85. Model maliyeti izleme: istek başı token ve günlük tavan Remote Config'ten.
86. Yanıt kalitesi için küçük değerlendirme seti (20 senaryo) ve CI'da kuru çalıştırma.

## G. Büyüme ve gelir (87–94)

87. Paywall A/B sonuçlarını ölçecek olaylar ve basit rapor.
88. Deneme süresi sonu hatırlatması (yerel bildirim, nazik metin).
89. Uygulama içi değerlendirme isteği doğru anda (3. başarılı pişirmeden sonra).
90. Davet / hane paylaşımı ile büyüme akışı.
91. Paylaşılan tarif linki → sitede önizleme sayfası.
92. Sezonluk koleksiyonlar (Ramazan, bayram, yaz) Remote Config ile.
93. İngilizce yerelleştirmenin tam kontrolü (tüm ekranlar, kesilen metin yok).
94. Pazarlama içerik takvimi (sosyal medya için tarif kartları).

## H. Platform kalitesi (95–100)

95. Widget'lar v3: "Bu akşam" ve "Önce bunları kullan" widget'ları cut-out ile.
96. Watch uygulaması v3 renkleri ve pişirme zamanlayıcısı.
97. Dynamic Type AX5 ve VoiceOver tam turu, bulgular düzeltilir.
98. Performans: 487 PNG'nin bellek etkisi, liste kaydırma 120 fps ölçümü.
99. iPad: iki sütunlu tarif detay ve dolap düzeni (regular width).
100. [Sahip] Xcode 27 / iOS 27 SDK geçişi (Nisan 2027 öncesi), CI runner güncellemesi.
