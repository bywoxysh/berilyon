# Berliyon ana sayfa — ilk uygulama

Onaylanan mor/tilki konsepti Flutter masaüstü ana sayfasına uyarlandı.
Çalışma dalı: `ui/berliyon-home`. Temel: yayımlanan 0.1.1+40.

## Görünüm ve işlevler

- Sabit koordinatlar ve bütün ekranı küçülten sahne ölçeklemesi kaldırıldı.
  İçerik gerçek pencere genişliğine göre sarılır, gerektiğinde kaydırılır.
- Sol gezinme, sağ sohbet listesi ve orta karşılama/arkadaş/grup alanı.
- Yeni sohbet, arkadaş ekleme, profil, grup ve davet işlemleri mevcut akışlara bağlı.
- Ctrl K aramayı odaklar; kişi/etiket ve sohbet adına göre filtre uygulanır.
- Arkadaşlar, durumlar ve gruplar gerçek repository verilerini kullanır.
  Yeni/boş hesapta örnek arkadaş veya sahte aktif oda gösterilmez.
- Topluluk sistemi henüz uygulanmadığından tasarımdaki o alanlar mevcut
  **Gruplar** işlevini kullanır. Grup kartları görüşme varmış gibi "Katıl"
  göstermez, sohbeti açar. Devam eden kendi görüşmesine geri dönülebilir.
- Mikrofon/kulaklık denetimleri aktif görüşmeye, görüşme yokken ses ayarlarına bağlı.
- Görünen pencere başlığı Berliyon. Paket kimlikleri ve güncelleme kanalı aynı.
- Klasik görünüm tercihi çalışır. Mevcut mobil akış korunur;
  modern masaüstü ana sayfası mevcut 900px eşiğini kullanır.

## Görsel

`apps/flutter/assets/branding/berliyon-home-hero.webp` yeni özgün banner.
Yerleşik image_gen ile üretildi; tam istem ve dosya bilgisi:
[Berliyon görsel kaydı](design/berliyon-home-art.md).

## Doğrulama

- Flutter analyze: temiz.
- 282 Flutter testi geçti; yeni davranışlar, boş hesap, arama/kısayol,
  aktif görüşmede mikrofon, uzun ad ve büyütülmüş metinle
  900×600, 1280×720, 1600×900 yerleşimleri kontrol edildi.
- Flutter Web release derlemesi başarılı.
- Headless Chromium: 1440×900 ve 1000×720, tarayıcı hatası yok.
  Görüntüler `.runtime/berliyon-preview/desktop-1440.png` ve
  `desktop-1000.png`. Görsel kontrol örnek yerel API verisi kullanır;
  canlı hesaplar değiştirilmez.
- Bu oturumda Windows native derlemesi/cihaz testi yapılmadı.

Bu ilk revize edilebilir uygulama yerel tasarım dalındadır. Main'e aktarılmadı
ve canlı Web/Windows sürümünü değiştirmez. Sonraki yayın için build numarası
artırılıp standart ortak yayın akışı kullanılmalıdır.

## Windows test paketi

`build/windows-berliyon-home-41` dalı yalnız Windows test paketi üretir.
Sürüm 0.1.1+41, özel GitHub deposunda ön sürüm olarak sunulur.
Main, canlı Web ve imzalı otomatik güncelleme manifesti değiştirilmez.
Kurulum mevcut Flutter Preview uygulamasını test sürümüne yükseltir.

## +42 — gerçek Windows ekranına göre revizyon

+41 testindeki 1920×1080 Windows görüntüsü temel alındı.

- Başlık çubuğundaki gevşek Flex alanı kaldırıldı; pencere düğmeleri sağ kenara
  yaslanır. Windows hedefiyle Full HD koordinatı ayrıca test edilir.
- Hero görseli sabit yüksekliğe göre kendi 3:1 oranında yerleşir; `contain`
  kullanır, tilkinin başı geniş pencerelerde dikey olarak kırpılmaz.
- Bölüm başlıkları, kişi adları, durumlar, simgeler ve düğmeler büyütüldü.
- Ana içerik 1240px ile sınırlandı; geniş ekranda paneller ölçüsüz yayılmaz.
- Çevrimdışı arkadaşlar da listelenir, çevrimiçi kişiler önce sıralanır.
- Gruplar tek bölümde gösterilir; aynı grup iki ana bölümde tekrarlanmaz.
- Tek grup kartı boş yarım ızgara bırakmaz. Yinelenen alt arama kaldırıldı.
- Mor panel geçişleri/kenarları güçlendirildi, boş hesap bildirimi sadeleştirildi.
- Görüşme dışındaki mikrofon/kulaklık düğmeleri ses ayarlarını açar.

Doğrulama: 285 Flutter testi ve kod analizi geçti. Tarayıcı görsel kontrolü
Full HD'de iki çevrimdışı arkadaş/tek grup ve dolu hesapla; ayrıca küçük PC
penceresiyle yapılır. Yerel ekran görüntüleri canlı kullanıcı verisini değiştirmez.
+42 yalnız test EXE'sidir; canlı güncelleme kanalı +40 olarak korunur.

Son görsel kontrol: banner sol kenarına yumuşak alfa geçişi eklendi. Tek grup
olduğunda aynı satırda işlevsel davetle katıl kartı gösterilir.

Windows ilk +42 derlemesi/testleri geçti; Actions artifact depolama kotası
dolu olduğu için test dalında ara artifact yüklemesi atlanır. EXE, SHA256 ve
Full HD Windows render doğrudan özel GitHub ön sürümüne yüklenir.
