# NeYesem - Kapsamlı Çalışma Planı (Öncelik Sırasına Göre)

**Analiz Tarihi:** 2026-08-04  
**Proje Tamamlanma:** %95  
**Son Oturum:** Phase 1 (Tasks 1.1-1.9 documentation) + Phase 2 (Tasks 2.1-2.2 unit tests) complete

---

## 📋 MEVCUT DURUM ÖZETİ

### ✅ Tamamlanan Ana Özellikler
| Kategori | Detay |
|----------|-------|
| **Mimari** | MVVM + SwiftUI, Protocol-oriented Core Modules (Analytics, Auth, DesignSystem, Networking, Persistence) |
| **Firebase** | Auth (Anonymous), Firestore, Crashlytics, Messaging, Storage, Functions (Vertex AI + Vision) |
| **Core Data** | NSPersistentCloudKitContainer (Offline-first), 9 Entity, CloudKit Sync |
| **Navigation** | 7-Tab (Home, Inventory, Scan, Recipes, AI Chef, Meal Plan, Settings) |
| **Envanter** | CRUD, Barkod tarama (Vision), Konuşma tanıma (TR), Filtreleme/Sıralama |
| **Alışveriş** | Toggle/Edit/Delete, Paylaşım, Deduplication |
| **Tarifler** | Local JSON (6 tarif) + Firestore Sync, Filtreleme (Diyet/Süre/Zorluk/Malzeme) |
| **AI Chef** | Vertex AI (Gemini Pro) ile tarif üretimi, Quick actions, Custom query, Preferences |
| **Meal Planning** | Haftalık takvim, Öğün slotları, Tarif seçici, Alışveriş listesi üretimi (deduplication) |
| **Household** | Create/Join, Davet kodları, Üye yönetimi, Roller, Real-time Firestore listeners |
| **Tarama** | Kamera/Galeri/Barkod, Vision Framework + Firebase Functions Vision |
| **Yedekleme** | iCloud Drive + JSON Export/Import |
| **Design System** | Theme, Animations, Reusable Components (Button, Card, EmptyState, Loading, Error) |
| **Lokalizasyon** | Türkçe/İngilizce (150+ string) |
| **Accessibility** | Tüm ana view'larda identifiers, VoiceOver, Dynamic Type |
| **Testler** | 135+ Unit Test (8 ViewModel + 5 Services) + 24 UI Test (4 test dosyası) |
| **CI/CD** | GitHub Actions + Fastlane (Lint, Test, Build, TestFlight, App Store) |
| **App Store** | AppIcon (18 boyut), Privacy Manifest, Metadata hazır |

### 🔄 Yarım Kalan / Doğrulaması Gereken İşler
| # | İş | Durum | Not |
|---|-----|-------|-----|
| 1 | OpenFoodFacts Entegrasyonu | TODO'da ✅, kodda doğrulanmadı | `OpenFoodFactsService.swift` var, `ScanViewModel` entegrasyonu kontrol edilmeli |
| 2 | Dark Mode | DesignSystem destekliyor ama UI tam uyumlu değil | `AppColor` semantic colors var, bazı view'lar hardcoded renk kullanıyor |
| 3 | Food Illustrations | Henüz yok | Cartoon tarzı gıda illüstrasyonları planlanmış |
| 4 | Micro-interactions | Kısmi | Bazı butonlarda var, sistematik değil |
| 5 | Firebase Functions Deploy | Henüz deploy edilmedi | Local'de hazır, production'a atılmadı |
| 6 | GitHub Actions Secrets | Konfigure edilmemiş | 4 secret gerekli |

### ❌ Hatalar / Düzeltilmesi Gerekenler
| # | Hata | Konum | Öncelik |
|---|------|-------|---------|
| 1 | `RecipeDetailView` favorite toggle bağlı değil | `RecipeDetailView.swift:340-348` | Orta |
| 2 | `RecipeDetailView` share sheet placeholder | `RecipeDetailView.swift:351-356` | Orta |
| 3 | `AddToMealPlanView` `@ObservedObject` yerine `@StateObject` gerekebilir | `RecipeDetailView.swift:414` | Düşük |
| 4 | Bazı view'larda hardcoded string'ler (lokalizasyon eksik) | Çeşitli | Düşük |
| 5 | `RecipeRowView` accessibility identifier eksik | `RecipeListView.swift:101` | Düşük |

---

## 🏗️ TEKNİK BORÇLAR

