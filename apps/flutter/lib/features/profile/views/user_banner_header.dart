import 'package:flutter/material.dart';

import '../../../data/models/app_preferences.dart';
import '../../../data/models/person.dart';
import '../../../ui/core/avatar.dart';
import '../../../ui/core/bounded_memory_image.dart';
import '../../../ui/core/data_image.dart';
import '../../../ui/core/theme/qube_style.dart';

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
    this.showDetails = true,
    this.bottomContent,
  });

  final Person person;
  final double bannerHeight;
  final double avatarSize;
  final Widget? topTrailing;
  final VoidCallback? onEditBanner;
  final VoidCallback? onEditAvatar;
  final bool showDetails;
  final Widget? bottomContent;

  @override
  Widget build(BuildContext context) {
    final style = QubeStyle.of(context);
    final bannerBytes = decodeDataImage(person.banner);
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
                      // Sağ üst butonlar (banner düzenleme veya kapatma)
                      if (topTrailing != null || onEditBanner != null)
                        Align(
                          alignment: Alignment.topRight,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (onEditBanner != null)
                                  IconButton.filledTonal(
                                    style: IconButton.styleFrom(
                                      backgroundColor: Colors.black45,
                                      foregroundColor: Colors.white,
                                    ),
                                    icon: const Icon(
                                      Icons.camera_alt_outlined,
                                      size: 18,
                                    ),
                                    tooltip: 'Banner değiştir',
                                    onPressed: onEditBanner,
                                  ),
                                ?topTrailing,
                              ],
                            ),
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
                child: MouseRegion(
                  cursor: onEditAvatar != null
                      ? SystemMouseCursors.click
                      : SystemMouseCursors.basic,
                  child: GestureDetector(
                    onTap: onEditAvatar,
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
                          Positioned(
                            bottom: 2,
                            right: 2,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: style.accent,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: style.panel,
                                  width: 2,
                                ),
                              ),
                              child: const Icon(
                                Icons.edit,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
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

  Widget _fallbackBanner(QubeStyle style) {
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
