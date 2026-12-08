# Referanslar — Ne Yesem? yeniden tasarım (Faz 1)

Sahibi: art-director · Tarih: 2026-12-08 · Görsel indirilmedi; yalnızca link + analiz.
Kendi ekran görüntülerimiz: CI `ios/screenshots/` ve `ios/screenshots-dark/` (2026-12-08 çekimi).

## Araştırma soruları

1. Bir tarif uygulaması "kart + gradient + emoji" şablonuna düşmeden nasıl editoryal ve iştah açıcı olur?
2. "Elindekilerle 7/9 malzeme var" bilgisi, renge bağlı kalmadan, her yerde aynı işaretle nasıl gösterilir?
3. Türk mutfağına ait (Skandinav-jenerik değil) bir görsel dil hangi kaynaklardan, kostüme dönüşmeden alınır?
4. Fotoğraf tabanlı bir kimlik karanlık modda nasıl ayakta kalır?

---

## Mevcut durum denetimi (kendi ekranlarımız)

**En zayıf 5 (jenerik/AI izi):**
1. `01-ana-sayfa.png` — mor-gri gradient perdeli hero kart, üstünde yarı saydam "5 hazır tarif / 11 / 9" stat hapları; altında parlak (glossy highlight'lı) renkli kategori daireleri içinde Apple emoji. Template'in ta kendisi.
2. `04-tarif-detay.png` — üç renkli kutu (saat/kişi/yaprak ikonları renkli dairelerde) + emojili etiket bulutu (🇹🇷 ⚡ 💰 🌙 ☀️ 👦). Her mobil UI kitinde aynı blok var.
3. `30-ai-sef.png`, `dish-01-sonuc.png`, `import-01-giris.png` — her özelliğin kendi gradient hero kartı (turuncu→mor, turuncu→pembe, sarı→yeşil). Her ekran "özellik tanıtım kartı" ile açılıyor.
4. `05-pisirme-modu.png` — ekranı dolduran kalın serif paragraf; hiyerarşi yok, okuma mesafesinden bağırıyor. Geri/İleri butonları turuncu gradient + glow.
5. Her ekranda aynı "renkli SF Symbol + kalın serif başlık" bölüm başlığı (`Kategoriler`, `Koleksiyonlar`, `Yöresel`, `Malzemeler`, `Notlarım`), aynı beyaz yuvarlak kartlar, yüzen hap tab bar. Karanlık modda (`screenshots-dark/`) zemin çikolata kahvesi, butonlar somon + parlama: "sıcak" değil "bulanık".

**Korunacak 5 güçlü şey:**
1. Türkçe ses: "Yanına taze ekmek şart.", "Hiçbir şey çöpe gitmesin" — samimi, kısa. (`04`, `43-onboarding-hatirlatma`)
2. `09-dolabim.png` — "Yakında bozulacaklar" + "2 gün kaldı" bilgisi gerçekten faydalı; sadece sunum değişmeli.
3. `21-tarama-onay.png` / `44-fis-onay.png` — tarama sonrası "kontrol et" akışı net ve dürüst (AI önerisi, kullanıcı onayı).
4. 305 tarifin tamamı yerli ve gerçek (menemen, kısır, karnıyarık) — içerik zaten kimlik taşıyor, tasarım onu saklıyor.
5. Kâğıt tonu zemin fikri doğru yönde; yanlış olan krem-sarılık + üstteki safran "glow".

**İllüstrasyonlar** (`docs/illustration-samples/ill_mercimek_00001_.png`, `Assets.xcassets/Illustrations`): düz vektör clip-art, krem zemin, sahte gölge elipsi. Stok-vektör sitesi hissi veriyor; ölçek büyüdükçe (detay hero'su) ucuzluk artıyor. Karar DIRECTION.md'de: fotoğrafa geçiyoruz.

---

## 1. Doğrudan kategori (iOS tarif/mutfak uygulamaları)

### Mela — Recipe Manager — kategori
Link: https://apps.apple.com/app/id1548466041 · inceleme: https://www.macstories.net/reviews/mela-an-elegant-and-innovative-recipe-and-cooking-app-for-iphone-ipad-and-mac/   Görüldü: 2026-12-08
İyi olan: Pişirme modunda o anki adımdaki ölçü ve süreleri vurguluyor; tipografi ve boşlukla çalışıyor, süs yok. iPad/Mac'te gerçek çok sütunlu düzen. (Apple Design Award 2025 finalisti olarak geçiyor.)
Ne Yesem için al: Pişirme modunda adım metni içindeki **ölçü ve süreleri** (ör. "20 dk", "1 su bardağı") renk/ağırlıkla öne çıkar; geri kalan metin sakin okuma boyutunda kalsın.
Kaçın: Mela'nın nötr gri, kimliksiz "araç" görünümü — biz bir sofra kimliği istiyoruz.

### Crouton — kategori (Apple Design Award 2024, Interaction)
Link: https://developer.apple.com/news/?id=9x75y43e · https://www.macstories.net/reviews/crouton-review-an-elegant-modern-recipe-manager-and-cooking-aid/   Görüldü: 2026-12-08
İyi olan: Native iOS hissi, adımlar arası geçişte zamanlayıcıların doğal yerleşimi; açık/koyu modda tutarlı.
Al: Zamanlayıcıyı adımın içinde bir **satır içi nesne** olarak göster (ayrı kart değil); Live Activity ile aynı sayı biçimi.
Kaçın: Varsayılan iOS mavisi ve sistem listesi görünümünü olduğu gibi bırakmak — "native" ≠ "kimliksiz".

### NYT Cooking — kategori / editoryal
Link: https://ixd.prattsi.org/2025/02/design-critique-nyt-cooking-mobile-app/ · https://screensdesign.com/showcase/nyt-cooking-recipes-tips   Görüldü: 2026-12-08
İyi olan: Fotoğraf + serif başlık + çok sakin UI; tarif detayında malzeme listesi tipografik, kutusuz.
Al: Malzeme listesi = **asılı girintili iki sütun** (sol: miktar, tabular rakam; sağ: malzeme adı), kartsız, ince çizgilerle.
Kaçın: Amerikan "stüdyo yemek fotoğrafı" estetiği (45° açı, sığ alan derinliği, koyu moody arka plan) — bizimki ev sofrası, kuşbakışı.

### Kitchen Stories — kategori (ne yapmamalı örneği)
Link: https://www.kitchenstories.com/en/stories/say-hi-to-the-new-and-better-kitchen-stories · https://apps.apple.com/app/kitchen-stories/id771068291   Görüldü: 2026-12-08
İyi olan: Gerçek, tutarlı yemek fotoğrafı markanın omurgası; 2022'de tipografi + renk + illüstrasyon + fotoğraf birlikte yenilenmiş.
Al: Fotoğrafın **tek bir çekim protokolüyle** (açı, ışık, zemin) üretilmesi kimliği tek başına taşır.
Kaçın: Kart tabanlı akış (DesignRush'ın tarifiyle "card-based home") — bugünkü sorunumuzun aynısı.

### Yerel market/yemek uygulamaları (Getir, Yemeksepeti, Migros) — kategori, kaçınma listesi
Link: App Store sayfaları (TR mağaza)   Görüldü: 2026-12-08 (genel gözlem, ayrıntılı analiz yapılmadı)
İyi olan: Hız, büyük ürün görselleri.
Kaçın: Mor/pembe marka blokları, kupon rozetleri, her şeyin yuvarlak kutuda olduğu e-ticaret ızgarası. Bizim kullanıcı bu uygulamaları zaten kullanıyor; onlara benzersek "bir market uygulaması daha" oluruz.

## 2. Apple kalite çıtası

### Apple Hava Durumu / Günlük (Journal) — Apple
Link: https://developer.apple.com/design/human-interface-guidelines/   Görüldü: 2026-12-08
İyi olan: Tek büyük sayı + küçük yardımcı metin hiyerarşisi (Hava Durumu); Dynamic Type'ta düzenin dikeye dönmesi.
Al: "Elinde 7/9" eşleşme işaretinde **tek büyük sayı** mantığı; AX boyutlarda satırların dikey yığına dönmesi.
Kaçın: Liquid Glass'ı marka özelliği gibi kullanmak; o sistem katmanı (nav bar, tab bar), bizim yüzeyimiz değil.

## 3. Editoryal / yemek kitabı

### Ottolenghi kitapları (NOPI, SIMPLE) — Here Design / Caz Hildebrand — editoryal
Link: https://www.designweek.co.uk/inspiration/nopi-the-cookbook-by-here-design/ · https://www.dandad.org/work/d-ad-awards-archive/nopi · https://penguin.co.uk/articles/2020/10/ottolenghi-flavour-caz-hildebrand-new-cookbook-design   Görüldü: 2026-12-08
İyi olan: NOPI'de logodaki "O" tüm kitap boyunca tek grafik araç; kapakta bir tavaya dönüşüyor. Yani **tek bir geometrik fikir** kitabın tamamını taşıyor. SIMPLE'da renk kodlu, kolay takip edilen sayfalar.
Al: **Tabak dairesi** bizim tek geometrik aracımız olsun: kuşbakışı tabak = daire; ikon, liste, detay, widget, site hep aynı daireden türesin (DIRECTION imza hamlesi 1).
Kaçın: Kitap sayfası taklidi (kâğıt dokusu, sayfa kıvrımı, skeuomorfizm).

### Bon Appétit yeniden tasarımı — MCKL + iç ekip — editoryal tipografi
Link: https://www.mckltype.com/custom/bonappetit · https://www.printmag.com/design-news/bon-appetit-rebrand/   Görüldü: 2026-12-08
İyi olan: 1950-60'ların yemek kitaplarından türetilmiş özel yazı ("Aperitif"); kimliği renkten çok **yazı karakteri** taşıyor.
Al: Kimliğin %50'si tipografi olmalı: başlıklarda tek, karakterli, dar (condensed) bir sans; gövdede sakin serif.
Kaçın: Her sayıda değişen renk oyunları; biz tek, sabit bir aksan istiyoruz.

### The Turkish Cookbook — Musa Dağdeviren (Phaidon, 2019) — editoryal + Türk bağlamı
Link: https://www.phaidon.com/agenda/food/articles/2019/december/17/the-turkish-cookbook-is-shortlisted-for-andre-simon-awards   Görüldü: 2026-12-08
İyi olan: 500+ tarifi düz, beyaz zemin, sade tipografi ve az ama gerçek fotoğrafla taşıyan ansiklopedik yaklaşım; yöresel köken bilgisi tarifin bir parçası.
Al: Tarifin **yöresi** (Ege, Güneydoğu, İç Anadolu) bir meta satırı olarak, küçük büyük-harf etiketle; bayrak emojisi değil.
Kaçın: Ansiklopedi yoğunluğu — telefonda tek elle 18:30'da okunacak.

## 4. Türk bağlamı

### YazıBursa — Bursa tabela ve tabelacı arşivi — Türk vernaküler yazı
Link: https://bl.ag/documenting-the-signs-and-sign-painters-of-bursa-turkey/   Görüldü: 2026-12-08
İyi olan: 1928 harf devriminden sonra tabelacıların ürettiği dar, ağır, el boyaması harfler; manav/bakkal tabelalarının dürüst, büyük rakamları.
Al: **Pazar fiyat kartı rakamları**: dar, ağır, sıkı aralıklı sayılar ("7/9", "20 dk", "2 gün") — eşleşme ve süre her yerde bu sesle (DIRECTION imza hamlesi 2). Bunu bir el yazısı fontuyla değil, dar grotesk (Archivo, condensed) ile yapıyoruz.
Kaçın: Sahte el yazısı / tebeşir fontları, karatahta dokusu — kitsch.

### Aksan (Yaprak Buse Çağlar) — harf devrimi dönemi baskılarından türetilmiş yazı — Türk tipografisi
Link: https://esadtype.esad-amiens.fr/wp-content/uploads/Aksan_SpecimenTemplate.pdf   Görüldü: 2026-12-08
İyi olan: Türkçe aksanlı harfleri (ğ ş ı İ) sonradan eklenmiş değil, çıkış noktası olarak ele alıyor.
Al: Font seçiminde ölçüt: **ğ, ş, İ, ı** büyük boyda iyi çizilmiş olmalı; özellikle "İ" noktası ve "ğ" şapkası dar başlıklarda sıkışmamalı. Seçilen font bu testle onaylanır.
Kaçın: Ticari lisansı belirsiz fontları bundle etmek.

### İznik çinisi paleti — Met Museum / V&A — renk
Link: https://www.metmuseum.org/learn/educators/curriculum-resources/art-of-the-islamic-world/unit-five/chapter-two/featured-works-of-art/image-26 · https://en.wikipedia.org/wiki/Iznik_pottery   Görüldü: 2026-12-08
İyi olan: Beyaz zemin üzerinde kobalt mavisi + 1550'lerden itibaren "domates kırmızısı" (İznik mercanı) + siyah kontur. Az renk, yüksek kontrast, beyaz zemin.
Al: **Renk mantığı**: kırık beyaz zemin + siyah mürekkep + bir mercan kırmızısı + bir kobalt. Desenin kendisini değil, palet ilişkisini alıyoruz.
Kaçın: Çini desenini UI'da süs, arka plan veya bordür olarak kullanmak (turistik hediyelik hissi). Desen sadece fotoğraf prop'u olarak (bir tabağın kenarında) var olabilir.

### Turing Müzesi — Hacıemin reçel teneke kutusu, Güllüoğlu lokum kutusu — Türk ambalaj mirası
Link: https://artsandculture.google.com/asset/hacıemin-jams-tin-box/vwHlDX24aJyZ8w · https://artsandculture.google.com/asset/turkish-delight-box-of-karakoy-gulluoglu-brand/mgHIntstl5anCQ   Görüldü: 2026-12-08
İyi olan: Düz, baskı rengi bloklar; meyveyi gerçekçi değil ama net çizen etiket dili; sınırlı mürekkep sayısı.
Al: **Uygulama ikonu ve App Store çerçeveleri** için: sınırlı mürekkep (2-3 renk), düz baskı hissi, gradient yok.
Kaçın: Nostalji/retro filtre, eskitme dokusu, sahte yıpranma.

## 5. Kategori dışı

### Pentagram — The Philadelphia Inquirer / The Baffler — renk sistemi
Link: https://www.pentagram.com/work/the-philadelphia-inquirer/story · https://www.pentagram.com/work/the-baffler/story   Görüldü: 2026-12-08
İyi olan: Renk dekor değil, **yön bulma**: her bölümün kendi rengi var ama ana yüzey hep aynı kâğıt + mürekkep.
Al: Kategori renkleri (çorba, kahvaltı...) yalnızca küçük işaretlerde (indeks satırının numarası, bir çizgi), asla dolgu bloklarında.
Kaçın: Bölüm başına farklı arka plan rengi.

---

## Sentez

**Kategorinin aşırı kullandığı kalıplar (critic'in "yapma" listesi):**
- Her içeriği yuvarlak beyaz karta koymak; kart içinde kart.
- Hero kartı + gradient perde + üstünde yarı saydam stat hapları.
- Renkli daire içinde ikon (süre/porsiyon/zorluk üçlüsü), parlak kategori daireleri, emoji etiket bulutları.
- Glow gölgeli gradient CTA; yüzen hap tab bar; her bölümde aynı başlık kalıbı.
- 45° stüdyo yemek fotoğrafı ya da düz vektör clip-art.

**Kimsenin almadığı 3 fırsat:**
1. **Kuşbakışı ev sofrası fotoğrafı** tek protokolle (aynı açı, aynı pencere ışığı, 3 gerçek Türk zemini) — kategoride herkes ya stüdyo ya clip-art.
2. **"Elinde 7/9" işaretini marka imzasına çevirmek** — pazar fiyat kartı rakamlarıyla, renge bağlı olmayan dolu/boş nokta dizisiyle. Rakipler bunu küçük gri bir yazı olarak geçiyor.
3. **Tipografik indeks** — kategorileri ikonla değil, gazete içindekiler sayfası gibi sayılı bir listeyle sunmak ("Çorba 34").

**Referans → imza hamlesi eşlemesi:**
- Tabak dairesi (hamle 1) ← NOPI "O" aracı, Turing ambalajları (ikon), Kitchen Stories tek çekim protokolü.
- Pazar rakamları + eşleşme işareti (hamle 2) ← YazıBursa tabelaları, Apple Hava Durumu tek büyük sayı.
- Cetvelli sütun düzeni, kartsız listeler (hamle 3) ← NYT Cooking malzeme listesi, Dağdeviren kitabı, Inquirer.
- Ocak başı pişirme modu (hamle 4) ← Mela vurgulu ölçüler, Crouton satır içi zamanlayıcı.
- Renk mantığı ← İznik paleti (mercan + kobalt + mürekkep + kırık beyaz).

**Cevaplanamayan:** Pazar fiyat kartlarının tipografisine dair yazılı bir kaynak bulunamadı; bu kısım saha gözlemine dayanıyor. Yerel uygulamaların ekran analizi yüzeysel kaldı.
