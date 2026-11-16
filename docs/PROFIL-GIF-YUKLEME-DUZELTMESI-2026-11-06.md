# Profil ve grup görselleri yükleme düzeltmesi — 6 Kasım 2026

## Sorun ve davranış

Flutter hareketli GIF'i koruyor ve banner için 10 MiB girdi kabul ediyordu.
Çalışan API ise GIF'i kabul etmiyor, bütün görselleri 1.500.000 data-URL
karakteriyle sınırlıyordu. Ayrıca 11 MiB proxy sınırı, base64 ile yaklaşık
14 MiB olan bir banner isteğini engelliyordu. İstemci, GIF içeren her genel
400 yanıtını sunucunun GIF desteklemediği şeklinde yorumluyordu.

- Kişisel avatar/grup ikonu ve banner API'leri PNG/JPEG/WebP/GIF kabul eder.
- Avatar/ikon için 1.100.000 bayt normalize çıktı; banner için 10.485.760 bayt
  sınırı uygulanır. Flutter avatar girdisi en fazla 1 MiB'dir.
- GIF canvas sınırı avatar/ikon için 1024, banner için 1200 pikseldir.
  GIF blok yapısı, kare sınırları ve kapanışı doğrulanır; animasyon yeniden
  kodlanmaz. Bu kontrol LZW piksel akışının tam çözümü değildir.
- MIME ile dosya imzası ve base64 kodlaması eşleşmelidir.
- API gövde sınırı iki görselin birlikte gönderimini ve base64 genişlemesini
  kapsar. Proxy sınırı 16 MiB; diğer API uçlarının mevcut sınırları korunur.
- Boyut/format hataları belirli API hata kodlarıyla döner. İstemci artık genel
  bir doğrulama hatasını GIF desteğinin yokluğu olarak yorumlamaz.
- İstemci düzeltmesi için build numarası 0.1.1+33 olarak artırıldı.

## Sunucu kaynakları ve uygulama

Bu deponun `packages/` ağacı mevcut `.gitignore` ile host üzerinde tutuluyor.
Sunucu değişikliğinin tekrar uygulanabilen kaydı
[`scripts/api/profile-image-upload.patch`](../scripts/api/profile-image-upload.patch)
dosyasındadır. API kaynağına sahip aktif kökte:

```bash
git apply --check /path/to/scripts/api/profile-image-upload.patch
git apply /path/to/scripts/api/profile-image-upload.patch
```

Yama uygulanmışsa `git apply --reverse --check <patch>` başarılı olur; tekrar
uygulamayın. Yama çakışırsa mevcut API değişikliklerini inceleyin. Proxy
şablonundaki 16 MiB sınırı çalışan yapılandırmaya da uygulanmalıdır.

## Doğrulama

- Eski API üzerinde regresyon testi: küçük GIF avatarı HTTP 400
  `invalid_request` ile reddediliyor.
- Düzeltilmiş API üzerinde yalıtılmış PostgreSQL şeması ve sentetik hesaplarla:
  hareketli avatar, 10 MiB GIF banner, iki alanın birlikte byte sınırında
  gönderilmesi, değişmeden saklanması, grup sahibi yetkisi, PNG/JPEG/WebP,
  silme, bozuk/kesik/yanlış MIME, geçersiz canvas/kare ve byte limitleri başarılı.
- Gerçek genel HTTPS adresinden çalışan proxy/API'ye sentetik hesapla GIF
  avatar + 10 MiB banner gönderimi HTTP 200; dönen veri birebir aynı.
  Sentetik hesap, oturum ve olay kayıtları test sonunda silindi.
- Flutter: 224 test başarılı; `flutter analyze --no-pub` sorun yok.
- Release web derlemesi ve Wasm ön kontrolü başarılı.

API regresyon testini API kaynaklarının bulunduğu host üzerinde çalıştırın:

```bash
BERILYON_API_ROOT=/path/to/active/root \
  /path/to/node --env-file=/path/to/active/root/.env \
  --import /path/to/active/root/packages/api/node_modules/tsx/dist/loader.mjs \
  scripts/check-profile-image-api.mts
```

Sunucu ve proxy düzeltmesi çalışan servise uygulandı; hazır sağlık denetimi
başarılı. Web build 33 etkinleştirildi; genel HTTPS `version.json` yanıtında
build 33 doğrulandı. Mevcut Windows build 32 bu API düzeltmesinden yeniden kurulmadan
yararlanabilir. Windows build 33 kurulumu/gerçek cihaz kabulü bu testlere dahil
değildir.
