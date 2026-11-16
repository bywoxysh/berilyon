# Berilyon teknik düzeltme teslimi — 15 Kasım 2026

**Yerel geliştirme dalı:** `fix/technical-remediation-20261114`.
**Çalışma kökü:** `/home/qubezone/.worktrees/berilyon-remediation-20261114`.
**Taban:** `9ecb19461f1c260ba37be3b0b02f4de48201edc8` / `rename/berilyon`.

Claude'un yarım bıraktığı değişiklikler yedeklenerek aynı çalışma dalında devam
edildi. Kaynak/test düzeltmeleri yereldir; commit, push, merge, rebase, release
veya canlı migration yapılmadı. Canlı uygulama hâlâ önceki sürümü çalıştırıyor.
Aşağıdaki “düzeltildi” durumları üretime dağıtıldı anlamına gelmez.

Önceki denetim raporları ayrı `docs/project-memory-20261114` worktree'sinde;
GitHub/CI hazırlığı `ci/github-hardening-20261114` worktree'sinde korunuyor.
Bu belge o dosyaların yerini almaz ve eski denetim sonuçlarını geriye dönük değiştirmez.

## Durum

**10 bulgu yerelde düzeltildi, 5 bulgu kısmen tamamlandı, 4 bulgu açık/karar bekliyor.**

