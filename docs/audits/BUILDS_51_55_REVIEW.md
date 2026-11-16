# Berilyon +51–+55 incelemesi ve yerel düzeltmeler

Tarih: 16 Kasım 2026. İncelenen kaynak: PR #22,
`fix/user-feedback-remediation`, `e72a7a7b8ef70cbc98b9d6e83b901aa95e82363b`.
Karşılaştırılan test paketi: +50,
`dc99fb9370edda6c71a07194b2ccb83fb97ef592`.
Yerel düzeltme dalı: `fix/review-builds-51-55`; istemci adayı `0.1.1+56`.

## GitHub'da doğrulanan durum

“51–55” PR numarası değildir; istemci build numaralarıdır. Son açık PR
[#22](https://github.com/bywoxysh/berilyon/pull/22), +51–+55 geliştirmelerini
aynı dalda toplar. PR'da inceleme veya satır yorumu yoktu.

+55 için Flutter Web ve Windows EXE işleri başarılıydı; Rust API işi
[43785056830](https://github.com/bywoxysh/berilyon/actions/runs/43785056830)
Format adımında başarısızdı; Clippy, test ve release adımları atlanmıştı.
Windows paketinin çıkması API kontrollerinin geçtiği anlamına gelmiyordu.

+50 ve +55'in ortak tabanı `9ecb194` idi. +55, +50 test dalının devamı değildi.
Bu nedenle iki sürüm arasında yalnız beş küçük değişiklik bulunduğu varsayımı
hatalıydı. Yerel uzlaştırma +50'nin kaynak ve regresyonlarını +55'in son
çalışmalarıyla birlikte taşır; yüksek dosya sayısının ana nedeni budur.

## Bulgular ve yapılan düzeltmeler

| Konu | İnceleme bulgusu | Yerel sonuç / kanıt |
| --- | --- | --- |
| +50 davranışlarının kaybı | Yanıt/@etiket, Markdown/Enter/Shift, odak ipucu, grup içinden davetle katılma, aramada kabul bekleme ve çeşitli API düzeltmeleri +55 tabanında yoktu | +50 kaynak ve testleri uzlaştırıldı. +55 tema, route alias, kalite seçenekleri ve engelleme geliştirmeleri korundu |
| Engeli izinsiz kaldırma | Arkadaşlık isteği veya accept/remove uçları başkasının engelini etkisizleştirebiliyordu | Her kullanıcıya ait ayrı `berilyon_blocks` kaydı, çift bazlı transaction kilidi, sahiplik kontrolü; karşılıklı engeller bağımsız |
| Engellenen kişiden iletişim | DM oluşturma/gönderme ve çağrı uçları engeli uygulamıyordu | Eski/yeni DM, mesaj düzenleme, dosya yükleme, arkadaşlık isteği/kabulü, çağrı oluşturma/kabul ve medya token'ında kontrol; açık DM çağrısı aynı transaction'da biter ve medya temizliği kuyruğa alınır |
| Presence mahremiyeti | Eski DM üyeliği engellenen kişinin presence bilgisini görünür tutuyordu | Presence projeksiyonu iki yöndeki engelleri filtreler |
| Engeli kaldırma arayüzü | UI'da engel koyma vardı; sahip olunan engelleri kaldırma yolu yoktu | Arkadaşlar → Engellenenler; yalnız kendi engellerin listelenir. Aramada engelli kişiye Ekle/Kabul et pasif |
| Migration 005 çakışması | +50'de 005 retry/media/profile şeması, +55'te 005 yalnız relationship state değişikliğiydi | Ledger yanında gerçek receipt tablosu kontrol edilir; +50 şeması gerekiyorsa tamamlanır. Engelleme 007'ye taşındı. +50 ve +55 geçmişlerinden iki kez upgrade ve veri korunumu test edildi |
| Mikrofon testinde sahte başarı | Capture/peer hataları yutuluyor, aygıt yokken 0↔0,35 sahte seviye üretiliyordu | Başarısızlık görünür, test kapanır; ölçüm yalnız gerçek outbound/source stats'tan gelir. İstatistik yokken seviye sıfırdır |
| Mikrofon testi yaşam döngüsü | Geç capture sonucu, dispose sonrası bildirim, çakışan restart ve SDP'den önce ICE adayı riski | I/O servis katmanına taşındı; oturum nesli, geç sonuç temizliği, aday kuyruğu ve idempotent kaynak kapatma; web ses renderer'ı ve filtre readiness kontrolü |
| Görüşmeyle yarışan mikrofon testi | Test ikinci capture açabiliyor ve ses çıkışını değiştirebiliyordu | Çağrı koruması varken yeni test açılmaz; çağrı medya hazırlığı mevcut testi kapatmayı bekler |
| Aygıt kimliği eşleme | Kısmi/boş/çok anlamlı endpoint eşleşmesi yanlış mikrofonu seçebiliyordu | Büyük/küçük harf toleransı korunur; kısmi eşleşme tek ve boş olmayan aday ister; bilinen default alias yedeği kullanılır |
| Açık tema | Arkadaş listesi/arama alanlarında beyaz metinler kalmıştı | Metin/ikincil metin/kenar renkleri BerilyonStyle'dan alınır; açık temalı UI regresyonu eklendi |
| Emoji görünürlüğü/kapsamı | +51/+52 statik paleti tam katalog değildi; +50 COLRv1 fontunun Windows görünürlüğü kullanıcıda başarısızdı | Tam çevrimdışı 3.972 öğe geri getirildi; aynı upstream'in WindowsCompatible CBDT/CBLC dosyası seçildi. Gerçek fontla örnek piksel ve bütün katalog için glyph/bitmap kontrolleri geçer; Windows cihaz kabulü bekler |
| Native DSP kapısı | +55 paketleme betiği native test hatasını uyarıya dönüştüren eski sürüme dayanıyordu | Zorunlu test kapısı ve onun beş hata/başarı senaryosu geri getirildi |
| Windows PR yayını | PR işi write token alıyor, kontrolsüz test release oluşturuyor; başlık aksine indirme doğrulaması yoktu | PR doğrulaması ayrı read-only iş; güvenilen push/manual işi draft yükler, yeniden indirir, SHA-256/boyut doğrular, sonra prerelease açar. Özellik dalı testleri otomatik updater içermez |
| Rust CI | Format hatası sonraki API kontrollerini engelliyordu | rustfmt/clippy ve izole API testleri geçer |
| PR şablonu | Yükleyici adı ve her merge'in mutlaka tüm sistemi yayınladığı açıklaması yanıltıcıydı | Gerçek paket adı, path filtreleri ve ayrı API/migration dağıtımı açıklandı |

## Doğrulama

Bu sonuçlar **yerel uzlaştırılmış kaynak** içindir; GitHub'ın eski kırmızı
kontrolünü uzaktan yeşile çevirdiğimiz anlamına gelmez.

- Flutter 3.44.7 / Dart 3.12.2; kilitli bağımlılık kurulumu başarılı.
- `flutter analyze --no-pub`: sorun yok.
- Tam Flutter paketi: **381 test başarılı**.
- Rust: **4 unit + 17 API + 2 migration/branding = 23 test başarılı**;
  `cargo +1.99.1 fmt --check` ve `clippy --locked --all-targets -- -D warnings`
  ve `cargo build --locked --release` başarılı. API testleri için yalnız `/tmp` altında yeni portlarda geçici
  PostgreSQL/Valkey kullanıldı; üretim `.env` dosyası okunmadı.
- Flutter release web derlemesi ve Wasm ön kontrolü başarılı.
- Native DSP: 16/32/48 kHz sentetik gürültü testleri başarılı
  (yaklaşık 50,59 / 70,63 / 63,68 dB azaltma). Fiziksel mikrofon testi değildir.
- PowerShell native kapı testindeki beş senaryo, workflow'daki dokuz PowerShell
  adımının sözdizimi ve bütün workflow'ların actionlint kontrolü başarılı.
- Yayın alıcısının 12 ve IP discovery yükleyicisinin 3 izole testi başarılı;
  bu testlerdeki “Published” çıktıları geçici fixture dosyalarına aittir.
- Emoji üretim girdileri/çıktıları SHA-256 ile eşleşir; 3.972 dizinin her biri
  tek, sıfır olmayan ve bitmap'i bulunan glyph oluşturur. Gerçek fontu yükleyen
  piksel testi, Ahem kullanan eski widget kontrollerinin kaçırdığı boş çizimi arar.
- Kaynak snapshot'ında secret taraması bir mevcut sentetik API fixture değerini
  (`services/api-rust/tests/api.rs`, açıkça synthetic test secret) işaretledi;
  üretim sırrı olarak değerlendirilmedi, genel tarama kuralı gevşetilmedi.

## Dağıtım ve kalan doğrulamalar

1. Yeni kaynak için Windows CI veya EXE bu incelemede oluşturulmadı; push izni
   beklenmeden otomatik yayın yapılmadı. WindowsCompatible fontunun gerçek
   Windows 11 runner/cihazında görünmesi ve iki cihazlı ses/video/loopback
   kabulü gerekir. Yerel piksel/medya fake testleri bunu kanıtlamaz.
2. Yeni istemcinin yanıt/@etiket, engelleme ve çağrı davranışları için eşleşen
   Rust API ve **007 dahil migration'lar** dağıtılmalıdır. Yalnız EXE yüklemek
   sunucuyu yükseltmez. Canlı DB migration'ı veya servis deploy'u yapılmadı.
3. PR #22'nin tabanı `main`, açık PR #21 ise ayrı rename değişikliklerini
   içeriyor. +50/+55 uzlaştırması yeni yerel dalda tutuldu; iki açık PR'ın
   kapsamı ve birleştirme sırası yayından önce birlikte değerlendirilmelidir.
   Mevcut PR/ana dal yeniden yazılmadı, hiçbir GitHub thread/issue kapatılmadı.
4. Grup üyeliği korunur: engelleme doğrudan iletişimi kısıtlar; paylaşılan grup
   geçmişini silmez veya gruptan atmaz. Bu bir moderasyon/sunucudan yasaklama
   özelliği değildir. Medya odasının fiilen kapanması mevcut temizleme worker'ına
   bağlıdır; HTTP/DB testi gerçek LiveKit işitsel kabulü yerine geçmez.
5. Actions artifact kotasına bağımlılık devam eder; doğrulanmış özel prerelease
   test yükleyicisi için alternatif indirme yoludur. Paketler hâlâ Authenticode
   imzalı değildir; Ed25519 update doğrulaması ayrı mekanizmadır.

## Korunan çalışma alanları

Kanonik `/home/qubezone/Berilyon` hâlâ `fix/user-feedback-remediation` / `e72a7a7`
üzerinde temiz kaldı. Eski remediation, dokümantasyon ve GitHub çalışma ağaçları
ile +49/+50 test dalları değiştirilmedi. PR #21 ve #22, `main`, canlı servisler,
yayın kanalının dosyaları ve kullanıcı verileri bu çalışmada değiştirilmedi.
İnceleme sonunda altı `berilyon-next-*` servisi aktifti. Geçici test hizmetleri
ayrı süreçlerdir; doğrulamadan sonra yalnız bunlar kapatılır.

## Yetkili PR/EXE yayını takibi

Kullanıcının sonraki açık onayıyla düzeltme dalı gönderildi ve
[PR #23](https://github.com/bywoxysh/berilyon/pull/23) açıldı; taban #22'nin
dalıdır. PR #21/#22 veya main birleştirilmedi; canlı API/DB dağıtılmadı.

İlk Windows işi `43790569458` gerçek fontla emoji piksel testini geçti.
Paketleme, screenshot modu açıkken iki sohbet testi paint tamamlanmadan
`RepaintBoundary.toImage` çağırdığı için durdu; o işten EXE yayımlanmadı.
Aynı hata yerelde `BERILYON_CAPTURE_HOME=1` ile iki testte yeniden üretildi.
Ekran görüntüsü yardımcısı kareleri `pumpAndSettle` ile tamamlar; screenshot
modunda modern home dosyasının 23 testi artık başarılıdır. Test atlanmadı,
çizim/emoji doğrulaması veya native DSP kapısı gevşetilmedi. Windows işi bu
küçük test düzeltmesiyle yeniden çalıştırılır; son yayın kanıtı Actions ve
özel test prerelease'idir. Fiziksel Windows 11/iki cihaz kabulü ayrıca gerekir.
