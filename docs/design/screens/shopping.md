# Alışveriş — `shopping`

Kod: `Views/ShoppingView.swift` (+ `AddItemSheet` "Alışverişten Ekle") · CI: `06-alisveris-listesi`,
`10-dolabina-ekleyelim-mi`, `50-alisveris-reyonlar`

## İş
Market koridorunda, yürürken, tek elle: **sıradaki reyonda ne alacağım?** İşaretle, geç. Eve
gelince alınanları tek dokunuşla dolaba aktar. Başarı: satır işaretleme tüm satır genişliğinde tek
dokunuş; reyon sırası marketin yürüyüş sırası; liste paylaşılabilir.

## Giriş / çıkış
- Giriş: sekme; derin bağlantı `shopping`; tarif detayı/planlayıcı "eksikleri listeye ekle"
  sonrası (kullanıcı sekmeye kendisi gelir); hatırlatma bildirimi.
- Çıkış: Paylaş (sistem), Alışverişten Ekle (Ekle sheet'i, ilgili adım), ürün düzenle (sheet).

## Veri
`store.shopping` (ad, miktar, aisle, kaynak tarif, isPurchased), sıralama tercihi (reyon / eklenme),
`store.purchasedItems`.

## Yerleşim — iPhone 6.1"

```
┌──────────────────────────────────────────┐
│ Alışveriş                       (⇅) (⇪)  │  nav büyük başlık; sağ: Sıralama, Paylaş
│                                          │
│ 2/7                                      │  ① büyük MarketNumeral sayaç + kelime
│ alındı                                   │     altında ince Cetvel ilerleme çizgisi
│ ▁▁▁▁▁▁▁▁▁░░░░░░░░░░░░░░░░░░░░░░░░░░      │     (Mürekkep dolu kısım, renk değil)
│ ┌──────────────────────────────── (+) ┐  │  ② giriş alanı (Tezgâh, tek konteyner
│ │ Ürün ekle, ör. 2L süt               │  │     istisnası); return = ekle, odak kalır
│ └─────────────────────────────────────┘  │
│ ──────────────────────────────────────── │
│ MANAV ···························· 3     │  ③ reyon başlığı = IndexRow (yapışkan)
│ ◯  Domates               1 kg            │  ④ satır: 28pt boş halka (çizgi) + ad
│    Menemen için                          │     (Body) + miktar sağda (MarketNumeral)
│ ─────────────────────────────────────    │     + kaynak tarif (Kurşun, küçük)
│ ◯  Sivri biber           3 adet          │     satırın TAMAMI dokunma hedefi
│ ──────────────────────────────────────── │
│ SÜT VE KAHVALTILIK ··············· 2     │
│ ◯  Süt                   2 L             │
│ ...                                      │
│ ──────────────────────────────────────── │
│ ALINDI ··························· 2     │  ⑤ alındı bölümü: satırlar üstü çizili,
│ ●  ̶Y̶u̶m̶u̶r̶t̶a̶               10 adet       │     Kurşun, dolu halka ✓
│ ●  ̶E̶k̶m̶e̶k̶                                │
│ Alınanları dolabıma ekle  →              │  ⑥ SecondaryAction (Mürekkep)
└──────────────────────────────────────────┘
```
"Kâğıt not" hissi: kutu yok, Mercan yok (bu ekranda Mercan dolgu sıfır — işaretleme Mürekkep).
Kalıp sırası: sayaç (ifade) → giriş → indeks başlıklı cetvelli liste → soluk liste → eylem.

### İşaretleme sonrası öneri (bugünkü diyalog → engellemeyen şerit)
Bir satır işaretlenince alt kenarda `PlacedToast`: "Domates alındı. Dolabına ekleyelim mi?"
+ eylem "Dolabıma ekle" (accessibilityLabel **"{ad} dolabıma ekle"**) + "Şimdi değil". 5 sn sonra
kendiliğinden kapanır; ürün ⑤'e iner. Arka arkaya işaretlemede şerit sayıyı günceller:
"3 ürün alındı. Dolabına ekleyelim mi?" (label "{n} ürünü dolabıma ekle"). Markette akışı kesmez.
> Test notu: `test05` tek ürün işaretleyip `buttons["Mercimek dolabıma ekle"]` arıyor — şerit
> eylemi bu label'la bir **button** olmalı; snapshot `10-dolabina-ekleyelim-mi` şeridi çeker.

### Eklenme sırası modu
③ başlıkları kalkar; tek bölüm "ALINACAKLAR" (label tam "Alınacaklar") + ⑤.

### SE
- ① sayaç ve ② tek satırda değil, alt alta (gösterildiği gibi); ilk görünümde en az 3 satır.

### iPad
- `readableContentWidth`; yatayda iki sütun **reyon** akışı (sol: Manav, Fırın…; sağ: Süt…, Et…)
  yalnız ≥ 1000pt genişlikte; değilse tek kolon.

## Durumlar
- **Liste boş:** EmptyPlate "Listen boş" + "Ürünleri buradan ekleyebilir ya da bir tarifin
  eksiklerini tek dokunuşla listeye atabilirsin." ② alanı görünür ve odaklanabilir (boş durumda
  da ekleme mümkün).
