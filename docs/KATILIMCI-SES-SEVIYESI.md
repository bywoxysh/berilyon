# Katılımcı ses seviyesi — 0.1.1+34

Görüşmede **kişi sayısı / Katılımcılar** düğmesini açın. Her arkadaşın altında
ses kaydırıcısı vardır. %0 yalnızca o kişinin mikrofon sesini sende susturur;
%100 varsayılandır. Sıfırla düğmesi %100'e döndürür. Kaydırıcı bırakılınca ayar
uygulanır. Kendi sesin için bu kontrol gösterilmez.

Ayar yalnızca bu istemcideki oynatmayı değiştirir. Diğer dinleyiciler, karşı
tarafın mikrofonu, sistem hoparlör seviyesi ve ekran paylaşımı sesi etkilenmez.
Ayar aynı görüşmede kişinin ayrılıp gelmesi veya ses track'inin değişmesinde
yeniden uygulanır. Kulaklığı kapatıp açmak seviyeleri sıfırlamaz. Görüşmeden
tamamen ayrılınca tercihler temizlenir; kalıcı hesap ayarı değildir.

Windows/native: flutter_webrtc `Helper.setVolume` ile yalnızca ilgili uzak
ses track'i değiştirilir. Web: sabitlenmiş LiveKit 2.13.2'nin track CID'sine ait
HTML audio öğesinin volume değeri değiştirilir. SDK güncellenirse bu bağlantı
ve Chrome testi yeniden doğrulanmalıdır. Ek ses kopyası veya ikinci oynatıcı
oluşturulmaz. Katılımcı listesi yalnızca mikrofon track'lerini hedefler.

Asenkron değişiklikler sıralanır; hata halinde önceki seviye korunur ve hata
gösterilir. Eski görüşmenin açık kalan menüsü yeni görüşmeye ayar göndermez.
Görüşme kapandığında bekleyen değişiklikler yeni görüşmeye taşınmaz.

Doğrulama:

- Flutter test paketi başarılı; mobil boyutta katılımcı menüsü ve iki arkadaşın
  bağımsız seviyesi, kendini ayarlamama, deafen ve eski görüşme koruması dahil.
- Controller: sıfır/sıfırlama, track değişimi, senkronizasyon sırasında yeni
  track, başarısız işlemden toparlanma, geçersiz değerler ve kapanış yarışları.
- Native kanal testi yalnızca hedef track ID'sine doğru değerin gönderildiğini
  doğrular; gerçek Windows hoparlör ölçümü değildir.
- Gerçek headless Chrome'da iki test: sadece hedef audio öğesinin 0–1 seviyesinin
  değişmesi ve geç eklenen oynatıcıya ayarın uygulanması.
- Flutter analizi başarılı. Gerçek iki cihazlı çağrıda işitsel kabul ayrıca
  yapılmalıdır.

Tarayıcı testi:

```bash
cd apps/flutter
flutter test --platform chrome test/browser/participant_volume_web_test.dart
```

Bu değişiklik önceki GIF/banner düzeltmesi üzerine hazırlanmıştır. Windows
kurulum dosyasına ulaşması için build 34'ün Windows yayın akışından geçmesi gerekir.
