# Tam emoji seçici ve Windows tabanı

15 Kasım 2026 kullanıcı kararı: masaüstü uygulaması Windows 11 ve sonraki
Windows sürümlerini destekler. Inno Setup alt sınırı `10.0.22000`'dır.
Portable ZIP için de aynı destek politikası geçerlidir; runner içinde ayrıca
bir işletim sistemi sürüm engeli yoktur. Web istemcisi korunur.

## Davranış

- Eski 32 öğelik liste yerine Unicode Emoji **18.0** kataloğu kullanılır:
  **3.963 fully-qualified emoji + 9 bileşen = 3.972 seçilebilir öğe**.
- 10 kategori, CLDR Türkçe adları/anahtar sözcükleri, İngilizce adlar ve birkaç
  yaygın Türkçe eş anlamlı bulunur. Büyük/küçük harf ve Türkçe harflerin ASCII
  karşılıklarıyla arama desteklenir. Arama seçili kategori içinde yapılır.
- Ten tonu ve karma ten tonu varyantları, cinsiyet/meslek/aile ZWJ dizileri,
  ülke ve alt bölge bayrakları, keycap dizileri katalogda olduğu gibi tutulur.
  Varyantlar ayrı hücrelerdir; global ten tonu filtresiyle gizlenmez.
- JSON bir kez yüklenir; tablo hücreleri görünür oldukça oluşturulur.
  Veri ve font uygulamayla paketlenir; emoji seçmek için ağ bağlantısı gerekmez.
- Seçim mevcut imlece eklenir. UTF-16 imleç ofsetleri ve API'nin 4.000 Unicode
  scalar sınırı korunur. Sunucu şeması veya mesaj protokolü değişmez.
- Ekran okuyucu etiketleri Türkçedir; dar ve yatay pencereler test edilir.

## Görüntüleme ve lisanslar

Windows 11'deki Segoe UI Emoji sürümü işletim sistemi güncellemelerine bağlıdır;
Windows 11 çalışıyor olması Unicode 18 kapsamını tek başına garanti etmez.
Microsoft fontu yeniden dağıtılmaz.

Seçicide **BerilyonEmoji** aile adıyla, değiştirilmemiş **NotoColorEmoji_WindowsCompatible.ttf**
kullanılır. Font Noto Emoji `99701e07d3d1fe1bdbcdb14964547f0fd592966f`
revizyonundan alınmıştır (font sürümü 2.057; 10.739.048 bayt). Fontun 3.972
katalog dizisinin tamamını tek ve geçerli birer glyph'e dönüştürdüğü HarfBuzz
ile doğrulanmıştır. Bu kontrol gerçek Windows ekranında görsel kabul testinin
yerine geçmez. Mesaj gövdesinde, yazma ve düzenleme alanlarında yalnızca tam emoji
grapheme kümelerine bu renkli font uygulanır. Normal metin, sayılar, `#` ve `*`
için kullanıcının yazı tipi korunur. Flutter IME, UTF-16 seçim ve composing alt
çizgilerini yönetmeye devam eder. Temada ayrıca Segoe UI Emoji yedeği bulunur.

