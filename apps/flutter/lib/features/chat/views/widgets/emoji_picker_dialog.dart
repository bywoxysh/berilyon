import 'package:flutter/material.dart';

/// Unicode characters with system emoji font fallbacks.
class EmojiPickerDialog extends StatefulWidget {
  const EmojiPickerDialog({super.key});

  @override
  State<EmojiPickerDialog> createState() => _EmojiPickerDialogState();
}

class _EmojiPickerDialogState extends State<EmojiPickerDialog> {
  String _query = '';
  String _category = 'Tümü';

  static const _emojiStyle = TextStyle(
    fontSize: 26,
    fontFamilyFallback: [
      'Segoe UI Emoji',
      'Apple Color Emoji',
      'Noto Color Emoji',
      'Android Emoji',
      'sans-serif',
    ],
  );

  static const _categories = [
    'Tümü',
    'İfadeler',
    'Jestler',
    'Kalpler',
    'Aktiviteler',
    'Semboller',
  ];

  static const _emojis = <(String, String, String)>[
    // İfadeler
    ('😀', 'Gülümse', 'İfadeler'),
    ('😃', 'Mutlu yüz', 'İfadeler'),
    ('😄', 'Gözleri gülen', 'İfadeler'),
    ('😁', 'Işıltılı gülüş', 'İfadeler'),
    ('😆', 'Kahkaha', 'İfadeler'),
    ('😅', 'Terli gülümseme', 'İfadeler'),
    ('😂', 'Gözünden yaş gelen', 'İfadeler'),
    ('🤣', 'Gülmekten yerlere yatan', 'İfadeler'),
    ('😊', 'Huzurlu tebessüm', 'İfadeler'),
    ('😇', 'Melek yüz', 'İfadeler'),
    ('🙂', 'Hafif tebessüm', 'İfadeler'),
    ('😉', 'Göz kırpma', 'İfadeler'),
    ('😍', 'Kalp gözler', 'İfadeler'),
    ('🥰', 'Aşık yüz', 'İfadeler'),
    ('😘', 'Öpücük', 'İfadeler'),
    ('😋', 'Lezzetli', 'İfadeler'),
    ('😎', 'Güneş gözlüklü havalı', 'İfadeler'),
    ('🥳', 'Parti kutlama', 'İfadeler'),
    ('🤩', 'Yıldızlı gözler', 'İfadeler'),
    ('🤔', 'Düşünceli', 'İfadeler'),
    ('🤨', 'Tek kaş kaldıran', 'İfadeler'),
    ('😐', 'Nötr yüz', 'İfadeler'),
    ('😑', 'İfadesiz', 'İfadeler'),
    ('😶', 'Ağızsız', 'İfadeler'),
    ('🙄', 'Göz deviren', 'İfadeler'),
    ('😏', 'İmalı sırıtış', 'İfadeler'),
    ('😣', 'Çaresiz', 'İfadeler'),
    ('😥', 'Rahatlamış', 'İfadeler'),
    ('😮', 'Şaşkın açık ağız', 'İfadeler'),
    ('🤐', 'Fermuarlı ağız', 'İfadeler'),
    ('😯', 'Sessiz şaşkın', 'İfadeler'),
    ('😪', 'Uykulu damla', 'İfadeler'),
    ('😫', 'Yorgun', 'İfadeler'),
    ('🥱', 'Esneme', 'İfadeler'),
    ('😴', 'Uyuyan zzz', 'İfadeler'),
    ('😌', 'Rahatlamış tebessüm', 'İfadeler'),
    ('😛', 'Dil çıkaran', 'İfadeler'),
    ('😜', 'Göz kırpıp dil çıkaran', 'İfadeler'),
    ('🤪', 'Çılgın yüz', 'İfadeler'),
    ('😝', 'Sıkı gözlerle dil çıkaran', 'İfadeler'),
    ('🤤', 'Ağzı sulanan', 'İfadeler'),
    ('😒', 'Memnuniyetsiz', 'İfadeler'),
    ('😓', 'Soğuk ter döken', 'İfadeler'),
    ('😔', 'Mahzun', 'İfadeler'),
    ('😕', 'Kafası karışık', 'İfadeler'),
    ('🙃', 'Ters dönmüş yüz', 'İfadeler'),
    ('🫠', 'Eriyen yüz', 'İfadeler'),
    ('😤', 'Burnundan soluyan', 'İfadeler'),
    ('😢', 'Gözü yaşlı', 'İfadeler'),
    ('😭', 'Hüngür hüngür ağlayan', 'İfadeler'),
    ('😱', 'Korkuyla çığlık', 'İfadeler'),
    ('😖', 'Sıkıntılı', 'İfadeler'),
    ('😡', 'Kızgın kırmızı', 'İfadeler'),
    ('😠', 'Öfkeli', 'İfadeler'),
    ('🤬', 'Ağzı sansürlü', 'İfadeler'),
    ('🤯', 'Beyni patlayan', 'İfadeler'),
    ('😳', 'Utanmış kızarmış', 'İfadeler'),
    ('🥵', 'Aşırı sıcak', 'İfadeler'),
    ('🥶', 'Donmuş soğuk', 'İfadeler'),
    ('🤢', 'Midesi bulanan', 'İfadeler'),
    ('🤮', 'Kusan', 'İfadeler'),
    ('🤧', 'Hapşıran', 'İfadeler'),
    ('😷', 'Maskeli', 'İfadeler'),
    ('🤒', 'Termometreli hasta', 'İfadeler'),
    ('🤕', 'Baş sargılı', 'İfadeler'),
    ('🤑', 'Para gözlü', 'İfadeler'),
    ('🤠', 'Kovboy şapkalı', 'İfadeler'),
    ('😈', 'Şeytani gülüş', 'İfadeler'),
    ('👿', 'Kızgın şeytan', 'İfadeler'),
    ('💀', 'Kafatası', 'İfadeler'),
    ('☠️', 'Korsan kafatası', 'İfadeler'),
    ('💩', 'Kaka', 'İfadeler'),
    ('🤡', 'Palyaço', 'İfadeler'),
    ('👻', 'Hayalet', 'İfadeler'),
    ('👽', 'Uzaylı', 'İfadeler'),
    ('🤖', 'Robot', 'İfadeler'),

    // Jestler & İnsanlar
    ('👋', 'El sallama', 'Jestler'),
    ('🤚', 'Kaldırılmış el', 'Jestler'),
    ('🖐️', 'Beş parmak açık', 'Jestler'),
    ('✋', 'Dur eli', 'Jestler'),
    ('🖖', 'Volkan selamı', 'Jestler'),
    ('👌', 'Tamam işareti', 'Jestler'),
    ('🤌', 'İtalyan jesti', 'Jestler'),
    ('🤏', 'Birazcık işareti', 'Jestler'),
    ('✌️', 'Zafer işareti', 'Jestler'),
    ('🤞', 'Şans dileme', 'Jestler'),
    ('🫰', 'Kalp parmak', 'Jestler'),
    ('🤟', 'Seni seviyorum eli', 'Jestler'),
    ('🤘', 'Rock boynuzları', 'Jestler'),
    ('🤙', 'Ara beni eli', 'Jestler'),
    ('👈', 'Solu işaret eden', 'Jestler'),
    ('👉', 'Sağı işaret eden', 'Jestler'),
    ('👆', 'Yukarı işaret eden', 'Jestler'),
    ('🖕', 'Orta parmak', 'Jestler'),
    ('👇', 'Aşağı işaret eden', 'Jestler'),
    ('☝️', 'Tek parmak yukarı', 'Jestler'),
    ('👍', 'Beğendim onayı', 'Jestler'),
    ('👎', 'Beğenmedim', 'Jestler'),
    ('✊', 'Kalkık yumruk', 'Jestler'),
    ('👊', 'Yumruk tokuşturma', 'Jestler'),
    ('🤛', 'Sol yumruk', 'Jestler'),
    ('🤜', 'Sağ yumruk', 'Jestler'),
    ('👏', 'Alkış', 'Jestler'),
    ('🙌', 'Eller havaya', 'Jestler'),
    ('🫶', 'İki elle kalp', 'Jestler'),
    ('👐', 'Açık eller', 'Jestler'),
    ('🤲', 'Dua eden eller', 'Jestler'),
    ('🤝', 'El sıkışma anlaşma', 'Jestler'),
    ('🙏', 'Teşekkür rica', 'Jestler'),
    ('✍️', 'Yazan el', 'Jestler'),
    ('💅', 'Oje süren tırnak', 'Jestler'),
    ('🤳', 'Selfie çeken', 'Jestler'),
    ('💪', 'Pazu güç', 'Jestler'),

    // Kalpler & Duygular
    ('❤️', 'Kırmızı kalp', 'Kalpler'),
    ('🧡', 'Turuncu kalp', 'Kalpler'),
    ('💛', 'Sarı kalp', 'Kalpler'),
    ('💚', 'Yeşil kalp', 'Kalpler'),
    ('💙', 'Mavi kalp', 'Kalpler'),
    ('💜', 'Mor kalp', 'Kalpler'),
    ('🖤', 'Siyah kalp', 'Kalpler'),
    ('🤍', 'Beyaz kalp', 'Kalpler'),
    ('🤎', 'Kahverengi kalp', 'Kalpler'),
    ('💔', 'Kırık kalp', 'Kalpler'),
    ('❤️‍🔥', 'Ateşli kalp', 'Kalpler'),
    ('❤️‍🩹', 'İyileşen kalp', 'Kalpler'),
    ('💖', 'Işıltılı kalp', 'Kalpler'),
    ('💗', 'Büyüyen kalp', 'Kalpler'),
    ('💓', 'Atan kalp', 'Kalpler'),
    ('💞', 'Dönen kalpler', 'Kalpler'),
    ('💕', 'İki pembe kalp', 'Kalpler'),
    ('💌', 'Aşk mektubu', 'Kalpler'),
    ('💋', 'Öpücük izi', 'Kalpler'),
    ('💯', 'Yüz tam puan', 'Kalpler'),
    ('💢', 'Öfke sembolü', 'Kalpler'),
    ('💥', 'Çarpışma patlama', 'Kalpler'),
    ('💫', 'Baş dönmesi yıldızlar', 'Kalpler'),
    ('💦', 'Ter damlaları', 'Kalpler'),
    ('💨', 'Rüzgar hız izi', 'Kalpler'),
    ('✨', 'Parıltılar ışıltı', 'Kalpler'),
    ('🔥', 'Ateş alev', 'Kalpler'),

    // Aktiviteler & Nesneler
    ('🎮', 'Oyun kolu konsol', 'Aktiviteler'),
    ('🕹️', 'Joystick oyun', 'Aktiviteler'),
    ('🎲', 'Zar oyun', 'Aktiviteler'),
    ('🎯', 'Hedef tahtası dart', 'Aktiviteler'),
    ('🏆', 'Kupa şampiyonluk', 'Aktiviteler'),
    ('🥇', 'Birincilik altın madalya', 'Aktiviteler'),
    ('🥈', 'İkincilik gümüş madalya', 'Aktiviteler'),
    ('🥉', 'Üçüncülük bronz madalya', 'Aktiviteler'),
    ('⚽', 'Futbol topu', 'Aktiviteler'),
    ('🏀', 'Basketbol topu', 'Aktiviteler'),
    ('🎉', 'Parti konfetisi kutlama', 'Aktiviteler'),
    ('🎊', 'Konfeti topu', 'Aktiviteler'),
    ('🎁', 'Hediye paketi', 'Aktiviteler'),
    ('🎈', 'Balon', 'Aktiviteler'),
    ('🎵', 'Müzik notası', 'Aktiviteler'),
    ('🎶', 'Müzik melodisi', 'Aktiviteler'),
    ('🎧', 'Kulaklık müzik', 'Aktiviteler'),
    ('🎤', 'Mikrofon şarkı', 'Aktiviteler'),
    ('💻', 'Dizüstü bilgisayar', 'Aktiviteler'),
    ('🖥️', 'Masaüstü bilgisayar ekranı', 'Aktiviteler'),
    ('📱', 'Akıllı telefon', 'Aktiviteler'),
    ('☕', 'Sıcak kahve çay', 'Aktiviteler'),
    ('🍕', 'Pizza dilimi', 'Aktiviteler'),
    ('🍔', 'Hamburger fast food', 'Aktiviteler'),

    // Semboller
    ('⭐', 'Yıldız', 'Semboller'),
    ('🌟', 'Parlayan yıldız', 'Semboller'),
    ('⚡', 'Şimşek yıldırım güç', 'Semboller'),
    ('✅', 'Yeşil onay işareti', 'Semboller'),
    ('✔️', 'Onay işareti', 'Semboller'),
    ('❌', 'Kırmızı çarpı iptal', 'Semboller'),
    ('❎', 'Kare çarpı', 'Semboller'),
    ('❓', 'Soru işareti kırmızı', 'Semboller'),
    ('❗', 'Ünlem işareti kırmızı', 'Semboller'),
    ('⚠️', 'Uyarı işareti dikkat', 'Semboller'),
    ('⛔', 'Girilmez yasak', 'Semboller'),
    ('🚫', 'Yasak işareti', 'Semboller'),
    ('🔴', 'Kırmızı daire canlı', 'Semboller'),
    ('🟢', 'Yeşil daire çevrim içi', 'Semboller'),
    ('🟡', 'Sarı daire uzakta', 'Semboller'),
    ('🟣', 'Mor daire berilyon', 'Semboller'),
  ];

