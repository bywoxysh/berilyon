# Berilyon Rust API

Flutter/Dart istemcisinin mevcut `/v1` HTTP ve WebSocket sözleşmesini uygulayan
Rust sunucusu. Ekranlar, Flutter eklentileri ve LiveKit medya istemcisi Dart'ta
kalır. `packages/web`, TypeScript SDK ve sözleşmeler eski React referans
arayüzü için korunur. Eski Node/Fastify API yalnızca geri dönüş kaynağıdır;
Rust sunucusu ona proxy yapmaz veya onu alt süreç olarak çalıştırmaz.

## Kapsam

- Kimlik doğrulama: mevcut scrypt ve bcrypt parolaları, oturum çerezleri,
  süre sonu, çıkış ve WebSocket oturum iptali.
- Arkadaşlık ve kullanıcı arama; DM/grup oluşturma ve üyelik yetkileri.
- Mesaj geçmişi, cursor, idempotent gönderim, düzenleme/silme, arama ve dosyalar.
- Profil/grup görselleri: animasyonu koruyan GIF desteği ve mevcut boyut sınırları.
- Davetler, grup üyeliği ve üyeyi çıkarma.
- Çevrimiçi/Uyuyor/Rahatsız Etmeyin/Görünmez tercihleri ve oturum aktivitesi.
- Arama yaşam döngüsü, heartbeat, LiveKit JWT ve medya yönetim işleri.
- Valkey pub/sub, PostgreSQL outbox teslimatı ve süresi dolan çağrıları temizleme.
- React referans HTML/asset sunumu; Flutter web paketini mevcut nginx sunar.

Axum/Tokio, SQLx/PostgreSQL ve Redis istemcisi/Valkey kullanılır. SQL sorguları
parametrelidir. Mutasyonlarda origin ve oturum kontrolü, uç bazında gövde
sınırları ve Valkey hız sınırı uygulanır. Yalnızca loopback proxy'den gelen
forwarded IP başlığı güvenilir sayılır. Kapanışta WebSocket istemcileri
tekrar bağlanabilmeleri için kapatılır.

## Derleme

Rust 1.99.1; bağımlılıklar `Cargo.lock` ile sabitlenir:

```bash
cd services/api-rust
cargo fmt --check
cargo clippy --locked --all-targets -- -D warnings
cargo test --locked
cargo build --locked --release
```

İzole PostgreSQL şemasını kullanan entegrasyon testi için gerçek yerel
PostgreSQL ve Valkey adresleri gerekir. Test canlı hesapları kullanmaz:

```bash
BERILYON_ENV_FILE=/path/to/active/root/.env \
  cargo test --locked -- --include-ignored
```

Şema test sonunda, başarısız assertion durumunda da temizlenir. Bu test gerçek
Windows cihazında ses/video görüşmesi veya performans kıyaslaması değildir.

## Çalıştırma

```bash
BERILYON_ENV_FILE=/path/to/active/root/.env \
BERILYON_ROOT=/path/to/active/root \
RUST_PORT=3108 RUST_WORKERS=0 target/release/berilyon-api
```

`.env` içinden mevcut `DATABASE_URL`, `VALKEY_URL`, `PUBLIC_ORIGIN`, `AUTH_MODE`,
`SESSION_HOURS` ve dört `LIVEKIT_*` değeri okunur. Sırlar loglanmaz.
`RUST_HOST` varsayılan `127.0.0.1`, `RUST_PORT` varsayılan `3108`.
`RUST_WORKERS=0`, geçici aday sunucuda arka plan işlerini kapatır. Normal
serviste işler açıktır. `DATABASE_SCHEMA` yalnızca yalıtılmış test/development
veritabanı ad alanı içindir. Var olan migration sürümleri tekrar uygulanmaz.

## Yayın ve geri dönüş

Test edilmiş aday 3108'de hazırken proje kökünden:

```bash
python3 scripts/deploy-rust-api.py \
  --binary services/api-rust/target/release/berilyon-api \
  --active-root /path/to/active/root \
  --pg-dump /path/to/pg_dump
```

Betik özel izinli tam veritabanı yedeği alır, hash'li binary'yi sürümlü runtime
klasörüne kopyalar ve mevcut `berilyon-next-api` servisine `rust.conf` override
uygular. Dış port ve istemci adresi değişmez. Sağlık kontrolü başarısızsa önceki
servis tanımı otomatik geri yüklenir. Veritabanı yedeği halka açık değildir.

İlk geçişi geri almak için yalnızca oluşturulan
`~/.config/systemd/user/berilyon-next-api.service.d/rust.conf` dosyasını arşive
taşıyın; `systemctl --user daemon-reload` ve
`systemctl --user restart berilyon-next-api` çalıştırın. Önceden Rust override
varsa yayın klasöründeki `previous-override.conf` dosyasını geri yükleyin.
Veritabanını geri yüklemek normal runtime geri dönüşünün parçası değildir;
sonradan gönderilen mesajlar korunmalıdır.

## Lisans bildirimleri

Birinci taraf kaynakları depo lisansına tabidir. Rust bağımlılıkları kendi
lisanslarını korur. `THIRD-PARTY-DEPENDENCIES.json` ve
`THIRD-PARTY-NOTICES.txt` Cargo bağımlılıklarının kayıtlarını ve paketlerindeki
lisans metinlerini içerir. Kilit değişince proje kökünde
`python3 scripts/rust-dependency-notices.py` ile yenilenir.

API: [Axum](https://docs.rs/axum/0.8.9/axum/),
[SQLx](https://docs.rs/sqlx/0.8.6/sqlx/),
[Redis istemcisi](https://docs.rs/redis/0.32.7/redis/).
