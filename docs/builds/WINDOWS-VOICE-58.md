# Windows ses güvenilirliği adayı — 0.1.1+58

16 Kasım 2026. Dal: `fix/audio-reliability-57`.

+56 EXE'de Güçlü profil yoktu; +57 kaynak adayı Güçlü profili ekliyordu.
+58, mevcut profilleri koruyup H-01–H-04 güvenilirlik düzeltmeleri ve tanılama ekler.
Bu not yeni Windows yükleyicisinin üretildiği veya fiziksel cihaz testinin
geçtiği anlamına gelmez. [Sonuç raporu](../audio-system-reliability.md).

Windows derlemesi hazır olduğunda:

1. Ayarlar → Ses ve kamera → Akıllı gürültü azaltmayı açık tut.
2. Mikrofon testini başlat; Dengeli → Güçlü → Dengeli'yi hızlı seç.
   Son profilin tanılamada görünmesini, revizyonun ilerlemesini ve DSP başarılı
   blok sayacının artmasını kontrol et.
3. “Ses işleme tanılaması” altında VAD, RMS/dBFS, gate, başarılı/başarısız blok,
   desteklenmeyen format, runtime hata ve callback süresini kontrol et.
4. Aygıt/izin hatası sonrası aynı tercihle testi yeniden başlat.
   Görüşmede “Ses ayarlarını yeniden uygula” ile yeniden dene.
   Mute edilmiş mikrofon profil değişiminde kendiliğinden açılmamalı.
5. Gerçek iki cihazlı görüşmede fan/klavye kalıntısı ve normal/kısık konuşmayı
   ayrı dinle. Güçlü profil kısık konuşmayı azaltırsa Dengeli'ye dön.

Filtre hata verirse hata gösterilmesi ve mikrofonun durması beklenir;
sessiz/işlenmeyen akışın çalışıyor görünmesi beklenmez. Yeniden deneme açıktır.
LiveKit, WebRTC, RNNoise modeli, sunucu ve mevcut gate eşikleri değiştirilmedi.
Bu aday otomatik güncellemeye/ana dala/üretime kendiliğinden taşınmaz.
