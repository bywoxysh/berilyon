# Berilyon ses sistemi — H-01–H-04 düzeltmeleri ve doğrulama

Tarih: **16 Kasım 2026, Europe/Istanbul**. Aday sürüm: **0.1.1+58**.
Çalışma dalı: `fix/audio-reliability-57`; ayrı çalışma ağacı:
`/home/qubezone/.worktrees/berilyon-audio-reliability-57`.
Dal adındaki 57 başlangıç adayını ifade eder; paket sürümü +58'dir.

## Kaynak kimliği ve korunan durum

Başlangıç commit'i `8fc090c8319edad8879d4a2771776f0b4ebb63f0`;
Dengeli/Güçlü profillerini içeren `df26739` değişikliklerini ve
[ilk teknik analizi](audio-system-analysis.md) içerir.

| Kaynak | Anlamı |
| --- | --- |
| +56 / `6fefd9ac7df10e1c5cc61394105714242e34dd6d` | Önceki Windows test EXE'si; Güçlü profil bu EXE'de yok |
| +57 / `8fc090c8319edad8879d4a2771776f0b4ebb63f0` | Güçlü profilli önceki kaynak; H-01–H-04 henüz düzeltilmemiş |
| +58 / `fix/audio-reliability-57` | Bu rapordaki güvenilirlik ve tanılama değişiklikleri |

Kanonik `/home/qubezone/Berilyon`, +56 inceleme ağacı, +57 kaynak ağacı ve
başka geliştiricilerin çalışma ağaçları değiştirilmedi. Ana dala birleştirme,
üretim dağıtımı, DB işlemi veya servis yeniden başlatma yapılmadı.
Bu çalışma yerel ayrı dalda tutulur; otomatik push/PR oluşturma yapılmaz.

## Düzeltilen somut hatalar

### H-01 — Hızlı profil değişiminde son seçimin kaybolması

[DevicesViewModel.restartMicTest](../apps/flutter/lib/features/settings/view_models/devices_view_model.dart),
capture kapanırken kullanıcı niyetini aktif tutar. Her isteğin nesli/revizyonu
vardır; eski açılış/kapanış tamamlanınca yalnız son istek yeni capture açabilir.
Kapatma ve önceki açılış beklenir; stop/dispose eski isteği iptal eder.
Eski getStats sonucu yeni oturumun seviye göstergesini güncelleyemez.

[DeviceSettings](../apps/flutter/lib/features/settings/views/device_settings.dart),
tercih depolama işlemi beklenirken gelen yeni seçimi de dikkate alır;
gecikmiş dropdown callback'i eski `strong` değerini yeniden uygulamaz.

### H-02 — İstenen ve uygulanmış ayarın karıştırılması

Yeni [AudioPreferenceController](../apps/flutter/lib/data/services/media/noise/audio_preference_controller.dart)
`desired`, `applied`, `revision`, `appliedRevision` ve `error` durumlarını ayırır.
İstekler sıralanır; henüz başlamamış eski istekler atlanır. Uygulama başarısızsa
`applied` boş kalır; **aynı tercihle tekrar çağrı** gerçek bir yeniden denemedir.

[LiveKitMediaService](../apps/flutter/lib/data/services/media/livekit_media_service.dart)
tercihi ancak capture/publish başarıyla tamamlandıktan sonra onaylar. RNNoise
aktifse processor'ın publish doğrulaması gerçek DSP bloklarını bekler.
Mikrofon kapalıyken sadece capture varsayılanları hazırlanır; çalışmış ses motoru
varmış gibi onay verilmez. Sonraki başarılı açılış onayı tamamlar.

Kullanıcının mikrofonu açma isteği, geçici capture hatasından ayrı tutulur.
Böylece başarısız profil geçişinden sonraki retry mikrofonu geri açabilir;
açıkça mute edilmiş mikrofon ise ayar değişiminde açılmaz.
[Mikrofon kontrol yardımcısı](../apps/flutter/lib/data/services/media/noise/microphone_control.dart)
cihaz kimliğini ve sıralanmış mute/aygıt güncellemelerini korur.

