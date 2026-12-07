# Ne Yesem? Gizlilik Politikası ve KVKK Aydınlatma Metni

**Yürürlük ve son güncelleme tarihi:** 8 Aralık 2026

Bu metin, **Ne Yesem?** iOS uygulamasını ("Uygulama") kullandığında kişisel verilerinin nasıl işlendiğini anlatır. 6698 sayılı Kişisel Verilerin Korunması Kanunu ("KVKK") kapsamında aydınlatma metni olarak da hazırlanmıştır.

## 1. Veri sorumlusu

- **Veri sorumlusu:** [Geliştirici adı]
- **İletişim:** [iletişim e-postası]

Bu politikayla veya kişisel verilerinle ilgili tüm soru ve taleplerin için bu adrese yazabilirsin.

## 2. Kısaca

- Uygulamayı **hesap açmadan** kullanabilirsin. Bu durumda dolabın, alışveriş listen, kayıtlı tariflerin ve tercihlerin **yalnızca cihazında** saklanır.
- **Apple ile giriş** yaparsan bu veriler, cihazlar arasında eşitlenmesi için Google Firebase üzerinde saklanır.
- **Fotoğrafla Tara** ve **AI Şef** özellikleri, istek içeriğini (fotoğraflar veya malzeme ve tercih bilgileri) işlenmesi için Google'ın Gemini yapay zeka modeline gönderir. Bu özellikler için giriş yapmış olman gerekir.
- Reklam göstermiyoruz, seni uygulamalar ve siteler arasında **izlemiyoruz** (tracking), reklam SDK'sı kullanmıyoruz, verilerini satmıyoruz. Uygulamayı iyileştirmek için kimliğinle ilişkilendirilmeyen çökme raporları ve kullanım istatistikleri topluyoruz; bunu **Profil → "Anonim kullanım verileri ve çökme raporları"** ayarından kapatabilirsin.
- Hesabını ve buluttaki verilerini uygulamanın içinden **Profil → Hesabı sil** ile kalıcı olarak silebilirsin.

## 3. Hangi verileri işliyoruz?

### 3.1. Hesap açmadan kullanım (yalnızca cihazda)

| Veri | Nerede | Açıklama |
|---|---|---|
| Dolap (envanter) ürünleri, alışveriş listesi, kayıtlı tarifler | Cihazın (uygulama klasöründe, iOS dosya korumasıyla şifreli) | Sen girersin veya tarama sonucunu onaylarsın. |
| Alerjilerin, sevmediğin malzemeler, varsayılan porsiyon, favori tarifler | Cihazın | Tarif önerilerini kişiselleştirmek ve alerjen içeren tarifleri gizlemek için. |
| Hatırlatma ayarları, aylık ücretsiz AI kullanım sayacı | Cihazın | Yalnızca sayılar ve ayarlar; kimliğinle ilişkili değildir. |

Bu veriler bize veya üçüncü kişilere gönderilmez.

### 3.2. Apple ile giriş yaptığında

| Veri kategorisi | İçerik | Kaynak |
|---|---|---|
| Kimlik ve iletişim | Apple'ın paylaştığı ad-soyad (paylaşırsan) ve e-posta adresi (Apple'ın "E-postamı Gizle" seçeneğiyle oluşturulan yönlendirme adresi olabilir), Firebase kullanıcı kimliği (UID) | Apple ile giriş, Firebase Authentication |
| Mutfak verileri | Dolap ürünleri (ad, miktar, birim, kategori, marka, ekleniş şekli, tarih), alışveriş listesi, kayıtlı tarifler | Senin girişlerin |
| Tercihler | Alerjiler, sevmediğin malzemeler, varsayılan porsiyon, favori tarif listesi | Senin girişlerin |
| Ev (ortak mutfak) bilgileri | Ev adı, evdekilere görünen adın (girersen), rolün (sahip/üye), katılma tarihi, davet kodu ve geçerlilik süresi | "Evim" özelliğini kullanırsan |
| Teknik ve güvenlik verileri | Uygulama bütünlüğü doğrulama belirteçleri (Apple App Attest / DeviceCheck üzerinden Firebase App Check), Firebase kurulum kimliği, bağlantı sırasında altyapı sağlayıcılarınca işlenen IP adresi ve benzeri teknik veriler | Cihaz ve altyapı hizmetleri |