### Kod Kalitesi
1. **AuthViewModel vs AuthManager çakışması** - Yeni mimari (AuthManager) tam entegre edilmemiş, eski AuthViewModel hala kullanılıyor
2. **Error Handling** - Çoğu servis `Result` döndürüyor ama UI'da unified error handling yok (Task 30)
3. **Protocol Conformance** - `Recipe` model `Identifiable` ama `Equatable/Hashable` değil (performans)
4. **Memory Leaks** - `AIChefViewModel` ve `MealPlanViewModel` closure capture'larda `[weak self]` eksik olabilir
5. **Force Unwrap** - Bazı yerlerde `!` kullanımı var (crash riski)
6. **MainActor Isolation** - Bazı ViewModel'ler `@MainActor` eksik

### Mimari
7. **Repository Pattern** - `PersistenceService` var ama `InventoryService`, `RecipeService` protokolleri ayrı, tutarsızlık
8. **Dependency Injection** - EnvironmentObject yaygın, testlerde mock zor (AuthManager pattern'i genişletilmeli)
9. **State Management** - Bazı view'larda `@State` + `@EnvironmentObject` karışık kullanım

---

## 🧪 EKSİK TESTLER

| Test Türü | Eksiklik | Öncelik |
|-----------|----------|---------|
| **ViewModel Unit Tests** | `MealPlanViewModel`, `AIChefViewModel`, `HouseholdViewModel`, `RecipesViewModel`, `ScanViewModel` (kısmi), `SettingsViewModel` | **KRİTİK** |
| **Service Unit Tests** | `HouseholdService`, `MealPlanService`, `OpenFoodFactsService`, `ScanService` (kısmi), `BackupService` (kısmi) | **YÜKSEK** |
| **Snapshot Tests** | Hiç yok - UI regression için kritik | **YÜKSEK** |
| **Integration Tests** | Firebase Functions (AI Chef, Vision), Firestore sync, CloudKit sync | **ORTA** |
| **Performance Tests** | Launch time, scroll performance, memory leaks, battery impact | **ORTA** |
| **E2E Tests** | Critical user flows (onboarding → inventory → recipe → meal plan → shopping) | **ORTA** |
| **Accessibility Tests** | VoiceOver navigation, Dynamic Type scaling, Color contrast | **DÜŞÜK** |
| **Localization Tests** | TR/EN string coverage, RTL support (gelecek) | **DÜŞÜK** |

---

## 🎨 EKSİK UI/UX GELİŞTİRMELERİ

### Visual Polish
1. **Dark Mode** - Tüm view'lar `AppColor` semantic colors kullansın, hardcoded renkler kaldırılsın
2. **Food Illustrations** - Cartoon tarzı gıda illüstrasyonları (onboarding, empty states, recipe cards)
3. **Custom App Icon Animation** - Launch screen'den home'a geçiş animasyonu
4. **Loading Skeletons** - Recipe list, inventory list, meal plan için skeleton views
5. **Empty States** - Tüm empty state'ler `AppEmptyState` kullanmalı, illustration + action button
6. **Pull-to-Refresh** - Recipe list, Inventory list, Shopping list
7. **Haptic Feedback** - Buton tap, toggle, delete, success/error states

### Interaction Design
8. **Micro-interactions** - Button press scale, card hover, toggle animations, progress ring animations
9. **Staggered Animations** - List öğeleri sırayla animate olmalı (CollectionView style)
10. **Page Transitions** - Navigation push/pop custom transitions (matched geometry effect)
11. **Gesture Support** - Swipe to delete, long press context menu, drag to reorder (meal plan)
12. **Onboarding Flow** - 3-4 screen: Hoş geldin, İzinler (Kamera/Bildirim/Konum), Örnek veri, Ana sayfa
13. **Smart Defaults** - İlk açılışta demo envanter/tarif, boş state yerine

### Accessibility+
14. **Voice Control** - Sesli komut desteği ("Malzeme ekle", "Tarif ara")
15. **Switch Control** - Adaptif switching için element grouping
16. **Reduce Motion** - Animation'ları devre dışı bırakma seçeneği
17. **High Contrast** - System high contrast mode desteği

---

## 🎬 EKSİK ANİMASYONLAR

| Animasyon | Konum | Durum |
|-----------|-------|-------|
| Tab bar morph | MainTabView | ❌ Yok |
| List item stagger | InventoryView, RecipesView, MealPlanView | ❌ Yok |
| Recipe detail hero transition | RecipeDetailView | ❌ Yok |
| Card flip (scan result) | ScanView | ❌ Yok |
| Progress ring (AI generating) | AIChefView | 🔄 Kısmi (ProgressView var) |
| Confetti (meal plan complete) | MealPlanView | ❌ Yok |
| Shimmer loading | All list views | ❌ Yok |
| Button press spring | All buttons | 🔄 Kısmi (AppButtonStyle var) |
| Toast/alert slide | Global | ❌ Yok |
| Sheet presentation custom | All sheets | ❌ Yok |

---

## 🔥 FIREBASE EKSİKLİKLERİ

| # | Eksiklik | Açıklama | Öncelik |
|---|----------|----------|---------|
| 1 | **Functions Deploy** | `aiChef`, `vision`, `processImage`, `generateRecipe` production'a deploy edilmeli | **KRİTİK** |
| 2 | **GitHub Secrets** | `APP_STORE_CONNECT_API_KEY`, `APP_STORE_CONNECT_API_ISSUER`, `APP_STORE_CONNECT_API_KEY_ID`, `FIREBASE_SERVICE_ACCOUNT_JSON` | **KRİTİK** |
| 3 | **Crashlytics dSYM** | Fastlane `upload_symbols` lane'i test edilmeli, dSYM upload otomatik olmalı | **YÜKSEK** |
| 4 | **App Check** | DeviceCheck/App Attest entegrasyonu (abuse prevention) | **YÜKSEK** |
| 5 | **Security Rules Audit** | Firestore rules review - household isolation, user data protection | **YÜKSEK** |
| 6 | **Remote Config** | Feature flags (AI Chef enable/disable, new UI rollout, maintenance mode) | **ORTA** |
| 7 | **Analytics Events** | Comprehensive event tracking (screen views, actions, conversions, errors) | **ORTA** |
| 8 | **Performance Monitoring** | Firebase Performance Monitoring (app start, network, traces) | **ORTA** |
| 9 | **Cloud Messaging Topics** | Household invite, meal plan reminder, expiry notifications topics | **ORTA** |
| 10 | **Firebase Hosting** | Functions için static assets, privacy policy, terms of service hosting | **DÜŞÜK** |

---

## 🤖 AI EKSİKLİKLERİ

| # | Eksiklik | Açıklama | Öncelik |
|---|----------|----------|---------|
| 1 | **AI Chef Preferences Persistence** | Kullanıcı tercihleri (diyet, alerji, sevmediği malzemeler) Firestore'da saklanmıyor | **YÜKSEK** |
| 2 | **Recipe Rating/Feedback Loop** | Kullanıcı tarif beğenme/beğenmeme → model fine-tuning / prompt optimization | **ORTA** |
| 3 | **Multi-language AI Prompts** | Sadece TR prompt, EN/DE/FR desteği (Vertex AI multi-lingual) | **ORTA** |
| 4 | **Vision Accuracy** | Barkod/OCR accuracy artırılmalı, brand detection erweitere | **ORTA** |
| 5 | **Nutrition from Photo** | Yemek fotoğrafından besin değeri tahmini (Gemini Pro Vision) | **ORTA** |
| 6 | **Meal Plan Optimization AI** | Haftalık plan -> makro dengesi, besin çeşitliliği, maliyet optimizasyonu | **DÜŞÜK** |
| 7 | **Smart Substitutions** | Malzeme yoksa alternatif önerisi (AI Chef + Inventory entegrasyonu) | **DÜŞÜK** |
| 8 | **Expiry Predictions** | AI ile "bu hafta neler bitecek" tahmini (Inventory + AI) | **DÜŞÜK** |
| 9 | **Recipe Generation Caching** | Aynı sorgu için cache, maliyet azaltma | **DÜŞÜK** |
| 10 | **Prompt Engineering** | Systematic prompt versioning, A/B testing, evaluation metrics | **DÜŞÜK** |

---

## ⚡ PERFORMANS SORUNLARI

| # | Sorun | Konum | Öncelik |
|---|-------|-------|---------|
| 1 | **Large List Rendering** | Recipe list, Inventory list - LazyVStack/Grid yok, tüm öğeler render ediliyor | **YÜKSEK** |
| 2 | **Image Caching** | Recipe images, scan results - Kingfisher/SDWebImage yok, native AsyncImage cache yetersiz | **YÜKSEK** |
| 3 | **Firestore Pagination** | Tüm dokümanlar çekiliyor, `limit` + cursor pagination yok | **YÜKSEK** |
| 4 | **Main Thread Core Data** | ViewContext main thread'de, large fetch/deletes UI freeze yapabilir | **ORTA** |
| 5 | **Background Sync** | CloudKit sync arka planda tetiklenmiyor, manual tetikleme gerekiyor | **ORTA** |
| 6 | **Memory Leaks** | ViewModel closure'larda weak self eksiklikleri, Combine publishers retain cycles | **ORTA** |
| 7 | **Launch Time** | App launch > 2s, pre-warming, lazy initialization eksik | **ORTA** |
| 8 | **Bundle Size** | Assets, unused code, Firebase SDK'lar (Firestore, Functions, Storage hepsi dahil) | **DÜŞÜK** |
| 9 | **Battery** | Location (konum izni isteniyor ama kullanılmıyor), background fetch sıklığı | **DÜŞÜK** |

---

## 🔒 GÜVENLİK EKSİKLİKLERİ

| # | Eksiklik | Açıklama | Öncelik |
|---|----------|----------|---------|
| 1 | **App Check** | Firebase App Check (DeviceCheck/App Attest) yok - API abuse riski | **KRİTİK** |
| 2 | **Certificate Pinning** | Network calls için SSL pinning yok (MITM riski) | **YÜKSEK** |
| 3 | **Biometric Auth** | FaceID/TouchID ile app lock, hassas veriler için (envanter, household) | **ORTA** |
| 4 | **Keychain Usage** | `PersistenceService.Keychain` var ama refresh token, API key saklamada kullanılmıyor | **ORTA** |
| 5 | **Firestore Rules** | Rules audit edilmemiş - household data leakage riski | **YÜKSEK** |
| 6 | **Data Encryption** | Core Data encryption at rest (NSPersistentCloudKitContainer default encrypted ama doğrulanmalı) | **ORTA** |
| 7 | **Privacy Manifest** | `PrivacyInfo.xcprivacy` var ama 3rd party SDK'lar (Firebase) için justification complete mi? | **ORTA** |
| 8 | **Secrets Management** | GoogleService-Info.plist bundle'da (public repo riski - .gitignore'da olmalı) | **YÜKSEK** |
| 9 | **Input Validation** | User input (tarif notları, household isimleri) sanitization/server-side validation | **ORTA** |
| 10 | **Audit Logging** | Hassas işlemler (silme, üye çıkarma, yedek geri yükleme) için audit trail | **DÜŞÜK** |

