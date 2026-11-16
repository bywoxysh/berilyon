# GitHub üzerinde özel Windows derlemesi

Workflow: `.github/workflows/windows-exe.yml`.

Bu proje kökü (`Berilyon/next`) özel GitHub deposunun kökü olarak yüklenir.
Üst dizindeki eski projeler, `.runtime`, `.env`, anahtarlar, `node_modules`
ve derleme çıktıları yüklenmez. Yalnızca gözden geçirilmiş proje kaynakları
gönderilir; mevcut `.gitignore` korunur.

GitHub bağlantısına bu özel depo için erişim verilir. Bağlantı kurulmadan
kaynak gönderimi veya uzaktan derleme yapılmış sayılmaz. Parola/token
sohbette paylaşılmaz. Bağlayıcının workflow yazma/çalıştırma yetkisi yoksa
GitHub CLI üzerinden ayrıca güvenli oturum açılması gerekir.

`main` veya `master` dalına ilgili kaynakların gönderilmesi derlemeyi başlatır.
Diğer dallar için **Actions → Windows EXE → Run workflow** kullanılır.
Workflow herkese açık depolarda çalışmayı reddeder.

Windows 2022 koşucusu sabitlenen Flutter sürümünü kurar. Mevcut paketleme
betiği kilitli bağımlılıkları, analizi, testleri, native derlemeyi ve Inno Setup
paketlemesini çalıştırır. Başarılı çalışmanın **Artifacts** bölümünde Setup EXE,
portable ZIP ve SHA256 dosyası 7 gün saklanır. Public Release oluşturulmaz.
Özel depoda Windows koşucu kullanımı hesabın Actions kotasına tabidir.

Preview güncelleme public key/feed ayarı pakete eklenir; özel imza anahtarı
derlemeye gerekmez. Bu workflow feed yayımlamaz veya Authenticode imzası atmaz.
Gerçek Windows kurulumu ve N→N+1 deneyi başarılı olmadan cihaz kabulü kapanmaz.

Yerelde workflow YAML yapısı ve action referansları kontrol edildi. Gerçek
Windows koşumu, GitHub bağlantısı ve özel depo sağlandığında yapılacaktır.
