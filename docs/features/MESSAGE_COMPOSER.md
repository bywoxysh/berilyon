# Mesaj yazma, yanıtlama ve etiketleme — 15 Kasım 2026

Durum: `fix/technical-remediation-20261114` dalında yerel uygulama.
Canlı API/web, Windows EXE, GitHub ve PR #21 değiştirilmedi. Yeni istemci ve
API henüz yayımlanmadı. Önceki teknik düzeltmeler bu çalışma ağacında korunur.

## Kullanım

- Mesajın işlem menüsünden **Yanıtla** seçilir. Kendi mesajında düzenle/sil
  seçenekleri de korunur; başka birinin mesajında yalnız yanıtlama eklenir.
  Yazma alanının üstündeki yanıt hedefi kapatılabilir; yazılan metin korunur.
- `@` yazılınca yalnız mevcut sohbet üyeleri önerilir. Ad veya hesap etiketiyle
  filtrelenir. Yukarı/aşağı okla seçilir; Enter/Tab öneriyi ekler, Escape kapatır.
  Metne `@username#1234` eklenir. Öneri açıkken ilk Enter mesaj göndermez.
- Yazma alanının üstünde biçimlendirme araç çubuğu gösterilmez. Ctrl/Cmd+B ve
  Ctrl/Cmd+I seçili metni biçimlendirir; seçim yoksa örnek metin seçilir.
  Aynı seçime tekrar basmak kalın/italik işaretlerini kaldırır. Kod biçimi
  doğrudan ters tırnaklarla yazılabilir.
- **Mesaj yaz** yalnız boş ve odaklanmamış alanda ipucu olarak görünür;
  alana tıklanınca hemen gizlenir. Ekran okuyucu etiketi korunur.
- Enter gönderir; Shift+Enter imleçte yeni satır ekler. Dosya yüklenirken
  gönderim kilidi fiziksel klavye, ekran klavyesi ve düğmede korunur.
- Desteklenen gösterim: `**kalın**`, `*italik*`, `_italik_`, `***kalın italik***`,
  `__altı çizili__`, `~~üstü çizili~~`, ters tırnakla satır içi kod ve üç ters
  tırnakla çok satırlı kod. Kod bloğunun ilk satırında dil adı yazılabilir;
  sözdizimi renklendirmesi yoktur. Kod içeriği ve HTML düz metindir.
  Bu sınırlı metin biçimi tam CommonMark, HTML veya Discord Markdown uyumluluğu
  iddiası taşımaz. Seçilebilir metin ve ekran okuyucu etiketi korunur.

## Veri ve API

Yeni [006.sql](../../services/api-rust/migrations/006.sql), mesajlara nullable
`reply_to_id` ve varsayılan boş JSON `mentions` ekler. Eski 001–005 dosyaları
bu özellik için değiştirilmez. Startup migration'ı önce yalnız izole test
veritabanında doğrulandı; canlıya uygulamak ayrı dağıtım işidir.

`POST /v1/conversations/{id}/messages` isteğinin mevcut alanlarına isteğe bağlı
`replyToId` UUID eklenir. Gönderici üyeliği doğrulandıktan sonra hedefin aynı
sohbette bulunduğu kontrol edilir ve hedef silinmesine karşı transaction
içinde kilitlenir. Geçersiz/silinmiş/başka sohbetteki hedef `404 reply_unavailable`
döndürür. İstemci bu hatayı kullanıcıya açıklar; mesajı sessizce yanıtsız göndermez.

Mesaj yanıtları, geçmiş, arama ve olaylar şu ek alanları taşır:

```json
{
  "replyToId": "hedef-mesaj-uuid-veya-null",
  "reply": {"id": "hedef-uuid", "authorId": "kişi-uuid", "text": "en çok 240 karakter"},
  "mentions": [{"personId": "üye-uuid", "tag": "username#1234"}]
}
```

Yanıt önizlemesi okuma sırasında aynı sohbetin güncel mesajından üretilir;
alıntı içeriği ayrı kalıcı kopya olarak tutulmaz. Hedef silinince `replyToId`
kalır, `reply` null olur. İstemci, silme olayında cache'teki ilgili önizlemeleri
temizler; gecikmiş olayın silinmiş alıntıyı geri getirmesini engeller. Hedef
düzenlenince cache'teki önizleme güncellenir. Yeniden bağlanma snapshot'ı,
yanıtın kendi revizyonu aynı kalsa da silinmiş önizlemeyi temizleyebilir.

Etiketler, sunucuda metindeki tam hesap etiketleriyle sohbet üyelerinden
çözülür. UUID ve etiket birlikte saklanır; istemci keyfi `personId` listesi
göndermez. Sohbet dışındaki kişiyi yazmak o kişiye etiket kaydı üretmez.
Kod içinde veya ters bölüyle kaçırılmış etiketler etiket kaydı oluşturmaz.
`@everyone`, roller, özel etiket bildirimleri ve push eklenmedi; mevcut mesaj
bildirimi ve DND davranışı devam eder.

