# Berilyon Windows mesajlaşma testi — 0.1.1+49

Bu dal, `fix/technical-remediation-20261114` çalışma ağacının 15 Kasım 2026
tarihli yerel kaynaklarını içerir. Temel commit `9ecb194`; önceki hata
düzeltmeleri ve mesaj yanıtlama/etiketleme/biçimlendirme birlikte alınmıştır.
Asıl çalışma ağacındaki değişiklikler bu dal hazırlanırken değiştirilmedi.

## Paket

- Hedef: Windows x64, Flutter 3.44.7; PowerShell 7, VS C++ ve Inno Setup 6.
- Installer: `Berilyon-Flutter-Preview-0.1.1.49-win-x64-Setup.exe`.
- Portable ZIP, SHA256SUMS, `test-build.json` ve bu notlar özel test ön sürümüne eklenir.
- `test-build.json`, gerçek kaynak commit'ini, Actions run'ını ve installer'ın
  boyut/SHA-256 değerlerini içerir. Derleme tamamlanmadan EXE var sayılmaz.
- Paket Authenticode imzalı değildir. Bu, mevcut Preview paketleme niteliğidir.
- Otomatik güncelleme bu test derlemesinde kapalıdır. Preview installer mevcut
  Preview kurulumunu +49'a yükseltir; ayrı bir Windows uygulama kimliği değildir.

## Test kapsamı

Mesaj menüsünden Yanıtla; yanıt hedefini iptal; `@` ile sohbet üyesi önerisi;
kalın/italik, satır içi kod ve kod bloğu; Ctrl/Cmd+B/I; Enter ile gönderme ve
Shift+Enter ile yeni satır. Mevcut mesaj/ek/emoji ve görüşme davranışları korunur.
Özellik sözleşmesi: [Mesaj yazma rehberi](../features/MESSAGE_COMPOSER.md).

**Yanıtlama ve gerçek üye etiketleri için bu kaynakla uyumlu Rust API ve 006
migration gerekir.** EXE derlemek API'yi veya veritabanını yükseltmez. Paketin
servis keşfi mevcut adresleri kullanır; mevcut canlı API hâlâ önceki sürümse
yanıtlama isteği kabul edilmez, etiket metni eski sunucuda düz metin kalabilir.
Yalnız EXE kurulması bu iki özelliğin uçtan uca kabulü değildir. Uyumlu test API
ortamı ayrıca hazırlanmalı ve gerçek iki hesapla test edilmelidir.

Kaynakta doğrulananlar: 345 Flutter testi; 4 Rust unit, 15 izole API ve 1 marka
geçişi testi; Flutter analyze, Rust fmt/Clippy ve web release build başarılı.
Windows derlemesi, Windows testleri ve native DSP testi bu workflow'da yeniden
çalışır. DSP testi derlenmezse/başarısızsa paketleme başarısız olur.

## GitHub akışı ve korunanlar

Yeni akış yalnız `build/windows-composer-49` dalında, private depoda çalışır.
İlk çalışmada Windows derlemesi ve native DSP testi başarılı oldu; Windows'ta
344 test geçti, 1 test atlandı. `43754217268` çalışmasının artifact yüklemesi
GitHub depolama kotası nedeniyle başarısız oldu; bu durum derleme hatası değildir.

Teslim yöntemi bu nedenle özel depodaki ayrı test ön sürümüne çevrildi. Önce
draft oluşturulur; yüklenen EXE runner'a tekrar indirilip SHA-256 ve boyut
doğrulanır, ardından prerelease olarak açılır (`latest=false`). `contents: write`
yalnız paketleme işinde gereklidir; token yalnız teslim adımına ortam değişkeni
olarak verilir. Deployment secret kullanılmaz.
Mevcut Rust doğrulama akışı da Rust kaynak değişikliği nedeniyle çalışabilir;
yalnız test ve release derlemesi yapar, API dağıtmaz.

Bu dalı push etmek main/rename dalındaki mevcut yayın akışlarının dal koşulunu
karşılamaz. Bu test workflow'u web/API/DB dağıtmaz, canlı installer veya imzalı
update manifestini değiştirmez; yalnız ayrı bir private test prerelease oluşturur. Main ve
`rename/berilyon` referansları ile PR #21 korunur. Dal otomatik merge edilmez.
Yeni kaynakların yalnız `build/windows-composer-49` dalına push edilmesi
15 Kasım 2026 tarihinde kullanıcı tarafından açıkça onaylandı.

İlk Actions artifact'ı depolama kotasına takıldığı için indirilebilir paket
oluşmuş sayılmadı. Test ön sürümü private depoda kalır; son kullanıcı Windows
kurulum ve fiziksel cihaz kabulü ayrıca gereklidir.
