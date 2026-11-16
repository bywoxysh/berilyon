import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/models/app_preferences.dart';
import '../../data/models/person.dart';
import 'bounded_memory_image.dart';
import 'data_image.dart';
import 'theme/berilyon_style.dart';
import 'person_context_menu.dart';

class Avatar extends StatefulWidget {
  const Avatar({
    super.key,
    this.person,
    this.label,
    this.size = 40,
    this.playback = GifPlayback.hover,
    this.playNow = false,
  });
  final Person? person;
  final String? label;
  final double size;

  /// Hareketli GIF avatar: varsayılan olarak fare üstüne gelince oynar.
  final GifPlayback playback;

  /// Fare olmasa da oynat (örneğin görüşmede konuşurken).
  final bool playNow;
  @override
  State<Avatar> createState() => _AvatarState();
}

class _AvatarState extends State<Avatar> {
  String? _encoded;
  Uint8List? _bytes;
  @override
  Widget build(BuildContext context) {
    final name = widget.person?.name ?? widget.label ?? '?';
    final image = widget.person?.avatar;
    if (image != _encoded) {
      _encoded = image;
      _bytes = null;
      _bytes = decodeDataImage(image);
    }
    final initial = Center(
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        style: TextStyle(
          fontSize: widget.size * .4,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    return PersonContextTarget(
      person: widget.person,
      child: Semantics(
        label: name,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(switch (BerilyonStyle.of(
            context,
          ).avatarShape) {
            AvatarShape.circle => widget.size / 2,
            AvatarShape.rounded => widget.size * .3,
            AvatarShape.square => 3.0,
          }),
          child: ColoredBox(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: SizedBox.square(
              dimension: widget.size,
              child: _bytes == null
                  ? initial
                  : BoundedMemoryImage(
                      bytes: _bytes!,
                      width: widget.size,
                      height: widget.size,
                      fit: BoxFit.cover,
                      cacheWidth: 128,
                      playback: widget.playback,
                      playNow: widget.playNow,
                      fallback: initial,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