> **Alerji bilgisi hakkında:** Alerjilerin, KVKK md. 6 kapsamında **özel nitelikli (sağlık) kişisel veri** sayılabilir. Bu bilgiyi girmek tamamen isteğe bağlıdır; yalnızca alerjen içeren tarifleri gizlemek ve AI Şef'in bu malzemeleri kullanmamasını sağlamak için işlenir.

### 3.3. AI özelliklerini kullandığında

- **Fotoğrafla Tara:** Seçtiğin veya çektiğin en fazla 5 fotoğraf, cihazında küçültülüp (uzun kenar en fazla 1600 piksel, JPEG) Google Gemini modeline gönderilir. Model fotoğraflardaki gıda ürünlerini listeler; sonuçları sen onaylamadan dolabına hiçbir şey eklenmez. **Fotoğrafları biz kendi sunucularımızda saklamayız** ve fotoğraflar Firestore'a yüklenmez.
- **AI Şef:** Dolabındaki malzeme adları (en fazla 60), alerjilerin, sevmediğin malzemeler, beslenme tercihlerin, süre ve porsiyon seçimin ve yazdığın isteğe bağlı not Gemini modeline gönderilir. **Adın, e-postan veya kullanıcı kimliğin isteğin metnine eklenmez.**
- Lütfen taramak için çektiğin fotoğraflarda yüz, adres, kart bilgisi gibi gıda dışı kişisel bilgiler bulunmamasına dikkat et (ör. fişleri tararken).

### 3.4. Bildirimler

Hatırlatmalar (ör. "Bunları bitirelim", akşam yemeği, alışveriş listesi) **cihazında yerel bildirim** olarak hazırlanır. Bildirim içerikleri bir sunucuya gönderilmez; uzaktan anlık bildirim (push) kullanmıyoruz. Bildirimler yalnızca sen bir hatırlatmayı açtığında ve izin verdiğinde gelir.

### 3.5. Abonelik ve ödemeler

Premium abonelik satın alımları tamamen **Apple (App Store)** üzerinden yapılır. Ödeme bilgilerini görmeyiz ve saklamayız. Uygulama yalnızca abonelik durumunu Apple'ın StoreKit altyapısı ile cihazında doğrular; satın alma bilgisini kendi sunucularımıza göndermez.

### 3.6. Çökme raporları ve kullanım istatistikleri

Uygulamayı düzeltmek ve geliştirmek için **Firebase Crashlytics** (çökme raporları) ve **Google Analytics for Firebase** (kullanım istatistikleri) kullanıyoruz:

- **Çökme raporları:** Uygulama çöktüğünde veya bir hata oluştuğunda yığın izi, cihaz modeli, iOS ve uygulama sürümü, çökmeden önceki son birkaç sabit olay adı ve hatanın yalnızca türü ile kodu gönderilir.
- **Kullanım istatistikleri:** Hangi özelliklerin ne sıklıkla kullanıldığı (ör. bir tarifin açılması, taramanın başlaması, AI Şef isteği, abonelik ekranının gösterilmesi), adet bilgileri, tarif kimlikleri ve kısa hata kodları; ayrıca oturum süresi gibi teknik ölçümler ve Firebase'in rastgele uygulama örneği kimliği.
- Bu verilere **adını, e-postanı, kullanıcı kimliğini, notlarını, malzeme listeni veya fotoğraflarını eklemeyiz**. Reklam kimliği (IDFA) toplanmaz, reklam amaçlı izinler kapalıdır ve veriler izleme (tracking) için kullanılmaz.
- Bunu istediğin zaman **Profil → "Anonim kullanım verileri ve çökme raporları"** ayarından kapatabilirsin. Kapattığında kullanım istatistikleri hemen durur; çökme raporları en geç uygulamanın bir sonraki açılışında durur ve gönderilmemiş raporlar silinir.

### 3.7. İşlemediğimiz veriler

Konum, rehber, sağlık uygulaması verileri, reklam kimliği (IDFA), tarama geçmişi gibi verileri toplamıyoruz. Kamera yalnızca sen tarama için fotoğraf çektiğinde kullanılır; fotoğraf kitaplığına yalnızca sistem seçicisiyle senin seçtiğin fotoğraflar için erişilir.

## 4. İşleme amaçları ve hukuki sebepler (KVKK md. 4, 5 ve 6)

