# Berilyon — proje ve çalışma rehberi

Son kaynak/dokümantasyon incelemesi: **14 Kasım 2026**.
Kanonik kök: `/home/qubezone/Berilyon`. Üst dizindeki `AGENTS.md` de geçerlidir.
Bu dosya kaynak incelemesine dayanır; testlerin veya gerçek cihaz kabulünün
her zaman başarılı olduğuna dair bir sertifika değildir. Tarihli gözlemleri
sonraki çalışmalarda yeniden doğrulayın.

## Amaç ve ürün kapsamı

Berilyon, arkadaşlar arasında özel mesajlaşma, grup sohbeti, dosya paylaşımı,
sesli/görüntülü görüşme ve ekran paylaşımı sağlayan bağımsız uygulamadır.
Mevcut veri modeli Discord benzeri sunucu/kanal ağacı değil, `direct` ve
`group` türündeki sohbetlerdir. Yeni tasarımdaki grup alanlarını topluluk
altyapısı veya herkese açık keşif sistemi olarak yorumlamayın.

- Ortak ürün arayüzü Flutter/Dart'tır; etkin yayın hedefleri web ve Windows x64
  Preview'dur. Diğer platformlarda runner bulunması yayımlanmış destek değildir.
- Aktif HTTP API, WebSocket ve arka plan işleri `services/api-rust` altındadır.
  Eski Node API'ye proxy veya alt süreç üzerinden bağımlılık yoktur.
- 29 Ekim kararıyla Electron iptal edilmiştir; eski masaüstü paketini,
  yükleyicisini veya güncelleme kanalını rutin çalışmada geri getirmeyin.
- 6 Kasım kararıyla backend Rust'a taşınmıştır; API düzeltmelerini Rust'a yapın.
- 14 Kasım kararıyla tek aktif proje Berilyon'dur. Önceki rehberdeki
  "Keep the prototype running" talimatı bu kararla geçersizdir. Kullanıcı açıkça
  istemedikçe diğer projeleri veya prototip servislerini başlatmayın.

## Mimari ve önemli dizinler

```text
apps/flutter/
  lib/main.dart                    Flutter başlangıcı
  lib/app/                         composition root, router, oturum kapsamı
  lib/core/                        config/discovery, HTTP/WS, güvenli oturum, platform
  lib/data/models/                 kişi, sohbet, mesaj, çağrı, tercih modelleri
  lib/data/repositories/           snapshot/olay birleştirme ve uygulama durumu
  lib/data/services/               API, LiveKit, aygıt, görsel, güncelleme adaptörleri
  lib/features/                    auth/chat/friends/groups/calls/profile/home/
                                   settings/appearance ekranları ve ViewModel'leri
  lib/ui/core/                     ortak bileşenler, tema, splash, kişi menüsü
  windows/runner/                  pencere, tepsi, tek örnek, sistem ses aygıtları
  windows/audio/                   yerel RNNoise adaptörü ve DSP testi
  web/audio/                      AudioWorklet ve paketlenmiş RNNoise WASM
  third_party/rnnoise/             upstream bağımlılık ve provenance/lisansları
  test/                           Flutter birim/widget ve ayrı tarayıcı testleri
  android/ios/linux/macos/         platform runner ve izin yapılandırmaları
services/api-rust/
  src/                            Rust API ve worker modülleri
  migrations/                     eski marka geçişi ve 001–004 şemaları
  tests/                          API, veri geçişi ve opt-in kapasite testleri
scripts/                          derleme, yayın, imza, keşif ve denetim araçları
.github/workflows/                Rust CI ve Flutter web/Windows/yayın işleri
docs/                             tarihli kararlar, özellik ve yayın notları
packages/web/dist/                hosttaki eski React referansının derlenmiş çıktısı
.runtime/                         özel veri, yayınlar, loglar, yedekler; Git dışında
.tools/                           hosta özel araç/binary'ler; Git dışında
third-party-licenses/              üçüncü taraf lisans kayıtları
```

`packages/` bütünü `.gitignore` kapsamındadır. Bu çalışma ağacında
`packages/api`, `packages/client`, `packages/contracts` ve `packages/web/src`
yoktur. React referansı yerel `/reference/` yolunda yanıt veriyor olsa da kaynak
ve yeniden üretilebilir derleme zinciri bu depoda mevcut değildir. Kökte
`package.json` yoktur; kök dizini npm monorepo gibi kullanmayın.

### İstemci katmanları ve veri akışı

- `BootstrapApp`: Windows eski veri geçişi → servis keşfi → `AppDependencies`.
  İlk kareden itibaren en az beş saniyelik splash ile oturum yükleme paraleldir.
- `AppDependencies`: transport, oturum, tercihler, aygıtlar, bildirim sesleri,
  güncelleme ve tepsi servislerini oluşturur.
- Giriş sonrasında kişi kimliğiyle anahtarlanan `WorkspaceHost` / `WorkspaceScope`
  oluşur. Repository ve görüşme ömrü sayfa değişiminden uzundur; oturum kapanınca
  kapsam, WS ve medya temizlenir.
- Görünümler → ViewModel → repository → service/platform adaptörü akışını koruyun.
  ViewModel'lerde `BuildContext`, doğrudan HTTP, LiveKit veya dosya I/O kullanmayın.
  Mevcut composition root bağlantıları `lib/app/dependencies.dart` içindedir.
