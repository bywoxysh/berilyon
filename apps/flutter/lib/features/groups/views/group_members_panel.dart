import '../../../ui/core/person_context_menu.dart';
import 'package:flutter/material.dart';

import '../../../data/models/conversation.dart';
import '../../../data/models/person.dart';
import '../../../ui/core/avatar.dart';
import '../../../ui/core/theme/berilyon_style.dart';

/// Right-hand panel of a group chat: members with their role and presence,
/// an invite button and, for the owner, the settings gear.
class GroupMembersPanel extends StatelessWidget {
  const GroupMembersPanel({
    super.key,
    required this.group,
    required this.online,
    required this.me,
    this.onInvite,
    this.onSettings,
    this.onProfile,
  });

  final Conversation group;
  final Set<String> online;
  final Person me;
  final VoidCallback? onInvite, onSettings;
  final void Function(Person)? onProfile;

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    final members = [...group.members]
      ..sort((a, b) {
        final owner =
            (group.ownerId == b.id ? 1 : 0) - (group.ownerId == a.id ? 1 : 0);
        if (owner != 0) return owner;
        final presence =
            (online.contains(b.id) ? 1 : 0) - (online.contains(a.id) ? 1 : 0);
        return presence != 0 ? presence : a.name.compareTo(b.name);
      });
    return Material(
      color: Colors.transparent,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Text(
                'Grup üyeleri',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: style.text,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${group.members.length}',
                style: TextStyle(fontSize: 13, color: style.text2),
              ),
              const Spacer(),
              if (onSettings != null)
                IconButton(
                  tooltip: 'Grup ayarları',
                  onPressed: onSettings,
                  icon: Icon(
                    Icons.settings_outlined,
                    size: 20,
                    color: style.text,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (onInvite != null) ...[
            FilledButton.icon(
              onPressed: onInvite,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Üye davet et'),
              style: FilledButton.styleFrom(
                backgroundColor: style.panelAlt,
                foregroundColor: style.text,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: style.borderRadius),
              ),
            ),
            const SizedBox(height: 16),
          ],
          for (final person in members) _row(style, person),
        ],
      ),
    );
  }

  Widget _row(BerilyonStyle style, Person person) {
    final isMe = person.id == me.id;
    return PersonContextTarget(
      person: person,
      child: InkWell(
        onTap: onProfile != null && !isMe ? () => onProfile!(person) : null,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Avatar(person: person, size: 40),
                  if (online.contains(person.id))
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                          border: Border.all(color: style.panel, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMe ? '${person.name} (sen)' : person.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: style.text,
                      ),
                    ),
                    Text(
                      group.ownerId == person.id ? 'Kurucu' : 'Üye',
                      style: TextStyle(fontSize: 12, color: style.text2),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