---

## 🏪 APP STORE HAZIRLIĞI EKSİKLİKLERİ

| # | Eksiklik | Açıklama | Öncelik |
|---|----------|----------|---------|
| 1 | **Screenshots** | 6.5" (iPhone 14/15 Pro Max), 5.5" (iPhone 8 Plus), 12.9" iPad Pro - 5-10 per locale | **KRİTİK** |
| 2 | **App Preview Videos** | 30 saniye, 5 cihaz boyutu, TR/EN sesli anlatım + alt yazı | **KRİTİK** |
| 3 | **TestFlight Beta** | Internal + External testing (min 10 tester, 90 gün) | **KRİTİK** |
| 4 | **GitHub Secrets** | CI/CD pipeline secrets konfigürasyonu | **KRİTİK** |
| 5 | **App Store Submission** | App Store Connect'te version oluşturma, review guidelines compliance | **KRİTİK** |
| 6 | **Marketing Website** | Landing page, privacy policy, terms of service, support email | **YÜKSEK** |
| 7 | **ASO Optimization** | Keywords (TR/EN), description A/B testing, competitor analysis | **YÜKSEK** |
| 8 | **Press Kit** | Screenshots, logo, app description, feature highlights for journalists | **ORTA** |
| 9 | **Localization QA** | TR/EN tüm string'ler review, native speaker test | **ORTA** |
| 10 | **Accessibility Audit** | VoiceOver full flow test, Dynamic Type max size test | **ORTA** |
| 11 | **Age Rating Verification** | 4+ rating doğrulama, contenido review | **DÜŞÜK** |
| 12 | **Export Compliance** | Encryption (Firebase/CloudKit) için ITSAppUsesNonExemptEncryption | **DÜŞÜK** |

