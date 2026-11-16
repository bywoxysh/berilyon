import 'dart:typed_data';
import 'package:flutter/material.dart';

import '../../../data/models/app_preferences.dart';
import '../../../data/models/person.dart';
import '../../../ui/core/avatar.dart';
import '../../../ui/core/bounded_memory_image.dart';
import '../../../ui/core/profile_image_bytes.dart';
import '../../../ui/core/theme/berilyon_style.dart';

/// Discord tarzı kullanıcı profil başlığı:
/// Üstte tam genişlikte banner, logonun yarısı banner üzerine, diğer yarısı
/// profil kartına oturacak şekilde yatayda tam ortalanmış avatar.
class UserBannerHeader extends StatelessWidget {
  const UserBannerHeader({
    super.key,
    required this.person,
    this.bannerHeight = 130.0,
    this.avatarSize = 84.0,
    this.topTrailing,
    this.onEditBanner,
    this.onEditAvatar,
    this.onRemoveBanner,
    this.onRemoveAvatar,
    this.showDetails = true,
    this.bottomContent,
  });

  final Person person;
  final double bannerHeight;
  final double avatarSize;
  final Widget? topTrailing;

  /// Banner'a / avatara tıklayınca çalışır (resim seçme). Sağ tık veya uzun
  /// basış menüsünde "Kaldır" yalnızca ilgili kaldırma işlevi verilirse çıkar.
  final VoidCallback? onEditBanner;
  final VoidCallback? onEditAvatar;
  final VoidCallback? onRemoveBanner;
  final VoidCallback? onRemoveAvatar;
  final bool showDetails;
  final Widget? bottomContent;

  @override
  Widget build(BuildContext context) => ProfileImageBytes(
    value: person.banner,
    banner: true,
    builder: (context, bannerBytes) => _build(context, bannerBytes),
  );
  Widget _build(BuildContext context, Uint8List? bannerBytes) {
    final style = BerilyonStyle.of(context);
    final ringRadius = switch (style.avatarShape) {
      AvatarShape.circle => (avatarSize + 8) / 2,
      AvatarShape.rounded => (avatarSize + 8) * 0.3,
      AvatarShape.square => 6.0,
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: double.infinity,
          height: bannerHeight + avatarSize / 2,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              // 1. Üst Banner
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: bannerHeight,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(16),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (bannerBytes != null)
                        BoundedMemoryImage(
                          bytes: bannerBytes,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity,
                          playback: GifPlayback.always,
                          fallback: _fallbackBanner(style),
                        )
                      else
                        _fallbackBanner(style),
                      // Üst karartma degrade katmanı
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0x66000000),
                              Color(0x00000000),
                              Color(0x40000000),
                            ],
                          ),
                        ),
                      ),
                      // Banner'ın üstüne basınca resim değişir (fare gelince ipucu).
                      if (onEditBanner != null)
                        Positioned.fill(
                          child: _EditSurface(
                            label: 'Banner değiştir',
                            icon: Icons.panorama_outlined,
                            onTap: onEditBanner!,
                            onRemove: bannerBytes != null
                                ? onRemoveBanner
                                : null,
                          ),
                        ),
                      // Sağ üst düğme (örneğin kapatma)
                      if (topTrailing != null)
                        Align(
                          alignment: Alignment.topRight,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: topTrailing,
                          ),
                        ),
                      // Banner alt kenar çizgisi
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: ColoredBox(
                          color: style.accent.withValues(alpha: 0.45),
                          child: const SizedBox(
                            width: double.infinity,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // 2. Banner'ın yarısına denk gelecek şekilde tam ortalanmış logo / avatar
              Positioned(
                top: bannerHeight - avatarSize / 2,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: style.panel,
                        borderRadius: BorderRadius.circular(ringRadius),
                        border: Border.all(
                          color: style.accent.withValues(alpha: 0.85),
                          width: 2.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Avatar(
                        person: person,
                        size: avatarSize,
                        playback: GifPlayback.always,
                      ),
                    ),
                    if (onEditAvatar != null)
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: _EditSurface(
                            label: 'Fotoğraf değiştir',
                            icon: Icons.account_circle_outlined,
                            onTap: onEditAvatar!,
                            onRemove: person.avatar != null
                                ? onRemoveAvatar
                                : null,
                            radius: avatarSize,
                            compactLabel: true,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (showDetails) ...[
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              person.name,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: style.text,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              person.tag,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: style.text2),
            ),
          ),
        ],
        ?bottomContent,
      ],
    );
  }

  Widget _fallbackBanner(BerilyonStyle style) {
    Color? baseColor;
    try {
      final clean = person.color.replaceAll('#', '');
      if (clean.length == 6) {
        final val = int.tryParse(clean, radix: 16);
        if (val != null) baseColor = Color(0xFF000000 | val);
      }
    } catch (_) {}
    final accent = baseColor ?? style.accent;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(accent.withValues(alpha: 0.65), style.panelAlt),
            Color.alphaBlend(style.accent.withValues(alpha: 0.35), style.panel),
            style.panelAlt,
          ],
        ),
      ),
    );
  }
}

/// Üstüne basınca resim seçtiren yüzey: fare gelince koyulaşır, simge ve ipucu
/// çıkar. Sağ tık veya uzun basış, "Kaldır" seçeneği olan bir menü açar.
class _EditSurface extends StatefulWidget {
  const _EditSurface({
    required this.label,
    required this.icon,
    required this.onTap,
    this.onRemove,
    this.radius = 0,
    this.compactLabel = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onRemove;
  final double radius;
  final bool compactLabel;

  @override
  State<_EditSurface> createState() => _EditSurfaceState();
}

class _EditSurfaceState extends State<_EditSurface> {
  bool _hover = false;

  Future<void> _menu(Offset position) async {
    final remove = widget.onRemove;
    if (remove == null) return;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx,
        position.dy,
      ),
      items: const [
        PopupMenuItem(value: 'change', child: Text('Değiştir')),
        PopupMenuItem(value: 'remove', child: Text('Kaldır')),
      ],
    );
    if (!mounted) return;
    if (choice == 'change') widget.onTap();
    if (choice == 'remove') remove();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    onEnter: (_) => setState(() => _hover = true),
    onExit: (_) => setState(() => _hover = false),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onSecondaryTapUp: (d) => _menu(d.globalPosition),
      onLongPressStart: (d) => _menu(d.globalPosition),
      child: Semantics(
        button: true,
        label: widget.label,
        child: AnimatedOpacity(
          opacity: _hover ? 1 : 0,
          duration: const Duration(milliseconds: 140),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(widget.radius),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.icon, color: Colors.white, size: 26),
                  if (!widget.compactLabel) ...[
                    const SizedBox(height: 4),
                    Text(
                      widget.label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
