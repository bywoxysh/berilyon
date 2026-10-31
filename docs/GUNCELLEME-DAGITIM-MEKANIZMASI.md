# QubeCord Güncelleme ve Dağıtım Mekanizması

Bu belge, QubeCord üzerinde paylaşılan bir güncellemenin Web ve Windows masaüstü kullanıcılarına nasıl ulaştığını, güncelleme yaşam döngüsünü ve güvenlik kontrollerini açıklar.

---

## 🚀 Genel Bakış: Bir Güncelleme Paylaşıldığında Ne Olur?

QubeCord, Web ve Windows için tek bir kod tabanından (`apps/flutter`) beslenen hibrit bir dağıtım yapısına sahiptir. Yapılan bir güncellemenin kullanıcılara yansıması istemci türüne göre farklılık gösterir:

| İstemci Türü | Güncelleme Alma Şekli | Kullanıcı Etkisi | Görüşme Koruması |
| :--- | :--- | :--- | :--- |
| **Web İstemcisi** | Sayfa yenileme (`F5`) veya yeni sekme | Anında en yeni sürüme geçer | Aktif arama kesilmez, zorla yenilenmez |
| **Windows (.exe)** | Arka planda indirme + bildirim | Kullanıcı onaylayınca yeniden başlar | Görüşme bitene kadar kurulum kilitlenir |
| **Backend (API)** | Sunucu servisi yeniden başlatma | Tüm istemciler anında yeni mantıkla konuşur | Eski/yeni sözleşme uyumu gözetilir |

---

## 🌐 1. Web İstemcisi Güncelleme Davranışı

* **Önbellek Engelleme (No-Cache):** Web derlemesi sunucu tarafında (Nginx) `Cache-Control: no-store, no-cache, must-revalidate` başlıklarıyla servis edilir. Tarayıcıların eski JS/Wasm paketlerini önbellekte tutması engellenir.
* **Geçiş Süreci:** Yeni bir web sürümü sunucuya dağıtıldığı anda:
  * Sayfayı yenileyen, sekmeyi yeniden açan veya yeni giriş yapan tüm kullanıcılar doğrudan en güncel derlemeyi yükler.
* **Aktif Görüşme Koruması:** Kullanıcı o sırada bir sesli veya görüntülü WebRTC görüşmesindeyse, tarayıcı zorla yenilenmez. Görüşme bittikten sonra sayfa yenilendiğinde yeni sürüm devreye girer.

---

## 💻 2. Windows Masaüstü İstemcisi Güncelleme Davranışı

Windows masaüstü sürümünde yerleşik bir otomatik güncelleme motoru (`UpdateRepository` ve `WindowsUpdateService`) bulunur.

### Yaşam Döngüsü ve Çalışma Mantığı
1. **Periyodik Denetim:** 
   * Uygulama açıldıktan **15 saniye** sonra ilk denetim yapılır.
   * Uygulama açık kaldığı sürece **her 5 dakikada bir** arka planda sunucudaki güncelleme kanalını (`latest.json`) sorgular.
2. **Kriptografik Doğrulama (Ed25519):**
   * Güncelleme manifesti sunucudan indirilir.
   * Manifest, gömülü genel anahtar ile **Ed25519** dijital imzası doğrulanmadan işleme alınmaz.
   * İndirilen `.exe` kurulum dosyasının SHA-256 özeti manifestteki hash ile birebir eşleşmelidir.
3. **Sessiz Arka Plan İndirmesi:**
   * Yeni sürüm kullanıcının çalışmasını aksatmadan arka planda indirilir.
4. **Görüşme Kilidi (`protect`):**
   * Kullanıcı aktif bir sesli/görüntülü aramadaysa, çağrı sonlanana kadar güncelleme kurulumu ertelenir (`blocked` durumu). Kullanıcı görüşmeden düşürülmez.
