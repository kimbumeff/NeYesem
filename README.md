# Ne Yesem?

"Mutfağını bilen uygulama." Evdeki malzemelerini tut, elindekilerle yapabileceğin tarifleri bul, eksikleri alışveriş listesine at.

Ürün ve teknik kararlar: [docs/PRODUCT_BRIEF.md](docs/PRODUCT_BRIEF.md), [docs/TECHNICAL_SPEC.md](docs/TECHNICAL_SPEC.md), [docs/AI_SPEC.md](docs/AI_SPEC.md).

## Durum: v0.2 (çekirdek döngü + hesap ve bulut senkronu)

Çalışanlar (CI'da test ediliyor):

- **Dolabım**: elle ekle/düzenle/sil, kategoriye göre gruplama, "2L süt" gibi yazımları miktar+birime çevirme. Miktar bilinmiyorsa uydurulmaz.
- **Tarif keşfi**: "Dolabımdakilerle", "1 Malzeme Al", "Tüm Tarifler"; kategori/süre/tercih filtreleri, arama. Eşleştirme deterministik, AI çağrısı yok.
- **Alerji ve sevilmeyenler**: alerjen içeren tarifler gizlenir (malzeme listesine göre, deterministik).
- **Tarif detayı**: var/eksik malzemeler, eksikleri listeye ekleme, adım adım pişirme modu (zamanlayıcı, ekran kapanmaz).
- **Alışveriş**: ekle, işaretle, "Dolabına ekleyelim mi?", alınanları dolaba aktarma.
- 27 orijinal tarif (`Packages/NeYesemCore/Sources/NeYesemCore/Resources/recipes.json`).
- **Hesap (isteğe bağlı)**: Apple ile giriş, dolap/alışveriş/tercihlerin Firestore'a senkronu (çevrimdışı da çalışır), çıkış, uygulama içinden hesap silme. Giriş yapılmazsa her şey cihazda kalır.

Bilerek sonraya bırakılanlar: hane paylaşımı, AI fotoğraf tarama, AI Chef, abonelik.

## Bulut senkronu nasıl çalışır

- Veri yolu: `users/{uid}/inventory/{id}`, `users/{uid}/shopping/{id}`, `users/{uid}/settings/preferences`. Kurallar: [firebase/firestore.rules](firebase/firestore.rules) (yalnızca kendi verine erişim + alan doğrulama), CI'da emülatörle test edilir.
- İlk girişte cihazdaki ve buluttaki veriler birleştirilir (aynı kayıtta en yeni düzenleme kazanır; alerjiler hiçbir zaman düşürülmez). Bu mantık `NeYesemCore/Sync.swift` içinde ve Linux'ta test ediliyor.
- Çıkışta cihazdaki kopya silinir; veriler hesapta kalır.

### Gerçek cihazda açmak için (bir kerelik)

1. `GoogleService-Info.plist` dosyasını `App/Resources/` içine koy (repoya girmez, `.gitignore`'da). Dosya yoksa uygulama hesapsız modda çalışır.
2. Firebase Console → Authentication → Sign-in method → **Apple**'ı etkinleştir.
3. Apple Developer → Identifiers → `com.neyesem.app` → **Sign In with Apple** yeteneğini aç.
4. Kuralları yayınla: `cd firebase && npx firebase-tools deploy --only firestore:rules`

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