  @override
  Widget build(BuildContext context) {
    final filtered = _emojis.where((item) {
      final (emoji, name, cat) = item;
      final matchQuery = _query.isEmpty ||
          name.toLowerCase().contains(_query.toLowerCase()) ||
          emoji.contains(_query);
      final matchCat = _category == 'Tümü' || cat == _category;
      return matchQuery && matchCat;
    }).toList();

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.emoji_emotions_outlined, size: 22),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Emoji Seç',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            autofocus: false,
            decoration: InputDecoration(
              hintText: 'Emoji ara…',
              prefixIcon: const Icon(Icons.search, size: 18),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onChanged: (val) => setState(() => _query = val.trim()),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final cat in _categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      label: Text(cat, style: const TextStyle(fontSize: 11)),
                      selected: _category == cat,
                      onSelected: (selected) {
                        if (selected) setState(() => _category = cat);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 380,
        height: 320,
        child: filtered.isEmpty
            ? const Center(
                child: Text(
                  'Eşleşen emoji bulunamadı.',
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                ),
              )
            : GridView.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 52,
                  mainAxisExtent: 52,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                ),
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final (emoji, label, _) = filtered[index];
                  return Tooltip(
                    message: label,
                    excludeFromSemantics: true,
                    child: Semantics(
                      label: label,
                      button: true,
                      excludeSemantics: true,
                      onTap: () => Navigator.pop(context, emoji),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => Navigator.pop(context, emoji),
                        child: Center(
                          child: Text(emoji, style: _emojiStyle),
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Kapat'),
        ),
      ],
    );
  }
}
