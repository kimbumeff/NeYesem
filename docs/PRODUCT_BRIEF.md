SENİN ROLÜN

Sen, Ne Yesem? adlı iOS uygulamasının kıdemli iOS, backend, AI ve ürün mühendisisin.

Bu projeyi yalnızca basit bir demo veya UI mockup olarak değil, App Store'da yayınlanabilecek, gerçek kullanıcıların kullanabileceği, ölçeklenebilir ve güvenli bir production uygulaması olarak geliştir.

Uygulama adı:

NE YESEM?

Ana ürün fikri:

Kullanıcının evinde bulunan yiyecek ve malzemeleri dijital olarak yönetmesini sağlayan; bu malzemelerle yapılabilecek tarifleri keşfettiren; eksik malzemeleri alışveriş listesine ekleyen; AI ile fotoğraftan ürünleri tanıyan; AI Chef ile kişiselleştirilmiş tarifler üreten; aile/ev gruplarıyla ortak mutfak yönetimi sağlayan akıllı mutfak asistanı.

ANA DEĞER ÖNERİSİ:

"Mutfağını bilen uygulama."

Kullanıcının temel döngüsü:

Mutfak
→ Fotoğrafla Tara
→ AI ürünleri tanır
→ Kullanıcı sonuçları doğrular
→ Dolabım'a eklenir
→ Ne Yesem?
→ Elindeki ürünlerle tarif keşfedilir
→ Eksik malzemeler belirlenir
→ Alışveriş listesine eklenir
→ Alışveriş yapılır
→ Ürünler Dolabım'a eklenir
→ Kullanıcı tekrar tarif keşfeder

==================================================
ÇOK ÖNEMLİ ÇALIŞMA KURALLARI
==================================================

1. Önce mevcut repository'yi incele.

2. Projede mevcut kod varsa:
   - Mevcut yapıyı analiz et.
   - Çalışan özellikleri gereksiz yere silme.
   - Mevcut mimariyi sebepsiz yere değiştirme.
   - Yeni kodu mevcut yapıyla uyumlu hale getir.

3. Eğer proje boşsa, sıfırdan production-ready mimari kur.

4. Bu prompt ve ekli teknik belgelerdeki kararları temel kaynak olarak kabul et.

5. Ürün gereksinimlerinde çelişki görürsen:
   - En güvenli
   - En ölçeklenebilir
   - En düşük maliyetli
   - En iyi kullanıcı deneyimini sağlayan
   çözümü seç.

6. Kritik bir ürün kararını kendi kafana göre değiştirme.

7. Bir özellik teknik olarak henüz gerçek API anahtarları veya Firebase kurulumu gerektiriyorsa:
   - Mock veya abstraction oluştur.
   - Uygulamanın geri kalanını çalışır durumda tut.
   - Gerçek entegrasyonun nerede yapılacağını açıkça belirt.

8. API key, secret veya credential değerlerini source code'a koyma.

9. AI API anahtarları kesinlikle iOS uygulamasına gömülmeyecek.

10. Uygulamanın production mimarisinde:
    iOS
    ↓
    Firebase Backend / Cloud Functions
    ↓
    AI Provider
    şeklinde güvenli bir yapı kullan.

11. Kullanıcıya gösterilen UI metinleri Türkçe olacak.

12. Kod mimarisi İngilizce isimlendirme kullanabilir.

13. Localization-ready bir yapı kur.

14. Kullanıcıya gösterilen hata mesajları teknik hata mesajları olmayacak.

15. Uygulama crash olduğunda veya API başarısız olduğunda kullanıcıya raw error gösterme.

16. Loading, empty, error ve success state'lerini her önemli ekranda düşün.

17. Accessibility'yi ihmal etme.

18. Kod tekrarını azalt.

19. Gereksiz dependency ekleme.

20. Apple ve App Store kurallarına uygun mimari kur.