| ID | Durum | Değişiklik / kanıt / kalan sınır |
| --- | --- | --- |
| TECH-001 | Kısmen | Yeni istemci `x-berilyon-images: links` ile küçük profil/görsel bağlantıları alır; liste SQL'i base64 getirmez. Üç 9 MB GIF ve grup banner'ı olan yanıt 32 KiB altında kaldı. Lazy indirme, yetki ve hesap bazlı 32 MiB byte cache var. Eski istemcilerin inline sözleşmesi korunur; onların büyük payload sorunu ve eski formatta tutulan outbox'ın DB/bellek yükü tamamen giderilmedi. |
| TECH-002 | Düzeltildi | Yeni 005 migration kalıcı gönderim receipt'i ve silme izi ekler; mevcut mesajlar backfill edilir. Aynı clientId farklı içerikte 409, silinmiş özgün istekte 410 verir. İlk istek hash'i düzenleme sonrası korunur. Send/delete kilidi, DB insert/delete trigger'ları ve legacy/direct writer testi var. Önceden silinmiş ve kaydı kalmamış mesajların anahtarları geriye dönük üretilemez. |
| TECH-003 | Kısmen | IP installer eski renewal işlerini korur; nginx/reload/TLS/timer hata yollarında geri dönüş hazır. Sandbox'ta 9 senaryo geçti. Gerçek sertifika adı uyuşmazlığına canlı müdahale edilmedi; operasyon planı aşağıda. |
| TECH-004 | Düzeltildi | Yayın ilerleme kaydı installer, metadata ve tüm web dosyalarının SHA-256 fingerprint'ine bağlı. Installer atomik görünür olur, aynı paketle devam edilir, farklı paket incomplete yayına karışamaz. Web/manifest/state/checkpoint/SystemExit hata enjeksiyonu ve bitmiş yayının idempotent retry'ı test edildi. Bu, iki ayrı web/feed hedefini tek filesystem transaction'ı yapmaz; hata sırasında kısa süreli kısmi görünüm mümkün, güvenli devam sağlanır. |
| TECH-005 | Düzeltildi | History sayfasının kapsadığı pozisyon aralığında eksik mesajlar uzlaştırılır. Eski sayfalar ve istek sırasında alınan daha yeni olaylar korunur. Tam boş snapshot ve kısmi sayfa testleri var. |
| TECH-006 | Düzeltildi | HTTP ACK, edit sonucu, snapshot ve WS aynı revision/tombstone birleştirmesini kullanır. Geciken ACK silinen veya daha yeni düzenlenmiş mesajı geri alamaz; 410 terminal pending kaydını kaldırır. |
| TECH-007 | Düzeltildi | Mesaj revision'ı String/BigInt olarak taşınır; milisaniye timestamp eşitliği yeterli sayılmaz. Outbox, bir kişinin kilitli eski delivery'sini atlayıp yenisini yayımlamaz; transaction içinde sıralı Redis pipeline oluşturur. İki worker kilidi ve ters olay/revizyon testleri var. Yayın sonrası commit öncesi crash yine duplicate üretebilir; idempotency korunur, exactly-once iddiası yok. |
| TECH-008 | Kısmen | `x-berilyon-media: generations` kullanan istemcide her accepted katılım ayrı LiveKit kimliği alır; cleanup eski kimliği hedefler. UI/kişi sesi tercihleri sabit hesap ID'sini kullanır. Cleanup HTTP isteği sürerken rejoin testi geçti. Eski istemci UUID kimliği ve temel eski-job filtresi korunur; onun bütün in-flight yarışları giderilmiş sayılmaz. Gerçek iki cihazlı LiveKit kabulü bekliyor. |
| TECH-009 | Açık | Mevcut dosyalar otomatik silinmedi. Mesaj silme, taslak/orphan upload, çoklu referans, retry, kota ve saklama süresi için ürün politikası gerekir. Yetkili üyeye eski dosyanın hâlâ verilmesi gizlilik açığı gibi yeniden etiketlenmedi; quota/GC eksikliği devam ediyor. |
| TECH-010 | Düzeltildi | Sohbet ve ilişki listelerinde mikro-saniye timestamp + UUID kararlı cursor var. Yeni istemci tüm sayfaları tamamlamadan listeyi değiştirmez; tekrarlayan cursor reddedilir. 205 aynı timestamp'li sohbet ve 503 ilişki testleri kayıpsız. Modern sohbet sayfası 25, legacy ilk sayfa 100, ilişki sayfası 500. Eski istemci sayfa gezmeyi öğrenmez; aktif calls listesi hâlâ 100 ile sınırlı. |
| TECH-011 | Düzeltildi | Sohbet ve aktif çağrı listelerindeki uygulama döngüsüyle N+1 SQL round-trip kaldırıldı. Liste projeksiyonu sayfa başına bir veri sorgusu; auth kontrolü ayrı. SQL içi ilişkisel alt sorguların gerçek p95/EXPLAIN optimizasyonu ayrıca ölçülmeli; ölçülmemiş yüzdesel hız kazancı iddia edilmiyor. |
| TECH-012 | Düzeltildi | Mesaj, profil/grup ve arama doğrulamalarında Unicode scalar/runes sayımı kullanılır. Emoji ekleme sınırı scalar, caret/seçim offset'i UTF-16 kalır. 2001 emoji gönderimi ve 3999 ASCII + emoji sınır testi var. Flutter'ın görsel grapheme sayacı ile sunucu scalar ölçüsü farklı kavramlar olarak kalır. |
| TECH-013 | Düzeltildi | `Hub.is_online()` kullanılır; gerçek pub/sub kopukken cache PING başarılı olsa bile readiness 503/degraded/reconnecting döner. Liveness değişmedi; media yalnız configured/not_configured. İzole cache'in pub/sub bağlantısını kesen test gerçek 503'ü doğruladı. Bu, medya donanımı veya her olayın teslim garantisi değildir. |
| TECH-014 | Açık | Register endpoint'i kendiliğinden açılmadı. Üye çıkarma/owner moderation UI ve diğer planlanmış ürün boşlukları bu hata düzeltme kapsamında yeni özellik olarak eklenmedi. Mevcut güvenli “kayıt açık değil” davranışı korunur. |
| TECH-015 | Açık / tasarım | Modern sabit koyu/mor tema değiştirilmedi. Genel paletin modern alana uygulanması için tasarım kararı gerekli. |
| TECH-016 | Açık / borç | Büyük UI/repository dosyaları topluca yeniden yazılmadı. Flutter ChangeNotifier, elle DI, GoRouter ve repository/service sınırları korunur. Yeni image indirme/cache işi ayrı servis ve ince UI scope'unda. |
| TECH-017 | Kısmen | Windows channel attachment ile callback ready/rate/channels durumunu ayırır; UI thread yalnız atomik status okur. Yeni enable eski ready bilgisini sıfırlar. Publish sonrası format hazırlanmazsa işlem başarısız olur; owner/dispose guard ve process-lifetime callback korunur. 4 Dart protocol testi ve Linux ASan/UBSan format/DSP testi geçti. Gerçek Windows derlemesi/SDK callback/mikrofon kabulü yapılmadı. |
| TECH-018 | Kısmen | jsonwebtoken 9.3.1 → 10.3.0; AWS-LC crypto provider ve PEM kapalı. HS256 LiveKit token/authorization testleri geçti; JWT advisory artık OSV'de yok. `rust_crypto` ile aktif RSA eklemekten kaçınıldı. Lockfile'daki rsa ve libsqlite3-sys advisory'leri hâlâ raporlanıyor; aktif Linux dependency ağacında değiller. Platform/lockfile triage tamamlanmış sayılmaz. |
| TECH-019 | Düzeltildi | Arkadaşlık kişi projeksiyonları mevcut transaction bağlantısını kullanır. Havuzdaki 12 bağlantının 11'i tutulurken istek 2 sn timeout testinde tamamlanır; pool büyütülmedi. |

