# App Store Connect metadata (Türkçe) — Ne Yesem? 1.0

> Güncel mağaza metinleri [1.0 build 130 arşivinde](draft130/listing.json). Bu dosyanın eski kota, deneme ve sürüm bilgilerini mağazaya kopyalama.

Karakter sayıları, bu dosyadaki `<!-- field:... -->` blokları okunarak Python ile doğrulandı (bkz. en alttaki "Doğrulama"). Sayılar Unicode karakter sayısıdır; anahtar kelimeler için UTF-8 bayt sayısı da verildi (Türkçe harfler 2 bayt; App Store Connect bazı alanlarda bayt sayıyor olabilir, ikisi de sınırın altında tutuldu).

- Paket kimliği: `com.neyesem.app`
- Sürüm: 1.0.0 (build 3) — `project.yml`
- Birincil dil: Türkçe (`tr`)

---

## Uygulama adı (≤ 30) — 9 karakter

<!-- field:name max:30 -->
Ne Yesem?
<!-- /field -->

## Alt başlık (≤ 30) — 30 karakter

<!-- field:subtitle max:30 -->
Dolabını bilen mutfak asistanı
<!-- /field -->

Alternatif (24): "Mutfağını bilen uygulama"

## Tanıtım metni (≤ 170) — 145 karakter

<!-- field:promo max:170 -->
Barkodu okut, fişi çek ya da söyle; dolabın saniyeler içinde güncel. Elindekilerle pişirebileceklerini gör, AI Şef'e sor, haftalık menünü planla.
<!-- /field -->

## Anahtar kelimeler (≤ 100, virgülle, boşluksuz) — 92 karakter / 99 bayt

<!-- field:keywords max:100 -->
tarif,yemek,buzdolabı,kiler,alışveriş,liste,AI,şef,barkod,menü,israf,malzeme,fiş,kalori,plan
<!-- /field -->

Notlar: Uygulama adı ("ne", "yesem") ve alt başlıktaki kelimeler ("dolabını", "bilen", "mutfak", "asistanı") tekrar edilmedi; Apple bunları zaten indeksliyor. Marka veya rakip adı yok, virgülden sonra boşluk yok, çok kelimeli anahtar kelime yok. App Store Connect'in sınırı karakter bazlıdır; bayt olarak da 100'ün altında tutuldu.

## Açıklama (≤ 4000) — 3854 karakter

<!-- field:description max:4000 -->
Ne Yesem? mutfağını bilen uygulama. Dolabında ne olduğunu hatırlar, elindekilerle neler pişirebileceğini gösterir, eksikleri alışveriş listene ekler.

"Akşama ne yapsak?" sorusuna dolabını açmadan cevap bul.

DOLABINI SANİYELER İÇİNDE GÜNCELLE
• Hızlı ekle: sık kullandıklarını tek seferde ekle.
• Barkod: paketleri art arda okut.
• Fiş: market fişinin fotoğrafını çek, aldıkların listelensin.
• Sesle: "iki kilo domates, bir litre süt" de, gerisini biz yazalım.
• Fotoğraf: dolabını ya da tezgâhını çek; 5 fotoğrafa kadar.
• Hiçbir şey onayın olmadan dolabına girmez; eklemeden önce listeyi görürsün.

DOLABIM
• Evdeki ürünleri miktar ve kategorileriyle tek listede tut.
• Son kullanma tarihi yaklaşanları zamanında gör, israfı azalt.
• Pişirdiğin yemeği işaretle, kullandığın malzemeler dolabından düşsün.

NE YESEM?
• 400 tarif arasından elindekilerle hemen yapabileceklerini ve birkaç eksikle yapabileceklerini gör.
• Eksik malzemeleri tek dokunuşla alışveriş listesine at.
• Pişirme modunda adım adım ilerle; zamanlayıcıları kilit ekranından da takip et.

AI ŞEF VE ŞEFE SOR
• Süreyi, porsiyonu ve isteğini yaz; AI Şef dolabındakilerle sana özel bir tarif hazırlasın.
• Mutfakta aklına takılanı sor; cevaplar dolabına ve tercihlerine göre gelsin.
• 14 alerjen arasından seçtiklerin ve sevmediğin malzemeler dikkate alınır. Alerjenlerini içeren bir tarif çıkarsa sana gösterilmez. Yapay zeka hata yapabilir; etiketleri yine de kontrol et.