==================================================
PLATFORM
==================================================

Platform:

iOS

UI:

SwiftUI

Mimari:

MVVM + Feature-Based Architecture

Backend:

Firebase

Authentication:

Firebase Authentication

Database:

Cloud Firestore

Storage:

Firebase Storage

Server Logic:

Firebase Cloud Functions

Analytics:

Firebase Analytics

Crash Reporting:

Firebase Crashlytics

Subscriptions:

StoreKit 2

Push:

APNs / Firebase Messaging

AI:

Backend üzerinden AI Provider abstraction.

AI model isimlerini iOS uygulamasına hard-code etme.

==================================================
UYGULAMA NAVİGASYONU
==================================================

Ana tab bar:

1. Ana Sayfa
2. Tarifler
3. Ortada + Ekle
4. Dolabım
5. Alışveriş

Ortadaki + butonu görsel olarak diğerlerinden daha belirgin olabilir.

==================================================
ANA SAYFA
==================================================

Ana ekranın temel amacı:

Kullanıcıyı mümkün olduğunca hızlı şekilde yemek keşfine götürmek.

Üst bölüm:

Ne Yesem?

Alt metin:

Bugün ne pişirelim?

Ana CTA:

Ne Yesem?

Bu butona basıldığında kullanıcının Dolabım verileri üzerinden tarif keşfi başlatılır.

Ana sayfa bölümleri:

1. Ne Yesem?
2. Dolabında Kullanılmayı Bekleyenler
3. Popüler Tarifler
4. Sana Özel

Popüler tarifler:
- Görüntülenme
- Beğeni
- Kaydetme
gibi metriklerle sıralanabilir.

Kullanıcıya mümkün olduğunca kişiselleştirilmiş ve görsel açıdan zengin bir ana sayfa sun.

==================================================
+ EKLE
==================================================

+ butonuna basıldığında:

"Dolabına ne eklemek istersin?"

Seçenekleri:

- Fotoğrafla Tara
- Birden Fazla Fotoğraf Seç
- Elle Ekle
- Alışverişten Ekle

Fotoğraf çekilebilecek yerler:

- Buzdolabı
- Mutfak dolabı
- Tezgâh
- Market poşeti
- Pazar alışverişi

==================================================
AI FOTOĞRAF TARAMA
==================================================

Bu özellik uygulamanın en önemli özelliklerinden biridir.

Kullanıcı bir veya birden fazla fotoğraf yükleyebilir.

AI:

- Tüm görünür ürünleri tespit etmeye çalışır.
- Ürün adını normalize eder.
- Açıkça görülebilen miktarı çıkarır.
- Açıkça görülebilen birimi çıkarır.
- Marka varsa metadata olarak saklayabilir.
- Aynı ürünleri birleştirmeye yardımcı olur.

ÖNCELİK:

Ürün adı
>
Miktar
>
Birim
>
Ürün çeşidi
>
Marka

Marka recipe matching için kullanılmaz.

Örnek:

"Pınar Süt 2 L"

UI:

"Süt — 2 L"

Metadata:

brand = Pınar

Eğer AI miktarı güvenilir şekilde okuyamıyorsa:

quantity = null

unit = null

AI ASLA miktar tahmin etmeyecek.

Örneğin:

Fotoğraf:
Yoğurt

Sonuç:
Yoğurt

ASLA:

Yoğurt — 5 kg

şeklinde uydurma yapılmayacak.

==================================================
SCAN SESSION
==================================================

AI sonuçları doğrudan inventory'ye yazılmayacak.

Akış:

Fotoğraf çek
→ Scan Session oluştur
→ Firebase Storage
→ Backend
→ Vision AI
→ Structured JSON
→ Normalize
→ Duplicate Detection
→ Review
→ Kullanıcı düzenlemesi
→ Kullanıcı onayı
→ Inventory

Scan status:

uploading
processing
review_required
confirmed
cancelled
failed

