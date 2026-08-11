# NeYesem iOS App - MANUEL ADIMLAR DETAYLI REHBERİ

**Versiyon:** 1.0.0  
**Tarih:** 2026-08-07  
**Durum:** Adım 1 başlangıç - Firebase Project Setup  

---

## 📋 GENEL BAKIŞ

Bu rehber **9 manuel aksiyonun** her birini **ekran bazlı, tıklama tıklama** anlatır. Her adım bağımsızdır, sırayla yapılmalıdır.

**Toplam 9 Adım:**
1. ✅ **Firebase Project Setup** (Bu dosya - ŞU AN BURADASINIZ)
2. ⏳ APNs Auth Key (FCM için)
3. ⏳ Firebase Functions Deploy
4. ⏳ Firestore Security Rules & Indexes Deploy
5. ⏳ GitHub Actions Secrets Config
6. ⏳ App Store Connect Metadata & Assets (Screenshots + Videos)
7. ⏳ TestFlight Internal Beta
8. ⏳ TestFlight External Beta
9. ⏳ App Store Submission & Release

---

## 🎯 ADIM 1: FIREBASE PROJECT SETUP (Tamamlanınca ✅ işaretle)

**Süre:** ~45-60 dakika  
**Gereksinim:** Google hesabı, kredi kartı (Blaze plan için)

---