| Amaç | İlgili veriler | Hukuki sebep |
|---|---|---|
| Hesap oluşturma, giriş ve hesabın güvenliği | Kimlik ve iletişim, UID, teknik veriler | Sözleşmenin kurulması/ifası (md. 5/2-c); meşru menfaat (md. 5/2-f) |
| Mutfak verilerinin bulutta yedeklenmesi ve cihazlar arası eşitlenmesi | Mutfak verileri, tercihler | Sözleşmenin ifası (md. 5/2-c) |
| Ev (ortak mutfak) paylaşımı | Ev bilgileri, görünen ad, ortak mutfak verileri | Sözleşmenin ifası (md. 5/2-c) |
| Tarif önerilerinde alerjen içeren tariflerin gizlenmesi ve AI Şef'e iletilmesi | Alerjiler | Açık rıza (md. 6/2); bilgiyi girmek isteğe bağlıdır ve istediğin zaman silebilirsin |
| Fotoğraftan ürün tanıma ve AI tarif üretimi | Fotoğraflar, malzeme ve tercih bilgileri, not | Sözleşmenin ifası (md. 5/2-c); alerjiler için açık rıza |
| Kötüye kullanımın ve yetkisiz erişimin önlenmesi (App Check, kullanım sınırları) | Teknik ve güvenlik verileri | Meşru menfaat (md. 5/2-f) |
| Hataların giderilmesi ve uygulamanın iyileştirilmesi (çökme raporları, kullanım istatistikleri) | Çökme ve tanılama verileri, kullanım istatistikleri, uygulama örneği kimliği | Meşru menfaat (md. 5/2-f); istediğin zaman Profil → "Anonim kullanım verileri ve çökme raporları" ayarından kapatabilirsin |
| Hukuki yükümlülüklerin yerine getirilmesi ve taleplerin yanıtlanması | İlgili veriler | Hukuki yükümlülük (md. 5/2-ç); hakkın tesisi, kullanılması veya korunması (md. 5/2-e) |

Verilerin, uygulama içi formlar, Apple ile giriş ve cihazın aracılığıyla **otomatik yollarla** toplanır.

## 5. Verilerin aktarıldığı taraflar ve yurt dışına aktarım

Verilerini satmıyor, reklam veya pazarlama amacıyla kimseyle paylaşmıyoruz. Yalnızca hizmeti sunmak için aşağıdaki hizmet sağlayıcılarla (veri işleyenlerle) paylaşılır:

| Sağlayıcı | Hizmet | Aktarılan veriler |
|---|---|---|
| **Google LLC / Google Cloud (Firebase)** | Firebase Authentication (giriş), Cloud Firestore (bulut veritabanı), Firebase App Check (uygulama doğrulama), Firebase Remote Config (yapılandırma), Firebase Crashlytics (çökme raporları), Google Analytics for Firebase (kullanım istatistikleri) | Hesap bilgileri, mutfak verileri, tercihler, ev bilgileri, teknik veriler, çökme raporları ve kullanım istatistikleri |
| **Google (Firebase AI Logic, Gemini Developer API)** | Fotoğraftan ürün tanıma ve AI Şef tarif üretimi | Tarama fotoğrafları; malzeme, alerji, tercih bilgileri ve not |
| **Apple Inc.** | Apple ile giriş, App Store abonelikleri, App Attest/DeviceCheck | Apple'ın kendi hizmetleri kapsamında işlediği veriler (Apple'ın gizlilik politikasına tabidir) |
| **Ev (ortak mutfak) üyeleri** | Ortak mutfak | Bir eve katılırsan, o evin ortak dolabı, alışveriş listesi ve kayıtlı tarifleri ile görünen adın, rolün ve katılma tarihin evdeki diğer üyelerce görülür. Alerjilerin ve kişisel tercihlerin **paylaşılmaz**. |

