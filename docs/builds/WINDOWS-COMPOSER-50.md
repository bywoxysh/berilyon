# Berilyon güncel Windows testi — 0.1.1+50

15 Kasım 2026 tarihli kaynaklardan, önceki +49 paketinin üzerine hazırlanmıştır.
Hedef **Windows 11 ve üzeri, x64** (minimum build 22000). Windows derlemesi,
Flutter testleri ve zorunlu native DSP testleri başarılı olmadan paket verilmez.

## Bu pakette

- 3.972 öğelik çevrimdışı emoji kataloğu: Türkçe/İngilizce arama, 10 kategori,
  ten tonları, birleşik emojiler ve bayraklar; paketlenmiş renkli font.
- Mesaj alanına tıklanınca “Mesaj yaz” ipucu gizlenir. Üstte biçimlendirme araç
  çubuğu gösterilmez; Ctrl+B/I, metin biçimi, Enter/Shift+Enter ve @ önerileri sürer.
- Grubun üye paneli açıkken de “Davet koduyla katıl” erişilebilir.
- Birebir aramada “Aranıyor” ve bekleme sesi: kabulden önce mikrofon veya medya
  bağlantısı açılmaz; iptal ve 60 saniyelik zaman aşımı çalışır. Grup ses odaları
  mevcut katılma davranışını korur. Giden arama sesi ayarlardan yönetilebilir.
- Önceki +49 paketindeki yanıtlama/etiketleme ve teknik düzeltmeler korunur.

## İndirme ve kurulum

`Berilyon-Flutter-Preview-0.1.1.50-win-x64-Setup.exe` Preview kurulumunu
+50'ye yükseltir. Otomatik güncelleme bu test paketinde kapalıdır. Paket özel
GitHub deposunda, ayrı bir test prerelease olarak verilir (`latest=false`).
Repo erişimi olan GitHub hesabıyla giriş gerekir. Önceki +49 yayını korunur.
Paket mevcut Preview düzeninde Authenticode imzalı değildir.

Installer, portable ZIP, `SHA256SUMS.txt`, `test-build.json` ve bu notlar birlikte
verilir. Receipt kaynak commit'ini, CI çalışmasını, sürümü, boyutu ve SHA-256'yı
kaydeder. CI yüklediği EXE'yi tekrar indirir, boyut ve hash'i doğrular, sonra test
ön sürümünü erişime açar. GitHub Actions artifact depolamasına bağımlı değildir.

## API ve test sınırı

Yeni EXE derlemek API'yi veya veritabanını dağıtmaz. Yanıtlama ve sunucu tarafı
etiketler için uyumlu Rust API + 006 migration gerekir. Kabul öncesi token
engeli ve arayanın kendi aramasını kabul edememesi için de eşleşen API sürümü
kullanılmalıdır. Eski istemciyle yeni API arama davranışı uyumlu değildir;
API/istemci dağıtımı birlikte planlanmalıdır. Bu workflow canlı API, web, DB,
servis keşfi, sertifikalar veya imzalı güncelleme manifestini değiştirmez.

Kaynakta 365 Flutter testi ve 20 Rust testi başarılıdır; Flutter analyze,
Rust fmt/Clippy ve web release build temizdir. Windows CI bunlara Windows
paket derlemesi ve native DSP ölçümlerini ekler. Fiziksel iki Windows cihazında
ses çıkışı, karşı tarafın gelen arama kartı ve gerçek ses aktarımı ayrıca denenir.

İlgili davranışlar:
[Emoji seçici](../features/EMOJI_PICKER.md),
[Mesaj yazma](../features/MESSAGE_COMPOSER.md),
[Arama yaşam döngüsü](../features/CALL_LIFECYCLE.md).

Ayrı çalışma dalı `build/windows-composer-50` yalnız bu test paketi içindir.
`main`, `rename/berilyon`, PR #21 ve +49 dalı korunur; otomatik merge yapılmaz.
