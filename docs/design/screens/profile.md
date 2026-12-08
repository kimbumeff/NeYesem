# Profil (hesap, tercihler, alerji, Premium, ayarlar) — `profile`

Kod: `Views/ProfileView.swift`, `Views/AccountSection.swift`, `Views/EmailSignInSheet.swift`,
`Features/Premium/PremiumStatusView.swift`, `Features/Reminders/ReminderSettingsView.swift`,
`Features/Household/*`, `Features/Growth/{EngagementNotificationToggle,InviteFriendsCard}.swift`
· CI: `11-profil`

## İş
Seyrek gelinen bir yer: **alerjilerimi doğru ayarla, hesabımı/yedeğimi gör, Premium durumumu
bil.** Başarı: alerji seçimi ilk ekrandan bir kaydırma; hesap durumu tek satırda dürüst.

## Giriş / çıkış
- Giriş: Ana Sayfa avatar ("Profil ve tercihler", sheet `.large`); iPad kenar çubuğu.
- Çıkış: "Bitti"; içeride push: Tarif defterim, Pişirdiklerim, Tarif içe aktar, Tabak analizi,
  Mutfak rehberi, Evim, Bildirimler; sheet: E-posta ile giriş, Paywall, Hesabı sil.

## Veri
`AccountService` (signedInUID, sağlayıcı, syncStatus), `SubscriptionStore`, `UsageTracker`,
`store.preferences` (allergies, diet, disliked), `HouseholdService`, `ReminderScheduler`, `AppSettings`.

## Yerleşim — iPhone 6.1" (sheet; sistem `Form` değil, cetvelli kâğıt liste)

```
┌──────────────────────────────────────────┐
│                Profil              Bitti │
│ ──────────────────────────────────────── │
│ HESAP                                    │  ① ifade bloğu (kutu yok)
│ Bu cihazda saklanıyor.                   │     Archivo değil — SF Headline
│ Giriş yaparsan dolabın, listen ve        │     açıklama Kurşun
│ tercihlerin yedeklenir.                  │
│ [  Apple ile giriş yap  ]                │     sistem Sign in with Apple düğmesi
│ E-posta ile devam et  →                  │     (siyah/beyaz, sistem); diğerleri metin
│ ──────────────────────────────────────── │
│ PREMIUM                                  │  ② durum + kota tablosu (tipografik)
│ Ücretsiz                                 │
│ AI Şef          4/5     Tarama   2/5     │     MarketNumeral, iki sütun
│ Fiş okuma       1/3     Şefe sor 18/20   │
│ Haklar her ayın başında yenilenir.       │
│ Premium'a geç  →                         │     `premium_upgrade` SecondaryAction
│ ──────────────────────────────────────── │
│ ALERJİLERİM                    2 seçili  │  ③ WordFilterRow sarmalı, gruplu:
│ TEMEL                                    │     seçili = altı çizili + ✓ (Mercan değil
│ Gluten✓  Süt  Yumurta✓  Soya  Yer fıstığı│      Mürekkep); her kelimeye uzun bas =
│ KURUYEMİŞ VE TOHUMLAR                    │      açıklama ("Buğday, arpa…")
│ Kuruyemiş  Susam  Hardal  Acı bakla      │
│ DENİZ ÜRÜNLERİ  ·  DİĞER  …              │
│ Seçtiğin alerjenleri içeren tarifler     │     açıklama + uyarı (Kurşun)
│ gösterilmez. Etiketleri yine de kontrol et.
│ Beslenme: Vejetaryen ▾                   │
│ Sevmediğim malzemeler: patlıcan, ciğer  →│
│ ──────────────────────────────────────── │
│ TARİF DEFTERİM                           │  ④ bağlantı listesi (RuledRow.link, ikonsuz)
│ Favorilerim ve koleksiyonlar          →  │
│ Pişirdiklerim                         →  │
│ Linkten tarif ekle                    →  │
│ Tabağımı analiz et                    →  │
│ Mutfak rehberi                        →  │
│ ──────────────────────────────────────── │
│ EV VE BİLDİRİMLER                        │  ⑤ bağlantı + toggle karışık
│ Evim · 2 kişi                         →  │
│ Bildirimler                           →  │
│ ──────────────────────────────────────── │
│ GİZLİLİK                                 │  ⑥ toggle + açıklama
│ Anonim kullanım verileri         ( ●)    │
│ ──────────────────────────────────────── │
│ Gizlilik Politikası · Kullanım Koşulları │  ⑦ dipnot bağlantıları, sürüm
│ Ne Yesem? 2.0 · neyesem-destek@…         │
└──────────────────────────────────────────┘
```
Kalıplar: ifade → tipografik tablo → kelime satırları → bağlantı listesi → karışık → toggle →
dipnot. ④ ve ⑤ ikisi de liste ama ⑤ toggle/değer içerir ve araya ③ girer — kabul.