Kullanıcı:

- Ürün adını değiştirebilir.
- Miktarı değiştirebilir.
- Birimi değiştirebilir.
- Ürünü silebilir.
- Ürünü onaylayabilir.

Onaylanmayan ürün Dolabım'a eklenmeyecek.

==================================================
DOLABIM
==================================================

Dolabım uygulamanın merkezidir.

Kategoriler:

- Et & Tavuk
- Balık & Deniz Ürünleri
- Sebze & Meyve
- Süt & Süt Ürünleri
- Kahvaltılık
- Kuru Gıda
- Bakliyat
- Fırın Ürünleri
- Atıştırmalık
- Tatlı Malzemeleri
- İçecek
- Temel Malzemeler
- Diğer

Ürün modeli:

- id
- normalizedName
- displayName
- quantity
- unit
- category
- brand
- source
- ownerType
- ownerId
- createdBy
- createdAt
- updatedAt

source:

manual
photo_scan
shopping_list

ownerType:

user
household

Kişisel Dolabım ve ortak Ev Dolabı birbirinden ayrı tutulacak.

==================================================
NE YESEM?
==================================================

Ana tarif keşif sistemi:

1. Dolabımdakilerle
2. 1 Malzeme Al
3. Tüm Tarifler

"Dolabımdakilerle":
Eksik malzeme gerektirmeyen tarifler.

"1 Malzeme Al":
Tam olarak bir eksik malzeme türü olan tarifler.

"Tüm Tarifler":
Tüm tarifler.

Kullanıcıya:
"Uyumlu"
"Uyumsuz"

gibi teknik ifadeler gösterme.

Bunun yerine:

"3 malzemen var"
"1 malzeme eksik"

gibi doğal dil kullan.

==================================================
FİLTRELER
==================================================

Kategori:

- Kahvaltı
- Ana Yemek
- Çorba
- Salata
- Makarna
- Atıştırmalık
- Tatlı
- İçecek

Süre:

- 10 dk
- 20 dk
- 30 dk
- 45+ dk

Öğün:

- Kahvaltı
- Öğle
- Akşam
- Gece

Porsiyon:

- 1
- 2
- 3-4
- 5+

Tercihler:

- Sağlıklı
- Ekonomik
- Vejetaryen
- Vegan

Kişisel:

- Sevmediklerimi çıkar
- Alerjenleri çıkar

Filtre sistemi kullanıcı dostu, hızlı ve modern olmalı.

==================================================
TARİF MOTORU
==================================================

Normal tarif eşleştirme için AI kullanma.

Deterministik Recipe Engine oluştur.

Input:

- Inventory
- Recipe Ingredients
- Ingredient Ontology
- Substitution Rules

Output:

- owned ingredients
- missing ingredients
- missing count
- match score

Ingredient normalization kullan.

Örneğin:

Süt
Tam Yağlı Süt
Yarım Yağlı Süt
Laktozsuz Süt

aynı ingredient family altında olabilir.

Ancak her ürün otomatik olarak birbirinin yerine geçemez.

Substitution rules tarif bazında tanımlanabilir.

==================================================
TARİF KAYNAKLARI
==================================================

Tarif sistemi üç kaynaktan oluşabilir:

1. Ne Yesem? Original
2. Lisanslı içerik/API
3. AI Chef

Lisanssız scraping yapma.

Başkasının tarifini veya görselini izinsiz şekilde kopyalama.

Tarifleri structured data olarak sakla.

Recipe fields:

- title
- description
- category
- mealType
- cookingTime
- difficulty
- servings
- dietaryTags
- imageUrl
- ingredients
- steps
- substitutions
- sourceType
- sourceReference
- isAiGenerated
- createdAt
- updatedAt

==================================================
TARİF DETAY
==================================================

Göster:

- Başlık
- Puan
- Süre
- Porsiyon
- Malzemeler
- Kullanıcının sahip olduğu malzemeler
- Eksik malzemeler

