# Berilyon geliştirme notları — 3 Kasım 2026

## 0.1.1+25 — otomatik aygıt seçimi ve bağımsız ses filtreleri

- Mikrofon ve hoparlör varsayılan olarak **Otomatik — sistem varsayılanı**
  seçeneğini kullanır. Windows'un güncel varsayılan aygıtları her yeni görüşmede
  okunur; ses ayarlarını önceden açmak gerekmez.
- Elle aygıt seçmek ve yeniden otomatiğe dönmek mümkündür. Seçili aygıtın
  kaldırıldığı liste yenilemelerinde otomatik seçime dönülür.
- Kamera için otomatik seçenek ilk kullanılabilir kamerayı seçer;
  kamera kullanıcı açmadan yayın başlatmaz.
- Akıllı gürültü azaltmayı kapatmak açık görüşmedeki eski filtreyi de kaldırır.
  Ayarlar uygulanırken mikrofon kısa süreli yeniden başlatılır; seçilen aygıt
  ve sessize alma durumu korunur.
- **Yankı engelleme** ayrı bir anahtar olarak eklendi. Gürültü filtresi kapalıyken
  yankı engelleme kullanılabilir; gürültü filtresi açıkken yankı engelleme kapalı
  tutulabilir. İki anahtar birbirini zorla açmaz.
- Gürültü azaltma, yankı engelleme ve otomatik kazanç tercihleri cihazda saklanır;
  görünüm sıfırlama veya tema içe aktarma bu tercihleri değiştirmez.

## Önceki iki pakette eklenenler

### 0.1.1+24 — bildirim sesleri

- Sesler sekmesindeki yer tutucu kaldırıldı; mesaj, gelen arama ve görüşme
  bildirimleri gerçek ses olaylarına bağlandı.
- Bildirim ses seviyesi, Klasik/Yumuşak/Parlak tonları, ayrı açma/kapama
  anahtarları ve ses önizleme düğmeleri eklendi.
- Gelen arama sesi arama sona erdiğinde durur. Kendi mesajların, mesaj
  düzenlemeleri ve bilinen mesajların tekrar gelmesi bildirim sesi üretmez.

### 0.1.1+23 — Windows başlangıcı ve güncelleyici

- İkinci uygulama örneği engellendi; yeniden açma girişimi mevcut pencereyi
  gösterir ve öne getirmeyi dener.
- Animasyonlu açılış tasarımı en az 5 saniye gösterilir; bağlantı ve oturum
  hazırlığı arka planda devam eder.
- Windows güncelleme kurulumu için günlük ve hata bildirimi iyileştirildi;
  yükleyicinin kendi süreç ağacını sonlandırmasına yol açan işlem kaldırıldı.

## Doğrulama ve sınırlar

- 202 Flutter testi geçti; kod analizi temiz.
- Chromium AudioWorklet/WASM testi RNNoise çalışırken yankı ayarının
  kapalı/açık/kapalı seçimlerini koruduğunu doğruladı.
- Gerçek mikrofon, hoparlör ve karşı tarafla yankı kalitesi ayrıca denenmelidir;
  otomatik testler fiziksel aygıt kabul testinin yerini tutmaz.
- Yeni Windows paketi: **0.1.1+25**, Windows x64 Preview.
  Derleme ve dağıtım sonucu GitHub Actions üzerinden izlenebilir.