### 1.1 Firebase Console'a Giriş
- [ ] Tarayıcıda **[console.firebase.google.com](https://console.firebase.google.com)** aç
- [ ] Google hesabınla giriş yap
- [ ] **"Proje ekle" / "Add project"** butonuna tıkla (mavi buton, sağ üstte)

### 1.2 Proje Oluştur
| Alan | Değer | Yapıldı? |
|------|-------|----------|
| Proje adı | `neyesem-app` | [ ] |
| Google Analytics | Açık (önerilen) | [ ] |
| Analytics konumu | `Turkey` veya `United States` | [ ] |

- [ ] **"Proje oluştur" / "Create project"** tıkla
- [ ] 30-60 sn bekle → **"Devam et" / "Continue"**

### 1.3 iOS Uygulaması Ekle
- [ ] Proje dashboard'unda **"iOS" / "</>" (iOS ikonu)** tıkla
- [ ] **Paket kimliği (Bundle ID):** `com.neyesem.NeYesem` ← **BİREBİR KOPYALA**
- [ ] **Uygulama takma adı:** `NeYesem iOS`
- [ ] **App Store ID:** Boş bırak
- [ ] **"Uygulamayı kaydet" / "Register app"**

### 1.4 GoogleService-Info.plist İndir ve Xcode'a Ekle ⭐ KRİTİK
- [ ] **"GoogleService-Info.plist" indir** butonuna tıkla → `Downloads` klasörüne iner
- [ ] **Xcode'u aç** → `NeYesem.xcodeproj` (veya `.xcworkspace`)
- [ ] Sol panelde `NeYesem` projesine **sağ tık** → **"Add Files to 'NeYesem'..."**
- [ ] İndirdiğin `GoogleService-Info.plist` seç
- [ ] Seçenekler kontrol et:
  - [ ] ✅ **Copy items if needed**
  - [ ] ✅ **Create groups**
  - [ ] ✅ **Target: NeYesem** (app target'ı seçili)
- [ ] **"Add"** de

**Doğrulama:**
- [ ] Xcode sol panelde `NeYesem` grubunun altına `GoogleService-Info.plist` eklendi mi?
- [ ] `NeYesemApp.swift` içinde `FirebaseApp.configure()` çağrısı var mı? (Zaten var)

### 1.5 Authentication Etkinleştir
- [ ] Sol menü: **Build → Authentication**
- [ ] **"Başlayın" / "Get started"**
- [ ] **Sign-in method** sekmesi
- [ ] Şunları **ETKİNLEŞTİR** (kalem → Etkinleştir → Kaydet):
  - [ ] ✅ **Anonymous** (anonim) - **ZORUNLU**
  - [ ] ✅ **Email/Password** (e-posta/şifre)
- [ ] **Authorized domains** altına ekle:
  - [ ] `neyesem.app`
  - [ ] `localhost`

### 1.6 Firestore Database Oluştur
- [ ] Sol menü: **Build → Firestore Database**
- [ ] **"Veritabanı oluştur" / "Create database"**
- [ ] **Güvenlik kuralları:** **"Üretim modunda başlat" / "Start in production mode"** ⚠️ Test modu DEĞİL
- [ ] **Konum:** `europe-west1` (veya `us-central1`) → **NOT AL: _______________**
- [ ] **"Etkinleştir" / "Enable"**

### 1.7 Cloud Storage Etkinleştir
- [ ] Sol menü: **Build → Storage**
- [ ] **"Başlayın" / "Get started"**
- [ ] **Güvenlik kuralları:** **"Üretim modunda başlat" / "Start in production mode"**
- [ ] **Konum:** Firestore ile **AYNI** (yukarıdaki not aldığın konum)
- [ ] **"Bitti" / "Done"**

### 1.8 Cloud Functions Etkinleştir (Blaze Plan GEREKLİ)
- [ ] Sol menü: **Build → Functions**
- [ ] **"Başlayın" / "Get started"**
- [ ] **Plan seçimi:** **"Blaze (Kullandığın kadar öde)"** seç → Faturalandırma hesabı bağla
  - ⚠️ **Functions FREE tier (Spark plan) DA DEPLOY EDİLEMEZ**
- [ ] **Konum:** Firestore/Storage ile **AYNI**
- [ ] **"Functions'ı etkinleştir" / "Enable Functions"**

### 1.9 Crashlytics Etkinleştir
- [ ] Sol menü: **Release & Monitor → Crashlytics**
- [ ] **"Crashlytics'i etkinleştir" / "Enable Crashlytics"**
- [ ] **iOS** seç → SDK kurulum talimatları (kodda zaten var)
- [ ] **"Etkinleştir" / "Enable"**

### 1.10 Cloud Messaging (FCM) Etkinleştir
- [ ] Sol menü: **Engage → Messaging**
- [ ] **"Etkinleştir" / "Enable"** (APNs ayarları Adım 2'de)

### 1.11 App Check Etkinleştir
- [ ] Sol menü: **Build → App Check**
- [ ] **Uygulamalar** sekmesi → `NeYesem iOS` seç
- [ ] **Sağlayıcılar:**
  - [ ] ✅ **DeviceCheck** (iOS 11+) - Minimum zorunlu
  - [ ] ✅ **App Attest** (iOS 14+) - Önerilen
- [ ] **"Kaydet" / "Save"**

---

## ✅ ADIM 1 TAMAMLAMA KONTROL LİSTESİ

| # | Kontrol Noktası | Yapıldı? |
|---|-----------------|----------|
| 1 | Proje `neyesem-app` oluşturuldu | [ ] |
| 2 | iOS app `com.neyesem.NeYesem` eklendi | [ ] |
| 3 | `GoogleService-Info.plist` Xcode'a eklendi (Target: NeYesem) | [ ] |
| 4 | Authentication: Anonymous + Email/Password etkin | [ ] |
| 5 | Firestore: **Production mode**, konum not alındı | [ ] |
| 6 | Cloud Storage: **Production mode**, **Aynı konum** | [ ] |
| 7 | Cloud Functions: **Blaze plan**, **Aynı konum** | [ ] |
| 8 | Crashlytics etkin | [ ] |
| 9 | Cloud Messaging etkin | [ ] |
| 10 | App Check: DeviceCheck + App Attest etkin | [ ] |

**Firestore/Functions/Storage Konumu:** `___________________` (buraya yaz)

---

## 📝 NOTLAR ALANI (Adım 1 sırasında aldığın notlar)

```
Firebase Project ID: _______________
Firestore Konumu: _______________
Blaze Plan Billing Account: _______________
GoogleService-Info.plist API Key: _______________ (güvenlik için sadece son 4 hane)
```

---

## ➡️ ADIM 1 BİTTİ - ADIM 2'YE GEÇİŞ

**Adım 1 tüm kutucuklar ✅ oldu mu?** → **ADIM 2: APNs Auth Key (FCM için)** dosyasını aç.

**Dosya konumu:** `MANUAL_STEP_02_APNS_AUTH_KEY.md` (yarın oluşturacağım)

---

## 🔄 NASIL DEVAM EDERSİN YARIN?

1. Bu dosyayı aç (`MANUAL_STEPS_DETAILED_GUIDE.md`)
2. En altta **"ADIM 1 BİTTİ - ADIM 2'YE GEÇİŞ"** yazan yeri bul
3. `MANUAL_STEP_02_APNS_AUTH_KEY.md` dosyasını aç (ben yarın oluşturacağım)
4. Oradaki adım adım talimatları uygula
5. Her adım bitince bir sonraki dosyayı aç

**Her adım ayrı dosyada olacak:**
- `MANUAL_STEP_01_FIREBASE_SETUP.md` ← **BU DOSYA**
- `MANUAL_STEP_02_APNS_AUTH_KEY.md`
- `MANUAL_STEP_03_FIREBASE_FUNCTIONS_DEPLOY.md`
- `MANUAL_STEP_04_FIRESTORE_RULES_INDEXES.md`
- `MANUAL_STEP_05_GITHUB_SECRETS.md`
- `MANUAL_STEP_06_APP_STORE_ASSETS.md`
- `MANUAL_STEP_07_TESTFLIGHT_INTERNAL.md`
- `MANUAL_STEP_08_TESTFLIGHT_EXTERNAL.md`
- `MANUAL_STEP_09_APP_STORE_SUBMISSION.md`

---

*Oluşturulma: 2026-08-07 - NeYesem Release Preparation*