[RemoteCallsRepository](../apps/flutter/lib/data/repositories/remote_calls_repository.dart)
ses tercihi hatasını diğer çağrı hatalarından ayrı tutar; başarılı son retry
bu hatayı temizler. Geç tamamlanan eski istek yeni isteğin hata durumunu ezmez.
Ayarlar ekranındaki **“Ses ayarlarını yeniden uygula”** düğmesi aynı tercihleri
mevcut repository akışından tekrar gönderir. Mikrofon testi durmuşsa test
başlatma düğmesiyle aynı profil tekrar denenebilir.

### H-03 — Başlatmayı filtre çalışması sanmak

[Windows kanalında](../apps/flutter/windows/audio/noise_channel.cpp) `attached`
sadece adaptörün bağlı olduğunu belirtir. `ready` için doğru oturum epoch'u,
uygun mono format, gerçekten başarılı en az bir blok ve hata bulunmaması gerekir.

Asıl production callback gövdesi
[VoiceCaptureProcessor](../apps/flutter/windows/audio/voice_capture_processor.h)
içindedir; Windows SDK adaptörü bu gövdeyi çağırır. Bu ayrım aynı kodun Linux'ta
ASan/UBSan ile test edilmesini sağlar. Bu, Windows DLL/runner entegrasyonunun
fiziksel cihaz kabulü yerine geçmez.

[CaptureTelemetry](../apps/flutter/windows/audio/capture_telemetry.h)
sayaçları audio thread'de günceller; Flutter'a yalnız atomik skalerler okunur.
Yanlış format/blok veya başarısız `VoiceDenoiser::Process` sayılır; erişilebilir
çıkış tamponu sıfırlanır. SDK yalnız ilk kanalın işaretçisini verdiği için
çok kanallı capture'ın tamamının sıfırlandığı iddia edilmez; durum hatası
Flutter'a ulaşınca capture da kaldırılır.

[Dart Windows adaptörü](../apps/flutter/lib/data/services/media/noise/voice_filter_native.dart)
başarılı blokları doğrular, çalışma sırasında durumu izler ve eski publication'ın
iptalinin yeni capture'ı kapatmasını önler. Başlangıç/onay hatalarında
`PlatformException` sözleşmesi korunur (`filter_not_ready`, `filter_cancelled`).

### H-04 — Web AudioWorklet çalışma zamanı hatasının kaybolması

[voice-filter.js](../apps/flutter/web/audio/voice-filter.js), başlangıç Promise'i
çözüldükten sonra da `processorerror` olayını kalıcı `addEventListener` ile izler.
Worklet'in fault mesajı, AudioContext'in beklenmedik durması ve mikrofon track'inin
bitmesi de saklanan hata durumuna ve Dart callback'ine aktarılır.

[Web Dart adaptörü](../apps/flutter/lib/data/services/media/noise/voice_filter_web.dart)
hatayı `VoiceFilterHealth`/`VoiceFilterMonitor` üzerinden bildirir.
[Mikrofon testi](../apps/flutter/lib/data/services/media/microphone_test.dart)
ve canlı medya servisi bozuk capture'ı kapatıp kullanıcıya yeniden deneme hatası
verir. İşlemci yokmuş gibi ham mikrofona otomatik geri dönülmez; gelen medya ve
çağrı bağlantısı gereksiz yere kapatılmaz. Sahibi SDK olan asıl track'i JS filtre
`destroy()` işlemi durdurmaz; capture sahibi temizler.

## Tanılama sözleşmesi ve maliyet

Ortak veri modeli:
[VoiceFilterSnapshot](../apps/flutter/lib/data/services/media/noise/voice_filter_diagnostics.dart).
Sağlık/onay takibi:
[VoiceFilterHealth](../apps/flutter/lib/data/services/media/noise/voice_filter_health.dart).
Mikrofon testi panelinde **“Ses işleme tanılaması”** açılarak okunabilir.
Canlı servis de `voiceDiagnostics`, `appliedAudioPreferences`,
`appliedAudioRevision`, `requestedAudioRevision` üzerinden aynı metadata'yı sunar.