## Doğrulama

| Kontrol | Gerçek sonuç |
| --- | --- |
| Flutter analyze | Sorun yok |
| Flutter tüm birim/widget testleri | **332 başarılı** |
| Flutter web release build | Başarılı; WASM dry-run da geçti. Web bundle dağıtılmadı |
| Rust fmt / clippy --all-targets -D warnings | Başarılı |
| Rust unit | **4 başarılı** |
| İzole API + branding | **14 API + 1 marka/veri geçişi başarılı** |
| Rust release build | Başarılı; çalışan servis binary'si değiştirilmedi |
| Yayın alıcısı | **12 Python testi başarılı**, checkpoint/web/feed/state hata enjeksiyonları dahil |
| IP installer | **3 Python testi / 9 sandbox senaryosu başarılı**; bash syntax başarılı |
| İmzalı updater manifest araçları | **2 Node testi başarılı** |
| Native DSP | Linux ASan/UBSan başarılı; 16/32/48 kHz sentetik test; gerçek Windows kanıtı değil |
| OSV | JWT uyarısı giderildi; **2 pasif lockfile advisory nedeniyle exit 1** |

İlk denemelerde Claude'un private-field derleme hatası, aynı clientId farklı
payload isteğinin yanlışlıkla 200 dönmesi ve Flutter'ın geç gelen olay/snapshot
hataları görüldü. Doğru davranışı bekleyen kalıcı testlerden sonra düzeltildi.
Eski native kanal mock'u yeni attachment sözleşmesine uyarlandı; ownership ve
hata yayılımı beklentileri korunup yeni hazır-olmama testleri eklendi.

Testler özel loopback PostgreSQL/Valkey cluster'ıyla yapıldı; gerçek `.env`
kullanılmadı. Test altyapısının yalnız kendi child süreçleri kapatıldı. Altı canlı
Berilyon servisinin active durumları ve başlangıç zamanları değişmedi. Rust
build cache'i kanonik `target` altında paylaşıldı; çalışan API ise ayrı
`.runtime/rust-api/releases/...` binary'sidir ve ona dokunulmadı.

Geçici ayrıntılı loglar/yedek/patch:
`/tmp/berilyon-remediation-codex-20261115-x_tvxdi7`.
Esas regresyonlar depodaki test dosyalarındadır; `/tmp` kalıcı test bağımlılığı değildir.

## Yeniden doğrulama komutları

Depo kökünden:

```bash
bash scripts/flutter.sh analyze --no-pub
bash scripts/flutter.sh test --no-pub --concurrency=2
bash scripts/flutter.sh build web --release --no-pub --base-href /flutter/
cargo +1.99.1 fmt --manifest-path services/api-rust/Cargo.toml --check
cargo +1.99.1 clippy --locked --manifest-path services/api-rust/Cargo.toml --all-targets -- -D warnings
cargo +1.99.1 test --locked --manifest-path services/api-rust/Cargo.toml --lib
python3 scripts/test-flutter-release-receiver.py
python3 scripts/test-ip-discovery-install.py
python3 scripts/test-voice-filter-native.py
node --test scripts/test-flutter-update-release.mjs
```

API/branding için ayrıca kendi PostgreSQL + Valkey süreçlerini ve yalnız test
bağlantıları içeren özel bir env dosyasını hazırla. Canlı cache kullanma:

```bash
BERILYON_ENV_FILE=/absolute/path/to/isolated-test.env \
  cargo +1.99.1 test --locked --manifest-path services/api-rust/Cargo.toml \
  --test api --test branding -- --include-ignored --test-threads=1
```

Env dosyasında `DATABASE_URL` ve `VALKEY_URL` gerekir. Pub/sub kopma testinin
`CLIENT KILL TYPE PUBSUB` komutu yalnız bu özel cache'e uygulanır. Bu nedenle
sadece ayrı PG şeması sağlamak yeterli izolasyon değildir. Kapasite/yük testi
çalıştırılmaz. Yukarıdaki installer testi gerçek installer betiğini sunucuda
uygulamaz; yollar ve komutlar sandbox'a taşınır.

## Korunan davranışlar ve uyumluluk

- Auth/origin/üyelik/owner ayrımı, hash'li session token'ları ve parola kuralları
  değişmedi. Grup görselleri üyelik, kişi görselleri mevcut authenticated kişi
  arama görünürlüğüyle korunur. İmzasız veya keyfi dış URL'den görsel indirilmez.
- Eski data URL kayıtları dönüştürülmedi/silinmedi. Legacy HTTP/WS sözleşmesi
  korunur; yeni client HTTP ve WS'de görüntü bağlantısını ayrı ayrı ister.
- BigInt mesaj position ve UUID clientId retry boyunca korunur. Silme receipt'i
  içerik gövdesi yerine SHA-256 istek özeti tutar; migration öncesi edit'in özgün
  içeriği veya zaten silinmiş mesajın anahtarı geri kazanılamaz.
- Migration 001–004 değiştirilmedi; yalnız yeni [005.sql](../../services/api-rust/migrations/005.sql)
  eklenir. Startup migration yaptığından test dışında uygulama başlatılmadı.
  Eski binary'nin bilmediği media_identity insert'i için fallback trigger var;
  buna rağmen eski/yeni server worker'larını karışık şekilde çalıştırma kabulü
  yapılmadı. Tek revision/capability planıyla kontrollü server/client geçişi gerekir.
- Görüşme route değişiminden uzun yaşar. Mikrofon ownership, eski filtrenin
  yeni owner'ı kapatmaması ve callback nesnesinin process lifetime'ı korunur.
- Receiver imza, installer hash, archive path/link/size, build monotonluğu ve
  kaynak commit doğrulamaları korunur. Fingerprint web dosyalarını da bağlar.
  İlerleme journal'ı yedeklenmeden silinip farklı bundle ile devam edilmez.

## Canlıya geçişten önce kalan işler

1. GitHub hardening dalıyla uygulama dalının review/entegrasyon sırasını belirle.
   Bu uygulama dalı `.github/**`, `scripts/ci/**` ve Windows paketleme betiğini
   değiştirmez. Eski uzak main/rename workflow'ları hâlâ otomatik publish
   tetikleyebilir; bu yerel düzeltmeler uzak yayın ayarını kendiliğinden kapatmaz.
2. [TLS/discovery operasyon planını](../operations/TLS_DISCOVERY_REMEDIATION.md)
   ayrı onaylı operatör işi olarak uygula; yeni sertifika/yenileyici kabul edilmeden
   eski renewal'ı kapatma. TLS bypass eklenmedi.
3. 005 migration için özel DB yedeği ve rollback kabulü; yükseltilmiş API ile yeni
   istemci capability'lerinin birlikte kabulü. Mevcut Preview build +48 üzerine
   aynı installer adıyla yeni kod yayımlama; gerçek yayın öncesi yeni build gerekir.
4. Temiz Windows build/kurulum, mikrofon formatı, iki cihazlı ses/video/paylaşım,
   kişi sesi ve gecikmiş cleanup/rejoin; N→N+1 imzalı updater kabulü. Bu kontrol
   fiziksel ortam gerektirir; mock/ASan testi bunun yerine geçmez.
5. Dosya retention/orphan/kota politikası ve TECH-014 ürün kapsamı kararları.
   Tema/refactoring maddeleri ayrı kapsamda ele alınmalı; mevcut kaynak yeniden
   yazılmadı. Pasif lockfile advisory'leri hedef platform bazında triage edilmeli.

