# Ortak Flutter yayını

Arayüz geliştirmesi `apps/flutter` altında yapılır. React `packages/web`
yalnızca eski referanstır; yeni ekran geliştirmesi orada yapılmaz.

`Publish Flutter Web and Windows` workflow'u main dalındaki aynı commit'ten
iki platformu derler ve test eder. İki iş de başarılı olmadan yayın işi çalışmaz.
Build başarısı dağıtım başarısı değildir. Dış SSH/22 host kimliği ve kısıtlı
anahtarla kimlik doğrulama doğrulandı. GitHub secret kurulumu henüz gereklidir.

## Bir defalık bağlantı

1. Bu sunucu için internetten erişilen SSH host/port belirlenir. Cloudflare'ın
   normal HTTP proxy'si veya LAN adresi GitHub koşucusuna SSH erişimi sağlamaz.
2. Yalnızca yayın için ayrı Ed25519 SSH anahtarı oluşturulur. Public key,
   `authorized_keys` içinde aşağıdaki kısıtlarla eklenir:

   ```text
   restrict,command="/usr/bin/python3 /home/qubezone/QubeCord/next/scripts/receive-flutter-release.py" ssh-ed25519 PUBLIC_KEY
   ```

3. GitHub deposunda `preview-release` environment'ına mümkünse kullanıcı yayın
   onayı eklenir. Hesap planının environment korumalarını desteklemesi gerekir.
4. Tek Repository Actions Secret: `QUBECORD_DEPLOY_CONFIG`. İçeriği bu hostta
   `/home/qubezone/.local/share/qubecord-deploy/github-deploy-config.json`
   dosyasındadır (0600, Git dışında). Bu JSON private SSH key içerir;
   sohbete/kaynak koduna yazılmaz. GitHub secret alanına güvenli biçimde aktarılır.
   Manifest imza anahtarı GitHub'a verilmez, sunucuda kalır.


## Her yayın

`pubspec.yaml` içindeki build numarası artırılır. PR kontrolünden sonra main'e
alınır. **Actions → Publish Flutter Web and Windows → Run workflow** seçilir.
Bu bilinçli yayın adımı her deneme commit'ini kullanıcılara dağıtmayı önler.

Alıcı ZIP yol/bağlantı/boyut sınırlarını, Windows SHA256'sını ve iki platformun
sürüm eşleşmesini doğrular. Yalnızca kendi yerel betiklerini çalıştırır.
Installer değişmez dosya adıyla yayınlanır; web ayrı release klasöründe etkinleşir;
Ed25519 imzalı `latest.json` en son değiştirilir. Önceki web klasörleri korunur.
Veritabanı ve backend kodu bu akışta dağıtılmaz.

Alıcıya dış SSH bağlantısı doğrulandı; boş arşiv ve kabuk komutu reddi kontrol
edildi. Günlük manifest yenileme timer’ı kuruldu; henüz yayın yoksa işlem yapmaz.
Gerçek paket yayını ve Windows N→N+1 cihaz kabulü henüz tamamlanmadı. Yayın kurulumu bunlar doğrulanmadan bitmiş sayılmaz.

Web sürümü sayfa yenilenince alınır. Windows kurulum sürümü imzalı paketi indirir
ve görüşme yokken kullanıcı yeniden başlatmasıyla kurar. Android/iOS/macOS/Linux
için paketleme, imza ve dağıtım hatları ayrıca gereklidir.

Ana nginx uç noktası `Cache-Control: no-cache, must-revalidate` ile yeniden doğrulama ister.
İlk gerçek manifest yayınından sonra JSON içerik türü ve indirmenin hash/imzası ayrıca kontrol edilir.
