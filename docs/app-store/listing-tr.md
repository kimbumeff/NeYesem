# App Store Connect metadata (Türkçe) — Ne Yesem? 1.0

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

## Tanıtım metni (≤ 170) — 142 karakter

<!-- field:promo max:170 -->
Elindekilerle hangi tarifleri yapabileceğini gör, eksikleri alışveriş listene ekle. Dolabını fotoğrafla tara, AI Şef'e sana özel tarif yazdır.
<!-- /field -->

## Anahtar kelimeler (≤ 100, virgülle, boşluksuz) — 92 karakter / 100 bayt

<!-- field:keywords max:100 -->
tarif,yemek,buzdolabı,kiler,alışveriş,liste,yapay zeka,şef,akşam,israf,menü,malzeme,pişir,AI
<!-- /field -->

Notlar: Uygulama adı ("ne", "yesem") ve alt başlıktaki kelimeler tekrar edilmedi; Apple bunları zaten indeksliyor. App Store Connect'in sınırı karakter bazlıdır; bayt olarak da tam 100'de; bayt bazlı bir uyarı alırsan "AI" çıkarılabilir.

## Açıklama (≤ 4000) — 2.652 karakter

<!-- field:description max:4000 -->
Ne Yesem? mutfağını bilen uygulama. Dolabında ne olduğunu hatırlar, elindekilerle neler pişirebileceğini gösterir, eksikleri alışveriş listene ekler.

"Akşama ne yapsak?" sorusuna dolabını açmadan cevap bul.

DOLABIM
• Evdeki ürünleri miktar ve kategorileriyle tek listede tut.
• Ürünleri elle ekle ya da fotoğrafla tara.
• Bir süredir bekleyen taze ürünleri gör, israfı azalt.

FOTOĞRAFLA TARA
• Dolabının, tezgâhının ya da market fişinin fotoğrafını çek; 5 fotoğrafa kadar.
• Yapay zeka ürünleri tanır, sen kontrol edip onaylarsın. Onaylamadığın hiçbir şey dolabına eklenmez.

NE YESEM?
• Elindeki malzemelerle hemen yapabileceğin tarifleri ve birkaç eksikle yapabileceklerini gör.
• Eksik malzemeleri tek dokunuşla alışveriş listesine at.
• Pişirme modunda adım adım ilerle, zamanlayıcıları kullan.

AI ŞEF
• Süreyi, porsiyonu ve isteğini yaz; AI Şef dolabındakilerle sana özel bir tarif hazırlasın.
• Alerjilerin ve sevmediğin malzemeler dikkate alınır. Alerjenlerini içeren bir tarif çıkarsa sana gösterilmez.

ALIŞVERİŞ LİSTESİ
• Tariflerden gelen eksikler ve kendi eklediklerin tek listede.
• Aldıklarını işaretle, dolabına geçsin.

EVİM: ORTAK MUTFAK
• Bir ev oluştur, davet koduyla evdekileri çağır.
• Dolap, alışveriş listesi ve kayıtlı tarifler herkeste aynı anda güncellenir.
• Alerjilerin ve kişisel tercihlerin sende kalır, paylaşılmaz.

HATIRLATMALAR
• "Bunları bitirelim", akşam yemeği ve alışveriş hatırlatmaları. Sadece açtıkların gelir, hepsi cihazında hazırlanır.

GİZLİLİĞİNE SAYGI
• Hesap açmadan kullanabilirsin; o zaman her şey bu cihazda kalır.
• Apple ile giriş yaparsan verilerin yedeklenir ve cihazların arasında eşitlenir.
• Reklam yok, takip yok.
• Hesabını ve buluttaki verilerini istediğin zaman uygulamanın içinden silebilirsin.

ÜCRETSİZ VE PREMIUM
Ne Yesem? ücretsizdir. Ücretsiz planda her ay 5 fotoğraf tarama ve 5 AI Şef tarifi hakkın var. AI özelliklerini kullanmak için Apple ile giriş yapman ve internet bağlantın olması gerekir.

Premium ile AI fotoğraf tarama ve AI Şef'i ay boyunca dert etmeden kullanırsın (adil kullanım için her biri ayda 200 kullanımla sınırlı). Premium aylık veya yıllık, otomatik yenilenen bir aboneliktir. Ödeme, satın almayı onayladığında Apple hesabından alınır. Abonelik, dönem bitiminden en az 24 saat önce iptal edilmezse aynı süre ve fiyatla otomatik olarak yenilenir. Aboneliğini App Store'daki hesap ayarlarından yönetebilir veya iptal edebilirsin.

Kullanım Koşulları: https://kimbumeff.github.io/NeYesem/kosullar.html
Apple Standart EULA: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Gizlilik Politikası: https://kimbumeff.github.io/NeYesem/gizlilik.html
<!-- /field -->

## Bu sürümdeki yenilikler (1.0) — 163 karakter