- Mesaj gönderimi: yerel `PendingMessage` ve UUID `clientId` → API işlemi →
  PostgreSQL mesaj + outbox → Valkey pub/sub → WS → repository birleştirmesi.
  HTTP onayı ve WS olayı aynı mesajı çoğaltmamalıdır.
- WS `ready/recover: reload` veya yeniden bağlanma sonrası otorite HTTP
  snapshot'larıdır; outbox, her istemciye kalıcı olay tekrar oynatımı sağlamaz.
  Olay ID tekilleştirmesi, nesil/revizyon kontrolleri ve silme izleri korunmalıdır.
- Görüşme: API çağrı kaydı/kabul → kısa ömürlü LiveKit JWT → Flutter `Room`.
  Sinyalleşme WS'de, ses/video/ekran trafiği LiveKit/WebRTC'dedir.
- Görünüm ayarları origin bazlı cihaz kaydıdır. Aygıt ayarları kurulum bazlı,
  kişi ses seviyeleri dinleyen hesap + uzak kişi bazlıdır; sunucuda eşitlenmez.
  Presence tercihi ise sunucuda hesap kapsamında saklanır.

### Flutter state yönetimi, widget ve route yapısı

Bu istemci **katmanlı, MVVM benzeri ve elle bağımlılık verilen** bir yapıdır.
Provider, Riverpod, Bloc/Cubit, GetX veya bir service-locator paketi kullanılmaz;
`ChangeNotifier` kullanılması tek başına Provider kullanıldığı anlamına gelmez.

- Değişebilir uygulama durumu ilgili session/workspace/calls/preferences/devices/
  updates repository'lerinde; ekran durumu `features/*/view_models` altındadır.
  Bazı saf repository/yardımcı sınıflar notifier değildir. Repository ve
  ViewModel dinleyicileri `dispose` sırasında kaldırılır.
- Widget'lar `ListenableBuilder`, `Listenable.merge`, `ValueListenableBuilder`
  ile dinler. Geçici form/seçim/controller/hover durumu `StatefulWidget.setState`
  içinde kalır. `pageOwnsCaption`, başlık çubuğu koordinasyonu için sınırlı bir
  `ValueNotifier<bool>`; `PersonMenuScope` özel bir `InheritedWidget`'tır.
- Bağımlılıklar `AppDependencies` ve `WorkspaceScope` ile kurulur; testlerde fake
  repository, transport ve platform adaptörleri verilir. Mevcut mimariyi koruyun;
  rutin geliştirmede state yönetim çatısını değiştirmeyin.
- Uygulama route'ları `lib/app/app.dart` içindeki `GoRouter` ile tanımlanır.
  `MaterialApp.router`, başlangıç `/home`, `refreshListenable: d.auth` kullanılır.

| Route | Güncel davranış |
| --- | --- |
| `/login` | `LoginView`; oturum yokken diğer yollardan buraya yönlendirme |
| `/home` | modern masaüstü ana sayfa, klasik pano veya dar ekran sohbet listesi |
| `/chats` | sohbet listesi; dar ekranda ortak liste akışı |
| `/friends`, `/groups` | arkadaşlar ve grup listesi |
| `/chat/:id`, `/group/:id` | seçilen sohbet ve mevcut görüşme bileşenleri |
| `/invite/:token` | giriş sonrası davet katılma akışı |

`ShellRoute` gerçek gövdeyi `WorkspaceHost` içinde seçer; alt `GoRoute`
builder'larındaki `SizedBox.shrink()` mevcut tasarımın parçasıdır, eksik ekran
kanıtı değildir. Shell, hesap ID'siyle anahtarlanır ve `state.uri.path` alır.
Giriş sonrası `from` yalnız izinli route biçimleriyle kabul edilir.
Normal gezinme `context.go`, modal/profile/settings/image editor işlemleri
`showDialog` / `Navigator.pop` kullanır. Diyaloğa özel ViewModel oluşturma ve
temizleme işini koruyun. Route değişiminde görüşmeyi yeniden oluşturmayın.
Native işletim sistemi deep-link/App Link/Universal Link yapılandırmasının
GoRouter route tanımlarından ayrı olduğunu unutmayın; mevcut runner'larda bu
bağlantının tamamlandığına dair yapılandırma bulunmadı.

Ekran gövdesi `features/*/views`, ortak görsel bileşenler `ui/core` içindedir.
`WorkspaceHost` mevcut akışta `<760px` dar yerleşim ve `>=900px` modern masaüstü
eşiği kullanır; aradaki genişlik klasik geniş yerleşimdir. Grup üye paneli ayrıca
1150px/tercih koşuluna bağlıdır. Bunlar cihaz işletim sistemi tespiti değildir.

### Dart modelleri, API ve cihaz verisi

- `Person`, `Relationship`, `Conversation`, `ChatMessage`, `Attachment`,
  `MessagePage`, `Call`, `MediaAccess`, `PendingMessage`, `PresenceSnapshot`,
  aygıt/ekran kaynağı/güncelleme ve tercih modelleri `data/models` altındadır.
  JSON dönüşümleri elle yazılmış `fromJson` factory'leridir; Freezed,
  json_serializable veya build_runner üretim hattı yoktur.
