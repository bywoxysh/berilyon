import 'dart:typed_data';
import 'package:flutter/material.dart';

import '../../../data/models/app_preferences.dart';
import '../../../data/models/conversation.dart';
import '../../../ui/core/bounded_memory_image.dart';
import '../../../ui/core/profile_image_bytes.dart';
import '../../../ui/core/group_avatar.dart';
import '../../../ui/core/theme/berilyon_style.dart';

/// The group's profile, pinned above the chat so it never scrolls away: a
/// full-width banner (animated when it is a GIF) carrying the chat actions, the
/// group picture overlapping its lower edge, then name and description. Every
/// group gets it; a missing banner falls back to an accent gradient.
class GroupProfileCard extends StatelessWidget {
  const GroupProfileCard({
    super.key,
    required this.group,
    this.actions = const [],
    this.leading,
  });

  final Conversation group;
  final List<Widget> actions;
  final Widget? leading;

  static const _avatar = 84.0;

  @override
  Widget build(BuildContext context) => ProfileImageBytes(
    value: group.banner,
    banner: true,
    builder: (context, banner) => _build(context, banner),
  );
  Widget _build(BuildContext context, Uint8List? banner) {
    final style = BerilyonStyle.of(context);
    final about = group.description.trim();
    final subtitle = about.isEmpty
        ? '${group.members.length} üye'
        : '${group.members.length} üye · $about';
    final ringRadius = switch (style.avatarShape) {
      AvatarShape.circle => (_avatar + 8) / 2,
      AvatarShape.rounded => (_avatar + 8) * .3,
      AvatarShape.square => 5.0,
    };
    // Pinned, so keep it compact: the banner follows the window height.
    final bannerHeight = (MediaQuery.sizeOf(context).height * 0.15).clamp(
      88.0,
      140.0,
    );
    return Material(
      color: style.chatBg,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            height: bannerHeight + _avatar / 2,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: bannerHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (banner != null)
                        BoundedMemoryImage(
                          bytes: banner,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity,
                          playback: GifPlayback.hover,
                          fallback: _fallbackBanner(style),
                        )
                      else
                        _fallbackBanner(style),
                      // Darkens the top so the white action icons stay legible
                      // on any banner picture.
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.center,
                            colors: [Color(0x73000000), Color(0x00000000)],
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                          child: IconTheme(
                            data: const IconThemeData(color: Colors.white),
                            child: Row(
                              children: [?leading, const Spacer(), ...actions],
                            ),
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: ColoredBox(
                          color: style.accent.withValues(alpha: 0.55),
                          child: const SizedBox(
                            width: double.infinity,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: bannerHeight - _avatar / 2,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: style.chatBg,
                      borderRadius: BorderRadius.circular(ringRadius),
                      border: Border.all(color: style.accent, width: 2),
                    ),
                    child: GroupAvatar(group: group, size: _avatar),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              group.name ?? 'Grup',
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
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 2, 24, 12),
            child: Text(
              subtitle,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: style.text2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallbackBanner(BerilyonStyle style) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.alphaBlend(style.accent.withValues(alpha: 0.5), style.panel),
          style.panelAlt,
        ],
      ),
    ),
  );
}
