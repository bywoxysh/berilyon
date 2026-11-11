# Geçici Windows IP bağlantısı — 0.1.1+46

`qubezone.com` alan adının süresi dolduğu için Windows açılışındaki adres
keşfi başarısız oluyor. Yeni istemci önce
`https://78.186.241.146/qubecord-client/next/service.json` adresini kullanır;
alan adı ikinci kaynaktır. Her kaynak 6 saniye, en fazla 2048 bayt, HTTPS ve
yönlendirme yasağıyla sınırlandırılır. Çerez veya medya anahtarı gönderilmez.
Dönen API/LiveKit adresleri mevcut izin denetiminden geçmeye devam eder.
Çalışan HTTPS tüneli ve çağrı oturumları değiştirilmez.

İmzalı Windows güncelleme kanalı da aynı IP'yi kullanır. Yalnız bu IP izinli;
genel HTTP/IP veya sertifika kontrolünü kapatma eklenmedi. Ed25519, hash,
boyut, süre, sürüm ve aynı origin indirme kontrolleri korunur.

## Sunucuda kurulum

Sunucunun 80 ve 443 portları dışarıdan erişilebilir olmalı. Tek seferlik:

    sudo bash /home/qubezone/QubeCord/ip-discovery/scripts/install-ip-discovery.sh

Betik root'a ait ayrı Certbot ortamı kurar, IP sertifikası alır, IP'ye özel
nginx vhost ekler ve nginx yapılandırmasını doğruladıktan sonra reload eder.
Mevcut varsayılan site, API, DB ve tünel yapılandırmaları korunur. nginx
kontrolü başarısızsa önceki vhost geri yüklenir. Kısa ömürlü sertifika için
altı saatte bir yenileme kontrolü ve başarılı yenilemede nginx reload vardır.
IP sertifikası ve özel anahtar git'e dahil edilmez.

Bu işlem root gerektirir; kullanıcının sudo parolası yokken otomatik tamamlanamaz.
Kurulumdan sonra HTTPS discovery hem sunucudan hem dış ağdan kontrol edilmeli.

## Windows

`Windows IP recovery` iş akışı özel depoda `recovery-ip-0.1.1-46` ön sürümünü
üretir. Eski EXE'nin başlangıç adresi derlenmiş olduğundan ilk geçiş manuel
kurulum gerektirir. Kurulum mevcut Flutter Preview uygulamasının üzerine yapılır.
Bu derleme main'e merge veya canlı web arayüzü yayını yapmaz.

Sunucu sertifikası yüklendikten ve paket indirilip doğrulandıktan sonra
Windows'ta açılış, giriş, WebSocket ve iki cihazlı ses görüşmesi denenmeli.
Dinamik dış IP değişirse sertifika, istemcideki IP ve kanal birlikte güncellenmeli.

## Güncelleme manifesti

Mevcut canlı kanalın manifesti hâlâ alan adlı indirme URL'si içerir. Bu dosya
IP istemcisi için kullanılmamalı. Kurtarma paketi public dizine kopyalandığında
`scripts/flutter-update-release.mjs` ile aynı mevcut özel imza anahtarı kullanılarak
IP base URL'li manifest üretilmeli ve manifest yenileme servisinin kullandığı
aktif `scripts/windows/update-preview.json` ile imzalama betiği de güncellenmeli.
Özel anahtar veya oturum verileri yayın paketine konmamalı.
