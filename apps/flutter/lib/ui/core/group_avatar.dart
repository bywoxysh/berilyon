import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/models/app_preferences.dart';
import '../../data/models/conversation.dart';
import 'bounded_memory_image.dart';
import 'profile_image_bytes.dart';
import 'theme/berilyon_style.dart';

/// A group's profile picture (animated when it is a GIF), or its initials.
class GroupAvatar extends StatefulWidget {
  const GroupAvatar({
    super.key,
    required this.group,
    this.size = 40,
    this.playback = GifPlayback.hover,
  });

  final Conversation group;
  final double size;

  /// Hareketli GIF grup resmi: varsayılan olarak fare üstüne gelince oynar.
  final GifPlayback playback;

  @override
  State<GroupAvatar> createState() => _GroupAvatarState();
}

class _GroupAvatarState extends State<GroupAvatar> {
  @override
  Widget build(BuildContext context) => ProfileImageBytes(
    value: widget.group.icon,
    banner: false,
    builder: (context, bytes) => _build(context, bytes),
  );
  Widget _build(BuildContext context, Uint8List? bytes) {
    final name = widget.group.name ?? 'Grup';
    final size = widget.size;
    final initials = Center(
      child: Text(
        name.trim().isEmpty
            ? '?'
            : name.trim().characters.take(2).toString().toUpperCase(),
        style: TextStyle(
          fontSize: size * .38,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
    final radius = switch (BerilyonStyle.of(context).avatarShape) {
      AvatarShape.circle => size / 2,
      AvatarShape.rounded => size * .3,
      AvatarShape.square => 3.0,
    };
    return Semantics(
      label: name,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox.square(
          dimension: size,
          child: bytes == null
              ? ColoredBox(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: 0.55),
                  child: initials,
                )
              : BoundedMemoryImage(
                  bytes: bytes,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  cacheWidth: (size * 3).round(),
                  playback: widget.playback,
                  fallback: initials,
                ),
        ),
      ),
    );
  }
}
