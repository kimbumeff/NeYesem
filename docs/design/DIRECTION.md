# DIRECTION — Ne Yesem? v2 kimliği

Sahibi: art-director · Durum: Faz 1 taslağı, sahip onayı bekliyor · Tarih: 2026-12-08
Kaynaklar: `references.md` (denetim + referanslar), `illustration-brief.md` (görsel üretim spec'i).
Bu dosya `Theme.swift`'teki mevcut dili (krem kâğıt, kalın serif başlıklar, tomato gradient,
kart + gölge, emoji kategoriler) **bilinçli olarak terk eder**. Renk/punto değerleri burada
*öneridir*; kesin token'ları design-system-architect `SYSTEM.md`'de ölçerek belirler.

---

## 0. Ürün ve kullanıcı, kısaca

"Ne Yesem?" mutfağındakini bilen bir uygulama: dolabını kaydedersin (fotoğraf, barkod, fiş,
ses, hızlı ekle), elindekiyle **şimdi** pişirebileceğin tarifleri görürsün, eksikler alışveriş
listesine düşer. Kullanıcı 20-45 yaş, çalışan, telefonla yaşayan bir Türk ev aşçısı. Uygulamayı
en çok **hafta içi 18:30'da**, buzdolabının kapısı açık, bir eli meşgulken açıyor. Tek bir
sorusu var: "Bu akşam ne yapsam, ve elimde var mı?" Uygulama 3 saniyede bir tabak göstermeli.

## 1. Tek cümle konsept

### Önerilen: **"Kuşbakışı Sofra"**
> Uygulama, akşam tezgâha yukarıdan bakmak gibidir: gerçek tabaklar ve malzemeler tam tepeden,
> pencere ışığında çekilmiş; etraflarında gazetenin yemek köşesi gibi sıkı, mürekkep ağırlıklı
> bir tipografi ve pazar tezgâhındaki fiyat kartı gibi net rakamlar.

Neden bu: Türk ev yemeğinin kalbi sofra ve tezgâh; ikisi de yukarıdan bakılınca anlaşılır
(sahan, tencere, kâse, tepsi hep daire). Kuşbakışı açı (1) AI görsel üretiminin en tutarlı
olduğu açı, (2) daireyi markanın tek geometrik aracı yapar, (3) yemeği stüdyo değil ev
gerçekliğiyle gösterir. Kostüm (çini deseni, nazar boncuğu, el yazısı) gerekmez; kültür
**nesnelerde** (sahan, ince belli bardak, bakır tepsi, mermer tezgâh) ve **dilde** yaşar.

### Alternatif B: "Pazar Tezgâhı"
Malzeme önce gelir: dolap bir tezgâh, her ürün üstünde boyalı fiyat kartı gibi büyük, dar
rakamlar (adet, gün), bol aksan rengi, enerjik. Güçlü: "dolabım" ekranı çok karakterli olur.
Zayıf: tarif/okuma ekranlarında gürültülü; kitsch'e kayma riski yüksek. → Rakam dili (imza
hamlesi 2) önerilen konsepte taşındı.

### Alternatif C: "Annemin Tarif Defteri"
Çizgili defter kâğıdı, kenar notları, el yazısı vurgular, bantla yapıştırılmış fotoğraflar.
Güçlü: duygusal, sıcak. Zayıf: skeuomorfik, Dynamic Type ve karanlık modla kavga eder,
el yazısı fontu 2 hafta sonra ucuzlar; v1.1 "Taze mutfak"taki çocuksuluk riskine geri döner.
→ Sadece "Notlarım" özelliğinin metin tonu buradan alınabilir.

**Öneri: A (Kuşbakışı Sofra), B'nin rakam diliyle.**

## 2. Kime, hangi anda

- **18:30, buzdolabı açık, tek el:** Ana sayfada ilk görünen şey *bir tabak ve bir sayı*
  ("Bu akşam: Menemen — elinde 5/6"). Başparmak bölgesinde tek eylem.
