# Ortak Flutter arayüzü — 30 Ekim 2026

Ürün arayüzünün ortak kaynağı `apps/flutter` klasörüdür. Windows ve Flutter Web
buradan üretilir. React yalnızca `/reference/` altında eski uyumluluk referansıdır;
yeni ekran değişiklikleri React'te yapılmaz. Backend ve v1 sözleşmesi ortaktır.

## Görünüm düzeltmeleri — 0.1.1+4

Dokuz palet gerçek tema tercihine bağlandı; seçilen palet, özel vurgu/panel rengi,
yazı ölçeği, kompakt yerleşim, sağ panel ve hareket tercihi cihazda saklanır.
Eski version=1 tercihler okunmaya devam eder. Ana sayfa/arkadaşlar/gruplar ve
ayarların sabit metin/panel renkleri tema renklerine geçirildi. Görünüm JSON'u
kopyalanabilir, içe aktarılabilir ve tüm görünüm tercihleri sıfırlanabilir.
Boş alt sekmeler kaldırılıp işlevleri gerçek kontroller altında toplandı.

DejaVu Sans regular/bold paketle birlikte sunulur; ana arayüz metinleri için
harici font indirilmesi gerekmez. Lisans `assets/fonts/LICENSE-DejaVu.txt` içindedir.
Giriş duvar kâğıdındaki ikinci sahte form yerine sade degrade kullanılır.
Henüz çalışmayan Google/kayıt ve bildirim sesi kontrolleri çalışan özellikler
olarak gösterilmez. Bildirim sesi özelleştirmesi hâlâ açık iştir.

### Aygıt düzeltmesi — 0.1.1+3

Örnek cihaz adları kaldırıldı. LiveKit üzerinden gerçek mikrofon/hoparlör/kamera
listesi, açık kullanıcı eylemiyle mikrofon izni, liste yenileme ve hata durumu
bağlandı. İzin kontrolündeki geçici ses track'i yayımlanmadan durdurulup kapatılır.
Seçim aktif Room'a uygulanır; görüşme öncesi seçim sonraki Room'a bağlanır.
Seçimler yalnızca uygulama oturumunda tutulur; kalıcı cihaz tercihi değildir.
Tarayıcı/iOS hoparlör seçimi bu sürümde kapalıdır ve sistem/tarayıcı kontrolü
olarak açıklanır. Beş repository testi dahil 105 test geçti. Gerçek Windows
donanımı, mikrofon sesi, görüşme sırasında geçiş ve kamera izinleri cihazda
ayrıca doğrulanmalıdır. Bu cihaz düzeltmesi bildirim seslerini tamamlamaz.

`pubspec.yaml` sürüm/build alanı her iki pakete aktarılır. GitHub'da aynı commit
Windows EXE ve Flutter Web workflow'larını tetikler. İki işin başarıları ayrı
kontrol edilir; birinin başarısı tüm platformların kabulü değildir.

## Web yayını

```bash
bash scripts/build-flutter-web.sh
python3 scripts/deploy-flutter-web.py
```

İlk komut kilitli bağımlılıkları, analizi, testleri ve release web derlemesini
çalıştırır. İkinci komut bu hostta derlemeyi ayrı release klasörüne kopyalar,
symlink'i değiştirir ve nginx yapılandırmasını kontrol edip yeniden yükler.
API servisi yeniden başlatılmaz; hesaplar/mesajlar taşınmaz. Önceki bundle ve
nginx yapılandırması saklanır. GitHub web artifact'i tek başına sunucu yayını
değildir. Ortak yayın workflow/alıcı betiği hazırdır; SSH bağlantısı sağlanmadan
otomatik GitHub→sunucu dağıtımı etkin değildir. SSH/22 kimlik doğrulaması
ve kısıtlı anahtar doğrulandı; kalan bağlantı GitHub repository secret kurulumudur. Ayrıntı: FLUTTER-YAYIN-KURULUMU.md.

Sabit `https://qubezone.com/qubecord-client/next/` adresi mevcut HTTPS test
tünelindeki ortak Flutter arayüzüne yönlendirir. Flutter `/flutter/`
base href ile derlenir. Web istemcisi HTTP/WS için kendi origin'ini kullanır;
proxy `/v1/` ve `/health/` isteklerini API'ye, `/media/` isteklerini LiveKit'e
gönderir. Tünel yenilenirse giriş sayfası ve servis keşfi birlikte yenilenir.
Bu, kalıcı üretim alan adına geçişin yerine geçmez.

## Platformlara dağıtım

Tek kod değişikliği tüm derlemelere taşınır. Sitede dosya değiştirmek kurulu
EXE'yi değiştirmez. Web yeni dosyaları sayfa yenilenince alır; aktif görüşmeyi
kesmek için sayfa zorla yenilenmez. Cache `no-store` olarak ayarlanmıştır.
Windows için yeni installer ve imzalı güncelleme feed'i yayımlanmalıdır.
Bu feed dağıtımı ve gerçek N→N+1 kabulü hâlâ açık iştir.

Android/iOS/macOS/Linux runner'larının bulunması paketlerin yayımlandığı veya
mağaza/güncelleme hatlarının tamamlandığı anlamına gelmez. Platform izinleri,
capture, bildirimler ve mağaza dağıtımları ayrı doğrulanır. Hedef ortak tasarım
ve özellik mantığıdır; desteklenmeyen platform özellikleri çalışıyor gösterilmez.

0.1.1+4 doğrulaması: 108 Flutter testi, mimari sınırlar ve analiz geçti.
İzole PostgreSQL şeması/sentetik hesapla tarayıcı girişi, palet geçişi ve
yenilemede korunması, sentetik mikrofon izni ve 390px ekran kontrolü geçti.
Dört yayın arşivi doğrulama testi geçti. Gerçek Windows cihaz kabulü ayrıdır.