HAFTALIK MENÜ VE TABAK ANALİZİ
• Haftanın yemeklerini birkaç dokunuşla planla, eksikleri alışveriş listene ekle.
• Yemeğinin fotoğrafını çek; adını, porsiyonunu ve tahmini besin değerlerini gör. Değerler tahminidir, tıbbi veya diyet tavsiyesi değildir.

TARİF DEFTERİM
• Favorilerini kaydet, kendi koleksiyonlarını oluştur, kendi tariflerini yaz.
• Beğendiğin bir tarifin bağlantısını yapıştır, tarif defterine eklensin.
• Mutfak rehberi: pişirme teknikleri, ölçü çevirici, malzeme ansiklopedisi.

ALIŞVERİŞ LİSTESİ
• Tariflerden gelen eksikler ve kendi eklediklerin tek listede.
• Aldıklarını işaretle, dolabına geçsin.

EVİM: ORTAK MUTFAK
• Bir ev oluştur, davet koduyla evdekileri çağır.
• Dolap, alışveriş listesi ve kayıtlı tarifler herkeste aynı anda güncellenir.
• Alerjilerin ve kişisel tercihlerin sende kalır, paylaşılmaz.

WIDGET'LAR VE HATIRLATMALAR
• Ana ekranda bugün ne pişirebileceğini, bozulmak üzere olanları ve alışveriş listeni gör.
• Son kullanma, akşam yemeği ve alışveriş hatırlatmaları. Sadece açtıkların gelir, hepsi cihazında hazırlanır.

GİZLİLİĞİNE SAYGI
• Hesap açmadan kullanabilirsin; o zaman dolabın ve listelerin bu cihazda kalır.
• Apple, Google veya e-posta ile giriş yaparsan verilerin yedeklenir ve cihazların arasında eşitlenir.
• Reklam yok, takip yok.
• Hesabını ve bulut verilerini uygulamadan istediğin an silebilirsin.

ÜCRETSİZ VE PREMIUM
Ne Yesem? ücretsizdir. Ücretsiz planda fotoğraf, fiş ve tabak analizi için ayda toplam 5 ortak hak var. Ayrıca 3 AI Şef tarifi, 10 sohbet yanıtı, 1 menü düzenleme ve 3 tarif aktarımı alırsın. AI için internet, giriş ve Google Gemini ile paylaşım izni gerekir.

Premium aylık AI kullanım haklarını artırır. Adil kullanım sınırları geçerlidir. Premium aylık veya yıllık, otomatik yenilenen bir aboneliktir. Uygun kullanıcılar için yıllık planda ücretsiz deneme sunulabilir; deneme bitmeden en az 24 saat önce iptal edilmezse ücretli abonelik başlar. Ödeme, satın almayı onayladığında Apple hesabından alınır. Abonelik, dönem bitiminden en az 24 saat önce iptal edilmezse aynı süre ve fiyatla otomatik olarak yenilenir. Aboneliğini App Store'daki hesap ayarlarından yönetebilir veya iptal edebilirsin.

Kullanım Koşulları: https://kimbumeff.github.io/NeYesem/kosullar.html
Apple Standart EULA: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Gizlilik Politikası: https://kimbumeff.github.io/NeYesem/gizlilik.html
<!-- /field -->

## Bu sürümdeki yenilikler (1.0) — 302 karakter

Not: İlk sürümde App Store Connect bu alanı göstermeyebilir/istemeyebilir; yine de hazır.

<!-- field:whatsnew max:4000 -->
Ne Yesem? yayında! Dolabını barkod, fiş, sesle ya da fotoğrafla saniyeler içinde güncelle; elindekilerle tarif bul, eksikleri alışveriş listene ekle. AI Şef'e tarif yazdır ya da aklına takılanı sor, haftalık menünü planla, tabağını analiz et. Ana ekran widget'ları ve evdekilerle ortak mutfak da hazır.
<!-- /field -->

