import 'package:flutter/material.dart';

import '../../../data/models/conversation.dart';
import '../../../data/models/person.dart';
import '../../../ui/core/avatar.dart';
import '../../../ui/core/group_avatar.dart';
import '../../home/views/home_cards.dart';
import '../../home/views/home_page_header.dart';
import '../view_models/workspace_view_model.dart';

class ConversationsPage extends StatelessWidget {
  const ConversationsPage({
    super.key,
    required this.model,
    required this.me,
    required this.query,
    required this.onNew,
    required this.onOpen,
  });
  final WorkspaceViewModel model;
  final Person me;
  final String query;
  final VoidCallback onNew;
  final ValueChanged<Conversation> onOpen;

  @override
  Widget build(BuildContext context) {
    final filter = query.trim().toLowerCase();
    final conversations = model.conversations
        .where(
          (c) => '${c.title(me.id)} ${c.members.map((p) => p.tag).join(' ')}'
              .toLowerCase()
              .contains(filter),
        )
        .toList();
    return ListView(
      key: const Key('conversations-page'),
      padding: const EdgeInsets.all(16),
      children: [
        HomePageHeader(
          title: 'Sohbetler',
          subtitle: 'Konuşmalarına kaldığın yerden devam et.',
          icon: Icons.chat_bubble_outline_rounded,
          actions: [
            HomeAction(
              label: 'Yeni sohbet',
              onPressed: onNew,
              icon: Icons.add_rounded,
              primary: true,
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (conversations.isEmpty)
          HomeEmptyState(
            icon: Icons.chat_bubble_outline_rounded,
            title: filter.isEmpty ? 'Henüz sohbetin yok' : 'Sohbet bulunamadı',
            message: filter.isEmpty
                ? 'Bir arkadaşınla yeni bir sohbet başlat.'
                : 'Başka bir ad veya etiketle aramayı dene.',
            action: 'Yeni sohbet',
            onAction: onNew,
          ),
        for (final c in conversations) ...[
          HomePanel(
            padding: EdgeInsets.zero,
            child: ListTile(
              key: ValueKey('conversation-card-${c.id}'),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 10,
              ),
              leading: c.kind == 'group'
                  ? GroupAvatar(group: c, size: 44)
                  : Avatar(
                      person: c.members.where((p) => p.id != me.id).firstOrNull,
                      label: c.title(me.id),
                      size: 44,
                    ),
              title: Text(
                c.title(me.id),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                c.kind == 'group'
                    ? '${c.members.length} üye · Grup sohbeti'
                    : model
                          .presenceFor(
                            c.members
                                    .where((p) => p.id != me.id)
                                    .firstOrNull
                                    ?.id ??
                                '',
                          )
                          .label,
                style: const TextStyle(color: homeMuted, fontSize: 12),
              ),
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: homeMuted,
              ),
              onTap: () => onOpen(c),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}
