# UX — Ne Yesem? v2 bilgi mimarisi, akışlar, ortak kalıplar

Sahibi: ui-ux-designer · Faz 2 · Tarih: 2026-12-08 · Durum: taslak, sahip onayı bekliyor
Dayanak: `DIRECTION.md` ("Kuşbakışı Sofra"), `references.md`. Token ve bileşenlerin *değerleri*
`SYSTEM.md`'dedir (design-system-architect); bu dosya yalnızca **rol adlarını** (Kâğıt, Ocak,
Tezgâh, Mürekkep, Kurşun, Cetvel, Mercan, Kobalt, Zeytin, Hardal) ve **bileşen adlarını** kullanır.
Çelişkide sıra: DIRECTION > SYSTEM > ekran spec'i > kod.

Kod haritası (bugün): `NeYesemApp.swift` (`RootView`, `AppTab`), `Views/*`, `Features/*`,
UI testleri `AppUITests/*`. Her ekran spec'i, o ekranda UI testlerinin kullandığı
`accessibilityIdentifier`, navigation bar başlığı ve etiketleri listeler; yeniden yapımda **aynen
korunur** (değişmesi gerekiyorsa spec "Test göçü" başlığı altında açıkça yazar).

---

## 1. Kullanıcının üç işi (önem sırasıyla)

| # | İş | Anı | Başarı ölçütü |
|---|---|---|---|
| 1 | **"Elimdekiyle şimdi ne pişiririm?"** | Hafta içi 18:30, buzdolabı açık, tek el | Uygulama açıldıktan sonra ≤ 3 sn'de bir tabak + "5/6" görülür; ≤ 2 dokunuşla tarif detayında |
| 2 | **"Aldıklarımı dolaba koy"** | Marketten dönüş, poşetler tezgâhta | Ekle'ye 1 dokunuş; 5 ürünü ≤ 20 sn'de (hızlı ekle/ fiş/ ses) dolaba |
| 3 | **"Ne almam lazım?"** | Market koridoru, yürürken | Liste reyon sırasında; bir satırı işaretlemek tek başparmak dokunuşu |
| 4 | Pişirme oturumu | Ocak başı, ıslak eller | Adım 1,5 m'den okunur; zamanlayıcı satır içi; bitince dolap düşümü |
| 5 | Haftayı planlamak | Pazar, kanepe, çoğunlukla iPad | 7 gün × öğün bir bakışta; eksikler tek dokunuşla listeye |

Yardımcı işler (ikincil, derin seviyede): AI Şef / Şefe sor, tarif içe aktarma, tabak analizi,
Tarif defterim (favori/koleksiyon/kendi tariflerim/notlar), Pişirdiklerim, Mutfak rehberi,
Ev grubu, hatırlatmalar, Premium.

---

## 2. Bilgi mimarisi — sekme kararı

### 2.1 Değerlendirilen seçenekler

| Seçenek | Yapı | Artı | Eksi |
|---|---|---|---|
| **A. Bugünkü** | Ana Sayfa · Tarifler · **Ekle (sheet)** · Dolabım · Alışveriş | İş 2 başparmakta; testler hazır | Ekle tab'ı "yer" değil "eylem"; Kitaplık/Şef/Plan derinlerde dağınık (Profil içinde favori!) |
| B. 4 sekme + Ekle yalnız ekran içinde | Ana Sayfa · Tarifler · Dolabım · Alışveriş; "Ekle" Dolabım'da ve Ana Sayfa'da | HIG-saf: her sekme bir yer | İş 2 (marketten dönüş) her yerden 2 dokunuşa çıkar; Alışveriş→Dolap köprüsü kaybolur |
| C. Planı sekme yapmak | Ana Sayfa · Tarifler · Menü · Dolabım · Alışveriş, Ekle yüzen buton | Planlayıcı görünür | Planlayıcı haftada 1 kullanılan özellik; yüzen buton DIRECTION'da yasak sınıfında (özel kontrol) |
| D. 3 sekme (Mutfak · Tarifler · Liste) | Dolabı Ana Sayfa'ya gömmek | Az sekme | Dolabım yoğun bir liste; Ana Sayfa'nın "bir tabak" netliğini bozar |

### 2.2 Karar: **A'nın düzeltilmiş hali — 5 slot korunur, anlamı netleşir**

