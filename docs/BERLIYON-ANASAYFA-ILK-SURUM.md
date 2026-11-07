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
