# Mikrofon gürültü filtresi

Windows ve webde varsayılan gürültü azaltma RNNoise'un cihaz üzerinde çalışan
sinir ağı modelini kullanır. Ses bu işlem için ayrı bir sunucuya gönderilmez.
Diğer platformlarda mevcut WebRTC gürültü bastırması kullanılır.

Ayarlar → Ses ve kamera → Akıllı gürültü azaltma. Değişiklikler açık görüşmede de
uygulanır; mikrofon yayını kısa süreli yeniden oluşturulur. Seçili mikrofon ve
sessize alma durumu korunur. Yankı engelleme ayrı bir anahtardır ve varsayılan
açıktır; gürültü filtresi bu tercihi zorla değiştirmez.
Otomatik kazanç varsayılan kapalıdır; kısık bir mikrofon için ayrıca
etkinleştirilebilir. Filtre pitch-shift veya bas artırma uygulamaz. RNNoise
spektral kazançları değiştirir; doğal ses rengi/algılanan kalite yine gerçek
mikrofon ve dinleyiciyle değerlendirilmelidir. Tüm tıklamaların, özellikle
konuşmayla üst üste gelenlerin, tamamen yok olacağı garanti edilmez.

## İşleme hattı

- WebRTC yankı engelleme kullanıcının bağımsız tercihine göre uygulanır.
  RNNoise açıkken WebRTC gürültü bastırması ve
  voice-isolation kapalıdır; iki gürültü filtresi üst üste uygulanmaz.
- RNNoise 48 kHz mono, 480 örneklik (10 ms) bloklar işler. Windows adaptörü
  16/32 kHz WebRTC bloklarını durumunu koruyan sinc dönüştürücüyle taşır;
  örnekler farklı hızda oynatılmaz. 48 kHz giriş doğrudan işlenir.
- Konuşma olasılığıyla yönetilen yumuşak genişletici konuşma aralarındaki
  kalıntıları azaltır: 200 ms tutma, yumuşak açılma/kapanma ve sıfır yerine
  0.12 taban kazancı. Sert bir eşik kapısı kullanılmaz.
- Windows, mevcut flutter_webrtc motorunun capture-post-processing kancasını
  kullanır. Ses callback'inde ağ, dosya I/O, log, kilit veya yeni bellek ayırma
  yoktur. Adaptör tek mono mikrofon içindir; 16/32/48 kHz desteklenir.
- Web, aynı kökenden paketlenen WASM'ı AudioWorklet içinde çalıştırır. 128/480
  örnek blokları sabit tamponlarla eşlenir. CDN veya çalışma anında model
  indirme yoktur. AudioContext 48 kHz'dir ve hoparlöre bağlanmaz.
- SDK 2.13.2'nin mikrofon restart akışı processor'ı kaybedebildiği için,
  filtreli mikrofon mute/aygıt değişiminde önce yayından çıkarılır ve yeni bir
  işlenmiş yayın oluşturulur. Böylece ham ses gönderimine dönülmez. Mute,
  fiziksel mikrofon yakalamasını da kapatır. Kapanmış eski track yeni track'in
  native filtresini kapatamaz; sahiplik track kimliğiyle kontrol edilir.
- Web aygıt kimliği seçiliyken SDK'nin eski constraint eşleyicisinin ses
  bayraklarını atlamasını önleyen bir adaptör vardır.
- Filtrenin başlatılması başarısızsa SDK track oluşturmayı başarısız sayar;
  kullanıcıya sessizce filtresiz ses yayımlanmaz. Web için güvenli bağlam ve
  AudioWorklet gerekir. Etkin çağrıda oluşan cihaz/işlemci arızaları ayrıca
  gerçek cihaz kabul testinin kapsamındadır.

Kaynaklar ve sürümler:
[RNNoise provenance](../apps/flutter/third_party/rnnoise/PROVENANCE.md).
flutter_webrtc 1.6.3 ve LiveKit 2.13.2 native arayüz uyumu için sabittir.
RNNoise modern `0b50c45` modeli Windows ve WASM tarafında aynıdır.
Lisanslar uygulamanın lisans listesine kayıtlıdır.

## Doğrulama

```bash
bash scripts/flutter.sh analyze
bash scripts/flutter.sh test
python3 scripts/test-voice-filter-native.py
# Playwright ve Chromium kurulu bir Node ortamıyla:
node scripts/test-voice-filter-web.cjs
```

Native test, üretim DSP kodunu ASan/UBSan ile derler. 16/32/48 kHz sentetik
uğultu/tıklama örneklerinde >20 dB bastırma, sonlu/sınırlı çıktı, hatalı blok
reddi ve örnekleme dönüşümünde 220 Hz frekansının korunmasını kontrol eder.
Bu test gerçek klavye kayıtları veya öznel konuşma kalitesi testi değildir.
Web testi gerçek Chromium AudioWorklet/WASM hattında sentetik gürültü,
getUserMedia constraint'leri, tekrar başlatma ve kaynak temizliğini kontrol eder.
Dart testleri native kanal sahipliği/başlatma hatası, kullanıcı tercihleri ve
seçilen aygıtta ses işleme bayraklarının korunmasını kapsar.

Windows paketleme betiği ayrıca native DSP regresyon hedefini MSVC ile derleyip
çalıştırır. Linux üzerinde DSP testinin geçmesi Windows runner/plugin bağının
veya gerçek Windows mikrofonunun doğrulandığı anlamına gelmez.

Yayın öncesi gerçek Windows cihazda iki kişiyle: sessiz/normal konuşma,
konuşurken ve susarken klavye/fare, kulaklık/hoparlör yankısı, USB aygıt değişimi,
mute/unmute, tekrar katılma ve 30 dakikalık çağrı kontrol edilmelidir.
Bu değişiklik tek başına canlı yayına alınmış değildir.