```
 [ Ana Sayfa ]  [ Tarifler ]  [  Ekle  ]  [ Dolabım ]  [ Alışveriş ]
  ── pişirmek tarafı ──        köprü        ── stok tarafı ──
```

Gerekçe:
1. Sekme çubuğu bir **zihinsel harita** çiziyor: solda *ne pişiririm* (Ana Sayfa, Tarifler),
   sağda *ne var / ne lazım* (Dolabım, Alışveriş), ortada ikisini besleyen **giriş**. Uygulamanın
   tüm döngüsü (al → koy → pişir → eksik → al) tek satırda okunuyor.
2. İş 2 (marketten dönüş) ana iş; her ekrandan tek dokunuş olmalı. Ekran içi butona taşımak
   (seçenek B) bunu kırar.
3. Sistem tab bar'ı kalır (DIRECTION §10): iOS 26'da Liquid Glass, iOS 17'de standart. Ekle
   **görsel olarak diğer sekmelerle aynı** (sistem stili, aynı renk, `plus` sembolü); yüzen
   hap, renkli dolgu, büyütülmüş orta buton yok.
4. UI testleri sekme etiketleriyle sürülüyor (`nyTab("Ana Sayfa" | "Tarifler" | "Ekle" |
   "Dolabım" | "Alışveriş")`); etiketler değişmez.

Ekle'nin davranış kuralları (bugünkü `tabSelection` binding'i korunur):
- Ekle **hiçbir zaman seçili sekme olmaz**; dokununca önceki sekme seçili kalır, üstüne
  `Dolaba ekle` sheet'i (`AddItemSheet` → spec `pantry-input.md`) açılır.
- Sheet **bağlama duyarlı** açılır: Alışveriş sekmesinden ve "alındı" işaretli ürün varken,
  en üstte "Alışverişten (N)" satırı vurgulu; Dolabım'dan açılınca hızlı ekle ızgarası odakta.
- Kaydetme sonrası sheet kapanır, kullanıcı geldiği sekmede kalır, eklenen ürünler için
  "oturma" geri bildirimi (bkz. §7 Hareket) + kısa onay şeridi (`PlacedToast`).

### 2.3 Sekmelerin dışında kalanlar nerede yaşar

| Özellik | Birincil giriş | İkincil giriş | Not / değişiklik |
|---|---|---|---|
| **Profil** (hesap, alerji, Premium, bildirim, gizlilik) | Ana Sayfa sağ üst avatar (`Profil ve tercihler`), **sheet** | iPad kenar çubuğu | Bugünkü gibi; Tarif defteri buradan *taşınır* ama girişi kalır (test) |
| **Tarif defterim** (Favoriler / Koleksiyonlar / Tariflerim / Notlar) | **Tarifler** nav bar'ı: `book` düğmesi → push | Ana Sayfa "Favorilerin" bölümü; Profil `profile_library` | Değişiklik: favoriler bir *tarif* kavramıdır; Profil'in içinden Tarifler'e taşınır |
| **AI Şef** (tarif oluştur) | Tarifler nav bar'ı `open_chef` (fullScreen sheet) | Ana Sayfa'da hazır tarif yokken "Şef bir şey bulsun" satırı | Renk: Kobalt "ses" (DIRECTION §5) |
| **Şefe sor** (sohbet) | AI Şef içinde `chef_open_chat` | Ana Sayfa araç satırı `home_chef_chat`; Tarif detayında "Şefe sor" (adım/ikame sorusu) | |
| **Haftalık menü** | Ana Sayfa "Bu hafta" bölümü `home_meal_planner` (push) | iPad kenar çubuğu | |
| **Pişirdiklerim** | Dolabım nav bar'ı `inventory_cook_history` | Profil `profile_cook_history` | |
| **Tarif içe aktar / Tabak analizi** | Profil "Tarif defterim" bölümü (testler bu yolu kullanıyor) | Tarif defterim `+` menüsü (`library_add`): "Linkten ekle", "Kendi tarifini yaz" | |
| **Mutfak rehberi** | Ana Sayfa indeksinin altı `home_kitchen_guide` | Profil `profile_kitchen_guide`; tarif detayında teknik satırları | |
| **Ev grubu** | Profil `profile_household` | — | |
| **Paywall** | Kota bitince ilgili AI ekranından; Profil `premium_upgrade` | — | Sheet; asla uygulama açılışında kendiliğinden değil |
| **Yenilikler / Kutlamalar** | Sürüm güncellemesinde bir kez sheet; ilk dolap dolumu & "Pişirdim" sonrası | — | Kutlama = tabak dairesi animasyonu, konfeti/emoji yok |