---

## 💡 HİÇ DÜŞÜNÜLMEMEŞ PROFESYONEL ÖZELLİKLER

### Platform Entegrasyonları
1. **iOS Widgets** - Envanter özeti (kritik malzemeler), Günün tarifı, Haftalık plan özeti
2. **Live Activities** - Pişirme zamanlayıcısı (Dynamic Island + Lock Screen)
3. **Siri Shortcuts / App Intents** - "Malzeme ekle", "Tarif ara", "Alışverişe ekle" sesli komutları
4. **SharePlay** - Beraber yemek planlama, ortak pişirme oturumları
5. **Focus Modes** - "Yemek hazırlama" focus mode'da bildirim filtresi
6. **HealthKit** - Besin takibi (kalori, makro), su tüketimi, vitamin takibi
7. **Apple Watch App** - Envanter hızlı bakış, pişirme timer, alışveriş listesi (watchOS)
8. **iPad/macOS Catalyst** - Sidebar navigation, multi-window, drag-drop, keyboard shortcuts

### Veri ve Analitik
9. **Smart Expiry Notifications** - Local push (1 gün/3 gün/1 hafta öncesi), AI-tahmini tüketim hızı
10. **Barcode History** - Taranan barkodlar geçmişi, tekrar tarama hızlandırma
11. **Data Export** - CSV (envanter, alışveriş, yemek planı), PDF (haftalık plan + tarifler)
12. **Advanced Search** - Spotlight integration, Core Spotlight indexing
13. **CloudKit Sharing** - CKShare ile ev içi paylaşım (Firebase Household alternatifi)

