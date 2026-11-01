# Grup, arkadaşlık ve arama hata taraması — 1 Kasım 2026

İnceleme kapsamı: Flutter istemcisinin grup oluşturma, arkadaş arama, istek
gönderme/kabul etme akışları ve bunların bağımsız API ile ilişkisi.

## Düzeltilen hatalar

| Hata | Neden | Düzeltme |
| --- | --- | --- |
| Ekli arkadaş aratıldığında yeniden “Ekle” gösterilmesi | Arama satırı ilişki durumunu okumuyordu. | Kabul edilmiş ilişkide “Arkadaşsınız”, gönderilmiş istekte “İstek gönderildi”, gelen istekte “Kabul et” gösteriliyor. |
| Yeni grubun oluşturulduktan sonra listeden kaybolabilmesi | Daha önce başlatılan yenileme, yeni grup eklenmesini yerel değişiklik olarak algılamayıp eski listeyi yazabiliyordu. | Grup eklenmesi yapı değişikliği sayılıyor; eski yanıt yeni grubu ve seçimini silemiyor. |
| Başarılı arkadaşlık işleminden sonra eski durumun görünmesi | İşlem yanıtı kullanılmıyor, yalnızca sonraki liste yenilemesine güveniliyordu. | API'nin döndürdüğü ilişki hemen uygulanıyor; takip eden yenileme başarısız olsa da korunuyor. |
| Yeni arama veya arama hatasında eski kişilerin görünmesi | Önceki sonuçlar yalnızca çok kısa sorgularda temizleniyordu. | Her yeni sorguda eski sonuçlar temizleniyor. API'nin 37 karakter sınırı istemcide de denetleniyor. |
| Arama satırından işlem sürerken tekrar istek gönderilebilmesi | Düğmenin bekleme durumu yoktu. | İstek sırasında düğme kapanıyor; hata görünür hale geliyor ve yeniden deneme mümkün oluyor. |
| Açık grup penceresinde arkadaş listesinin eskimesi | Model ilişki değişikliklerini dinlemiyordu. | Liste değişiklikleri izleniyor, geçersiz seçimler temizleniyor; API'nin 99 davetli sınırı uygulanıyor. |
| Dar pencere veya açık klavyede grup penceresinin sığmaması riski | Sabit yükseklikte, kaydırılamayan içerik kullanılıyordu. | Yükseklik kullanılabilir alana uyarlanıyor ve diyalog kaydırılabiliyor. |

## Bulunan, açık kalan konu

Üst çubuktaki **Bildirimler** düğmesinin işleyicisi boş; tıklanınca işlem yapmıyor.
Bu taramada bildirim merkezi uygulanmadı. Ayrı bir ekran ve bildirim davranışı
gerektirdiği için mevcut düğmeye farklı bir işlev atanmadı.

## Doğrulama

- `bash scripts/flutter.sh analyze --no-pub`: hata yok.
- `bash scripts/flutter.sh test --no-pub`: **173 test geçti**. Yedi yeni test;
  eski grup listesinin geç dönmesi, yenileme hatasında ilişkiyi koruma, eski
  arama sonuçlarının temizlenmesi, üç arkadaşlık düğmesi senaryosu ve klavye
  açıkken dar ekranda grup oluşturma davranışlarını kapsıyor.
- `scripts/check-social-api.mts`: gerçek HTTP işleyicisi + PostgreSQL ile tek
  kişilik grup, iki kişilik grup, grup sahibi/üyeler, arkadaşlık isteği, kabul
  ve kabul edilmiş ilişkiye tekrar istek doğrulandı. Rastgele isimli ayrı
  şema ve sentetik hesaplar kullanıldı; test verileri sonunda temizlendi.

API kontrolünün çalıştırılması (yerel bağımsız API kaynakları ve servisleri gerekir):

```bash
.runtime/bin/node --env-file=.env --import ./packages/api/node_modules/tsx/dist/loader.mjs scripts/check-social-api.mts
```

Sunucu tarafında temel grup oluşturma çalışıyor. Kullanıcının karşılaştığı her
koşulun aynı olduğu kesinleştirilmedi; doğrulanan istemci yarış koşulu düzeltildi.
Bu çalışma Windows kurulum paketinde elle uçtan uca denenmedi, yeni sürüm
olarak yayımlanmadı. Uygulamanın tamamında hata bulunmadığı iddia edilmiyor.