- **Pazar/market, yürürken:** Alışveriş listesi kâğıt not gibi; kocaman işaretleme alanları.
- **Ocak başı, eller ıslak/yağlı:** Pişirme modu karanlık, büyük adım numarası, okunur ama
  bağırmayan metin, zamanlayıcı rakamları 1,5 m'den okunur.
- **Pazar sabahı, kanepede, iPad:** Gazete/kitap gibi iki sayfalık yayılım, keşif modu.

## 3. His (4 sıfat) + karşıtları

| Sıfat | Ne demek | Ne değil |
|---|---|---|
| **İştah açan** | Yemek gerçek, büyük, ışık doğal | Parlak stüdyo, buhar efekti, "food porn" |
| **Kendinden emin** | Az eleman, büyük kararlar, sert hiyerarşi | Her şeye rozet/ikon/gölge eklemek |
| **Evden** | Sahan, mermer tezgâh, keten örtü; "sen" dili | Turistik çini, nazar boncuğu, Osmanlı süsü |
| **Sıcak** | Kâğıt-mürekkep kontrastı, mercan aksan | "Turuncu her yer", krem-sarı filtre, glow |

## 4. İmza hamleleri (5)

1. **Tabak dairesi.** Her tarifin görseli, tepeden çekilmiş gerçek kabının **dekupe dairesi**dir
   (arka planı kesilmiş). Kutu, kart, çerçeve yok; daire kâğıdın üstünde durur. Detay ve ana
   sayfa manşetinde tabak ekrandan **taşar** (sağ/üst kenardan %15-30 kırpılır). Listede 64-72pt
   daire, satırın solunda. İkon, widget, site ve App Store hep aynı daireden türer.
2. **Pazar rakamları ve eşleşme işareti.** Tüm sayılar (eşleşme "5/6", "20 dk", "2 gün",
   porsiyon, adım numarası, zamanlayıcı) dar ve ağır bir grotesk ile, sıkı, tabular yazılır —
   manav fiyat kartı gibi. Eşleşme her yerde aynı işaret: **büyük "5/6" + altında 6 nokta,
   5'i dolu (mürekkep), 1'i boş halka**. Renk ikincil; dolu/boş ayrımı tek başına anlaşılır.
   Eksik varsa boş halkalar mercan çizgili.
3. **Cetvel, kart değil.** İçerik kâğıdın üstüne doğrudan dizilir; ayrımı **ince çizgiler
   (hairline), boşluk ve tipografi** yapar. Malzeme listesi asılı girintili iki sütun (miktar |
   ad). Adımlar büyük dar numara + serif metin. Konteyner yalnızca gerçekten nesne olan yerde:
   sistem sheet'leri, giriş alanları, paywall plan seçimi.
4. **Tipografik indeks.** Kategoriler ikon/daire/emoji değil, gazete içindekiler sayfası gibi
   bir liste: "Çorba ··· 34", "Kahvaltı ··· 41". Kategori rengi sadece sayıda ya da 2pt'lik
   bir çizgide. Filtreler de çip bulutu değil, sözcük satırı (seçili olan altı çizili, mürekkep).
5. **Ocak başı modu.** Pişirme modu her zaman koyu zemin (açık modda bile), ekranın üst
   yarısında dev dar adım numarası ("3" / 7), altında New York serif'te sakin adım metni;
   metindeki ölçü ve süreler mercan renginde. Zamanlayıcı ayrı kart değil, satır içi büyük rakam.

## 5. Renk yönü — "Mürekkep, kâğıt, mercan, kobalt"

İznik mantığı: kırık beyaz zemin, siyah mürekkep, **bir** sıcak kırmızı, **bir** derin mavi.
Gradient yok. Renk dolgu bloğu olarak değil, işaret olarak kullanılır. Hex'ler öneridir.

