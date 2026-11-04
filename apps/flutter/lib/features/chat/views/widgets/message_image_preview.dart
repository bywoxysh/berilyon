import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/media/encoded_image_size.dart';
import '../../../../data/models/chat_message.dart';
import '../../../../ui/core/bounded_memory_image.dart';

/// Downloads through the authenticated file API; never loads attachment URLs.
class MessageImagePreview extends StatefulWidget {
  const MessageImagePreview({
    super.key,
    required this.attachment,
    required this.load,
    required this.onOpen,
  });

  final Attachment attachment;
  final Future<Uint8List> Function(Attachment) load;
  final VoidCallback onOpen;

  @override
  State<MessageImagePreview> createState() => _MessageImagePreviewState();
}

class _MessageImagePreviewState extends State<MessageImagePreview> {
  late Future<Uint8List> _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(MessageImagePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attachment.id != widget.attachment.id) _load();
  }

  void _load() {
    _bytes = Future.sync(() => widget.load(widget.attachment));
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 420),
    child: FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        final size = bytes == null ? null : encodedImageSize(bytes);
        final fallback = OutlinedButton.icon(
          onPressed: widget.onOpen,
          icon: const Icon(Icons.image_outlined),
          label: Text(
            '${widget.attachment.name} · ${(widget.attachment.size / 1024).ceil()} KB',
            overflow: TextOverflow.ellipsis,
          ),
        );
        if (snapshot.hasError ||
            (snapshot.connectionState == ConnectionState.done &&
                size?.allowed != true)) {
          return fallback;
        }
        return Semantics(
          button: true,
          label: '${widget.attachment.name} görselini aç',
          child: InkWell(
            onTap: widget.onOpen,
            borderRadius: BorderRadius.circular(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: size == null
                    ? 4 / 3
                    : (size.width / size.height).clamp(0.75, 3.0),
                child: bytes == null
                    ? const Center(child: CircularProgressIndicator())
                    : BoundedMemoryImage(
                        bytes: bytes,
                        cacheWidth: 840,
                        fit: BoxFit.contain,
                        playback: GifPlayback.hover,
                        fallback: fallback,
                      ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
