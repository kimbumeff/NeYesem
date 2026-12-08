# AI Şef + Şefe sor — `chef`

Kod: `Features/Chef/ChefView.swift`, `ChefModeSection.swift`, `ChefResultView.swift`, `ChefChatView.swift`,
`AI/*` · CI: `30-ai-sef`, `31-ai-sef-sonuc`, `32-ai-sef-modlar`, `40-sefe-sor`, `41-sefe-sor-cevap`

## Ses kuralı (DIRECTION §5, §11.3)
AI = **Kobalt "ses"**: Şef'in cümleleri, AI etiketi, "AI ile" eylemleri Kobalt metin. Mor, pembe,
gradient hero, ✨ yok. Şef bir *kişi* gibi konuşur ama avatar/maskot yok; kimliği tipografi
(New York italik değil, New York Regular + Kobalt) ve "Şef:" ön ekidir.

---

## A. AI Şef — tarif oluştur

### İş
Bozulacaklar ya da elimdekilerle **katalogda olmayan** bir tarif üretmek. Başarı: dolaptan öneriler
önceden seçili; tek dokunuşla üret; sonuç ≤ 15 sn; kaydet → Tarifler'de.

### Giriş / çıkış
Giriş: Tarifler `open_chef` (fullScreenCover); Ana Sayfa "Şef bir şey bulsun"; Dolabım "Bunlarla ne
pişer?" (mod `use_soon` önseçili). Çıkış: Kapat; sonuç → Kaydet → Tarif detayı/Tarifler; Şefe sor (push).

### Yerleşim — iPhone 6.1"
```
┌──────────────────────────────────────────┐
│ Kapat            AI Şef                  │
│                                          │
│ Bugün sana ne pişireyim?                 │  ① Archivo display, sol yaslı (gradient
│ Malzemeleri seç, gerisini birlikte       │     hero kartı kalkar). Alt cümle Kobalt
│ düşünelim.                               │     (Şef'in sesi)
│ ──────────────────────────────────────── │
│ MALZEMELER                    6 seçili   │  ② CounterShelf'in seçilebilir hali:
│ (yoğ)✓ (dom)✓ (biber)✓ (sarım) (tuz)  →  │     dekupe daireler, seçili = Mürekkep
│ Yoğurt Domates Biber  Sarımsak           │     halka + ✓; bozulacak olanların altında
│ yarın  2 gün                             │     Hardal gün; yatay kayar
│ Sadece dolabımdakilerle          ( ●)    │  ③ toggle satırı + açıklama Kurşun
│ ──────────────────────────────────────── │
│ ŞEFİN MODU                               │  ④ mod listesi (RuledRow.selectable):
│ ○ Bozulacakları kullan · 2 ürün bekliyor │     tek seçim değil, çoklu; seçili = dolu
│ ○ Artıkları değerlendir                  │     halka. Seçilince satırın altı açılır
│ ○ Bütçe dostu · ucuz, az alışveriş       │     (use_soon listesi / artık girişi)
│ ○ Çocuklar için · acısız, yumuşak        │
│ ○ Mevsiminde · aralık ürünleri           │
│ ──────────────────────────────────────── │
│ SÜRE     Fark etmez  15  30  45 dk       │  ⑤ kelime satırları (WordFilterRow)
│ KİŞİ     − 2 +                           │     + InlineStepper
│ MUTFAK   Fark etmez  Ege  Karadeniz …    │
│ NOT      [ ör. fırında olsun          ]  │     tek giriş alanı (Tezgâh)
│ Alerjilerin dikkate alınacak: gluten.    │  ⑥ güven satırları (Kurşun, küçük)
├──────────────────────────────────────────┤
│ Bu ay 4 ücretsiz tarif hakkın kaldı.     │  ⑦ PrimaryBar üstünde kota (MarketNumeral)
│ ┌────────────── Tarif oluştur ─────────┐ │     Mercan dolgu (tek)
│ Şefe sor →                               │  ⑧ ikincil: Kobalt metin, alt barda
└──────────────────────────────────────────┘
```
Kalıp: başlık ifadesi → seçilebilir tezgâh dizisi → seçilebilir cetvelli liste → kelime satırları
→ dipnot. Bugünkü "Şefe sor" kartı üstten ⑧'e iner (birincil iş tarif üretmek).
SE: ② en az 3,5 öğe; katlama ③ altında; ⑦ pinned. iPad: `readableContentWidth`, fullScreen yerine
`.formSheet` değil — fullScreen kalır (odak modu) ama içerik 600pt kolon.