- Kalıcı kişi ID'si, giriş `handle`'ı ve herkese açık `username#discriminator`
  farklı alanlardır. Mesaj `position` değeri String gelir ve BigInt ile sıralanır;
  web sayı hassasiyetini kaybettirecek dönüşüm yapmayın. `PendingMessage.clientId`
  ve ilk oluşturulma zamanı yeniden denemede korunur.
- `BerilyonApiService` HTTP sözleşmesini modellere çevirir; `HttpTransport`
  JSON/binary istek, timeout, boyut ve `ApiProblem` hata sınırını uygular.
  Web BrowserClient/çerez, native IOClient/origin+güvenli token adaptörü kullanır.
  `EventsClient` WebSocket olaylarını repository'ye taşır; mesaj gönderimi HTTP'dir.
- **Firebase entegrasyonu yoktur:** firebase_core/auth, Firestore, Realtime
  Database, FCM paketleri veya Firebase başlangıç/config dosyaları bulunmadı.
  Flutter doğrudan PostgreSQL'e bağlanmaz; veritabanına Rust API erişir.
  SQLite/sqflite/Hive/Isar veya kalıcı çevrimdışı mesaj veritabanı da yoktur;
  mesaj cache'i ve bekleyen gönderimler süreç belleğindedir.
- SharedPreferences görünüm/medya tercihleri ve update watermark için;
  flutter_secure_storage native oturum için kullanılır. Bunları mesaj DB'si
  veya cihazlar arası senkronizasyon olarak tanımlamayın. Görünüm kaydı
  `berilyon.ui.v1.<origin>`, medya kaydı `berilyon.media.v1` anahtarındadır.

### Tema, renk ve tasarım sistemi

Temel yapı `ThemeData(useMaterial3: true)` + `ColorScheme` +
`BerilyonStyle extends ThemeExtension` + `AppPreferences`'tır.
`theme_presets.dart` dokuz palet içerir: classic, night, ocean, forest, sunset,
rose, amoled, light, contrast. `presetFor`, açık/koyu türü uyuşmazsa ilgili
varsayılana döner. `BerilyonStyle` renkler kadar menü genişliği, panel/boşluk,
köşe, avatar ve mesaj yerleşimini taşır. Tercih değişimleri anında yayınlanır,
cihaz yazmaları sıralanır. Tema JSON import/export/reset vardır.

**Modern masaüstü istisnası:** `features/home/views/home_theme.dart` içindeki
`berilyonWorkspaceTheme`, ortak renkleri sabit mor/koyu paletle ve `light=false`
ile ezer. `WorkspaceHost` bunu modern gövdeye ve `_workspaceDialog` üzerinden
bazı diyaloglara uygular. Yazı/yerleşim tercihleri kopyalanırken genel açık tema,
palet ve vurgu/panel renkleri bu alanda aynı biçimde görünmez. Profil/giriş gibi
bazı bileşenlerde de sabit renkler vardır. Eski belgelerdeki "tema her yerde
uygulanır" yorumunu bugünkü davranış olarak taşımayın; bunu kendiliğinden
düzeltme veya tasarım değişikliği gerekçesi saymayın.

Paket fontu `BerilyonSans` adıyla DejaVu Sans regular/bold'dur. Diğer font
seçimleri sistem fontuna dayanır, aynı görünüm her platformda garanti değildir.
`MediaQuery.textScaler` sistem ölçeğiyle `uiScale`'i çarpar; hareket azaltma
`disableAnimations` ve tema animasyon süresine aktarılır. Yeni UI değişikliğinde
klasik/modern, dar/geniş, uzun metin ve erişilebilirlik ölçeğini ayrı değerlendirin.

### Platform yapılandırmasının gerçek kapsamı

| Hedef | Kaynaktaki yapılandırma ve sınır |
| --- | --- |
| Web | conditional JS interop, HttpOnly tarayıcı çerezi, aynı-origin API/WS, AudioWorklet/WASM; `/flutter/` base-href; paylaşım tarayıcı seçicisiyle |
| Windows | C++ runner; `berilyon/window`, `berilyon/tray`, `berilyon/voice_filter` kanalları; tek örnek/tepsi/başlık, RNNoise ve ekran kaynağı seçimi; kurulum sürümüne özel imzalı updater |
| Android | Kotlin runner; `com.qubezone.berilyon_flutter`; minSdk en az 24, Java/JVM 17; ağ/kamera/mikrofon/Bluetooth izin bildirimleri, cleartext ve backup kapalı; release signing bloğu yapılandırılmamış |
| iOS | Swift runner; kamera/mikrofon kullanım açıklamaları ve audio background mode; push/ReplayKit/mağaza yayın hattı tamamlanmış değil |
| macOS | Swift runner; sandbox, ağ istemcisi, kamera/mikrofon ve kullanıcı seçili dosya entitlement'ları; özel ekran yakalama/güncelleme adaptörü yok |
| Linux | GTK3/CMake runner; native güvenli depolama için Secret Service gereksinimi; Windows'a özel pencere/tepsi/ekran paylaşımı desteği varsayılmaz |