| Alan | Gerçek anlamı |
| --- | --- |
| `vad` | RNNoise'un 480 örneklik çerçevedeki boyutsuz konuşma skoru; dBFS veya doğruluk yüzdesi değil |
| `inputRms`, `outputRms` | RNNoise/gate zincirinin 48 kHz çerçevesinde normalize genliğin RMS'i; Windows'ta S16 ölçekli float'lar 32768'e bölünür |
| `inputDbfs`, `outputDbfs` | `20 log10(max(RMS, 0.000001))`; ekranda sessizlik tabanı −120 dBFS |
| `gateGain`, `gateOpen` | Son yumuşatılmış gerçek kazanç ve hold süresinin açık/kısık hedef durumu |
| `strong`, `revision` | İşlemciye gönderilen profil ve istek revizyonu; `running` için gerçek blok onayı gerekir |
| `successfulBlocks`, `failedBlocks` | Başarılı/başarısız DSP blokları; Windows'ta 10 ms capture bloğu, webde RNNoise 480 örneklik blok |
| `unsupportedFormats` | Desteklenmeyen hız, kanal veya blok şekli/uzunluğu olayları |
| `runtimeErrors`, `error`, `state` | DSP/işlemci/iletişim çalışma hataları ve açık durum; hata restart'a kadar tutulur |
| `callbackMicros` | Son native callback gövdesinin veya destekleniyorsa web render callback'inin süresi; ağ RTT'si/toplam gecikme değil |

Önemli sınırlar:

- Windows 16/32 kHz girişte RMS, resampling sonrası **RNNoise girişinde**;
  çıkış RMS'i gate sonrası, aşağı örneklemeden önce ölçülür. Fiziksel ADC'deki ham
  veya karşı tarafın duyduğu uçtan uca seviye diye sunulmaz.
- Web AudioWorklet globalinde `performance.now` yoksa callback süresi **null /
  “ölçülemiyor”** olur. Render zamanını CPU süresi diye göstermeyiz.
- Meter'daki yüzde eski SDK `getStats.audioLevel` ölçümüdür; bu yeni RMS/dBFS ile
  aynı noktanın ölçümü olduğu varsayılmaz.
- Dört tercihin onayı NS kapalı/diğer native platformlarda SDK capture/publish
  başarısına dayanır; RNNoise tanılamasının bu platformlarda var olduğu iddia edilmez.
- Metadata yaklaşık 250 ms arayla, ses callback'inin dışında okunur. Webde taze
  değerler MessagePort isteğiyle alınır; normal `process` çağrısında mesaj/JSON,
  dosya I/O, loglama veya yeni ses tamponu oluşturulmaz. Tek telemetry kaydı
  güncellenir. Hata bildirimi yalnız hata yolunda mesaj üretir.
- Native sayaçlar atomiktir, ses tamponları sabittir. Süre ölçümü monotonic clock
  kullanır. RNNoise model/başlatma tahsisleri mevcut Initialize aşamasındadır.
- İlk başarılı blok için yaklaşık 1,2 saniye beklenir; başarılı işleme başladıktan
  sonra sayaç 3 saniye ilerlemezse arıza bildirilir. Metadata isteğinin timeout'u
  1 saniyedir. Bunlar yeni kullanıcı hassasiyet ayarları değildir.
- Bunlar son blok anlık değerleridir; p95/p99 histogramı, ağ jitter ölçümü veya
  gerçek cihaz performans garantisi bu değişikliğin kapsamında değildir.

## Test sonuçları

Bu çalışma sırasında Linux ortamında:

| Doğrulama | Sonuç |
| --- | --- |
| `pub get --enforce-lockfile` | Başarılı; kilitli paket sürümleri değiştirilmedi |
| `flutter analyze --no-pub` | Hata/uyarı yok |
| `flutter test --no-pub` | 399 test geçti |
| Production C++ DSP/core, ASan/UBSan | 16/32/48 kHz, PCM/RMS, VAD/gate, sayaçlar, başarısız blokta sıfırlama, yanlış format, revizyon değişimi ve mevcut DSP/pitch regresyonları geçti |
| `node --test scripts/test-voice-worklet-runtime.cjs` | 3 test geçti: metadata, WASM çalışma hatası ve desteklenmeyen format/cleanup |
| Chromium AudioWorklet + gerçek paketlenmiş WASM | Dengeli/Güçlü sentetik sinyal, gerçek metadata ack, startup sonrası `processorerror`, context suspend, echo/AGC/NS tercihleri ve track temizliği geçti |
| Flutter web release / WASM dry-run | Başarılı; üretime dağıtılmadı |

Yeni/değişen Flutter senaryoları: hızlı Dengeli → Güçlü → Dengeli, başarısız
capture sonrası aynı tercihle retry, uygulama bitmeden applied onayı verilmemesi,
muted staging, canlı çağrıda retry'nin mikrofon niyetini koruması, canlı runtime
hatasında yalnız mikrofonun durması, mikrofon testine hata aktarımı, initialized
olup hiç blok işlenmeyen native işlemcinin reddi ve geç status/iptal sonuçlarının
eski işlemciyi tekrar etkinleştirememesi.

İlk tam koşuda üç eski native test fixture'ı yalnız `ready` boolean'ı üretip
blok sayacı vermediği için başarısız oldu. Fixture'lar yeni sözleşmeye uyarlandı;
iptal artık başarı gibi tamamlanmaz. Son tam koşu 399/399 başarılıdır.
Windows CI'ya da bağımlılıksız Node Worklet regresyon adımı eklendi.
Tarayıcıdaki kalite kontrolünde tek 85 ms çıktı penceresine bağlı ölçüm
zamanlamaya duyarlı çıktı; eşik düşürülmeden 12 gerçek çıktı penceresinin
enerji ortalamasına geçildi. Son Chromium koşusu bu yöntemle başarılıdır.

Çalıştırma (depo kökünden):

```bash
bash scripts/flutter.sh pub get --enforce-lockfile
bash scripts/flutter.sh analyze --no-pub
bash scripts/flutter.sh test --no-pub
python3 scripts/test-voice-filter-native.py
node --test scripts/test-voice-worklet-runtime.cjs
# Mevcut Playwright/Chromium kurulumu gerekir; uygulamaya npm paketi eklenmedi.
node scripts/test-voice-filter-web.cjs
bash scripts/flutter.sh build web --release --no-pub --no-web-resources-cdn --base-href /flutter/
```

## Değişen dosyalar

Yeni üretim dosyaları:

- `apps/flutter/lib/data/services/media/noise/audio_preference_controller.dart`
- `apps/flutter/lib/data/services/media/noise/voice_filter_diagnostics.dart`
- `apps/flutter/lib/data/services/media/noise/voice_filter_health.dart`
- `apps/flutter/windows/audio/capture_telemetry.h`
- `apps/flutter/windows/audio/voice_capture_processor.h`

Düzenlenen üretim dosyaları:

- `apps/flutter/lib/data/repositories/remote_calls_repository.dart`
- `apps/flutter/lib/data/services/media/livekit_media_service.dart`
- `apps/flutter/lib/data/services/media/microphone_test.dart`
- `apps/flutter/lib/data/services/media/noise/microphone_control.dart`
- `apps/flutter/lib/data/services/media/noise/voice_filter.dart`
- `apps/flutter/lib/data/services/media/noise/voice_filter_native.dart`
- `apps/flutter/lib/data/services/media/noise/voice_filter_stub.dart`
- `apps/flutter/lib/data/services/media/noise/voice_filter_web.dart`
- `apps/flutter/lib/features/settings/view_models/devices_view_model.dart`
- `apps/flutter/lib/features/settings/views/device_settings.dart`
- `apps/flutter/web/audio/voice-filter.js`
- `apps/flutter/web/audio/voice-worklet.js`
- `apps/flutter/windows/audio/noise_channel.cpp`
- `apps/flutter/windows/audio/voice_denoiser.h`
- `apps/flutter/pubspec.yaml` (yalnız build numarası +57 → +58)