**Yurt dışına aktarım (KVKK md. 9):** Google ve Apple'ın sunucuları Türkiye dışında (ör. ABD ve Avrupa Birliği ülkelerinde) bulunabilir. Bu nedenle yukarıdaki veriler yurt dışına aktarılır. Aktarım, KVKK md. 9'da öngörülen güvencelere (Kişisel Verileri Koruma Kurumu'na bildirilen standart sözleşmeler veya bunun mümkün olmadığı hâllerde açık rızan) dayanılarak yapılır. [Geliştirici: kullanılan aktarım mekanizmasını ve Firestore veritabanı bölgesini burada belirt.]

**Google'ın AI hizmetine ilişkin not:** Gemini isteklerinin Google tarafından nasıl işlendiği ve saklandığı Google'ın Gemini API ve Firebase koşullarına tabidir. Ücretsiz kullanım katmanında Google, gönderilen içerikleri ve yanıtları hizmetlerini geliştirmek için kullanabilir ve bu içerikler insan incelemesine tabi tutulabilir. Bu yüzden tarama fotoğraflarında ve notlarında gizli veya hassas bilgi paylaşmamanı öneririz. [Geliştirici: ücretli katmana geçilirse bu paragrafı güncelle.]

## 6. Saklama süreleri

| Veri | Saklama süresi |
|---|---|
| Cihazdaki veriler | Sen silene, uygulamayı kaldırana veya hesabını silene kadar. Senkron açıkken çıkış yaptığında bu cihazdaki kopya silinir (verilerin hesabında kalır). |
| Hesap ve buluttaki kişisel veriler | Hesabın açık olduğu sürece. Hesabı sildiğinde kalıcı olarak silinir. |
| Ev (ortak mutfak) verileri | Ev var olduğu sürece. Evden çıktığında üyelik kaydın silinir; ortak mutfağa eklediğin ürünler ev için kalmaya devam eder. Tek kalan ev sahibi evden çıktığında ev ve tüm ortak verileri silinir. |
| Davet kodları | En fazla 8 gün geçerlidir; kod yenilendiğinde veya ev silindiğinde silinir. |
| AI istekleri | Biz saklamayız. Google'ın kendi koşullarındaki süreler geçerlidir. |
| Çökme raporları ve kullanım istatistikleri | Crashlytics çökme raporları 90 gün; Analytics olay verileri Google Analytics'te ayarlanan süre boyunca (en fazla 14 ay). |
| Altyapı sağlayıcılarının güvenlik ve sistem kayıtları | İlgili sağlayıcının politikalarındaki süreler boyunca. |

## 7. Hesabını ve verilerini silme

Uygulamada **Profil → Hesap → Hesabı sil** adımlarını izle. Güvenlik için Apple ile kimliğini yeniden doğrularsın. Ardından:

1. Buluttaki kişisel dolabın, alışveriş listen, kayıtlı tariflerin, alerji ve tercihlerin silinir.
2. Bir evin üyesiysen evden çıkarılırsın; evin tek sahibiysen ev ve ortak verileri silinir. (Evde başka üyeler varken ev sahibi hesabını silemez; önce diğer üyeleri evden çıkarmalıdır.)
3. Apple ile giriş yetkisi iptal edilir ve Firebase hesabın silinir.
4. Bu cihazdaki kopya da silinir.

Hesap açmadan kullanıyorsan, verilerini uygulama içinde tek tek silebilir veya uygulamayı kaldırarak tamamen silebilirsin. Silme işlemiyle ilgili bir sorun yaşarsan [iletişim e-postası] adresine yazabilirsin.

## 8. Güvenlik

- Veriler aktarım sırasında şifrelenir (TLS). Cihazdaki dosya iOS'un tam dosya korumasıyla saklanır.
- Firestore güvenlik kurallarıyla her kullanıcı yalnızca kendi verisine, ev üyeleri yalnızca kendi evlerinin ortak verisine erişebilir.
- Firebase App Check, AI hizmetinin yalnızca orijinal uygulama tarafından çağrılmasını sağlar.

Hiçbir sistem %100 güvenli değildir; ancak verilerini korumak için makul teknik ve idari tedbirleri alırız.

## 9. KVKK md. 11 kapsamındaki hakların

Veri sorumlusuna başvurarak şu haklara sahipsin:

- a) Kişisel verilerinin işlenip işlenmediğini öğrenme,
- b) İşlenmişse buna ilişkin bilgi talep etme,
- c) İşlenme amacını ve amacına uygun kullanılıp kullanılmadığını öğrenme,
- ç) Yurt içinde veya yurt dışında aktarıldığı üçüncü kişileri bilme,
- d) Eksik veya yanlış işlenmişse düzeltilmesini isteme,
- e) KVKK md. 7'deki şartlar çerçevesinde silinmesini veya yok edilmesini isteme,
- f) (d) ve (e) kapsamındaki işlemlerin, verilerin aktarıldığı üçüncü kişilere bildirilmesini isteme,
- g) Münhasıran otomatik sistemlerle analiz edilmesi suretiyle aleyhine bir sonucun ortaya çıkmasına itiraz etme,
- ğ) Kanuna aykırı işleme sebebiyle zarara uğraman hâlinde zararın giderilmesini talep etme.