## URL'ler

Site kaynakları `site/` klasöründe; `.github/workflows/pages.yml` `mvp`'ye push'ta `gh-pages` dalına yayınlar.

| Alan | Değer |
|---|---|
| Destek URL'si (zorunlu) | `https://kimbumeff.github.io/NeYesem/destek.html` |
| Pazarlama URL'si (isteğe bağlı) | `https://kimbumeff.github.io/NeYesem/` |
| Gizlilik Politikası URL'si (zorunlu) | `https://kimbumeff.github.io/NeYesem/gizlilik.html` |
| Kullanım Koşulları | `https://kimbumeff.github.io/NeYesem/kosullar.html` (Apple standart EULA'ya atıf yapar; App Store Connect'te özel EULA girilmezse `https://www.apple.com/legal/internet-services/itunes/dev/stdeula/` otomatik geçerli) |
| Hesap silme sayfası | `https://kimbumeff.github.io/NeYesem/hesap-silme.html` |
| İngilizce sürümler | `/en/`, `/en/privacy.html`, `/en/terms.html`, `/en/support.html`, `/en/delete-account.html` |

Uygulamadaki `PremiumConfig` (`App/Sources/Features/Premium/SubscriptionStore.swift`) bu adresleri kullanır: `privacyURL`, `termsURL`, `supportURL`, `accountDeletionURL`, `websiteURL`, `appleEULAURL`. App Store Connect'e girilen adreslerle aynı olmalı ve gönderimden önce açılabiliyor olmalı (Pages kaynağı: Settings → Pages → Deploy from a branch → `gh-pages` / root).

**Not (gizlilik etiketi):** Yayınlanan gizlilik politikası Firebase Crashlytics ve Google Analytics for Firebase'i (uygulamadan kapatılabilir), barkod sorgularını (Open Food Facts), konuşma tanımayı (Apple), fiş ve tabak fotoğraflarının Gemini'ye gönderilmesini ve bağlantıdan tarif içe aktarmayı kapsar; aşağıdaki "App Privacy" tablosu bunlara göre güncellendi (8 Aralık 2026). Giriş yöntemleri (Apple, Google, e-posta) Firebase Authentication üzerinden çalışır; etiket üçü için de aynıdır (Ad, E-posta Adresi, Kullanıcı Kimliği: kullanıcıya bağlı, izleme yok, amaç Uygulama İşlevselliği).

## Ekran görüntüleri

- Uygulama evrensel (iPhone + iPad, `TARGETED_DEVICE_FAMILY "1,2"`), bu yüzden App Store Connect iki set ister:
  - **iPhone 6,9"** (1320×2868): CI `ios/screenshots-store/`, çerçeveli hâli `ios/screenshots-framed/` (`tools/screenshot_captions.json`).
  - **iPad 13"** (2064×2752, iPad Pro 13-inch simülatörü): CI `ios/screenshots-ipad/` (zorunlu; iPad seti olmadan iPad destekli sürüm gönderilemez). Çerçeveleme şimdilik yalnızca iPhone için; iPad görüntüleri ham yüklenebilir.
- Her iki sette de en az 1, en fazla 10 görüntü; sıra `screenshot_captions.json` sırasını izlesin.

## Kategori

- **Birincil:** Yemek ve İçecek (Food & Drink)
- **İkincil:** Yaşam Tarzı (Lifestyle)

## Fiyat ve uygulama içi satın almalar

- Uygulama: Ücretsiz
- Abonelik grubu: "Ne Yesem Premium"
  - `com.neyesem.premium.monthly` — Premium Aylık (P1M), yerel test fiyatı 49,99 TL
  - `com.neyesem.premium.yearly` — Premium Yıllık (P1Y), yerel test fiyatı 399,99 TL
  - Aile Paylaşımı kapalı (`NeYesem.storekit`). Gerçek fiyatlar App Store Connect'te belirlenir; uygulama fiyatı her zaman StoreKit'ten okur.
  - **Ücretsiz deneme:** Yıllık planda 7 günlük ücretsiz deneme (tanıtım teklifi, "Free trial", yeni aboneler) planlanıyor, ama `NeYesem.storekit` içinde `introductoryOffer` şu an `null` ve `docs/app-store/subscriptions.md` yok. Bu yüzden mağaza metinleri denemeyi koşullu anlatıyor ("Uygun kullanıcılar için ... sunulabilir"). Teklif App Store Connect'te tanımlanınca açıklama aynı kalabilir; istersen "yıllık planda 7 gün ücretsiz" diye netleştir ve paywall'da deneme süresinin, ardından alınacak fiyatın ve iptal koşulunun açıkça yazdığını kontrol et (Guideline 3.1.2).