Yeni testler: `apps/flutter/test/audio_preference_controller_test.dart`,
`apps/flutter/test/live_audio_reliability_test.dart`,
`scripts/test-voice-worklet-runtime.cjs`.
Güncellenen testler: `apps/flutter/test/mic_test_loopback_test.dart`,
`apps/flutter/test/microphone_test_track_test.dart`,
`apps/flutter/test/remediation_native_filter_status_test.dart`,
`apps/flutter/test/voice_filter_native_test.dart`,
`apps/flutter/windows/audio/tests/voice_denoiser_test.cpp`,
`scripts/test-voice-filter-web.cjs`.
CI: `.github/workflows/windows-exe.yml` (package ve PR doğrulamada Worklet testi).
Belgeler: bu rapor, [Windows +58 deneme notu](builds/WINDOWS-VOICE-58.md)
ve ilk analize eklenen tarihli takip bağlantısı.

Hiçbir eski belge silinmedi veya arşive taşınmadı. RNNoise kaynak/model/WASM
binary'si, LiveKit/WebRTC sürümleri, codec tercihleri, Rust API, sunucu/DB ve
kilit dosyaları değiştirilmedi. Yeni otomatik hassasiyet, pre-roll veya Discord
ayarları eklenmedi; mevcut iki profilin sayısal gate politikası korundu.

## Gerçek Windows kabulü ve açık riskler

**Fiziksel Windows 11 mikrofon testi yapılmadı.** MSVC/Windows SDK köprüsünün bu
kaynakla Windows'ta derlenmesi ve aşağıdaki cihaz testleri ayrıca gerekir.
Bu rapor yeni bir EXE'nin hazır olduğu anlamına gelmez.

Önceki +57 [Windows CI koşusu](https://github.com/bywoxysh/berilyon/actions/runs/43854359185)
hiçbir iş adımı başlamadan başarısız oldu; runner atanmamış, adım listesi boş,
log indirme `BlobNotFound` döndü. Nedeni doğrulanamadı; faturalandırma veya kaynak
kod hatası olduğu varsayılmadı. Bu koşu +58'i içermez.

Fiziksel kabul listesi:

1. Windows 11'de native `rate/channels`, `successfulBlocks`, `revision` değerlerini
   mikrofon testi ve gerçek görüşmede doğrula. Yalnız `attached` yetmez.
2. Normal/kısık konuşma, cümle başı/sonu ve konuşma ile eşzamanlı klavyeyi iki
   profilde dinle. Sentetik gürültü zayıflatması konuşma kalitesi garantisi değildir.
3. Hızlı profil/aygıt değişimi, mute/unmute/deafen, USB çıkarma/geri takma ve
   mikrofon izni hatası → aynı ayarla retry dene; başka çağrının capture'ı etkilenmemeli.
4. 30+ dakika görüşmede CPU, callback süresi, kesilme ve bekleme eşiklerini izle.
   Bluetooth/sürücü/USB davranışı ve Windows APM callback sözleşmesi cihazda sınanmalı.
5. Webde arka plan sekmesi, sistem uyku/uyanma, izin iptali ve tarayıcı ses
   politikalarını dene. Chromium sahte aygıt testi diğer tarayıcı/donanımlara genellenmez.
6. Hazır olduğunda ayrı dalın Windows paketlemesini çalıştır; installer SHA-256
   doğrulaması ve gerçek sürüm/commit eşlemesi olmadan +58 EXE diye dağıtma.