Not: İlk sürümde App Store Connect bu alanı göstermeyebilir/istemeyebilir; yine de hazır.

<!-- field:whatsnew max:4000 -->
Ne Yesem? yayında! Dolabını yönet, elindekilerle tarif bul, eksikleri alışveriş listene ekle. Fotoğrafla tara, AI Şef'e tarif yazdır, evdekilerle ortak mutfak kur.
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

**Not (gizlilik etiketi):** Yayınlanan gizlilik politikası Firebase Crashlytics, Google Analytics for Firebase (uygulamadan kapatılabilir) ve e-posta ile girişi kapsar. Bu SDK'lar uygulamaya eklendiğinde aşağıdaki "App Privacy" tablosunda **Tanılama → Çökme Verileri / Performans Verileri** ve **Kullanım Verileri → Ürün Etkileşimi** "Evet, kullanıcıya bağlı değil, izleme yok, amaç: Analiz / Uygulama İşlevselliği" olarak güncellenmeli.

## Kategori

- **Birincil:** Yemek ve İçecek (Food & Drink)
- **İkincil:** Yaşam Tarzı (Lifestyle)

## Fiyat ve uygulama içi satın almalar

- Uygulama: Ücretsiz
- Abonelik grubu: "Ne Yesem Premium"
  - `com.neyesem.premium.monthly` — Premium Aylık (P1M), yerel test fiyatı 49,99 TL
  - `com.neyesem.premium.yearly` — Premium Yıllık (P1Y), yerel test fiyatı 399,99 TL
  - Tanıtım teklifi yok, Aile Paylaşımı kapalı (`NeYesem.storekit`). Gerçek fiyatlar App Store Connect'te belirlenir; uygulama fiyatı her zaman StoreKit'ten okur.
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
| Sağlık veya sağlıklı yaşam konuları | Yok (alerjen filtresi tıbbi tavsiye değildir; uygulama "etiketleri yine de kontrol et" uyarısı gösterir) |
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

(*) Gömülü 27 tarifte alkol yok. AI Şef'in nadiren yemekte şarap gibi bir malzeme önermesi teorik olarak mümkün; yemekte malzeme olarak geçmesi Apple'ın "alkol atfı" kategorisi için genelde yeterli görülmez, ama ihtiyatlı davranmak istersen "Seyrek/Hafif" seçilebilir (sonuç yine düşük yaş grubunda kalır).

## App Privacy ("Gizlilik etiketi") cevapları

Kod incelemesine dayanır (`App/Sources/Cloud/*`, `App/Sources/AI/*`, `App/Sources/Observability/*`, `firebase/firestore.rules`, `project.yml`, `App/Resources/PrivacyInfo.xcprivacy`). Tanımlar: **Toplanıyor mu?** = veri cihazdan çıkıp gerçek zamanlı isteğin ötesinde erişilebilir şekilde saklanıyor mu; **Kullanıcıya bağlı mı?** = hesap/kimlikle ilişkilendiriliyor mu; **İzleme** = üçüncü taraf verisiyle reklam/ölçüm için birleştirme veya veri simsarlarıyla paylaşma.

**Genel cevap:** "Evet, bu uygulamadan veri topluyoruz."
**İzleme (tracking):** Hiçbir veri türü izleme için kullanılmıyor. Reklam SDK'sı ve IDFA/ATT yok. Firebase Analytics reklam kimliği (IDFA) olmadan, reklam izinleri kapalı (`GOOGLE_ANALYTICS_*` = false, AdSupport bağlı değil) ve kullanıcı kimliği atanmadan çalışıyor; Crashlytics'e kullanıcı kimliği verilmiyor. Kullanıcı Profil'deki ayarla ikisini de kapatabiliyor (`AppSettings.analyticsEnabled`).