- Her abonelik için App Store Connect'te inceleme ekran görüntüsü (paywall) ve açıklama eklenmeli; ilk sürümde abonelikler uygulama sürümüyle birlikte incelemeye gönderilmeli.

## Yaş derecelendirmesi anketi

| Soru | Cevap |
|---|---|
| Çizgi film veya fantastik şiddet | Yok |
| Gerçekçi şiddet | Yok |
| Uzun süreli grafik veya sadistik gerçekçi şiddet | Yok |
| Küfür veya kaba mizah | Yok |
| Olgun/müstehcen temalar | Yok |
| Korku/dehşet temaları | Yok |
| Tıbbi veya tedavi bilgisi | Yok |
| Sağlık veya sağlıklı yaşam konuları | Yok (alerjen filtresi tıbbi tavsiye değildir; uygulama "etiketleri yine de kontrol et" uyarısı gösterir). Tabak analizi tahmini kalori/besin değeri gösteriyor ve "tıbbi ya da diyet tavsiyesi değildir" uyarısı var; ihtiyatlı davranmak istersen "Seyrek/Hafif" seçilebilir (sonuç yine düşük yaş grubunda kalır). |
| Alkol, tütün veya uyuşturucu kullanımı ya da atıfları | Yok (*) |
| Simüle kumar | Yok |
| Cinsellik veya çıplaklık | Yok |
| Silahlar | Yok |
| Yarışmalar | Yok |
| Kumar | Hayır |
| Ganimet kutuları (loot box) | Hayır |
| Sınırsız web erişimi | Hayır |
| Kullanıcı tarafından üretilen içerik (herkese açık) | Hayır — ev paylaşımı yalnızca davet kodunu bilen ev üyeleri arasında; herkese açık içerik, yorum veya profil yok |
| Mesajlaşma ve sohbet | Hayır |
| Reklam | Hayır |
| Ebeveyn denetimleri / yaş doğrulama | Hayır |

**Beklenen sonuç: 4+**