- **Hepsi alındı:** ① "7/7 alındı" + ifade "Liste tamam, hepsini aldın." (emoji yok) + ⑥ öne çıkar.
- **Alındı yok:** ⑤ ⑥ gizli. **Paylaşılacak bekleyen yok:** Paylaş devre dışı.
- **Ev grubu (paylaşılan liste):** satırda ekleyen kişinin baş harfi (Kurşun, küçük) — "Ayşe ekledi";
  senkron çakışmasında son yazan kazanır, sessiz.
- **Çevrimdışı:** banner; tam çalışır.
- **AX5:** miktar ad'ın altına; kaynak tarif altına; ③ sayı alta; halka büyür (≥ 44 hedef zaten satır).

## Etkileşim ve hareket
- Satıra dokun = işaretle/geri al. Animasyon: ad üstünden kalem çizgisi soldan sağa (`motion.strike`,
  220 ms), halka dolar, 240 ms sonra satır ⑤'e kayar (Reduce Motion: anında çizgi, kayma yok,
  opaklık). Haptic `.selection`.
- Soldan kaydırma: "Sil" (geri al şeridi). Uzun bas: "Düzenle", "Miktarı değiştir", "Tarifi aç".
- ② ekle: satır kendi reyonuna `motion.settle` ile oturur; ilgili reyon başlığı sayacı `motion.count`.
- Paylaş: düz metin, reyon başlıklı; başlık "Alışveriş listesi" (emoji kalkar).

## Metin
| Yer | Metin |
|---|---|
| Nav | Alışveriş · (Sıralama: Reyona göre / Eklenme sırası) · (Listeyi paylaş) |
| ① | {a}/{b} · alındı · Liste tamam, hepsini aldın. |
| ② | Ürün ekle, ör. 2L süt · (Listeye ekle) |
| ④ | {ad} · {miktar} · {tarif} için |
| ⑤ | Alındı |
| ⑥ | Alınanları dolabıma ekle |
| Şerit | {ad} alındı. Dolabına ekleyelim mi? · Dolabıma ekle · Şimdi değil |
| Boş | Listen boş · Ürünleri buradan ekleyebilir ya da bir tarifin eksiklerini tek dokunuşla listeye atabilirsin. |

## Erişilebilirlik
- Satır: button, label "{ad}, {miktar}", value "Alınacak"/"Alındı" (bugünkü gibi), hint "İşaretlemek
  için iki kez dokun". Kaynak tarif label'a eklenir.
- ① tek öğe: "7 üründen 2 tanesi alındı".
- Reyon başlığı `.isHeader`, label "Manav, 3 ürün".

### UI testlerinin kullandığı (korunacak)
`navigationBars["Alışveriş"]` · `shopping_input` (textField; `\n` ile ekleme) · `shopping_row`
(her satır, button, `matching(identifier:)` sayılıyor) · `aisle_<key>` (ör. `aisle_manav`, `aisle_sut`)
· `shopping_order` (menü) + `buttons["Reyona göre" | "Eklenme sırası"]` · `shopping_share` ·
`move_purchased` (⑥) · label tam `Alınacaklar` (eklenme modu başlığı) · button
`"{ad} dolabıma ekle"` (şerit eylemi).

## Kabul kriterleri
1. Kart yok, Mercan dolgu yok; liste kâğıt not gibi.
2. Reyon başlıkları noktalı indeks + sayı.
3. İşaretli satırlar üstü çizili + dolu halka; renksiz de anlaşılır.
4. İşaretleme sonrası engelleyen diyalog değil, alt şerit.
5. Sayaç büyük dar rakam.
