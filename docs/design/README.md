# docs/design — tasarım ekibinin çıktıları

Bu klasör, uygulamanın (ve `site/`'ın) tasarım kararlarının yazılı kaynağıdır. Kod bu
dosyaları uygular; çelişki olursa sıralama **DIRECTION > SYSTEM > ekran spec'i > kod**.
Süreç ve fazlar: kök dizindeki `CLAUDE.md` ("Design team and mandatory process").

| Dosya / klasör | Sahibi (agent) | Faz | İçerik |
|---|---|---|---|
| `DIRECTION.md` | art-director | 1 | Konsept, his, imza hamleleri, yasaklar, görsel/illüstrasyon dili, critic checklist |
| `references.md` | art-director | 1 | Referanslar: link + "bunu al / bundan kaçın" + sentez (görsel indirilmez) |
| `illustration-brief.md` | art-director | 1 (gerekirse) | ComfyUI Flux ile yeni tarif/malzeme çizimleri için stil brief'i |
| `UX.md` | ui-ux-designer | 2 | Bilgi mimarisi, navigasyon haritası, ana akışlar, ortak etkileşim kalıpları |
| `screens/<ekran>.md` | ui-ux-designer | 2 | Ekran başına spec: iş, SE/Pro Max wireframe, durumlar, etkileşim, Türkçe metin, erişilebilirlik, kabul kriterleri |
| `SYSTEM.md` | design-system-architect | 2 | Renk (açık/koyu + ölçülmüş kontrast), Dynamic Type rolleri, boşluk/köşe/gölge, hareket token'ları, bileşenler, Swift eşlemesi |
| `critiques/<YYYY-MM-DD>-r<N>.md` | design-critic | 4 | Gerçek CI ekran görüntülerine göre puan tablosu, "jenerik mi?" denetimi, P0-P3 düzeltme listesi, PASS/ITERATE |
| `qa/<YYYY-MM-DD>-r<N>.md` | qa-engineer | 4 | Cihaz/mod matrisi, Dynamic Type, VoiceOver, TR/EN taşma, UI test kapsamı, site kontrolleri, hata listesi |

Kurallar:
- Kararlar koddan **önce** buraya yazılır. Faz 2 bitince sahibe Türkçe özet sunulur, onay
  gelmeden Faz 3 (kod) başlamaz.
- Her agent yalnızca kendi dosyalarını düzenler; başkasının alanındaki bir sorunu o dosyanın
  sahibine yönlendirir.
- Bitti sayılmak için: son tur critique'te her kategori ≥ 8/10, açık P0/P1 yok (critic + QA),
  CI yeşil. Üç turda olmazsa karar sahibe gider.
- `docs/DESIGN.md` eski (v1.2) tasarım notudur; `SYSTEM.md` yazılınca onun yerine geçer.
- Bu klasöre yapılan push'lar CI'ı tetiklemez (`docs/**` paths-ignore).
- Kişisel isim veya kişisel e-posta yazılmaz; iletişim adresi neyesem-destek@googlegroups.com.