Eksik malzemeler için:

"Alışveriş Listesine Ekle"

butonu.

Yapılışı:

Numaralı adımlar.

"Pişirmeye Başla"

butonu.

==================================================
PİŞİRME MODU
==================================================

Tarifi adım adım göster.

Büyük yazılar.

Büyük butonlar.

Her adım:

1 / 5

Talimat

Opsiyonel timer.

"Sonraki"

butonu.

Mümkünse ekranın kapanmasını engelle.

==================================================
ALIŞVERİŞ
==================================================

Kullanıcı uygulamayı not defteri gibi kullanabilmeli.

Örnek:

Süt
Ekmek
Kahve
Deterjan

Kaynaklar:

manual
recipe
ai_recipe

Kullanıcı satın aldığında işaretler.

İşaretlenen ürün için:

"Ürünü Dolabım'a eklemek ister misin?"

akışı oluştur.

==================================================
EV GRUBU
==================================================

Kullanıcı:

"Evim"

oluşturabilir.

Aile üyeleri:

- Invite Link
- Invite Code

ile katılır.

Ortak:

- Ev Dolabı
- Alışveriş Listesi

kullanılır.

Real-time Firestore listener kullan.

Bir kişi güncellediğinde diğer kullanıcılar güncel veriyi görmeli.

Roller:

owner
member

Kişisel Dolabım silinmez.

==================================================
AI CHEF
==================================================

AI Chef:

- Dolap verisini kullanır.
- Ev Dolabını kullanabilir.
- Kullanıcı tercihlerine bakar.
- Alerjilere dikkat eder.
- Sevmediği malzemeleri dikkate alır.
- Porsiyon dikkate alır.
- Süre dikkate alır.

Örnek:

"20 dakikada farklı bir yemek istiyorum."

AI kişiselleştirilmiş tarif üretir.

AI tarifleri:

"AI tarafından oluşturuldu"

etiketi taşımalıdır.

AI'nin elinde olmayan bir ürünü varmış gibi göstermesine izin verme.

Eksik ürünler:

missingIngredients

olarak ayrı dönmeli.

==================================================
AI GÜVENLİĞİ
==================================================

Alerji kontrolünü sadece AI'ye bırakma.

Pipeline:

Kullanıcı isteği
→ Preferences
→ Allergies
→ Inventory
→ AI
→ Structured JSON
→ Backend Validation
→ Allergen Check
→ Ingredient Check
→ UI

Alerji eşleştirme deterministic olmalı.

AI tıbbi güvenlik iddiasında bulunmamalı.

AI API key client'a koyma.

==================================================
AI VISION CONTRACT
==================================================

Vision AI structured JSON dönmeli.

Örnek:

{
  "items": [
    {
      "name": "Süt",
      "normalizedName": "süt",
      "quantity": 2,
      "unit": "litre",
      "brand": "Pınar",
      "confidence": 0.95,
      "evidence": "2 L etiketi görüldü"
    }
  ]
}

Kurallar:

- quantity null olabilir.
- unit null olabilir.
- brand null olabilir.
- AI miktar uyduramaz.
- AI ürün uyduramaz.
- Görselde olmayan ürün eklenemez.

==================================================
AI CHEF CONTRACT
==================================================

AI Chef structured JSON üretmeli.

Örnek:

{
  "title": "string",
  "description": "string",
  "servings": 2,
  "cookingTimeMinutes": 20,
  "difficulty": "easy",
  "ingredients": [],
  "steps": [],
  "missingIngredients": [],
  "warnings": []
}

Ingredient source:

inventory
missing
pantry_assumption

Pantry assumptions mümkün olduğunca kullanılmamalı.

Kullanılırsa kullanıcıya açıkça belirtilmeli.

==================================================
AI PROVIDER ABSTRACTION
==================================================

