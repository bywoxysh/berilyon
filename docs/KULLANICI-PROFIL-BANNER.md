# Kullanıcı Profil Banner Altyapısı ve Tasarım Standardı

Bu doküman, Berilyon kullanıcı hesapları için geliştirilen özel profil banner altyapısını, veritabanı şemasını, API sözleşmesini ve Discord tarzı ortalanmış profil kartı arayüz standardını açıklamaktadır.

---

## 🎨 1. Görsel & Arayüz Mimarisi (UI/UX)

Kullanıcı profil kartı Discord estetiğine sadık kalınarak fakat logonun ortalanması prensibiyle kurgulanmıştır:

* **Üst Banner (Tam Genişlik):**
  * Kullanıcının yüklediği özel banner (`person.banner`) 3:1 veya geniş ekran formatında kartın en üstüne yerleşir.
  * Banner belirlenmemişse kullanıcının profil rengi (`person.color`) ve tema aksanına (`style.accent`) göre dinamik bir degrade arka plan kullanılır.
  * Kart köşeleriyle kusursuz bütünleşen yumuşak kavisler (`BorderRadius.vertical(top: Radius.circular(16))`) ve kontrast için degrade gölgelendirme bulunur.
* **Ortalanmış ve Yarısı Banner Üzerine Binen Logo/Avatar:**
  * Logo yatay eksende tam ortalanmıştır (`Alignment.topCenter`).
  * Dikeyde ise logonun üst yarısı banner üzerine, alt yarısı ise profil kartının gövdesine binecek şekilde bindirilir (`top: bannerHeight - avatarSize / 2`).
  * Logonun çevresinde kartın arka plan rengiyle (`style.panel`) ve tema aksan çizgisiyle bir sınır çerçevesi bulunur; böylece logo banner'ı şık bir şekilde keser.
* **Bilgi ve Eylem Alanları:**
  * Logonun hemen altında kullanıcının görünen adı (`person.name`, büyük ve kalın) ve kullanıcı etiketi (`person.tag`).
  * "Hakkında" (Bio) açıklaması kartı.
  * Kullanıcı kimliği (ID) ve tek tıkla kopyalama eylemleri.

---

## 🛠️ 2. Veri ve Model Katmanı (Model-ViewModel)

### Veritabanı
PostgreSQL `berilyon_people` tablosuna `banner` alanı eklendi:
```sql
ALTER TABLE berilyon_people ADD COLUMN IF NOT EXISTS banner text;
```

### API Sözleşmesi & Uç Noktalar
* **Model:** `Person` nesnesi `banner?: string | null` alanını destekler.
* **Uç Nokta:** `POST /v1/me/profile`
  * Girdi: `{ name, bio, color, username, discriminator, avatar?, banner? }`
  * Fotoğraf ve banner boyutlarını karşılamak için istek gövdesi sınırı `5_000_000` byte'a yükseltildi.

### Flutter İstemcisi
* **`Person` (`person.dart`):** `final String? banner;` alanı eklendi, `fromJson` ile serileştirildi.
* **`ProfileViewModel` (`profile_view_model.dart`):**
  * `pickBanner({edit})`: 3:1 en-boy oranı (`aspect: 3, outputWidth: 1200`) ile banner seçme ve kırpma desteği.
  * `removeBanner()`: Mevcut banner'ı sıfırlama.
  * `hasBanner`: Banner varlık kontrolü.
  * `save()`: Değişiklik olduğunda sunucuya `banner` alanını iletme.
* **`UserBannerHeader` (`user_banner_header.dart`):**
  * Hem `PersonProfileDialog` hem `ProfileDialog` hem de `SettingsDialog` için yeniden kullanılabilir, ortalanmış banner + logo bileşeni.

---

## 🧪 3. Doğrulama ve Testler

* `ProfileViewModel` birim testleri ile banner seçme, kaldırma ve kaydetme akışları doğrulandı (`user_profile_banner_test.dart`).
* `UserBannerHeader`, `PersonProfileDialog` ve `ProfileDialog` için widget testleri yazıldı.
* Tüm testler başarıyla geçmektedir.