Yanıt hedefi değiştiğinde aynı `clientId` yeniden kullanılamaz (`409`). Yanıt
içermeyen eski mesajların request hash'i birebir korunur. Başarılı gönderimin
aynı isteği, hedef daha sonra silinse bile aynı yanıt mesajını döndürür;
yanıtın kendisi silinmişse `410` korunur. Pending/retry boyunca hedef, clientId
ve ilk zaman damgası saklanır. Sunucu otoritesi, outbox transaction'ı ve
String/BigInt konum/revizyon sözleşmeleri korunur.

## Kod ve doğrulama

Bu oturumun sonuçları: **345 Flutter testi**, **4 Rust unit + 15 API + 1 marka
geçişi testi** başarılı. Flutter analyze, Rust fmt ve Clippy `-D warnings` temiz.
Flutter web release derlemesi ve WASM ön kontrolü başarılı; çıktı dağıtılmadı.
İlk tam Flutter çalıştırması erişilebilirlik etiketi regresyonunu yakaladı;
etiket geri getirildikten sonraki tam çalışma 345/345 geçti. Clippy'nin iki
let-chain biçim uyarısı da giderildi. Test beklentileri gevşetilmedi.

Test altyapısının yalnız kendi PostgreSQL/Valkey child süreçleri durduruldu.
Altı canlı Berilyon servisi aynı başlangıç zamanlarıyla aktif kaldı. Kanonik
542 dosya, dokümantasyon dalındaki 550 ve GitHub hazırlık dalındaki 557 dosya
önceki koruma kaydıyla hash üzerinden aynı; mevcut AGENTS.md değişikliği korundu.
Geçici test logları ve özellik öncesi yedek:
`/tmp/berilyon-composer-20261115-0ad00qhg`.

- [MessageComposer](../../apps/flutter/lib/features/chat/views/widgets/message_composer.dart):
  klavye, seçim biçimlendirme, üye önerileri; HTTP veya platform I/O yapmaz.
- [MessageText](../../apps/flutter/lib/features/chat/views/widgets/message_text.dart):
  sınırlı, bağımlılıksız, HTML çalıştırmayan biçimli metin gösterimi.
- [ChatView](../../apps/flutter/lib/features/chat/views/chat_view.dart),
  [ViewModel](../../apps/flutter/lib/features/chat/view_models/workspace_view_model.dart),
  repository, API servisi ve Rust `chat.rs`: uçtan uca yanıt akışı.
- [Yazma alanı testleri](../../apps/flutter/test/message_composer_test.dart):
  gerçek key event'leri, öneri seçme, dar ekran, Unicode, biçimlendirme ve kod.
- [Sohbet testleri](../../apps/flutter/test/chat_group_view_test.dart):
  başka kişiye yanıtlama, pending/ACK ve iptal.
- [Repository testleri](../../apps/flutter/test/remediation_message_integrity_test.dart):
  retry kimliği, hedef düzenleme/silme, geç olay ve yeniden bağlanma.
- [API testleri](../../services/api-rust/tests/api.rs):
  `replies_mentions_and_retry_integrity`; gerçek izole PostgreSQL/Valkey ile
  üyelik, başka sohbet, etiket çözümü, edit/delete ve idempotency.

Çalıştırma (depo kökünden):

```bash
bash scripts/flutter.sh analyze --no-pub
bash scripts/flutter.sh test --no-pub --concurrency=2
bash scripts/flutter.sh build web --release --no-pub --base-href /flutter/
cargo +1.99.1 fmt --manifest-path services/api-rust/Cargo.toml --check
cargo +1.99.1 clippy --locked --manifest-path services/api-rust/Cargo.toml --all-targets -- -D warnings
BERILYON_ENV_FILE=/absolute/path/to/isolated-test.env \
  cargo +1.99.1 test --locked --manifest-path services/api-rust/Cargo.toml \
  --lib --test api --test branding -- --include-ignored --test-threads=1
```

Canlı DB/cache yerine ayrı PostgreSQL/Valkey süreçleri kullanılmalıdır.
Önce uyumlu API + 006, sonra istemci yayımlanmalıdır. Eski API `replyToId`
kabul etmez; yeni istemcinin eski API ile yanıtlama yaptığı varsayılmamalıdır.
Windows derlemesi/gerçek cihaz kabulü bu Linux oturumunda yapılmadı.
Yeni Windows paketi için build numarası ayrıca artırılmalıdır; mevcut +48
paketinin üzerine aynı adla yeni binary yazılmamalıdır. Bu özellik çalışması,
sohbetler arasında kalıcı taslak veya özel bildirim merkezi eklemez.
