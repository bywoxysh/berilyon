import 'package:flutter/material.dart';

const _card = Color(0xff2c2a33);

/// Sağ üstteki büyük görsel kartı.
class HomeFeatureImage extends StatelessWidget {
  const HomeFeatureImage({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(42),
      border: Border.all(color: const Color(0xff0c0a18), width: 3),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.4),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(39),
      child: Image.asset(
        'assets/branding/home-feature.jpg',
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xff1a1240)),
      ),
    ),
  );
}

/// Soldaki renkli kenarlı bilgi kartı (başlık + içerik).
class HomeSideCard extends StatelessWidget {
  const HomeSideCard({
    super.key,
    required this.edge,
    required this.title,
    required this.child,
  });

  final List<Color> edge;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(10),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.35),
          blurRadius: 14,
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Row(
        children: [
          Container(
            width: 12,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: edge,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 14, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.topLeft,
                        maxHeight: double.infinity,
                        child: child,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class HomeEmptyNote extends StatelessWidget {
  const HomeEmptyNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 13),
  );
}

/// Hoş geldin kartındaki el sıkışma çizimi.
class HomeHands extends StatelessWidget {
  const HomeHands({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Image.asset(
      'assets/branding/home-hands.png',
      height: 118,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const Icon(
        Icons.handshake_rounded,
        size: 90,
        color: Color(0xff7c5cf0),
      ),
    ),
  );
}

/// Hoş geldin kartının "ANA SAYFA" / "ÖZELLİKLER" düğmeleri.
class HomePillButton extends StatelessWidget {
  const HomePillButton({
    super.key,
    required this.label,
    required this.filled,
    required this.onTap,
  });

  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: filled ? const Color(0xff8f5af7) : const Color(0xff07050f),
    shape: StadiumBorder(
      side: filled
          ? BorderSide.none
          : const BorderSide(color: Color(0xff4a34c4), width: 2),
    ),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Center(
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.4,
          ),
        ),
      ),
    ),
  );
}

/// Alttaki mesaj çubuğu: yazmak için bir sohbet seçtirir (yeni sohbet).
class HomeMessageBar extends StatelessWidget {
  const HomeMessageBar({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xff12101d),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(42),
      side: const BorderSide(color: Color(0xff2a2540), width: 2),
    ),
    child: InkWell(
      customBorder: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(42),
      ),
      onTap: onTap,
      child: Stack(
        children: [
          const Positioned(
            left: 36,
            top: 26,
            child: Text(
              'Mesaj yaz ...',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: 12,
            child: Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: Alignment(-0.3, -0.4),
                  colors: [
                    Color(0xff9d6bff),
                    Color(0xff4a1fb0),
                    Color(0xff1a0a50),
                  ],
                ),
                boxShadow: [
                  BoxShadow(color: Color(0x668f5af7), blurRadius: 14),
                ],
              ),
              child: const Icon(
                Icons.send_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
