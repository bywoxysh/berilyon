# Mikrofon gürültü filtresi

Windows ve webde varsayılan gürültü azaltma RNNoise'un cihaz üzerinde çalışan
sinir ağı modelini kullanır. Ses bu işlem için ayrı bir sunucuya gönderilmez.
Diğer platformlarda mevcut WebRTC gürültü bastırması kullanılır.

Ayarlar → Ses ve kamera → Akıllı gürültü azaltma. Değişiklikler açık görüşmede de
uygulanır; mikrofon yayını kısa süreli yeniden oluşturulur. Seçili mikrofon ve
sessize alma durumu korunur. Yankı engelleme ayrı bir anahtardır ve varsayılan
açıktır; gürültü filtresi bu tercihi zorla değiştirmez.
Filtre gücü Windows ve webde **Dengeli / Güçlü** olarak seçilebilir. Varsayılan
Dengeli mevcut davranışı korur. Güçlü, özellikle konuşma aralarındaki fan/dip ses
ve tıklama kalıntıları içindir; konuşmayla üst üste gelen klavyeyi tamamen
ayıramayabilir. Çok kısık kelimeler kaybolursa Dengeli kullanılmalıdır.
Seçim cihazda saklanır; görünüm sıfırlama/tema içe aktarma bu seçimi değiştirmez.
Mikrofon testi, açık görüşme ve aygıt değişimi aynı filtre gücünü kullanır.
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
  kalıntıları azaltır. Dengeli: 0.20 konuşma eşiği, 200 ms tutma ve 0.12 taban
  kazancı. Güçlü: açılmada 0.65, devamda 0.35 eşik, 120 ms tutma ve 0.015 taban
  kazancı; kapanma daha hızlıdır. Her iki profilde açılış/kapanış yumuşaktır.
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
- Yerel loopback testi SDK'nin yayımlayacağı `mediaStreamTrack`'i kullanır.
  Web işlemcisi bu track'i değiştirdiğinde `mediaStream.getAudioTracks()` hâlâ
  ham mikrofonu içerir; o listeyi test yayınına vermek filtreyi atlar. Windows
  işlemcisi mevcut track'i yerinde işler ve aynı loopback yolu korunur.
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

## 16 Kasım 2026 — +56 sonrası yerel filtre iyileştirmesi

`fix/voice-quality-56`, kaynak `6fefd9a` üzerine hazırlanmıştır; daha önce
verilen +56 EXE'ye dahil değildir. Windows cihazda yeniden kabul gerekir.

- 386 Flutter testi ve Flutter analyze başarılı. Yeni test, ham ve işlenmiş
  track farklıyken loopback'in işlenmiş track'i seçtiğini doğrular; düzeltme
  öncesinde bu test başarısızdı. Yerinde native işleme ve hata temizliği de
  doğrulanır. Güç tercihi, mikrofon testi yeniden başlatma ve native kanal
  parametresi testleri eklendi.
- ASan/UBSan altında üretim C++ DSP testleri başarılı. Sabit tohumlu sentetik
  uğultu/geniş bant gürültüsü/tıklama karışımında Güçlü profil, Dengeli'ye göre
  16 kHz'de 36.41 dB, 32 kHz'de 18.42 dB ve 48 kHz'de 18.32 dB daha az kalıntı
  üretti. Bunlar konuşmasız sentetik ölçümlerdir; gerçek klavye/mikrofon sonucu
  veya algısal kalite puanı değildir. Eski >20 dB gürültü bastırma, sonlu çıktı,
  örnekleme ve pitch kontrolleri de korunur.
- Gerçek Chromium AudioWorklet/WASM testinde her iki profil, bağımsız yankı
  ayarı ve kaynak temizliği geçti. Bu, Windows runner'ın çalıştırılması değildir.
  Flutter web release derlemesi ve Wasm dry run da başarılıdır.
- Yerel yardımcı ölçümde [Open Speech Repository](https://www.voiptroubleshooter.com/open_speech/american.html)
  `OSR_us_000_0010_8k.wav` konuşması -25/-40/-50 dBFS seviyelerinde incelendi.
  Kayıt 8 kHz dar banttır; 48 kHz'e dönüştürme yeni yüksek frekans bilgisi
  eklemez. Toplam aktif konuşma enerjisinin korunması öznel anlaşılabilirliği
  kanıtlamaz. Kayıtlar/model değişiklikleri bu depoya eklenmedi.

Özellikle hedef Windows 11 mikrofonunda: iki profil arasında test açıkken
geçiş, susarken fan/klavye, kısık konuşma ve konuşurken klavye ayrı denenmelidir.
Yeni Windows EXE/CI ve fiziksel mikrofon kabulü henüz yapılmadı; canlı servisler
ve otomatik güncelleme kanalı değiştirilmedi.