Manifestte izin bildirilmiş olması runtime izin/cihaz kabulünün yapıldığını
göstermez. Android/iOS/macOS/Linux için kurulu Windows updater'ını yeniden
kullanmayın; mevcut factory bu hedeflerde yapılandırılmamış durumunu döndürür.

### Sunucu modülleri ve veri modeli

| Modül | Sorumluluk |
| --- | --- |
| `main.rs`, `config.rs`, `lib.rs` | ayarlar, bağlantılar, router, origin/rate/body sınırları, kapanış |
| `auth.rs` | scrypt/bcrypt girişi, hash'li oturum token'ları, oturum iptali |
| `chat.rs`, `people.rs` | sohbetler, üyelik, mesaj/arama, arkadaşlık ve kişi arama |
| `product.rs`, `images.rs` | profil/grup görselleri, dosyalar, davetler ve doğrulama |
| `presence.rs` | online/idle/dnd/invisible, oturum aktivitesi, görünmezlik filtresi |
| `events.rs` | kullanıcı başına sınırlı WS kuyruğu, pub/sub hub, transactional outbox |
| `calls.rs` | arama yaşam döngüsü, JWT, heartbeat, dayanıklı medya temizleme işleri |
| `database.rs`, `migrations/` | transaction/advisory lock ile şema ve eski marka geçişi |
| `reference.rs`, `error.rs` | eski referans çıktı sunumu ve ortak hata yanıtı |

Tablolar `berilyon_` önekini kullanır: people, sessions, conversations, members,
messages, relationships, invites, files, calls, call_participants, events,
deliveries, media_jobs, migrations ve presence_preferences. Dosya baytları
PostgreSQL `bytea`, profil görselleri base64 data URL olarak saklanır.
Presence tablosu numaralı migration'lara ek olarak `presence::migrate` ile kurulur.
API başlatmak, `RUST_WORKERS=0` olsa bile migration çalıştırır.

## Teknolojiler ve bağımlılıklar

- Flutter **3.44.7**, Dart **3.12.2**; `.flutter-version`, `.fvmrc`,
  `pubspec.yaml` ve `pubspec.lock` birlikte değerlendirilir.
  `pubspec.yaml` Dart aralığı `>=3.12.0 <4.0.0`, istemci sürümü `0.1.1+48`.
  SDK sürümü, paket constraint'i ve çözümlenmiş lock sürümü farklı kavramlardır;
  örneğin `cupertino_icons ^1.0.8` mevcut lock'ta `1.0.9`'dur. Kilit dosyasını
  yalnız dosya adı üzerinden değil gerçek çözümleme kaydı olarak okuyun.
- Durum yönetimi `ChangeNotifier` / `Listenable`, gezinme `go_router`;
  HTTP `http`, WS `web_socket_channel`, tercihler `shared_preferences`,
  native oturum `flutter_secure_storage`, dosyalar `file_selector`.
- Medya sürümleri bilerek sabit: `livekit_client 2.13.2`, `flutter_webrtc 1.6.3`,
  `dart_webrtc 1.8.2`. Audio processor, SDK iç roomOptions erişimi ve web audio
  elemanı CID eşlemesi sürüm bağımlıdır; yükseltmede ilgili regresyonları çalıştırın.
- Güncelleme imzası `cryptography` Ed25519, paket hash'i `crypto` SHA-256;
  bildirim sesleri `audioplayers`, dosya konumları `path_provider`.
- Rust **1.99.1**, edition 2024; `Cargo.lock` güncel sürümlerin kaynağıdır.
  İnceleme anında Axum 0.8.9, Tokio 1.54.1, SQLx 0.8.6, redis 0.32.7,
  reqwest 0.12.28 ve jsonwebtoken 9.3.1 kilitlidir.
- PostgreSQL 18, Valkey, LiveKit, nginx ve cloudflared; dağıtım araçları Python,
  Bash, Node.js ve PowerShell/Inno Setup; Windows adaptörleri C++/CMake.
- RNNoise kaynak/model ve web WASM provenance kaydı
  `apps/flutter/third_party/rnnoise/PROVENANCE.md` içindedir. Ses yerelde işlenir.

## Koddan doğrulanan özellikler ve sınırlar

- Giriş/çıkış, oturum geri yükleme; kişi/etiket arama; arkadaşlık isteği/kabulü.
- DM ve en çok 100 üyeli grup, grup profil/ikon/banner, davet üretme ve katılma.
- Mesaj geçmişi, idempotent gönderim/yeniden deneme, düzenleme/silme, sohbet içi
  arama, dosya gönderme/indirme ve yetkili görsel önizleme.
- Kişisel profil/bio/avatar/banner, GIF koruma/kırpma/oynatma; görünüm ayarları,
  modern/klasik masaüstü, erişilebilir metin ölçeği ve hareket azaltma.
- Çevrimiçi/uyuyor/DND/görünmez; 30 saniyelik yoklama, beş dakika uygulama içi
  hareketsizlik. DND mesajı/aramayı engellemez, yerel bildirim sesini susturur.
- Ses/video, mute/deafen, aygıt tercihleri, kişi ses seviyesi, Windows/web RNNoise.
- Windows ekran/pencere seçimi; web tarayıcı seçicisi. Windows sistem sesi yoktur;
  web paylaşım sesi tarayıcı/kaynak/izne bağlıdır. Linux/macOS/mobil ekran
  paylaşımı ürün kodunda etkin değildir.
