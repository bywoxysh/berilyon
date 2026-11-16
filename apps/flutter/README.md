# Berilyon Flutter önizlemesi

Flutter widget'larıyla bağımsız istemci; mevcut v1 API ile konuşur. Durum ve açık
kabul işleri: [F0 sonuçları](../../docs/FLUTTER-F0-SONUCLARI.md).
Güncel kullanıcı akışı: [M1 sonuçları](../../docs/FLUTTER-M1-SONUCLARI.md).
Electron masaüstü projesi kullanıcı kararıyla kaldırıldı; bu önizleme Flutter
istemcisidir. React web arayüzü API uyumluluğu için referans olarak korunur.

Windows installer/portable üretme betiği ve henüz tamamlanmamış native kabul
işleri: [Windows kurulum durumu](../../docs/FLUTTER-WINDOWS-KURULUM.md).
Hazır Flutter Windows `.exe` dosyası henüz bulunmuyor.

## Çalıştırma

SDK: `.flutter-version` içindeki Flutter **3.44.7**, Dart **3.12.2**.
Bağımlılık sürümleri `pubspec.lock` ile sabittir. Depo kökünden:

```bash
bash scripts/flutter.sh pub get
bash scripts/flutter.sh analyze
bash scripts/flutter.sh test
node scripts/check-flutter-architecture.mjs
```

Betik önce `FLUTTER_BIN`, sonra PATH ve kullanıcıya ait SDK dizinlerini arar.
Bu hostta sabitlenen SDK `/home/qubezone/araclar/development/flutter/bin/flutter`
altındadır; `.fvmrc` ve `.flutter-version` aynı sürümü belirtir. SDK kaynak
deposuna dahil edilmez; `flutter upgrade` bu akışın parçası değildir.

Native istemci varsayılan olarak QubeZone üzerindeki HTTPS servis keşif belgesini
okur. Geliştirici için servis adresi derleme zamanında verilebilir:

```bash
bash scripts/flutter.sh run -d linux --dart-define=BERILYON_API_ORIGIN=https://qubezone.com
```

Web aynı origin üzerindeki `/v1` HTTP/WS rotalarını bekler. Tek başına statik
Flutter dosyası sunmak API sağlamaz; farklı bir porttaki API için sunucu tarafında
aynı origin proxy gerekir. CORS ve Origin denetimlerini kapatmayın.

## Sentetik verilerle izole önizleme

Kalıcı yerel F0 ortamı, ayrı API/cache/LiveKit ve sentetik hesaplarla çalışır:

```bash
node scripts/flutter-f0.mjs start
bash scripts/flutter.sh build web --release --no-web-resources-cdn --dart-define=BERILYON_ALLOW_LOCAL=true
```

Önizleme `http://127.0.0.1:5196`; aynı proxy'de `/reference/` mevcut React
istemcisini açar. Uzak IDE'de 5196 portunu **özel** yönlendir. Hesaplar ve medya
sırları Git dışında `.runtime/flutter-f0/private.json` içindedir; parolalar
terminale basılmaz. `node scripts/flutter-f0.mjs stop` yalnızca F0 servislerini
durdurur; şemayı silmez. Aynı hostname altındaki farklı portlar çerezleri ayırmaz;
beta ve F0 için ayrı tarayıcı profili kullan.

Uzak sunucuda `127.0.0.1` sunucunun kendisini belirtir. Bilgisayarındaki
tarayıcıda `ERR_CONNECTION_REFUSED` görülürken sunucudaki istek başarılıysa
IDE'nin **Ports / Bağlantı Noktaları → Forward a Port / Port Yönlendir**
bölümüne `5196` ekle ve satırdaki **Open in Browser / Tarayıcıda Aç** seçeneğini
kullan. Yerel port doluysa IDE farklı bir port seçebilir; satırdaki yerel
adresi aç. VS Code uzak terminalinde `code --openExternal http://127.0.0.1:5196/`
komutu da IDE üzerinden açma isteği gönderir. Servisi yeniden başlatmak port
yönlendirmesinin yerine geçmez.

Daha kapsamlı iki Flutter istemcisi testi, her koşumda ayrı geçici şema/API/proxy
oluşturur. Yalnızca F0 Valkey 16389 ve LiveKit 7985'i paylaşır. Çalışan beta
`.env` dosyası kopyalanmadan PostgreSQL bağlantısını okumak için kullanılır;
betadaki hesaplar/sohbetler sorgulanmaz. F0 servisleri önce başlatılmalıdır.

```bash
# Node 24, tsx ve Playwright/Chromium gerekir.
node --env-file=.env --import ./packages/api/node_modules/tsx/dist/loader.mjs scripts/check-flutter.mts
# Tarayıcı sürücüsünün ekran paylaşımını da denemesi için BERILYON_TEST_SCREEN=1.
# PLAYWRIGHT_MODULE ve CHROMIUM_PATH ile mevcut kurulum yolları verilebilir.
```