| Rol | Ad | Açık | Koyu | Kullanım |
|---|---|---|---|---|
| Zemin | **Kâğıt** / **Ocak** | `#F4F1EA` (gazete kâğıdı, krem değil) | `#131210` (sıcak kömür, kahve değil) | Tüm ekranlar |
| Yükseltilmiş | **Tezgâh** | `#ECE7DD` | `#1D1B18` | Sheet, giriş alanı, seçili satır |
| Ana metin | **Mürekkep** | `#191612` | `#EEE9E0` | Başlık, gövde, dolu eşleşme noktası |
| İkincil metin | **Kurşun** | `#6A6359` | `#A29B90` | Meta, yardımcı metin |
| Çizgi | **Cetvel** | `#D8D2C6` | `#33302B` | Hairline ayırıcılar |
| Ana aksan | **Mercan** (İznik kırmızısı) | `#B8331E` | `#F0674C` | Birincil eylem, "eksik", vurgulu ölçü |
| İkincil aksan | **Kobalt** (çini mavisi) | `#24439A` | `#93A9F2` | Bağlantı, seçili sekme/filtre, AI Şef'in sesi, zamanlayıcı |
| Durum: var/taze | **Zeytin** | `#4C6A27` | `#A6C27A` | Sadece küçük metin/ikon ("dolapta") |
| Durum: bozulmak üzere | **Hardal** | `#9A6A00` | `#E6B847` | "Yarın", "2 gün kaldı" |

Kurallar: Bir ekranda mercan dolgu en fazla **bir** kez (birincil buton). Kobalt asla buton
dolgusu değildir. Kategori renkleri 8 sessiz ton olarak kalabilir ama yalnızca indeks sayısı ve
ince çizgi için. Koyu mod "kahverengi" değil "kömür": fotoğraflar koyuda daha iyi parlar.

## 6. Tipografi yönü

| Rol | Font | Neden |
|---|---|---|
| **Manşet + rakamlar** | **Archivo** (Omnibus-Type, SIL OFL 1.1, variable: wght 100-900, wdth 62-125) — dar genişlik (~wdth 70), ExtraBold/Black | Tabela/gazete manşeti sesi; tabular rakam; Türkçe kapsamı FONTLOG'da listeli. Bundle edilir (tek variable TTF). |
| **Okuma** (tarif girişi, adımlar, Şef cevapları) | **New York** (sistem serif), Regular/Medium, metin boyutlarında | Ücretsiz, Dynamic Type yerel; kalın display değil, sakin okuma. |
| **Arayüz** (butonlar, liste, nav, form) | **SF Pro** (sistem) | Native, erişilebilir. SF Rounded **kullanılmaz** (v1.1 çocuksuluğu). |

- Manşetler cümle düzeninde, sıkı satır aralığı; kısa etiketler büyük harf olabilir (yalnızca
  `tr_TR` ile büyütülerek: "İ" doğru).
- Fraunces / "yumuşak, kıvrık serif" bilinçli olarak reddedildi: 2023-25'in her AI açılış
  sayfasında var. Bold New York display de bırakılıyor (bugünkü "AI" görüntünün parçası).
- Kabul testi: Archivo dar ağır kesimde "Ğ İ ş ı" 34pt+ boyda kontrol edilir; İ noktası ve ğ
  şapkası satır aralığında kesilmemeli. Lisans: OFL, uygulama içine gömmek serbest; font adı
  değiştirilmeden yeniden dağıtılmaz (sadece app bundle içinde).
- Dynamic Type: Archivo `UIFontMetrics` ile ölçeklenir; AX boyutlarda manşet tavanı konur,
  gövde sınırsız büyür.

## 7. Görsel dil (görüntü = kimliğin yarısı)

**Karar: Düz vektör illüstrasyonlar (305 + 114) emekliye ayrılıyor. Yerine ComfyUI Flux ile
yerel üretilen, tek protokollü, kuşbakışı "ev sofrası" fotoğrafları.** Ayrıntı ve promptlar:
`illustration-brief.md`.

- **Açı:** Her zaman tam tepeden (90°). İstisna yok.
- **Işık:** Saat 10 yönünden yumuşak pencere ışığı; gölgeler sağ-alta, kısa ve yumuşak. Flaş,
  arka ışık, buhar, dumanlı atmosfer yok.
- **Zemin (tarif sahnesi):** Sadece 3 yüzey: açık gri damarlı **mermer tezgâh**, açık meşe
  **ahşap sofra**, doğal **keten örtü**. Koyu/moody zemin yok.
