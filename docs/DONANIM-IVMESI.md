# Windows donanım ivmesi — geliştirme adayı

Bu çalışma henüz yayımlanmış veya gerçek Windows cihazında doğrulanmış değildir.
Mevcut canlı build 32 bu motoru içermez. Web değiştirilmez. İlk hedef Windows x64
kurulu uygulamadır; Android/iOS/macOS/Linux için kontrol uygulanmadı.

## Davranış

Ayarlar → Uygulama → **Donanım ivmesi**. Açıkken mevcut Flutter/ANGLE GPU yolu
korunur. Kapalıyken özel motor D3D11 WARP cihazını açıkça seçer: arayüz çizimi
CPU üzerinde yapılır ve fiziksel GPU seçim listesi denenmez. WARP'ın Windows
masaüstü birleştiricisi veya başka uygulamalardaki GPU kullanımını sıfırlaması
beklenmez. Kamera/ekran paylaşımı WebRTC video kodlama ve çözme ayarları bu
kontrolün kapsamında değildir; bunlar ayrıca geliştirilmelidir.

Tercih HKCU `Software\QubeCord\Graphics\HardwareAcceleration` DWORD değerinde
saklanır. Varsayılan açık. Hesap veya tema dışa aktarmasıyla taşınmaz; bu Windows
kullanıcısındaki QubeCord kurulumları için cihaz tercihidir. Yeni tercih ancak
uygulama tamamen kapanıp yeniden açılınca etkinleşir. Arayüz bu gereksinimi
belirtir; görüşmeyi kesmez ve otomatik yeniden başlatmaz. Ayarı etkin değere geri
almak yeniden başlatma uyarısını kaldırır. Kayıt hatasında düğme eski değeri korur.

Runner motor yüklenince `QubeCordGraphicsPatchVersion` dışa aktarımını denetler.
Bu işaret yoksa kontrol pasiftir; standart motorla ayar değişmiş gibi gösterilmez.
Başlangıçta WinAPI ile ayarlanan `QUBECORD_SOFTWARE_RENDERING` değişkeni motor
başlatılmadan önce okunur. Motor da WinAPI kullanır: `getenv` CRT ortam kopyası
nedeniyle tercih değişikliğini kaçırabilir. Flutter debug engine switch'leri
release yapıda kullanılmaz; genel bir `--disable-gpu` bayrağı eklenmemiştir.

WARP başarısız olursa özel motor fiziksel GPU'yu sessizce tekrar denemez.
Flutter'ın mevcut yazılım fallback'i veya başlangıç hatası devreye girebilir.
Geri dönüş için uygulama kapalıyken bu kayıt değerini `1` yapmak veya değeri
silmek varsayılan GPU yoluna döndürür. Ekran kartını Aygıt Yöneticisi'nden
kapatmaya gerek yoktur.

## Sabitlenen motor ve derleme

Flutter **3.44.7**, framework `84fc5cbb223bc12f83d65b647ff8a56caf779ffd`,
engine `69c8c61792f04cc809dfef0c910414fb9afc06cd`.
`engine-lock.json` ile farklı SDK üzerinde yama/karışık DLL paketlemesi reddedilir.
Motor Flutter/ANGLE bağımlılığıdır; lisansları korunmalıdır.

Windows x64 üzerinde Visual Studio C++ araçları, Windows SDK Debugging Tools,
Python, depot_tools/gclient ve ninja gerekir. Kaynaklar/araçlar için geniş disk
alanı ve uzun yol desteği gerekir. Mevcut Linux makinede Windows motoru derlenmez.

1. Ayrı bir Flutter checkout'unu yukarıdaki framework revision'a getir.
2. Bu projenin `scripts/engine/ci.gclient` dosyasını Flutter checkout köküne
   `.gclient` olarak kopyala ve aynı yerde `gclient sync --no-history` çalıştır.
   Bu yapılandırma derleme için gerekmeyen geliştirme Git hook'larını kapatır.
   Google dışı kurulumda `DEPOT_TOOLS_WIN_TOOLCHAIN=0`, Visual Studio ve Windows
   SDK yollarını Flutter'ın derleme yönergesine göre ayarla.
3. QubeCord kökünden PowerShell 7 ile:

```powershell
./scripts/engine/build-windows-engine.ps1 -EngineCheckout C:\src\flutter -Jobs 4
```