(*) Gömülü 400 tarifin hiçbirinde alkol malzeme olarak yok (11 Aralık 2026'da `recipes.json` tarandı); yalnızca bir meze tarifinin açıklamasında "rakı sofrasında meze" ifadesi geçiyor. AI Şef'in nadiren yemekte şarap gibi bir malzeme önermesi teorik olarak mümkün; yemekte malzeme olarak geçmesi Apple'ın "alkol atfı" kategorisi için genelde yeterli görülmez, ama ihtiyatlı davranmak istersen "Seyrek/Hafif" seçilebilir (sonuç yine düşük yaş grubunda kalır).

## App Privacy ("Gizlilik etiketi") cevapları

> 25 Aralık 2026 tarihli teknik kontrol taslağı. App Store Connect’teki güncel beyanların bir kopyası değildir. [Apple veri tanımları](https://developer.apple.com/app-store/app-privacy-details/) ve [Firebase Analytics açıklamaları](https://support.google.com/analytics/answer/10285841?hl=en) ile karşılaştır.

Kod incelemesine dayanır (`App/Sources/Cloud/*`, `App/Sources/AI/*`, `App/Sources/Observability/*`, `firebase/firestore.rules`, `project.yml`, `App/Resources/PrivacyInfo.xcprivacy`). Tanımlar: **Toplanıyor mu?** = veri cihazdan çıkıp gerçek zamanlı isteğin ötesinde erişilebilir şekilde saklanıyor mu; **Kullanıcıya bağlı mı?** = hesap/kimlikle ilişkilendiriliyor mu; **İzleme** = üçüncü taraf verisiyle reklam/ölçüm için birleştirme veya veri simsarlarıyla paylaşma.

**Genel cevap:** "Evet, bu uygulamadan veri topluyoruz."
**İzleme (tracking):** Hiçbir veri türü izleme için kullanılmıyor. Reklam SDK'sı ve IDFA/ATT yok. Firebase Analytics reklam kimliği (IDFA) olmadan, reklam izinleri kapalı (`GOOGLE_ANALYTICS_*` = false, AdSupport bağlı değil) ve kullanıcı kimliği atanmadan çalışıyor; Crashlytics'e kullanıcı kimliği verilmiyor. Kullanıcı Profil'deki ayarla ikisini de kapatabiliyor (`AppSettings.analyticsEnabled`).

| Veri türü (App Store Connect) | Toplanıyor mu? | Kullanıcıya bağlı mı? | İzleme? | Amaç | Kaynak / gerekçe |
|---|---|---|---|---|---|
| İletişim Bilgileri → **Ad** | Evet | Evet | Hayır | Uygulama İşlevselliği | Apple ile giriş `fullName` kapsamı istiyor, Google ile giriş adı paylaşıyor → Firebase Auth `displayName`; e-posta ile girişte ad girilmez; ayrıca ev üyeleri için girilen görünen ad (`households/{hid}/members/{uid}.displayName`) |
| İletişim Bilgileri → **E-posta Adresi** | Evet | Evet | Hayır | Uygulama İşlevselliği | Apple ile giriş `email` kapsamı (gizli yönlendirme adresi olabilir), Google ile giriş e-postası ve e-posta ile girişte kullanıcının yazdığı adres (doğrulama ve şifre sıfırlama e-postaları için) → Firebase Auth. Google ile girişte paylaşılan profil fotoğrafı bağlantısı (URL) Firebase Auth profilinde durur; kullanıcının yüklediği bir fotoğraf değildir ve ayrıca "Fotoğraflar veya Videolar" olarak bildirilmez (Ad/E-posta kaydının parçası sayıldı) |
| Sağlık ve Fitness → **Sağlık** | Evet (ihtiyatlı) | Evet | Hayır | Uygulama İşlevselliği | Alerjiler `users/{uid}/settings/preferences.allergies` içinde saklanıyor. Apple'ın "Sağlık" tanımı tıbbi bilgileri kapsıyor; gıda alerjisi buna girebilir. Bildirmek, bildirmemekten daha güvenli. |
| Kullanıcı İçeriği → **Fotoğraflar veya Videolar** | Evet (ihtiyatlı) | Hayır (bkz. not) | Hayır | Uygulama İşlevselliği | Dolap/tezgâh tarama, **market fişi** ve **tabak analizi** fotoğrafları cihazda küçültülüp Firebase AI Logic üzerinden Gemini'ye (veri işleyen) gönderiliyor (`ScanFlowView`, `ReceiptAI`, `DishAnalysisAI`). Uygulama/arka uç saklamıyor; tabak analizi sonucu ve küçük resmi yalnızca cihazda (`DishAnalysisHistory`). Ama Gemini ücretsiz katman koşullarında Google içeriği saklayıp hizmet geliştirmede kullanabildiği için "yalnızca gerçek zamanlı işleme" istisnasına güvenmek riskli. Barkod okuma kamera görüntüsü cihazdan çıkmaz. |
| Kullanıcı İçeriği → **Diğer Kullanıcı İçeriği** | Evet | Evet | Hayır | Uygulama İşlevselliği | Dolap, alışveriş listesi, kayıtlı tarifler, sevmediğin malzemeler, favoriler, ev adı (Firestore); Gemini'ye giden metinler: AI Şef notu ve malzeme listesi, "Şef'e sor" sohbet mesajları, haftalık menü isteği (tarif kimlikleri), tarif içe aktarmada AI yedeği devreye girerse yapıştırılan metin / sayfa metni ve kaynak URL. Ayrıca (ihtiyatlı) Open Food Facts'e giden barkod numarası: kimlik içermez, yanıt sonrası bizde saklanmaz; ayrı bir veri türü olarak bildirmek gerekmez, bu satır zaten "Evet". Pişirme günlüğü ("Pişirdiklerim"), tarif defteri/koleksiyonlar, haftalık menü, barkod hafızası ve widget verileri **yalnızca cihazda** → toplanmıyor. |
| Tanımlayıcılar → **Kullanıcı Kimliği** | Evet | Evet | Hayır | Uygulama İşlevselliği | Firebase UID (Firestore yolları, ev üyeliği); Apple, Google ve e-posta hesaplarının üçünde de oluşur |
| Tanımlayıcılar → **Cihaz Kimliği** | Evet | Hayır | Hayır | Uygulama İşlevselliği, Analiz | Firebase Remote Config/Crashlytics, Firebase Installations kimliği (FID) kullanır; Firebase Analytics uygulama örneği kimliği (app instance ID) üretir; App Check, App Attest/DeviceCheck belirteçleri gönderir. IDFA yok. |
| Satın Almalar → Satın Alma Geçmişi | Evet | Evet | Hayır | Uygulama İşlevselliği, Analiz | UsageCloudCounter Premium kota işaretini UID altında saklayabilir. PaywallView satın alma başlangıcı ve başarısını ürün kimliğiyle ölçer. Kart bilgileri alınmaz. |
| Konum → Yaklaşık Konum | Evet | Yapılandırmayla doğrula | Hayır | Analiz | Analytics, maskelenmiş IP adresinden genel konum bilgisi çıkarır. Kesin konum izni kullanılmaz. |
| Kişiler | Hayır | — | — | — | Davet kodu sistem paylaşım sayfasıyla gönderiliyor, kişi listesi okunmuyor |
| Kullanım Verileri → **Ürün Etkileşimi** | Evet | Evet | Hayır | Uygulama İşlevselliği, Analiz | Firestore aylık özellik kullanım sayaçları kullanıcıya bağlıdır. Firebase Analytics olaylarına ayrıca hesap kimliği eklenmez. |
| Kullanım Verileri → Reklam Verileri | Hayır | — | — | — | Reklam yok, reklam izinleri reddedilmiş (`setConsent`), IDFA toplanmıyor |
| Tanılama → **Çökme Verileri** | Evet | Hayır | Hayır | Uygulama İşlevselliği | Firebase Crashlytics: çökme raporları, yığın izleri, cihaz modeli/iOS sürümü, sabit olay adlarından oluşan iz kayıtları, yalnızca alan+kod içeren hata kayıtları. Kullanıcı kimliği atanmıyor. Kullanıcı Profil'den kapatabilir. |
| Tanılama → **Performans Verileri** | Evet | Hayır | Hayır | Uygulama İşlevselliği, Analiz | Firebase Analytics/Crashlytics oturum süresi, uygulama açılışı gibi teknik ölçümler toplar |
| Tanılama → Diğer Tanılama Verileri | Hayır | — | — | — | — |
| Kullanıcı İçeriği → **Ses Verileri** | Hayır | — | — | — | Sesle ekleme Apple'ın Speech çerçevesini kullanıyor (`SpeechTranscriber.swift`): destekleyen cihazlarda `requiresOnDeviceRecognition = true`, değilse ses Apple'ın sunucularında Apple'ın koşullarıyla işlenir. Ses ne bize ne de bizim adımıza çalışan bir işleyiciye (Google) gider, uygulama kaydı saklamaz; ortaya çıkan metin cihazda ayrıştırılır. Apple'ın platform hizmeti olarak işlemesi geliştiricinin "toplama"sı sayılmaz. |
| Tarama Geçmişi (Browsing History) | Hayır | — | — | — | Bağlantıdan tarif içe aktarma sayfayı doğrudan cihazdan o siteye istekle indirir (`RecipePageFetcher`, çerezsiz, genel tarayıcı User-Agent'ı); URL bize gönderilmez. Yalnızca AI yedeği devreye girerse URL ve sayfa metni Gemini'ye gider (yukarıdaki "Diğer Kullanıcı İçeriği"). Kullanıcının bilinçli olarak yapıştırdığı tek bir tarif bağlantısı, Apple'ın "uygulama dışındaki web içeriğini görüntüleme geçmişi" tanımına girmez. |
| Finansal Bilgi, Hassas Bilgi, Arama Geçmişi, Oyun İçeriği | Hayır | — | — | — | — |

Fotoğraf ve sohbet verilerinin kişiye bağlanabilirliğini, saklama koşullarını ve etkin Google AI hizmet katmanını gönderimden önce doğrula. Bir kullanıcı kimliğinin istem metninde yer almaması tek başına bağlantı kurulamayacağını göstermez.

Not (cihaz içi özellikler, 8 Aralık 2026): Widget'lar ve kilit ekranı Canlı Etkinliği verileri App Group (`group.com.neyesem.app`) ortak alanında yalnızca cihazda tutulur; Canlı Etkinlik push olmadan (`pushType: nil`) yerelde güncellenir. Hatırlatmalar, etkileşim bildirimleri ve pişirme zamanlayıcıları yerel bildirimdir. Değerlendirme isteği Apple'ın `requestReview` sistem penceresidir. Bunların hiçbiri etikette ek veri türü gerektirmez. Apple Watch uygulaması şu an iOS uygulamasına gömülü değil (`project.yml`), etikette ve mağaza metninde yer almıyor.

### Ek: `PrivacyInfo.xcprivacy`

Build 130 ile paketlenen manifestte alışveriş geçmişi ve yaklaşık konum yer almıyor. Ürün etkileşimi yalnızca analiz ve kullanıcıya bağlı değil olarak işaretlenmiş. Güncel öneri yukarıdaki tablodadır. Apple ve Firebase tanımlarına göre kontrol edilmeden App Store Connect beyanı olarak kullanma. Aşağıdaki XML tarihsel bir örnektir.

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>NSPrivacyTracking</key><false/>
  <key>NSPrivacyTrackingDomains</key><array/>
  <key>NSPrivacyAccessedAPITypes</key>
  <array>
    <dict>
      <key>NSPrivacyAccessedAPIType</key><string>NSPrivacyAccessedAPICategoryUserDefaults</string>
      <key>NSPrivacyAccessedAPITypeReasons</key><array><string>CA92.1</string></array>
    </dict>
  </array>
  <key>NSPrivacyCollectedDataTypes</key>
  <array>
    <!-- Her biri: Linked true/false, Tracking false, Purposes = NSPrivacyCollectedDataTypePurposeAppFunctionality -->
    <!-- NSPrivacyCollectedDataTypeName (linked) -->
    <!-- NSPrivacyCollectedDataTypeEmailAddress (linked) -->
    <!-- NSPrivacyCollectedDataTypeHealth (linked) -->
    <!-- NSPrivacyCollectedDataTypePhotosorVideos (not linked) -->
    <!-- NSPrivacyCollectedDataTypeOtherUserContent (linked) -->
    <!-- NSPrivacyCollectedDataTypeUserID (linked) -->
    <!-- NSPrivacyCollectedDataTypeDeviceID (not linked) -->
  </array>
</dict>
</plist>
```

---

## Doğrulama

`python verify_listing.py docs/app-store/listing-tr.md` ile (betik aşağıda; virgülden sonra boşluk ve ad tekrarını da kontrol eder) her `field` bloğu ölçüldü (son ölçüm: 8 Aralık 2026):

```
name           9 / 30    OK
subtitle      30 / 30    OK
promo        145 / 170   OK
keywords      92 / 100   OK  (99 bytes UTF-8)
description 3854 / 4000  OK
whatsnew     302 / 4000  OK
```

```python
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
for name, mx, body in re.findall(r"<!-- field:(\w+) max:(\d+) -->\n(.*?)\n<!-- /field -->", s, re.S):
    n = len(body)
    extra = ""
    if name == "keywords":
        parts = body.split(",")
        assert all(p == p.strip() and p for p in parts), "spaces/empty keyword"
        assert not {"ne", "yesem", "ne yesem"} & {p.lower() for p in parts}
        extra = f"  ({len(body.encode('utf-8'))} bytes UTF-8)"
    print(f"{name:<11} {n:>4} / {mx:<5} {'OK' if n <= int(mx) else 'TOO LONG'}{extra}")
```
