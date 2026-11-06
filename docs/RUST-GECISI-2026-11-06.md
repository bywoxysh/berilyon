# Rust API geçişi — 6 Kasım 2026

Kullanıcı kararı: Flutter/Dart istemcisi korunur; Rust'a uygun sunucu ve arka
plan işleri taşınır. Eski React/TypeScript referans arayüzü korunur.

Aktif API'nin bütün mevcut `/v1` uçları `services/api-rust` altında Rust olarak
uygulandı. Kimlik, arkadaşlık, mesaj/dosya, profil/banner, davet/üyelik, presence,
aramalar ve WebSocket işlemleri ile outbox ve medya temizlik işleri dahildir.
TypeScript API'ye yönlendirme veya Node alt süreci yoktur. Önceki API kaynakları
ve orijinal systemd tanımı geri dönüş için korunmuştur. Projede React referans
arayüzü nedeniyle TypeScript dosyaları bulunmaya devam eder.

Flutter HTTP/WebSocket sözleşmeleri, PostgreSQL tabloları, hesap ID'leri ve
şifreleri korunur. SQL migration 1–3 var olan sürüm kayıtlarına göre çalışır;
presence tablosu önceki uygulamayla uyumludur. LiveKit medya sunucusu ve Flutter
ses/video bağlantısı değiştirilmedi.

## Doğrulama

- `cargo fmt --check`, tüm hedeflerde `cargo clippy --locked --all-targets -- -D warnings`
  ve `cargo build --locked --release` başarılı.
- Üç birim testi: çerez sınırı, Node `crypto.scryptSync` ile üretilen sabit
  parola vektörü, GIF/imza/limit kontrolü.
- Ayrı PostgreSQL şemasındaki kapsamlı entegrasyon testi başarılı: temiz
  migration, giriş ve origin/oturum sınırı, arkadaşlık yönü/yetkisi, DM
  tekilleştirme, üyelik kontrolü, dosya, mesaj idempotency, düzenleme/silme,
  arama, 10 MiB GIF banner, profil, davet, arama/heartbeat/LiveKit JWT,
  grup arama yetkisi, üyeyi çıkarma, görünmezlik/uyku/DND, gerçek TCP WebSocket
  ile outbox teslimatı ve çıkışta 4001 iptali, süresi dolan arama temizliği.
- Genel HTTPS adresinden çalışan Rust API üzerinde sentetik hesapla Node-scrypt
  girişi, çerez, durum tercihi, GIF profil, arkadaş listesi ve çıkış doğrulandı.
  Sentetik hesap ve kayıtlar temizlendi; önceki temel veri sayıları korundu.
- Gerçek iki cihazlı Windows ses/video görüşmesi veya CPU/RAM performans
  kıyaslaması bu testlerin kapsamında değildir.

## Dağıtım

Tam PostgreSQL yedeği özel `.runtime/backups` altında alındı. Rust binary'si
SHA-256 ile sürümlü runtime klasörüne kuruldu. `qubecord-next-api` artık aynı
127.0.0.1:3106 portunda Rust binary'sini çalıştırır. Hazırlık yanıtında
`runtime: rust`, veritabanı ve realtime hazır; yanıt başlığında
`X-QubeCord-Runtime: rust` doğrulandı. Flutter web build 36 korunmuştur;
Windows istemcisinin API değişimi için yeniden kurulması gerekmez.

Kaynak ve testler için [Rust API](../services/api-rust/README.md).
Kullanıcı verileri, ortam dosyası, dump veya yayın binary'si GitHub'a eklenmez.
