# App Store Connect: Premium abonelikleri

Bu belge, Paid Applications Agreement (Ücretli Uygulamalar sözleşmesi), vergi ve banka bilgileri
aktif olduktan sonra App Store Connect'e girilecek abonelik kurulumunu birebir anlatır.
Ürün kimlikleri koddaki `PremiumConfig` (`App/Sources/Features/Premium/SubscriptionStore.swift`)
ve yerel test dosyası `App/NeYesem.storekit` ile **aynı olmalı**; aksi hâlde paywall
"Premium çok yakında" kartını gösterir.

## 1. Abonelik grubu

App Store Connect → Uygulamalar → Ne Yesem? → **Monetization → Subscriptions** → *Subscription Groups* → **+**

| Alan | Değer |
|---|---|
| Reference Name | `Ne Yesem Premium` |

Grup yerelleştirmeleri (*App Store Localization*, grubun içinde):

| Dil | Subscription Group Display Name | App Name Display Options |
|---|---|---|
| Turkish | Ne Yesem Premium | Use App Name |
| English (U.S.) | Ne Yesem Premium | Use App Name |

İki abonelik de **aynı grupta** olmalı. Böylece kullanıcı aynı anda yalnızca birine sahip olur,
aylık ↔ yıllık geçişi Apple yönetir ve ücretsiz deneme hakkı grup başına bir kez kullanılır.

## 2. Abonelikler

Grubun içinde **Create** ile iki abonelik eklenir.

| Alan | Yıllık | Aylık |
|---|---|---|
| Reference Name | `Premium Yearly` | `Premium Monthly` |
| Product ID | `com.neyesem.premium.yearly` | `com.neyesem.premium.monthly` |
| Subscription Duration | 1 Year | 1 Month |
| Family Sharing | Kapalı | Kapalı |
| Level (Subscription Ranking) | 1 (en üst) | 2 |

> Product ID'ler kalıcıdır; bir kez oluşturulduktan sonra silinse bile tekrar kullanılamaz. Yazım hatası yapmamak için yukarıdan kopyalayın.

### Fiyatlar (Subscription Prices)

Taban ülke **ABD (USD)**, Apple diğer ülkeleri otomatik hesaplar; **Türkiye elle** düşük tutulur
(1.0 yayın fiyatı, Aralık 2026):

| Plan | ABD | Türkiye | Almanya/AB | İngiltere | Not |
|---|---|---|---|---|---|
| Yıllık | $79,99 | ₺1.999,99 | €89,99 | £79,99 | 7 gün ücretsiz deneme; "En avantajlı" rozeti, varsayılan seçim |
| Aylık | $9,99 | ₺299,99 | €9,99 | £9,99 | |

Strateji: yüksek başla, satış zayıfsa tanıtım teklifi ya da indirimle düş (fiyat düşürmek mevcut
abonelere bildirim gerektirmez). Sahte "%50 indirim" (hiç satılmamış üst fiyattan) yapılmaz.
En kötü kullanım maliyeti (tüm premium haklar biterse) ≈ $1,38/ay; her pazarda yıllık gelirin altında.

Fiyat seçerken App Store'un sunduğu fiyat basamaklarından en yakını seçilir (ör. 399,99 ve 49,99 ₺
basamakları). Uygulama fiyatı hiçbir zaman koddan yazmaz; her zaman StoreKit'in `displayPrice`
değerini ve yıllık plan için `price / 12` hesabını gösterir, yani burada girilen fiyat otomatik yansır.

### Yerelleştirme (App Store Localization)

Display Name en fazla 30, Description en fazla 45 karakter.

**Yıllık — `com.neyesem.premium.yearly`**

| Dil | Display Name | Description |
|---|---|---|
| Turkish | Premium Yıllık | Tüm AI özellikleri, bir yıl boyunca |
| English (U.S.) | Premium Yearly | All AI features for a full year |

**Aylık — `com.neyesem.premium.monthly`**

| Dil | Display Name | Description |
|---|---|---|
| Turkish | Premium Aylık | Tüm AI özellikleri, aylık |
| English (U.S.) | Premium Monthly | All AI features, billed monthly |

"Tüm AI özellikleri": AI fotoğraf tarama, AI Şef, fiş okuma, tarif içe aktarma, haftalık menü,
Şef'e sor ve tabak analizi (`AIFeature`). Premium'da her biri için aylık adil kullanım sınırı vardır.

## 3. Ücretsiz deneme (yalnızca yıllık)

