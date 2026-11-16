# Berilyon

Arkadaşlar arasında mesajlaşma, özel grup sohbeti, sesli/görüntülü görüşme ve ekran paylaşımı.

- İstemci: Flutter/Dart; web ve Windows.
- API: Rust, Axum/Tokio, SQLx/PostgreSQL.
- Gerçek zaman: WebSocket, Valkey pub/sub ve PostgreSQL outbox.
- Medya: LiveKit/WebRTC; istemcide RNNoise ses filtresi.
- Güncel sürüm: **0.1.1+47**.

## Çalışma alanı

Kanonik kaynak ve runtime kökü `/home/qubezone/Berilyon`.
`apps/flutter` istemciyi, `services/api-rust` API'yi, `scripts` dağıtımı içerir.
Gizli yapılandırma, anahtarlar, veri ve yedekler `.runtime`, `.tools`, `.env`
ve kullanıcıya özel imza dizininde tutulur; git'e dahil edilmez.

## Servisler

`berilyon-next-api`, `berilyon-next-web`, `berilyon-next-postgres`,
`berilyon-next-valkey`, `berilyon-next-media`, `berilyon-next-tunnel`
kullanıcı systemd servisleridir. API ve web yerel portları sırasıyla 3106/5182.
PostgreSQL veritabanı ve rolü `berilyon`; tablo öneki `berilyon_`.

## IP bağlantısı

Windows istemcisi HTTPS IP adresindeki `/berilyon-client/next/service.json`
belgesinden çalışan API adresini alır. İmzalı güncelleme kanalı
`/berilyon-client/flutter-updates/preview/windows-x64/latest.json` yolundadır.
IP için geçerli sertifika ve yenileme kurulumu:

    sudo bash /home/qubezone/Berilyon/scripts/install-ip-discovery.sh

Sertifika kontrolü, oturum erişimi ve Ed25519 güncelleme imzaları korunur.

## Doğrulama

    bash scripts/flutter.sh analyze --no-pub
    bash scripts/flutter.sh test --no-pub
    cargo test --locked --manifest-path services/api-rust/Cargo.toml

İzole API/veri geçişi testleri `BERILYON_ENV_FILE` ile `--include-ignored`
seçeneğini kullanır. Kapasite testi ayrı ve yalnız geçici servisler içindir.

## Ad geçişi

Hesap kimlikleri, parola hash'leri, mesajlar ve dosyalar korunur. Eski Windows
ayarları ve şifreli oturum dosyaları ilk açılışta yeni konuma taşınır. Eski adlar
yalnız geriye dönük veri/kurulum geçişi modüllerinde ve tarihsel arşivde bulunur;
yeni yazımlar, paketler ve çalışan servisler Berilyon adını kullanır.

[Geçiş ve dağıtım kaydı](docs/BERILYON-AD-GECISI-2026-11-11.md).
