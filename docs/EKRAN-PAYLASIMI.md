# Ekran paylaşımı

Windows uygulamasında görüşmedeki **Ekran paylaş** düğmesi ekran ve pencere
seçicisini açar. Önizlemeye tıklayıp **Paylaş** ile onaylamadan yakalama başlamaz.
**Vazgeç** yayını başlatmaz. Liste yenilenebilir; kaybolan bir seçimle paylaşım
onaylanamaz. Seçici başka bir görüşme için açılmışsa sonuç yeni görüşmeye taşınmaz.

Seçilen kaynağın gerçek flutter_webrtc kimliği LiveKit
`ScreenShareCaptureOptions.sourceId` alanına aktarılır. Hedef 1080p / en fazla
30 FPS'dir; gerçek çözünürlük ve kare hızı kaynak/donanım/ağa bağlıdır.
Sistem sesi bu akışa dahil değildir. Mikrofon sesi ayrı görüşme yayınıdır.
Düğmeye yeniden basmak ekran yayınını durdurur; görüşmeden ayrılmak medya
oturumunu kapatır. Kapanan pencere/yakalama izin hatası SDK üzerinden bildirilir.

Web, tarayıcının mevcut ekran seçicisini kullanır ve paylaşım sesini de ister.
Sesin sağlanması tarayıcıya, işletim sistemine, seçilen kaynağa ve kullanıcının
seçicide ses paylaşımını onaylamasına bağlıdır; tüm ekranlar için garanti
edilmez. Windows yerel istemcide sistem sesi halen dahil değildir.
Mobil, macOS ve Linux için
izin/kaynak seçimi ayrı hazırlanmadığından bu değişiklik bu platformları etkin
ürün desteği olarak sunmaz.

Kaynak listesi servis → repository → view model üzerinden gelir; görünüm
platform yakalama API'sini doğrudan çağırmaz. Paylaşım yalnızca kullanıcının
seçtiği kaynak kimliğiyle başlar; otomatik ilk ekran seçimi yapılmaz.

Doğrulama: kaynak listeleme hatası/yeniden deneme, disposal sonrası gecikmiş
sonuç, geniş/dar ekranda seçme/iptal/başlatma/durdurma, kaynak kimliğinin medya
servisine ulaşması ve görüşme bittiğinde eski seçimin reddi için testler vardır.
Gerçek Windows ekran yakalama ve karşı cihazda video karelerinin alınması bu
Linux geliştirme ortamında doğrulanmış değildir. Kodun uygulanması yayımlanmış
Windows paketinin bu özelliği içerdiği anlamına gelmez.

SDK dayanağı: [LiveKit Flutter ekran paylaşımı](https://docs.livekit.io/reference/client-sdk-flutter/#screen-sharing).
