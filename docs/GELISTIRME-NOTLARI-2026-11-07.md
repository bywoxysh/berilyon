# 7 Kasım 2026 — 0.1.1+40

## Birleştirilen değişiklikler

- PR #17: kişi ses seviyeleri dinleyen hesaba göre saklanır; mikrofon, hoparlör
  ve kamera seçimleri yeniden açılışta geri yüklenir. Ses seviyesi %200’e kadar
  yükseltilebilir. Başka kişiye sağ tıklayınca önceki menü kapanır.
- PR #18: ortak profil kartı, banner, avatar, Hakkımda ve varsa katılım tarihi.
- PR #19: geniş pencerelerde yeni ana sayfa ve Windows özel başlık çubuğu.
  Ayarlar → Görünüm üzerinden klasik ana sayfaya dönülebilir.
- Önceki oturumdaki geliştirici modu çalışması yeni tasarıma uyarlandı.
  Varsayılan kapalıdır; açılınca sağ tık menüsünden kullanıcı ID’si kopyalanır.
  Teknik ID profil/ayar kartından çıkarıldı; herkese açık kullanıcı etiketi kaldı.
- Aynı +38 numarasını kullanan iki PR ve +39 ana sayfa çalışması tek
  **0.1.1+40** yayını altında toplandı.

## Önceki çalışmalarla ilişki

Canlı önceki sürüm 0.1.1+37 idi. +38 Windows paketi yalnız test yayınıydı.
Rust API geçişi önceki sürümde tamamlandı; bu yayın API veya veritabanını
değiştirmez. Donanım ivmesi için özel Flutter motoru geliştirmesi ayrı
`work/windows-graphics-control` dalındadır; bu yayına dahil değildir.
Yereldeki görüşme küçültme ve geliştirme sunucusu değişiklikleri korunmuştur.

## Kontroller ve sınırlar

Birleşik istemci Flutter kod analizi ve tüm Flutter testleriyle doğrulanır.
GitHub yayın akışı aynı commit’ten Web ve Windows paketini derleyip test eder;
iki platform tamamlanınca yayın alıcısı dağıtır. Dağıtım sonucu canlı sürüm
ve imzalı Windows manifestinden ayrıca kontrol edilir.
Windows pencere sürükleme, tepsi ve GPU davranışları için bu Linux oturumunda
etkileşimli Windows cihaz testi yapılmamıştır. Bu sürüm 10 bin eşzamanlı
kullanıcı kapasitesini doğruladığı anlamına gelmez.
