# QubeCord

QubeCord, modern çoklu platform (Web ve Windows Masaüstü) iletişim ve sesli/görüntülü sohbet istemcisidir.

---

## Rust API geçişi — 6 Kasım 2026

Flutter/Dart arayüzü korunarak sunucu/API ve arka plan işleri Rust'a taşındı.
Hesaplar, mesajlar, arkadaşlıklar, aramalar ve mevcut istemci sözleşmeleri
korunur. Eski React/TypeScript referans arayüzü yerinde kalır. Çalışan API
Node/TypeScript kullanmaz; önceki servis geri dönüş için saklanır.

[Geçiş ve doğrulama kaydı](docs/RUST-GECISI-2026-11-06.md) ·
[Rust API derleme ve servis yönergesi](services/api-rust/README.md)

## 6 Kasım 2026 — 0.1.1+32 sürüm notları

**Preview · Web ve Windows x64**

[**Windows EXE indir — 0.1.1+32**](https://qubezone.com/qubecord-client/flutter-updates/preview/windows-x64/QubeCord-Flutter-Preview-0.1.1.32-win-x64-Setup.exe)

### Görüşme ve ekran paylaşımı düzeltmeleri — build 31

- Mikrofon, kamera veya ekran paylaşımında hata alındıktan sonra başarılı denemede eski hata mesajının kalması giderildi.
- İzin veya medya işlemi beklenirken görüşmeden çıkıldığında işlem kilidinin yeni görüşmeye taşınması engellendi.
- Eski görüşmeden geç gelen sonuçların yeni görüşmenin hata ve kilit durumunu değiştirmesi engellendi.
- Web ekran paylaşımında ses isteme etkinleştirildi. Ses aktarımı tarayıcıya, seçilen kaynağa ve kullanıcının iznine bağlıdır. Yerel Windows sistem sesi paylaşımı bu değişikliğe dahil değildir.

### Çevrimiçi durum ve performans — build 32

- Çevrimiçi kullanıcı listesi değişmediğinde gereksiz arayüz güncellemeleri kaldırıldı.
- Önceki periyodik istek tamamlanmadan yenisinin başlaması engellendi.
- İstek hatalarında işlem kilidinin bırakılması sağlandı.
- Aynı kullanıcıların farklı sırada dönmesi içerik değişikliği sayılmıyor.

### Doğrulama ve yayın

- Build 31: **221 Flutter testi** başarılı; Flutter analizi ve release web derlemesi başarılı.
- Build 32: **224 Flutter testi** başarılı; Flutter analizi başarılı.
- Her iki sürümün GitHub Actions Web, Windows EXE ve yayın akışları başarıyla tamamlandı.
- Gerçek Windows cihazında kurulum, uzun görüşme ve medya kabul testleri bu otomatik kontrollerin kapsamında değildir. CPU/RAM veya oyun FPS kazanımı henüz ölçülmedi.

Yayın kayıtları: [Build 31](https://github.com/bywoxysh/qubecord/actions/runs/42137251040), [Build 32](https://github.com/bywoxysh/qubecord/actions/runs/42139334267).

**Geliştirme aşamasında:** Windows donanım ivmesi aç/kapat ayarı ve özel WARP motoru ayrı dalda hazırlanıyor; bu EXE'ye dahil değildir. Engelleme, görünürlük tercihleri, mobil push, sohbet klasörleri, gelişmiş arama ve çoklu hesap geçişi ürün planındadır.

[Paket boyutu, SHA-256 ve ayrıntılı sürüm notları](docs/SURUM-NOTLARI-0.1.1-32.md).

## Önceki çalışmalar

Otomatik mikrofon/hoparlör seçimi, görüşme sırasında değiştirilebilen ses
filtreleri ve önceki açılış/bildirim sesi güncellemeleri:
[3 Kasım 2026 — 0.1.1+25 sürüm notları](docs/GELISTIRME-NOTLARI-2026-11-03.md).

Arkadaşlık, grup sohbetleri ve mesaj gönderimindeki düzeltmeler ile ses filtresi,
ekran paylaşımı ve güncelleme çalışmalarının özeti:
[1 Kasım 2026 geliştirme notları](docs/GELISTIRME-NOTLARI-2026-11-01.md).

## 🏗️ Mimari ve Ortak Arayüz

* **Tek Kod Tabanı:** Web ve Windows istemcileri `apps/flutter` dizini altında Flutter/Dart ile ortak geliştirilir.
* **Katı MVVM Ayrımı:** Veri modelleri, servisler ve durum yönetimi katmanlı mimariye tabidir.
* **Backend:** Rust (Axum/Tokio) tabanlı bağımsız API (`/v1/`) ve WebRTC medya akışı için LiveKit sunucusundan oluşur.

---

## 🔄 Anlık Güncelleme ve Dağıtım Mekanizması

QubeCord'da paylaşılan güncellemelerin kullanıcılara ulaşma şekli platforma göre optimize edilmiştir:

### 1. Web Kullanıcıları (Tarayıcı)
* **Anında Dağıtım:** Web derlemeleri sunucu tarafından önbellek engelleme başlıklarıyla (`Cache-Control: no-store`) servis edilir.
* **Geçiş:** Sunucuda yeni web sürümü aktif edildiği anda kullanıcılar sayfayı yenilediklerinde (`F5`) veya siteye yeniden girdiklerinde doğrudan en güncel sürüme geçerler.
* **Görüşme Koruması:** Kullanıcı o sırada aktif bir sesli/görüntülü aramadaysa kesinti olmaması için tarayıcı zorla yenilenmez.

### 2. Windows Masaüstü Kullanıcıları (`.exe`)
* **Otomatik Denetim:** Masaüstü uygulaması açık kaldığı sürece her **5 dakikada bir** arka planda sunucudaki güncelleme kanalını (`latest.json`) kontrol eder.
* **Kriptografik Güvenlik:** İndirilen güncelleme manifesti **Ed25519** dijital imzası ve **SHA-256** paket özeti doğrulanmadan kurulmaz.
* **Görüşme Kilidi:** Kullanıcı bir aramadayken güncelleme kurulumu kilitlenir; görüşme bitene kadar beklenir.
* **Yeniden Başlatma Bildirimi:** Güncelleme arka planda hazırlandığında arayüzde *"Güncelle ve Yeniden Başlat"* bildirimi çıkar. Kullanıcı butona bastığında uygulama sessizce güncellenip açılır.

### 3. Backend / API Güncellemeleri
* Sunucu tarafında yapılan değişiklikler (`systemctl --user restart qubecord-next-api`) devreye girdiği andan itibaren tüm istemciler anında yeni mantıkla iletişim kurar.

### 4. Kurulum Paketi İsimlendirmesi
* Kurulum (.exe) dosyaları gereksiz uzunluktan kaçınmak amacıyla kompakt isimlendirme formatına (`QubeCord-P.X.X.X.X-w64x.exe`) geçirilmektedir.

> Ayrıntılı teknik akış, güvenlik detayları ve isimlendirme standartları için [Güncelleme ve Dağıtım Mekanizması](docs/GUNCELLEME-DAGITIM-MEKANIZMASI.md) belgesini inceleyin.

---

## 🚀 Geliştirme ve Yayınlama

> [!IMPORTANT]
> **Pull Request (PR) ve Otomatik Güncelleme Kuralı:**  
> `main` dalına birleştirilen (merge edilen) her PR, GitHub Actions aracılığıyla hem Web sürümünü hem de Windows masaüstü uygulamasını (`.exe`) otomatik olarak derleyip canlıya alır.  
> Sunucunun güncellemeyi kabul etmesi ve kullanıcılara otomatik güncelleme bildirimi ulaşabilmesi için **PR içinde `apps/flutter/pubspec.yaml` dosyasındaki build numarası mutlaka en az 1 artırılmalıdır** (örn: `0.1.1+9` ➔ `0.1.1+10`). Build numarası artırılmayan PR'lar rollback koruması nedeniyle sunucu tarafından yayına alınmaz.

### Geliştirme
```bash
cd apps/flutter
flutter analyze
flutter test
```

### Web Derleme ve Dağıtım
```bash
bash scripts/build-flutter-web.sh
python3 scripts/deploy-flutter-web.py
```

### Windows Yayını
1. `apps/flutter/pubspec.yaml` dosyasında build numarasını artırın.
2. Değişiklikleri `main` dalına alarak GitHub Actions üzerindeki **Publish Flutter Web and Windows** workflow'unu tetikleyin.

Ayrıntılı yayın kurulumu ve sunucu bağlantı yönergeleri için [FLUTTER-YAYIN-KURULUMU.md](docs/FLUTTER-YAYIN-KURULUMU.md) belgesine bakın.
