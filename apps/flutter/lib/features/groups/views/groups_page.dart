import 'package:flutter/material.dart';
import '../../../data/models/person.dart';
import '../../../data/models/conversation.dart';
import '../../../ui/core/group_avatar.dart';
import '../../../ui/core/bounded_memory_image.dart';
import '../../../ui/core/profile_image_bytes.dart';
import '../../../ui/core/theme/berilyon_style.dart';
import '../../chat/view_models/workspace_view_model.dart';
import '../../home/views/home_cards.dart';
import '../../home/views/home_page_header.dart';

class GroupsPage extends StatelessWidget {
  const GroupsPage({
    super.key,
    this.modern = false,
    this.filter = '',
    required this.model,
    required this.me,
    required this.onCreateGroup,
    required this.onJoinGroup,
    required this.onOpen,
  });

  final bool modern;
  final String filter;
  final WorkspaceViewModel model;
  final Person me;
  final VoidCallback onCreateGroup;
  final VoidCallback onJoinGroup;
  final void Function(Conversation) onOpen;

  @override
  Widget build(BuildContext context) {
    final groups = model.conversations
        .where(
          (c) =>
              c.kind == 'group' &&
              c
                  .title(me.id)
                  .toLowerCase()
                  .contains(filter.trim().toLowerCase()),
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (modern)
          HomePageHeader(
            title: 'Grupların',
            subtitle: 'Arkadaşlarınla aynı yerde buluş.',
            icon: Icons.groups_outlined,
            actions: [
              HomeAction(
                label: 'Davetle katıl',
                icon: Icons.link_rounded,
                onPressed: onJoinGroup,
              ),
              HomeAction(
                label: 'Grup oluştur',
                icon: Icons.add_rounded,
                primary: true,
                onPressed: onCreateGroup,
              ),
            ],
          )
        else ...[
          Text(
            'BİRLİKTE DAHA GÜZEL',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
              color: Colors.white.withValues(alpha: 0.45),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Text(
                'Grupların',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              OutlinedButton(
                onPressed: onJoinGroup,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Davetle katıl'),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                onPressed: onCreateGroup,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.add, size: 16),
                label: const Text(
                  'Grup oluştur',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'Henüz bir grubun yok. Yeni bir grup oluşturabilirsin.',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.45),
                ),
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = (constraints.maxWidth / 300).floor().clamp(1, 4);
              final cardWidth = modern
                  ? (constraints.maxWidth - (columns - 1) * 16) / columns
                  : ((constraints.maxWidth - 16) / 2).clamp(180.0, 320.0);
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: groups.map((g) {
                  return SizedBox(
                    width: cardWidth,
                    child: Container(
                      decoration: BoxDecoration(
                        color: BerilyonStyle.of(context).panelAlt,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            height: 70,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ColoredBox(
                                  color: BerilyonStyle.of(context).panelAlt,
                                ),
                                ProfileImageBytes(
                                  value: g.banner,
                                  banner: true,
                                  builder: (context, banner) => banner == null
                                      ? const SizedBox.shrink()
                                      : BoundedMemoryImage(
                                          bytes: banner,
                                          fit: BoxFit.cover,
                                          width: double.infinity,
                                          height: double.infinity,
                                          fallback: const SizedBox.shrink(),
                                        ),
                                ),
                                Positioned(
                                  left: 12,
                                  bottom: 8,
                                  child: GroupAvatar(group: g, size: 40),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  g.title(me.id),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${g.members.length} üye',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.white.withValues(alpha: 0.45),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                InkWell(
                                  onTap: () => onOpen(g),
                                  child: Row(
                                    children: [
                                      Text(
                                        modern ? 'Sohbeti aç' : 'Sohbete katıl',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white.withValues(
                                            alpha: 0.7,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 14,
                                        color: Colors.white.withValues(
                                          alpha: 0.7,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
      ],
    );
  }
}