- **Kaplar:** Türk ev gereçleri — bakır/alüminyum sahan, toprak güveç, beyaz porselen kâse,
  ince belli bardak, fırın tepsisi. Desenli (Kütahya/İznik kenarlı) tabak en fazla her 6
  tarifte 1, prop olarak.
- **Kompozisyon:** Kap merkezde, karenin ~%70'i; kenarda en fazla bir yardımcı nesne (ekmek
  dilimi, limon, kaşık) ve kadrajdan **taşıyor**. Eller, insan, yazı, logo yok.
- **İki çıktı, tek üretim:** (a) `sofra` — zeminli tam kare sahne (detay hero, site, App Store,
  büyük widget); (b) `tabak` — kabın dekupe dairesi, alfa kanallı (listeler, rafa dizilenler,
  küçük widget, watch). Dekupe sayesinde açık/koyu her zeminde aynı görsel.
- **Malzemeler:** Tepeden, tek ürün veya 2-3'lük doğal küme, düz kırık beyaz fon üzerinde
  çekilip dekupe edilir. Paketli ürünler (un, süt, yoğurt) **paketiyle değil, içeriğiyle** —
  küçük bir kâsede; marka/yazı asla.
- **Görsel yoksa (AI tarifleri, nadir ürün):** Sahte görsel üretilmez. Kâğıt zeminde, ince
  cetvel çizgisiyle çizilmiş **boş tabak dairesi** + içinde tarif adının baş harfi (Archivo,
  dar, Kurşun renk). Dürüst ve tipografik.
- **Kullanıcı fotoğrafı** (tarama, tabak analizi): Olduğu gibi, kırpılmadan; filtre yok.
- **Doku:** Yok. Kâğıt dokusu, grain, eskitme kullanılmaz; "kâğıt" hissi renkten ve
  tipografiden gelir.

