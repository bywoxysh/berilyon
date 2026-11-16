# Flutter ses sistemi — teknik analiz ve önerilen mimari

İnceleme tarihi: **16 Kasım 2026, Europe/Istanbul**.

> Takip: H-01–H-04 için ayrı dalda hazırlanan +58 düzeltmeleri ve doğrulama
> sonuçları [ses güvenilirliği raporunda](audio-system-reliability.md). Aşağıdaki
> inceleme, tabloda belirtilen eski commit anını ve tarihsel bulguları korur.

Bu rapor bir uygulama veya dağıtım değişikliği değildir. İnceleme sırasında
kaynak kodu, paketler, kilit dosyaları, servisler ve eski belgeler değiştirilmedi.
Yeni proje dosyası yalnızca bu rapordur. Koddan doğrulanan davranış, yeniden
üretilen hata, tasarım eksiği ve henüz ölçülmemiş risk ayrı belirtilmiştir.

## İnceleme kapsamı ve kaynak sürümleri

İki profilin birlikte bulunduğu kaynak esas alındı:

| Kaynak | Dal / commit | Bu incelemedeki anlamı |
| --- | --- | --- |
| `/home/qubezone/.worktrees/berilyon-voice-quality-56` | `fix/voice-quality-56`, `df26739f310b2d43d7c1b7ef7a0a34cbea61efce` | Dengeli ve Güçlü profilleri içeren yerel aday; aşağıdaki proje satırları bu commit'e aittir |
| `/home/qubezone/.worktrees/berilyon-review-55` | `fix/review-builds-51-55`, `6fefd9ac7df10e1c5cc61394105714242e34dd6d` | Önceki +56 test EXE'sinin kayıtlı kaynak commit'i; yalnız Dengeli davranışı içerir |
| `/home/qubezone/Berilyon` | `fix/user-feedback-remediation`, `e72a7a7b8ef70cbc98b9d6e83b901aa95e82363b` | Kanonik çalışma ağacı; diğer iki kaynağın bütün değişikliklerini içerdiği varsayılmadı; değiştirilmedi |

Üç ağacın da başlangıç Git durumu temizdi. Aynı `pubspec.yaml` sürümünün
`0.1.1+56` olması bu kaynakları eşitlemez. Güçlü profil önceki +56 EXE'de yoktur;
bu tur Windows EXE üretilmedi ve kurulu EXE'nin içeriği/donanım davranışı yeniden
incelenmedi. Yeni yerel kodu kullanıcının Windows'ta denediği kod gibi sunmak
yanlış olur. Önceki kaynakta `VoiceDenoiser::Process`, `0.2 / 20 / 0.12`
sabitlerini kullanır; yeni dalda `strong` dalı eklenmiştir.

Bağlantılardaki `#L...` sayıları kaynak satırlarını gösterir. SDK incelemeleri
yalnız ilgili dosyaların hedefli okunmasıyla yapıldı; `.git`, `build`, `dist`,
`target`, `node_modules`, kullanıcı kayıtları ve özel ortam dosyaları taranmadı.
Kurulu SDK kaynak kökü bu raporda **SDK** olarak kısaltılmıştır:
`/home/qubezone/.pub-cache/hosted/pub.dev/`. SDK dosyaları depoya ait değildir;
makinedeki kilitli paketlerin kaynak kanıtıdır. Önbellekteki native binary'nin
Windows yayın binary'siyle birebir eşliği bu incelemede doğrulanmadı.

## 1. Mevcut mimari

### 1.1. Katmanlar ve bağımlılıklar

Flutter arayüzü → `ChangeNotifier` ViewModel/repository → medya servisi →
LiveKit Flutter → flutter_webrtc/WebRTC akışı kullanılıyor. Uygulama PCM'yi
Dart isolate'ları arasında dolaştırmıyor. Ses işleme Windows'ta C++, webde
AudioWorklet/WASM içinde çalışıyor.