### 2.4 Navigasyon modeli

- Her sekme kendi `NavigationStack`'i; sekme değişince yığın korunur, aynı sekmeye tekrar
  dokunmak köke döner (sistem davranışı).
- **Push** = içerikte derinleşme (tarif detayı, kategori listesi, koleksiyon, planlayıcı,
  defter, rehber). **Sheet** = görev (ekleme, filtre, profil, düzenleme, ödeme, gözden geçirme).
  **fullScreenCover** = odak modu (Pişirme modu, AI Şef üretimi, kamera/tarama).
- Sheet içinde ikinci seviye gerekiyorsa sheet içinde push (ör. Dolaba ekle → Barkod); sheet
  üstüne sheet en fazla bir kez (ör. Kontrol et → ürün düzenle).
- Derin bağlantılar (`DeepLinkRouter`): `recipe` → tarif detayı sheet'i (bugünkü gibi),
  `shopping` / `pantry` → sekme, `cooking` → Live Activity'den pişirme moduna dönüş.
- Geri: her zaman sistem geri / "Kapat" (sol üst metin düğme). Kaydedilmemiş değişiklik varsa
  kapatırken eylem sayfası: "N ürünü ekle ve kapat / Eklemeden kapat / Vazgeç" (bugünkü kalıp).

### 2.5 iPad (regular width) IA

- iOS 18+: `TabView` **sidebarAdaptable** — kenar çubuğu iki grup:
  - *Mutfak*: Ana Sayfa, Tarifler, Dolabım, Alışveriş, + "Dolaba ekle" (eylem satırı, sheet açar).
  - *Defterim*: Tarif defterim, Haftalık menü, AI Şef, Mutfak rehberi, Pişirdiklerim.
  - Kenar çubuğu daraltılınca üstte sistem sekme çubuğu (UI testindeki `nyTab` bu duruma hazır).
- iOS 17 iPad: standart alt sekme çubuğu; ikincil girişler iPhone'daki gibi.
- Tarifler ve Defterim: `NavigationSplitView` — sol sütun cetvelli liste, sağda detay
  ("açık yemek kitabı", DIRECTION §12). Diğer kökler `.readableContentWidth()`.

---

## 3. Ana yolculuklar (adım adım)

Her yolculukta: **ilke**, **adımlar**, **imza hamlesinin işi**, **hareket koreografisi**.

### 3.1 Hafta içi akşam — "Şimdi ne pişiririm?"

İlke: *Karar ver, sonra seçenek göster.* Ana Sayfa bir menü değil, bir öneri. Tek tabak, tek sayı,
tek eylem; alternatifler bir kaydırma aşağıda.

1. Uygulama açılır → **Ana Sayfa** (son sekme hatırlanmaz; soğuk açılışta Ana Sayfa).
2. Manşet: taşan tabak dairesi + dar Archivo başlık ("Menemen") + **MatchMark "5/6"** + FactLine
   ("20 dk · 2 kişi · kolay"). Manşete dokun → **Tarif detayı** (push).
3. İstemezse aşağı: "Elindekiyle" cetvelli satırlar (3-5 tarif) → dokun → detay.
   Ya da "Tümünü gör" → **Tarifler** sekmesi, mod `Dolabımdakilerle` (hazır yoksa `1 Malzeme Al`).
4. Detayda malzeme defteri hangi 1 malzemenin eksik olduğunu gösterir (boş halka, Mercan çizgi);
   "Eksikleri listeye ekle" ya da "Pişirmeye başla".
5. Hazır tarif yoksa (dolap boş/az): manşet "boş tabak" haline döner (EmptyPlate) ve tek eylem
   sunar — dolap boşsa "Dolabını doldur", doluysa "Bir malzemeyle neler yapılır" + kobalt
   "Şef bir şey bulsun" satırı.

