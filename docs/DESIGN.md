# Ne Yesem? — Tasarım sistemi (v1.2, "Sade iOS")

v1.1'deki "Taze mutfak" (yuvarlak font, büyük renkli bloklar) çocuksu bulundu. v1.2, Apple'ın kendi uygulamaları ve
iyi yapılmış tarif uygulamaları çizgisinde, sistemle uyumlu ve sakin bir dil kullanır.

## İlkeler
- **Tipografi:** SF Pro, sistem metin stilleri (Dynamic Type). Başlıklar bold/semibold; süs font yok.
- **Renk:** sıcak-nötr gruplanmış zemin, beyaz kartlar, gölge yok (sadece ince çizgi). Tek vurgu rengi (paprika) yalnız
  birincil aksiyon ve "eksik" için; yeşil yalnız "dolabında var" için.
- **İkonlar:** kategori başına küçük, %14 tonlu kare içinde renkli SF Symbol (Ayarlar/Hatırlatıcılar tarzı). Büyük renkli blok yok.
- **Yerleşim:** iOS gruplanmış liste düzeni, 16 pt kenar boşluğu, 16 pt köşe yarıçapı, alt aksiyon çubuğu `.bar` malzemesi.
- **Hareket:** basışta hafif opaklık; zıplama/ölçek efekti yok.

## Renkler (açık / koyu), metin kontrastı zemine göre
| Token | Açık | Koyu | Kontrast |
|---|---|---|---|
| paper | #F5F4F1 | #111110 | — |
| card | #FFFFFF | #1C1C1A | — |
| ink | #1C1B19 | #F4F2EE | 15.6 / 16.9 |
| inkSoft | #6B6761 | #A19D96 | 5.1 / 7.0 |
| tomato (vurgu) | #BF3F28 | #FF6A4A | ≥ 4.6 / 6.7 |
| olive (var) | #2D7A4E | #5BC38A | 4.8 / 8.7 |
| amber | #A65C0A | #F0A43A | 4.6 / 9.1 |
