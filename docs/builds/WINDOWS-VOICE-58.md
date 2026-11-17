# Windows ses güvenilirliği adayı — 0.1.1+58

16 Kasım 2026. Dal: `fix/audio-reliability-57`.

+56 EXE'de Güçlü profil yoktu; +57 kaynak adayı Güçlü profili ekliyordu.
+58, mevcut profilleri koruyup H-01–H-04 güvenilirlik düzeltmeleri ve tanılama ekler.
Bu not yeni Windows yükleyicisinin üretildiği veya fiziksel cihaz testinin
geçtiği anlamına gelmez. [Sonuç raporu](../audio-system-reliability.md).

Windows derlemesi hazır olduğunda:

1. Ayarlar → Ses ve kamera → Akıllı gürültü azaltmayı açık tut.
2. Mikrofon testini başlat; Dengeli → Güçlü → Dengeli'yi hızlı seç.
   Son profilin tanılamada görünmesini, revizyonun ilerlemesini ve DSP başarılı
   blok sayacının artmasını kontrol et.
3. “Ses işleme tanılaması” altında VAD, RMS/dBFS, gate, başarılı/başarısız blok,
   desteklenmeyen format, runtime hata ve callback süresini kontrol et.
4. Aygıt/izin hatası sonrası aynı tercihle testi yeniden başlat.
   Görüşmede “Ses ayarlarını yeniden uygula” ile yeniden dene.
   Mute edilmiş mikrofon profil değişiminde kendiliğinden açılmamalı.
5. Gerçek iki cihazlı görüşmede fan/klavye kalıntısı ve normal/kısık konuşmayı
   ayrı dinle. Güçlü profil kısık konuşmayı azaltırsa Dengeli'ye dön.

Filtre hata verirse hata gösterilmesi ve mikrofonun durması beklenir;
sessiz/işlenmeyen akışın çalışıyor görünmesi beklenmez. Yeniden deneme açıktır.
LiveKit, WebRTC, RNNoise modeli, sunucu ve mevcut gate eşikleri değiştirilmedi.
Bu aday otomatik güncellemeye/ana dala/üretime kendiliğinden taşınmaz.

## 17 Kasım 2026 — yerel Windows derlemesinde ATL bağımlılığı

Yerel paket dalı `build/local-windows-58` üzerindedir. Kullanıcının
`Tam-gunluk-5` çalıştırmasında kod analizi temiz, 398 test başarılı ve bir test
atlanmıştı. Windows derlemesi `flutter_secure_storage_windows` 4.2.2 içinde
`C1083: atlstr.h` hatasıyla durdu; native DSP testi ve paketleme aşamasına
ulaşılmadı. Başlatıcı, Visual Studio 18 Community / MSVC 14.51.36231 altında
ATL dosyalarını bulmuştu. Bu gözlem derlemenin aynı araç sürümünü kullandığını
veya başlık arama yolunun doğru olduğunu tek başına kanıtlamaz.

Windows CMake yapılandırması, yalnız depolama eklentisinin hedefinde ATL başlık
ve kitaplık arama yollarını açıkça tanımlar. Yollar `CMAKE_CXX_COMPILER` ile
seçilmiş gerçek MSVC kurulumundan ve hedef mimarisinden türetilir; başka
kurulumdan veya varsayılan araç sürümünden ATL ödünç alınmaz. Dosyalar eksikse
configure aşaması, beklenen yolu ve gerçek derleyiciyi bildirerek durur.
Dart/C++/Rust uygulama kaynakları, bağımlılık kilidi ve ses zinciri değiştirilmedi.

Kontroller:

```text
python3 scripts/tests/test-windows-atl-config.py --cmake /path/to/cmake
pwsh -NoProfile -File scripts/tests/test-local-windows-bootstrap.ps1
```

