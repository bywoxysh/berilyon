import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/models/person.dart';
import 'bounded_memory_image.dart';

class Avatar extends StatefulWidget {
  const Avatar({super.key, this.person, this.label, this.size = 40});
  final Person? person;
  final String? label;
  final double size;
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
      if (image != null &&
          image.length < 1500000 &&
          RegExp(r'^data:image/(png|jpeg|webp);base64,').hasMatch(image)) {
        try {
          _bytes = base64Decode(image.substring(image.indexOf(',') + 1));
        } catch (_) {
          /* Initials remain visible. */
        }
      }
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
    return Semantics(
      label: name,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.size * .3),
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
                    fallback: initial,
                  ),
          ),
        ),
      ),
    );
  }
}