Değişiklikler: renkli ikonlu `Label` satırları → ikonsuz metin; "Premium" kartı (gradient) →
② tipografik tablo; alerji çipleri → kelime satırı; Section başlıkları → RuleSectionHeader.

### Giriş yapılmış
① "ayse@… ile giriş yaptın · Senkron açık" (durum kelimesi: Açık Zeytin / Bağlanıyor Kurşun /
Sorun var Hardal) + "Senkronu yeniden dene" (sorun varsa) + "Çıkış yap" + Mercan metin "Hesabı sil".
Hesabı sil sheet'i: "Bu işlem geri alınamaz" + açıklama + yeniden doğrulama + Mercan dolgu
"Hesabı kalıcı olarak sil" (ekranın tek Mercan dolgusu).

### SE / Pro Max / iPad
- SE: ② tablo iki sütun → tek sütun. iPad: sheet `.formSheet` (≈ 600pt), aynı düzen.

## Durumlar
- **Firebase yok (UI test / yapılandırmasız):** ① "Bu sürümde hesap ve bulut yedekleme kapalı." +
  "Bu cihazda saklanıyor." (label bu ifadeyi **içermeli**).
- **Premium aktif:** ② "Premium · Yıllık" + "Sınırsız" + yenileme tarihi + "Aboneliği yönet"
  (`premium_manage`); kota tablosu "adil kullanım" notuna iner.
- **Fiyat yüklenemedi:** ②'de yalnız durum; Premium'a geç yine açılır (paywall kendi durumunu gösterir).
- **Çevrimdışı:** giriş düğmeleri devre dışı + "İnternet gelince giriş yapabilirsin."
- **AX5:** kelime satırları tek sütun liste olur (her alerjen bir satır, toggle hissi), tablo tek sütun.

## Etkileşim
- Alerjen kelimesi dokun = seç/kaldır, haptic `.selection`, ③ başlık sayısı `motion.count`.
- Alerji değişince kapatırken bilgi şeridi: "Tarifler alerjilerine göre güncellendi."

## Metin
Profil · Bitti · Hesap · Bu cihazda saklanıyor. · Giriş yaparsan dolabın, listen ve tercihlerin
yedeklenir; telefon değiştirsen de kaybolmaz. · E-posta ile devam et · Google ile devam et ·
Premium · Ücretsiz · Haklar her ayın başında yenilenir. · Premium'a geç · Aboneliği yönet ·
Alerjilerim · {n} seçili · Seçtiğin alerjenleri içeren tarifler gösterilmez. Bu kontrol malzeme
listesine göre yapılır; etiketleri yine de kontrol et. · Beslenme · Sevmediğim malzemeler ·
Tarif defterim · Favorilerim ve koleksiyonlar · Pişirdiklerim · Linkten tarif ekle · Tabağımı
analiz et · Mutfak rehberi · Evim · Bildirimler · Gizlilik · Anonim kullanım verileri ve çökme
raporları · Gizlilik Politikası · Kullanım Koşulları · Çıkış yap · Hesabı sil.

## Erişilebilirlik
- Alerjen kelimeleri: `.isButton`, seçiliyse `.isSelected`, hint = açıklama metni.
- ② tablo satırı tek öğe: "AI Şef, 5 haktan 4'ü kaldı".

### UI testlerinin kullandığı (korunacak)
Giriş `buttons["Profil ve tercihler"]` · `navigationBars["Profil"]` · "Bu cihazda saklanıyor" içeren
öğe · `allergy_<rawValue>` (ör. `allergy_gluten`) · `profile_allergies_header` · `profile_library` ·
`profile_cook_history` · `profile_recipe_import` · `profile_dish_analysis` · `profile_kitchen_guide` ·
`profile_household` · `profile_reminders` · `profile_analytics_toggle` · `premium_upgrade` ·
`premium_plan` · `premium_manage` · `sign_in_apple` · `sign_in_email` · `sign_in_google` ·
`email_field` · `password_field` · `email_submit` · `settings.engagementNotifications` ·
`invite_card` / `invite_share` · "Kapat"/"Bitti" (paywall testi Profil'in kendi "Kapat"ını ayırt
ediyor — paywall `paywall_close` kimliğiyle kapanır).

## Kabul kriterleri
1. Renkli ikonlu ayar satırı yok; liste cetvelli, ikonsuz.
2. Kota sayıları tabular dar rakam.
3. Alerjiler çip bulutu değil, altı çizili kelime seçimi.
4. Mercan dolgu yok (Hesabı sil sheet'i hariç).