Taleplerini [iletişim e-postası] adresine, kimliğini doğrulamamıza yetecek bilgilerle iletebilirsin. Talepler, niteliğine göre en geç **30 gün** içinde ücretsiz olarak sonuçlandırılır (Veri Sorumlusuna Başvuru Usul ve Esasları Hakkında Tebliğ). Başvurun reddedilirse veya yanıtı yetersiz bulursan Kişisel Verileri Koruma Kurulu'na şikâyette bulunabilirsin.

Açık rızana dayanan işlemler için (ör. alerji bilgisi) rızanı istediğin zaman, ilgili bilgiyi uygulamadan silerek geri alabilirsin.

## 10. Çocuklar

Uygulama genel kitleye yöneliktir ve bilerek **13 yaşından küçük** çocuklardan kişisel veri toplamaz. 18 yaşından küçüksen, hesap açmadan veya AI özelliklerini kullanmadan önce ebeveyninin ya da yasal temsilcinin iznini almalısın. Bir çocuğun bize izinsiz kişisel veri verdiğini düşünüyorsan [iletişim e-postası] adresinden bize ulaş; ilgili verileri sileriz.

## 11. Değişiklikler

Bu politikayı uygulamadaki veya mevzuattaki değişikliklere göre güncelleyebiliriz. Güncel metin her zaman bu sayfada yayımlanır ve en üstteki tarih değişir. Önemli değişiklikleri uygulama içinden de duyururuz.

## 12. İletişim

[Geliştirici adı]
E-posta: [iletişim e-postası]

---

# Ne Yesem? Privacy Policy

**Effective date and last updated:** December 8, 2026

This policy explains how personal data is processed when you use the **Ne Yesem?** iOS app (the "App"). It also serves as the information notice under Turkey's Personal Data Protection Law No. 6698 ("KVKK").

## 1. Data controller

- **Data controller:** [Geliştirici adı]
- **Contact:** [iletişim e-postası]

## 2. Summary

- You can use the App **without an account**. In that case your pantry, shopping list, saved recipes and preferences are stored **only on your device**.
- If you **Sign in with Apple**, this data is stored on Google Firebase so it can sync across your devices.
- **Photo Scan** and **AI Chef** send the request content (photos, or ingredient and preference information) to Google's Gemini AI model for processing. These features require you to be signed in.
- We show no ads, do **not track** you across apps or websites, use no advertising SDKs, and do not sell your data. To improve the App we collect crash reports and usage statistics that are not linked to your identity; you can turn this off in **Profile → "Anonymous usage data and crash reports"**.
- You can permanently delete your account and cloud data in the App under **Profile → Delete Account** ("Hesabı sil").

## 3. What data we process

### 3.1. Without an account (on device only)

| Data | Where | Notes |
|---|---|---|
| Pantry items, shopping list, saved recipes | Your device (app container, encrypted with iOS file protection) | Entered by you or confirmed from a scan. |
| Allergies, disliked ingredients, default servings, favorite recipes | Your device | Used to personalize suggestions and hide recipes with your allergens. |
| Reminder settings, monthly free AI usage counter | Your device | Settings and counts only; not tied to your identity. |

This data is not sent to us or to third parties.

### 3.2. When you Sign in with Apple