Bu hostta Node24: `/home/qubezone/Berilyon/next/.runtime/bin/node`.
`--preview` seçeneği ayrıca `http://berilyon-flutter.localhost:5197` sunar.
Sentetik hesaplar `.runtime/flutter-smoke/preview-accounts.private.json` içinde
0600 izinle tutulur. Ayrı `.localhost` adı beta çerezleriyle karışmayı önler.
Bu dosyaları yayımlamayın. Ctrl+C/SIGTERM yalnızca bu ek önizlemenin şemasını
kaldırır; SIGKILL/makine kesintisinde temizlik çalışamaz. Artık `berilyon_flutter_`
şemaları ancak ilgili oturumun sahipliği doğrulanarak kaldırılmalıdır.

Native taşıma ve React uyumluluk testleri:

```bash
cd apps/flutter
dart run bin/f0_transport_probe.dart ../../.runtime/flutter-f0/private.json
cd ../..
node scripts/flutter-f0-browser-test.mjs
```

İkinci komut Playwright için `PLAYWRIGHT_MODULE` ve Chromium için
`PLAYWRIGHT_CHROMIUM` kabul eder. Bu testte ekran kaynağı sentetik canvas'tır;
iki Flutter testindeki tarayıcı sürücüsü ekran yakalamasından ayrı raporlanır.

`BERILYON_ALLOW_LOCAL=true` geliştirme içindir; dağıtım derlemesinde kullanmayın.
HTTPS dağıtım adayı ayrı oluşturulur:

```bash
bash scripts/flutter.sh build web --release --no-web-resources-cdn
```

## Mimari

- `app/`: composition root, oturum kapsamı ve router.
- `features/*/views`: görünüm, controller'lar ve gezinme.
- `features/*/view_models`: ekran durumu ve komutlar; BuildContext/I/O yok.
- `data/repositories`: sunucu snapshot'ları, olay birleştirme, retry ve çağrı ömrü.
- `data/services`: HTTP sözleşmesi, LiveKit adaptörü ve görsel normalleştirme.
- `core/`: servis güven sınırı, transport, origin bazlı güvenli çerez deposu,
  socket ve platform dosya adaptörleri.
- `ui/core`: tema, avatar ve sadece görüntü çizen video adaptörü.

Kendi avatarın profil editörünü, kişi avatarları profil/bio görünümünü açar.
Sohbet başlığında mesaj arama, yazma alanında Unicode emoji seçici vardır.
Ayarlar ve Özelleştir ayrıdır; tema/hareket azaltma cihazda saklanır.
Bu tercihler parola/oturum deposundan ayrıdır; cihazlar arasında eşitlenmez.

Oturum ve görüşme gezinme boyunca korunur; sayfa ViewModel'inin kapanması medya
odası açıp kapatmaz. Logout başarılı olduğunda çalışma alanı kapsamı kapanır.
Native güvenli depolama başarısız olursa düz dosyaya veya localStorage'a parola/
oturum yazılmaz. Web oturumu tarayıcının HttpOnly çerezinde kalır.

## Platform sınırları

Linux/Windows/macOS/Android/iOS/web runner dosyaları hazırdır. Doğrulanan platform
ile yalnızca runner'ı oluşturulan platform aynı değildir:
[platform matrisi](../../docs/FLUTTER-PLATFORM-DURUMU.md).

Linux'ta Clang, CMake, Ninja, pkg-config, GTK3, libsecret ve PulseAudio geliştirme
paketleri gerekir. Oturum saklamak için çalışan ve açık Secret Service anahtarlığı
gerekir. Yerel derleme ve sanal ilk kare deneyi:

```bash
bash scripts/flutter.sh build linux --release
python3 scripts/check-flutter-linux.py
```

İlk kare betiği ayrıca Xvfb, dbus-run-session, xwininfo ve ekran görüntüsü için
Pillow gerektirir; hesap girmez. `BERILYON_XVFB` ve `BERILYON_LINUX_BUNDLE`
ile özel yollar verilebilir. Paket bağımlılıklarını masaüstü dağıtımına ekleyin; bu sunucudaki özel
araç dizinini uygulamanın zorunlu sistem yolu saymayın.

Android release otomatik debug anahtarıyla imzalanmaz; dağıtım anahtarları ve
mağaza hattı henüz kurulmadı. Apple build/imza/ReplayKit, Android MediaProjection
ve native ekran/pencere seçicileri açık iştir. Bu nedenle native ekran paylaşımı
bu önizlemede kapalıdır. Web ekran paylaşımı tarayıcı seçicisi üzerinden çalışır;
sistem sesi yayınlanmaz. E2EE, kayıt/klip ve tüm temalar henüz özellik
eşdeğerliğine dahil edilmiş uygulamalar değildir. Windows otomatik kontrol/indirme
ve doğrulama adaptörü eklendi; anahtar/feed verilmeden etkinleşmez ve gerçek
Windows kurulum/yükseltme kabulü hâlâ açık.
[Güncelleme uygulaması](../../docs/FLUTTER-GUNCELLEME-UYGULAMASI.md).

Mevcut birinci taraf görseller `packages/web/src/assets/berilyon-logo.png` ve
artık kaldırılmış Electron paketinin kullanıcıya ait `resources/icon.*`
varlıklarından kullanıldı; Flutter içindeki kopyaları korunur. Üçüncü taraf paket
lisansları korunur; uygulamadaki Hakkında ekranı Flutter lisans listesini açar.
