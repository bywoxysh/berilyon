import 'package:flutter/material.dart';

import '../../../../data/models/chat_message.dart';
import '../../../../data/models/person.dart';
import '../../../../ui/core/avatar.dart';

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
  });
  final ChatMessage message;
  final Person? author;
  final bool mine;
  final void Function(Attachment) onFile;
  final VoidCallback onEdit, onDelete;
  final VoidCallback? onProfile;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (onProfile != null)
            Semantics(
              container: true,
              label: '${author?.name ?? 'Kullanıcı'} profilini aç',
              button: true,
              excludeSemantics: true,
              onTap: onProfile,
              child: InkWell(
                onTap: onProfile,
                borderRadius: BorderRadius.circular(24),
                child: SizedBox.square(
                  dimension: 48,
                  child: Center(child: Avatar(person: author, size: 34)),
                ),
              ),
            )
          else
            Avatar(person: author, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      author?.name ?? 'Kullanıcı',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${message.createdAt.toLocal().hour.toString().padLeft(2, '0')}:${message.createdAt.toLocal().minute.toString().padLeft(2, '0')}${message.editedAt != null ? ' · düzenlendi' : ''}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
                if (message.text.isNotEmpty)
                  Semantics(
                    container: true,
                    label: message.text,
                    child: ExcludeSemantics(
                      child: SelectableText(message.text),
                    ),
                  ),
                ...message.attachments.map(
                  (a) => Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: OutlinedButton.icon(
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
                  ),
                ),
              ],
            ),
          ),
          if (mine)
            PopupMenuButton<String>(
              tooltip: 'Mesaj işlemleri',
              onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Düzenle')),
                PopupMenuItem(value: 'delete', child: Text('Sil')),
              ],
            ),
        ],
      ),
    ),
  );
}
