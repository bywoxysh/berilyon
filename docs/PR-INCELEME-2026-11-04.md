# PR #8–#11 incelemesi — 4 Kasım 2026

Dört PR bağımlılık sırasıyla birleştirildi: logo (#8), giriş ekranı (#9), GIF
oynatma (#10), profil görsellerine tıklayarak düzenleme (#11). Ortak Flutter
sürümü 0.1.1+29; pubspec sürüm çakışmaları artan build numarasıyla çözüldü.

Kayıt API'si mevcut backend'de yok. Kimlik doğrulama koruması anonim kayıt
isteklerine 401 authentication_required verebildiği için kayıt penceresinin bu
yanıtı da kayıt özelliğinin kapalı olduğunu açıklaması sağlandı; 404 davranışı
korundu. Bu yayın herkese açık hesap oluşturmayı etkinleştirmez.

GIF oynatma istemci özelliğidir. Backend profil/grup görsellerinde hâlâ yalnızca
PNG, JPEG ve WebP kabul eder; GIF yükleme bu yayınla açılmaz.

Profil bağlam menüsü kapandığında widget kaldırılmışsa callback çalıştırılması
engellendi. API, veritabanı ve mevcut hesaplar bu istemci yayınıyla değiştirilmez.
