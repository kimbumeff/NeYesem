# App Review notları — Ne Yesem? 1.0

İki bölüm var: (1) App Store Connect → App Review Information → **Notes** alanına yapıştırılacak İngilizce metin (≤ 4000 karakter), (2) gönderim öncesi iç kontrol listesi.

**Sign-in information:** "Sign-in required" kutusunu **işaretleme**. Uygulamada üç giriş yöntemi var: Apple ile giriş, Google ile giriş ve e-posta + şifre (Firebase Authentication). Hazır demo hesap yok ve gerekmiyor: inceleme ekibi kendi Apple Kimliği veya Google hesabıyla girebilir ya da uygulama içinden kendi e-posta hesabını oluşturabilir (doğrulama e-postası gönderilir).

Son güncelleme: 8 Aralık 2026 (Google ve e-posta ile giriş eklendi; barkod, fiş, ses, Şef'e sor, tabak analizi, haftalık menü, linkten tarif, widget'lar ve Canlı Etkinlik eklendi).

---

## 1. Notes alanına yapıştırılacak metin

Uzunluk: 3,970 / 4000 karakter (Python ile ölçüldü, 11 Aralık 2026; App Store Connect'e bu hâliyle girildi). Kişisel ad veya e-posta yok; iletişim için destek sayfası verildi. Metni değiştirirsen yeniden ölç.

```text
Ne Yesem? ("What should I eat?") is a Turkish-language kitchen assistant. Labels: Turkish (English).

CORE FEATURES (no account needed; data stays on the device)
1. "Ekle" (Add) tab: tap products in "Hızlı ekle" (Quick add) or use "Elle Ekle" (Add manually).
2. "Tarifler" (Recipes): recipes you can cook now or with a few missing items (400 built-in). Open one, add missing items to the shopping list, start cooking mode. Step timers also show as a Live Activity on the Lock Screen.
3. "Alışveriş" (Shopping): tick items, then "Ekle" > "Alışverişten" moves them to "Dolabım" (Pantry).
4. Barcode: "Ekle" > "Barkod, fiş ya da sesle ekle" > "Barkod". The code is read on device; only the barcode number is looked up in the public Open Food Facts database. Unknown codes can be named by hand.
5. Voice: same screen > "Sesle". Hold the mic and say e.g. "iki kilo domates, bir litre süt". Apple Speech, on device where supported. Nothing is added until you confirm.
6. Home > "Haftalık menü" (Weekly menu) > "Menüyü oluştur" builds a plan without AI.
7. Profile (person icon, top right of "Ana Sayfa"/Home): "Alerjilerim" (14 allergens; matching recipes are hidden), "Pişirdiklerim" (cook log), "Linkten tarif ekle" (paste a recipe URL; pages with schema.org data are read on device), "Mutfak rehberi" (guides, unit converter), "Bildirimler" (optional local reminders; permission is asked only when one is switched on; no push).
8. Widgets: "Bugün ne pişirsem?", "Bozulmak üzere" and "Alışveriş listesi" in the Home Screen widget gallery.

AI FEATURES (sign-in + internet)
AI requests go through Firebase AI Logic (Google Gemini) and need an account for abuse protection. Profile > "Hesap" (Account) > sign in with Apple, Google, or create an email + password account (verification email is sent). No demo credentials needed.
- Photo scan: "Ekle" > "Fotoğrafla Tara", up to 5 photos of food. Results are shown for review first.
- Receipt: "Ekle" > "Barkod, fiş ya da sesle ekle" > "Fiş", photograph a grocery receipt.
- AI Chef: "Tarifler" > "AI Şef" (toolbar) > "Tarif oluştur". Generated recipes containing a selected allergen are discarded on device.
- Ask the Chef: Home > "Şef'e sor", ask a cooking question.
- Plate analysis: Profile > "Tabağımı analiz et", take or pick a meal photo; estimated nutrition with a "not medical advice" note.
- Weekly menu: after "Menüyü oluştur", tap "AI ile dengele".
- Recipe import: pasted text or pages without structured data are converted by AI.
Free monthly limits: 5 photo scans, 5 receipts, 5 AI Chef recipes, 5 plate analyses, 20 Ask the Chef replies, 2 AI menus, 10 AI imports. Offline, AI shows an error; the rest works offline.

SUBSCRIPTION (auto-renewable)
"Ne Yesem Premium" (com.neyesem.premium.monthly / com.neyesem.premium.yearly) raises the AI limits to fair-use caps. The paywall opens from Profile > "Premium" or when a free limit is reached, and shows price, period, renewal terms, "Satın alımları geri yükle" (Restore Purchases), Terms of Use (Apple standard EULA) and Privacy Policy. StoreKit 2. The yearly plan offers a 7-day free trial for eligible new subscribers.

HOUSEHOLD (optional, needs a second account)
Profile > "Evim": "Evi kur" (create) and share the 8-character code; another signed-in user taps "Eve katıl" (Join). Pantry, shopping list and saved recipes are shared; allergies and preferences are not.

ACCOUNT DELETION
Profile > "Hesap" > "Hesabı sil": re-verify with the same method (Apple/Google again, or password); the app deletes cloud data, leaves or deletes the household, revokes the Apple token (Apple accounts), deletes the Firebase account and clears local data.

PRIVACY
No ads, no tracking, no IDFA. Firebase Analytics and Crashlytics run without a user ID and can be turned off in Profile ("Anonim kullanım verileri ve çökme raporları"). Photos are sent to Gemini only for recognition and are not stored by our backend.

Support: https://kimbumeff.github.io/NeYesem/en/support.html
```

Notlar:
- Kotalar `Packages/NeYesemCore/Sources/NeYesemCore/UsageQuota.swift` → `UsageLimits.standard` (1.0, build 129+). Fotoğraf tarama, fiş okuma ve tabak analizi tek bir aylık hakkı paylaşır. Ücretsiz/ay: fotoğraf analizi 5, AI Şef 3, AI içe aktarma 3, AI menü 1, Şef'e sor 10. Premium/ay (adil kullanım): fotoğraf analizi 40, AI Şef 100, içe aktarma 30, menü 8, Şef'e sor 120; en kötü durumda bile yıllık planın aylık gelirini aşmaz (`UsageEconomicsTests`). Remote Config `ai_quotas_json` (ör. `{"premium":{"vision":30}}`) ve `free_scan_per_month` / `free_chef_per_month` sınırları yalnızca düşürebilir. Aynı sınırlar `firebase/firestore.rules` içinde sunucuda da uygulanır; kuralları değiştirince `firebase deploy --only firestore:rules`.
- Remote Config `ai_daily_cap` (varsayılan 0 = kapalı) cihaz başına günlük AI isteği için acil maliyet frenidir. İnceleme sırasında 0 bırak; açılırsa sınırı aşan kullanıcı "Bugünlük AI kullanımı doldu" mesajını görür.
- "Örnek fotoğrafla dene" / "Örnek tabakla dene" düğmeleri yalnızca UI testlerinde görünür; inceleme ekibine anlatılmadı.
- Apple Watch hedefi (`NeYesemWatch`) `project.yml`'de iOS uygulamasına **gömülü değil**; bu derlemede saat uygulaması yok. Bu yüzden Notes metninde, mağaza açıklamasında ve ekran görüntülerinde saatten söz edilmiyor. Saat uygulaması gömüldüğünde Notes'a bir madde eklenmeli.
- Ücretsiz deneme: `NeYesem.storekit` içinde yıllık plan için `introductoryOffer` şu an `null`. App Store Connect'te 7 günlük deneme tanımlanırsa SUBSCRIPTION paragrafına şu cümleyi ekle (≈110 karakter, sınır içinde kalır): `The yearly plan offers a 7-day free trial for eligible new subscribers; StoreKit shows it on the purchase sheet.`

---

## 2. Gönderim öncesi iç kontrol listesi (Türkçe)

Bunlar kodla doğrulanamayan, ama inceleme sırasında AI'ın çalışması ve reddedilmemek için gerekli şeyler:

- [ ] **`GoogleService-Info.plist` sürüm derlemesinde var mı?** Dosya `.gitignore`'da. CI'da eklenmezse uygulama Firebase'i hiç başlatmaz: hesap bölümü "Bu sürümde hesap ve bulut yedekleme kapalı" der ve AI "AI özellikleri bu sürümde kapalı" hatası verir → inceleme reddi (Guideline 2.1).
- [ ] **App Check:** Sürüm derlemesi App Attest kullanıyor (`appattest-environment = production`). Firebase konsolunda App Attest sağlayıcısı (Team ID `C4VK6K2BT8`, bundle `com.neyesem.app`) kayıtlı olmalı; AI Logic için App Check zorunlu kılındıysa bu eksiklik inceleme cihazında AI'ı bozar. DeviceCheck yedeği için DeviceCheck anahtarı da yüklenmeli.
- [ ] **Firebase AI Logic** projede etkin, Gemini Developer API açık, Remote Config'teki `ai_vision_model` / `ai_chef_model` / `ai_fallback_chef_model` değerleri yayında olan model adları. Fiş, tabak analizi, Şef'e sor, AI menü ve AI içe aktarma da bu modelleri kullanır; her birini gerçek cihazda bir kez dene.
- [ ] **Remote Config özellik bayrakları** `feature_barcode`, `feature_receipt_mode`, `feature_chef_chat`, `feature_meal_planner` yayında `true` (kod varsayılanı `true`; konsolda `false` yapılırsa Notes'taki adımlar inceleme cihazında görünmez → 2.1 reddi riski).
- [ ] **Open Food Facts** erişilebilir (ör. `https://world.openfoodfacts.org/api/v2/product/3017620422003.json` açılıyor). Barkod okuma için gerçek cihaz ve kamera izni gerekir; bulunamayan barkodda "elle adlandır" akışı çalışıyor.
- [ ] **Sesle ekleme:** Türkçe (`tr-TR`) konuşma tanıma inceleme cihazında çalışıyor; izin metinleri (`NSMicrophoneUsageDescription`, `NSSpeechRecognitionUsageDescription`) `project.yml`'de var.
- [ ] **Widget'lar ve Canlı Etkinlik:** Widget uzantısı gömülü (`embed: true`), App Group `group.com.neyesem.app` her iki entitlements dosyasında ve Apple Developer'da App ID'lere atanmış; `NSSupportsLiveActivities = true`. Pişirme modunda zamanlayıcı başlatınca kilit ekranında Canlı Etkinlik görünüyor.
- [ ] **Watch hedefi** arşive girmiyor (gömülü değil) ve mağaza metinlerinde/ekran görüntülerinde saat yok.
- [ ] **Firestore kuralları** (`firebase/firestore.rules`) yayınlandı.
- [ ] **Gizlilik politikası URL'si** yayında ve `PremiumConfig.privacyURL` (`https://kimbumeff.github.io/NeYesem/gizlilik.html`) ile App Store Connect'teki URL aynı. Sayfa 8 Aralık 2026 güncellemesini (barkod, ses, fiş/tabak fotoğrafları, linkten tarif, widget'lar) içeriyor; `site/` değişiklikleri `gh-pages`'e yayınlandı.
- [ ] **Abonelikler** App Store Connect'te "Ready to Submit"; her biri için inceleme ekran görüntüsü ve yerelleştirme var; bu sürümle birlikte incelemeye eklendi. Paid Applications sözleşmesi, vergi ve banka bilgileri tamam (yoksa ürünler yüklenmez ve paywall "Premium çok yakında" kartına düşer). Ücretsiz deneme tanımlandıysa paywall'da süre, sonraki fiyat ve iptal koşulu açıkça görünüyor (Guideline 3.1.2) ve yukarıdaki Notes cümlesi eklendi.
- [ ] **Google ile giriş ve e-posta/şifre:** Firebase Auth'ta Google ve Email/Password sağlayıcıları etkin; `GoogleService-Info.plist` içindeki `REVERSED_CLIENT_ID` Info.plist URL şemasında kayıtlı; e-posta doğrulama ve şifre sıfırlama e-posta şablonları (gönderen adı, dil) ayarlı; gerçek cihazda üç yöntemle giriş ve hesap silme (yeniden doğrulama) denendi. Google ile giriş sunulduğu için Apple ile giriş de eşit görünürlükte sunulmalı (Guideline 4.8).
- [ ] **Sign in with Apple** Apple Developer'da App ID için açık; Firebase Auth'ta Apple sağlayıcısı etkin ve token iptali (revoke) için Services ID / anahtar ayarlı (aksi hâlde "Hesabı sil" adımı `revokeToken`'da hata verir ve silme tamamlanmaz).
- [ ] Gizlilik etiketi cevapları `listing-tr.md`'deki (8 Aralık 2026'da güncellenen) tabloyla aynı girildi: Fotoğraflar (tarama + fiş + tabak), Diğer Kullanıcı İçeriği (sohbet, içe aktarma metni), Ses Verileri **toplanmıyor**.
- [x] Uygulama içinde gizlilik politikası bağlantısı: Profil → "Gizlilik Politikası" (`ProfileView.swift`) ve paywall'da var (Guideline 5.1.1).
- [ ] Yaş derecelendirmesi: tabak analizi tahmini kalori gösterdiği için "Sağlık veya sağlıklı yaşam konuları" sorusunu `listing-tr.md`'deki nota göre yeniden değerlendir.