| Veri türü (App Store Connect) | Toplanıyor mu? | Kullanıcıya bağlı mı? | İzleme? | Amaç | Kaynak / gerekçe |
|---|---|---|---|---|---|
| İletişim Bilgileri → **Ad** | Evet | Evet | Hayır | Uygulama İşlevselliği | Apple ile giriş `fullName` kapsamı istiyor → Firebase Auth `displayName`; ayrıca ev üyeleri için girilen görünen ad (`households/{hid}/members/{uid}.displayName`) |
| İletişim Bilgileri → **E-posta Adresi** | Evet | Evet | Hayır | Uygulama İşlevselliği | Apple ile giriş `email` kapsamı → Firebase Auth (gizli yönlendirme adresi olabilir) |
| Sağlık ve Fitness → **Sağlık** | Evet (ihtiyatlı) | Evet | Hayır | Uygulama İşlevselliği | Alerjiler `users/{uid}/settings/preferences.allergies` içinde saklanıyor. Apple'ın "Sağlık" tanımı tıbbi bilgileri kapsıyor; gıda alerjisi buna girebilir. Bildirmek, bildirmemekten daha güvenli. |
| Kullanıcı İçeriği → **Fotoğraflar veya Videolar** | Evet (ihtiyatlı) | Hayır (bkz. not) | Hayır | Uygulama İşlevselliği | Tarama fotoğrafları Gemini'ye gönderiliyor. Uygulama saklamıyor, ama Gemini ücretsiz katman koşullarında Google içeriği saklayıp hizmet geliştirmede kullanabildiği için "yalnızca gerçek zamanlı işleme" istisnasına güvenmek riskli. |
| Kullanıcı İçeriği → **Diğer Kullanıcı İçeriği** | Evet | Evet | Hayır | Uygulama İşlevselliği | Dolap, alışveriş listesi, kayıtlı tarifler, sevmediğin malzemeler, favoriler, ev adı (Firestore); AI Şef notu ve malzeme listesi (Gemini) |
| Tanımlayıcılar → **Kullanıcı Kimliği** | Evet | Evet | Hayır | Uygulama İşlevselliği | Firebase UID (Firestore yolları, ev üyeliği) |
| Tanımlayıcılar → **Cihaz Kimliği** | Evet | Hayır | Hayır | Uygulama İşlevselliği, Analiz | Firebase Remote Config/Crashlytics, Firebase Installations kimliği (FID) kullanır; Firebase Analytics uygulama örneği kimliği (app instance ID) üretir; App Check, App Attest/DeviceCheck belirteçleri gönderir. IDFA yok. |
| Satın Almalar → Satın Alma Geçmişi | Hayır | — | — | — | StoreKit 2 cihazda doğruluyor; geliştirici sunucusuna gönderilmiyor (Apple'ın IAP için topladığı veri bildirilmez) |
| Konum (Kesin/Yaklaşık) | Hayır | — | — | — | — |
| Kişiler | Hayır | — | — | — | Davet kodu sistem paylaşım sayfasıyla gönderiliyor, kişi listesi okunmuyor |
| Kullanım Verileri → **Ürün Etkileşimi** | Evet | Hayır | Hayır | Analiz | Firebase Analytics: ekran/özellik kullanımı olayları (ör. tarif açıldı, tarama başladı, AI Şef istendi; yalnızca sayılar, tarif kimliği, kısa kaynak/hata kodları — ad, e-posta, not veya malzeme metni yok). Kullanıcı Profil'den kapatabilir. |
| Kullanım Verileri → Reklam Verileri | Hayır | — | — | — | Reklam yok, reklam izinleri reddedilmiş (`setConsent`), IDFA toplanmıyor |
| Tanılama → **Çökme Verileri** | Evet | Hayır | Hayır | Uygulama İşlevselliği | Firebase Crashlytics: çökme raporları, yığın izleri, cihaz modeli/iOS sürümü, sabit olay adlarından oluşan iz kayıtları, yalnızca alan+kod içeren hata kayıtları. Kullanıcı kimliği atanmıyor. Kullanıcı Profil'den kapatabilir. |
| Tanılama → **Performans Verileri** | Evet | Hayır | Hayır | Uygulama İşlevselliği, Analiz | Firebase Analytics/Crashlytics oturum süresi, uygulama açılışı gibi teknik ölçümler toplar |
| Tanılama → Diğer Tanılama Verileri | Hayır | — | — | — | — |
| Finansal Bilgi, Hassas Bilgi, Tarama/Arama Geçmişi, Ses, Oyun İçeriği | Hayır | — | — | — | — |

Not (Fotoğraflar, "bağlı mı?"): Firebase AI Logic istekleri App Check belirteciyle ve oturum açıkken Firebase Auth kimlik belirteciyle gönderilir; istek metnine ad/e-posta/UID eklenmez. Daha ihtiyatlı olmak istersen "Kullanıcıya bağlı: Evet" seç — bu, etiketi kötüleştirmez ama ret riskini sıfırlar.

### Ek: `PrivacyInfo.xcprivacy`

Uygulamanın gizlilik bildirimi artık `App/Resources/PrivacyInfo.xcprivacy` içinde (asıl kaynak o dosya). Yukarıdaki tabloya ek olarak Çökme Verileri, Performans Verileri ve Ürün Etkileşimi (bağlı değil, izleme yok) bildiriliyor; Cihaz Kimliği amacına Analiz eklendi. Firebase SDK'ları kendi manifestlerini getiriyor, uygulamanın kendi manifestinde yalnızca uygulamanın kendi `UserDefaults` kullanımı var. Aşağıdaki ilk sürüm taslağı tarihçe için duruyor:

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

`python verify_listing.py docs/app-store/listing-tr.md` ile (betik aşağıda; virgülden sonra boşluk ve ad tekrarını da kontrol eder) her `field` bloğu ölçüldü:

```
name           9 / 30    OK
subtitle      30 / 30    OK
promo        142 / 170   OK
keywords      92 / 100   OK  (100 bytes UTF-8)
description 2652 / 4000  OK
whatsnew     163 / 4000  OK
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