- Windows tek örnek, özel başlık çubuğu, tepsi ve imzalı otomatik güncelleme
  altyapısı vardır. Güncelleme adapteri yalnız kurulu Windows sürümünde ve
  geçerli derleme parametreleriyle etkinleşir; portable için aynı kabul yapılmaz.

Bilinen işlev boşlukları:

- Kayıt formu ve istemci isteği var; Rust router'da `/v1/auth/register` yoktur.
  Mevcut kod, kayıt kapalı yanıtını kullanıcıya açıklar. Hesap oluşturma yönetici
  aracının bu depoda tamamlandığını varsaymayın. Google/OAuth akışı da yoktur.
- `remove_member` ve `BerilyonApiService.removeMember` var; Flutter'da bu metoda
  çağrı noktası yoktur. Üye çıkarma/gruptan ayrılma arayüzü tamamlanmış değildir.
- Grup sahibinin başkasının mesajını silme yetkisi sunucuda vardır; Flutter
  `MessageBubble` işlem menüsü yalnız `mine` mesajlarda görünür.
- Klasik görünümde `workspace_view.dart` içindeki Bildirimler düğmesi boştur;
  bildirim merkezi ve mobil push/işletim sistemi bildirim altyapısı yoktur.
- Engelleme/arkadaş çıkarma, contacts/nobody görünürlük politikası, kişisel
  klasörler, çoklu hesap, gelişmiş/global arama, topluluk/kanal modeli, E2EE ve
  kayıt/klip mevcut uçtan uca özellikler değildir. Görünmez durum uygulanmıştır;
  eski ürün planındaki bütün presence maddelerini eksik saymayın.
- `Person.joinedAt`/`verified` istemcide desteklenir; mevcut Rust kişi
  projeksiyonları bu alanları üretmez. Katılım tarihi/rozetin gerçek hesaplarda
  mutlaka görüneceğini varsaymayın.

Güncel limitler: mesaj 4000 sunucu Unicode karakteri ve en çok 5 ek; ek 10 MiB;
geçmiş sayfası 50, sohbet içi arama 2–100 karakter/en çok 50 sonuç; kişi arama
2–37 karakter/en çok 20 sonuç. Sohbet listesi en çok 100, ilişki listesi en çok
500 kayıt döndürür; bu listelerde cursor yoktur. İstemci mesaj cache'i sohbet
başına 1000, en çok 20 sohbet ve toplam 50 bekleyen mesajla sınırlıdır.
1000 mesajlık pencere dolunca daha eski geçmişi yükleme cursor'u kapanır.

## Kodlama ve korunacak davranışlar

- Mevcut Dart biçimini, `flutter_lints`, dosya/modül adlandırmasını ve
  platforma göre conditional import sınırlarını izleyin. Native/web bağımlılıklarını
  ortak görünüm veya modele taşımayın. Rust için rustfmt ve clippy kontrolleri var.
- Asenkron sonuçlarda disposed/nesil/sohbet/çağrı kimliği kontrollerini,
  sıralanmış yazmaları ve abonelik temizliğini koruyun. Eski pencere veya çağrının
  sonucu yeni hesaba/çağrıya uygulanmamalıdır.
- Web oturumu tarayıcının HttpOnly çerezindedir. Native token origin bazlı güvenli
  depodadır; depolama hatasında düz dosya/localStorage/parola saklama fallback'i
  eklemeyin. Çıkış ilgili oturumu iptal eder; diğer oturumları sonlandırmamalıdır.
- Mutasyonlarda ve WS'de origin kontrolü, CORS, üyelik/sahiplik ve hız sınırlarını
  koruyun. DM'yi başlatmış olmak karşı tarafın mesajını silme yetkisi vermez.
  Grup sahibi grup mesajını silebilir; düzenleme yalnız yazara aittir.
- SQL parametrelerini ve transaction + outbox atomikliğini koruyun.
  `clientId` tekrarında mesaj/olay çoğalmamalı; başka içerikle tekrar 409'dur.
- Discovery HTTP isteği oturum veya medya token'ı taşımaz; HTTPS, yönlendirme
  yasağı, 2048 bayt ve kaynak başına altı saniye sınırları korunur.
  IP yalnız keşif/güncelleme girişidir; API origin ve medya için ayrı izin
  kontrolleri vardır. TLS kontrolünü veya origin izin listesini gevşetmeyin.
- Update manifestinde exact payload Ed25519, SHA-256, boyut, süre, kanal/platform,
  aynı origin ve build/replay kontrolleri korunur. Aktif/gelen/bağlanan çağrı ve
  medya kapanışı sürerken kurulum yapılamaz; web zorla yenilenmez.
- Kamera açık kullanıcı eylemi olmadan başlamaz. Windows paylaşımında kaynak
  açıkça seçilir; ilk ekran otomatik seçilmez. Ses aygıt hatası gelen medyayı
  gereksiz yere kapatmamalıdır. RNNoise ile ikinci gürültü filtresini üst üste
  eklemeyin; yankı engelleme ayrı kullanıcı tercihidir.
- Görünüm import/reset işlemi ses, aygıt ve geliştirici tercihlerini silmemelidir.
  Kişi ses seviyesi Windows'ta en çok %200, web/diğer native'de %100'dür.