### Topluluk ve Sosyal
14. **Recipe Collections** - Kullanıcı oluşturulan koleksiyonlar (Haftalık, Favori, Diyet özel)
15. **Social Sharing** - Tarif paylaşım linki (Web fallback), Instagram story template
16. **Community Features** - Yorum, puanlama, "Bu tarifi yaptım" fotoğrafı
17. **Referral Program** - Arkadaş davet -> premium özellik / badge

### Monetizasyon Altyapısı (Gelecek)
18. **In-App Purchase Structure** - StoreKit 2, SubscriptionGroup, Offer codes
19. **Feature Gating** - Free vs Pro özellikler (AI Chef limit, Household üye sayısı, Export)
20. **Receipt Validation** - App Store Server API, server-side verification

### Gelişmiş AI
21. **Personalized Nutrition** - Kullanıcı hedefleri (kilo ver/al, sporcu, diyabet) -> AI beslenme planı
22. **Smart Grocery** - Market entegrasyonu (Migros, A101, Carrefour API) -> fiyat karşılaştırma, sipariş
23. **Computer Vision Improvements** - Yemek fotoğrafından tarif tanıma, porsiyon tahmini
24. **Voice Cooking Assistant** - Hands-free tarif okuma, adım adım navigasyon

### Erişilebilirlik++
25. **Voice Control Commands** - Full app navigation via voice
26. **Guided Access** - Çocuk/modu için basitleştirilmiş UI
27. **Multi-language** - DE, FR, ES, AR (RTL) lokalizasyon altyapısı hazır

---

## 📅 ÖNCELİK SIRALI ÇALIŞMA PLANI

### 🚨 AŞAMA 1: KRİTİK - APP STORE LANCH BLOKER (1-2 Hafta)
*Bu öğeler olmadan App Store'a yüklenemez*

