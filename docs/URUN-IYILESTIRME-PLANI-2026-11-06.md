# Berilyon: performans, gizlilik, güvenilirlik ve düzenleme

6 Kasım 2026. Kapsam bağımsız `next` uygulamasıdır. Bu belge uygulanmış
özelliklerle önerilen işleri ayırır. Discord kullanıcı geri bildirimi ürün
hipotezidir; Berilyon kullanıcı ölçümü veya çoğunluk oylaması değildir.

## 1. Düşük kaynak tüketimi

Mevcut önlemler: mesaj belleği sohbet başına 1000 mesaj ve 20 sohbetle sınırlı;
profil görsellerinde boyut sınırı ve küçük çözümleme; GIF'lerde durağan/hover
oynatımı; LiveKit adaptiveStream/dynacast; yeniden bağlanmada sınırlı artan bekleme.
Bunlar oyun performansının ölçüldüğü anlamına gelmez.

Bu çalışmada uygulanan: `RemoteWorkspaceRepository` çevrimiçi yoklamasında
sonuç aynıysa `notifyListeners` çağrılmaz; önceki periyodik istek tamamlanmadan
yeni periyodik istek başlamaz. Başarısız isteğin kilidi finally ile bırakılır.
Set sırası değişmesi güncelleme sayılmaz. Tam çalışma alanı yenilemesi ayrı
bir işlemdir; tüm API çağrılarının tekilleştirildiği iddia edilmez.

Sonraki ölçüm: aynı donanımda uygulama kapalı/açık, boşta/görüşme/paylaşım
senaryoları. Her senaryoda 5 dakika ısınma + 10 dakika örnekleme, üç tekrar.
CPU, RSS/working set, GPU, ağ trafiği, oyun FPS ortalaması ve 1% low, frame-time
p95/p99 kaydedilmeli. Web için sekme ve tarayıcı süreçleri ayrıca belirtilmeli.
İlk ölçümden önce donanımdan bağımsız RAM/FPS garantisi verilmeyecek.

Aday işler: pencere görünmezken dekoratif animasyonları durdurmak; mesaj
sıralamasını her rebuild yerine değişiklikte yapmak; profil/görsel cache'ini
ölçmek; paylaşım kalite profili (720p/15, 1080p/30) ve arka planda yoklama sıklığı.
Görüşme ve çağrı heartbeat'leri performans gerekçesiyle körlemesine durdurulmaz.

## 2. Gerçek engelleme ve gizlilik — ilk büyük özellik

Mevcut API/veri modelinde block ve görünürlük tercihi yok. Arkadaşlığı silmek
veya istemcide mesaj gizlemek engelleme yerine geçmez.

Önerilen sözleşme:

- Yönlü `berilyon_blocks(blocker_id, blocked_id, created_at)`, birleşik primary key,
  kendini engelleme yasağı. Liste yalnızca engelleyen kullanıcıya açıktır.
- `GET /v1/blocks`, `PUT /v1/blocks/:personId`, `DELETE /v1/blocks/:personId`.
  Kimlik doğrulama, CSRF/origin ve hız sınırları mevcut modele uygun olmalı.
- Taraflardan biri diğerini engellediyse yeni DM, arkadaşlık isteği ve doğrudan
  arama sunucuda reddedilir. Eşzamanlı engelleme/gönderim yarışları işlemler ve
  ortak kilit düzeniyle ele alınmalı; engelden sonra başlayan işlem geçmemeli.
- Engelleyen kullanıcıya geçmiş, arama ve canlı olaylarda engellediğinin mesaj
  içeriği/ekleri/alıntı metni verilmez. Önceden yüklenen içerik istemci cache'i,
  açık arama sonuçları ve önizlemelerden de temizlenir. Diğer grup üyelerinin
  geçmişi silinmez. Engeli kaldırınca yeniden yüklenen geçmiş görünür olabilir.
- Engellenen kişiden bildirim sesi, okunmamış işareti veya mesaj yer tutucusu
  gösterilmez. Açık önizleme kapatılır. Dosya erişimi ayrıca denetlenir;
  daha önce indirilmiş dosyalar uzaktan geri alınamaz.
- Ortak grup görüşmesinde engelleyen istemci engellenenin ses/video/ekran
  track'lerine abone olmaz. Sadece görünümden avatar kaldırmak yeterli değildir.
  Gruba giriş/çıkış ve yeniden bağlanmada filtre korunmalı.
- Engelleme diğer kullanıcıya ayrı bir bildirim olarak gönderilmez. İşlem
  reddi ayrıntılı engelleyen bilgisi sızdırmamalı. İşlemler diğer kullanıcının
  engelleme tercihini silemez.

Gizlilik: hesap genelinde çevrimiçi görünürlüğü (`contacts` / `nobody`) ve
gelecekteki etkinlik paylaşımı için ayrı tercihler. Etkinlik paylaşımı henüz
uygulanmamış; bugün oyun/uygulama aktivitesi yayınlandığı varsayılmamalı.
`/v1/presence` filtresi sunucuda uygulanır; görünmez tercih tüm oturumlarda
geçerlidir. Kimlerin görüntüleyebileceği ve ortak grup istisnaları açıkça
belirlenmeli. Presence sorgusunda bekleyen arkadaşlıkların şu an dahil olduğu
göz önüne alınmalı; hedef, kabul edilmiş arkadaşlar ve izin verilen grup üyeleri.

