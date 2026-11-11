# Berilyon ad geçişi — 11 Kasım 2026

Kullanıcının seçtiği kesin yazım **Berilyon**. Önceki alternatif yazım da kaldırıldı.

## Uygulanan kapsam

- Arayüz, giriş logosunun metni, splash, pencere/tepsi, bildirimler ve erişilebilir adlar.
- Flutter paket/import adları, API servis sınıfı, tema, platform kanalları ve varlık yolları.
- Windows EXE, CMake hedefleri, kurulum/portable paketleri, kısayollar ve imzalı güncelleme yolları.
- Android/iOS/macOS/Linux kimlikleri ve görünür uygulama adları.
- Rust crate/binary, ortam değişkenleri, sağlık yanıtı ve HTTP başlığı.
- PostgreSQL rol/veritabanı, tablolar, indeksler, sequence'ler, constraint'ler, trigger ve fonksiyonlar.
- Valkey anahtar/kanal önekleri, LiveKit oda öneki, oturum çerezi ve cihaz ayar anahtarları.
- Çalışan kullanıcı servisleri, kaynak/runtime kökü, public discovery dizini ve yayın betikleri.

Kanonik kök `/home/qubezone/Berilyon`; sürüm `0.1.1+47`.

## Veri güvenliği

Canlı geçişten önce özel PostgreSQL dump alındı. Hesaplar, parola hash'leri,
mesajlar, sohbetler ve dosya baytlarının envanteri geçişten sonra aynı çıktı.
Veritabanı rolü/veritabanı yeniden adlandırıldı; hesaplar yeniden oluşturulmadı.
Şema geçişi transaction içinde ve tekrar çalıştırılabilir.

Uyumluluk için eski adın açıkça gerektiği yerler: `core/migration`,
`000_legacy_brand.sql`, migration fixture/test ve Windows `legacy-install.iss`.
Bunları silmek eski verinin güvenli geçişini bozar. Yeni kayıtlar eski adları kullanmaz.
Üçüncü taraf lisansları ve derlenmiş RNNoise WASM içeriği marka metni olarak değiştirilmedi.

## Windows geçişi

Kurulum GUID'si aynı ürünün yükseltilebilmesi için sabit; görünen ad, exe ve
yeni kurulum klasörü Berilyon. Önceki program kapatılır ve eski kısayollar temizlenir.
Bilinen tercih ve DPAPI ile şifrelenmiş oturum dosyaları yalnız yeni dosya yoksa
kopyalanır. Dosya bağlantıları/çalıştırılabilirler kopyalanmaz; yeni tercihler ezilmez.
Yerel ayar ve oturum anahtarları ilk okuma sırasında yeni öneke taşınır.

## Dış adımlar

IP HTTPS için root nginx kurulumu gerekir. GitHub depo adının dış servis üzerinde
`berilyon` yapılması mevcut GitHub araçlarının desteklemediği bir yönetim işlemidir;
bu değişiklik henüz yapılmadı. Yayın workflow'unun kullandığı Actions secret adı da
`BERILYON_DEPLOY_CONFIG` olarak hazırlanmıştır; GitHub üzerinde önceki deploy
ayarının aynı değeriyle bu yeni secret'ın oluşturulması gerekir. Bu dış işlem
tamamlanana kadar workflow eski secret'a açık bir uyumluluk fallback'i içerir;
mevcut yayın hattı yalnız ad değişti diye kesilmez. Kaynak içindeki yeni depo bağlantıları bu ada hazırdır.
Eski commitler, imzalı eski paketler ve tarihsel yedekler yeniden yazılmaz.
