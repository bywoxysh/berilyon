import 'package:flutter/material.dart';
import '../../../data/models/person.dart';
import '../../../data/models/conversation.dart';
import '../../../data/models/relationship.dart';
import '../../../ui/core/avatar.dart';
import '../../../ui/core/person_context_menu.dart';
import '../../../ui/core/theme/berilyon_style.dart';
import '../../chat/view_models/workspace_view_model.dart';
import '../../chat/view_models/people_search_view_model.dart';
import '../../chat/views/friend_search_action.dart';
import '../../home/views/home_cards.dart';
import '../../home/views/home_page_header.dart';

class FriendsPage extends StatefulWidget {
  const FriendsPage({
    super.key,
    this.initialTab = 'all',
    this.modern = false,
    this.filter = '',
    required this.model,
    required this.searchFactory,
    required this.me,
    required this.onMessage,
    required this.onProfile,
  });
  final String initialTab;
  final bool modern;
  final String filter;
  final WorkspaceViewModel model;
  final Person me;
  final void Function(Conversation) onMessage;
  final void Function(Person) onProfile;
  final PeopleSearchViewModel Function() searchFactory;
  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  final _query = TextEditingController();
  late final _search = widget.searchFactory();
  late String _selectedTab = widget.initialTab;

  @override
  void dispose() {
    _search.dispose();
    _query.dispose();
    super.dispose();
  }

