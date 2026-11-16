# Arkadaşlar ve durum — 0.1.1+36

Sağ panel artık sabit boş mesaj yerine kabul edilmiş arkadaşları listeler.
Çevrimdışı arkadaşlar listeden kaldırılmaz. Bekleyen istekler ayrı kalır.
Profilin yanındaki durum düğmesinden Çevrimiçi, Uyuyor, Rahatsız Etmeyin ve
Görünmez seçilir. Tercih sunucuda hesaba bağlı saklanır. Görünmez hesap diğer
kullanıcıların presence yanıtından çıkarılır; istemcide gizleme ile sınırlı değildir.
Rahatsız Etmeyin yerel mesaj ve gelen arama bildirim seslerini susturur;
mesajları/aramaları engellemez.

Çevrimiçi tercihinde uygulamada 5 dakika klavye/fare/dokunma etkileşimi
olmazsa otomatik Uyuyor gösterilir. Etkileşimde tekrar çevrimiçi olur.
Bu, işletim sisteminin tüm uygulamalarındaki aktiviteyi ölçmez. Manuel Uyuyor,
Rahatsız Etmeyin ve Görünmez hareketle değiştirilmez. Durumlar 30 saniyelik
yoklamada yenilenir. Çoklu oturumda canlı ve aktif bir oturum varsa çevrimiçi
kalınır. Süresi dolmuş/bağlantısı kesilmiş oturum çevrimiçi sayılmaz.

Sunucu kaynakları host üzerinde tutulduğundan uygulama yaması
`scripts/api/presence-status.patch` dosyasında kaydedildi. API kökünde
`git apply --check <patch>` ardından `git apply <patch>` ile uygulanır.
`berilyon_presence_preferences` tablosu eklenir; mevcut hesap/arkadaşlık verisi korunur.
Regresyon testi `scripts/check-presence-api.mts`, API kaynağını
`BERILYON_API_ROOT` değişkeninden alır; yalnızca yalıtılmış test şeması kullanır.

Doğrulama: 242 Flutter testi, Flutter analizi, release web derlemesi ve Wasm
ön kontrolü başarılı. API testleri: kabul edilmiş arkadaş, çevrimdışı süresi,
otomatik uyku/dönüş, DND, görünmezlik, ikinci oturum ve hatalı girişler başarılı.
Gerçek Windows EXE'de bu arayüz henüz yayımlanmadı.
