import '../../../../ui/core/person_context_menu.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'message_image_preview.dart';
import 'message_text.dart';

import '../../../../data/models/app_preferences.dart';
import '../../../../data/models/chat_message.dart';
import '../../../../data/models/person.dart';
import '../../../../ui/core/avatar.dart';
import '../../../../ui/core/theme/berilyon_style.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.author,
    required this.mine,
    required this.onFile,
    required this.onEdit,
    required this.onDelete,
    this.onProfile,
    this.onReply,
    this.replyAuthor,
    this.loadImage,
    this.sending = false,
    this.failed = false,
    this.onRetry,
  });

  final ChatMessage message;
  final Person? author;
  final bool mine, sending, failed;
  final VoidCallback? onRetry;
  final void Function(Attachment) onFile;
  final VoidCallback onEdit, onDelete;
  final VoidCallback? onProfile, onReply;
  final String? replyAuthor;
  final Future<Uint8List> Function(Attachment)? loadImage;

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    final kind = style.messageStyle;
    final compact = kind == MessageStyle.compact;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Padding(
        padding: switch (kind) {
          MessageStyle.classic => const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 8,
          ),
          MessageStyle.compact => const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 2,
          ),
          MessageStyle.bubbles => const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 6,
          ),
        },
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (style.showAvatars) ...[
              _avatar(compact ? 26 : 34, compact ? 40 : 48),
              SizedBox(width: compact ? 8 : 12),
            ],
            Expanded(child: _content(context, style, kind)),
            if (mine || onReply != null)
              SizedBox.square(
                dimension: 48,
                child: sending || failed
                    ? failed
                          ? IconButton(
                              tooltip: 'Gönderilemedi · Yeniden dene',
                              onPressed: onRetry,
                              icon: const Icon(Icons.error_outline),
                            )
                          : const Center(
                              child: Tooltip(
                                message: 'Gönderiliyor…',
                                child: Icon(Icons.schedule, size: 18),
                              ),
                            )
                    : _menu(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _avatar(double size, double tapSize) {
    if (onProfile == null) return Avatar(person: author, size: size);
    return Semantics(
      container: true,
      label: '${author?.name ?? 'Kullanıcı'} profilini aç',
      button: true,
      excludeSemantics: true,
      onTap: onProfile,
      child: InkWell(
        onTap: onProfile,
        borderRadius: BorderRadius.circular(tapSize / 2),
        child: SizedBox.square(
          dimension: tapSize,
          child: Center(
            child: Avatar(person: author, size: size),
          ),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    BerilyonStyle style,
    MessageStyle kind,
  ) {
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (message.replyToId != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                Icon(Icons.reply, size: 16, color: style.text2),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    message.reply == null
                        ? 'Yanıtlanan mesaj silinmiş veya kullanılamıyor.'
                        : '${replyAuthor ?? 'Kullanıcı'}: ${message.reply!.text.isEmpty ? 'Dosya eki' : message.reply!.text}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: style.text2,
                      fontSize: style.messageFontSize * .9,
                    ),
                  ),
                ),
              ],
            ),
          ),
        _header(context, style),
        if (message.text.isNotEmpty) _text(style),
        for (final a in message.attachments) _attachment(a),
      ],
    );
    if (kind != MessageStyle.bubbles) return body;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: BoxDecoration(
            color: mine ? style.accent.withValues(alpha: 0.18) : style.panelAlt,
            borderRadius: BorderRadius.circular(
              style.radius.clamp(6.0, 20.0).toDouble(),
            ),
            border: Border.all(
              color: mine ? style.accent.withValues(alpha: 0.35) : style.border,
            ),
          ),
          child: body,
        ),
      ),
    );
  }

  Widget _header(BuildContext context, BerilyonStyle style) {
    final time = _timeText(style.showTimes);
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        PersonContextTarget(
          person: author,
          child: Text(
            author?.name ?? 'Kullanıcı',
            style: TextStyle(fontWeight: FontWeight.w600, color: style.text),
          ),
        ),
        if (time != null)
          Text(
            time,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: style.text2),
          ),
      ],
    );
  }

  String? _timeText(bool showTimes) {
    final edited = message.editedAt != null;
    if (!showTimes) return edited ? 'düzenlendi' : null;
    final t = message.createdAt.toLocal();
    final clock =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return edited ? '$clock · düzenlendi' : clock;
  }

  Widget _text(BerilyonStyle style) => MessageText(
    text: message.text,
    mentions: message.mentions,
    accent: style.accent,
    style: TextStyle(
      fontSize: style.messageFontSize,
      height: style.messageLineHeight,
      color: style.text,
    ),
  );

  Widget _attachment(Attachment a) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: a.mime.startsWith('image/') && loadImage != null
        ? MessageImagePreview(
            key: ValueKey(a.id),
            attachment: a,
            load: loadImage!,
            onOpen: () => onFile(a),
          )
        : OutlinedButton.icon(
            onPressed: () => onFile(a),
            icon: Icon(
              a.mime.startsWith('image/')
                  ? Icons.image_outlined
                  : Icons.attach_file,
            ),
            label: Text(
              '${a.name} · ${(a.size / 1024).ceil()} KB',
              overflow: TextOverflow.ellipsis,
            ),
          ),
  );

  Widget _menu() => PopupMenuButton<String>(
    tooltip: 'Mesaj işlemleri',
    onSelected: (v) {
      if (v == 'reply') {
        onReply?.call();
      } else if (v == 'edit') {
        onEdit();
      } else if (v == 'delete') {
        onDelete();
      }
    },
    itemBuilder: (_) => [
      if (onReply != null)
        const PopupMenuItem(value: 'reply', child: Text('Yanıtla')),
      if (mine) const PopupMenuItem(value: 'edit', child: Text('Düzenle')),
      if (mine) const PopupMenuItem(value: 'delete', child: Text('Sil')),
    ],
  );
}