Linux üzerinde CMake 3.31.6 ile dokuz yapılandırma senaryosu geçti: x64/x86/ARM64
araç yolları, boşluklu dizinler, VS2022/VS2026 örnekleri, eksik başlık/kitaplık,
yanlış araç sürümü, bilinmeyen dizin düzeni ve MSVC dışı hedefin korunması.
İki sentetik başlık örneği gerçek Linux C++ derleyicisiyle derlendi; bu işlem
Windows ATL/MSVC derlemesi değildir. Başlatıcı regresyonları ve gerçek alt
sürecin stdout/stderr kaydı da geçti. Gerçek Windows derlemesi ve mikrofon
kabulü hâlâ doğrulanmalıdır. GitHub barındırılan derleme ödeme engeli nedeniyle
yeniden denenmedi; bu yerel paket commit'i `[skip ci]` ile gönderilir.

`ATL-derleme-6` düzeltmesi için güncel ZIP'in **tamamını yeni bir klasöre**
ayıkla. Yalnız başlatıcıyı kopyalamak yeni CMake dosyalarını getirmez. Böylece
önceki denemelerin CMake önbelleği taşınmaz; kurulu araçlar ve ortak Flutter SDK
korunur. Eski proje/derleme klasörünü silmek gerekmez.

### Aynı gün: Community/Insiders derleyici uyuşmazlığı

`ATL-derleme-6` günlüğü, başlatıcı Community/MSVC 14.51.36231'i doğrularken
CMake'in `18/Insiders/VC/Tools/MSVC/14.52.37025/.../cl.exe` kullandığını açıkça
gösterdi. Yeni CMake denetimi eksik ATL dosyasını configure aşamasında bildirdi;
artık uzun native derleme sonunda genel C1083 hatasına kadar ilerlenmedi.
Kullanıcının CMakeCache içeriği henüz görülmediği için önbelleğin içindeki
kesin değerler raporlanmış bir gözlem değildir. Buna karşılık seçilen kurulumla
gerçek derleyicinin farklı olması günlüğün doğrudan kanıtıdır.

`CMake-onbellek-7`, derlemeden önce CMakeCache kurulum/generator/kaynak konumunu
ve kayıtlı C++ derleyicisini denetler. Derleyici cache'te yoksa CMake sürüm
klasörlerindeki `CMakeCXXCompiler.cmake` kaydına bakar. Uyuşmazlıkta yalnız
üretilmiş `apps/flutter/build/windows/x64` ağacı aynı dizinde
`x64-onceki-<zaman>-<rastgele>` adına taşınır; içeriği silinmez. Uyumlu cache
korunur. Fresh configure için generator ve kurulum ortam değişkenleri birlikte
verilmeye devam edilir; başlatılmış bir cache'in instance alanı elle değiştirilmez.

PowerShell regresyonlarında Community/Insiders uyuşmazlığı, aynı kurulumdaki
farklı MSVC sürümü, farklı generator, compiler-description fallback, Windows
harf/bölücü biçimi, uyumlu cache'in yeniden kullanımı, tekrar çalıştırma ve kaynak /
diğer mimari / hazır paketlerin korunması geçti. Bu testler Linux'ta gerçek
sentetik dosyalarla yapıldı; güncel Windows EXE henüz üretilmiş sayılmaz.
`ATL-derleme-6` dosyaları mevcutsa yalnız yeni kök `DERLE-WINDOWS.ps1` dosyasını
kopyalamak yeterlidir; mevcut CMD aynı dosyayı çağırır.

### Temiz cache'te tekrar Insiders seçimi — CMake-toolchain-8

Kullanıcının 23:06:32 başlangıçlı v7 günlüğü, cache'teki Insiders kurulumunun
saptanıp `x64-onceki-...` olarak korunduğunu doğruladı. Buna rağmen fresh
configure yeniden Insiders/MSVC 14.52.37025'i seçti. Dolayısıyla cache ayırma
çalışmış, ortam değişkeniyle kurulum yönlendirme ise yeterli olmamıştır.

