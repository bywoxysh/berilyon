# QubeCord — 1 Kasım 2026 geliştirme notları

Ekip için son çalışmaların özeti. Bu belge kaynak koddaki değişiklikleri anlatır;
kurulum dosyasının yayına çıkması GitHub Actions yayın hattının başarıyla
bitmesine bağlıdır.

## 0.1.1+20 — Mesaj gönderimindeki sıçrama

Arkadaş ve grup sohbetlerinde gönderilmekte olan mesaj, onay gelene kadar
normal mesaj balonundan farklı bir satırda gösteriliyordu. Onay geldiğinde
satırın boyutu ve yerleşimi değişebiliyordu.

- Bekleyen ve gönderilmiş mesajlar aynı balon bileşenini kullanıyor.
- Sunucu onayında mesajın istemci kimliği ve liste bileşeni korunuyor.
- Gönderim durumu, metni kaydırmadan ayrılmış alandaki küçük saat simgesiyle gösteriliyor.
- Bekleyen mesajların dosya ekleri de aynı balonda gösteriliyor.
- Gönderim başarısızsa hata simgesinden yeniden denenebiliyor.
- Yeniden denemede yerel mesajın oluşturulma zamanı korunuyor.

Doğrulama: **179 Flutter testi geçti**, kod analizinde sorun bulunmadı.
Altı yeni regresyon testi; arkadaş/grup sohbetlerini klasik, baloncuk ve kompakt
mesaj görünümlerinde kontrol ediyor. Sunucu onayından önce ve sonra mesajın
aynı bileşende, aynı konum ve boyutta kalması ve önceki mesajın yerinin
korunması ölçülüyor. Gerçek Windows cihazında elle görsel kabul testi yapılmadı.

## 0.1.1+19 — Arkadaşlık, grup oluşturma ve arama

- Ekli arkadaş için yeniden “Ekle” yerine “Arkadaşsınız” gösteriliyor.
- Gönderilmiş istek ve gelen istek için doğru düğmeler gösteriliyor.
- İstek sürerken tekrar gönderim engelleniyor.
- Başarılı arkadaşlık işlemi, takip eden yenileme hatasında kaybolmuyor.
- Eski bir liste yanıtının yeni oluşturulan grubu silmesi engellendi.
- Yeni aramada ve arama hatasında eski kişi sonuçları temizleniyor.
- Grup penceresi arkadaş değişikliklerini izliyor ve dar ekrana uyarlanıyor.

Bu sürümün Windows EXE'si ve web sürümü yayımlandı. Gerçek API/PostgreSQL
kontrolünde ayrı test şemasıyla grup oluşturma ve arkadaşlık akışları doğrulandı.
Nedenler, testler ve açık konu: [hata taraması](HATA-TARAMASI-2026-11-01.md).

## Önceki çalışmalar

- **Ses filtresi:** Windows ve web için cihaz üzerinde RNNoise gürültü azaltma;
  [uygulama ve doğrulama ayrıntıları](SES-FILTRESI.md).
- **Ekran paylaşımı:** Windows'ta ekran/pencere seçimi ve seçilen kaynağı paylaşma;
  [destek ve sınırlar](EKRAN-PAYLASIMI.md).
- **Güncelleme:** Web ve Windows'un birlikte yayımlanması, imzalı Windows
  güncelleme kanalı, kurulum akışı ve görüşme sırasında kurulum koruması;
  [dağıtım mekanizması](GUNCELLEME-DAGITIM-MEKANIZMASI.md).

## Açık konu

Üst çubuktaki **Bildirimler** düğmesi henüz işlevsiz; bildirim merkezi bu
çalışmalarda uygulanmadı.