### Üretim (AIWorking)
Ekran kararmaz; içerik yerinde soluklaşır, ⑦ yerine: "Dolabına bakıp tarifini yazıyorum…" (Kobalt)
+ "Bu birkaç saniye sürebilir." + boş tabak dairesi çevresinde dönen tek çizgi + "Vazgeç"
(`chef_cancel`). Reduce Motion: statik.

### Sonuç (`ChefResultView`)
Tarif detayı düzeninin aynısı (`recipe-detail.md`) şu farklarla:
- ① yerine EmptyPlate kare (görsel yok, baş harf) — sahte görsel üretilmez.
- ② etiketin başında Kobalt "AI TARİFİ" + hemen altında tek satır banner (kutu değil, Kobalt sol
  çizgi): "AI tarafından oluşturuldu · Malzemeleri ve pişirme süresini kontrol et." (`chef_ai_banner`)
- MatchMark: "Dolabından 5/6 kullanıldı" — Şef'in neyi kullandığını gösterir.
- Alt bar: Mercan "Kaydet" (`chef_save` → "Kaydedildi ✓", devre dışı) + ikincil "Yeniden dene"
  (`chef_retry`) + sol üst "Kapat" (`chef_close`).

### Durumlar
- **Dolap boş:** ② yerine "Dolabın şu an boş. Ne istediğini aşağıdaki nota yazabilirsin."
- **Kota bitti:** ⑦ "Bu ayki ücretsiz tarif hakkın doldu." + düğme "Planlara göz at" (paywall) yerine
  geçer; Mercan dolgu bu düğmede.
- **Giriş gerekli:** ⑦ "Şef için giriş yap" + giriş sheet'i.
- **Hata:** `chef_error` satır içi: "Şef şu an cevap veremedi. {sebep}" + "Tekrar dene" (`chef_retry`)
  + Kod (küçük, Kurşun).
- **Çevrimdışı:** ⑦ devre dışı + "İnternet gelince Şef hazır."
- **AX5:** ② dikey seçim listesi; ⑤ etiket ve seçenekler alt alta.

---

## B. Şefe sor — sohbet

### İş
Pişirirken/planlarken kısa soru: ikame, süre, püf noktası. Başarı: öneri sorusu tek dokunuş; cevap
okunur, sohbet balonu kalabalığı yok.

### Yerleşim
```
┌──────────────────────────────────────────┐
│ ‹               Şefe sor                 │
│ Merhaba, ben Şef.                        │  ① karşılama (Archivo, sol yaslı) +
│ Dolabını biliyorum. Ne pişireceğini,     │     Kobalt alt cümle; alerji satırı Kurşun
│ neyin yerine ne koyacağını sor.          │
│ Alerjilerini hesaba katıyorum: gluten.   │
│ ──────────────────────────────────────── │
│ SEN                                      │  ② MESAJLAR = "röportaj" düzeni, balon YOK:
│ Yumurtanın yerine ne kullanırım?         │     konuşan etiketi küçük BÜYÜK HARF
│                                          │     (SEN Kurşun / ŞEF Kobalt), metin altında;
│ ŞEF                                      │     Şef metni New York Regular, kullanıcınınki
│ 1 yemek kaşığı keten tohumu + 3 yemek    │     SF Body. Mesajlar arası Cetvel çizgi.
│ kaşığı su; 5 dakika beklet.              │     Ölçüler Mercan değil — Mürekkep Medium
│ ──────────────────────────────────────── │
│ ŞEF yazıyor…                             │  ③ `chef_chat_typing`
├──────────────────────────────────────────┤
│ Bu akşam ne pişirsem?  Pirinç nasıl …  → │  ④ öneri soruları: kelime satırı (yatay),
│ ┌ Şefe bir şey sor… ───────────── (↑) ┐  │     altı noktalı çizgi; ⑤ giriş alanı +
│ Bu ay 18 soru hakkın kaldı · Alerjen      │     gönder (ok, Mürekkep daire çizgi)
│ içeriğini her zaman kontrol et.          │  ⑥ kota + uyarı dipnotu
└──────────────────────────────────────────┘
```
İlk açılışta ④ öneriler ①'in hemen altında da büyük cetvelli satırlar olarak (3 adet) durur; ilk
mesajdan sonra yalnız alt kelime satırında kalır.

