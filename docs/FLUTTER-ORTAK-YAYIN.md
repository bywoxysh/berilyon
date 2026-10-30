# Ortak Flutter arayüzü — 30 Ekim 2026

Ürün arayüzünün kaynağı `apps/flutter` klasörüdür. Web ve Windows ekranları
buradan üretilir; yeni ekran değişiklikleri `packages/web` React referansına
ayrıca uygulanmaz. Backend ve v1 sözleşmesi ortaktır. React referansı uyumluluk
kontrolleri için `/reference/` altında korunur.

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
tüneline yönlendirir. Web istemcisi HTTP/WS için kendi origin'ini kullanır;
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
