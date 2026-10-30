# Ortak Flutter arayüzü — 30 Ekim 2026

Hedef ürün arayüzünün kaynağı `apps/flutter` klasörüdür. Windows ve Flutter Web
adayı buradan üretilir. Ancak 30 Ekim kullanıcı kontrolü tema/ayar işlevlerinin
eşdeğer olmadığını gösterdiği için ana web girişi React'e geri alındı.
Flutter Web adayı `/flutter/` altında korunur; React ayrıca `/reference/`
altında açılır. Backend ve v1 sözleşmesi ortaktır.

## Ana web geçişini engelleyen mevcut kusurlar

- `settings_dialog.dart`: dokuz tema kartı yalnızca açık/koyu değerine bağlanır;
  seçilen preset kimliği tercihlerde saklanmaz. Reset yalnızca yerel seçimi değiştirir.
- `workspace_view.dart` ve ayarlar: sabit renkler uygulama temasını izlemiyor.
- Görünüm alt sekmeleri aynı içeriği gösteriyor; ayrı panel/yazı/düzen akışları eksik.
- Bildirim ses anahtarları yalnızca dialog state'inde; kalıcı tercih ve gerçek
  ses servisi bağlantıları ile bazı düğme işlevleri eksik.

### Aygıt düzeltmesi — 0.1.1+3

Örnek cihaz adları kaldırıldı. LiveKit üzerinden gerçek mikrofon/hoparlör/kamera
listesi, açık kullanıcı eylemiyle mikrofon izni, liste yenileme ve hata durumu
bağlandı. İzin kontrolündeki geçici ses track'i yayımlanmadan durdurulup kapatılır.
Seçim aktif Room'a uygulanır; görüşme öncesi seçim sonraki Room'a bağlanır.
Seçimler yalnızca uygulama oturumunda tutulur; kalıcı cihaz tercihi değildir.
Tarayıcı/iOS hoparlör seçimi bu sürümde kapalıdır ve sistem/tarayıcı kontrolü
olarak açıklanır. Beş repository testi dahil 105 test geçti. Gerçek Windows
donanımı, mikrofon sesi, görüşme sırasında geçiş ve kamera izinleri cihazda
ayrıca doğrulanmalıdır. Bu düzeltme tema ve bildirim seslerini tamamlamaz.

Bu kusurlar giderilmeden tema kartlarını veya ses/aygıt ekranlarını tamamlanmış
kabul etmeyin. Mevcut unit testlerinin geçmesi bu işlevlerin kabulü değildir.
Tema başına seçim→tüm ana ekranlara uygulanma→yenileme/açılışta korunma,
sıfırlama, dar ekran ve gerçek aygıt/medya kontrolleri gerekir. Flutter'daki
düzeltmeler Windows ve web adayında aynı commit'ten doğrulanmalıdır.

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
değildir; otomatik GitHub→sunucu dağıtımı henüz bağlı değildir.

Sabit `https://qubezone.com/qubecord-client/next/` adresi mevcut HTTPS test
tünelindeki çalışan React arayüzüne yönlendirir. Flutter adayı `/flutter/`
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
