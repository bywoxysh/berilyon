# Kullanıcı sağ tık menüsü — 0.1.1+35

Bir arkadaşın adına, avatarına veya arkadaş/DM satırına sağ tıklayın.
Telefonda uzun basın. Menü grup üyelerinde, mesaj yazarlarında ve görüşme
katılımcılarında da kullanılabilir. Normal sol tık davranışı korunur.

Menü:

- **Profil:** mevcut kullanıcı profilini açar.
- **Mesaj Gönder:** varsa mevcut DM'yi açar; yoksa oluşturur.
- **Arama Başlat:** o kişiye doğrudan arama başlatır. Devam eden/gelen bir
  görüşme veya bağlanma işlemi varsa seçenek pasiftir.
- **Ses Seviyesi:** yalnızca aynı aktif görüşmedeki uzak katılımcılarda
  görünür. Önceki kişisel ses kaydırıcısını açar; ayar yalnızca dinleyeni etkiler.
- **Kullanıcı ID’sini Kopyala:** menünün açıldığı kişinin ID'sini panoya kopyalar.

Kendi kullanıcında yalnızca profil ve ID kopyalama gösterilir. Grup/sohbet
kimliğini kullanıcı kimliği gibi kopyalama yapılmaz. İlk kapsam kullanıcı
tercihiyle bu beş işlemdir; engelleme, arkadaş çıkarma, not, takma ad ve favori
gibi yeni altyapı gerektiren seçenekler eklenmedi.

Ortak `PersonMenuScope` işlemleri çalışma alanına bağlar;
`PersonContextTarget` bütün yüzeylerde aynı menüyü açar. Alt katman sunucu
yetkilendirmesi korunur. Modal katılımcı listesi, açıldığı alanın menü
bağlantısını açıkça taşır. Hedef widget veya oturum kapanırsa eski menü işlemi
uygulanmaz. Ses penceresi görüşme kimliğini kontrol eder.

Web çalışma alanı açıkken tarayıcının yerel sağ tık menüsü kapatılır; son
çalışma alanı kapanınca geri açılır. Menü ekran kenarına göre konumlanır;
dışarı tıklama veya Escape ile işlem yapmadan kapanır.

## 6 Kasım — açık menüyü başka kişiye geçirme

Bir kişinin menüsü açıkken başka bir kullanıcıya sağ tıklamak önceki menüyü
kapatır ve yeni kişinin menüsünü aynı tıklamayla açar. Boş alana sağ tıklamak
menüyü kapatır. Açık popup'ın altındaki asıl route hit-test edilir; iç içe
avatar/satır hedeflerinde tek kişi seçilir. Menü kapanınca global pointer
dinleyicisi kaldırılır. Kullanıcı değişimi ve boş alanda kapatma regresyon
testleri eklendi. Bu düzeltme henüz yayımlanmadı.

Doğrulama: 240 Flutter testi başarılı; dokuz yeni test bütün işlem-hedef
eşleşmelerini, normal sol tık, uzun basma, aynı görüşme dışındaki ses ayarının
gizlenmesi, kendini aramama, ikinci aramanın pasifliği, iç içe avatar/satırda
tek menü, 320×400 ekran kenarı ve kaldırılan hedefin işlemini iptal etmeyi kapsar.
Flutter analizi sorun göstermedi.

Bu çalışma kişisel ses seviyesi PR'ı #13 üzerine kuruludur. Windows EXE'de
kullanılabilmesi için build 35'in Windows yayın akışından geçmesi gerekir.