Betik revision kontrolü yapar, yamayı uygular (önceden uygulanmışsa doğrular),
`host_release` hedefinde `flutter_windows` DLL'ini derler ve SHA-256 içeren
`qubecord-engine.json` fişi oluşturur. ANGLE bu SDK'da motor DLL'ine statik
bağlıdır; başka sürümden `libEGL.dll` veya `libGLESv2.dll` karıştırılmaz.

4. Aynı SDK sürümüyle uygulamayı paketle:

```powershell
./scripts/build-flutter-windows.ps1 `
  -GraphicsEngineDirectory C:\src\flutter\engine\src\out\host_release
```

Paketleme standart uygulamayı test edip derler; staging paketindeki motoru
revision/yama hash'i/DLL hash'i doğrulanmış özel motorla değiştirir. Normal yayın
workflow'u bu parametreyi henüz kullanmaz. Kontrolü canlıya almak için doğrulanmış
motor artifact'inin yayın pipeline'ına ayrıca bağlanması gerekir. Bu aşama gerçek
Windows kabulü olmadan etkinleştirilmedi.

## Doğrulama ve kalan kabul

- `flutter test`: 230 test başarılı; altı yeni grafik kontrol testi dahil.
- `flutter analyze --no-pub`: sorun yok.
- Flutter widget/servis testleri: kaydetme, sonraki açılışa kadar etkin/istenen
  farkı, geri alma, yazma hatası, standart motor ve desteklenmeyen platform.
- `check-patch.py <FlutterCheckout>` sabit kaynak üzerinde yamanın uygulanıp
  geri alınabildiğini SDK'yı değiştirmeden doğrular.
- PowerShell betikleri parser ile doğrulanır; bu C++ derlemesi kanıtı değildir.
- `graphics_settings_test.cpp` Windows kayıt kalıcılığını PID/zaman damgalı
  geçici test anahtarında sınar. Paketleme betiği bu testin derlenmesini ve
  çalışmasını zorunlu kılar. GitHub Windows kontrolünde test ve uygulama
  paketlemesi başarılı: [Windows native-check](https://github.com/bywoxysh/qubecord/actions/runs/42202591836).
- Özel motor DLL'i henüz üretilmedi; WARP geçişi ölçülmedi. Windows motor
  derleme ortamı üzerinde çalışma sürüyor.

Windows kabul listesi:

1. Özel motorla temiz ilk açılış; ayar açık/kapalı, tam çıkış ve yeniden açılış.
2. Görev Yöneticisi/GPUView ile QubeCord arayüzünün GPU/CPU kullanımını karşılaştır.
   Windows compositor kullanımını uygulamanın kendi çiziminden ayır.
3. Her modda kamera, gelen/giden ekran paylaşımı ve video önizlemesi. Özellikle
   WebRTC harici D3D texture'larının WARP cihazıyla uyumluluğunu denetle; siyah
   kare oluşursa bu mod yayımlanmamalı.
4. Aktif görüşmede ayarı değiştirmek çağrıyı kesmemeli; sonraki açılışta geçerli.
5. Yazma izni yokken kaydetme hatası; standart DLL ile düğmenin pasif olması.
6. Intel/AMD/NVIDIA ve hibrit GPU'lu Windows 10/11 üzerinde başlangıç, yeniden
   boyutlandırma, tepsi ve en az 60 dakikalık görüşme.
7. Önce/sonra FPS, 1% low, CPU/RAM ölçümü. Kapatmanın performansı artıracağı
   varsayılmaz; CPU yükü veya güç tüketimi artabilir.

Kaynak dayanakları:

- [Flutter Windows motor kaynakları](https://github.com/flutter/flutter/blob/84fc5cbb223bc12f83d65b647ff8a56caf779ffd/engine/src/flutter/shell/platform/windows/egl/manager.cc)
- [Flutter motor derleme yönergesi](https://github.com/flutter/flutter/blob/84fc5cbb223bc12f83d65b647ff8a56caf779ffd/docs/engine/contributing/Compiling-the-engine.md)

## Geliştirme dalı

Kaynak dalı: `work/windows-graphics-control`. `Windows graphics development
candidate` workflow'u standart canlı yayından ayrıdır; motor derlemesi ve
gerekli testlerden sonra otomatik güncellemesi kapalı bir kurulum adayı
oluşturur. Artifact oluşması gerçek GPU/CPU ve medya kabul testinin yerine geçmez.
