# Windows ses filtresi testi — 0.1.1+57

16 Kasım 2026. Kaynak dal: `fix/voice-quality-56`.
Bu paket +56 üzerine Dengeli/Güçlü gürültü azaltma seçimini ekler.
Otomatik güncellemesi kapalı özel test yükleyicisidir; canlı API/DB veya web
dağıtımı yapmaz. Windows 11 ve üzeri x64 hedeflenir.

## Deneme

1. Ayarlar → Ses ve kamera bölümünde doğru mikrofonu ve kulaklığı seç.
2. Akıllı gürültü azaltmayı açık, otomatik mikrofon kazancını ilk karşılaştırmada
   kapalı tut. Yankı engelleme bağımsız tercihtir.
3. Mikrofon testini başlat. Filtre gücünde Dengeli ve Güçlü'yü karşılaştır;
   her değişimde testin yeniden başlamasını bekle.
4. Susarken fan/klavye, normal konuşma, kısık konuşma ve konuşurken klavye
   durumlarını ayrı dene. Ardından ikinci kişiyle gerçek görüşmede karşılaştır.
5. Güçlü mod kısık kelimeleri azaltırsa Dengeli'ye dön.

Güçlü mod özellikle konuşma aralarındaki kalıntıyı kısar; konuşmayla üst üste
gelen klavyenin tamamen yok olacağı garanti edilmez. Varsayılan profil Dengeli.
Mikrofon testi ve görüşme aynı tercihi kullanır. Web mikrofon testindeki ham
track seçimi de kaynakta düzeltilmiştir.

## Doğrulama ve açık sınırlar

Ses değişikliklerinin önceki yerel doğrulamasında 386 Flutter testi, analyze,
native ASan/UBSan DSP, Chromium AudioWorklet/WASM ve web derlemesi başarılıydı.
Yeni Windows paketi CI'da analyze, test, release derlemesi, zorunlu native DSP
kontrolü ve yükleyicinin yeniden indirme/SHA-256 kontrolünden geçmelidir.
Bu belge CI'nın tamamlandığına veya fiziksel mikrofon kabulüne dair sonuç değildir.

[Teknik analiz](../audio-system-analysis.md) `df26739` kaynak anını inceler.
Bu derleme rapordaki H-01 hızlı ayar yarışı, H-02 uygulanmış tercih ayrımı,
H-03 native işlenen blok tanılaması ve H-04 web runtime hata iletimi için
ek düzeltme içermez. Push-to-Talk, manuel hassasiyet veya pre-roll eklemez.
Önceki +56'nın sunucu sürümü gereksinimleri de devam eder.