- Mevcut hesap ID'leri, parola hash'leri, mesajlar, dosyalar ve Windows kullanıcı
  verisi korunmalıdır. `000_legacy_brand.sql`, `core/migration` ve
  `scripts/windows/legacy-install.iss` eski ad içerse de uyumluluk kodudur.
- Bu ağaç ayrı birinci taraf uygulamadır. Prototip/arşivden kaynak, şema,
  migration, test veya paket ağacı kopyalamayın; `@backspace/*` import etmeyin.
  Kullanıcının sahiplik beyanına dayanan görsel/tasarım korunabilir; karışık
  dosyalar yeniden kullanım öncesi provenance incelemesi gerektirir.
  Birinci taraf lisansı `LICENSE`, üçüncü taraf lisansları kendi kayıtlarıdır.
  Bu rehber hak devri veya hukuki clean-room sertifikası değildir.
- `.env`, `.runtime`, `.tools`, DB dump, anahtar, özel yapılandırma ve
  çalıştırılabilir yayın dosyalarını commit etmeyin; sırları loga/sohbete basmayın.

## Çalıştırma ve doğrulama komutları

Komutlar depo kökünden verilmiştir. Bunlar sonraki geliştirmeler için rehberdir;
14 Kasım analizinde test/build/publish veya migration çalıştırılmadı.
Yalnız kaynak/doküman okuma, statik kontroller ve yerel GET sağlık kontrolleri yapıldı.

```bash
# Kilitli Flutter bağımlılıkları ve temel kontroller
bash scripts/flutter.sh pub get --enforce-lockfile
bash scripts/flutter.sh analyze --no-pub
bash scripts/flutter.sh test --no-pub

# Rust: rust-toolchain.toml'un bulunduğu dizinden
cd services/api-rust
cargo fmt --check
cargo clippy --locked --all-targets -- -D warnings
cargo test --locked --lib
cargo build --locked --release
```

Rust entegrasyonu ayrı PostgreSQL + Valkey ve özel test ortam dosyasıyla:

```bash
cd services/api-rust
BERILYON_ENV_FILE=/absolute/path/to/isolated-test.env \
  cargo test --locked --test api --test branding -- --include-ignored
```

`test.env` en az `DATABASE_URL` ve `VALKEY_URL` içerir. Testler rastgele
PostgreSQL şemaları/sentetik hesaplar kullanır; buna rağmen bazı Valkey
presence/pubsub anahtarları sabittir. Tam izolasyon için canlı cache kullanmayın.
Varsayılan cargo test'in ignored entegrasyonları çalıştırmadığını belirtin.
Kapasite testi ayrıca opt-in/destructive'dir; normal entegrasyonla karıştırmayın.

```bash
# İzole aday API; verilen ortamın DB'sine startup migration uygular.
# Ayrı test DB/Valkey ve uygun PUBLIC_ORIGIN/AUTH_MODE ayarları gerekir.
BERILYON_ENV_FILE=/absolute/path/to/isolated-test.env \
BERILYON_ROOT="$PWD" RUST_PORT=3108 RUST_WORKERS=0 \
  services/api-rust/target/release/berilyon-api

# Ayrı localhost geliştirme ortamına Flutter bağlama örneği
bash scripts/flutter.sh run -d linux \
  --dart-define=BERILYON_API_ORIGIN=http://127.0.0.1:3108 \
  --dart-define=BERILYON_ALLOW_LOCAL=true

# Üretim DSP / paket-imza araçları için odaklı kontroller
python3 scripts/test-voice-filter-native.py
node --test scripts/test-flutter-update-release.mjs
python3 scripts/test-flutter-release-receiver.py
```

Linux native için GTK3/libsecret/PulseAudio geliştirme paketleri ve açık Secret
Service anahtarlığı gerekir. Web arayüzünde API/WS aynı origin proxy'de olmalıdır;
yalnız statik bundle sunmak yeterli değildir.
`node scripts/test-voice-filter-web.cjs` ayrıca Playwright/Chromium ister.
Web kişi seviyesi testi ayrı Chrome hedefiyle çalışır:
`bash scripts/flutter.sh test --platform chrome test/browser/participant_volume_web_test.dart`.
SDK yolu `FLUTTER_BIN`, PATH, `~/araclar/development/flutter/bin/flutter` veya
`~/.local/share/berilyon-tools/flutter/bin/flutter` üzerinden çözülür.
`~/araclar` bu hostta `Diger-Dosyalar/araclar` konumuna uyumluluk bağlantısıdır.

İzole kapasite çalıştırıcısı: `python3 scripts/test-rust-capacity.py --infra-root
/home/qubezone/Berilyon/.tools/infra/usr --users 10000 --seconds 120`.
Canlı servislerde çalıştırılmaz. `docs/KAPASITE-10000-2026-11-06.md` içindeki
`.tools/next-infra/usr` yolu bu ağaçta yoktur. Tarihsel 10 bin WS testi,
internet/TLS/tünel veya 10 bin eşzamanlı medya kullanıcısı kapasitesini kanıtlamaz.

## Çalışan servisler ve yayın