5. **Kullanıcı Bildirimi ve Kurulum:**
   * İndirme ve doğrulama tamamlandığında arayüzde **"Güncelle ve Yeniden Başlat"** bildirimi çıkar.
   * Kullanıcı butona bastığında uygulama sessizce arka planda Inno Setup ile güncellenir ve yeni sürümle yeniden başlar.

---

## ⚙️ 3. Backend (API ve Medya) Değişiklikleri

* Sunucu katmanında (`qubecord-next-api`, `LiveKit`) yapılan güncellemeler, ilgili systemd servisi yeniden başlatıldığı anda (`systemctl --user restart qubecord-next-api`) devreye girer.
* İstemcilerin yeni bir sürüm indirmesine gerek kalmadan sunucu taraflı kurallar ve veri modelleri anında tüm kullanıcılar için güncellenir.
* Sözleşme kırıcı (breaking change) değişikliklerde eski istemcilerin kopmaması için API versiyonlama (`/v1/`) kurallarına dikkat edilmelidir.

---

## 🏷️ Kurulum Dosyası İsimlendirme Standardı (Kompakt Dosya Adları)

Kurulum (.exe) dosyalarının adlarının terminal, dosya yöneticisi ve indirme bağlantılarında çok uzun ve hantal olmasını engellemek amacıyla isimlendirme formatı sadeleştirilmiştir:

* **Eski Uzun Format:** `QubeCord-Flutter-Preview-0.1.1.7-win-x64-Setup.exe`
* **Yeni Kompakt Format:** `QubeCord-P.0.1.1.X-w64x.exe` (veya `QubeCord-P-0.1.1.X-w64x.exe`)
  * `QubeCord`: Uygulama adı
  * `P`: Kanal kısaltması (`P` = Preview, `B` = Beta, `S` = Stable)
  * `0.1.1.X`: Sürüm ve build numarası
  * `w64x`: 64-bit Windows mimarisi

> **Geriye Dönük Uyumluluk Notu:** İstemcilerin Ed25519 manifest doğrulayıcısındaki (`signed_update_manifest.dart`) dosya adı desen kontrolü, hem eski uzun formatı hem de yeni kompakt formatı kabul edecek şekilde güncellenmiştir. Böylece eski sürümdeki kullanıcılar yeni isimlendirmeli paketleri indirirken doğrulama hatası (`Invalid update release`) yaşamaz.

---

## 📦 4. Güncelleme Paylaşma / Yayınlama Adımları

Kaynak kodda yapılan bir değişikliğin kullanıcılara ulaşabilmesi için yayın hattının (pipeline) çalıştırılması gerekir:

### Web İstemcisini Yayınlamak
Yerel veya sunucu ortamında derleyip yayına almak için:
```bash
cd /home/qubezone/QubeCord/next
bash scripts/build-flutter-web.sh
python3 scripts/deploy-flutter-web.py
```
Bu işlem web çıktılarını release dizinine aktarır ve Nginx yapılandırmasını yeniler.

### Windows İstemcisini Yayınlamak
1. `apps/flutter/pubspec.yaml` dosyasındaki sürüm ve build numarasını artırın (örn: `0.1.1+10`).
2. Değişiklikleri `main` dalına birleştirin.
3. GitHub Actions üzerindeki **"Publish Flutter Web and Windows"** workflow'u otomatik tetiklenir.
4. Workflow Windows `.exe` paketini üretir, manifest dosyasını (`latest.json`) Ed25519 ile imzalar ve sunucudaki güncelleme kanalına aktarır.

### ⚠️ Pull Request (PR) Açarken Dikkat Edilmesi Gereken Kural
* PR onaylanıp birleştirildiğinde GitHub Actions canlı yayın sürecini otomatik başlatır.
* Sunucunun yeni yayını kabul etmesi ve rollback korumasının devreye girmemesi için **PR içinde `apps/flutter/pubspec.yaml` build numarası mutlaka en az 1 artırılmış olmalıdır**.
* Build numarası artırılmamış bir PR birleştirilirse sunucu `Increase the build number before publishing.` hatası vererek yayını iptal eder.
