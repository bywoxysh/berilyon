# QubeCord 0.1.1+32 — sürüm notları

Yayın tarihi: **6 Kasım 2026**. Kanal: **Preview**. Platformlar: Web ve Windows x64.

Bu notlar, build 31 ve build 32 ile yayımlanan değişiklikleri birlikte özetler.

## İndir

[Windows x64 kurulum dosyası — QubeCord 0.1.1+32](https://qubezone.com/qubecord-client/flutter-updates/preview/windows-x64/QubeCord-Flutter-Preview-0.1.1.32-win-x64-Setup.exe)

- Dosya boyutu: 25.845.889 bayt.
- SHA-256: `4783c4732c1cd95dca218deeee0c94c4ae36af15a28522a49bff014045f3282e`.

## Görüşme kontrolleri düzeltildi — build 31

- Mikrofon, kamera veya ekran paylaşımında başarısız bir işlemin ardından başarılı denemede eski hata mesajının kalması giderildi.
- Yakalama izni veya medya işlemi beklenirken görüşmeden çıkılması durumunda işlem kilidinin yeni görüşmeye taşınması engellendi.
- Önceki görüşmeden geç gelen işlem sonuçlarının yeni görüşmenin hata ve kilit durumunu değiştirmesi engellendi.
- Web ekran paylaşımında ses isteme etkinleştirildi. Ses aktarımı tarayıcının, seçilen kaynağın ve kullanıcının verdiği iznin desteğine bağlıdır. Bu değişiklik yerel Windows sistem sesi paylaşımını etkinleştirmez.

Kaynak: [cc7a202](https://github.com/bywoxysh/qubecord/commit/cc7a20210f65438109730103f9d0be2892971911).

## Çevrimiçi durum yoklaması iyileştirildi — build 32

- Çevrimiçi kullanıcı listesi değişmediğinde gereksiz arayüz güncellemeleri kaldırıldı.
- Önceki periyodik istek tamamlanmadan yeni periyodik isteğin başlaması engellendi.
- İstek hata verdiğinde işlem kilidinin bırakılması sağlandı.
- Aynı kullanıcıların farklı sırada dönmesi içerik değişikliği sayılmıyor.

Bu değişiklikler için CPU, RAM veya oyun FPS kazanımı henüz ölçülmedi.

Kaynak: [ec414ca](https://github.com/bywoxysh/qubecord/commit/ec414caa368c66d206266ac763072fdd8063c556).

## Doğrulama ve yayın

- Build 31 doğrulama kaydı: 221 Flutter testi başarılı; Flutter analizi ve release web derlemesi başarılı. İki yeni görüşme regresyon testi dahil.
- Build 32 doğrulama kaydı: 224 Flutter testi başarılı; Flutter analizi başarılı. Üç yeni presence yoklama testi dahil.
- Her iki build için GitHub Actions üzerindeki Web, Windows EXE ve yayın akışları başarıyla tamamlandı.
- Build 31 için canlı web sürümü, imzalı güncelleme manifesti ve Windows paketinin boyut/SHA-256 kontrolleri ayrıca belgelendi.
- Gerçek Windows cihazında kurulum, ses/video aktarımı ve uzun görüşme kabul testleri bu otomatik kontrollerin kapsamında değildir.

Yayın kayıtları: [Build 31](https://github.com/bywoxysh/qubecord/actions/runs/42137251040), [Build 32](https://github.com/bywoxysh/qubecord/actions/runs/42139334267).

## Bu sürüme dahil olmayan çalışmalar

Windows donanım ivmesi aç/kapat ayarı ve özel WARP motoru ayrı `work/windows-graphics-control` dalında geliştirilmektedir; **bu kurulum dosyasına dahil değildir**. Gerçek cihazda GPU/CPU kullanımı ve medya uyumluluğu kabulü beklemektedir.

Engelleme, çevrimiçi görünürlük tercihleri, mobil push bildirimleri, kişisel sohbet klasörleri, gelişmiş arama ve çoklu hesap geçişi ürün planında yer alır; bu sürümde uygulanmış özellikler değildir.

Ayrıntılar: [Platform denetimi](PLATFORM-HATA-DENETIMI-2026-11-06.md), [ürün geliştirme planı](URUN-IYILESTIRME-PLANI-2026-11-06.md).
