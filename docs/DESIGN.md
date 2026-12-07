# Ne Yesem? — Tasarım sistemi "Taze mutfak" (v1.1)

Kaynak: UI/UX Pro Max (`--design-system "food recipe cooking pantry app warm"` + `--domain product/color/style`, `--stack swiftui`).
Ürün tipi eşleşmesi: **Recipe & Cooking App → Claymorphism + Vibrant & Block-based**, renk odağı "warm food tones (terracotta / sage / cream)".

## Uyarlama kararları
- **Font:** Skill Varela Round + Nunito Sans öneriyor. Font dosyası indirmemek ve Dynamic Type'ı bozmamak için aynı karakterdeki (yuvarlak, samimi) **SF Rounded** kullanıldı (`Font.display`, `.eyebrow`).
- **Claymorphism hafifletildi:** kalın 3–4 px kenarlık yerine 1 px çizgi + iki katmanlı yumuşak gölge (`.clayShadow()`), büyük köşe yarıçapları (kart 24, karo 16, buton 18). Erişilebilirlik riski düşük tutuldu.
- **Vibrant blocks:** tarifler için fotoğraf yokken kategori rengi blok + SF Symbol (emoji yok).
- iOS 26 Liquid Glass sistem çubukları korunur; sadece başlık fontu ve tint değişir.

## Renkler (açık / koyu) ve ölçülen kontrast
| Token | Açık | Koyu | Kullanım | Kontrast (zemin) |
|---|---|---|---|---|
| paper | #FFF7EC | #15110E | ekran zemini | — |
| card | #FFFFFF | #221C18 | kartlar | — |
| ink | #231A15 | #F8EFE5 | ana metin | 16:1 |
| inkSoft | #6A5D53 | #B8AB9F | ikincil metin | 6.0 / 8.4 |
| tomato (paprika) | #C2410C | #FF7A45 | aksiyon, eksik | 4.9 / 7.3 |
| onTomato | #FFFFFF | #15110E | paprika üstü metin | 5.2 / 7.3 |
| olive (taze yeşil) | #2E7D4F | #5FC28C | "dolabında var" | 4.8 / 8.6 |
| amber | #B45309 | #F5A524 | vurgu, AI etiketi | 4.7 / 9.2 |

Kategori blokları üzerinde yalnız beyaz ikon (≥ 3:1, grafik kontrastı); kategori adı koyu yarı saydam hap içinde.

## Kurallar
- Ham hex yalnızca `Theme.swift` içinde; ekranlar token kullanır.
- Dokunma alanı ≥ 44 pt, basma efekti 0.97 ölçek / 180 ms.
- Metinler Dynamic Type ile büyür; sayılar `monospacedDigit`.