  Widget _tabButton(String key, String label, {int? count}) {
    final style = BerilyonStyle.of(context);
    final active = _selectedTab == key;
    return Material(
      color: active ? style.accent.withValues(alpha: 0.22) : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() => _selectedTab = key),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            count != null ? '$label ($count)' : label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: active ? FontWeight.bold : FontWeight.w500,
              color: active ? style.accent : style.text2,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openChatWith(Person p) async {
    try {
      final c = await widget.model.create('direct', [p.id]);
      widget.onMessage(c);
    } catch (e) {
      widget.model.showError(e);
    }
  }

  Future<void> _confirmBlock(Person person) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final style = BerilyonStyle.of(dialogContext);
        return AlertDialog(
          backgroundColor: style.panelAlt,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Kullanıcıyı Engelle'),
          content: Text(
            '${person.name} adlı kullanıcıyı engellemek istediğinize emin misiniz? Bu kullanıcı sizinle artık iletişim kuramayacaktır.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('İptal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xffef4444),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Engelle'),
            ),
          ],
        );
      },
    );
    if (confirmed == true && mounted) {
      try {
        await widget.model.blockPerson(person.id);
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('${person.name} engellendi.')));
        }
      } catch (e) {
        widget.model.showError(e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) => _build(context),
  );
  Widget _build(BuildContext context) {
    final relationships = widget.model.relationships;
    final acceptedRelationships = relationships
        .where((r) => r.state == 'accepted')
        .toList();
    final pendingIncoming = relationships
        .where((r) => r.state == 'pending' && r.to.id == widget.me.id)
        .toList();
    final pendingOutgoing = relationships
        .where((r) => r.state == 'pending' && r.from.id == widget.me.id)
        .toList();
    final blocked = relationships
        .where((r) => r.state == 'blocked' && r.from.id == widget.me.id)
        .toList();
    final totalPending = pendingIncoming.length + pendingOutgoing.length;

    List<Relationship> activeList;
    if (_selectedTab == 'online') {
      activeList = acceptedRelationships.where((r) {
        final p = r.from.id == widget.me.id ? r.to : r.from;
        return widget.model.online.contains(p.id);
      }).toList();
    } else if (_selectedTab == 'blocked') {
      activeList = blocked;
    } else if (_selectedTab == 'pending') {
      activeList = [...pendingIncoming, ...pendingOutgoing];
    } else {
      activeList = acceptedRelationships;
    }

    final filter = widget.filter.trim().toLowerCase();
    if (filter.isNotEmpty) {
      activeList = activeList.where((r) {
        final p = r.from.id == widget.me.id ? r.to : r.from;
        return '${p.name} ${p.tag}'.toLowerCase().contains(filter);
      }).toList();
    }
    return ListenableBuilder(
      listenable: _search,
      builder: (context, _) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.modern)
              HomePageHeader(
                title: 'Arkadaşlar',
                subtitle: 'Arkadaşların, isteklerin ve yeni bağlantıların.',
                icon: Icons.people_outline_rounded,
                actions: [
                  HomeAction(
                    label: 'Arkadaş ekle',
                    icon: Icons.person_add_alt_rounded,
                    primary: true,
                    onPressed: () => setState(() => _selectedTab = 'add'),
                  ),
                ],
              )
            else ...[
              Text(
                'SOHBETİN DİĞER TARAFI',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                  color: BerilyonStyle.of(context).text.withValues(alpha: 0.45),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    'Arkadaşlar',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: BerilyonStyle.of(context).text,
                    ),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: () => setState(() => _selectedTab = 'add'),
                    style: FilledButton.styleFrom(
                      backgroundColor: BerilyonStyle.of(context).accent,
                      foregroundColor:
                          ThemeData.estimateBrightnessForColor(
                                BerilyonStyle.of(context).accent,
                              ) ==
                              Brightness.dark
                          ? Colors.white
                          : Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text(
                      'Arkadaş ekle',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _tabButton('all', 'Tümü'),
                _tabButton('online', 'Çevrimiçi'),
                _tabButton('pending', 'Bekleyen', count: totalPending),
                _tabButton('blocked', 'Engellenenler'),
                _tabButton('add', 'Arkadaş ekle'),
              ],
            ),
            const SizedBox(height: 16),
            Divider(color: BerilyonStyle.of(context).border, height: 1),
            const SizedBox(height: 16),
            if (_selectedTab == 'add') ...[
              Container(
                decoration: BoxDecoration(
                  color: BerilyonStyle.of(context).panelAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: BerilyonStyle.of(context).border),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                child: TextField(
                  controller: _query,
                  onSubmitted: (_) => _search.search(_query.text),
                  style: TextStyle(
                    fontSize: 13,
                    color: BerilyonStyle.of(context).text,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Kullanıcı adı veya ad#0001',
                    hintStyle: TextStyle(
                      fontSize: 13,
                      color: BerilyonStyle.of(
                        context,
                      ).text.withValues(alpha: 0.35),
                    ),
                    border: InputBorder.none,
                    suffixIcon: IconButton(
                      tooltip: 'Arkadaş ara',
                      onPressed: () => _search.search(_query.text),
                      icon: Icon(
                        Icons.search,
                        size: 20,
                        color: BerilyonStyle.of(context).text2,
                      ),
                    ),
                  ),
                ),
              ),
              if (_search.busy)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: LinearProgressIndicator(),
                ),
              if (_search.error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _search.error!,
                    style: TextStyle(color: Colors.redAccent, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 12),
              ..._search.results.map(
                (p) => PersonContextTarget(
                  person: p,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: BerilyonStyle.of(context).panelAlt,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: BerilyonStyle.of(context).border,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: '${p.name} profilini aç',
                          onPressed: () => widget.onProfile(p),
                          icon: Avatar(person: p, size: 36),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: BerilyonStyle.of(context).text,
                                ),
                              ),
                              Text(
                                p.tag,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: BerilyonStyle.of(
                                    context,
                                  ).text.withValues(alpha: 0.45),
                                ),
                              ),
                            ],
                          ),
                        ),
                        FriendSearchAction(
                          key: ValueKey(p.id),
                          relationship: widget.model.relationshipWith(
                            widget.me.id,
                            p.id,
                          ),
                          me: widget.me.id,
                          onRequest: () => widget.model.requestFriend(p.id),
                          onAccept: () => widget.model.acceptFriend(
                            widget.model
                                .relationshipWith(widget.me.id, p.id)!
                                .id,
                          ),
                          onError: widget.model.showError,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ] else if (_selectedTab == 'blocked') ...[
              if (activeList.isEmpty) const Text('Engellediğin kişi yok.'),
              for (final relation in activeList)
                ListTile(
                  leading: Avatar(person: relation.to, size: 36),
                  title: Text(relation.to.name),
                  subtitle: Text(relation.to.tag),
                  trailing: TextButton(
                    onPressed: () async {
                      try {
                        await widget.model.removeRelationship(relation.id);
                      } catch (error) {
                        widget.model.showError(error);
                      }
                    },
                    child: const Text('Engeli kaldır'),
                  ),
                ),
            ] else if (_selectedTab == 'pending') ...[
              if (activeList.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      'Bekleyen arkadaşlık isteği yok.',
                      style: TextStyle(
                        fontSize: 13,
                        color: BerilyonStyle.of(
                          context,
                        ).text.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                )
              else
                ...activeList.map((r) {
                  final isIncoming = r.to.id == widget.me.id;
                  final p = isIncoming ? r.from : r.to;
                  return PersonContextTarget(
                    person: p,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: BerilyonStyle.of(context).panelAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: BerilyonStyle.of(context).border,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: '${p.name} profilini aç',
                            onPressed: () => widget.onProfile(p),
                            icon: Avatar(person: p, size: 36),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.name,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: BerilyonStyle.of(context).text,
                                  ),
                                ),
                                Text(
                                  isIncoming
                                      ? 'Gelen arkadaşlık isteği'
                                      : 'İstek gönderildi',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: BerilyonStyle.of(
                                      context,
                                    ).text.withValues(alpha: 0.45),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isIncoming)
                            FilledButton(
                              onPressed: () async {
                                try {
                                  await widget.model.acceptFriend(r.id);
                                } catch (e) {
                                  widget.model.showError(e);
                                }
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: BerilyonStyle.of(
                                  context,
                                ).accent,
                                foregroundColor:
                                    ThemeData.estimateBrightnessForColor(
                                          BerilyonStyle.of(context).accent,
                                        ) ==
                                        Brightness.dark
                                    ? Colors.white
                                    : Colors.black,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: const Text(
                                'Kabul et',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            )
                          else
                            Text(
                              'Bekliyor',
                              style: TextStyle(
                                fontSize: 12,
                                color: BerilyonStyle.of(
                                  context,
                                ).text.withValues(alpha: 0.4),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
            ] else ...[
              if (activeList.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      _selectedTab == 'online'
                          ? 'Şu anda çevrimiçi arkadaşın yok.'
                          : 'Henüz bir arkadaşın yok. Yeni arkadaşlar ekleyebilirsin.',
                      style: TextStyle(
                        fontSize: 13,
                        color: BerilyonStyle.of(
                          context,
                        ).text.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                )
              else
                ...activeList.map((r) {
                  final p = r.from.id == widget.me.id ? r.to : r.from;
                  return PersonContextTarget(
                    person: p,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: BerilyonStyle.of(context).panelAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: BerilyonStyle.of(context).border,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: '${p.name} profilini aç',
                            onPressed: () => widget.onProfile(p),
                            icon: Avatar(person: p, size: 36),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: InkWell(
                              onTap: () => _openChatWith(p),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: BerilyonStyle.of(context).text,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${p.tag} · ${widget.model.presenceFor(p.id).label}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: BerilyonStyle.of(
                                        context,
                                      ).text.withValues(alpha: 0.45),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Mesaj gönder',
                            icon: const Icon(
                              Icons.chat_bubble_outline,
                              size: 18,
                            ),
                            color: BerilyonStyle.of(
                              context,
                            ).text.withValues(alpha: 0.65),
                            onPressed: () => _openChatWith(p),
                          ),
                          IconButton(
                            tooltip: 'Kişiyi Engelle',
                            icon: const Icon(Icons.block_outlined, size: 18),
                            color: BerilyonStyle.of(
                              context,
                            ).text.withValues(alpha: 0.45),
                            hoverColor: Colors.red.withValues(alpha: 0.15),
                            onPressed: () => _confirmBlock(p),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ],
        ),
      ),
    );
  }
}
