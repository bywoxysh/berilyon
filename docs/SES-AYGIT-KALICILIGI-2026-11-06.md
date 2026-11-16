# Ses seviyesi ve aygıt tercihlerinin korunması — 6 Kasım 2026

Durum: `0.1.1+38` özel Windows test kurulumu oluşturuldu. Otomatik güncelleme
kanalı değiştirilmedi. Windows gerçek cihaz ve mixer ile kurulum/güncelleme
sonrası kabul ayrıca yapılmalıdır.

[Windows test EXE ve dosya özetleri](https://github.com/bywoxysh/berilyon/releases/tag/test-0.1.1-38)
GitHub oturumuyla özel depodan indirilebilir.
[Windows derlemesi](https://github.com/bywoxysh/berilyon/actions/runs/42284580021)
ve test paketi yüklemesi başarılı. Paket kaynağı `919d098` (`build/windows-0.1.1-38`);
uygulama kodu `15b841a` ile aynıdır, fark yalnızca test derleme workflow'udur.

## Kullanıcıya yansıyan davranış

- Bir kişinin mikrofon seviyesi, dinleyenin hesap ID'si ve kişinin ID'siyle
  cihazda saklanır. Yeni görüşme, uygulamanın yeniden açılması ve sürüm güncellemesi
  seviyeyi silmez. Başka dinleyici hesapları birbirinin seviyesini kullanmaz.
- %0 sessizliği de korunur; %100'e sıfırlama kayıtlı özel seviyeyi kaldırır.
  Windows %200 yükseltme tercihi webin %100 sınırına uygulanırken sınırlandırılır;
  kayıtlı Windows tercihi bu yüzden silinmez. Sunucudan başka cihaza eşitleme yoktur.
- Mikrofon, hoparlör ve kamera seçimleri kalıcıdır. Mixer dahil elle seçilmiş
  aygıt varsa sonraki görüşmeden önce geri yüklenir. Otomatik seçmek elle seçilmiş
  kaydı kaldırır ve her yeni görüşmede o anki Windows varsayılanı çözülür.
- Bağlı olmayan aygıt geçici olarak otomatiğe döner; kayıtlı tercih korunur ve
  aygıt tekrar bulununca liste yenilemesinde veya yeni görüşmede geri yüklenir.
  Sürücü aygıt ID'sini değiştirirse aynı türde tek bir tam ad eşleşmesi kullanılabilir;
  aynı isimli birden fazla aygıt arasında tahmin yapılmaz.

## Neden ve uygulama

Önceki kişi seviyeleri yalnızca görüşme içindeki `ParticipantVolumes` belleğinde,
aygıt seçimleri ise `DevicesRepository` ve `LiveKitDevicesService` belleğinde
tutuluyordu. Süreç kapanınca bu bilgiler kayboluyordu.

`MediaPreferencesRepository`, mevcut PreferencesService/SharedPreferencesAsync
altyapısında `berilyon.media.v1` anahtarını kullanır. Anahtar build numarası,
installer adı ve değişebilen preview API origin'ini içermez. Windows uygulama
verisi yolu sabit CompanyName/ProductName üzerinden bulunur; installer bu
tercihleri silmez. Görünüm JSON içe aktarma/sıfırlama bu kaydı değiştirmez.
Bu sürümden önce bellekte tutulup uygulama kapatılırken kaybolan seçimler
geriye dönük çıkarılamaz; yeni yapılan seçimler kaydedilir.

Seviye kaydı okunmadan yeni medya servisi oluşturulmaz; ilk gelen mikrofon
track'lerine de kayıtlı seviye uygulanır. Okuma/yazma yarışları sıralanır.
Kalıcı kayıt başarısızsa kullanıcıya hata gösterilir.

Aygıt tercihleri görüşme bağlantısından önce yüklenir ve Room capture/output
seçeneklerine uygulanır; bağlantı sonrasında da yeniden doğrulanır. Windows
endpoint ID eşleşmesi büyük/küçük harfe duyarsızdır. Bir mikrofon/hoparlör aygıtı
çözülemezse kamera dahil diğer aygıtların ayarlanması devam eder; tek aygıt hatası
tüm Room'u kapatmaz. Doğrulanamayan girişten otomatik mikrofon yayını yapılmaz;
hangi aygıtın seçilemediği gösterilir. Mikrofon yakalama izni hatası da gelen
medyayı kesmez. Kamera kullanıcı açmadan yayınlanmaz.

## Doğrulama kapsamı

Testler: hesap ayrımı, yeni görüşme/yeniden oluşturulan repository ile yükleme,
%0/%100/%200 davranışı, geç okuma ve sıralı yazma, kayıt hatasından toparlanma,
çağrıdan önce mixer geri yükleme, aygıt ID değişimi, tekrar bağlama, aynı isimli
aygıtlar, Windows varsayılanının yeniden çözülmesi ve tek aygıt hatasının kamera/
hoparlör ayarını engellememesi. Otomatik testler fiziksel ses/video aktarımı
ve Windows mixer yönlendirmesinin gerçek ölçümü değildir.

- `bash scripts/flutter.sh test --no-pub`: 260 test başarılı.
- `bash scripts/flutter.sh analyze --no-pub`: sorun yok.
- `bash scripts/flutter.sh build web --release --no-pub --no-web-resources-cdn`: başarılı.
- `git diff --check`: başarılı.
