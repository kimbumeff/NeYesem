# Ne Yesem?

"Mutfağını bilen uygulama." Evdeki malzemelerini tut, elindekilerle yapabileceğin tarifleri bul, eksikleri alışveriş listesine at.

Ürün ve teknik kararlar: [docs/PRODUCT_BRIEF.md](docs/PRODUCT_BRIEF.md), [docs/TECHNICAL_SPEC.md](docs/TECHNICAL_SPEC.md), [docs/AI_SPEC.md](docs/AI_SPEC.md).

## Durum: v0.1 (çekirdek döngü)

Çalışanlar (CI'da test ediliyor):

- **Dolabım**: elle ekle/düzenle/sil, kategoriye göre gruplama, "2L süt" gibi yazımları miktar+birime çevirme. Miktar bilinmiyorsa uydurulmaz.
- **Tarif keşfi**: "Dolabımdakilerle", "1 Malzeme Al", "Tüm Tarifler"; kategori/süre/tercih filtreleri, arama. Eşleştirme deterministik, AI çağrısı yok.
- **Alerji ve sevilmeyenler**: alerjen içeren tarifler gizlenir (malzeme listesine göre, deterministik).
- **Tarif detayı**: var/eksik malzemeler, eksikleri listeye ekleme, adım adım pişirme modu (zamanlayıcı, ekran kapanmaz).
- **Alışveriş**: ekle, işaretle, "Dolabına ekleyelim mi?", alınanları dolaba aktarma.
- 27 orijinal tarif (`Packages/NeYesemCore/Sources/NeYesemCore/Resources/recipes.json`).

Bilerek sonraya bırakılanlar: hesap/giriş ve Firestore senkronu, hane paylaşımı, AI fotoğraf tarama, AI Chef, abonelik. Veriler şimdilik yalnızca cihazda (`KitchenPersistence` arkasında; Firestore'a geçiş tek bir implementasyon değişikliği).

## Yapı

```
Packages/NeYesemCore   Saf Swift iş mantığı (Linux'ta da test edilir)
App/Sources            SwiftUI uygulaması (iOS 17+)
AppUITests             Çekirdek döngüyü gerçekten tıklayan UI testleri + ekran görüntüleri
project.yml            XcodeGen tanımı (Xcode projesi CI'da üretilir, repoda tutulmaz)
```

## Derleme (Mac gerekmez)

Her `mvp` push'unda GitHub Actions:

1. `core-tests`: Linux'ta `swift test`
2. `ios`: macOS'ta XcodeGen → `xcodebuild test` (simülatör, UI testleri, ekran görüntüleri)
3. `publish-results`: loglar ve ekran görüntüleri `ci-results` branch'ine yazılır

Mac'te yerelde: `brew install xcodegen && xcodegen generate && open NeYesem.xcodeproj`
