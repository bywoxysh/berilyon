# Discord şikâyetleri üzerinden QubeCord denetimi — 6 Kasım 2026

Kapsam: bu bağımsız Flutter istemcisi (`next`). Discord'a özgü Electron ve
sürücü hataları bu projede aynı şekilde varsayılamaz. Otomatik Flutter testleri
mock medya kullanır; gerçek ekran yakalama, sesin karşı cihaza ulaşması ve GPU
sürücü kararlılığı için kanıt değildir.

## Bulunan ve düzeltilenler

- Paylaşım/kamera/mikrofon kontrolü başarısız olduktan sonra başarılı deneme
  eski hata mesajını temizlemiyordu. Yeni işlem eski hatayı temizler.
- Yakalama izni veya SDK işlemi beklerken görüşmeden çıkılması `_toggleBusy`
  kilidini yeni görüşmeye taşıyabiliyordu. Kapanışta kilit sıfırlanır; eski
  işlemin sonucu yeni görüşmenin hata veya kilit durumunu değiştiremez.
- Web ekran paylaşımı `captureScreenAudio: false` ile ses istemiyordu.
  Web'de ses isteği etkinleştirildi. Tarayıcı ve seçilen kaynak ses sağlamayı
  desteklemeli, kullanıcı seçicide izin vermelidir. Gerçek aktarım henüz
  doğrulanmadı. Yerel Windows sistem sesi bu değişiklikte etkinleştirilmedi.

İlk iki durum için `calls_repository_test.dart` içine regresyon testleri
eklendi. Eski kodda hata mesajı temizleme testi başarısız; düzeltilmiş kodda
görüşme testlerinin 11'i de başarılı.

## Platform ve senaryo sınırları

| Senaryo | Bulgular / kalan doğrulama |
| --- | --- |
| Windows AMD/Intel GPU ile oyun açma / yayın çökmesi | Bu Linux ortamında ilgili donanım ve Windows yok. Gerçek paketle oyun, paylaşım ve uzun görüşme testi gerekli. |
| Windows ekran seçimi / iptal / durdurma | Mevcut widget testlerinde kaynak seçimi, iptal, başlatma, durdurma ve eski görüşme seçimini reddetme kontrol ediliyor. Gerçek yakalama doğrulanmadı. |
| Web paylaşım sesi | Kodun sesi engellemesi giderildi. Destekleyen masaüstü tarayıcıda sesli sekme seçip ikinci istemcide ses/video alımı ve durdurma denenmeli. |
| Yerel Linux/macOS ekran paylaşımı | Mevcut ürün uygulamasında açıkça destek dışı; kaynak servisi yalnızca Windows'u etkinleştiriyor. Bu platformlarda paylaşım testinin başarılı olduğu iddia edilemez. |
| Android/iOS arka plan bildirimleri | Projede push veya işletim sistemi bildirim servisi yok; uygulama içi bildirim sesi var. Uygulama kapalıyken çağrı/mesaj bildirimi bir eksik özellik; testle varlığı doğrulanmış bir özellik değil. |
| Android büyük fotoğraf yükleme | Profil resminde byte/piksel sınırları ve yeniden boyutlandırma var; otomatik görsel testleri cihazda çoklu dosya performansı ölçmez. Gerçek Android cihaz testi gerekli. |
| iOS yeniden başlatma / gezinme | Gerçek iOS cihazı yok. Açılışta tasarlanmış beş saniyelik splash mevcut; Discord'un iki dakikalık hatasının varlığı/yokluğu bundan çıkarılamaz. |
| Ses aygıtı seçimi / filtreler | Mevcut testler izin reddi, aygıt değişimi, sistem varsayılanı, filtre ve hata sonrası toparlanmayı kapsıyor. Fiziksel kulaklık/Bluetooth geçişi doğrulanmadı. |
| Görüşme sırasında güncelleme | Mevcut testler aktif görüşme ve medya kapanışı bitene kadar güncelleme kilidini kontrol ediyor. |

Bu değişiklikler 6 Kasım 2026 tarihinde preview kanalına yayımlandı.
Kaynak commit: `cc7a20210f65438109730103f9d0be2892971911`.

## Son doğrulama

- `flutter test`: 221 test başarılı (219 mevcut + 2 regresyon).
- `flutter analyze`: sorun yok.
- `flutter build web --release`: başarılı; Wasm ön kontrolü de başarılı.
- `python3 scripts/test-voice-filter-native.py`: 16/32/48 kHz sentetik gürültü
  ve DSP regresyon kontrolleri başarılı.
- `NODE_PATH=/home/qubezone/.npm/_npx/e41f203b7505f1fb/node_modules node scripts/test-voice-filter-web.cjs`:
  kurulu Playwright/Chromium ile başarılı; sentetik gürültü bastırma,
  filtre track yaşam döngüsü ve sanal mikrofonla echo geçişleri kontrol edildi.
  Fiziksel mikrofon, gerçek konuşma kalitesi veya ekran paylaşım sesi testi değildir.
- `git diff --check`: başarılı.

Build numarası `0.1.1+31` olarak artırıldı.

## Yayın doğrulaması

[GitHub Actions yayın akışı](https://github.com/bywoxysh/qubecord/actions/runs/42137251040)
web, Windows ve publish işlerini başarıyla tamamladı. Canlı web `version.json`
yanıtında build `31` doğrulandı. Genel HTTPS güncelleme kanalındaki manifestin
Ed25519 imzası, indirilen Windows paketinin boyutu (25.844.682 bayt) ve SHA-256
özeti doğrulandı. Yerel yayın kaydı aynı kaynak commit'ini gösteriyor.
Gerçek Windows cihazında kurulum/güncelleme kabul testi bu doğrulamanın kapsamında değildir.