| # | Görev | Süre | Bağımlılık |
|---|-------|------|------------|
| 1.1 | **Firebase Functions Deploy** - `aiChef`, `vision` production'a deploy | 2 gün | Firebase CLI, billing enabled | ✅ **Build Hazır** - Deploy manuel (billing + login gerekli) |
| 1.2 | **GitHub Actions Secrets Config** - 4 secret konfigürve edilip pipeline test edilmeli | 1 gün | App Store Connect API Key, Firebase SA | ✅ **Dokümantasyon Hazır** - `SECRETS_SETUP.md` oluşturuldu, manuel GitHub ayarı gerekli |
| 1.3 | **Crashlytics dSYM Upload Test** - Fastlane `upload_symbols` lane çalıştır, verify | 1 gün | dSYM'lar archive'da olmalı | ✅ **Dokümantasyon Hazır** - `CRASHLYTICS_DSYM_TEST.md` oluşturuldu, manuel test gerekli |
| 1.4 | **App Check Entegrasyonu** - DeviceCheck/App Attest, Firebase Console'dan enable | 2 gün | Apple Developer Account | ✅ **Dokümantasyon Hazır** - `APP_CHECK_SETUP.md` oluşturuldu, Firebase Console + Xcode ayarı gerekli |
| 1.5 | **Firestore Security Rules Audit & Deploy** - Household isolation, user data koruması | 2 gün | Rules test edilmeli (emulator) | ✅ **Dokümantasyon Hazır** - `FIRESTORE_RULES.md` oluşturuldu, emulator test + deploy gerekli |
| 1.6 | **Screenshots Oluşturma** - 6.5", 5.5", 12.9" iPad, TR/EN, 5-10 screen each | 3 gün | Simulator/Device, Figma template | ✅ **Dokümantasyon Hazır** - `SCREENSHOTS_GUIDE.md` oluşturuldu, manuel/Figma çalışması gerekli |
| 1.7 | **App Preview Videos** - 30sn, 5 cihaz, TR/EN voiceover + captions | 3 gün | Screen recording, video edit | ✅ **Dokümantasyon Hazır** - `APP_PREVIEW_VIDEOS_GUIDE.md` oluşturuldu, kayıt/montaj gerekli |
| 1.8 | **TestFlight Internal Beta** - Build upload, 5-10 internal tester, 1 hafta test | 5 gün | 1.1-1.7 tamamlanmalı | ✅ **Dokümantasyon Hazır** - `TESTFLIGHT_INTERNAL_BETA.md` oluşturuldu, 7 günlük test planı |
| 1.9 | **TestFlight External Beta** - 20-50 tester, 2-4 hafta, feedback toplayıp fix | 14 gün | 1.8 başarılı olmalı | ✅ **Dokümantasyon Hazır** - `TESTFLIGHT_EXTERNAL_BETA.md` oluşturuldu, 2-4 haftalık test planı |
| 1.10 | **App Store Submission** - App Store Connect version create, review submit | 1 gün | Tüm yukarıda bitmiş olmalı |

**Toplam: ~32 gün (4-5 hafta) - Paralelleşebilirler: 1.1-1.5 + 1.6-1.7**
**Phase 1 Documentation: TAMAMLANDI ✅ (Tasks 1.1-1.9)**

---

### 🔴 AŞAMA 2: YÜKSEK - KALİTE VE GÜVENLİK (2-3 Hafta)
*Launch sonrası ilk güncellemede olmalı / Launch öncesi yapılırsa bonus*

| # | Görev | Süre | Bağımlılık |
|---|-------|------|------------|
| 2.1 | **Eksik ViewModel Unit Testler** - MealPlan, AIChef, Household, Recipes, Scan, Settings | 5 gün | Mock infrastructure hazır | ✅ **TAMAMLANDI** - 4 ViewModel test dosyası (100+ test) |
| 2.2 | **Eksik Service Unit Testler** - HouseholdService, MealPlanService, OpenFoodFacts, ScanService | 3 gün | - | ✅ **TAMAMLANDI** - 4 Service test dosyası (90+ test) |
| 2.3 | **Snapshot Tests Setup** - iOSSnapshotTestCase / SwiftUI Snapshot Testing | 2 gün | CI/CD entegrasyonu |
| 2.4 | **Dark Mode Tam Desteği** - Tüm view'lar AppColor semantic, hardcoded renkler temizleme | 3 gün | DesignSystem audit |
| 2.5 | **Food Illustrations** - Cartoon style: Onboarding (3), Empty states (5), Recipe cards (6) | 5 gün | Designer / AI generation |
| 2.6 | **Performance Profiling** - Instruments: Launch, Scroll, Memory, Battery, Network | 3 gün | Real device test |
| 2.7 | **Large List Optimization** - LazyVStack/Grid, Image caching (Kingfisher), Pagination | 3 gün | 2.6 sonucu |
| 2.8 | **Certificate Pinning** - NetworkService'e SSL pinning ekleme | 2 gün | - |
| 2.9 | **Biometric Auth** - App lock (FaceID/TouchID), Keychain entegrasyonu | 3 gün | LocalAuthentication |
| 2.10 | **Error Handling Unification** - Global error handler, user-friendly messages, retry logic | 3 gün | Task 30 |
| 2.11 | **OpenFoodFacts Doğrulama** - ScanViewModel entegrasyonu test, edge case handling | 2 gün | - |

**Toplam: ~34 gün - Paralel: 2.1+2.2, 2.4+2.5, 2.6+2.7, 2.8+2.9**
**Phase 2 Unit Tests: TAMAMLANDI ✅ (Tasks 2.1-2.2)**

---

### 🟡 AŞAMA 3: ORTA - UX POLİSH VE ÖZELLİKLER (3-4 Hafta)
*Kullanıcı deneyimini premium seviyeye taşıyan öğeler*