14 Kasım gözlemi: altı `berilyon-next-{api,web,postgres,valkey,media,tunnel}`
kullanıcı servisi aktif. API 3106, nginx proxy 5182, PostgreSQL 15432,
Valkey 16379, LiveKit HTTP 7980; RTC portları LiveKit yapılandırmasına bağlıdır.
`/health/live` süreç; `/health/ready` DB ve cache erişimini kontrol eder.
`media: configured`, gerçek medya bağlantısının başarılı olduğunu göstermez.
İşletim sistemi/ağ/SSH/güvenlik ve HTTPS sertifika servislerini koruyun.

Web: `scripts/build-flutter-web.sh` test + `/flutter/` base-href ile bundle
üretir; `scripts/deploy-flutter-web.py` sürümlü klasör/symlink/nginx geçişini yapar.
Windows: PowerShell 7, VS C++ toolchain, sabit Flutter ve Inno Setup ile
`pwsh -File scripts/build-flutter-windows.ps1` installer + portable + SHA256 üretir.
Ed25519 manifest imzası Authenticode imzası değildir; paket betiği çıktıyı unsigned
olarak tanımlar. Preview güncelleme ayarı `scripts/windows/update-preview.json`.

- `rust-api.yml`: format/clippy, birim ve ignored izole API testleri, release build.
- `flutter-web.yml`: PR doğrulama ve main/master web artifact üretimi.
- `windows-exe.yml`: Windows derleme/paket ve özel test dalı istisnaları.
- `publish-flutter.yml`: **hem workflow_dispatch hem path filtreli main push**.
  Web + Windows işleri başarılı olduktan sonra kısıtlı SSH alıcısıyla yayınlar.
- `windows-berilyon.yml`: `rename/berilyon` dalına özel ayrı yayın yolu.

Alıcı `receive-flutter-release.py` arşiv yol/bağlantı/boyut/sürüm/hash kontrolü
yapar, sunucudaki özel anahtarla manifest imzalar. API/DB bu Flutter yayınında
dağıtılmaz. Sunucu yükseltmesi `deploy-rust-api.py` ile özel DB yedeği ve servis
geri dönüşü içerir. Eski Node kaynaklarının bu ağaçta bulunmadığına dikkat edin;
override silmeyi otomatik olarak geçerli Node rollback saymayın.
`preview.py install/tunnel`, `.env`/servis/keşif değiştirir; salt okunur inceleme
komutu değildir. Marka geçişi ve reference hazırlama araçları da rutin startup değildir.

## Dokümantasyon güvenilirliği ve bilinen farklar

Kanıt sırası: mevcut kaynak + hedef ortamdaki gözlem + ilgili testin gerçek
sonucu; sonra tarihli belgeler. Eski test sayıları yalnız yazıldıkları commit'e
aittir. Bir dokümanda "yayımlanmadı" yazması bugünkü sürümün durumunu belirlemez.

| Belge / konu | 14 Kasım kaynak ve gözlem karşılığı |
| --- | --- |
| Kök README ve ad geçişi notu `0.1.1+47` | `pubspec.yaml`, yerel web version yanıtı ve yayın metadata'sı `0.1.1+48` |
| Flutter README / Windows kurulum notu: EXE yok, native paylaşım kapalı | Windows paketleme/yayın kodu ve kaynakta Windows ekran seçimi var; cihaz kabulü ayrıca belirsiz |
| Flutter/Rust README: React SDK/Node kaynakları korunuyor | mevcut ağaçta ilgili kaynak paketleri yok; hostta yalnız reference build var |
| `FLUTTER-YAYIN-KURULUMU.md`: yayın yalnız elle başlatılır | mevcut publish workflow main'de belirli yollar değişince otomatik de çalışır |
| Güncelleme mekanizması: imza workflow'da ve kompakt dosya adı standart | imza sunucu alıcısında; paketleme/alıcı uzun `Berilyon-Flutter-Preview-...-Setup.exe` adını üretir/bekler; doğrulayıcı kompakt adı da kabul eder |
| Eski ortak yayın notları: ses özelleştirme yok, aygıt seçimi geçici | bildirim sesleri ve kalıcı aygıt/hesap bazlı ses tercihleri kodda var |
| Eski ortak yayın notları: sabit renkler kaldırıldı, palet her yere uygulanır | temel tema/palet sistemi var; modern masaüstü `berilyonWorkspaceTheme` renkleri sabit koyu/mor yapıyor, bazı widget'larda da sabit renkler kalmış |
| Profil banner notu: 5.000.000 bayt body ve her yerde teknik ID | Rust `images::BODY` avatar+10 MiB banner base64 toplamına göre; ID kopyalama geliştirici moduyla sınırlı |
| Eski ürün planı: presence/görünürlük yok | online/idle/dnd/invisible ve kabul edilmiş arkadaş filtresi var; contacts/nobody ve engelleme hâlâ yok |
| Rust geçişi notu migration 1–3 | kod 000 uyumluluk + 001–004 ve ayrı presence migration'ı uygular |

