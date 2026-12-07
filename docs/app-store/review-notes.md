# App Review notları — Ne Yesem? 1.0

İki bölüm var: (1) App Store Connect → App Review Information → **Notes** alanına yapıştırılacak İngilizce metin (≤ 4000 karakter), (2) gönderim öncesi iç kontrol listesi.

**Sign-in information:** "Sign-in required" kutusunu **işaretleme**. Uygulamada tek giriş yöntemi Apple ile giriş; kullanıcı adı/şifreli demo hesap yok ve gerekmiyor. İnceleme ekibi kendi Apple Kimliği ile giriş yapabilir.

---

## 1. Notes alanına yapıştırılacak metin

Uzunluk: 3.749 / 4000 karakter (Python ile ölçüldü). `[iletişim e-postası]` doldurulunca sınırı aşmamaya dikkat et.

```text
Thank you for reviewing Ne Yesem? ("What should I eat?"), a Turkish-language kitchen assistant. The UI is in Turkish; the labels below are given in Turkish with English in parentheses.

NO ACCOUNT NEEDED FOR CORE FEATURES
The app is fully usable without signing in. All data then stays on the device. You can:
1. Tap "Ekle" (Add) tab > "Elle Ekle" (Add manually) and add e.g. "yumurta" (eggs), "domates" (tomato), "soğan" (onion).
2. Open "Tarifler" (Recipes) to see recipes you can cook with these items and which ingredients are missing.
3. Open a recipe, add missing ingredients to the shopping list, and start the step-by-step cooking mode.
4. "Alışveriş" (Shopping) tab: check items as bought, then "Ekle" > "Alışverişten Ekle" moves them to the pantry ("Dolabım").
5. Profile (person icon, top right of "Ana Sayfa"/Home) > "Alerjilerim" (My allergies): recipes containing selected allergens are hidden.
6. Profile > "Bildirimler" (Notifications): optional local reminders. Permission is only requested when a reminder is switched on. No push notifications are used.

AI FEATURES (require Sign in with Apple and an internet connection)
AI requests go through Firebase AI Logic (Google Gemini) and are tied to an account for abuse protection, so please sign in first:
- Profile > "Hesap" (Account) > "Sign in with Apple". You can use any Apple ID.
- Photo scan: "Ekle" (Add) > "Fotoğrafla Tara" (Scan with photo). Take or pick up to 5 photos of food products (a fridge shelf, groceries or a supermarket receipt). Recognized items are shown for review; nothing is added until you confirm.
- AI Chef: "Tarifler" (Recipes) > "AI Şef" button in the toolbar. Choose time/servings, optionally write a wish (e.g. "hafif bir akşam yemeği" = a light dinner) and tap "Tarif oluştur" (Create recipe). Generation takes a few seconds. If an allergy is set, any generated recipe containing that allergen is discarded on device and not shown.
Without a network connection, AI features show a friendly error; the rest of the app works offline.

SUBSCRIPTION (auto-renewable)
The app is free. Free users get 5 photo scans and 5 AI Chef recipes per month. "Ne Yesem Premium" (monthly: com.neyesem.premium.monthly, yearly: com.neyesem.premium.yearly) removes the monthly free limit (fair-use cap of 200 uses per feature per month). The paywall opens from Profile > "Premium" or when the free limit is reached. It shows price, period, auto-renewal terms, "Satın alımları geri yükle" (Restore Purchases), Terms of Use (Apple standard EULA) and Privacy Policy links. Purchases are handled with StoreKit 2 and can be tested with a Sandbox account. The core app (pantry, recipes, shopping list, household) is not behind the paywall.

HOUSEHOLD SHARING (optional)
Profile > "Evim" (My Home): create a household ("Evi kur") and share the 8-character invite code; another signed-in user joins via "Eve katıl" (Join). Pantry, shopping list and saved recipes are shared; allergies and personal preferences are not. Testing needs a second Apple ID and is optional.

ACCOUNT DELETION
Profile > "Hesap" (Account) > "Hesabı sil" (Delete account). The user re-verifies with Sign in with Apple; the app then deletes the user's cloud data (pantry, shopping list, saved recipes, allergies/preferences), leaves or deletes their household, revokes the Sign in with Apple token, deletes the Firebase account and clears the local copy. (A household owner who still has other members is asked to remove them first.)

PRIVACY
No ads, no tracking, no IDFA. Firebase Analytics (usage statistics) and Firebase Crashlytics (crash reports) are used without any user ID, with advertising consents denied, and can be turned off in Profile ("Anonim kullanım verileri ve çökme raporları"). Camera is used only for photo scanning; photos are picked via the system PhotosPicker. Photos are sent to Google Gemini only for recognition and are not stored by the app's backend.

Contact: [iletişim e-postası]
```

---

## 2. Gönderim öncesi iç kontrol listesi (Türkçe)

Bunlar kodla doğrulanamayan, ama inceleme sırasında AI'ın çalışması ve reddedilmemek için gerekli şeyler:

- [ ] **`GoogleService-Info.plist` sürüm derlemesinde var mı?** Dosya `.gitignore`'da. CI'da eklenmezse uygulama Firebase'i hiç başlatmaz: hesap bölümü "Bu sürümde hesap ve bulut yedekleme kapalı" der ve AI "AI özellikleri bu sürümde kapalı" hatası verir → inceleme reddi (Guideline 2.1).
- [ ] **App Check:** Sürüm derlemesi App Attest kullanıyor (`appattest-environment = production`). Firebase konsolunda App Attest sağlayıcısı (Team ID `C4VK6K2BT8`, bundle `com.neyesem.app`) kayıtlı olmalı; AI Logic için App Check zorunlu kılındıysa bu eksiklik inceleme cihazında AI'ı bozar. DeviceCheck yedeği için DeviceCheck anahtarı da yüklenmeli.
- [ ] **Firebase AI Logic** projede etkin, Gemini Developer API açık, Remote Config'teki `ai_vision_model` / `ai_chef_model` değerleri yayında olan model adları.
- [ ] **Firestore kuralları** (`firebase/firestore.rules`) yayınlandı.
- [ ] **Gizlilik politikası URL'si** yayında ve uygulamadaki `PremiumConfig.privacyURL` (şu an yer tutucu `https://neyesem.app/gizlilik`) ile App Store Connect'teki URL aynı.
- [ ] **Abonelikler** App Store Connect'te "Ready to Submit"; her biri için inceleme ekran görüntüsü ve yerelleştirme var; bu sürümle birlikte incelemeye eklendi. Paid Applications sözleşmesi, vergi ve banka bilgileri tamam (yoksa ürünler yüklenmez ve paywall boş kalır).
- [ ] **Sign in with Apple** Apple Developer'da App ID için açık; Firebase Auth'ta Apple sağlayıcısı etkin ve token iptali (revoke) için Services ID / anahtar ayarlı (aksi hâlde "Hesabı sil" adımı `revokeToken`'da hata verir ve silme tamamlanmaz).
- [ ] Gizlilik etiketi cevapları `listing-tr.md`'deki tabloyla aynı girildi.
- [ ] Uygulamada gizlilik politikası bağlantısı şu an yalnızca paywall'da. Guideline 5.1.1 uygulama içinde kolay erişilebilir bir bağlantı istiyor; Profil → "Hakkında" bölümüne bir "Gizlilik Politikası" bağlantısı eklenmesi önerilir.
