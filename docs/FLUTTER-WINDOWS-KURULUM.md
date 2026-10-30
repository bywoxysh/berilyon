# Güncel Flutter Windows kurulumu

29 Ekim 2026. **Henüz üretilmiş/doğrulanmış Flutter Windows kurulum dosyası yok.**
Linux hosttaki web ve Linux derlemeleri Windows `.exe` kanıtı değildir.
Electron projesi iptal edildi ve eski kurulumları yayından kaldırıldı.
[Kaldırma kaydı](ELECTRON-KALDIRMA-2026-10-29.md).

## Hazırlanan derleme yolu

`scripts/build-flutter-windows.ps1`, güncel `apps/flutter` kaynaklarından Windows
x64 release bundle, Inno Setup kurulumu, portable ZIP ve SHA-256 listesi üretmek
için hazırlandı. Bu betik Windows üzerinde henüz çalıştırılmadı. Bu ortamda
PowerShell sözdizimi ve Linux hostunun reddi doğrulanır; native derleme ve Inno
derlemesi doğrulanmış değildir.

Gereken Windows x64 derleme ortamı:

- PowerShell 7 ve Git.
- `apps/flutter/.flutter-version` ile aynı Flutter **3.44.7**.
- Visual Studio 2022 Desktop development with C++, Windows SDK ve eklentilerin
  istediği ATL bileşenleri; `flutter doctor -v` Windows toolchain'i doğrulamalı.
- Inno Setup **6.3 veya sonrası**; `ISCC.exe` yolu parametreyle verilebilir.

Depo kökünde PowerShell:

```powershell
pwsh -File .\scripts\build-flutter-windows.ps1
# Araçlar PATH üzerinde değilse:
pwsh -File .\scripts\build-flutter-windows.ps1 `
  -Flutter C:\tools\flutter\bin\flutter.bat `
  -Iscc 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe'
```

Betik SDK sürümünü kontrol eder, kilitli bağımlılıkları alır, analyze/test ve
Windows release derlemesini çalıştırır. Release klasörünün tamamını, plugin
DLL'lerini, `data` klasörünü, lisans bildirimlerini ve Visual Studio x64 CRT
DLL'lerini paketler. Tek başına runner `.exe` dosyası dağıtılmaz.

Başarılı çalışmada mevcut `0.1.0+1` sürümü için çıktılar:

```text
dist-release/flutter/windows/preview/0.1.0.1/
  QubeCord-Flutter-Preview-0.1.0.1-win-x64-Setup.exe
  QubeCord-Flutter-Preview-0.1.0.1-win-x64-portable.zip
  SHA256SUMS.txt
```

Bunlar beklenen dosya adlarıdır; bu dosyalar şu an oluşturulmuş değildir.
Kurulum kullanıcı dizinine yapılır; Flutter önizlemesine ayrı uygulama kimliği
ve klasörü ayrılır. İptal edilen Electron uygulamasını geri getirmez;
kullanıcının bilgisayarındaki eski kurulumu otomatik kaldırmaz.
Eski çıktı varsa betik üstüne yazmaz. Üretilen önizleme imzasızdır; dağıtım
imzası, temiz Windows kurulumu ve gerçek cihaz kabulü ayrıca gereklidir.

## Bağlantı ve hesaplar

Varsayılan native uygulama QubeZone HTTPS servis keşif belgesindeki sunucuya
bağlanır. Bu adres **yerel F0 test ortamı değildir**; F0 test parolaları o
sunucudaki hesapları açmaz. Ayrı bir pilot sunucu hazırlandığında
`-ApiOrigin https://pilot.qubezone.com` ile derleme zamanında seçilebilir.
Bu seçenek sunucuyu kurmaz; HTTPS/API/WS/medya bağlantısı ve hesapların ilgili
ortamda bulunması ayrıca doğrulanmalıdır. Dağıtım betiği localhost/HTTP derlemesi
üretmez. Mevcut F0 5196 yönlendirmesi WAN ses/medya dağıtımı sayılmaz.

## Teslimden önce açık işler

- Windows derleyicisini bağlayıp gerçek installer çıktısını üretmek.
- Temiz Windows'ta kurulum/açılış, güvenli oturum saklama, giriş/çıkış, mesaj,
  görsel, gerçek mikrofon/kamera, çağrı temizliği ve kaldırmayı doğrulamak.
- Native ekran/pencere seçicisi hâlâ açık iştir; native paylaşım kapalıdır.
- Flutter Windows güncelleme adaptörü eklendi. Anahtar/feed verilmeden kapalıdır;
  [yapılandırma ve açık Windows N→N+1 kabulü](FLUTTER-GUNCELLEME-UYGULAMASI.md).
  Diğer platform adaptörleri ve tüm platform teslim kapısı açık kalır.

Dayanak: [Flutter Windows paketinin tüm bileşenleri ve CRT dağıtımı](https://docs.flutter.dev/platform-integration/windows/building),
[Inno Setup kullanıcı düzeyinde kurulum](https://jrsoftware.org/ishelp/topic_setup_privilegesrequired.htm).
