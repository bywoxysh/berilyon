### 📋 Değişiklik Özeti
<!-- Bu PR ile neyin değiştirildiğini, düzeltildiğini veya eklendiğini kısaca açıklayın -->

---

### ⚠️ ÖNEMLİ: Güncelleme ve Yayınlama Kontrol Listesi

`main` dalında yayın workflow'larının path filtrelerine uyan değişiklikler web ve Windows yayını tetikleyebilir. PR doğrulaması ve özel test prerelease'i canlı yayın değildir; Rust API ve veritabanı yükseltmesi ayrıca dağıtılır.

Sunucunun güncellemeyi kabul edebilmesi ve kullanıcıların cihazlarına otomatik güncellemenin anında ulaşabilmesi için aşağıdaki adımları tamamladığınızdan emin olun:

- [ ] **`apps/flutter/pubspec.yaml` dosyasındaki build numarası artırıldı mı?**  
  *(Örneğin `version: 0.1.1+9` ise `version: 0.1.1+10` olarak güncellenmelidir. Build numarası artırılmazsa sunucu yayını rollback koruması nedeniyle reddeder!)*
- [ ] `apps/flutter` dizininde `flutter test` komutu çalıştırıldı ve tüm testler başarıyla geçti mi?
- [ ] Yeni kurulum dosyası isimlendirme kuralına (`Berilyon-Flutter-Preview-<sürüm>.<build>-win-x64-Setup.exe`) uyum gözetildi mi?

- [ ] API değiştiyse gerekli migration ve istemci uyumluluğu belirtildi mi?
- [ ] Gerçek Windows/iki cihaz kabulü ile otomatik test sonuçları ayrı belirtildi mi?

---

### 🔍 İlgili Sorun / Görev
<!-- Varsa ilgili Issue veya görev numarası (örn: Closes #12) -->