İmza: Tabak dairesi (manşet, satır), MatchMark (her satırda küçük, manşette büyük), tipografik
indeks (kategoriler). Hareket: açılışta hiçbir şey kademeli belirmez; manşet tabağı tek bir
opaklık geçişiyle gelir (220 ms). Manşetten detaya geçişte tabak dairesi **aynı nesne** olarak
detayın `sofra` sahnesine büyür (iOS 18+ zoom navigation transition; iOS 17'de standart push).

### 3.2 Marketten dönüş — "Aldıklarımı dolaba koy"

İlke: *Önce gör, sonra onayla; hiçbir şey onaysız dolaba girmez.* Hızlı yollar tepside birikir,
tek "Dolabıma ekle" ile biter.

1. Herhangi bir sekmede **Ekle** → `Dolaba ekle` sheet'i.
2a. Listeden aldıysa: üstte "Alışverişten · 6 ürün bekliyor" satırı → tek dokunuşla hepsi
    (`add_purchased`), gözden geçirme listesi → "Hepsini ekle".
2b. Fişi varsa: "Fiş" → kamera/galeri → **Kontrol et** (şüpheli satırlar kapalı başlar) →
    "3 ürünü dolabıma ekle".
2c. Elinde poşet: **Hızlı ekle** ızgarası (dekupe malzeme daireleri) → dokun = 1 porsiyon,
    −/+ ile ayar → "3 ürünü dolabıma ekle".
2d. Barkod / Ses: tepside birikir → "N ürünü dolabıma ekle".
3. Sheet kapanır; kullanıcı geldiği sekmede. Ana Sayfa'daysa MatchMark sayıları kısa bir sayaçla
   güncellenir ("4/6 → 5/6"): eklediğinin işe yaradığını gördüğü an.
4. İlk dolum ise kutlama (bkz. §6.6).

İmza: dekupe malzeme daireleri (hızlı ekle, tepsi), Pazar rakamları (miktar "2 kg", "1 L").
Hareket: eklenen öğe tepsiye **oturur** (180 ms ölçek 0.96→1, ease-out, + hafif haptic);
"Dolabıma ekle" sonrası sheet iner, sekme rozetine dokunulmaz (rozet yok).

### 3.3 Pişirme oturumu

İlke: *Ekran bir ocak başı kâğıdıdır.* Koyu (Ocak zemini) her modda; tek adım; ölçüler Mercan;
zamanlayıcı adımın içinde; ekran kapanmaz.

1. Tarif detayı → "Pişirmeye başla" (`start_cooking`) → **Pişirme modu** (fullScreenCover).
2. Her adım: dev Archivo adım numarası ("3" küçük "/ 7"), "Bu adımda" malzeme şeridi, New York
   serif adım metni, süre varsa satır içi `InlineTimer` ("12:00 ▸ Başlat").
3. İleri/geri: alt bar butonları **ve** yatay kaydırma; ekranın sağ yarısına dokunmak ileri
   (büyük hedef, ıslak el). Malzemeler sağ üstte (sheet, medium detent).
4. Zamanlayıcılar adımlar arasında çalışmaya devam eder; çalışanlar üstte ince bir şeritte
   ("Adım 2 · 04:12"), dokununca o adıma atlar. Live Activity + Dynamic Island aynı rakamlar.
5. Son adımdan sonra "Afiyet olsun!" ekranı → "Pişirdim" (`cooking_cooked`) → **Dolaptan düş**
   sheet'i (`CookReviewSheet`) → "Kaydet" (`cook_apply`) → kutlama → detaya dönüş.

Hareket: adım değişimi **yatay kaydırma değil, sayfa çevirme hissi**: numara rakamı sayaçla
döner (`numericText`), metin 200 ms opaklık + 8 pt yukarı. Reduce Motion: yalnız opaklık.

### 3.4 Haftayı planlamak

İlke: *Önce ayarla, sonra bir bakışta gör, sonra düzelt.* Plan bir takvim değil, bir menü kartı.

1. Ana Sayfa "Bu hafta" → **Haftalık menü** (push).
2. İlk kez: ayar paneli (gün, kişi, öğünler, bütçe/hafif/dolabı öncele) + "Menümü oluştur".
3. Sonuç: gün başına bir blok (Archivo gün numarası "1" + "Pazartesi"), öğün satırları (tabak
   dairesi 44pt + ad + MatchMark küçük). Satırda "Değiştir" ve "Kilitle".
4. İsteğe bağlı "AI ile dengele" (Kobalt metin düğmesi) → gün notları.
5. Alt bar: "Eksikleri listeye ekle (12)" → onay şeridi; Alışveriş sekmesinde reyonlarına dağılır.

---

## 4. İmza hamlelerinin ekran ekran uygulanışı

| Hamle | Nerede / nasıl | Nerede **değil** |
|---|---|---|
| **Tabak dairesi** (`PlateCircle`) | Ana Sayfa manşeti (üst-sağdan taşar, genişliğin ~%110'u), tarif satırları (64-72pt, solda), planlayıcı (44pt), widget, kutlama, boş durum (EmptyPlate) | Pişirme modu, Dolabım satırları (orada malzeme dairesi 40pt), paywall plan seçici |
| **`sofra` sahnesi** (tam kare) | Tarif detayı hero (kenardan kenara), Ana Sayfa koleksiyon bölümü (tek büyük foto), paywall üstü, onboarding ilk sayfa | Listeler |
| **MatchMark "5/6" + nokta dizisi** | Manşet (L), tarif satırı (S), detay malzeme başlığı (M), planlayıcı (S), widget (L), AI Şef sonucu (M) | Tüm Tarifler modunda dolapla ilgisi olmayan aramalarda gizlenmez ama küçük kalır |
| **Pazar rakamları** (`MarketNumeral`) | Süre, porsiyon, gün, miktar, adım no, zamanlayıcı, kota ("4/10"), fiyat, sayaç | Gövde metni içindeki sayılar (orada New York/SF kalır) |
| **Cetvel, kart değil** (`RuledRow`, `RuleSectionHeader`) | Her liste: Tarifler, Dolabım, Alışveriş, Profil (Form değil, cetvelli bölümler), Şef sohbeti | Sheet yüzeyleri (Tezgâh), giriş alanları, paywall plan kartları, Tepsi |
| **Tipografik indeks** (`IndexRow`, `WordFilterRow`) | Ana Sayfa kategoriler, Tarifler'de kategori atlama, filtre sheet'i kelime satırları, Mutfak rehberi | Mod seçimi (sistem segmented kalır — bkz. recipes.md) |
| **Ocak başı modu** (`StoveSurface`) | Pişirme modu (açık modda da koyu), Live Activity | Başka hiçbir ekran koyu zemine geçmez |

**Bölüm ritmi kuralı (DIRECTION §10):** Bir ekranda aynı bölüm kalıbı ardışık iki kez gelmez.
Her spec, bölümlerini kalıp adıyla listeler: `manşet` · `tezgâh dizisi` (yatay, kutusuz dekupe) ·
`cetvelli liste` · `indeks` · `tek foto` · `ifade` (tek cümle + eylem) · `defter` (asılı iki sütun)
· `ızgara` (yalnız hızlı ekle ve iPad tarif ızgarası).

---

## 5. Cihaz uyarlama kuralları

| Sınıf | Genişlik | Kurallar |
|---|---|---|
| **iPhone SE (3. nesil)** | 375 × 667 pt | Kenar boşluğu SE değeri (SYSTEM `space.edge.compact`, DIRECTION: 16). Manşet tabağı %95 genişlik, başlık 2 satıra iner. Alt eylem barı her zaman görünür (`safeAreaInset`). Ekranın ilk görünümünde birincil nesne + birincil eylem **mutlaka** görünür (wireframe'lerde "SE katlama çizgisi" işaretli). Yatay diziler en az 2,5 öğe göstermeli ki kaydırılabilir olduğu anlaşılsın. |
| **iPhone 6.1"** (referans) | 390-402 pt | Wireframe'ler bu boyda. |
| **Pro Max** | 430-440 pt | Ekstra genişlik **boşluğa değil görsele** gider: manşet tabağı daha çok taşar, tarif satırında daire 72pt. Metin satırı yine 1 kolon; iki sütun yok. |
| **iPad regular** | ≥ 700 pt | İki sayfalık yayılım. Okuma kolonu ≤ ~600 pt (metin), görseller kolonun dışına taşabilir (`readableContentWidth` görsel istisnası — SYSTEM'e istek). Tarifler/Defterim `NavigationSplitView`. Detayda `sofra` solda sabit, defter sağda kayar. Pişirme modu yatayda iki sütun. Sheet'ler `.formSheet` boyutu, tam ekran değil. |
| **iPad Split View / Slide Over (compact)** | < 700 pt | iPhone düzeni aynen. |

Yön: iPhone yalnızca dikey. iPad dört yön; yatayda Ana Sayfa iki sayfa (sol manşet, sağ liste + indeks).

---

## 6. Ortak durum kalıpları

### 6.1 Boş durum (`EmptyPlate`)
- Sol yaslı (ortalanmış değil, DIRECTION §10): ince Cetvel çizgili boş tabak dairesi (88pt) +
  Archivo kısa başlık + bir cümle Kurşun + **tek** eylem. Emoji/illüstrasyon yok.
- Metinler ekran spec'lerinde. Genel ton: suçlamayan, sonraki adımı söyleyen ("Dolabın boş" değil
  → "Dolabın henüz boş").

### 6.2 Yükleniyor
- Yerel veriler anında; iskelet yok. Ağa/AI'a bağlı olanlar:
  - Liste iskeleti: **statik** `SkeletonRule` (cetvel çizgileri + gri bloklar), shimmer yok.
  - AI üretimi (Şef, fiş, tarama, içe aktarma, tabak analizi): tam kâğıt ekran, ortada değil
    sol üstte durum cümlesi ("Dolabına bakıp tarifini yazıyorum…"), altında boş tabak dairesinin
    çevresinde **tek bir ince çizgi dönüyor** (Reduce Motion: statik + "…" metni). "Vazgeç"
    her zaman görünür.
  - Fiyatlar (paywall): plan kartlarında rakam yerine sabit genişlikte Cetvel çizgisi.

### 6.3 Hata
- Satır içi, olduğu yerde: kısa açıklama + "Tekrar dene". Modal alert yalnız veri kaybı riski
  olan sistem hatalarında (bugünkü `store.userMessage` alert'i kalır).
- AI kota bitti: hata değil, bilgi: "Bu ayki ücretsiz tarif hakkın doldu." + "Planlara göz at"
  (paywall) + ikincil "Tamam". Ton: suçlamasız.

### 6.4 Çevrimdışı (`OfflineBanner`)
- Bugünkü banner korunur (`offline_banner`, `offline_retry`, `offline_notice`): navigation bar'ın
  hemen altında ince Tezgâh şeridi, Kurşun metin "Çevrimdışısın — değişiklikler bu cihazda
  saklanıyor." Dokununca açıklama genişler.
- Çevrimdışıyken çalışmayan eylemler (AI, barkod çevrimiçi arama, giriş) **gizlenmez,
  devre dışı + gerekçe**: "İnternet gelince Şef hazır."
- Tekrar bağlanınca "Tekrar çevrimiçisin." 2 sn, sonra kaybolur.

### 6.5 Kısmi durumlar
- Görseli olmayan tarif (AI/içe aktarılmış/kendi tarifim): `EmptyPlate` varyantı — Cetvel
  daire + tarif adının baş harfi (Archivo, Kurşun). Asla sahte görsel.
- AI sonucu belirsiz (tarama güveni < 0,6): satır kapalı başlar + "Emin değiliz" Hardal etiket.
- Alerjen çakışması: detayda malzeme defterinin üstünde Mercan çizgili tek satır uyarı
  (kutu değil), ikame önerileri altında.

### 6.6 Kutlamalar
- İki an: ilk dolap dolumu, "Pişirdim". Tabak dairesi ekranın sağından kayıp yerine oturur +
  bir satır başlık ("Dolabın hazır." / "Afiyet olsun."). 1,6 sn sonra kendiliğinden kapanır,
  dokunarak kapatılabilir. Konfeti, 🎉, glow yok. `celebration_card` kimliği korunur.

### 6.7 Onay, geri alma
- Silme (dolaptan çıkarma, listeden silme): kaydırma eylemi + **geri al** şeridi 4 sn
  ("Yoğurt çıkarıldı · Geri al"). Onay diyaloğu yalnız toplu/geri alınamaz işlemlerde
  (hesabı sil, koleksiyonu sil, tarifimi sil).
- Alışverişte işaretleme her zaman geri alınabilir (tekrar dokun).

### 6.8 Toast / şerit (`PlacedToast`)
- Alt eylem barının hemen üstünde, Mürekkep zemin (koyuda Tezgâh), tek satır + isteğe bağlı eylem.
  2,5 sn. VoiceOver'da `announcement` olarak okunur.

---

## 7. Hareket koreografisi

Genel karakter: "kapak gibi tok" — 180-280 ms, ease-out, zıplamayan. Token adları SYSTEM'de
(`motion.settle`, `motion.turn`, `motion.count`, `motion.strike`, `motion.fade`).

| An | Ne hareket eder | Token | Reduce Motion |
|---|---|---|---|
| Ana Sayfa açılış | Manşet tabağı opaklık 0→1; başka hiçbir şey | `motion.fade` | aynı |
| Manşet → detay | Tabak dairesi → `sofra` (zoom transition, iOS 18+) | sistem | sistem crossfade |
| Detay kaydırma | Tabak birkaç derece döner + hafif küçülür (tek ifade anı) | `motion.turn` (scroll-bağlı) | kapalı |
| MatchMark değişimi | Rakam sayaçla döner, dolan nokta 120 ms dolar | `motion.count` | anında |
| Dolaba/tepsiye ekleme | Öğe "oturur" + `.sensoryFeedback(.success)` | `motion.settle` | opaklık |
| Alışveriş işaretleme | Üstü çizilir soldan sağa (kalem), satır "Alındı"ya 240 ms sonra kayar | `motion.strike` | anında çizgi |
| Pişirme adım değişimi | Numara sayaç, metin opaklık + 8pt | `motion.count`, `motion.fade` | opaklık |
| Zamanlayıcı bitişi | Rakam Mercan'a döner + haptic `.success` + ses (sistem) | — | aynı (hareket yok zaten) |
| Sheet / push | Sistem | — | sistem |

Hiç hareket etmeyenler: liste girişleri (`staggeredAppear` kalkar), raf ölçekleri
(`railScrollTransition` kalkar), shimmer, arka plan, başlıklar, buton basış ölçeği
(0.97 + spring kalkar → basışta yalnız opaklık/renk, SYSTEM `PressFeedback`).

---

## 8. Dynamic Type ve erişilebilirlik (ortak kurallar)

- **AX1-AX5:** Yatay yerleşimler dikey yığına döner (`ViewThatFits` / `AnyLayout`).
  - Tarif satırı: daire üstte (56pt'ye küçülür), metin altta tam genişlik.
  - FactLine "20 dk · 2 kişi · kolay" → üç ayrı satır.
  - MatchMark: rakam büyür, **nokta dizisi gizlenir** (rakam + "6 malzemeden 5'i var" metni kalır).
  - Manşet başlığı tavanı (SYSTEM `type.display` için AX tavanı); gövde sınırsız.
  - Yatay diziler (tezgâh dizisi) → dikey liste.
  - Alt eylem barında iki buton varsa alt alta.
- Hiçbir metin kırpılmaz, `lineLimit` yalnız ≤ xxxLarge'da uygulanır.
- VoiceOver: her `PlateCircle` dekoratif (gizli) — satır tek öğe, etiket "Menemen, 20 dakika,
  6 malzemeden 5'i dolabında". MatchMark tek öğe: "6 malzemeden 5'i var, eksik: biber".
- İkon-tek düğmelerin hepsinde Türkçe etiket (spec'lerde listeli).
- Hedefler ≥ 44 pt; pişirme modunda ≥ 60 pt (SYSTEM'e istek).
- Renk tek başına anlam taşımaz: dolu/boş nokta, üstü çizili metin, "Yarın"/"2 gün" kelimesi.
- Increase Contrast: Cetvel çizgileri koyulaşır, Kurşun metin Mürekkep'e yaklaşır (SYSTEM).

---

## 9. Metin (ses) kuralları — ekran spec'lerinin ortak paydası

- "Sen" dili, kısa, fiil önde: "Dolabıma ekle", "Pişirmeye başla", "Listeye ekle".
- Başlıklar cümle düzeninde; küçük bölüm etiketleri BÜYÜK HARF yalnız `tr_TR` ile.
- Emoji yok (bugünkü "Akşam yemeği vakti 🍲", "Liste tamam! 🛒", "Afiyet olsun! 🎉" metinlerinden
  emoji kaldırılır).
- Sayılar Türkçe: "1,5 kg", "20 dk", "2 kişi", "5/6".

---

## 10. Ekran listesi ve spec durumu

| Ekran | Spec | Kod | CI ekran görüntüsü |
|---|---|---|---|
| Ana Sayfa | `screens/home.md` ✅ | `Views/HomeView.swift` | `01-ana-sayfa` |
| Tarifler (keşif + arama + filtre) | `screens/recipes.md` ✅ | `Views/RecipeBrowserView.swift`, `Features/Discovery/*` | `02`, `03`, `20-arama`, `21-filtre`, `22-filtreli-liste` |
| Tarif detayı | `screens/recipe-detail.md` ✅ | `Views/RecipeDetailView.swift`, `Features/Discovery/RecipeDetailComponents.swift`, `Features/Library/RecipeLibraryViews.swift` | `04-tarif-detay`, `library-01/03` |
| Pişirme modu (+ Dolaptan düş) | `screens/cooking-mode.md` ✅ | `Views/CookingModeView.swift`, `CookingComponents.swift`, `Features/Pantry/CookReviewSheet.swift` | `05-pisirme-modu` |
| Dolabım | `screens/pantry.md` ✅ | `Views/InventoryView.swift` | `09`, `13` |
| Dolaba ekle (hub + hızlı ekle + tarama/fiş/barkod/ses + Kontrol et) | `screens/pantry-input.md` ✅ | `Views/AddItemSheet.swift`, `Features/PantryInput/*`, `QuickAdd/*`, `Scan/*` | `07`, `08`, `12`, `20-tarama`, `21-tarama-onay`, `40-44` |
| Alışveriş | `screens/shopping.md` ✅ | `Views/ShoppingView.swift` | `06`, `10`, `50` |
| Profil | `screens/profile.md` ✅ | `Views/ProfileView.swift`, `AccountSection.swift`, `EmailSignInSheet.swift`, `Premium/PremiumStatusView.swift` | `11-profil` |
| AI Şef + Şefe sor | `screens/chef.md` ✅ | `Features/Chef/*` | `30-32`, `40-41-sefe-sor` |
| Haftalık menü | `screens/planner.md` ✅ | `Features/Planner/*` | `70`, `71` |
| Paywall | `screens/paywall.md` ✅ | `Features/Premium/*` | `paywall-a`, `paywall-b*` |
| Onboarding | `screens/onboarding.md` ✅ | `Features/Onboarding/*` | `40-43-onboarding-*` |
| Tarif defterim (favori/koleksiyon/tariflerim) | ⏳ bu turda yok — kalıpları `recipes.md` + `recipe-detail.md`'den türetir | `Features/Library/*` | `library-02` |
| Tarif içe aktar, Tabak analizi | ⏳ sonraki tur (AI üretim kalıbı = `chef.md` §Üretim) | `Features/Import/*`, `DishAnalysis/*` | `import-*`, `dish-*` |
| Mutfak rehberi | ⏳ sonraki tur (indeks kalıbı) | `Features/Knowledge/*` | — |
| Yenilikler, Kutlama, Widget, Live Activity, Watch | UX.md §6.6, §4; ayrıntı SYSTEM yüzeyler | `Growth/*`, `Widgets/` | — |

---

## 11. Design system'e istekler (SYSTEM.md için)

Bileşenler (ad → tanım beklentisi):
`PlateCircle` (hero-bleed / row 64-72 / plan 44 / thumb 40; dekupe görsel + fallback baş harf) ·
`EmptyPlate` · `MatchMark` (L/M/S; AX'te noktasız) · `MarketNumeral` (metin stili rolü) ·
`FactLine` · `RuleSectionHeader` (hairline + BÜYÜK HARF aralıklı etiket + isteğe bağlı sağ eylem) ·
`RuledRow` · `IndexRow` ("Çorba ··· 34", kategori rengi yalnız rakam/2pt çizgi) ·
`WordFilterRow` (seçili = altı çizili Mürekkep) · `CounterShelf` (yatay dekupe malzeme dizisi,
kutusuz) · `IngredientLedger` (asılı iki sütun miktar | ad, var/eksik işareti) · `StepLedger` ·
`StoveSurface` · `InlineTimer` · `RunningTimersStrip` · `PrimaryBar` (alt `safeAreaInset`,
Mercan dolgu tek birincil) · `SecondaryAction` (metin düğme, Mürekkep) · `ChefVoice` (Kobalt
metin rolü) · `InlineStepper` (− değer +) · `FreshnessMark` (Hardal/Zeytin metin) ·
`TrayList` · `QuickAddTile` (ızgarada tek "kart benzeri" istisna: dokunulabilir nesne) ·
`PlanOption` (paywall, konteyner istisnası) · `PlacedToast` · `OfflineBanner` · `SkeletonRule` ·
`AIWorking` (dönen tek çizgi) · `SheetSurface` (Tezgâh).

Kurallar/istisnalar: `readableContentWidth` görsel istisnası (iPad); pişirme modu dokunma hedefi
≥ 60pt; Reduce Motion eşlemeleri; Increase Contrast varyantları; AX'te `type.display` tavanı.