**Ekran ekran görsel kullanımı:** Ana sayfa — manşet tabağı ekranın üst-sağından taşar
(genişliğin ~%110'u). Keşif/listeler — 64-72pt tabak dairesi, satır solunda. Tarif detayı —
`sofra` sahnesi kenardan kenara kare, altında başlık kâğıda oturur (gradient perde yok; başlık
görselin *üstüne* yazılmaz). Pişirme modu — görsel yok, sadece adım. Widget — tabak dairesi +
rakam. Site — `sofra` sahneleri büyük, gazete düzeninde.

## 8. İkonografi

- SF Symbols, **monokrom**, Mürekkep veya Kurşun renginde, metin ağırlığıyla eşleşik
  (Regular/Medium). Hiyerarşik/çok renkli render yok.
- Renkli daire içinde ikon **yok**. Süre/porsiyon/zorluk üçlüsü ikonla değil, rakam + kelime
  ile ("20 dk · 2 kişi · kolay").
- Birincil arayüzde emoji **yok** (etiketler, kategoriler, çipler dahil). `RecipeCategory.emoji`
  UI'da kullanılmaz.
- Tab bar ikonları sistem stili; özel çizim ikon gerekirse tek çizgi kalınlığında, köşesiz.

## 9. Hareket karakteri — "kapak gibi tok"

- Kısa, kararlı, sönümlü: tencere kapağının yerine oturması. Süreler 180-280 ms, ease-out;
  zıplayan spring yok (hasar: bugünkü her yerde 0.97 ölçek + spring).
- **Tek ifade anı:** Tarif detayında kaydırırken tabak dairesi birkaç derece döner ve hafif
  küçülür (sofrada tabağı çevirmek). Eşleşme sayısı değişince rakam kısa bir sayaçla döner.
- Dolaba/listeye ekleme: öğe yerine "oturur" + hafif haptic. Alışveriş işaretleme: kalem
  çizgisi gibi soldan sağa üstü çizilir.
- **Hiç hareket etmeyenler:** liste satırlarının girişte kademeli belirmesi (staggeredAppear
  kalkar), rafların ölçeklenmesi, shimmer (yerine statik iskelet), arka plan, başlıklar.
- Reduce Motion: yalnızca opaklık; döndürme ve sayaç kapalı.

## 10. Yerleşim ilkeleri

- **Izgara:** iPhone 4 sütun, 20pt kenar boşluğu (SE'de 16), 4pt taban ölçek. Metin sola
  yaslı; ortalanmış ekran yok (boş durum dahil).
- **Ritim:** Bir ekranda aynı bölüm kalıbı **ardışık iki kez** kullanılamaz. Ana sayfa örneği:
  (1) manşet — taşan tabak + dar başlık + 5/6; (2) "Dolabında bekleyenler" — dekupe malzemeler
  yatay tezgâh dizisi, altlarında "2 gün" rakamı, kutusuz; (3) "Elindekiyle" — cetvelli liste
  satırları; (4) indeks — tipografik kategori listesi; (5) koleksiyon — tek büyük `sofra`
  fotoğrafı + iki satır metin.
- **Bölüm başlıkları:** Renkli SF Symbol + serif başlık kalıbı kalkar. Başlık = küçük, büyük
  harf, aralıklı SF etiket (Kurşun) + üstünde tam genişlik cetvel çizgisi. Büyük manşet sadece
  ekranın birincil nesnesi için.
- **Asimetri:** Görseller kenardan taşar (sağ/üst), metin sol kolonda kalır. Tam genişlik
  görsel yalnızca detay hero'su, koleksiyon ve site/App Store'da.
- **Tab bar:** Sistem tab bar'ı (iOS 26'da Liquid Glass, iOS 17'de standart); yüzen özel hap
  tab bar kalkar. "Ekle" sistem stilinde, farklı renk/dolgu yok.

## 11. Yasaklar (asla)

1. İçeriği yuvarlak kartlara koymak; kart içinde kart; gölgeli beyaz kutu dizileri.
2. Dekoratif gradient (buton, hero, kart, arka plan glow'u dahil), glow/renkli gölge, blur,
   glassmorphism (sistem çubukları hariç).
3. Mor/pembe/mavi "AI" renkleri ve ✨ sparkle ikonu; AI özellikleri ürünün kendi paletiyle
   (kobalt ses rengi) konuşur.
4. Emoji'yi ikon, etiket veya kategori olarak kullanmak; bayrak emojisiyle yöre göstermek.
5. Renkli daire içinde ikon; parlak (highlight'lı) kategori daireleri; çip bulutları.
6. Aynı bölüm başlığı/aynı kart rafı kalıbının bir ekranda tekrar tekrar dizilmesi.
7. Görselin üstüne gradient perde ile beyaz başlık basmak.
8. Düz vektör clip-art, stok fotoğraf, 45° stüdyo yemek fotoğrafı, buhar/duman efekti.
9. Çini deseni, nazar boncuğu, Osmanlı süsü, el yazısı/tebeşir fontu, kâğıt dokusu.
10. Ekranı dolduran kalın serif paragraf (pişirme modu dahil).
11. SF Rounded; "Taze mutfak" tarzı büyük renk blokları.
12. Krem-sarı ton + üstte safran ışıltısı; koyu modda kahverengi zemin.

## 12. iPad tutumu

- Telefon büyütmesi değil, **iki sayfalık yayılım** (açık yemek kitabı). Tarifler:
  `NavigationSplitView` — solda cetvelli liste, sağda detay. Detayda `sofra` sahnesi sol yarıda
  sabit, malzeme + adımlar sağ yarıda kayar.
- Okuma metni kolonu ≤ ~600pt ölçü (satır başına ~65 karakter); **görseller okuma kolonunun
  dışına taşabilir** (720pt `readableContentWidth` kuralı metin içindir; görsel istisnası
  SYSTEM.md'de tanımlanmalı — UX/system kararı).
- Ana sayfa iPad'de: sol sayfa manşet tabağı, sağ sayfa "elindekiyle" listesi + indeks.
- Pişirme modu yatayda: solda dev adım numarası + zamanlayıcı, sağda metin.

## 13. Yüzeyler

- **Uygulama ikonu:** Mercan zemin üzerinde tam tepeden bir sahan dairesi (kırık beyaz) — sahan
  kulpu soru işaretinin kancasını, tek bir yumurta sarısı (hardal) noktayı oluşturur: "Ne
  Yesem?" sorusu bir tabak. Düz baskı, 2-3 mürekkep, gradient/gölge yok. Küçük boyutta yalnızca
  daire + kanca okunmalı. Koyu/tinted iOS ikon varyantları aynı silüet.
- **Widget:** Tabak dairesi + Archivo rakamı ("5/6", "2 gün"). Kâğıt/Ocak zemin, kart yok.
- **Live Activity / Dynamic Island:** Adım numarası + zamanlayıcı, Archivo dar rakam, kobalt.
- **Watch:** Sadece rakamlar ve tek satır metin; siyah zemin, mercan tek aksan.
- **App Store ekranları:** Kâğıt zemin, Archivo manşet altyazılar, cihaz çerçevesinin
  arkasından taşan büyük `sofra` dairesi. Gradient arka plan yok.
- **Site:** Aynı palet + font + `sofra` fotoğrafları; gazete yemek sayfası düzeni (sütunlar,
  cetveller). `hero.svg` emekli.

## 14. Critic checklist (ekran görüntüsünden evet/hayır)

1. Ekranda yuvarlak köşeli, gölgeli içerik kartı **yok** mu (sheet, giriş alanı, paywall planı hariç)?
2. Hiçbir buton, başlık veya arka planda gradient, glow veya renkli gölge **yok** mu?
3. Tarif görselleri tepeden çekilmiş fotoğraf mı ve listede dekupe daire olarak mı duruyor (kutu içinde değil)?
4. Ana sayfa ve detayda tabak dairesi ekran kenarından taşıyor mu?
5. Tüm sayılar (eşleşme, süre, gün, adım) aynı dar/ağır rakam fontunda mı?
6. Eşleşme işareti ("5/6" + nokta dizisi) gri tonlamada da (renksiz) okunuyor mu?
7. Ekranda mercan dolgu en fazla bir kez mi kullanılmış?
8. Birincil arayüzde emoji ve renkli-daire-içinde-ikon **yok** mu?
9. Aynı bölüm kalıbı ardışık iki kez tekrar **etmiyor** mu?
10. Koyu mod zemini nötr-sıcak kömür mü (kahverengi değil), fotoğraflar dekupe olduğu için kutusuz mu?
11. Pişirme modunda adım numarası dev, adım metni okuma boyutunda ve ölçüler vurgulu mu?
12. Logo/ikon gizlenince bile ekran "Ne Yesem?" olarak tanınıyor mu (tabak dairesi + rakam dili + mercan/kobalt)?

## 15. Sahibe sorular

1. **Fotoğrafa geçiş:** 419 görselin tamamı yeniden üretilecek. Önce 10 tarif + 5 malzemelik bir
   pilot üretip onayına sunalım mı? (Önerim: evet; pilot geçmezse illüstrasyon yeniden
   stillendirilir, konsept değişmez.)
2. **Font gömme:** Archivo (OFL, ücretsiz) uygulamaya eklenecek, ~300-500 KB. Onay?
3. **Aksan:** Mercan ana aksan, kobalt ikincil. Kobaltın AI Şef'in rengi olması sana uygun mu,
   yoksa Şef de mürekkep/mercan mı konuşsun?

## Onay kayıtları (2026-12-08)

Sahip onayı alındı, Faz 3'e geçildi:

1. **Fotoğraf:** 15 görsellik pilot onaylandı. Tüm tarif ve malzeme görselleri bu brief ile Flux'ta kuşbakışı fotoğraf olarak üretilir, düz illüstrasyonlar emekliye ayrılır.
2. **Font:** Archivo Condensed (SemiBold + ExtraBold, SIL OFL 1.1) uygulamaya ve widget target'ına gömülür.
3. **AI Şef rengi:** kobalt (`cobalt` token). Mercan yalnız birincil eylem ve "eksik" vurgusu için kalır.
4. **iPad istisnası:** manşet ve tarif detay görselleri okuma kolonunun dışına taşabilir.
