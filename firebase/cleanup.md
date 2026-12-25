# Hesap kapatılınca aylık sayaçları silme

Node 22 kullanılır. Bu ayrı yapılandırma normal Firestore kural dağıtımına eklenmez. Apple uygulaması istemciden kullanım haklarını sıfırlayamaz. Auth tekil kullanıcı silme olayı geldiğinde işlev sadece aynı kullanıcıya ait usage belgelerini 400 kayıtlık gruplarda siler. Tekrar çalışması güvenlidir. Firebase toplu deleteUsers çağrısı olay üretmez. Kurulumdan önceki silinmiş hesaplar için geriye dönük temizlik yapılmaz.

## Yalıtılmış test

firebase klasöründe çalıştırılır.

    npm ci --prefix functions --ignore-scripts
    firebase emulators:exec --config cleanup-config.json --project demo-neyesem-qa --only auth,firestore,functions "node functions/cleanup-test.cjs"

Test, emülatör adresi veya proje kimliği uyuşmazsa işlem yapmadan durur.

## Canlıya geçiş

Hesaba ve proje planına erişim doğrulandıktan, olası maliyetler ve veri işleme konumu değerlendirildikten sonra yalnızca eraseDeletedAccountUsage işlevi hedeflenir. İşlev varsayılan us-central1 bölgesiyle emülatörde sınandı. Uygun bölgeyi proje konumuna ve hizmet desteğine göre doğrula. Dağıtımdan sonra kullanıcı verisi içermeyen ayrı bir deneme hesabını silerek üretim olayını doğrula. App Review hesabını bu testte kullanma. Kayıtları hata, tekrar deneme ve işlem süresi bakımından kontrol et. Hatalı dağıtımda önceki işlev sürümüne geri dön. Silinen kayıtlar geri alınamaz.
