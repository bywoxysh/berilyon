# PR #1 entegrasyonu — 31 Ekim 2026

Kaynak: `ui/giris-ekrani-tek-kart`, `2d238ac9595b504290fd05e5b6897987f2a842f7`.
Hedef sürüm: `0.1.1+5`.

Yeni tek kart giriş tasarımı, BerilyonStyle tema/yerleşim/sayfalama tercihleri,
profil görsel düzenleyicisi, GIF kırpma ve grup profil/üye panelleri alındı.
Main ile çakışan arayüz dosyalarında yeni tasarım korunarak entegrasyon yapıldı.

- Gerçek aygıt servisi/izin düğmesi ve görüşmede seçim akışı korundu; örnek
  mikrofon/hoparlör listeleri geri getirilmedi. Bunun için widget testi eklendi.
- Çalışmayan Google/kayıt ve bildirim sesi düğmeleri etkin özellik olarak sunulmaz.
- 0.1.1+4 palet/ölçek/kompakt/sağ panel/renk kayıtları yeni modele taşınır.
- Paket içindeki BerilyonSans fontu ve sistem erişilebilirlik ölçeği korunur.
- GIF işlemi view→view model→repository→service sınırına alındı; toplam
  decode işine 32 milyon piksel-kare sınırı eklendi.
- Grup profil rotası backend ile doğrulandı; açıklama sınırı 500 karakterle eşlendi.
- Yerel backend `packages/api/src/product.ts` ve `gifImage.ts` üzerinden sınırlı
  GIF avatar/icon/banner kabul eder. Gövde limitleri zaten yeterlidir. Backend
  kaynakları frontend GitHub deposuna eklenmez; bu sunucuda ayrıca derlenir.

131 mevcut Flutter testi ve yeni aygıt widget testi, Flutter analizi/mimari
kontrolleri ve 19 backend ürün testi kabul kapsamıdır. Web build/tarayıcı
kontrolü ve Windows CI sonucu ayrıca değerlendirilir. Gerçek Windows cihazda
mikrofon geçişi veya kurulum/güncelleme kabulü unit testlerden çıkarılmaz.
