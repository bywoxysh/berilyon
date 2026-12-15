**Berilyon**


Berilyon, modern çoklu platform (Web ve Windows Masaüstü) iletişim ve sesli/görüntülü sohbet istemcisidir.

Hazırlanan düzeltme — 0.1.1+38
Kişiye özel ses seviyeleri ve mikrofon/hoparlör/kamera seçimleri artık cihazda saklanır; yeni görüşmede veya uygulama güncellemesinden sonra tekrar seçmek gerekmez. Windows'ta kişi sesi %200'e kadar yükseltilebilir. Otomatik aygıt seçimi her görüşmede güncel sistem varsayılanını uygular; tek aygıt hatası tüm medya bağlantısını kapatmaz. Başka kişiye sağ tıklamak önceki menüyü kapatıp yeni menüyü açar.

260 Flutter testi, analiz, release web derlemesi ve GitHub Windows paketlemesi başarılı. Windows 0.1.1+38 test kurulumu özel depoda indirilebilir. Otomatik güncelleme kanalı hâlâ build 37'dir; gerçek Windows/mixer kabulü henüz yapılmadı. Aygıt ve ses kalıcılığı ayrıntıları.

Güncel yayın — 6 Kasım 2026 · 0.1.1+37
Web ve Windows x64 Preview
Windows EXE indir — 0.1.1+37
Bu yayın, PR #12–#16 kapsamındaki özellikleri ve son kapasite düzeltmelerini bir araya getirir:
Profil görselleri (#12): GIF avatar/banner yüklemeleri ve görsel boyut sınırları düzeltildi.
Kişiye özel ses (#13): görüşmedeki her katılımcının sesini kendi cihazında ayrı ayarlama ve varsayılana döndürme eklendi.
Kullanıcı menüsü (#14): sağ tık menüsünden profil, mesaj, arama ve ses kontrollerine erişim eklendi.
Arkadaşlar ve durum (#15): gerçek arkadaş listesi ile çevrimiçi, uyuyor, rahatsız etmeyin ve görünmez durumları eklendi.
Rust API (#16): Flutter korunarak HTTP/WebSocket API ve arka plan işleri Rust'a taşındı. Mevcut hesaplar ve mesajlar korunur.
Kapasite: süreç başına paylaşılan Valkey aboneliği, toplu olay teslimi, toplu kişi sorguları, presence hesaplaması ve veritabanı indeksleri iyileştirildi. Parola doğrulama işleri sınırlandı; medya temizliği dış servis yanıtını beklerken veritabanı bağlantısı tutmaz.
Bağlantı güvenilirliği: olay servisi kesintisinde yeniden yükleme ve yeniden bağlantı, API kapanışında WebSocket görevlerini bekleme düzeltildi.
Güncelleme uyarısı: kurulu sürüm kanalla aynı veya daha yeniyse eski kanal kaydı güncelleme hatası oluşturmaz. Ed25519 imza, paket özeti ve indirilecek yeni sürümler için geri dönüş koruması korunur. İmzalı kanal ve manifest yenileme kaydı yayımlanan Windows sürümüyle eşitlenir.
Doğrulama: 245 Flutter testi ve Flutter analizi başarılı; Rust format, Clippy, dört birim testi ve üç entegrasyon testi başarılı. Yerel nginx + API + PostgreSQL + Valkey testinde 10.000 açık WebSocket iki dakika korundu; 11.940 HTTP isteğinin tamamı başarılı, p95 11,60 ms ve beklenmedik bağlantı hatası sıfır. Kesinti sonrası 1.000 yeniden bağlantı ve kontrollü kapanış doğrulandı. Bu ölçüm internet/TLS veya ses-video kapasite garantisi değildir; gerçek Windows cihazı ve medya kabul testi ayrıca gerekir.
10 bin bağlantı test raporu ve sınırları · Rust geçiş kaydı
Windows donanım ivmesi/WARP çalışması ayrı geliştirme dalındadır; bu yayına dahil değildir. Engelleme, mobil push ve sohbet klasörleri henüz ürün planıdır.

Rust API geçişi — 6 Kasım 2026
Flutter/Dart arayüzü korunarak sunucu/API ve arka plan işleri Rust'a taşındı. Hesaplar, mesajlar, arkadaşlıklar, aramalar ve mevcut istemci sözleşmeleri korunur. Eski React/TypeScript referans arayüzü yerinde kalır. Çalışan API Node/TypeScript kullanmaz; önceki servis geri dönüş için saklanır.
Geçiş ve doğrulama kaydı · Rust API derleme ve servis yönergesi
Önceki yayın — 6 Kasım 2026 · 0.1.1+32
Preview · Web ve Windows x64
Windows EXE indir — 0.1.1+32
Görüşme ve ekran paylaşımı düzeltmeleri — build 31
Mikrofon, kamera veya ekran paylaşımında hata alındıktan sonra başarılı denemede eski hata mesajının kalması giderildi.
İzin veya medya işlemi beklenirken görüşmeden çıkıldığında işlem kilidinin yeni görüşmeye taşınması engellendi.
Eski görüşmeden geç gelen sonuçların yeni görüşmenin hata ve kilit durumunu değiştirmesi engellendi.
Web ekran paylaşımında ses isteme etkinleştirildi. Ses aktarımı tarayıcıya, seçilen kaynağa ve kullanıcının iznine bağlıdır. Yerel Windows sistem sesi paylaşımı bu değişikliğe dahil değildir.

Çevrimiçi durum ve performans — build 32
Çevrimiçi kullanıcı listesi değişmediğinde gereksiz arayüz güncellemeleri kaldırıldı.
Önceki periyodik istek tamamlanmadan yenisinin başlaması engellendi.
İstek hatalarında işlem kilidinin bırakılması sağlandı.
Aynı kullanıcıların farklı sırada dönmesi içerik değişikliği sayılmıyor.

Doğrulama ve yayın
Build 31: 221 Flutter testi başarılı; Flutter analizi ve release web derlemesi başarılı.
Build 32: 224 Flutter testi başarılı; Flutter analizi başarılı.
Her iki sürümün GitHub Actions Web, Windows EXE ve yayın akışları başarıyla tamamlandı.
Gerçek Windows cihazında kurulum, uzun görüşme ve medya kabul testleri bu otomatik kontrollerin kapsamında değildir. CPU/RAM veya oyun FPS kazanımı henüz ölçülmedi.
Yayın kayıtları: Build 31, Build 32.

Geliştirme aşamasında: Windows donanım ivmesi aç/kapat ayarı ve özel WARP motoru ayrı dalda hazırlanıyor; bu EXE'ye dahil değildir. Engelleme, görünürlük tercihleri, mobil push, sohbet klasörleri, gelişmiş arama ve çoklu hesap geçişi ürün planındadır.
Paket boyutu, SHA-256 ve ayrıntılı sürüm notları.
Önceki çalışmalar
Otomatik mikrofon/hoparlör seçimi, görüşme sırasında değiştirilebilen ses filtreleri ve önceki açılış/bildirim sesi güncellemeleri: 3 Kasım 2026 — 0.1.1+25 sürüm notları.
Arkadaşlık, grup sohbetleri ve mesaj gönderimindeki düzeltmeler ile ses filtresi, ekran paylaşımı ve güncelleme çalışmalarının özeti: 1 Kasım 2026 geliştirme notları.

🏗️ Mimari ve Ortak Arayüz
Tek Kod Tabanı: Web ve Windows istemcileri apps/flutter dizini altında Flutter/Dart ile ortak geliştirilir.
Katı MVVM Ayrımı: Veri modelleri, servisler ve durum yönetimi katmanlı mimariye tabidir.
Backend: Rust (Axum/Tokio) tabanlı bağımsız API (/v1/) ve WebRTC medya akışı için LiveKit sunucusundan oluşur.

🔄 Anlık Güncelleme ve Dağıtım Mekanizması
Berilyon'da paylaşılan güncellemelerin kullanıcılara ulaşma şekli platforma göre optimize edilmiştir:

1. Web Kullanıcıları (Tarayıcı)
Anında Dağıtım: Web derlemeleri sunucu tarafından önbellek engelleme başlıklarıyla (Cache-Control: no-store) servis edilir.
Geçiş: Sunucuda yeni web sürümü aktif edildiği anda kullanıcılar sayfayı yenilediklerinde (F5) veya siteye yeniden girdiklerinde doğrudan en güncel sürüme geçerler.
Görüşme Koruması: Kullanıcı o sırada aktif bir sesli/görüntülü aramadaysa kesinti olmaması için tarayıcı zorla yenilenmez.

2. Windows Masaüstü Kullanıcıları (.exe)
Otomatik Denetim: Masaüstü uygulaması açık kaldığı sürece her 5 dakikada bir arka planda sunucudaki güncelleme kanalını (latest.json) kontrol eder.
Kriptografik Güvenlik: İndirilen güncelleme manifesti Ed25519 dijital imzası ve SHA-256 paket özeti doğrulanmadan kurulmaz.
Görüşme Kilidi: Kullanıcı bir aramadayken güncelleme kurulumu kilitlenir; görüşme bitene kadar beklenir.
Yeniden Başlatma Bildirimi: Güncelleme arka planda hazırlandığında arayüzde "Güncelle ve Yeniden Başlat" bildirimi çıkar. Kullanıcı butona bastığında uygulama sessizce güncellenip açılır.

3. Backend / API Güncellemeleri
Sunucu tarafında yapılan değişiklikler (systemctl --user restart qubecord-next-api) devreye girdiği andan itibaren tüm istemciler anında yeni mantıkla iletişim kurar.

4. Kurulum Paketi İsimlendirmesi
Güncel paketler QubeCord-Flutter-Preview-0.1.1.37-win-x64-Setup.exe biçiminde sürümlenir. Yayımlanan dosyalar aynı adla değiştirilmez.
Ayrıntılı teknik akış, güvenlik detayları ve isimlendirme standartları için Güncelleme ve Dağıtım Mekanizması belgesini inceleyin.

🚀 Geliştirme ve Yayınlama
[!IMPORTANT]
Pull Request (PR) ve Otomatik Güncelleme Kuralı:

main dalına birleştirilen (merge edilen) her PR, GitHub Actions aracılığıyla hem Web sürümünü hem de Windows masaüstü uygulamasını (.exe) otomatik olarak derleyip canlıya alır.

Yeni Flutter istemci yayını için apps/flutter/pubspec.yaml build numarası yayımlanmış sürümden büyük olmalıdır (örn: 0.1.1+36 ➔ 0.1.1+37). Aynı numara ile tekrar yayın reddedilir. Yalnızca API veya belge değişiklikleri Windows paketi gerektirmez; Rust API ayrı servis dağıtımıyla etkinleşir.

Geliştirme
Bash
cd apps/flutter
flutter analyze
flutter test
Web Derleme ve Dağıtım
Bash
bash scripts/build-flutter-web.sh
python3 scripts/deploy-flutter-web.py
Windows Yayını
apps/flutter/pubspec.yaml dosyasında build numarasını artırın.

Değişiklikleri main dalına alarak GitHub Actions üzerindeki Publish Flutter Web and Windows workflow'unu tetikleyin.

Ayrıntılı yayın kurulumu ve sunucu bağlantı yönergeleri için FLUTTER-YAYIN-KURULUMU.md belgesine bakın.