| Category | Content | Source |
|---|---|---|
| Identity and contact | Name (if you share it with Apple's sign-in) and email address (may be an Apple "Hide My Email" relay address), Firebase user ID (UID) | Sign in with Apple, Firebase Authentication |
| Kitchen data | Pantry items (name, quantity, unit, category, brand, how it was added, timestamps), shopping list, saved recipes | Your input |
| Preferences | Allergies, disliked ingredients, default servings, favorite recipes | Your input |
| Household (shared kitchen) | Household name, the display name you choose to show to members, your role (owner/member), join date, invite code and its expiry | If you use the "Evim" (My Home) feature |
| Technical and security data | App integrity tokens (Firebase App Check via Apple App Attest / DeviceCheck), Firebase installation ID, IP address and similar technical data processed by infrastructure providers when you connect | Device and infrastructure services |

> **About allergies:** Allergy information may qualify as **special category (health) data** under KVKK Art. 6. Entering it is entirely optional; it is processed only to hide recipes containing your allergens and to stop AI Chef from using them.

### 3.3. When you use AI features

- **Photo Scan:** Up to 5 photos you take or pick are downscaled on your device (long edge max 1600 px, JPEG) and sent to Google's Gemini model, which lists the food products it sees. Nothing is added to your pantry until you confirm the results. **We do not store the photos on our own servers** and photos are not uploaded to Firestore.
- **AI Chef:** Your pantry ingredient names (up to 60), allergies, disliked ingredients, dietary preferences, time and servings choices and your optional note are sent to the Gemini model. **Your name, email or user ID are not included in the request text.**
- Please avoid capturing non-food personal information in scan photos (faces, addresses, card details, e.g. on receipts).

### 3.4. Notifications

Reminders are created as **local notifications on your device**. Their content is not sent to any server; we do not use remote push notifications. You only get reminders you switch on and allow.

### 3.5. Subscriptions and payments

Premium subscriptions are purchased entirely through **Apple (App Store)**. We never see or store your payment details. The App verifies your subscription status on device with Apple's StoreKit and does not send purchase information to our servers.

### 3.6. Crash reports and usage statistics

To fix and improve the App we use **Firebase Crashlytics** (crash reports) and **Google Analytics for Firebase** (usage statistics):

- **Crash reports:** When the App crashes or hits an error, we receive the stack trace, device model, iOS and App version, the last few fixed event names before the crash, and only the type and code of the error.
- **Usage statistics:** Which features are used and how often (e.g. opening a recipe, starting a scan, requesting AI Chef, showing the subscription screen), counts, recipe IDs and short error codes, plus technical measurements such as session length and Firebase's random app instance ID.
- We **never add your name, email, user ID, notes, ingredient list or photos** to this data. The advertising identifier (IDFA) is not collected, advertising consents are denied and the data is not used for tracking.
- You can turn this off at any time in **Profile → "Anonymous usage data and crash reports"**. Usage statistics stop immediately; crash reporting stops at the latest on the next launch and unsent reports are deleted.

### 3.7. Data we do not collect

We do not collect location, contacts, Health app data, the advertising identifier (IDFA) or browsing history. The camera is used only when you take a photo to scan; photo library access is limited to the photos you choose in the system picker.

## 4. Purposes and legal bases (KVKK Arts. 4, 5 and 6)

| Purpose | Data | Legal basis |
|---|---|---|
| Account creation, sign-in and account security | Identity and contact, UID, technical data | Performance of a contract (Art. 5/2-c); legitimate interest (Art. 5/2-f) |
| Cloud backup and cross-device sync | Kitchen data, preferences | Performance of a contract (Art. 5/2-c) |
| Household (shared kitchen) | Household data, display name, shared kitchen data | Performance of a contract (Art. 5/2-c) |
| Hiding recipes with your allergens and passing them to AI Chef | Allergies | Explicit consent (Art. 6/2); optional and deletable at any time |
| Photo product recognition and AI recipe generation | Photos, ingredient and preference data, note | Performance of a contract (Art. 5/2-c); explicit consent for allergies |
| Abuse prevention (App Check, usage limits) | Technical and security data | Legitimate interest (Art. 5/2-f) |
| Fixing bugs and improving the App (crash reports, usage statistics) | Crash and diagnostic data, usage statistics, app instance ID | Legitimate interest (Art. 5/2-f); you can turn it off at any time in Profile → "Anonymous usage data and crash reports" |
| Legal obligations and handling requests | Relevant data | Legal obligation (Art. 5/2-ç); establishing, exercising or defending rights (Art. 5/2-e) |

Data is collected by **automated means** through in-app forms, Sign in with Apple and your device.

## 5. Recipients and international transfers

We do not sell your data or share it for advertising or marketing. It is shared only with these service providers (processors) to run the service:

| Provider | Service | Data |
|---|---|---|
| **Google LLC / Google Cloud (Firebase)** | Firebase Authentication, Cloud Firestore, Firebase App Check, Firebase Remote Config, Firebase Crashlytics (crash reports), Google Analytics for Firebase (usage statistics) | Account data, kitchen data, preferences, household data, technical data, crash reports and usage statistics |
| **Google (Firebase AI Logic, Gemini Developer API)** | Photo product recognition and AI Chef | Scan photos; ingredient, allergy and preference data and your note |
| **Apple Inc.** | Sign in with Apple, App Store subscriptions, App Attest/DeviceCheck | Data Apple processes under its own services (subject to Apple's privacy policy) |
| **Household members** | Shared kitchen | If you join a household, its shared pantry, shopping list and saved recipes, plus your display name, role and join date, are visible to the other members. Your allergies and personal preferences are **not shared**. |

**International transfers (KVKK Art. 9):** Google's and Apple's servers may be located outside Turkey (e.g. in the United States and the European Union), so the data above is transferred abroad. Transfers rely on the safeguards in KVKK Art. 9 (standard contractual clauses notified to the Turkish Data Protection Authority or, where that is not possible, your explicit consent). [Developer: state the transfer mechanism used and the Firestore database region here.]

**Note on Google's AI service:** How Google processes and retains Gemini requests is governed by Google's Gemini API and Firebase terms. On the free (unpaid) tier, Google may use submitted content and responses to improve its services, and such content may be reviewed by humans. Please do not include confidential or sensitive information in scan photos or notes. [Developer: update this paragraph if you move to a paid tier.]

## 6. Retention

| Data | Retention |
|---|---|
| On-device data | Until you delete it, uninstall the App or delete your account. Signing out while sync is on removes this device's copy (your data stays in your account). |
| Account and personal cloud data | While your account exists; permanently deleted when you delete your account. |
| Household data | While the household exists. When you leave, your membership record is deleted; items you added to the shared kitchen stay with the household. When the last remaining owner leaves, the household and all its shared data are deleted. |
| Invite codes | Valid for at most 8 days; deleted when the code is rotated or the household is deleted. |
| AI requests | Not stored by us; Google's terms apply. |
| Crash reports and usage statistics | Crashlytics crash reports for 90 days; Analytics event data for the retention period set in Google Analytics (at most 14 months). |
| Infrastructure providers' security and system logs | For the periods set out in the respective provider's policies. |

## 7. Deleting your account and data

In the App go to **Profile → Account → Delete Account** ("Profil → Hesap → Hesabı sil"). For security you re-verify with Apple. Then:

1. Your personal cloud pantry, shopping list, saved recipes, allergies and preferences are deleted.
2. If you are a household member you are removed from it; if you are the household's only member and owner, the household and its shared data are deleted. (An owner cannot delete their account while other members are still in the household; they must remove the members first.)
3. Your Sign in with Apple authorization is revoked and your Firebase account is deleted.
4. The copy on this device is deleted as well.

Without an account you can delete items in the App one by one, or uninstall the App to remove everything. If you have any trouble deleting your data, contact [iletişim e-postası].

## 8. Security

- Data is encrypted in transit (TLS). The on-device file uses iOS complete file protection.
- Firestore security rules ensure each user can access only their own data and household members only their household's shared data.
- Firebase App Check ensures only the genuine App can call the AI service.

No system is 100% secure, but we take reasonable technical and organizational measures to protect your data.

## 9. Your rights under KVKK Art. 11

You may apply to the data controller to: (a) learn whether your personal data is processed; (b) request information about it; (c) learn the purpose of processing and whether it is used accordingly; (d) know the third parties in Turkey or abroad to whom it is transferred; (e) request correction of incomplete or inaccurate data; (f) request deletion or destruction under KVKK Art. 7; (g) request that corrections or deletions be notified to third parties to whom the data was transferred; (h) object to a result against you arising exclusively from automated analysis; (i) claim compensation for damages arising from unlawful processing.

Send requests to [iletişim e-postası] with enough information for us to verify your identity. Requests are handled free of charge within **30 days** at the latest. If your request is rejected or you find the answer insufficient, you may lodge a complaint with the Turkish Personal Data Protection Board. You can withdraw consent-based processing (e.g. allergies) at any time by deleting that information in the App.

## 10. Children

The App is intended for a general audience and does not knowingly collect personal data from children **under 13**. If you are under 18, get permission from a parent or legal guardian before creating an account or using the AI features. If you believe a child has given us personal data without permission, contact [iletişim e-postası] and we will delete it.

## 11. Changes

We may update this policy as the App or the law changes. The current version is always published on this page with an updated date at the top. We will also announce significant changes in the App.

## 12. Contact

[Geliştirici adı]
Email: [iletişim e-postası]
