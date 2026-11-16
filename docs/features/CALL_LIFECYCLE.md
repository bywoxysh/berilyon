# Birebir aramalarda yanıt bekleme — 15 Kasım 2026

Kullanıcı kararı: karşı taraf kabul etmeden birebir sesli görüşmeye girilmez.
Arayan, bekleme sesi ve iptal edilebilir bir arama durumu görmelidir.

## Akış ve korunacak davranış

- Birebir aramada istemci `calling` → `ringing` durumuna geçer. Bu sırada
  LiveKit istemcisi oluşturulmaz, `/media` istenmez ve mikrofon açılmaz.
- Arayan **Aranıyor…**, **Karşı tarafın yanıtı bekleniyor.** ve **Aramayı iptal et**
  düğmesini görür. Katılımcı sahnesi ve medya kontrolleri henüz gösterilmez.
- Gelen arama kartı **Kabul et / Reddet** akışını korur. Arananın kabulü sunucuda
  `active` üretince arayan `joining` → `connected` olur. Bekleme sesi kabulde
  durur; bağlanma sesi yalnız medya gerçekten bağlandıktan sonra çalar.
- Kabul olayı create yanıtından önce gelirse güncel `active` durumu önceliklidir.
  Yinelenen olaylar ikinci bir medya bağlantısı açmaz. WebSocket olayı kaybolursa
  mevcut recovery snapshot'ı kabul durumunu işleyebilir.
- İptal, reddetme, bitiş veya 60 saniyelik yanıtsız zaman aşımı beklemeyi kapatır.
  İptalden sonra gelen gecikmiş kabul olayı kendiliğinden görüşmeye sokmaz.
- Grup görüşmeleri mevcut ses odası davranışını korur: aktif odaya katılmak
  için tüm üyelerin aramayı kabul etmesi beklenmez.

## Sesler ve ayarlar

Yeni `outgoingCall` sesi, mevcut özgün sinüs dalgası üreticisiyle oluşturulur;
klasik/yumuşak/parlak WAV dosyaları uygulamayla paketlenir. Gelen aramanın
melodisinden farklıdır ve arayan beklerken döngü halinde çalar.

**Bildirim sesleri → Giden arama** tercihi bağımsızdır. Eski tercih dosyalarında
eksik anahtar `true` kabul edilir. Ana ses kapatma, sıfır ses seviyesi, DND ve
kulaklık kapatma kuralları korunur. Önizleme, ton değiştirme ve yerel saklama
mevcut bildirim altyapısını kullanır. Mikrofon/LiveKit oynatımı bu sesten ayrıdır.

## Sunucu kuralı

Rust API, arayanın kendi `ringing` aramasını `/accept` ile `active` yapmasına
izin vermez. Arayan kabul beklerken `/media` için de token alamaz:
`409 call_waiting_for_answer`. Henüz kabul etmemiş alıcının `/media` isteği
mevcut `403 call_not_accepted` yanıtını korur. Alıcı kabul ettikten sonra her
iki taraf mevcut üyelik ve katılımcı kontrollerinden geçerek token alabilir.
Yeni veritabanı migration'ı veya API alanı eklenmez.

Eski istemci çalarken `/media` istemeye çalışır ve yeni sunucudan 409 alır.
Bu nedenle yeni istemci ile API birlikte kontrollü dağıtılmalıdır. Bu yerel
çalışma kendiliğinden push, release veya canlı API değişikliği yapmaz; önceki
`0.1.1+49` test EXE'si bu düzeltmeyi içermez.

## Dosyalar ve doğrulama

- `apps/flutter/lib/data/repositories/remote_calls_repository.dart`: durum,
  yanıt bekleme, medya bağlantısı ve iptal yarışları.
- `apps/flutter/lib/features/calls/views/call_view.dart`: arama kartı ve sahne.
- `apps/flutter/lib/data/repositories/notification_sounds.dart`,
  `apps/flutter/lib/data/services/notification_audio.dart`,
  `apps/flutter/lib/app/dependencies.dart`: gelen/giden çalma ve durma.
- `apps/flutter/lib/data/models/sound_preferences.dart` ve
  `apps/flutter/lib/features/settings/views/sound_settings.dart`: yerel ayarlar.
- `scripts/generate-notification-tones.py`: özgün ses varlıklarının üreticisi.
- `services/api-rust/src/calls.rs`: kabul ve token verme kuralları.

Repository testleri medya istemcisinin kabul öncesinde hiç oluşturulmadığını,
olay yarışlarını, iptal/reddetme, zaman aşımı ve recovery'yi doğrular. Widget
testleri dar/geniş pencerelerde bekleme kartını; ses testleri yön değişimini,
ayarları, durmayı ve tüm WAV varlıklarını kontrol eder. Rust entegrasyon testi
gerçek, izole PostgreSQL/Valkey üzerinde kabul öncesi ve sonrası izinleri sınar.
Medya/sahne testlerinin mock'ları artık açıkça `active` bir görüşme kullanır;
böylece kabul edilmemiş aramayı bağlı varsaymazlar.

Bu yerel değişikliğin doğrulaması: **365 Flutter testi** ve **20 Rust testi**
(4 unit, 15 API, 1 marka geçişi) geçti. Flutter analyze, Rust fmt ve Clippy temizdir;
web release derlemesi başarılıdır. Mevcut bildirim WAV dosyalarının içerikleri
korunmuş, yalnız üç giden arama tonu eklenmiştir. Teste ait PostgreSQL/Valkey
alt süreçleri durdurulmuş; altı canlı Berilyon servisi aktif bırakılmıştır.

```sh
bash scripts/flutter.sh analyze --no-pub
bash scripts/flutter.sh test --no-pub
python3 scripts/generate-notification-tones.py
cargo +1.99.1 fmt --manifest-path services/api-rust/Cargo.toml --check
cargo +1.99.1 clippy --locked --manifest-path services/api-rust/Cargo.toml --all-targets -- -D warnings
BERILYON_ENV_FILE=/absolute/path/to/isolated-test.env \
  cargo +1.99.1 test --locked --manifest-path services/api-rust/Cargo.toml \
  --lib --test api --test branding -- --include-ignored --test-threads=1
```

Canlı `.env`/veritabanı test için kullanılmamalıdır. Fiziksel Windows cihazında
iki kullanıcıyla çalma, kabul, reddetme, iptal ve gerçek ses aktarımı ayrıca
kabul testinden geçirilmelidir; otomatik testler bu donanım testinin yerine
geçmez.