Mevcut Markdown'larda **altı kırık yerel bağlantı**, beş eksik hedef belge var:
`FLUTTER-F0-SONUCLARI.md`, `FLUTTER-M1-SONUCLARI.md`,
`FLUTTER-PLATFORM-DURUMU.md`, `FLUTTER-GUNCELLEME-UYGULAMASI.md`,
`ELECTRON-KALDIRMA-2026-10-29.md`.
Flutter README'deki `check-flutter-architecture.mjs`, `flutter-f0.mjs`,
`check-flutter.mts`, `flutter-f0-browser-test.mjs`, `check-flutter-linux.py` yoktur.
Eski `check-*-api.mts` denetimleri ve `scripts/api/*.patch` Node API'yi hedefler;
mevcut Rust için uygulanabilir çalışma/test talimatı değildir.

Tarihsel belgeler tasarım ve regresyon gerekçeleri için değerlidir:
`GELISTIRME-NOTLARI-*`, `HATA-TARAMASI-*`, `PR-*`, ses/ekran/GIF belgeleri ve
`URUN-IYILESTIRME-PLANI-2026-11-06.md`. Eski dosyaları sırf çelişiyor diye silmeyin;
geliştirme istenirse güncel rehber ile tarihsel kaydı ayırın.

## Bilinen riskler, teknik borç ve doğrulama sınırı

1. **IP HTTPS kurulumu tamamlanmamış görünüyor.** Yerel 443'e IP host adıyla,
   TLS kontrolü açık yapılan istek `qubezone.com` sertifikası/ad uyuşmazlığıyla
   başarısız oldu. `/etc/nginx/conf.d/berilyon-ip.conf` ve yeni adla cert timer
   yok; eski `qubecord-ip.conf` / cert timer var. Kodun yeni marka/IP yoluna
   geçmiş olması root nginx geçişini tamamlamış sayılmaz. Eski cert timer'ını
   yeni kurulum doğrulanmadan kapatmayın. Yeni kurulum aracı
   `scripts/install-ip-discovery.sh`; bu incelemede çalıştırılmadı.
2. Discovery'de sabit IP/alan adı ve geçici trycloudflare fallback'i bulunur.
   Kalıcı origin/keşif ve sertifika yenileme için operasyonel doğrulama gerekir;
   API'nin loopback sağlığı WAN/Windows bağlantısının kanıtı değildir.
3. Büyük base64 bannerlar kişi/sohbet listelerine ve olaylara gömülüyor. Birden
   fazla büyük görsel, istemcinin JSON için 32 MiB yanıt sınırını aşabilir ve
   bellek/ağ yükünü artırabilir. Dosya/orphan upload saklama politikası da açık
   bir bakım alanıdır; bir temizlik/görsel depolama değişiminden önce ölçün.
4. Sohbet/ilişki liste limitleri ve 1000 mesaj cache penceresi büyüyen hesaplarda
   ürün sınırıdır. Arama ILIKE/en çok 50 sonuç; ileri filtre/cursor yoktur.
5. `workspace_view.dart` yaklaşık 1761, `profile_card.dart` 919,
   `modern_home_view.dart` 905 satırdır. UI sorumlulukları yoğundur; yeni davranış
   eklerken kapsamı sınırlayın. Bu analiz kod yeniden düzenleme izni vermez.
6. Windows paket betiğinde native DSP testinin hatası uyarıya çevrilebiliyor;
   paketleme başarısı DSP testinin veya fiziksel mikrofonun başarısı değildir.
   Windows native filtre hazır/format durumunun Dart'a aktarımı ayrıca denetlenmeli.
7. Yayın kaynak commit'i, yerel kayıt, sunulan web sürümü ve kurulu Windows
   sürümü ayrı kanıtlardır. CI/özel GitHub secret durumu, Authenticode, temiz
   Windows N→N+1, gerçek iki cihazlı ses/video/paylaşım ve uzun süreli donanım
   testleri bu analizde yeniden doğrulanmadı.

İnceleme kapsamında 29 `docs/` belgesi, mevcut README/Markdown'lar, lisans/TXT
içerikleri, ana kaynak katmanları, migration, test kaynakları ve beş workflow
incelendi. Filtreli ağaçta 36 `.md` ve 13 `.txt` bulundu; `.doc`, `.docx`, PDF yok.
Üçüncü taraf büyük lisans dökümleri içerik türü olarak değerlendirildi; özgün
ürün mimari belgesi sayılmaz. `.git`, build/dist/target/node_modules,
araç paketleri, özel sırlar/veriler ve proje dışındaki arşiv ağaçları taranmadı.

51 Flutter test dosyası ve statik olarak 264 `test/testWidgets` çağrı noktası
bulundu; döngüler gerçek test sayısını değiştirebilir. Rust'ta dört unit test,
beş ignored API testi, bir ignored marka geçişi ve bir opt-in kapasite testi var.
Testlerin bu incelemede çalıştırılmamış olması nedeniyle bunları yeni bir
"geçti" sonucu olarak raporlamayın. İnceleme sonunda yalnız bu `AGENTS.md`
dosyasının değişmiş olması gerekir.

## 16 Kasım 2026 — +50 / +55 uzlaştırması

Windows 11 (en az build 22000) hedefini, tam çevrimdışı emoji kataloğunu ve
lisanslarını koruyun. DM görüşmesinde karşı taraf kabul etmeden medya veya token
oluşturmayın. Grup odası davranışı ayrıdır. Güncel inceleme ve doğrulama sınırları:
`docs/audits/BUILDS_51_55_REVIEW.md`. Eski tarihli gözlemleri bugünkü durum saymayın.