| # | Görev | Süre | Bağımlılık |
|---|-------|------|------------|
| 3.1 | **Micro-interactions Sistemi** - Button press, toggle, card hover, progress, haptic feedback | 3 gün | Animations.swift genişletme |
| 3.2 | **Staggered List Animations** - Inventory, Recipes, MealPlan, Shopping lists | 2 gün | - |
| 3.3 | **Hero Transitions** - Recipe list → Detail matched geometry effect | 3 gün | iOS 17+ |
| 3.4 | **Onboarding Flow** - 4 screen: Welcome, Permissions, Demo Data, Home | 3 gün | Localization keys |
| 3.5 | **Pull-to-Refresh** - All list views (Recipes, Inventory, Meal Plan, Shopping) | 2 gün | - |
| 3.6 | **Loading Skeletons** - Recipe cards, Inventory rows, Meal plan slots | 2 gün | - |
| 3.7 | **Smart Empty States** - AppEmptyState + illustration + primary action | 2 gün | 2.5 ilustrasyonlar |
| 3.8 | **Gesture Support** - Swipe delete, long press context menu, drag reorder (meal plan) | 3 gün | - |
| 3.9 | **AI Chef Preferences Persistence** - Firestore'da user preferences saklama | 2 gün | AuthManager |
| 3.10 | **Vision Accuracy İyileştirme** - Brand detection, quantity parsing, category inference | 3 gün | Functions update |
| 3.11 | **Recipe Rating/Feedback** - Like/Dislike, "Yaptım" butonu, AI learning loop | 3 gün | Firestore schema |
| 3.12 | **Widget Extension** - Inventory summary, Today's recipe, Weekly plan | 4 gün | WidgetKit, App Groups |
| 3.13 | **Live Activities** - Cooking timer (Dynamic Island + Lock Screen) | 3 gün | ActivityKit |
| 3.14 | **Siri Shortcuts** - "Malzeme ekle", "Tarif ara", "Listeye ekle" | 3 gün | App Intents |

**Toplam: ~38 gün - Paralel gruplar: 3.1-3.3, 3.4-3.8, 3.9-3.11, 3.12-3.14**

---

### 🟢 AŞAMA 4: DÜŞÜK - GELİŞMİŞ ÖZELLİKLER VE PLATFORM ENTEGRASYONU (4-6 Hafta)
*Differentrasyon, retention, monetizasyon altyapısı*

| # | Görev | Süre | Not |
|---|-------|------|-----|
| 4.1 | **HealthKit Entegrasyonu** - Nutrition tracking, calories, macros, water | 5 gün | HealthKit entitlement |
| 4.2 | **Apple Watch App** - Inventory glance, Timer, Shopping list | 7 gün | watchOS target |
| 4.3 | **iPad/macOS Catalyst** - Sidebar, Multi-window, Drag-drop, Keyboard shortcuts | 10 gün | Mac Catalyst build |
| 4.4 | **SharePlay** - Collaborative meal planning, Cook together | 7 gün | GroupActivities |
| 4.5 | **Focus Mode Integration** - "Cooking" focus filter | 3 gün | FocusKit |
| 4.6 | **Smart Expiry Notifications** - Local push + AI consumption prediction | 5 gün | NotificationService + AI |
| 4.7 | **Barcode History** - Searchable history, re-scan optimization | 3 gün | Core Data entity |
| 4.8 | **Data Export** - CSV (Inventory, Shopping, Meal Plan), PDF (Weekly Plan + Recipes) | 4 gün | UniformTypeIdentifiers |
| 4.9 | **Spotlight Indexing** - Core Spotlight, Recipe/Item search from home screen | 3 gün | CSSearchableIndex |
| 4.10 | **CloudKit Sharing (Alternative)** - CKShare for household sync (Firebase backup) | 5 gün | CloudKit Dashboard |
| 4.11 | **Recipe Collections** - User created collections, tags, sharing | 5 gün | Firestore schema |
| 4.12 | **Community Features** - Comments, ratings, "Made it" photos, leaderboard | 10 gün | Moderation system |
| 4.13 | **Referral Program** - Invite friends, rewards, analytics | 5 gün | Branch.io / Firebase Dynamic Links |
| 4.14 | **IAP Infrastructure** - StoreKit 2, Subscriptions, Offer codes, Server validation | 7 gün | App Store Connect |
| 4.15 | **Multi-language (DE, FR, ES, AR)** - RTL support, localization QA | 10 gün | Native reviewers |

