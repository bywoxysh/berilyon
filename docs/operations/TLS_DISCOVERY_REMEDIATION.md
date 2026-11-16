# IP HTTPS/discovery uygulama planı — 15 Kasım 2026

TECH-003 için kaynak hazırlığı tamamlandı; canlı TLS kurulumu **uygulanmadı**.
Bu belge canlı servis değiştirme veya eski sertifika işlerini kapatma onayı değildir.

## Hazırlanan değişiklik

[install-ip-discovery.sh](../../scripts/install-ip-discovery.sh) artık eski
sertifika timer/service dosyalarını, certbot kurulumunu ve sertifika dizinini
kendiliğinden kaldırmaz veya devre dışı bırakmaz. Aday nginx test/reload, yerel
TLS kontrolü ve yeni timer kurulumu hataları önceki nginx dosyalarına geri döner.
Yeni yenileme timer'ı yerel doğrulamalı HTTPS kontrolünden sonra etkinleştirilir.

[test-ip-discovery-install.py](../../scripts/test-ip-discovery-install.py),
root yollarını geçici sandbox'a taşıyıp certbot/nginx/curl/systemctl komutlarını
mock eder. Aday config mevcutken ve henüz yokken nginx, reload, TLS ve timer
hatalarından geri dönüş; başarılı kurulumda eski renewal'ın korunması test edildi.
Gerçek nginx, systemd veya ACME sunucusu çalıştırılmaz.

Başarısız kurulum yeni alınan sertifika, araç veya yeni unit dosyalarını diskte
bırakabilir. Bu betik tüm host değişikliklerini kapsayan bir transaction değildir;
eski nginx/yenileme işleri korunur, aday kalıntıları operatör incelemesine kalır.

## Ayrı operasyon kabulü

1. Çalıştırılacak commit'i ve sunucunun dış IP/NAT/80–443 erişimini doğrula.
   Nginx dosyaları, default site, unit'ler ve sertifika yollarının özel yedeğini
   al. Yeni sertifikayı ve geçerli eski yenileyiciyi birlikte koru.
2. Betik `/etc`, `/opt`, `/var`, nginx ve systemd üzerinde değişiklik yapar.
   Yalnız ayrı canlı operasyon onayından sonra yetkili operatör uygulasın.
   İstemcide TLS doğrulamasını gevşetme ve `curl -k` kullanma.
3. Kurulum sonrasında yerelden sertifika IP adı ve güven zinciri doğrulanmalı:

   ```bash
   curl --fail --silent --show-error \
     --resolve 78.186.241.146:443:127.0.0.1 \
     https://78.186.241.146/berilyon-client/next/service.json
   ```

   Yanıt schemaVersion=1 ve onaylı HTTPS appUrl içermeli; yalnız HTTP 200 yeterli
   değildir. Bu komut bir kurulum veya yeniden başlatma yapmaz.
4. Aynı URL'yi dış ağdan ve temiz Windows istemcisinden doğrula. Web giriş,
   API/WS reconnect ve güncelleme feed'inin imza/origin kontrollerini ayrıca test et.
   Yerel health veya loopback TLS sonucu WAN kabulü sayılmaz.
5. `berilyon-ip-cert-renew.timer` etkinliğini ve sertifika yenileme denemesini
   doğrula. Yenileme komutu log/sertifika dosyalarına yazabileceği için bu da
   operatör işidir. Kısa ömürlü sertifikanın izleme ve yenileme alarmını tanımla.
6. Eski yenileme işlerini ancak dış ağ/Windows/yenileme kabulünden sonra ayrıca
   onaylanan emeklilik işlemiyle kaldır. Aynı isimde yeni sertifika alındı diye
   eski yolları otomatik silme. Geri dönüşte yedek nginx/default site'ı doğrula,
   çalışan eski sertifika ve timer'ı koru.

Bu çalışmada gerçek kurulum, sudo, canlı reload, timer değişikliği, sertifika
başvurusu veya dış ağ kabulü yapılmadı. Mevcut IP sertifika uyuşmazlığı bu
nedenle kapanmış sayılmaz.