Kabul: iki hesap ve ortak grup ile DM/arama/istek reddi, eski geçmiş, arama,
ek erişimi, canlı olay, bildirim, açık ikinci cihaz, yeniden giriş ve engeli
kaldırma testleri. Medya sessizliği ikinci gerçek istemcide doğrulanmalı.
Migration ve backend değişikliği istemciden önce uyumlu API ile yayımlanmalı.

## 3. Güvenilir ses, ekran paylaşımı ve bildirimler

Build 31'de medya kontrolü hatasından toparlanma ve görüşmeler arası işlem
izolasyonu düzeltildi. Mevcut otomatik testler gerçek GPU/cihaz kanıtı değildir.
Yerel Windows paylaşımında sistem sesi yok; web sesi tarayıcı/kaynak/izne bağlı.
Yerel Linux/macOS/mobil paylaşım etkin değil. Mobil arka plan push servisi yok.

Önce test matrisi: Windows AMD/Intel/NVIDIA, masaüstü Chrome/Firefox/Safari,
Linux Wayland/X11, macOS ve Android/iOS. Her hücre `başarılı`, `hatalı`,
`desteklenmiyor` veya `test edilmedi` olarak işaretlenmeli. İki hesapla
ses/video/ekran, iptal, izin reddi, kaynak kapanması, Bluetooth/USB geçişi,
ağ kaybı/geri dönüş ve 60 dakikalık görüşme denenmeli.

İş sırası: desteklenmeyen özellikleri açık göstermek; gerçek Windows/web kabulü;
platform yakalama/izin altyapısı; mobil push. Push için token yenileme, çıkışta
silme, hesap izolasyonu, sessize alma/engelleme, çoklu cihaz okundu temizliği
ve kilit ekranında içerik gizleme birlikte tasarlanmalı. Push payload'ına
varsayılan olarak mesaj metni konmamalı. Yeniden bağlanmada çağrı/mesaj
kaçırılmaması için sunucu snapshot + olay kurtarma doğrulanmalı.

## 4. Daha iyi düzenleme ve mobil hesap geçişi

Mevcut model sunucu/kanal değil, DM ve grup sohbetidir. `Conversation.kind`
yalnızca `direct`/`group`. Dolayısıyla kanal alt klasörü düğmesi eklemek yeterli
bir çözüm değildir.

İlk teslimat önerisi: kişisel sohbet klasörleri. `berilyon_folders(person_id,id,
parent_id,name,sort_order)` ve üyelik tablosu. Bir seviye iç içelik, döngü
engeli, kullanıcı kapsamlı erişim ve kararlı sıralama. Klasör silme sohbeti
silmez; sohbet ana listeye döner. Sonraki sunucu/kanal modeli ayrı kapsamdır.

Arama mevcut: sohbet içi, 2–100 karakter ve en fazla 50 sonuç; sunucuda
üyelik kontrolü ve ILIKE var. Aday geliştirmeler: yazar/tarih/dosya filtreleri,
sonuçtan mesaja gitme ve cursor sayfalama. Engelleme filtresi ilk önce aramaya
da uygulanmalı. Global arama ve trigram/full-text indeks ancak gerçek sorgu
ölçümüyle seçilmeli; Türkçe karakter davranışı açıkça test edilmeli.

Mobil hesap geçişi mevcut tek oturum deposu üzerine hesap adı listesi koyularak
yapılmamalı. Her hesabın token'ı güvenli depoda ayrı; mesaj/görsel cache'i ve
bildirim token eşlemesi hesap kapsamında tutulmalı. Parola saklanmaz.
Geçişte açık görüşme bitirilmeli/onaylanmalı, eski WebSocket kapanmalı,
bekleyen yanıtlar nesil kontrolüyle reddedilmeli ve önceki hesap içeriği yeni
hesap ekranında görünmemeli. Çıkış ve cihazdaki hesabı kaldırma ayrılmalı.

## Teslimat sırası ve tamamlanma ölçütü

1. **Bu çalışma:** kod denetimi, periyodik presence yükünü azaltma ve regresyon
   testleri; performans ölçüm yöntemi ve özellik sözleşmeleri.
2. **Engelleme + görünürlük:** migration, API, Flutter profil/ayar ekranları,
   canlı olay/arama/dosya/medya filtreleri ve iki cihazlı kabul.
3. **İletişim güvenilirliği:** gerçek cihaz matrisi; destek eksiklerinin
   kapatılması ve mobil push. Engelleme kuralları bildirimlerde korunmalı.
4. **Düzenleme:** kişisel klasörler + arama iyileştirmeleri; sonra güvenli
   mobil çoklu hesap. Sunucu/kanal ağacı ayrı ürün tasarımı olarak ele alınır.

Bu belge hazırlanırken canlı dağıtım yapılmadı. İlk performans düzeltmesi
FPS/RAM iyileşmesi ölçüldüğü veya diğer özelliklerin tamamlandığı anlamına gelmez.

## Bu çalışmanın doğrulaması

- `flutter test`: 224 test başarılı; presence yoklaması için üç yeni test dahil.
- `flutter analyze --no-pub`: sorun yok.
- `git diff --check`: başarılı.
- Oyun FPS, gerçek RAM/CPU ve cihazlar arası medya ölçümü henüz yapılmadı.