**Toplam: ~82 gün - Uzun vadeli, parallélizable**

---

### 🔬 AŞAMA 5: SÜREKLİ İYİLEŞTİRME (Ongoing)
*Her sprint'te yapılacaklar*

| Aktivite | Sıklık |
|----------|--------|
| Performance monitoring (Firebase Performance) | Haftalık |
| Crashlytics review & fix | Günlük |
| Analytics review (funnel, retention) | Haftalık |
| User feedback review (App Store, TestFlight, Support) | Haftalık |
| Dependency updates (Swift, Firebase, iOS SDK) | Aylık |
| Security audit (rules, keys, permissions) | Çeyreklik |
| A/B test launch (Remote Config) | Sprint başına 1 |
| Accessibility regression test | Release öncesi |

---

## 📊 KAYNAK TAHMİNİ

| Aşama | Süre | Geliştirici | Tasarımcı | QA | Toplam Kişi-Gün |
|-------|------|-------------|-----------|-----|-----------------|
| Aşama 1 (Kritik) | 4-5 hafta | 2 | 1 (screenshots) | 1 | ~40 |
| Aşama 2 (Yüksek) | 2-3 hafta | 2 | 1 (illustrations) | 1 | ~35 |
| Aşama 3 (Orta) | 3-4 hafta | 2 | 1 | 1 | ~40 |
| Aşama 4 (Düşük) | 6-8 hafta | 2-3 | 1 | 1 | ~85 |
| **TOPLAM** | **~16-20 hafta** | | | | **~200 kişi-gün** |

---

## ✅ BAŞARI KRİTERLERİ (Definition of Done)

### Launch Criteria (Aşama 1)
- [ ] Firebase Functions production'da çalışıyor
- [ ] CI/CD pipeline yeşil (main branch)
- [ ] TestFlight external beta: 0 crash, 0 critical bug
- [ ] App Store Connect submission accepted
- [ ] App Store review passed (ilk submit)

### Quality Criteria (Aşama 2)
- [ ] Unit test coverage > 80% (ViewModels + Services)
- [ ] Snapshot tests: 0 regression
- [ ] Dark mode: 100% view coverage
- [ ] Performance: Launch < 2s, Scroll 60fps, Memory < 150MB
- [ ] Security: App Check enabled, Rules audit passed, Pinning active

### UX Criteria (Aşama 3)
- [ ] Micro-interactions: Tüm button/toggle/card
- [ ] Animations: 60fps, reduce motion respected
- [ ] Onboarding: %90 completion rate (TestFlight)
- [ ] Widgets: 3 widget family, < 5% battery impact
- [ ] Live Activities: Timer accuracy ±1s

### Advanced Criteria (Aşama 4+)
- [ ] Watch app: TestFlight approved
- [ ] Catalyst: Mac App Store ready
- [ ] HealthKit: Verified data accuracy
- [ ] IAP: Sandbox + Production tested
- [ ] Localization: 6 dil, native QA passed

---

## 🎯 NEXT IMMEDIATE ACTIONS (Bu Hafta)

1. **Firebase Functions Deploy** - `cd functions && npm run deploy` (billing enable check)
2. **GitHub Secrets Config** - Repository Settings → Secrets → 4 secret ekle
3. **Fastlane Test** - `bundle exec fastlane build_dev` local test
4. **OpenFoodFacts Verification** - ScanViewModel.integration test et
5. **RecipeDetailView Fixes** - Favorite toggle, Share sheet implementation
6. **Dark Mode Audit** - Tüm view'ları `AppColor` kullanımına çevir

---

## 📝 NOTLAR

- **Meal Planning Calendar** ve **Household Sharing** son oturumda tamamlandı ✅
- **RecipeDetailView cookTimeMinutes fix** applied across all views ✅
- **RecipeListView** created and added to Xcode project ✅
- **OpenFoodFacts** kodda var ama entegrasyon doğrulanmadı ⚠️
- **Firebase Functions** local'de hazır, deploy edilmedi ⚠️
- Bu plan dinamiktir - her sprint review'de güncellenmelidir
- Paralel task'lar bağımlılıkları olmayanlardır, aynı sprint'te yapılabilir

---

**Plan Hazırlandı:** 2026-08-04  
**Sonraki Review:** Sprint 1 bitiminde (Aşama 1 tamamlandıktan sonra)  
**Sorumlu:** Geliştirme Ekibi