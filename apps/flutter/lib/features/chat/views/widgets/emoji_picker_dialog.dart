import 'package:flutter/material.dart';

/// Unicode characters only; custom uploaded emotes require their own API.
class EmojiPickerDialog extends StatelessWidget {
  const EmojiPickerDialog({super.key});
  static const _items = <(String, String)>[
    ('😀', 'Gülümse'),
    ('😂', 'Kahkaha'),
    ('😊', 'Mutlu'),
    ('😍', 'Hayran'),
    ('😎', 'Havalı'),
    ('🤔', 'Düşünüyor'),
    ('😅', 'Terli gülümseme'),
    ('🥳', 'Kutlama'),
    ('😢', 'Üzgün'),
    ('😭', 'Ağlıyor'),
    ('😮', 'Şaşkın'),
    ('😴', 'Uykulu'),
    ('👍', 'Beğen'),
    ('👎', 'Beğenme'),
    ('👏', 'Alkış'),
    ('🙌', 'Yaşasın'),
    ('👋', 'Selam'),
    ('🙏', 'Teşekkür'),
    ('💪', 'Güç'),
    ('🤝', 'El sıkışma'),
    ('❤️', 'Kalp'),
    ('🧡', 'Turuncu kalp'),
    ('💜', 'Mor kalp'),
    ('💚', 'Yeşil kalp'),
    ('🔥', 'Ateş'),
    ('🎉', 'Konfeti'),
    ('✨', 'Parıltı'),
    ('⭐', 'Yıldız'),
    ('✅', 'Onay'),
    ('❌', 'Çarpı'),
    ('🎮', 'Oyun'),
    ('🎵', 'Müzik'),
  ];
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Emoji seç'),
    content: SizedBox(
      width: 320,
      height: 300,
      child: GridView.builder(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 64,
        ),
        itemCount: _items.length,
        itemBuilder: (context, index) {
          final (emoji, label) = _items[index];
          return Tooltip(
            message: label,
            excludeFromSemantics: true,
            child: Semantics(
              label: label,
              button: true,
              excludeSemantics: true,
              onTap: () => Navigator.pop(context, emoji),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.pop(context, emoji),
                child: Center(
                  child: Text(emoji, style: const TextStyle(fontSize: 26)),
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