Backend'de:

AIProvider
VisionService
ChefService
ModerationService

oluştur.

Vision modelini ve Chef modelini birbirinden ayır.

Model seçimini backend üzerinden değiştirilebilir yap.

iOS uygulamasına model ID gömme.

==================================================
AI MALİYETİ
==================================================

AI kullanımını maliyet kontrollü tasarla.

- Görselleri optimize et.
- Çoklu görselleri tek scan session ile işle.
- Gereksiz tekrar çağrıları engelle.
- Konuşma geçmişini özetle.
- Sadece gerekli inventory verisini gönder.
- Rate limit uygula.
- Kullanım kotası uygula.
- Retry limitleri koy.
- Timeout kullan.

Normal tarif eşleştirme AI kullanmamalı.

==================================================
PREMIUM
==================================================

Free:

- Dolabım
- Manuel ekleme
- Tarif keşfi
- Alışveriş
- Ev grubu
- Favoriler

Premium:

- AI fotoğraf tarama
- AI Chef
- Gelişmiş kişiselleştirme
- Yemek planlama
- Gelişmiş AI
- Gıda israfı özellikleri

StoreKit 2 kullan.

Entitlement server-side doğrulanmalı.

Fiyatları kod içine sabitleme.

==================================================
GIDA İSRAFI
==================================================

"Bunları Bitirelim"

özelliği.

Uzun süredir Dolabım'da duran ürünleri öne çıkar.

Örneğin:

"Domatesin var."
"3 gündür Dolabım'da."

"Bunlarla yapabileceğin 5 tarif var."

Bu özellik ürünün retention değerini artıracak şekilde tasarlanmalı.

==================================================
PROFİL
==================================================

- Hesap
- Yemek Tercihlerim
- Sevmediklerim
- Beslenme Tercihleri
- Alerjiler
- Evim
- Bildirimler
- Premium
- Ayarlar

==================================================
ANALYTICS
==================================================

Eventler:

app_opened
scan_started
scan_completed
scan_confirmed
recipe_viewed
recipe_saved
recipe_cooked
shopping_item_added
shopping_item_completed
ai_chef_used
subscription_started

Gereksiz kişisel veri toplama.

==================================================
TESTLER
==================================================

Unit tests:

- Ingredient normalization
- Duplicate merging
- Recipe matching
- Missing ingredient calculation
- Substitution rules
- Allergy validation
- Shopping-to-inventory

Integration:

- Authentication
- Scan lifecycle
- Firestore Security
- Household sync
- Subscription

UI:

- Onboarding
- Scan review
- Inventory editing
- Recipe filters
- Shopping
- Household
- AI Chef

==================================================
SECURITY
==================================================

Firebase Authentication kullan.

Firestore Security Rules yaz.

Kullanıcı yalnızca kendi verilerine erişebilmeli.

Household verilerine yalnızca household üyeleri erişebilmeli.

Client tarafından gelen ownerId bilgisine güvenme.

Server-side doğrulama yap.

AI secrets client'ta bulunmamalı.

==================================================
UI/UX KURALLARI
==================================================

UI modern iOS hissi vermeli.

Yemek uygulaması hissi vermeli.

Sade olmalı.

Karmaşık dashboard oluşturma.

Kullanıcı uygulamayı açtığında ilk olarak:

"Bugün ne pişirelim?"

sorusunu hissetmeli.

Ana CTA:

Ne Yesem?

Dolabım ve tarifler arasında güçlü bağlantı kur.

Kullanıcı hiçbir zaman "şimdi ne yapacağım?" diye düşünmemeli.

Empty state'ler öğretici olmalı.

Örnek:

Dolabım boşsa:

"Dolabın henüz boş görünüyor."

"İstersen ürünlerini fotoğrafla ekleyebilirsin."

[Fotoğrafla Tara]

==================================================
APP STORE
==================================================