Sorun gerçek CMake 3.31.6/Linux çalıştırmasıyla yeniden üretildi: hem generator
hem instance ortam değişkenleri verilip Flutter gibi açık `-G` kullanıldığında
instance değeri uygulanmadı. Yeni başlatıcı, CMake'in desteklediği toolchain
başlangıç mekanizmasını kullanır. `%LOCALAPPDATA%/BerilyonBuildTools/cmake/`
altındaki kurulum yolundan hash'lenmiş dosya, `CMAKE_TOOLCHAIN_FILE` ile aktarılır.
Dosya yalnız boş instance cache değerini başlatır; dolu bir instance değerini
zorla değiştirmez. CMake'in ilk oluşturduğu boş INTERNAL kayıt nedeniyle bu
boş-değer koşulu içinde CACHE INTERNAL/FORCE gerekir. Var olan uyumsuz build
ağacı önceki mekanizmayla korunur; kaynaklar ve kurulu SDK değiştirilmez.

Gerçek CMake testi açık `-G` ile toolchain'in okunduğunu ve instance'ın compiler
algılamasından önce belirlendiğini doğruladı. Linux Unix Makefiles generatorü
Visual Studio instance'ını desteklemediğinden bu senaryodaki beklenen hata,
seçilen Community yolunu açıkça gösterdi. Bu bir Windows derlemesi değildir.
Dolu instance'ın korunması, dokuz ATL yapılandırma senaryosu ve PowerShell
regresyonları da geçti. Komut:

```text
python3 scripts/tests/test-cmake-instance-selection.py --cmake /path/to/cmake --powershell /path/to/pwsh
```

`CMake-toolchain-8` için mevcut v6/v7 klasöründe yalnız kök başlatıcıyı güncellemek
yeterlidir. Gerçek Windows MSVC derlemesi ve mikrofon testi henüz tamamlanmadı.

### Windows derleyicisinde C4456 — yerel revizyon değişkenleri

Kullanıcının 23:15:21 başlangıçlı `CMake-toolchain-8` günlüğünde kod analizi
temiz, 398 test başarılı ve bir test atlanmıştı. Derleme bu kez ATL yapılandırma
engelini geçerek uygulamanın `windows/audio/noise_channel.cpp` dosyasına ulaştı.
43. satırdaki `C4456` uyarısı `/W4 /WX` nedeniyle `C2220` hatasına dönüştü:
64 ve 32 bit revizyon dalları aynı `value` değişken adını kullanıyordu.

Yalnız bu iki yerel ad `value64` ve `value32` olarak değiştirildi. Revizyonun
sayısal türleri, geçersiz türlerin reddi, profil uygulama ve ses işleme davranışı
korundu. Uyarıları hata sayan derleme ayarları gevşetilmedi.

Kaynak dosyadan doğrudan alınan revizyon ayrıştırma bloğu Linux G++ ile
`-std=c++17 -Wall -Wextra -Wshadow -Werror` altında önce aynı gölgeleme
hatasını üretti, düzeltmeden sonra derlendi. 64 bit sıfır/58/büyük değer,
32 bit değer, bool/metin hataları ve eksik alan olmak üzere yedi senaryo geçti.
Bu odaklı kontrol gerçek Flutter codec veya Windows/MSVC derlemesi değildir;
Windows native DSP testi, EXE paketleme ve fiziksel mikrofon kabulü henüz
tamamlanmadı. Kullanıcının 398 testlik sonucu düzeltme öncesi kaynak içindir.

Mevcut v8 klasörüne güncel ZIP'ten yalnız
`apps/flutter/windows/audio/noise_channel.cpp` kopyalanabilir. Başlatıcı sürümü
`CMake-toolchain-8` olarak kalır; kaynak dosyanın alt klasör yolu korunmalıdır.
Sonra aynı `DERLE-WINDOWS.cmd` yeniden çalıştırılır. Yerel pakete erişim için
bu düzeltme ayrı `build/local-windows-58` dalına `[skip ci]` ile gönderilir;
ana dala birleştirme veya üretim yayını yapılmaz.