16 Kasım +51–+55 incelemesinde önceki COLRv1 dosyası yerine aynı upstream
revizyonunun Windows uyumlu CBDT/CBLC dosyası seçildi. `glyf`/`loca` uyumluluk
tabloları da doğrulanır. Üretim betiğindeki SHA-256:
`2c7ede2f5438f9c1da098778bd681535933a345334008bb03fc51119f6b1cd72`.
`emoji_font_rendering_test.dart`, Ahem yerine gerçek fontu yükler; örnek yüz,
ten tonu, ZWJ, bayrak, keycap ve yeni emoji için görünür piksel denetimi yapar.
Nötr aile simgesi upstream'de gri olduğundan renkli piksel zorunluluğundan
muaftır; görünürlük denetimi onda da uygulanır. Kapsam denetimi 3.972 dizinin
her biri için bitmap kaydını ve tek glyph oluşmasını kontrol eder.
Yerel Linux çizimi, Windows masaüstü runner'ında veya gerçek Windows 11
cihazında kabul yerine geçmez; bu incelemede yeni Windows CI başlatılmadı.
Upstream izleme: [Flutter Windows renkli font raporu](https://github.com/flutter/flutter/issues/174552).

Font SIL Open Font License 1.1 kapsamındadır. Unicode/CLDR verileri Unicode
License v3 kapsamındadır. Lisanslar uygulama asset'lerine dahil edilir:

- `apps/flutter/assets/fonts/LICENSE-NotoEmoji.txt`
- `apps/flutter/assets/emoji/LICENSE-Unicode.txt`

Veri kaynağı Unicode'un sürümü sabitlenmiş `18.0.0/emoji/emoji-test.txt`
dosyasıdır. Türkçe adlar CLDR
`c0b65ae35609ff36b5fd593fdb0176ba092054f8` revizyonundaki `annotations/tr.xml`
ve `annotationsDerived/tr.xml` dosyalarından gelir. Kaynak URL'leri ve SHA-256
özetleri üretim betiğinde tutulur; beklenmeyen değişiklikte işlem durur.

## Dosyalar ve doğrulama

- `apps/flutter/lib/data/models/emoji_catalog.dart`: yükleme, önbellek, arama.
- `apps/flutter/lib/features/chat/views/widgets/emoji_picker_dialog.dart`: arayüz.
- `apps/flutter/assets/emoji/catalog.json`: üretilen katalog; elle düzenlemeyin.
- `apps/flutter/lib/ui/core/emoji_text.dart`: emojiye özel font ve giriş controller.
- `apps/flutter/lib/ui/core/emoji_sequences.g.dart`: aynı kaynaktan üretilen
  eşleme kümesi; katalogla birebir eşitliği ve tüm dizilerin tek grapheme olması
  test edilir.
- `scripts/generate-emoji-catalog.py`: sabitlenmiş kaynaklardan tekrar üretim.
- `apps/flutter/test/emoji_picker_test.dart`: tamlık, arama, birleşik dizi,
  kategori, erişilebilir boyutlandırma ve seçim testleri.

Depo kökünden:

```sh
python3 scripts/generate-emoji-catalog.py --check
# Bilinçli yeniden üretim:
python3 scripts/generate-emoji-catalog.py
# Önceden indirilen doğrulanmış kaynaklarla ağsız kontrol:
python3 scripts/generate-emoji-catalog.py --check --cache-dir /path/to/upstream
# İsteğe bağlı font kapsamı kontrolü (harici doğrulama araçları gerekir):
python3 scripts/check-emoji-font.py
bash scripts/flutter.sh test test/emoji_picker_test.dart test/m1_widgets_test.dart
bash scripts/flutter.sh analyze
```

3.972 öğe sayısı ve sürüm testlerde bilinçli olarak sabittir. Unicode/CLDR veya
font güncellenirse kaynak özetleri, sürüm, tamlık ve font kapsamı birlikte
incelenmelidir. Font ve katalog değişiklikleri için yeni istemci paketi gerekir;
önceden yayınlanan `0.1.1+49` EXE bu değişikliği içermez. Bu çalışma kendiliğinden
push, release, otomatik güncelleme veya canlı servis değişikliği yapmaz.

Kaynaklar: [Unicode Emoji 18 verisi](https://www.unicode.org/Public/18.0.0/emoji/emoji-test.txt),
[Noto Emoji](https://github.com/googlefonts/noto-emoji),
[Segoe UI Emoji](https://learn.microsoft.com/en-us/typography/font-list/segoe-ui-emoji),
[Inno Setup sürüm biçimi](https://jrsoftware.org/inno-setup/documentation/topic_buildnumnotes.htm).