### Durumlar
Kota bitti: ⑤ yerine "Bu ayki soru hakkın doldu" + "Planlara göz at". Hata: son mesaj altında
`chef_chat_error` + "Tekrar dene" (`chef_chat_retry`). Çevrimdışı: ⑤ devre dışı + "İnternet gelince
sorabilirsin." AX5: ④ dikey liste; giriş alanı çok satıra büyür.

### Hareket
Yeni mesaj `motion.fade` + 8pt; cevap akışla (streaming) gelirse metin yerinde uzar, kaydırma alta
yapışır. Balon büyüme animasyonu yok.

## Metin
| Yer | Metin |
|---|---|
| AI Şef | AI Şef · Kapat · Bugün sana ne pişireyim? · Malzemeleri seç, gerisini birlikte düşünelim. · Malzemeler · {n} seçili · Sadece dolabımdakilerle · Tuz, su gibi temel şeyler dışında eksik malzeme önermez. · Şefin modu · Bozulacakları kullan · Artıkları değerlendir · Bütçe dostu · Çocuklar için · Mevsiminde · Süre · Kişi · Mutfak · Not · Alerjilerin dikkate alınacak: {x} · Bu ay {n} ücretsiz tarif hakkın kaldı. · Tarif oluştur · Şefe sor |
| Üretim | Dolabına bakıp tarifini yazıyorum… · Bu birkaç saniye sürebilir. · Vazgeç |
| Sonuç | AI tarifi · AI tarafından oluşturuldu · Malzemeleri ve pişirme süresini kontrol et. · Kaydet · Kaydedildi · Yeniden dene |
| Sohbet | Şefe sor · Merhaba, ben Şef. · Dolabını biliyorum. Ne pişireceğini, neyin yerine ne koyacağını sor. · Sen · Şef · Şef yazıyor… · Şefe bir şey sor… · Gönder · Bu ay {n} soru hakkın kaldı · Alerjen içeriğini her zaman kontrol et. |

## Erişilebilirlik
- Mesaj: tek öğe, label "Sen: …" / "Şef: …" (bugünkü kalıp). Yeni Şef cevabı `announcement`.
- Malzeme daireleri: "Yoğurt, yarın bozuluyor, seçili".
- Mod satırları: `.isButton` + `.isSelected`.

### UI testlerinin kullandığı (korunacak)
AI Şef: `open_chef` · `chef_generate` (alt bar, `isEnabled`) · staticText tam
`Bugün sana ne pişireyim?` · `chef_mode_use_soon` · `chef_mode_leftovers` · `chef_mode_budget` ·
`chef_mode_kids` · `chef_mode_seasonal` · `chef_use_soon_list` (label bozulacak adları içerir) ·
`chef_leftover_input` · `chef_leftover_add` · `chef_region_picker` · `chef_use_taste` ·
`chef_only_what_i_have` · `chef_servings` · `chef_note` · `chef_preferences_notice` ·
`chef_remaining` · `chef_cancel` · `chef_error` · `chef_retry` · `chef_open_chat` · `chef_close`
(hem form hem sonuç) · `chef_ai_banner` · `chef_save` (label "Kaydedildi" içerir) · sonuç başlığı
staticText (ör. "Fırında Sebzeli Omlet").
Not: `test32` mod satırlarını alt panelin üstüne sürüklüyor (`nyDragIntoView`) — ④ satırları
normal kaydırma içinde kalmalı, pinned alt bar ekranın %40'ını geçmemeli.
Şefe sor: `navigationBars["Şefe sor"]` · `chef_chat_remaining` · `chef_chat_suggestion_<0-2>`
(button) · `chef_chat_input` · `chef_chat_send` · `chef_chat_welcome` · `chef_chat_error` ·
`chef_chat_retry` · `chef_chat_typing` · `chef_chat_message_user` / `_chef` · `home_chef_chat`.

## Kabul kriterleri
1. AI ekranlarında gradient hero, mor, ✨ yok; Şef'in sesi Kobalt metin.
2. Malzeme seçimi dekupe daireler; çip bulutu yok.
3. Sohbette balon yok; "SEN / ŞEF" etiketli röportaj düzeni.
4. AI sonucunda sahte görsel yok; "AI tarafından oluşturuldu" uyarısı görünür.
5. Ekranda tek Mercan dolgu.