| Bileşen | Kaynak ve sorumluluk |
| --- | --- |
| Flutter/Dart | `pubspec.yaml:6–7` Dart `>=3.12.0 <4.0.0`; istemci sürümü `:4` |
| `livekit_client 2.13.2` | [pubspec.yaml:17](../apps/flutter/pubspec.yaml#L17); Room, yayın/abonelik, bağlantı ve katılımcı durumu |
| `flutter_webrtc 1.6.3`, `dart_webrtc 1.8.2` | [pubspec.yaml:18](../apps/flutter/pubspec.yaml#L18); native WebRTC ve web track/peer adaptörleri |
| Native libwebrtc | SDK `flutter_webrtc-1.6.3/third_party/libwebrtc_version.ini:5–7`: `libwebrtc.m150.7871.07`; hazır binary, uygulamanın kendi APM derlemesi değil |
| RNNoise C/model | [PROVENANCE.md:3](../apps/flutter/third_party/rnnoise/PROVENANCE.md#L3): commit `372f7b4b76cde4ca1ec4605353dd17898a99de38`, model `0b50c45` |
| RNNoise web | Aynı provenance belgesi `:13–17`: `@jitsi/rnnoise-wasm@0.2.1`, paketlenmiş senkron WASM; çalışma anında model indirme yok |
| Windows bağlama | [windows/CMakeLists.txt:62](../apps/flutter/windows/CMakeLists.txt#L62), RNNoise static library + flutter_webrtc plugin; [FlutterWindow::OnCreate:80](../apps/flutter/windows/runner/flutter_window.cpp#L80), plugin sonrası ses kanalı kuruluyor |
| Rust API | [calls::media:259](../services/api-rust/src/calls.rs#L259), çağrı yetkisi ve kısa ömürlü LiveKit erişimi; burada PCM işleyen bir yol yok |

RNNoise'un bu sürümünde `compute_rnn` iki convolution ve üç GRU katmanı,
ayrı sigmoid bant kazancı ve VAD çıkışı kullanır:
[rnn.c:44–54](../apps/flutter/third_party/rnnoise/src/rnn.c#L44).
`NB_BANDS=32`, `NB_FEATURES=65`:
[denoise.h:31–35](../apps/flutter/third_party/rnnoise/src/denoise.h#L31).
Eski RNNoise tanıtımlarındaki farklı ağ/bant sayıları bu sürüme doğrudan
taşınmamalıdır. VAD çıkışı model skoru/konuşma olasılığı olarak kullanılır;
belirli bir mikrofon için kalibre edilmiş doğruluk yüzdesi değildir.

### 1.2. Platform kapsamı

| Hedef | Gürültü azaltma ve sınır |
| --- | --- |
| Windows | `Platform.isWindows` ile custom RNNoise; tek process-geneli capture post-processor, mono, callback'te 16/32/48 kHz destekli |
| Web | RNNoise WASM, 48 kHz mono AudioContext; capture cihazı başka hızdaysa tarayıcı ayrıca dönüştürebilir |
| Diğer native hedefler | Custom RNNoise factory `null`; WebRTC'nin standart NS/HPF/typing bayrakları istenir. Güçlü profil aynı algoritmayla uygulanmıyor |

Kanıt: [voice_filter_native.dart:6–10](../apps/flutter/lib/data/services/media/noise/voice_filter_native.dart#L6),
[voice_filter_web.dart:19–23](../apps/flutter/lib/data/services/media/noise/voice_filter_web.dart#L19),
[voice_filter.dart:2–15](../apps/flutter/lib/data/services/media/noise/voice_filter.dart#L2),
[LiveKitMediaService.captureOptions:34–52](../apps/flutter/lib/data/services/media/livekit_media_service.dart#L34).
Windows'ta fiziksel mikrofonun 44,1 kHz olması, callback'in de 44,1 kHz
olduğunu kanıtlamaz; WebRTC önceden dönüştürebilir. Reddedilen şey 44,1 kHz
**custom callback formatıdır**; bütün 44,1 kHz aygıtların çalışmadığı sonucu
çıkarılamaz.

## 2. Parametrelerin gerçek anlamları

Profil A = **Dengeli**, `strong=false`; Profil B = **Güçlü**, `strong=true`.
Sayısal sabitler Dart tercih modelinde saklanmıyor. Tercih modeli yalnız profil
seçimini saklıyor; sayılar C++ ve JavaScript'te ayrı ayrı tanımlı.

### 2.1. Her parametrenin kaynağı ve etkisi

| Parametre | A | B | Gerçek birim / karşılaştırılan değer | Windows tanımı ve kullanımı | Web tanımı ve kullanımı | Etki |
| --- | --- | --- | --- | --- | --- | --- |
| Konuşmayı başlatma | `0.20` | `0.65` | Boyutsuz RNNoise sigmoid VAD skoru `p`; RMS/dBFS/genlik değil | `VoiceDenoiser::Process`, [voice_denoiser.h:81–85](../apps/flutter/windows/audio/voice_denoiser.h#L81), `hold_==0` durumunda `probability>=threshold` | `VoiceWorklet.process`, [voice-worklet.js:41–43](../apps/flutter/web/audio/voice-worklet.js#L41), `hold==0` | PCM'ye uygulanacak kazancın hedefini açar |
| Konuşmayı sürdürme | `0.20` | `0.35` | Aynı boyutsuz VAD skoru; B'de `hold>0` iken düşük eşik | Aynı fonksiyon, [voice_denoiser.h:84–86](../apps/flutter/windows/audio/voice_denoiser.h#L84) | Aynı fonksiyon, [voice-worklet.js:42–44](../apps/flutter/web/audio/voice-worklet.js#L42) | Hangover sayacını yeniler; B'de histerezis oluşturur |
| Sonrasında açık tutma | `20` blok → nominal `200 ms` | `12` blok → nominal `120 ms` | Sayaç birimi **10 ms işleme bloğu**; sabitler doğrudan ms değil | `VoiceDenoiser::Process`, [voice_denoiser.h:75–87](../apps/flutter/windows/audio/voice_denoiser.h#L75); `rate/100` giriş, içeride 480/48 kHz | `VoiceWorklet.process`, [voice-worklet.js:37–45](../apps/flutter/web/audio/voice-worklet.js#L37); her RNNoise bloğunda sayacı günceller | Son düşük skorlarda hedef kazancı 1'de tutar; kapanma süresinin tamamı değildir |
| Konuşma yokken kalan seviye | `0.12` → `%12` | `0.015` → `%1.5` | **Doğrusal genlik çarpanı**; enerji yüzdesi/VAD/duyulan ses yüzdesi değil | `target` [voice_denoiser.h:87](../apps/flutter/windows/audio/voice_denoiser.h#L87), yumuşatılıp `sample*gain_` ile `:89–92` uygulanır | `target` [voice-worklet.js:45](../apps/flutter/web/audio/voice-worklet.js#L45), normalize örnek `*gain` ile `:47–49` uygulanır | RNNoise çıkışına gerçek genlik azaltması; karşıya giden track üzerinde |

İki uygulama da eşikte `>=` kullanıyor. B profilinde yüksek eşik kapalı durumdan
açılışı, düşük eşik açık/hangover durumunu yönetiyor. A profilinde ayrı açma ve
kapama eşiği yok; yalnız hangover ve yumuşatma var. Her iki profil de her
karede akışı işlemeye devam ediyor; bu bir fiziksel mikrofon aç/kapat işlemi
veya doğrudan paket gönderimini durduran mekanizma değil.

Önemli dönüşüm: `20*log10(0.12)=-18.42 dB`,
`20*log10(0.015)=-36.48 dB`. Bunlar **genlik kazancının** dB karşılığıdır;
çıkışın mutlak dBFS seviyesi değildir. Aynı RNNoise çıkışı ve tam oturmuş iki
kapalı durum karşılaştırılırsa fark `18.06 dB` olur. Profiller farklı anlarda
açılıp kapandığı için uzun bir kaydın enerji farkı başka bir sayı olabilir.

### 2.2. Soft gate ve gerçek açılma/kapanma süresi

Her örnekte uygulanan denklem:

```text
g[n] = g[n-1] + alpha * (target - g[n-1])
y[n] = clamp(RNNoiseOutput[n] * g[n])
```

Kaynak: `VoiceDenoiser::Process`, [voice_denoiser.h:89–95](../apps/flutter/windows/audio/voice_denoiser.h#L89);
`VoiceWorklet.process`, [voice-worklet.js:46–49](../apps/flutter/web/audio/voice-worklet.js#L46).
Bu, VAD kontrollü yumuşak azaltıcı/expander benzeri kapıdır; RMS tabanlı knee,
ratio ve eşik eğrisi olan genel amaçlı bir expander değildir.

| Geçiş | Örnek başına alpha | 48 kHz'de yaklaşık zaman sabiti | Hedefe kalan farkın %95'ini giderme |
| --- | --- | --- | --- |
| Açılma, iki profil | `0.015` | `1.38 ms` | `4.13 ms` |
| A kapanma | `0.00014` | `148.80 ms` | `445.76 ms` |
| B kapanma | `0.00025` | `83.32 ms` | `249.61 ms` |

Bu süreler `tau=-1/(48000*ln(1-alpha))` hesabıdır; ölçülmüş uçtan uca gecikme
değildir. Native yol 16/32 kHz girişte de kazancı 48 kHz'e çevrilen 480 örneğe
uygular. Dolayısıyla nominal 200/120 ms hangover **üstüne** kapanma rampası
gelir; “120 ms sonra ses tamamen kesilir” açıklaması doğru değildir. Taban
sıfır olmadığı için tamamen kapanma zaten yoktur. Başlangıçta `gain=1` ve
`hold=0` olduğundan ilk düşük-skorlu bloklar tabana doğru iner:
[VoiceDenoiser::Initialize:64–65](../apps/flutter/windows/audio/voice_denoiser.h#L64),
[VoiceWorklet.constructor:18](../apps/flutter/web/audio/voice-worklet.js#L18).

### 2.3. Profil seçimi gerçekten motora ulaşıyor mu?

Normal, başarılı yürütme yolunda **evet; kaynak bağlantıları mevcut**:

1. [DeviceSettings.build:65–94](../apps/flutter/lib/features/settings/views/device_settings.dart#L65)
   seçimi `AppPreferences.strongNoiseSuppression` alanına yazar. Varsayılan
   `false`: [app_preferences.dart:60–63](../apps/flutter/lib/data/models/app_preferences.dart#L60).
   `copyWith :165–167`, `toJson :247–248`, `fromJson :321–323` alanı korur.
2. [PreferencesRepository.update:33–52](../apps/flutter/lib/data/repositories/preferences_repository.dart#L33)
   belleği günceller, dinleyiciyi bildirir ve yazmaları sıraya alır.
   [LocalPreferencesService:12–14,34](../apps/flutter/lib/data/services/preferences_service.dart#L12)
   bunu origin kapsamlı SharedPreferences kaydına yazar. Tema sıfırlama ve
   içe aktarma ses seçimini korur:
   [PreferencesViewModel.reset/importTheme:28,64](../apps/flutter/lib/features/settings/view_models/preferences_view_model.dart#L28).
3. Aktif çağrıda [WorkspaceScope._audioPreferencesChanged:180–181](../apps/flutter/lib/app/dependencies.dart#L180)
   → [RemoteCallsRepository.updateAudioPreferences:39–50](../apps/flutter/lib/data/repositories/remote_calls_repository.dart#L39)
   → [LiveKitMediaService.updateAudioPreferences:210–233](../apps/flutter/lib/data/services/media/livekit_media_service.dart#L210).
   `strongNoiseSuppression` değişimi de karşılaştırmaya dahildir.
4. [replaceMicrophoneCapture:19–42](../apps/flutter/lib/data/services/media/noise/microphone_control.dart#L19)
   eski yayını kapatır, capture seçeneklerini günceller, önce açıksa yeniden
   oluşturur. [captureOptions:34–52](../apps/flutter/lib/data/services/media/livekit_media_service.dart#L34)
   `strong` değerini processor factory'ye verir. Yeni görüşme de güncel
   tercihleri constructor'da alır:
   [WorkspaceScope:128–137](../apps/flutter/lib/app/dependencies.dart#L128).
5. Windows: [WindowsVoiceFilter.init:24–39](../apps/flutter/lib/data/services/media/noise/voice_filter_native.dart#L24)
   `{trackId,strong}` gönderir → [CreateNoiseChannel handler:55–90](../apps/flutter/windows/audio/noise_channel.cpp#L55)
   atomik `Processor().strong` değerini yazar →
   [CaptureProcessor::Process:26–29](../apps/flutter/windows/audio/noise_channel.cpp#L26)
   → `VoiceDenoiser::Process(...,strong)`.
6. Web: [_WebVoiceFilter.init:36–45](../apps/flutter/lib/data/services/media/noise/voice_filter_web.dart#L36)
   → [berilyonVoiceFilter.create:27–30](../apps/flutter/web/audio/voice-filter.js#L27)
   `processorOptions.strong` → [VoiceWorklet.constructor:8](../apps/flutter/web/audio/voice-worklet.js#L8).
7. Mikrofon testinde [DeviceSettings:85–94,295–308](../apps/flutter/lib/features/settings/views/device_settings.dart#L85)
   → [DevicesViewModel.startMicTest:114–120](../apps/flutter/lib/features/settings/view_models/devices_view_model.dart#L114)
   → [WebRtcMicrophoneTest.start:92–108](../apps/flutter/lib/data/services/media/microphone_test.dart#L92)
   aynı factory ve profil değerini kullanır. Aygıt değişimi de güncel değeri
   aktarır: [DeviceSettings:241–252](../apps/flutter/lib/features/settings/views/device_settings.dart#L241).

Bu, bütün hata/yarış yollarında son seçimin gerçekten uygulandığını kanıtlamaz;
§4'te yeniden üretilen yarış ve uygulama-onayı eksikleri var. Mevcut native
status yanıtı `strong` veya uygulanmış tercih revizyonu döndürmez.

### 2.4. Görsel göstergeler bu eşikler değildir

Mikrofon testindeki bar, `WebRtcMicrophoneTest.level` içinde SDK `getStats()`
raporlarından alınan `audioLevel` değeridir; `media-source`, `outbound-rtp` ve
eski `track` türlerinde ilk uygun değer seçilir:
[microphone_test.dart:181–202](../apps/flutter/lib/data/services/media/microphone_test.dart#L181).
`DevicesViewModel` 100 ms'de bir sorgular, sayı yoksa 0 gösterir:
[devices_view_model.dart:126,140–146](../apps/flutter/lib/features/settings/view_models/devices_view_model.dart#L126).
Uygulama burada PCM üzerinden RMS veya dBFS hesaplamıyor; ölçümün filtre
öncesi/sonrası noktası cihaz üzerinde doğrulanmış değil.

Barın `%` yazısı doğrusal seviyenin `*100` gösterimidir; `>0.8` yalnız rengi
kırmızı yapar. VAD/gain ayarlamaz:
[DeviceSettings:344–356](../apps/flutter/lib/features/settings/views/device_settings.dart#L344).
Görüşmede `speaking` doğrudan `Participant.isSpeaking` bilgisinden gelir:
[LiveKitMediaService.participants:130–134](../apps/flutter/lib/data/services/media/livekit_media_service.dart#L130).
SDK `livekit_client-2.13.2/lib/src/core/room.dart:873–884`,
`Room._onSignalSpeakersChangedEvent`, sunucudan gelen speaker durumunu uygular;
bu değer uygulamadaki `hold_` sayacıyla bağlı değildir.

`audioLevel` standardı doğrusal RMS tabanlı bir seviye tanımlar; VAD olasılığı
değildir. [W3C WebRTC Stats — audioLevel/totalAudioEnergy](https://www.w3.org/TR/webrtc-stats/#dom-rtcaudiosourcestats-audiolevel).

## 3. Mevcut ses veri akışı

### 3.1. Görüşme ve medya yetkisi

```mermaid
flowchart LR
  UI[Çağrı başlat / kabul et] --> API[Rust çağrı yetkisi]
  API --> ACCESS[LiveKit endpoint + kısa ömürlü token]
  ACCESS --> ROOM[LiveKit Room / WebRTC]
  MIC[Mikrofon] --> CAP[Capture / APM]
  CAP --> DSP[RNNoise + yumuşak kısma]
  DSP --> SEND[WebRTC ses göndericisi]
  SEND --> MEDIA[LiveKit medya sunucusu]
  MEDIA --> RECEIVE[Alıcı WebRTC / decode / jitter buffer]
  RECEIVE --> OUT[Hoparlör veya kulaklık]
```

Kaynak bağlantıları: [RemoteCallsRepository._join:166–204](../apps/flutter/lib/data/repositories/remote_calls_repository.dart#L166),
[calls::media:273–291](../services/api-rust/src/calls.rs#L273),
[LiveKitMediaService.connect:152–192](../apps/flutter/lib/data/services/media/livekit_media_service.dart#L152).
DM çalarken medya servisi bile kurulmaz; API de kabul ve `active` durumunu
denetler. Bu davranış yeni ses mimarisinde korunmalıdır. Rust HTTP/WS yolu
medya DSP'si değildir; ağ üzerinden aktarılan ses LiveKit/WebRTC yolundadır.
Gerçek sunucu sürümü/topolojisi ve TURN/ağ rotası bu incelemede ölçülmedi.

### 3.2. Windows capture yolu

1. LiveKit SDK `LocalAudioTrack.create` → `LocalTrack.createStream` mikrofon
   stream'ini oluşturur; sonra processor'ı başlatır. SDK
   `livekit_client-2.13.2/lib/src/track/local/audio.dart:187–214`.
2. Native capture seçenekleri SDK üzerinden flutter_webrtc'ye gider. SDK
   `.../lib/src/track/options.dart:434–447` AEC/NS/AGC/HPF optional bayraklarını
   üretir. Flutter plugin
   `flutter_webrtc-1.6.3/common/cpp/src/flutter_media_stream.cc:197–206`,
   `GetUserMedia` akışında bunları `RTCAudioOptions` alanlarına eşler.
3. `CreateNoiseChannel` mevcut plugin `audio_processing()` nesnesine
   `SetCapturePostProcessing` bağlar:
   [noise_channel.cpp:80–90](../apps/flutter/windows/audio/noise_channel.cpp#L80).
   İkinci mikrofon yakalama veya ikinci bağımsız APM kurulmaz. Plugin APM'yi
   kendi factory'sinden alır: SDK
   `flutter_webrtc-1.6.3/common/cpp/src/flutter_webrtc_base.cc:82–87`.
4. [CaptureProcessor::Initialize/Reset:15–24](../apps/flutter/windows/audio/noise_channel.cpp#L15)
   callback hızını ve kanal sayısını alır. `VoiceDenoiser` 16/32/48 kHz'de
   sırasıyla 160/320/480 örneklik 10 ms blok kabul eder; 16/32 kHz
   48 kHz'e çıkarılıp işlenir, sonra geri çevrilir:
   [voice_denoiser.h:60–95](../apps/flutter/windows/audio/voice_denoiser.h#L60).
5. Custom buffer `float*`; uygulama bunu signed-16 PCM ölçeğinde
   `[-32768,32767]` float örnekler olarak ele alır. Bu, mikrofonun fiziksel
   bit derinliğinin 16 olduğu iddiası değildir. Üçüncü taraf callback başlığı
   yalnız pointer/frame arayüzünü bildirir: SDK
   `flutter_webrtc-1.6.3/third_party/libwebrtc/include/rtc_audio_processing.h:10–17`.
   Kullanıcı aygıtındaki gerçek örnek ölçeği gözlenmedi; normalleştirilmiş
   APM public float API'siyle custom internal buffer karıştırılmamalıdır.
6. RNNoise → yumuşak kazanç → aynı buffer'a geri yazma → SDK göndericisi.
   [WindowsVoiceFilter.processedTrack:22](../apps/flutter/lib/data/services/media/noise/voice_filter_native.dart#L22)
   `null` döndürür çünkü işlem yerindedir; “işlem yok” anlamına gelmez.

`VoiceResampler` 32 tap, durumunu bloklar arasında tutan causal sinc
dönüştürücüdür: [Configure/Process:14–44](../apps/flutter/windows/audio/voice_denoiser.h#L14).
`bands` argümanı uygulamada kullanılmıyor; tam bant/kanal sözleşmesinin SDK
binary sürümüyle uyumu hedef Windows'ta test edilmelidir. Güncel upstream
adapter tam bant `audio->channels()[0]` kullanıyor; bu yardımcı kanıttır,
kurulu Windows binary'sinin ölçümü değildir:
[libwebrtc CustomProcessingAdapter](https://github.com/webrtc-sdk/libwebrtc/blob/main/src/rtc_audio_processing_impl.cc).

### 3.3. Web capture yolu

[VoiceCaptureOptions.toMediaConstraintsMap:27–38](../apps/flutter/lib/data/services/media/noise/voice_capture_options.dart#L27)
modern constraint'lerle mono ve 48 kHz ister; bunlar aygıtın kesin fiziksel
formatı değil, tarayıcıya verilen taleptir. RNNoise açıkken NS ve
voiceIsolation kapatılır; AEC ve AGC bağımsız tercihler olarak korunur.
[berilyonVoiceFilter.create:7–16](../apps/flutter/web/audio/voice-filter.js#L7)
aynı tercihleri yeniden uygulayıp 48 kHz AudioContext oluşturur.

```text
Capture MediaStreamTrack
  → tarayıcı AEC / isteğe bağlı AGC
  → MediaStreamAudioSourceNode
  → AudioWorkletNode: Float32 [-1,1] → *32768
  → 480 örneklik RNNoise + gate → /32768
  → MediaStreamAudioDestinationNode
  → işlenmiş MediaStreamTrack → LiveKit/WebRTC göndericisi
```

Kanıt: [voice-filter.js:25–44](../apps/flutter/web/audio/voice-filter.js#L25),
[voice-worklet.js:30–53](../apps/flutter/web/audio/voice-worklet.js#L30),
[_WebVoiceFilter.init:36–45](../apps/flutter/lib/data/services/media/noise/voice_filter_web.dart#L36).
SDK `LocalTrack.setProcessor`, `.../track/local/local.dart:357–375`,
işlenmiş track varsa onu `mediaStreamTrack` olarak seçer; `Track.setProcessedTrack`,
`.../track/track.dart:237–239`, orijinal stream listesini değiştirmez.

Web Audio render blokları 128 örnek (48 kHz'de yaklaşık 2,67 ms), RNNoise
blokları 480 örnektir. Kod giriş/çıkış için 2048 float halka tampon kullanır;
çıkış sayacı başlangıçta 480 ileridedir, yani 10 ms sıfır rezervi vardır:
[VoiceWorklet.constructor:14–18](../apps/flutter/web/audio/voice-worklet.js#L14).
2048 örnek kapasite yaklaşık 42,67 ms'dir; bu kapasitenin tamamı her zaman
gecikmeye ekleniyor demek değildir. Döngü `output.length` ile çalışır.
[W3C Web Audio — rendering](https://www.w3.org/TR/webaudio-1.0/#rendering-loop).

### 3.4. Kodek, gönderme ve alma

Uygulama `RoomOptions` içinde özel bir audio codec/bitrate/ptime belirtmiyor:
[LiveKitMediaService.connect:157–163](../apps/flutter/lib/data/services/media/livekit_media_service.dart#L157).
SDK'da `AudioPublishOptions` varsayılanları `dtx=true`, `red=true`,
`preConnect=false`: `livekit_client-2.13.2/lib/src/options.dart:503–528`.
`LocalParticipant._publishAudioTrack`, `.../participant/local.dart:173–176`,
encoding verilmezse `AudioEncoding.presetMusic` kullanır; bu preset üst sınırı
48.000 bit/s'dir: `.../types/audio_encoding.dart:63–68`.
Bu **gerçek zamanlı sabit bitrate ölçümü değildir**.

SDK Opus'u codec tercihlerinde öne alır:
`Engine.setPreferredCodec`, `.../core/engine.dart:1722–1737`.
Standart WebRTC de Opus desteği ister:
[RFC 7874 §3](https://www.rfc-editor.org/rfc/rfc7874.html#section-3).
Ancak gerçek görüşmede seçilen codec, kanal, clock rate, RTP paket süresi ve
bitrate burada SDP/`getStats` ile gözlenmedi. “Her görüşme kesin 48 kHz mono
48 kbps Opus/20 ms paket” iddiası doğrulanmış değildir. DSP'nin 10 ms frame'i
RTP paket süresiyle aynı kavram değildir.

Alım, decode ve jitter buffer SDK/WebRTC'ye bırakılmıştır. Uygulama uzak
mikrofon track'lerini listeler ve dinleyenin ses seviyesini uygular:
[LiveKitMediaService:62–81](../apps/flutter/lib/data/services/media/livekit_media_service.dart#L62),
[participant_volume_native.dart:5–8](../apps/flutter/lib/data/services/media/participant_volume_native.dart#L5).
Windows'ta %200'e kadar uzak kişi ses ayarı **mikrofon giriş kazancı değildir**.
İkinci bir uygulama RNNoise receive filtresi bu yolda bulunmadı.

### 3.5. Mikrofon testi ve yaşam döngüsü

[WebRtcMicrophoneTest.start:113–156](../apps/flutter/lib/data/services/media/microphone_test.dart#L113)
iki yerel PeerConnection kurar, ICE adaylarını eşler ve işlenmiş mikrofon
track'ini sender'a ekler. Boş `iceServers` listesi kullanır; uygulama API'sine
ve LiveKit odasına katılmaz. Webde remote track renderer'a, native'de remote
track'in etkinlik durumuna bağlanır. Bu, codec/yerel bağlantı yolunu da
içerdiğinden ham PCM'nin gecikmesiz doğrudan dinlenmesi değildir.

Yeni dalda sender'ın kaynağı `mediaStreamTrack`tir:
[microphone_test.dart:142–145](../apps/flutter/lib/data/services/media/microphone_test.dart#L142).
Önceki `6fefd9a` kaynağında `mediaStream.getAudioTracks()` kullanılıyordu;
webde ham track'i seçen bu hata yerel adayda zaten giderilmişti. Windows
yerinde işlem yaptığı için bu bulgu kullanıcının Windows gürültü şikâyetinin
kanıtlanmış nedeni değildir.

Mute/aygıt/profil değişimi sıraya alınır ve gerektiğinde yayın tekrar kurulur:
[microphone_control.dart:5–42,48–61](../apps/flutter/lib/data/services/media/noise/microphone_control.dart#L5),
[LiveKitDevicesService._apply:146–158](../apps/flutter/lib/data/services/media/livekit_devices_service.dart#L146).
Bu yaklaşım SDK restart'ında processor kaybetme riskini azaltır; her profil
değişiminin kusursuz kesintisiz olacağı anlamına gelmez. Görüşme öncesi test
kapatılır: [WorkspaceScope:135–137](../apps/flutter/lib/app/dependencies.dart#L135).
Test başlatma da `updatesRepository.blocked` durumuyla korunur:
[AppDependencies:82–85](../apps/flutter/lib/app/dependencies.dart#L82).

### 3.6. Aynı ses iki kez işleniyor mu?

Normal uygulama politikasında RNNoise açıkken WebRTC NS, typingNoiseDetection
ve bağımsız HPF bayrağı kapatılıyor; voiceIsolation da false:
[captureOptions:37–51](../apps/flutter/lib/data/services/media/livekit_media_service.dart#L37),
[WebRtcMicrophoneTest.start:96–108](../apps/flutter/lib/data/services/media/microphone_test.dart#L96),
[voice-filter.js:9–15](../apps/flutter/web/audio/voice-filter.js#L9).
AEC ve isteğe bağlı AGC yine işliyor. RNNoise sonrasındaki gate bilinçli ikinci
bir **kazanç katmanı**; ikinci RNNoise modeli değildir. Encoder DTX/VAD ile
LiveKit konuşma göstergesi de farklı görevlerdir; yalnız varlıkları çifte
gürültü filtresi kanıtı değildir.

Yüksek geçiren işlem açısından daha ince bir durum var: RNNoise kendi
`rnn_biquad` yüksek geçiren filtresini kullanır:
[rnnoise_process_frame, denoise.c:469–471](../apps/flutter/third_party/rnnoise/src/denoise.c#L469).
WebRTC AEC bazı sürümlerde kendi HPF'sini zorlayabilir; güncel upstream APM
`echo_canceller.enforce_high_pass_filtering` alanını içerir:
[APM Config](https://webrtc.googlesource.com/src/+/refs/heads/main/api/audio/audio_processing.h).
Dolayısıyla uygulamanın HPF isteğinin false olması, bütün donanım/SDK hattında
tek HPF bulunduğunu kanıtlamaz. Sürücü APO'su, USB mikrofon DSP'si ve işletim
sistemi geliştirmeleri de kaynak depodan doğrulanamaz. Gerçek etkin zincir
tanılamayla görülmelidir. Kesin doğrulanmış bir çift RNNoise/çift NS çalışması
bulunmadı.

## 4. Tespit edilen hatalar

### H-01 — Test yeniden başlatılırken son profil seçimi kaybolabiliyor

**Durum: yeniden üretildi. Öncelik: P1.**

`DevicesViewModel.restartMicTest` yalnız `_testingMic==true` ise çalışır
([devices_view_model.dart:70–86](../apps/flutter/lib/features/settings/view_models/devices_view_model.dart#L70)).
Ancak `_stop` temizliğin başında bu değeri false yapar ve sonra asenkron
`session.close()` bekler ([aynı dosya:164–172](../apps/flutter/lib/features/settings/view_models/devices_view_model.dart#L164)).
Bu sıradaki ikinci `restartMicTest` erken döner. UI de `isTestingMic` kontrolü
nedeniyle yeni seçimi hiç restart'a vermeyebilir
([DeviceSettings:85–94](../apps/flutter/lib/features/settings/views/device_settings.dart#L85)).

Yeniden üretim: test A ile açıldı → kapanışı bekletilen B isteği yapıldı →
bekleme sırasında A istendi → kapanış tamamlandı. Yakalama kayıtları
`[false,true]` oldu; en son istenen `false` uygulanmadı. Geçici test uygulama
dosyalarının dışında çalıştırıldı; gerçek mikrofon/API kullanılmadı.
Sonuç, bütün normal profil geçişlerinin bozuk olduğu değil, belirli yarış
koşulunda UI seçimi ile motorun ayrışabildiğidir.

### H-02 — İstenen tercih ile başarıyla uygulanmış tercih ayrılmıyor

**Durum: kaynakta doğrulanan hata yolu; donanımda hata enjeksiyonu yapılmadı. P1.**

[LiveKitMediaService.updateAudioPreferences:211–226](../apps/flutter/lib/data/services/media/livekit_media_service.dart#L211)
önce eşitlik kontrolü yapıyor, sonra `audioPreferences=preferences` atayıp
asenkron yeniden yakalama işlemini bekliyor. Bu işlem hata verirse kayıt
başarıyla uygulanmış gibi yeni değerde kalıyor. Aynı değerle tekrar çağrı
eşitlik kontrolünde atlanabiliyor. Repository hata gösteriyor
([RemoteCallsRepository:39–49](../apps/flutter/lib/data/repositories/remote_calls_repository.dart#L39)),
ancak `desired/applied/failed` ayrımı veya geri alma yok. Bu, ayar seçiminin
saklanmasını ses motorunun onayı saymayı engeller.

### H-03 — Native hazır bilgisi gerçek işlenen blokları doğrulamıyor

**Durum: kaynakta doğrulanan tanılama/arıza iletim açığı. P1.**

[CaptureStatus::Set:9–15](../apps/flutter/windows/audio/capture_status.h#L9)
hazır durumunu başlatma ve mono kanal koşulundan çıkarıyor.
[CaptureProcessor::Process:26–30](../apps/flutter/windows/audio/noise_channel.cpp#L26)
`VoiceDenoiser::Process` dönüşünü yok sayıyor; count yanlışsa DSP false dönebilir
([voice_denoiser.h:75–76](../apps/flutter/windows/audio/voice_denoiser.h#L75))
veya callback hiç gelmeyebilir. Status'ta başarılı blok sayısı, son callback
zamanı, hatalı blok sayısı ve uygulanmış profil yok
([noise_channel.cpp:72–78](../apps/flutter/windows/audio/noise_channel.cpp#L72)).
Bu nedenle `ready=true`, “ölçülmüş biçimde ses filtreleniyor” kanıtı değildir.
Kullanıcının aygıtında callback'in eksik/yanlış olduğu bu incelemede gösterilmedi.

### H-04 — Web processor'ın sonradan arızalanması Dart'a taşınmıyor

**Durum: kaynakta doğrulanan hata iletim açığı; gerçek WASM arızası tetiklenmedi. P1.**

[berilyonVoiceFilter.create:32–44](../apps/flutter/web/audio/voice-filter.js#L32)
`onprocessorerror` olayını başlangıç Promise'inin `reject` fonksiyonuna bağlar.
Promise `ready` ile tamamlandıktan sonraki `reject` onun sonucunu değiştirmez.
Dönen handle yalnız `track/destroy` içerir; Dart adaptöründe çalışma zamanı
arıza aboneliği yok:
[voice_filter_web.dart:14–16,36–55](../apps/flutter/lib/data/services/media/noise/voice_filter_web.dart#L14).
Başlatma hatası ele alınıyor, fakat sonradan hata sessiz/bozuk medya gibi
kalabilir. Bunu Windows şikâyetinin nedeni olarak yorumlamayın.

### Giderilmiş tarihsel hata

Web loopback'in ham track'i kullanması önceki +56 kaynakta vardı, analiz edilen
`df26739` adayında düzeltilmiş durumda. Kanıt ve sınırı §3.5'te. Şu anda açık
bir Windows filtre atlama hatası gibi listelenmemelidir.

### Hata olarak adlandırılmayan mevcut tasarım eksikleri

Kullanıcı kontrollü manuel/otomatik hassasiyet, açık pre-roll, ayarlanabilir
hangover, Push-to-Talk, uygulama düzeyinde noise-floor tahmini, filtrelenmiş PCM
dBFS ölçümü ve DSP/network performans paneli bulunmadı. Bu sonuç audio
capture/gate, ViewModel, modeller ve runner'daki ilgili yolların taranmasına
dayanır; üçüncü taraf motorun dahili VAD/AGC/jitter istatistikleri de yok demek
değildir. İlgili mevcut noktalar:
[VoiceDenoiser::Process:75–95](../apps/flutter/windows/audio/voice_denoiser.h#L75),
[VoiceWorklet.process:24–55](../apps/flutter/web/audio/voice-worklet.js#L24),
[DeviceSettings:44–145](../apps/flutter/lib/features/settings/views/device_settings.dart#L44),
[WebRtcMicrophoneTest.level:181–202](../apps/flutter/lib/data/services/media/microphone_test.dart#L181).

## 5. Performans ve gecikme riskleri

Bu bölümdeki etkilerin çoğu risk/ölçüm ihtiyacıdır; donanımda gerçekleştiği
iddia edilmiyor.

| Risk | Kod kanıtı / sınır | Değerlendirme |
| --- | --- | --- |
| İlk hecenin zayıflaması | Gate mevcut skora göre mevcut çıkışa uygulanıyor; açık bir onset pre-roll yok. [voice_denoiser.h:81–92](../apps/flutter/windows/audio/voice_denoiser.h#L81), [voice-worklet.js:41–49](../apps/flutter/web/audio/voice-worklet.js#L41) | Kapalı durumdan düşük/kararsız VAD ile başlayan ünsüzler kısılabilir; yüksek açılış eşiği bunu artırabilir. 1,38 ms kazanç zaman sabiti, VAD kararının gecikmesini geri alamaz |
| Cümle sonunun zayıflaması | Sabit 12/20 blok sayaç + ayrı kapanma rampası | Yeterli VAD alamayan kısık kuyruklar zayıflayabilir; hangover ve release bağımsız ölçülmeli |
| Sürekli açılıp kapanma | A'da ayrı eşik yok; B'de 0,65/0,35 histerezis var | Sayaç ve yumuşatma yardımcı, tüm konuşma/gürültüler için garanti değil |
| Klavyenin konuşma sayılması | VAD tek sigmoid skor; ayrı klavye sınıflandırıcısı yok | P yüksekse iki profil de hedefi 1 yapar. Konuşma sırasında klavyeyi gate ile seçerek ayırmak mümkün değildir; NS yeteneği gerekir |
| Gürültünün yükselmesi | AGC kullanıcıya açık; [captureOptions:47](../apps/flutter/lib/data/services/media/livekit_media_service.dart#L47) | Etkin AGC, gate/noise-floor gözleminin seviyesini değiştirebilir. Varsayılan kapalı; açık kombinasyon ayrıca denenmeli |
| Ses renginin/anlaşılabilirliğin bozulması | RNNoise bant kazançları + ek geniş bant kazanç, [denoise.c:476–492](../apps/flutter/third_party/rnnoise/src/denoise.c#L476) | Daha az çıkış enerjisi tek başına daha iyi konuşma anlamına gelmez; sessizlik üreten bir sistem kalite testi sayılmamalı |
| İşleme CPU yükü | C++ Process sabit diziler kullanır; 16/32 kHz'de iki 32-tap resampler, [voice_denoiser.h:14–44,69–71](../apps/flutter/windows/audio/voice_denoiser.h#L14) | Uygulama callback'inde I/O/yeni heap tahsisi görünmüyor; bütün SDK'nin kilitsiz olduğu söylenemez. Resampling ve RNN maliyeti cihazda p95/p99 ölçülmeli |
| Optimizasyon farkları | [RNNoise CMake:3–14](../apps/flutter/third_party/rnnoise/CMakeLists.txt#L3), basit `/O2` veya `-O2`; açık runtime SIMD dispatch seçeneği burada tanımlı değil | Hedef CPU/build backend'i ölçülmeden yavaş veya yeterince hızlı denemez |
| Paket kaybı/jitter | Alım SDK'de; uygulama canlı network stats toplamıyor | Fan sesi şikâyetiyle ağ kopmasını karıştırmamak için loss/concealment/jitter/RTT ayrı kaydedilmeli |
| Profil/aygıt geçişinde kısa kopma | [replaceMicrophoneCapture:24–40](../apps/flutter/lib/data/services/media/noise/microphone_control.dart#L24), unpublish/recreate | Tasarım gereği yeniden başlatma; süresi ölçülmedi. Sık VAD/PTT geçişinde bu yöntem kullanılmamalı |
| Unsupported formatta ilk yayın | `WindowsVoiceFilter.init` attached kabul eder; ready kontrolü `onPublish`tedir [voice_filter_native.dart:28–39,53–77](../apps/flutter/lib/data/services/media/noise/voice_filter_native.dart#L28) | SDK `LocalParticipant._publishAudioTrack :221–242` göndericiyi/negotiation'ı `processor.onPublish` öncesinde kurar. İlk filtresiz paket olasılığı test edilmeden fail-closed garantisi verilmemeli |

RNNoise içinde 20 ms analiz penceresi, önceki spektrum ve overlap/synthesis
geçmişi bulunur:
[denoise.h:31–33](../apps/flutter/third_party/rnnoise/src/denoise.h#L31),
[rnn_frame_analysis:332–339](../apps/flutter/third_party/rnnoise/src/denoise.c#L332),
[frame_synthesis:400–406](../apps/flutter/third_party/rnnoise/src/denoise.c#L400),
[rnnoise_process_frame:492–499](../apps/flutter/third_party/rnnoise/src/denoise.c#L492).
Bu geçmişler uygulamanın VAD başlangıcını geriye alan pre-roll özelliği değildir.
Model gecikmesi/VAD skoru ile çıkış örneklerinin zaman hizası korelasyonla
ölçülmelidir; yalnız `480/48000=10 ms` hesabı bütün DSP gecikmesini vermez.

| Gecikme bileşeni | Koddan görülen | Ölçülmeyen |
| --- | --- | --- |
| Native capture | 10 ms custom bloklar; 16/32 kHz için dönüştürme | Windows sürücü/aygıt capture tamponu, gerçek callback ritmi |
| Resampler | Her dönüştürücüde 16 giriş örneği olarak belgelenmiş causal gecikme | İki aşamanın gerçek zincirdeki toplam grup gecikmesi |
| RNNoise | Analiz/sentez ve geciktirilmiş spektrum | Modelin toplam gecikmesi ve skorun hizası |
| Web köprü | Başlangıçta ek 480 örneklik çıkış rezervi; render quantum | Tarayıcı capture/AudioContext köprüsü, gerçek underrun sayısı |
| Encoder / taşıma / alıcı | WebRTC/LiveKit'ye bırakılmış | ptime, codec lookahead, network/relay, jitter buffer, playout |

200/120 ms hangover, sürekli akan bütün sese eklenen 200/120 ms oynatma
gecikmesi değildir; gate'in ne zaman kısmaya başlayacağını belirler.
Uçtan uca ses gecikmesi veya tek yön ağ süresi RTT/2 ile doğrulanmış sayılmaz.

## 6. Discord benzeri önerilen mimari

Buradaki “Discord benzeri” kullanıcı davranışını hedefler. Discord'un kapalı
kaynak DSP iç sırası, VAD modeli veya sabitleri kopyalanmış/doğrulanmış değildir.
Resmî ürün belgesi otomatik/manuel hassasiyet, Voice Activity, Push-to-Talk ve
PTT bırakma gecikmesini açıklar:
[Discord Voice Input Modes](https://support.discord.com/hc/en-us/articles/211376518-Voice-Input-Modes-101-Push-to-Talk-Voice-Activated).
Aşağıdaki tasarım Berilyon için öneridir; uygulanmış özellik değildir.

### 6.1. Var olan motoru koruyan tek işleme zinciri

```mermaid
flowchart TD
  UI[Flutter ayarları / PTT olayları] --> CFG[Revizyonlu desired / applied kontrolü]
  CFG --> POLICY[Ses iş parçacığında atomik politika]
  MIC[Mikrofon / mevcut WebRTC capture] --> APM[Mevcut APM: AEC + tek isteğe bağlı AGC]
  REF[Uzak sesin WebRTC render referansı] --> APM
  APM --> NS[Tek NS sağlayıcısı: RNNoise veya platform NS]
  NS --> PROBE[Ölçüm: seviye + VAD skoru + frame zamanı]
  PROBE --> HISTORY[Sınırlı ve zaman damgalı pre-roll]
  PROBE --> DECISION[Manuel veya otomatik hassasiyet + histerezis]
  POLICY --> DECISION
  DECISION --> ENVELOPE[Hangover + tek gate envelope]
  HISTORY --> GATE[PCM üzerinde gate]
  ENVELOPE --> GATE
  GATE --> SEND[Mevcut WebRTC encoder / sender]
  PROBE --> METRICS[Az sıklıkta toplulaştırılmış tanılama]
  GATE --> METRICS
  METRICS --> METER[Flutter seviye / kalite göstergesi]
```

APM zaten bağımlılık zincirinin parçasıdır; ikinci bir APM veya bağımsız
mikrofon capture eklenmemeli. AEC/AGC için mevcut WebRTC kullanılmalı. NS için
RNNoise **veya** motor NS seçilmeli; üst üste iki NS varsayılan yapılmamalı.
AEC bir render referansı gerektirir; RNNoise yankı engelleyicinin yerini almaz.
APM'nin işlevleri ve yaklaşık 10 ms PCM arayüzü resmî header'da tanımlıdır:
[WebRTC AudioProcessing](https://webrtc.googlesource.com/src/+/refs/heads/main/api/audio/audio_processing.h).
Bu güncel API'nin bütün alanlarının kilitli Flutter wrapper'da erişilebilir
olduğu varsayılmamalıdır; mevcut wrapper yalnız custom işlem kancalarını açıyor.

Mevcut native kanca post-processing olduğundan AGC'nin iç sırada yerini Dart'tan
keyfî değiştiremeyiz. İlk tasarım aynı kancada ölçüm yapmalı; AGC açıkken
noise-floor tahmini aynı ölçüm noktasından yapılmalı ve kazanç/aygıt değişiminde
yeniden uyarlanmalı. Yeni bağımsız AGC ekleyerek sıralama sorunu çözülmemeli.

### 6.2. Kontrol modeli ve gerçek zamanlı durum makinesi

Önerilen politika verisi, mevcut tercih mimarisine eklenebilir:
`inputMode`, `sensitivityMode`, `manualThresholdDbfs`, `vadOn/vadOff`,
`hangoverMs`, `attackMs`, `releaseMs`, `residualGain`, `preRollMs`,
`nsProvider/profile`, `aecEnabled`, `agcEnabled`, `revision`.
Bunların hepsi bugün mevcut değildir; mevcut boolean'lar geriye uyumlu
taşınmalı, birimleri adlarında/sözleşmede açık olmalıdır.

Önerilen işleme durumları `Closed → Candidate → Active → Hangover → Releasing`
ve ayrı `Muted / PttClosed / Fault` durumlarıdır. Skorun tek kareli sıçramaları
aday süresi/kararlılık kontrolünden geçebilir. Açma eşiği kapama eşiğinden
yüksek tutulur; süreler örnek sayısı veya zaman damgasıyla yürütülür. Sayılar
mikrofon/konuşma veri kümesiyle ayarlanmalıdır; mevcut 0,65/0,35 değerleri
genel optimum kabul edilmemelidir.

`desiredRevision` UI seçimini, `appliedRevision` ses motorunun gerçekten
işlediği ayarı göstermeli; hata/format/status ayrı saklanmalıdır. Native
frame sınırında atomik snapshot, webde Worklet mesajı + ack kullanılabilir.
Hızlı ayar değişikliklerinde yalnız en son istek uygulanmalı. Profilin yalnız
gate parametreleri değişiyorsa mevcut RNNoise state'i korunarak canlı
güncelleme düşünülebilir; NS sağlayıcısı/aygıt değişikliği ayrı ve sıralı
restart olarak kalmalıdır. Önce H-01/H-02 çözülmeden yeni slider eklenmemeli.

### 6.3. Manuel ve otomatik hassasiyet

Manuel hassasiyet bir **seviye eşiği** olarak tanımlanmalı; VAD skoru slider'ı
ses seviyesi slider'ı diye gösterilmemeli. Aynı ölçüm noktasında normalize PCM
için `RMS=sqrt(sum(x²)/N)`, `dBFS=20*log10(max(RMS,epsilon))` hesaplanabilir.
S16-ölçekli float önce 32768'e bölünür; sessizlik için floor gösterimi kullanılır.
Peak/clipping ve RMS ayrı tutulur. Bu formüller mevcut uygulama hesabı değil,
önerilen ölçüm sözleşmesidir.

Otomatik modda gürültü tabanı yalnız güvenilir konuşmasız pencerelerden,
örneğin sağlam bir alt yüzde/quantile veya sınırlı takipçiyle tahmin edilebilir.
Konuşma, impulsif tuş sesi, aygıt değişimi ve AGC geçişlerinde öğrenme
durdurulmalı/sınırlandırılmalıdır. Açma seviyesi gürültü tabanı + marj,
kapama seviyesi daha düşük marj olabilir. VAD ve seviye kanıtlarının nasıl
birleştirileceği testle seçilmeli; koşulsuz sert AND düşük sesli konuşmayı,
koşulsuz OR ise klavyeyi yanlış açabilir. Gürültü tabanının sessiz konuşmayı
öğrenmesi de önlenmelidir.

### 6.4. Pre-roll, hangover ve soft gate

Başlangıç için 20–60 ms aralığında **aday** pre-roll değerlendirilebilir;
nihai değer gecikme bütçesi ve hece korunumu ölçümüyle seçilmelidir. Tampon,
işlenmiş PCM ve VAD kararının zaman damgasıyla hizalanır. Geç karar sonrası
ilk heceyi korumak için sesi sabit geciktirmek gerekebilir; geçmişi normal
oynatma hızında gönderirken sıfır ek gecikme iddia edilmemelidir. Geçmiş
örnekler hızlandırılarak/çoğaltılarak RTP'ye yığılmamalıdır. Mevcut model ve
Worklet rezerviyle üst üste gereksiz tampon eklenmemelidir.

Hangover, attack, release ve floor ayrı parametreler olmalı. Aynı gate hem
VAD kararını hem envelope'u yönetmeli; mevcut gate'in üstüne ikinci bir kapı
eklenmemeli. VAD kapısının nonzero floor'u kullanıcı mute/PTT gizlilik kapısı
olarak kullanılmamalıdır: mute ve PTT kapalı durumda uygun noktada kesin
sıfır/gönderim engeli, kullanıcı mute'unda mevcut capture kapatma davranışı
korunmalıdır.

### 6.5. Push-to-Talk

PTT bas/bırak olayları Flutter/native kontrol yolundan DSP durumuna ulaşmalı;
her tuş geçişinde unpublish/getUserMedia yapılmamalı. PTT bırakma beklemesi
konuşma VAD hangover'ından bağımsız olmalıdır. PTT öncesinde veya mute sırasında
birikmiş pre-roll sonradan gönderilmemeli. Fokus kaybı, tuş bırakma olayının
kaçması, kilit ekranı ve çağrı bitişi fail-closed davranmalıdır.

Windows global kısayol ile yalnız uygulama odaklı kısayol ayrı yeteneklerdir;
runner'da hazır PTT/global hotkey yolu bulunmadı. Tarayıcıda sayfa odağı dışı
kısayol garantisi verilmemeli. PTT'de capture açık tutulacaksa bu davranış
izin/mahremiyet arayüzünde açık olmalı; kullanıcı mute'u ile aynı sayılmamalıdır.

### 6.6. Mikrofon testi, ölçüm ve performans

Test ve çağrı aynı capture-policy builder'ını ve DSP adaptörlerini kullanmalı.
Mevcut iki yerde kurulan `AudioCaptureOptions` bugün uyumlu olsa da yeni
parametrelerle ayrışma riski var. Test modunda aynı işlenmiş output yerel
loopback'e; çağrıda sender'a bağlanmalı. Ağ ölçümü için ayrıca gerçek iki uçlu
çağrı gerekir.

Flutter'a ham PCM taşımadan, sınırlı aralıklarla `pre/post level`, VAD skoru,
gate durumu/kazancı, noise floor, format, applied revision ve hata sayacı
aktarılabilir. DSP callback süresi, blok deadline kaçırma, FIFO doluluğu,
underflow/overflow ve callback aralığı ses iş parçacığında ucuz sayaçlarla
toplanmalı; callback'te log/JSON/dosya I/O yapılmamalıdır.

Ağ/codec için `codecId`, bitrate, packetsLost, jitter, RTT, jitter-buffer ve
concealment sayaçları SDK `getStats` üzerinden değerlendirilir. Kümülatif
sayaçlar fark/zaman ile raporlanmalı; desteklenmeyen alan sıfır başarı gibi
gösterilmemelidir. [W3C WebRTC Stats](https://www.w3.org/TR/webrtc-stats/).
W3C'deki remote decode `totalProcessingDelay`, uygulamanın yerel RNNoise CPU
süresi değildir; yerel callback ayrı ölçülmelidir.

## 7. Mevcut sistemle karşılaştırma

| İstenen yetenek | Bugünkü kaynak | Önerilen değişiklik / mevcut bileşenin sahibi |
| --- | --- | --- |
| Manuel mikrofon hassasiyeti | Yok; iki VAD profili var | Birimi açık dBFS eşiği; DSP karar politikası |
| Otomatik hassasiyet | Uygulama noise-floor denetleyicisi yok | Aynı ölçüm noktasından sağlam tahmin; RNNoise VAD'i yeniden kullan |
| Histerezisli VAD | Güçlü'de var, Dengeli'de tek eşik | Parametreli durum makinesi; modelin yerine ikinci DNN kurma |
| Pre-roll | Açık onset pre-roll yok; yalnız DSP/Worklet geçmişleri var | Zaman damgalı bounded geçmiş, ölçülmüş ek gecikme |
| Ayarlanabilir konuşma sonu | 200/120 ms sabit | Hangover ve release ayrı, açık birimler |
| Soft gate | Gerçek PCM kazancı var | Mevcut envelope'u geliştir; ikinci gate ekleme |
| Ortama uyum | RNNoise model state'i var; uygulama eşiği sabit | Kalibrasyon/noise-floor denetimi; AGC etkisini izle |
| Noise suppression | RNNoise veya platform NS mevcut | Tek sağlayıcı; gerçek konuşma/gürültüyle kalite değerlendirmesi |
| Echo cancellation | WebRTC tercihi mevcut | Mevcut APM/render referansını koru; ikinci AEC yok |
| AGC | WebRTC tercihi mevcut, varsayılan kapalı | Mevcut AGC'yi doğrula; ek otomatik gain döngüsü yok |
| Push-to-Talk | Yok; mute/unpublish var | Gerçek zamanlı PTT kontrolü; capture yaşam döngüsünden ayır |
| Mikrofon test/seviye | Yerel peer loopback + SDK linear audioLevel | Filtre öncesi/sonrası açık ölçüm, ilk audio frame doğrulaması |
| Performans ölçümü | DSP/network dashboard ve callback histogramı yok | Düşük maliyetli toplulaştırma + SDK stats |

Mevcut column'un kod dayanakları §1–§3'teki dosya/satırlardır; “yok” bilgisi
özellikle uygulama katmanını tarif eder. Codec motorunun kendi jitter buffer,
VAD, DTX, PLC veya dahili AGC'sini yeniden yazmak önerilmiyor.

## 8. Önceliklendirilmiş geliştirme planı

Bu plan sonraki geliştirme içindir; bu analiz turunda uygulanmadı.

| Öncelik | İş | Tamamlanma ölçütü |
| --- | --- | --- |
| P0 | Kurulu Windows kaynak/build kimliğini ve gerçek pipeline formatını doğrula | Hangi commit/profilin çalıştığı, callback rate/channels/ölçek ve başarılı frame sayısı kanıtlı; önceki +56 ile yerel aday karışmıyor |
| P1 | H-01 hızlı seçim yarışı ve H-02 desired/applied ayrımını düzelt | Yavaş close/start/store sırasında en son seçim uygulanır; hata ve retry gerçek motor durumunu gösterir |
| P1 | H-03 native işleme ve H-04 web runtime arıza bildirimini tamamla | İşlenmeyen/bozuk stream hazır gösterilmez; profil revision/ack ve hata kullanıcıya ulaşır |
| P1 | Gürültü yanında konuşma korunumu kabul setini kur | Kısık başlangıçlar/sonlar, fan/gerçek klavye, konuşma+klavye için ayrı ölçümler ve dinleme kabulü |
| P2 | Tek capture-policy ve ölçüm sözleşmesi tasarla | Test/çağrı ayarları aynı; dBFS/VAD/gain/format açık; kaynak ve medya lifecycle'ı korunur |
| P2 | Histerezis, hangover/release ve bounded pre-roll'u birlikte değerlendir | İlk hece korunumu ile ek gecikme dengesi ölçülmüş; iki kat gate veya ikinci NS yok |
| P2 | Manuel hassasiyet ve kalibrasyonlu otomatik eşik | Sessiz konuşmayı öğrenmeyen, AGC ve aygıt değişimine dayanıklı politika |
| P3 | PTT ve platform kısayolları | Tuş/fokus/oturum/mute sınırlarında ses sızıntısı yok; pre-press ses gönderilmiyor |
| P3 | Kullanıcı tanılama paneli ve süreli dayanıklılık | Callback p95/p99, kesinti, loss/jitter/concealment raporu; iki cihazda 30–60 dakika kabul |

RNNoise modelini/paket sürümlerini değiştirmek ilk adım olmamalıdır. Önce
çalışan sürüm, işleme yolu ve uygulanan ayar doğrulanmalı; yalnız gerçek kalite
kabulü yetersiz kalırsa alternatif sağlayıcı/model ayrı deney olarak
karşılaştırılmalıdır. Canlı servis/otomatik güncelleme/PR birleştirmesi bu planın
kendiliğinden yetkilendirdiği bir işlem değildir.

## 9. Doğrulama ve test senaryoları

### 9.1. Bu incelemede yapılanlar ve önceki sonuçların sınırı

- İlgili kaynaklar ve kilitli SDK dosyaları satır numarasıyla okundu; üç
  çalışma ağacının başlangıç HEAD/dosya hash'leri alındı.
- Uygulama dışındaki geçici Flutter testi H-01'i yeniden üretti: **1 tanılama
  testi geçti**; geçmesi hatanın beklenen biçimde üretildiğini ifade eder,
  hatanın düzeltildiğini değil. Test/log:
  `/tmp/berilyon-audio-audit-xz68z9og/audio_audit_test.dart`,
  `/tmp/berilyon-audio-audit-repro.log`.
- Bu tur tüm uygulama testleri ve Windows derlemesi tekrar çalıştırılmadı.
  Önceki geliştirmedeki 386 Flutter testi, analyze, web build ve native/browser
  DSP sonuçları o çalışmanın kayıtlarıdır; gerçek Windows mikrofon kabulü değildir.
- Önceki 18–36 dB sayısı [CheckStrongResidualSuppression:16–44](../apps/flutter/windows/audio/tests/voice_denoiser_test.cpp#L16)
  içindeki sabit tohumlu konuşmasız gürültü enerjilerinden gelir. Eşik `>12 dB`;
  daha iyi anlaşılabilirlik, SI-SDR/STOI/PESQ puanı veya gerçek klavye kaydı
  sonucu değildir. Düşük sesli İngilizce dar bant örneğinde toplam aktif
  enerjinin korunması da hece/transient korunmasını kanıtlamaz.
- [voice_filter_native_test.dart:55–72](../apps/flutter/test/voice_filter_native_test.dart#L55)
  kanal parametresini mock ile doğrular; gerçek Windows C++/aygıt bağlantısını
  çalıştırmaz. [mikrofon track testi:82–123](../apps/flutter/test/microphone_test_track_test.dart#L82)
  track seçim/cleanup regresyonunu kapsar, gerçek akustik kaliteyi değil.
- [Web DSP testi:43–90](../scripts/test-voice-filter-web.cjs#L43) gerçek Chromium
  worklet/WASM ile çalışır; generated noise ve sanal capture kullanır. 4096
  örneklik tek ölçüm penceresi ve iki profilin farklı zamanlarda örneklenmesi
  ayrıntılı konuşma kalite kıyası için yeterli değildir.

### 9.2. Sonraki uygulama için kabul matrisi

| Senaryo | Beklenen doğrulama |
| --- | --- |
| Hızlı A→B→A, yavaş kapanış/izin/depolama | UI son seçimi = applied revision = DSP profili; eski istek sonucu uygulanmaz |
| Uygulama hatası sonrası aynı değeri retry | İstenen değer değişmese de işlem yeniden denenir, başarı/arıza doğru gösterilir |
| Native destekli/desteksiz rate, stereo, hatalı frame | Gerçek format, başarılı/başarısız blok sayaçları ve filtre davranışı doğrulanır; raw bypass politikası açık |
| Native callback gelmemesi / geç başlama | Initialize ile gerçek ilk işlenmiş frame ayrılır; yanlış hazır başarı yok |
| Web runtime processorerror / context suspend / aygıt kopması | Başlangıçtan sonraki hata Flutter'a ulaşır; sessizce ham track'e dönülmez |
| Normal ve kısık Türkçe konuşma; ilk ünsüzler ve cümle sonları | Başlangıç/son örnek kaybı ve anlaşılabilirlik ayrıca dinlenir; sadece toplam enerji karşılaştırılmaz |
| Fan/dip ses; yalnız gerçek klavye; konuşurken gerçek klavye | Üç durum ayrı raporlanır; gate'in kapalı kalması ile NS'nin ayırma kalitesi karıştırılmaz |
| AEC açık/kapalı, kulaklık/hoparlör, çift yön aynı anda konuşma | Echo dönüşü, double-talk ve konuşma bozulması değerlendirilir; render referansı korunur |
| AGC açık/kapalı ve otomatik hassasiyet | Gürültü tabanı sürüklenmesi, clipping ve sessiz konuşma öğrenilmesi kontrol edilir |
| Pre-roll 20/40/60 ms adayları | Timestamp hizası, ilk hece ve ek yerel gecikme birlikte ölçülür; tekrar/hız değişimi yok |
| PTT bas/bırak, fokus kaybı, kilit ekranı, mute, oturum bitişi | Kapalı sınırların dışındaki ses ve eski tampon gönderilmez; tuş takılı kalmaz |
| Mute/unmute, USB/sistem varsayılanı değişimi, tekrar katılma | Tek capture/tek NS; aygıt/profil korunur; eski track yeni filtreyi kapatmaz |
| Gerçek iki Windows 11 cihazı | Codec/ptime/bitrate/format stats ile kaydedilir; ağ ve yerel DSP gecikmesi ayrılır |
| CPU yükü altında 30–60 dakika + paylaşım/kamera | Callback süresi, deadline misses, underrun, bellek, kopma ve kaynak temizliği ölçülür |

Test bütçeleri hedef donanımla belirlenmelidir. Başlangıç mühendislik hedefi
olarak 10 ms DSP bloğunda p99 süresinin 2 ms altında olması değerlendirilebilir;
bu mevcut bir ölçüm veya bütün Windows 11 cihazları için garanti değildir.
Uçtan uca değerlendirmede codec/jitter/oynatma, DSP ve pre-roll ayrı raporlanmalı.

Var olan kontrolleri daha sonra çalıştırmak için depo kökünden örnekler:

```bash
bash scripts/flutter.sh test --no-pub test/voice_filter_native_test.dart \
  test/microphone_test_track_test.dart test/mic_test_loopback_test.dart \
  test/live_audio_processing_test.dart test/preferences_repository_test.dart
python3 scripts/test-voice-filter-native.py
# Önceden mevcut Playwright/Chromium ortamıyla; bu incelemede paket eklenmedi:
node scripts/test-voice-filter-web.cjs
```

Native script [test-voice-filter-native.py:13–21](../scripts/test-voice-filter-native.py#L13)
üretim DSP kodunu Linux'ta ASan/UBSan ile derler; Windows plugin entegrasyonu
ve fiziksel mikrofon testi yerine geçmez. Yerel `.env`, mikrofon kaydı veya
canlı API/DB verisi bu rapora alınmadı.