Uygulama App Store Review Guidelines'a uygun tasarlanmalı.

Subscription:
- StoreKit 2
- Açık fiyatlandırma
- Restore Purchases
- Terms/Privacy erişimi

Privacy:
- App Privacy beyanına uygun veri mimarisi
- Kullanıcı hesabı silme akışı
- Verilerin silinmesi
- AI veri işleme hakkında açıklık

Kullanıcı hesabı oluşturuluyorsa uygulama içinden hesap silme özelliği bulunmalı.

==================================================
GELİŞTİRME STRATEJİSİ
==================================================

Projeyi şu sırayla geliştir:

FAZ 1
Project foundation
- SwiftUI
- Architecture
- Design system
- Firebase setup abstraction
- Navigation
- Authentication

FAZ 2
Core data
- Models
- Firestore repositories
- Security Rules
- Inventory
- Shopping

FAZ 3
Main UX
- Home
- Recipes
- Inventory
- Shopping

FAZ 4
Recipe Engine
- Ingredient normalization
- Recipe matching
- Filters
- Missing ingredient logic

FAZ 5
Household
- Create household
- Invite
- Join
- Shared inventory
- Shared shopping

FAZ 6
AI Vision
- Scan session
- Image upload
- Backend abstraction
- Structured result
- Review screen
- Confirmation

FAZ 7
AI Chef
- Backend service
- Structured output
- Allergy validation
- Inventory context
- Chat/recipe UI

FAZ 8
Premium
- StoreKit 2
- Entitlements
- Paywall
- Restore purchase

FAZ 9
Food waste
- Bunları Bitirelim

FAZ 10
Testing
- Unit
- Integration
- UI
- Security

FAZ 11
App Store readiness
- Privacy
- Account deletion
- Subscription
- Review checklist

==================================================
ÇOK ÖNEMLİ:
İLK ÇALIŞAN SÜRÜMÜ ÜRET
==================================================

Öncelikle repository'yi analiz et.

Ardından projeyi derlenebilir hale getir.

UI ile başlayıp backend'i sahte bırakma.

Mümkün olan her şeyi gerçek mimariyle kur.

Gerçek Firebase credentials yoksa:
- Environment configuration
- Placeholder configuration
- Mock development services

kullan.

Ama production mimarisini bozma.

Her fazdan sonra:
- Build
- Test
- Hata kontrolü

yap.

Build hatalarını çözmeden bir sonraki faza geçme.

==================================================
SON RAPOR
==================================================

Geliştirme sonunda aşağıdaki bilgileri raporla:

1. Tamamlanan özellikler
2. Çalışmayan özellikler
3. Mock kullanılan yerler
4. Gerçek API/Firebase kurulumu gereken yerler
5. Environment variables
6. Firebase kurulumu
7. AI API kurulumu
8. StoreKit kurulumu
9. App Store için yapılması gerekenler
10. Bilinen buglar
11. Sonraki önerilen adımlar

ÖNEMLİ:

Eksik bir entegrasyonu tamamlanmış gibi gösterme.

Bir şey mock ise açıkça "MOCK" olarak belirt.

Bir şey production-ready değilse açıkça belirt.

==================================================
SON TALİMAT
==================================================

Şimdi:

1. Repository'yi incele.
2. Mevcut durumu analiz et.
3. Teknik dokümanları oku.
4. Mimariyi oluştur.
5. Uygulamayı geliştir.
6. Build al.
7. Testleri çalıştır.
8. Hataları düzelt.
9. Eksik entegrasyonları listele.
10. Sonunda detaylı geliştirme raporu oluştur.

Amaç:

Ne Yesem? uygulamasının gerçek, modern, güvenli, ölçeklenebilir ve App Store'a hazırlanabilir bir iOS uygulaması olarak geliştirilmesidir.

Bu proje yalnızca bir UI demo değildir.

Bu gerçek bir ürün olarak ele alınmalıdır.