Yıllık abonelik → **Subscription Prices** → **View all Subscription Pricing** → *Introductory Offers* → **Set Up Introductory Offer**

| Alan | Değer |
|---|---|
| Countries or Regions | Tümü |
| Start Date | Bugün |
| End Date | No End Date |
| Type | **Free** |
| Duration | **1 Week** (7 gün) |

- Aylık planda tanıtım teklifi **yok**.
- Uygunluk Apple tarafından grup başına hesaplanır: grupta daha önce abonelik veya deneme kullanan
  Apple ID'ye deneme gösterilmez. Uygulama bunu `Product.SubscriptionInfo.isEligibleForIntroOffer`
  ile kontrol eder; uygun değilse düğme "Premium'a geç · fiyat" olur.
- Uygun kullanıcıda paywall düğmesi **"7 gün ücretsiz dene"** olur ve hemen altında
  *"7 gün ücretsiz, sonra 399,99 ₺ / yıl. Deneme bitmeden en az 24 saat önce iptal etmezsen abonelik
  başlar ve aynı fiyatla otomatik yenilenir. İstediğin zaman iptal et."* yazar (Guideline 3.1.2:
  deneme süresi, sonraki fiyat, dönem ve otomatik yenileme açıkça görünür).
- Yerel test: `App/NeYesem.storekit` yıllık ürüne aynı 7 günlük ücretsiz denemeyi (`P1W`, `free`)
  içerir. Xcode'da scheme'in StoreKit Configuration'ı bu dosya seçiliyken deneme akışı denenebilir;
  denemeyi sıfırlamak için Xcode → Debug → StoreKit → Manage Transactions'dan işlemleri silin.

## 4. İnceleme bilgileri (Review Information)

Her abonelik için:

- **Screenshot**: paywall'ın satın alma ekranının görüntüsü (iPhone, 6.7" veya 6.9", ör. 1290×2796).
  Fiyatlar, plan kartları, "7 gün ücretsiz dene" düğmesi, otomatik yenileme metni, "Satın alımları
  geri yükle" ve Kullanım Koşulları / Gizlilik Politikası bağlantıları görünmeli. Sandbox hesabıyla
  TestFlight veya StoreKit dosyasıyla simülatörde alınabilir. Paywall'ın iki A/B düzeni var
  (`paywall_variant` = `a` / `b`); hangisi varsayılan yayındaysa onun görüntüsü yeterli.
- **Review Notes** (iki abonelik için aynı metin kullanılabilir):

  > Premium removes the monthly free limits of the AI features (photo scan, AI Chef, receipt scan,
  > recipe import, weekly meal plan, chef chat, dish analysis); a fair-use monthly cap applies.
  > The yearly plan has a 7-day free trial for eligible users. The paywall opens from
  > Profile > Premium > "Premium'a geç" or when a free limit is reached. It shows price, period,
  > trial terms, auto-renewal terms, Restore Purchases ("Satın alımları geri yükle"), Terms of Use
  > and Privacy Policy links. The core app (pantry, recipes, shopping list, household) is free.

## 5. Uygulama tarafı ve gönderim kontrol listesi

- [ ] Paid Applications Agreement, vergi ve banka bilgileri **Active**.
- [ ] Grup ve iki abonelik oluşturuldu; Product ID'ler yukarıdakiyle birebir aynı.
- [ ] Fiyatlar ve TR/EN yerelleştirmeleri girildi; durum **Ready to Submit**.
- [ ] Yıllık planda 1 haftalık ücretsiz tanıtım teklifi var; aylıkta yok.
- [ ] Her abonelik için inceleme ekran görüntüsü ve notu eklendi.
- [ ] App Store Connect'teki Privacy Policy URL'si `PremiumConfig.privacyURL` ile aynı;
      uygulama açıklamasında Kullanım Koşulları (`PremiumConfig.termsURL`) veya Apple standart EULA
      bağlantısı var.
- [ ] İlk sürümde abonelikler, sürüm sayfasındaki **In-App Purchases and Subscriptions** bölümünden
      uygulama sürümüyle **birlikte** incelemeye eklendi.
- [ ] Sandbox hesabıyla: deneme başlatma, aylık ↔ yıllık geçiş, iptal ve "Satın alımları geri yükle"
      denendi.
- [ ] (İsteğe bağlı) Firebase Remote Config'te `paywall_variant` = `a` veya `b`; A/B testi için
      Firebase A/B Testing'de bu anahtarla deney kurulabilir. `paywall_shown` olayının `source`
      parametresi `"<kaynak>.<varyant>"` biçimindedir (ör. `chef.b`).
