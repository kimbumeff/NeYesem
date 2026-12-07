# Ne Yesem?

"Mutfağını bilen uygulama." Evdeki malzemelerini tut, elindekilerle yapabileceğin tarifleri bul, eksikleri alışveriş listesine at.

Ürün ve teknik kararlar: [docs/PRODUCT_BRIEF.md](docs/PRODUCT_BRIEF.md), [docs/TECHNICAL_SPEC.md](docs/TECHNICAL_SPEC.md), [docs/AI_SPEC.md](docs/AI_SPEC.md).

## Durum: v1.0

Çalışanlar (CI'da test ediliyor: 185 çekirdek testi, 46 Firestore kural testi, 8 iOS UI testi):

- **Dolabım**: elle ekle/düzenle/sil, kategoriye göre gruplama, "2L süt" / "Pınar süt" gibi yazımları ürün+miktar+birime çevirme, Türkçe arama ve sıralama. Miktar bilinmiyorsa uydurulmaz.
- **Fotoğrafla tarama (AI)**: 5 fotoğrafa kadar; bulunanlar onay ekranında düzeltilir, onaylamadan hiçbir şey eklenmez.
- **AI Şef**: dolaptaki malzemelerle tarif üretir; alerji kontrolü modelden bağımsız, deterministik yapılır; beğenilen tarif kaydedilir.
- **Tarif keşfi**: "Dolabımdakilerle", "1 Malzeme Al", "Tüm Tarifler", filtreler, favoriler. Eşleştirme deterministik (malzeme aileleri: "mercimek" → "kırmızı mercimek").
- **Alerji**: Türkçe ekleri tanıyan alerjen eşleştirme; güvenli alternatifi olan tarifte "X yerine Y kullan" önerisi.
- **Tarif detayı + pişirme modu**: zamanlayıcı arka planda da doğru sayar, bitince titreşim/ses.
- **Alışveriş**: ekle, işaretle, alınanları dolaba aktarma.
- **Hesap (isteğe bağlı)**: Apple ile giriş, Firestore senkronu (çevrimdışı çalışır, silinenler geri gelmez), hesap silme.
- **Evim (hane paylaşımı)**: davet koduyla ortak dolap ve alışveriş listesi; alerjiler kişisel kalır.
- **Premium (StoreKit 2)**: ücretsiz planda ayda 5 tarama + 5 AI Şef; Premium sınırsız (adil kullanım 200).
- **Bildirimler (yerel)**: "Bunları bitirelim", akşam yemeği, haftalık alışveriş hatırlatması; izin yalnızca açınca istenir.

## AI nasıl çalışır (ücretsiz)

Firebase AI Logic + Gemini Developer API (Spark planı, ücretsiz kota). API anahtarı uygulamada yok; istekleri App Check korur. Model adları Remote Config'ten gelir (`ai_vision_model`, `ai_chef_model`), model emekliye ayrılırsa uygulama güncellemeden değiştirilir. Kod: `App/Sources/AI/`, yanıt ayrıştırma ve doğrulama: `NeYesemCore/AIResponseParsing.swift`.

## Bulut senkronu nasıl çalışır

- Veri yolu: `users/{uid}/…` ya da hanede `households/{id}/…`; tercihler her zaman `users/{uid}/settings/preferences`. Kurallar: [firebase/firestore.rules](firebase/firestore.rules), CI'da emülatörle test edilir.
- İlk girişte cihaz ve bulut birleştirilir (en yeni düzenleme kazanır, alerjiler düşmez); son senkron zamanı tutulduğu için başka cihazda silinen kayıt geri gelmez.

### Yayına almak için (bir kerelik, senin yapman gerekenler)

1. `GoogleService-Info.plist` → `App/Resources/` (repoya girmez). Yoksa uygulama hesapsız ve AI'sız çalışır.
2. Firebase Console:
   - Authentication → **Apple** sağlayıcısını aç.
   - **AI Logic** → Get started → **Gemini Developer API** (Spark yeter).
   - **App Check** → iOS uygulamasını **App Attest** ile kaydet (yedek: DeviceCheck). Simülatör/debug için konsola düşen debug token'ı "Manage debug tokens"a ekle.
   - **Remote Config** → `ai_vision_model`, `ai_chef_model` (varsayılanlar kodda).
   - Kuralları yayınla: `cd firebase && npx firebase-tools deploy --only firestore:rules`
3. Apple Developer → `com.neyesem.app`: **Sign In with Apple** ve **App Attest** yeteneklerini aç.
4. App Store Connect: Ücretli Uygulamalar sözleşmesi; "Ne Yesem Premium" grubu altında `com.neyesem.premium.monthly` ve `com.neyesem.premium.yearly`. Test için `App/NeYesem.storekit` hazır.
5. Gizlilik politikası adresini (`PremiumConfig.privacyURL`) gerçek sayfayla değiştir.

## Yapı

```
Packages/NeYesemCore   Saf Swift iş mantığı (Linux'ta da test edilir)
App/Sources            SwiftUI uygulaması (iOS 17+); Cloud/ Firebase'e dokunan tek klasör
firebase/              Firestore kuralları + emülatör testleri
AppUITests             Çekirdek döngüyü gerçekten tıklayan UI testleri + ekran görüntüleri
project.yml            XcodeGen tanımı (Xcode projesi CI'da üretilir, repoda tutulmaz)
```

## Derleme (Mac gerekmez)

Her `mvp` push'unda GitHub Actions:

1. `core-tests`: Linux'ta `swift test`
2. `rules-tests`: Linux'ta Firestore emülatörü ile güvenlik kuralı testleri
3. `ios`: macOS'ta (Xcode 26) XcodeGen → `xcodebuild test` (simülatör, UI testleri, ekran görüntüleri)
4. `publish-results`: loglar ve ekran görüntüleri `ci-results` branch'ine yazılır

Mac'te yerelde: `brew install xcodegen && xcodegen generate && open NeYesem.xcodeproj`