Repo koruması, yeni environment secret/approval ayarları, branch temizliği veya
GitHub depo yeniden adlandırma bu çalışmada yapılmadı. Mevcut PR #21 ve
`rename/berilyon` çalışma ağacının AGENTS.md değişikliği korunur.

## Değişen dosyalar

Dosya listesi aşağıdaki son yerel Git diff'inden üretilmiştir. Arşivlenen veya
silinen eski belge yok; ayrıntılar yeni raporlara eklendi.

- Düzenlendi: [apps/flutter/lib/app/app.dart](../../apps/flutter/lib/app/app.dart)
- Düzenlendi: [apps/flutter/lib/core/network/api_problem.dart](../../apps/flutter/lib/core/network/api_problem.dart)
- Düzenlendi: [apps/flutter/lib/core/network/http_transport.dart](../../apps/flutter/lib/core/network/http_transport.dart)
- Düzenlendi: [apps/flutter/lib/core/realtime/events_client.dart](../../apps/flutter/lib/core/realtime/events_client.dart)
- Düzenlendi: [apps/flutter/lib/data/models/chat_message.dart](../../apps/flutter/lib/data/models/chat_message.dart)
- Düzenlendi: [apps/flutter/lib/data/repositories/remote_workspace_repository.dart](../../apps/flutter/lib/data/repositories/remote_workspace_repository.dart)
- Düzenlendi: [apps/flutter/lib/data/services/berilyon_api_service.dart](../../apps/flutter/lib/data/services/berilyon_api_service.dart)
- Düzenlendi: [apps/flutter/lib/data/services/media/livekit_media_service.dart](../../apps/flutter/lib/data/services/media/livekit_media_service.dart)
- Düzenlendi: [apps/flutter/lib/data/services/media/noise/voice_filter_native.dart](../../apps/flutter/lib/data/services/media/noise/voice_filter_native.dart)
- Oluşturuldu: [apps/flutter/lib/data/services/media/participant_identity.dart](../../apps/flutter/lib/data/services/media/participant_identity.dart)
- Oluşturuldu: [apps/flutter/lib/data/services/profile_image_cache.dart](../../apps/flutter/lib/data/services/profile_image_cache.dart)
- Düzenlendi: [apps/flutter/lib/features/chat/view_models/message_search_view_model.dart](../../apps/flutter/lib/features/chat/view_models/message_search_view_model.dart)
- Düzenlendi: [apps/flutter/lib/features/chat/view_models/people_search_view_model.dart](../../apps/flutter/lib/features/chat/view_models/people_search_view_model.dart)
- Düzenlendi: [apps/flutter/lib/features/groups/view_models/create_group_view_model.dart](../../apps/flutter/lib/features/groups/view_models/create_group_view_model.dart)
- Düzenlendi: [apps/flutter/lib/features/groups/view_models/group_settings_view_model.dart](../../apps/flutter/lib/features/groups/view_models/group_settings_view_model.dart)
- Düzenlendi: [apps/flutter/lib/features/groups/views/group_header.dart](../../apps/flutter/lib/features/groups/views/group_header.dart)
- Düzenlendi: [apps/flutter/lib/features/groups/views/group_settings_dialog.dart](../../apps/flutter/lib/features/groups/views/group_settings_dialog.dart)
- Düzenlendi: [apps/flutter/lib/features/groups/views/groups_page.dart](../../apps/flutter/lib/features/groups/views/groups_page.dart)
- Düzenlendi: [apps/flutter/lib/features/home/views/home_profile_panel.dart](../../apps/flutter/lib/features/home/views/home_profile_panel.dart)
- Düzenlendi: [apps/flutter/lib/features/profile/view_models/profile_view_model.dart](../../apps/flutter/lib/features/profile/view_models/profile_view_model.dart)
- Düzenlendi: [apps/flutter/lib/features/profile/views/profile_card.dart](../../apps/flutter/lib/features/profile/views/profile_card.dart)
- Düzenlendi: [apps/flutter/lib/features/profile/views/user_banner_header.dart](../../apps/flutter/lib/features/profile/views/user_banner_header.dart)
- Düzenlendi: [apps/flutter/lib/ui/core/avatar.dart](../../apps/flutter/lib/ui/core/avatar.dart)
- Düzenlendi: [apps/flutter/lib/ui/core/draft_edit.dart](../../apps/flutter/lib/ui/core/draft_edit.dart)
- Düzenlendi: [apps/flutter/lib/ui/core/group_avatar.dart](../../apps/flutter/lib/ui/core/group_avatar.dart)
- Oluşturuldu: [apps/flutter/lib/ui/core/profile_image_bytes.dart](../../apps/flutter/lib/ui/core/profile_image_bytes.dart)
- Düzenlendi: [apps/flutter/test/m1_widgets_test.dart](../../apps/flutter/test/m1_widgets_test.dart)
- Oluşturuldu: [apps/flutter/test/remediation_images_and_pagination_test.dart](../../apps/flutter/test/remediation_images_and_pagination_test.dart)
- Oluşturuldu: [apps/flutter/test/remediation_message_integrity_test.dart](../../apps/flutter/test/remediation_message_integrity_test.dart)
- Oluşturuldu: [apps/flutter/test/remediation_native_filter_status_test.dart](../../apps/flutter/test/remediation_native_filter_status_test.dart)
- Düzenlendi: [apps/flutter/test/voice_filter_native_test.dart](../../apps/flutter/test/voice_filter_native_test.dart)
- Oluşturuldu: [apps/flutter/windows/audio/capture_status.h](../../apps/flutter/windows/audio/capture_status.h)
- Düzenlendi: [apps/flutter/windows/audio/noise_channel.cpp](../../apps/flutter/windows/audio/noise_channel.cpp)
- Düzenlendi: [apps/flutter/windows/audio/tests/voice_denoiser_test.cpp](../../apps/flutter/windows/audio/tests/voice_denoiser_test.cpp)
- Oluşturuldu: [docs/audits/TECHNICAL_REMEDIATION.md](../../docs/audits/TECHNICAL_REMEDIATION.md)
- Oluşturuldu: [docs/operations/TLS_DISCOVERY_REMEDIATION.md](../../docs/operations/TLS_DISCOVERY_REMEDIATION.md)
- Düzenlendi: [scripts/install-ip-discovery.sh](../../scripts/install-ip-discovery.sh)
- Düzenlendi: [scripts/receive-flutter-release.py](../../scripts/receive-flutter-release.py)
- Düzenlendi: [scripts/test-flutter-release-receiver.py](../../scripts/test-flutter-release-receiver.py)
- Oluşturuldu: [scripts/test-ip-discovery-install.py](../../scripts/test-ip-discovery-install.py)
- Düzenlendi: [services/api-rust/Cargo.lock](../../services/api-rust/Cargo.lock)
- Düzenlendi: [services/api-rust/Cargo.toml](../../services/api-rust/Cargo.toml)
- Oluşturuldu: [services/api-rust/migrations/005.sql](../../services/api-rust/migrations/005.sql)
- Düzenlendi: [services/api-rust/src/auth.rs](../../services/api-rust/src/auth.rs)
- Düzenlendi: [services/api-rust/src/calls.rs](../../services/api-rust/src/calls.rs)
- Düzenlendi: [services/api-rust/src/chat.rs](../../services/api-rust/src/chat.rs)
- Düzenlendi: [services/api-rust/src/database.rs](../../services/api-rust/src/database.rs)
- Düzenlendi: [services/api-rust/src/events.rs](../../services/api-rust/src/events.rs)
- Düzenlendi: [services/api-rust/src/images.rs](../../services/api-rust/src/images.rs)
- Düzenlendi: [services/api-rust/src/lib.rs](../../services/api-rust/src/lib.rs)
- Düzenlendi: [services/api-rust/src/people.rs](../../services/api-rust/src/people.rs)
- Düzenlendi: [services/api-rust/src/product.rs](../../services/api-rust/src/product.rs)
- Düzenlendi: [services/api-rust/tests/api.rs](../../services/api-rust/tests/api.rs)
- Düzenlendi: [services/api-rust/tests/branding.rs](../../services/api-rust/tests/branding.rs)
