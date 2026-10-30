import 'dart:async';

import 'package:flutter/material.dart';

import '../../../ui/core/accessible_selectable_text.dart';
import 'package:go_router/go_router.dart';

import '../../../app/dependencies.dart';
import '../../../data/models/person.dart';
import '../../../data/models/conversation.dart';
import '../../../data/models/relationship.dart';
import '../../../ui/core/avatar.dart';
import '../../calls/views/call_view.dart';
import '../view_models/workspace_view_model.dart';
import '../view_models/people_search_view_model.dart';
import 'chat_view.dart';
import '../../profile/view_models/profile_view_model.dart';
import '../../profile/views/person_profile_dialog.dart';
import '../../settings/views/settings_dialog.dart';
import 'message_search_dialog.dart';
import '../../groups/views/create_group_dialog.dart';

class WorkspaceHost extends StatefulWidget {
  const WorkspaceHost({
    super.key,
    required this.dependencies,
    required this.path,
  });
  final AppDependencies dependencies;
  final String path;
  @override
  State<WorkspaceHost> createState() => _WorkspaceHostState();
}

class _WorkspaceHostState extends State<WorkspaceHost> {
  late final WorkspaceScope _scope;
  final _filter = TextEditingController();
  @override
  void initState() {
    super.initState();
    _scope = widget.dependencies.createWorkspace(
      widget.dependencies.auth.person!,
    );
    unawaited(_scope.initialize().then((_) => _route()));
  }

  @override
  void didUpdateWidget(covariant WorkspaceHost old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) unawaited(_route());
  }

  String? _lastInvite;
  Future<void> _route() async {
    if (!mounted) return;
    final parts = widget.path.split('/');
    if (parts.length == 3 && ['chat', 'group'].contains(parts[1])) {
      await _scope.workspace.select(parts[2]);
    } else if (parts.length == 3 &&
        parts[1] == 'invite' &&
        _lastInvite != parts[2]) {
      _lastInvite = parts[2];
      await _joinGroup(parts[2]);
    }
  }

  @override
  void dispose() {
    _filter.dispose();
    _scope.dispose();
    super.dispose();
  }

  void _open(Conversation c) =>
      context.go('/${c.kind == 'group' ? 'group' : 'chat'}/${c.id}');
  Future<void> _newConversation() async {
    final query = TextEditingController();
    final search = _scope.createPeopleSearch();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => ListenableBuilder(
        listenable: search,
        builder: (dialogContext, _) => AlertDialog(
          title: Text('Yeni sohbet'),
          content: SizedBox(
            width: 400,
            height: 350,
            child: Column(
              children: [
                TextField(
                  controller: query,
                  decoration: InputDecoration(
                    labelText: 'Arkadaş etiketi veya kullanıcı adı',
                  ),
                  onSubmitted: (_) => search.search(query.text),
                ),
                SizedBox(height: 12),
                if (search.busy) LinearProgressIndicator(),
                if (search.error != null) Text(search.error!),
                Expanded(
                  child: ListView(
                    children: search.results
                        .map(
                          (p) => ListTile(
                            leading: IconButton(
                              tooltip: '${p.name} profilini aç',
                              onPressed: () => _personProfile(p),
                              icon: Avatar(person: p),
                            ),
                            title: Text(p.name),
                            subtitle: Text(p.tag),
                            onTap: () async {
                              try {
                                final c = await _scope.workspace.create(
                                  'direct',
                                  [p.id],
                                );
                                if (dialogContext.mounted) {
                                  Navigator.pop(dialogContext);
                                }
                                if (mounted) _open(c);
                              } catch (e) {
                                _scope.workspace.showError(e);
                              }
                            },
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('Kapat'),
            ),
          ],
        ),
      ),
    );
    search.dispose();
    query.dispose();
  }

  void _settings([int initialTab = 0]) {
    final me = widget.dependencies.auth.person;
    ProfileViewModel? profileModel;
    if (me != null) {
      profileModel = _scope.createProfile(me);
    }
    unawaited(
      showDialog<void>(
        context: context,
        builder: (_) => SettingsDialog(
          model: widget.dependencies.preferences,
          devices: widget.dependencies.devices,
          updates: widget.dependencies.updates,
          profileModel: profileModel,
          onLogout: () => widget.dependencies.auth.logout(),
          initialTab: initialTab,
        ),
      ).then((_) {
        profileModel?.dispose();
      }),
    );
  }

  void _appearance() => _settings(1);
  Future<void> _profile() async => _settings(0);

  Future<void> _createGroup() async {
    final me = widget.dependencies.auth.person;
    if (me == null) return;
    final model = _scope.createGroup(me);
    try {
      final c = await showDialog<Conversation>(
        context: context,
        builder: (_) => CreateGroupDialog(model: model),
      );
      if (mounted && c != null) _open(c);
    } finally {
      model.dispose();
    }
  }

  Future<void> _joinGroup([String? token]) async {
    final input = TextEditingController(text: token);
    final accepted = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Gruba katıl'),
        content: TextField(
          controller: input,
          decoration: InputDecoration(labelText: 'Davet kodu'),
          maxLength: 48,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, input.text),
            child: Text('Katıl'),
          ),
        ],
      ),
    );
    input.dispose();
    if (accepted == null || !mounted) return;
    try {
      final c = await _scope.workspace.joinInvite(accepted);
      if (mounted) _open(c);
    } catch (e) {
      _scope.workspace.showError(e);
    }
  }

  Future<void> _invite(Conversation c) async {
    try {
      final token = await _scope.workspace.createInvite(c.id);
      if (!mounted) return;
      final link =
          '${widget.dependencies.config.origin.origin}/#/invite/$token';
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Gruba davet et'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bu bağlantı 7 gün geçerlidir. Bağlantıyı verdiğin kişiler gruba katılabilir.',
              ),
              SizedBox(height: 16),
              AccessibleSelectableText(link),
              SizedBox(height: 12),
              Text('Davet kodu'),
              AccessibleSelectableText(token),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Kapat'),
            ),
          ],
        ),
      );
    } catch (e) {
      _scope.workspace.showError(e);
    }
  }

  Future<void> _personProfile(Person person) async {
    if (person.id == widget.dependencies.auth.person?.id) {
      await _profile();
      return;
    }
    final model = _scope.createPersonProfile(person);
    unawaited(model.initialize());
    try {
      await showDialog<void>(
        context: context,
        builder: (_) => PersonProfileDialog(model: model),
      );
    } finally {
      model.dispose();
    }
  }

  Future<void> _searchMessages() async {
    final conversation = _scope.workspace.selected;
    if (conversation == null) return;
    final model = _scope.createMessageSearch(conversation.id);
    try {
      await showDialog<void>(
        context: context,
        builder: (_) => MessageSearchDialog(
          model: model,
          people: {for (final p in conversation.members) p.id: p},
        ),
      );
    } finally {
      model.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _scope.workspace,
      _scope.call,
      widget.dependencies.auth,
    ]),
    builder: (context, _) {
      final me = widget.dependencies.auth.person;
      if (me == null) return SizedBox.shrink();
      final vm = _scope.workspace;
      final width = MediaQuery.sizeOf(context).width;
      final mobile = width < 760;
      final chat =
          widget.path.startsWith('/chat/') || widget.path.startsWith('/group/');
      final people = {
        for (final c in vm.conversations)
          for (final p in c.members) p.id: p,
        me.id: me,
      };
      Widget content;
      if (chat && vm.selected != null) {
        content = ChatView(
          key: ValueKey(vm.selected!.id),
          model: vm,
          calls: _scope.call,
          me: me,
          onBack: () => context.go('/home'),
          onInvite: () => _invite(vm.selected!),
          onSearch: _searchMessages,
          onProfile: _personProfile,
        );
      } else if (widget.path == '/friends') {
        content = _FriendsView(
          model: vm,
          searchFactory: _scope.createPeopleSearch,
          me: me,
          onMessage: (c) => _open(c),
          onProfile: _personProfile,
        );
      } else if (widget.path == '/groups') {
        content = _GroupsView(
          model: vm,
          me: me,
          onCreateGroup: _createGroup,
          onJoinGroup: () => _joinGroup(),
          onOpen: _open,
        );
      } else {
        content = mobile
            ? _conversationList(vm, me)
            : _HomeDashboardView(
                vm: vm,
                me: me,
                onNew: _newConversation,
                onFriends: () => context.go('/friends'),
                onGroups: () => context.go('/groups'),
                onAppearance: _appearance,
                onOpen: _open,
                searchQuery: _filter.text,
              );
      }
      return Scaffold(
        appBar: AppBar(
          titleSpacing: 16,
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipOval(
                child: Image.asset(
                  'assets/branding/qubecord-fox-logo.png',
                  width: 28,
                  height: 28,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      Icon(Icons.flash_on, color: Color(0xffff5500), size: 24),
                ),
              ),
              SizedBox(width: 8),
              Text(
                'QubeCord',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          actions: [
            if (!mobile)
              Container(
                width: 260,
                height: 36,
                margin: EdgeInsets.only(right: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.08),
                  ),
                ),
                child: TextField(
                  controller: _filter,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Ara...',
                    hintStyle: TextStyle(
                      fontSize: 12,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.35),
                    ),
                    prefixIcon: Icon(
                      Icons.search,
                      size: 16,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.4),
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                ),
              ),
            IconButton(
              tooltip: 'Yeni sohbet',
              onPressed: _newConversation,
              icon: Icon(Icons.edit_note_outlined, size: 20),
            ),
            IconButton(
              tooltip: 'Bildirimler',
              onPressed: () {},
              icon: Icon(Icons.notifications_none_outlined, size: 20),
            ),
            IconButton(
              tooltip: 'Ayarlar',
              onPressed: _settings,
              icon: Icon(Icons.settings_outlined, size: 20),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _profile,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Avatar(person: me, size: 30),
                    if (width >= 850) ...[
                      SizedBox(width: 8),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            me.name,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            me.tag,
                            style: TextStyle(
                              fontSize: 10,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurface.withValues(alpha: 0.45),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (vm.loading) LinearProgressIndicator(),
              if (vm.error != null && !chat)
                MaterialBanner(
                  content: Text(vm.error!),
                  actions: [
                    TextButton(
                      onPressed: vm.refresh,
                      child: Text('Yeniden dene'),
                    ),
                  ],
                ),
              Expanded(
                child: Row(
                  children: [
                    if (!mobile)
                      SizedBox(
                        width: widget.dependencies.preferences.value.compact
                            ? 210
                            : 250,
                        child: _sidebar(vm, me),
                      ),
                    Expanded(child: content),
                    if (width >= 1150 &&
                        !chat &&
                        widget.dependencies.preferences.value.showMembers)
                      SizedBox(width: 230, child: _rightSidebar(vm, me)),
                  ],
                ),
              ),
              CallView(model: _scope.call, people: people),
            ],
          ),
        ),
        bottomNavigationBar: mobile && !chat
            ? NavigationBar(
                selectedIndex: widget.path == '/friends'
                    ? 1
                    : widget.path == '/groups'
                    ? 2
                    : 0,
                onDestinationSelected: (i) =>
                    context.go(['/home', '/friends', '/groups'][i]),
                destinations: [
                  NavigationDestination(
                    icon: Icon(Icons.chat_bubble_outline),
                    label: 'Sohbetler',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.people_outline),
                    label: 'Arkadaşlar',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.groups_outlined),
                    label: 'Gruplar',
                  ),
                ],
              )
            : null,
        floatingActionButton: mobile && !chat
            ? FloatingActionButton(
                tooltip: 'Yeni sohbet',
                onPressed: _newConversation,
                child: Icon(Icons.edit_outlined),
              )
            : null,
      );
    },
  );
  Widget _navItem({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: selected
            ? Theme.of(context).colorScheme.secondaryContainer
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected
                      ? Theme.of(context).colorScheme.onSurface
                      : Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.55),
                ),
                SizedBox(width: 12),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    color: selected
                        ? Theme.of(context).colorScheme.onSurface
                        : Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _rightSidebar(WorkspaceViewModel vm, Person me) {
    final onlineCount = vm.online.length;
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: ListView(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        children: [
          Row(
            children: [
              Text(
                'Çevrimiçi',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              Spacer(),
              Text(
                '$onlineCount',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.4),
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          Text(
            'Şu anda çevrimiçi arkadaşın yok.',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.4),
            ),
          ),
          SizedBox(height: 28),
          Text(
            'Son Aktiviteler',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          SizedBox(height: 12),
          Text(
            'Henüz bir aktivite yok.',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebar(WorkspaceViewModel vm, Person me) {
    final isHome = widget.path == '/home';
    final isGroups =
        widget.path == '/groups' || widget.path.startsWith('/group/');

    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          SizedBox(height: 10),
          _navItem(
            icon: Icons.home_outlined,
            label: 'Ana Sayfa',
            selected: widget.path == '/home',
            onTap: () => context.go('/home'),
          ),
          _navItem(
            icon: Icons.people_outline,
            label: 'Arkadaşlar',
            selected: widget.path == '/friends',
            onTap: () => context.go('/friends'),
          ),
          _navItem(
            icon: Icons.groups_outlined,
            label: 'Gruplar',
            selected: widget.path == '/groups',
            onTap: () => context.go('/groups'),
          ),
          if (!isHome) ...[
            SizedBox(height: 12),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      isGroups ? 'KATILDIĞIN GRUPLAR' : 'MESAJLAR',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: isGroups ? 'Yeni grup' : 'Yeni sohbet',
                    onPressed: isGroups ? _createGroup : _newConversation,
                    icon: Icon(Icons.add, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
            Expanded(child: _conversationList(vm, me, groups: isGroups)),
          ] else
            Expanded(child: SizedBox()),
          if (isHome)
            Container(
              margin: EdgeInsets.all(12),
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.08),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.tag,
                        size: 14,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Grup sohbeti',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Arkadaşlarınla tek sohbette buluş.',
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.45),
                    ),
                  ),
                  SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: _createGroup,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(
                          context,
                        ).colorScheme.onSurface,
                        side: BorderSide(
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.15),
                        ),
                        padding: EdgeInsets.symmetric(vertical: 6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'Grup oluştur',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: _appearance,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.palette_outlined,
                      size: 16,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Özelleştir',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _conversationList(
    WorkspaceViewModel vm,
    Person me, {
    bool groups = false,
  }) {
    final items = vm.conversations
        .where(
          (c) =>
              (groups ? c.kind == 'group' : c.kind != 'group') &&
              c.title(me.id).toLowerCase().contains(_filter.text.toLowerCase()),
        )
        .toList();
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            groups ? 'Henüz bir grubun yok.' : 'Henüz bir sohbetin yok.',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.4),
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, i) {
        final c = items[i];
        final isSelected =
            widget.path == '/${c.kind == 'group' ? 'group' : 'chat'}/${c.id}';
        final otherPerson = c.kind == 'direct'
            ? c.members.where((p) => p.id != me.id).firstOrNull
            : null;
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Material(
            color: isSelected
                ? Theme.of(context).colorScheme.secondaryContainer
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _open(c),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    Avatar(
                      person: otherPerson,
                      label: c.title(me.id),
                      size: 32,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.title(me.id),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: isSelected
                                  ? Theme.of(context).colorScheme.onSurface
                                  : Theme.of(context).colorScheme.onSurface
                                        .withValues(alpha: 0.85),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 2),
                          Text(
                            c.kind == 'group'
                                ? '${c.members.length} üye'
                                : 'Mesajlaş',
                            style: TextStyle(
                              fontSize: 11,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurface.withValues(alpha: 0.45),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FriendsView extends StatefulWidget {
  const _FriendsView({
    required this.model,
    required this.searchFactory,
    required this.me,
    required this.onMessage,
    required this.onProfile,
  });
  final WorkspaceViewModel model;
  final Person me;
  final void Function(Conversation) onMessage;
  final void Function(Person) onProfile;
  final PeopleSearchViewModel Function() searchFactory;
  @override
  State<_FriendsView> createState() => _FriendsViewState();
}

class _FriendsViewState extends State<_FriendsView> {
  final _query = TextEditingController();
  late final _search = widget.searchFactory();
  String _selectedTab = 'all';

  @override
  void dispose() {
    _search.dispose();
    _query.dispose();
    super.dispose();
  }

  Widget _tabButton(String key, String label, {int? count}) {
    final active = _selectedTab == key;
    return Material(
      color: active
          ? Theme.of(context).colorScheme.secondaryContainer
          : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() => _selectedTab = key),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            count != null ? '$label ($count)' : label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: active ? FontWeight.bold : FontWeight.w500,
              color: active
                  ? Theme.of(context).colorScheme.onSurface
                  : Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
    final totalPending = pendingIncoming.length + pendingOutgoing.length;

    List<Relationship> activeList;
    if (_selectedTab == 'online') {
      activeList = acceptedRelationships.where((r) {
        final p = r.from.id == widget.me.id ? r.to : r.from;
        return widget.model.online.contains(p.id);
      }).toList();
    } else if (_selectedTab == 'pending') {
      activeList = [...pendingIncoming, ...pendingOutgoing];
    } else {
      activeList = acceptedRelationships;
    }

    return ListenableBuilder(
      listenable: _search,
      builder: (context, _) => SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SOHBETİN DİĞER TARAFI',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.45),
              ),
            ),
            SizedBox(height: 6),
            Row(
              children: [
                Text(
                  'Arkadaşlar',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Spacer(),
                FilledButton.icon(
                  onPressed: () => setState(() => _selectedTab = 'add'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.onSurface,
                    foregroundColor: Theme.of(context).colorScheme.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                  icon: Icon(Icons.add, size: 16),
                  label: Text(
                    'Arkadaş ekle',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _tabButton('all', 'Tümü'),
                _tabButton('online', 'Çevrimiçi'),
                _tabButton('pending', 'Bekleyen', count: totalPending),
                _tabButton('add', 'Arkadaş ekle'),
              ],
            ),
            SizedBox(height: 16),
            Divider(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.08),
              height: 1,
            ),
            SizedBox(height: 16),
            if (_selectedTab == 'add') ...[
              Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.08),
                  ),
                ),
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: TextField(
                  controller: _query,
                  onSubmitted: (_) => _search.search(_query.text),
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Ad#0001 veya kullanıcı ID’si',
                    hintStyle: TextStyle(
                      fontSize: 13,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.35),
                    ),
                    border: InputBorder.none,
                    suffixIcon: IconButton(
                      tooltip: 'Arkadaş ara',
                      onPressed: () => _search.search(_query.text),
                      icon: Icon(
                        Icons.search,
                        size: 20,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ),
              ),
              if (_search.busy)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: LinearProgressIndicator(),
                ),
              if (_search.error != null)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _search.error!,
                    style: TextStyle(color: Colors.redAccent, fontSize: 12),
                  ),
                ),
              SizedBox(height: 12),
              ..._search.results.map(
                (p) => Container(
                  margin: EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.06),
                    ),
                  ),
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: '${p.name} profilini aç',
                        onPressed: () => widget.onProfile(p),
                        icon: Avatar(person: p, size: 36),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.name,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            Text(
                              p.tag,
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton(
                        onPressed: () async {
                          try {
                            await widget.model.requestFriend(p.id);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Arkadaşlık isteği gönderildi.',
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            widget.model.showError(e);
                          }
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.1),
                          foregroundColor: Theme.of(
                            context,
                          ).colorScheme.onSurface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                        ),
                        child: Text('Ekle', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              ),
            ] else if (_selectedTab == 'pending') ...[
              if (activeList.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      'Bekleyen arkadaşlık isteği yok.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                )
              else
                ...activeList.map((r) {
                  final isIncoming = r.to.id == widget.me.id;
                  final p = isIncoming ? r.from : r.to;
                  return Container(
                    margin: EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.06),
                      ),
                    ),
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: '${p.name} profilini aç',
                          onPressed: () => widget.onProfile(p),
                          icon: Avatar(person: p, size: 36),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                ),
                              ),
                              Text(
                                isIncoming
                                    ? 'Gelen arkadaşlık isteği'
                                    : 'İstek gönderildi',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context).colorScheme.onSurface
                                      .withValues(alpha: 0.45),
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
                              backgroundColor: Theme.of(
                                context,
                              ).colorScheme.onSurface,
                              foregroundColor: Theme.of(
                                context,
                              ).colorScheme.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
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
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurface.withValues(alpha: 0.4),
                            ),
                          ),
                      ],
                    ),
                  );
                }),
            ] else ...[
              if (activeList.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      _selectedTab == 'online'
                          ? 'Şu anda çevrimiçi arkadaşın yok.'
                          : 'Henüz bir arkadaşın yok. Yeni arkadaşlar ekleyebilirsin.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                )
              else
                ...activeList.map((r) {
                  final p = r.from.id == widget.me.id ? r.to : r.from;
                  final isOnline = widget.model.online.contains(p.id);
                  return Container(
                    margin: EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.06),
                      ),
                    ),
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: '${p.name} profilini aç',
                          onPressed: () => widget.onProfile(p),
                          icon: Avatar(person: p, size: 36),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: () => widget.onProfile(p),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.name,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurface,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  '${p.tag} · ${isOnline ? 'Çevrimiçi' : 'Çevrimdışı'}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.45),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Mesaj gönder',
                          icon: Icon(Icons.chat_bubble_outline, size: 18),
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.65),
                          onPressed: () async {
                            try {
                              final c = await widget.model.create('direct', [
                                p.id,
                              ]);
                              widget.onMessage(c);
                            } catch (e) {
                              widget.model.showError(e);
                            }
                          },
                        ),
                      ],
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

class _HomeDashboardView extends StatelessWidget {
  const _HomeDashboardView({
    required this.vm,
    required this.me,
    required this.onNew,
    required this.onFriends,
    required this.onGroups,
    required this.onAppearance,
    required this.onOpen,
    required this.searchQuery,
  });

  final WorkspaceViewModel vm;
  final Person me;
  final VoidCallback onNew;
  final VoidCallback onFriends;
  final VoidCallback onGroups;
  final VoidCallback onAppearance;
  final void Function(Conversation) onOpen;
  final String searchQuery;

  @override
  Widget build(BuildContext context) {
    final conversations = vm.conversations
        .where(
          (c) =>
              searchQuery.isEmpty ||
              c.title(me.id).toLowerCase().contains(searchQuery.toLowerCase()),
        )
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeroBanner(context),
          const SizedBox(height: 16),
          _buildQuickActionCards(context),
          const SizedBox(height: 20),
          _buildRecentConversations(context, conversations),
        ],
      ),
    );
  }

  Widget _buildHeroBanner(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 190,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _MountainPainter()),
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Color(0xcc06060c),
                    Color(0x6606060c),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Hoş geldin,\n${me.name}!',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      height: 1.15,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Text(
                      'QubeCord senin dijital evin. Arkadaşlarınla bağlantı kur, sohbet et ve paylaş.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.75),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionCards(BuildContext context) {
    final actions = [
      (
        title: 'Yeni Mesaj',
        desc: 'Biriyle sohbete başla',
        icon: Icons.edit_note_outlined,
        onTap: onNew,
      ),
      (
        title: 'Arkadaşlar',
        desc: 'Kimin çevrimiçi gör',
        icon: Icons.people_outline,
        onTap: onFriends,
      ),
      (
        title: 'Gruplar',
        desc: 'Gruplarına göz at',
        icon: Icons.groups_outlined,
        onTap: onGroups,
      ),
      (
        title: 'Özelleştir',
        desc: 'Görünümünü sana göre ayarla',
        icon: Icons.palette_outlined,
        onTap: onAppearance,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = ((constraints.maxWidth - (12 * 3)) / 4).clamp(
          140.0,
          300.0,
        );
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: actions.map((item) {
            return SizedBox(
              width: cardWidth,
              child: Material(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: item.onTap,
                  child: Container(
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.07),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: 0.07),
                          ),
                          child: Icon(
                            item.icon,
                            size: 20,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        SizedBox(height: 12),
                        Text(
                          item.title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          item.desc,
                          style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: 0.45),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildRecentConversations(
    BuildContext context,
    List<Conversation> conversations,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(
            context,
          ).colorScheme.onSurface.withValues(alpha: 0.07),
        ),
      ),
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Son Konuşmalar',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          SizedBox(height: 12),
          if (conversations.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Henüz bir konuşman yok. Yeni mesaj ile başlayabilirsin.',
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.4),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: NeverScrollableScrollPhysics(),
              itemCount: conversations.length.clamp(0, 8),
              separatorBuilder: (_, _) => SizedBox(height: 4),
              itemBuilder: (context, i) {
                final c = conversations[i];
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onOpen(c),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Avatar(
                            person: c.kind == 'direct'
                                ? c.members
                                      .where((p) => p.id != me.id)
                                      .firstOrNull
                                : null,
                            label: c.title(me.id),
                            size: 40,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.title(me.id),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurface,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Sohbete devam et',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.45),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Sohbeti aç',
                            icon: Icon(
                              Icons.chat_bubble_outline,
                              size: 18,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurface.withValues(alpha: 0.5),
                            ),
                            onPressed: () => onOpen(c),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _MountainPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xff090914), Color(0xff181024), Color(0xff0c0816)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    final starPaint = Paint()..color = Colors.white;
    for (int i = 0; i < 40; i++) {
      final x = ((i * 197) % 800) / 800.0 * w;
      final y = ((i * 61) % 120) / 300.0 * h;
      final r = i % 5 == 0 ? 1.6 : 0.9;
      starPaint.color = Colors.white.withValues(alpha: i % 3 == 0 ? 0.75 : 0.4);
      canvas.drawCircle(Offset(x, y), r, starPaint);
    }

    final backMountain = Path();
    final sx = w / 800.0;
    final sy = h / 300.0;

    backMountain.moveTo(0, 210 * sy);
    backMountain.lineTo(90 * sx, 150 * sy);
    backMountain.lineTo(170 * sx, 200 * sy);
    backMountain.lineTo(270 * sx, 110 * sy);
    backMountain.lineTo(370 * sx, 195 * sy);
    backMountain.lineTo(470 * sx, 140 * sy);
    backMountain.lineTo(580 * sx, 205 * sy);
    backMountain.lineTo(690 * sx, 125 * sy);
    backMountain.lineTo(800 * sx, 190 * sy);
    backMountain.lineTo(w, h);
    backMountain.lineTo(0, h);
    backMountain.close();

    final backPaint = Paint()
      ..color = const Color(0xff221730).withValues(alpha: 0.9);
    canvas.drawPath(backMountain, backPaint);

    final frontMountain = Path();
    frontMountain.moveTo(0, 250 * sy);
    frontMountain.lineTo(110 * sx, 200 * sy);
    frontMountain.lineTo(210 * sx, 245 * sy);
    frontMountain.lineTo(320 * sx, 185 * sy);
    frontMountain.lineTo(430 * sx, 245 * sy);
    frontMountain.lineTo(560 * sx, 190 * sy);
    frontMountain.lineTo(680 * sx, 240 * sy);
    frontMountain.lineTo(800 * sx, 205 * sy);
    frontMountain.lineTo(w, h);
    frontMountain.lineTo(0, h);
    frontMountain.close();

    final frontPaint = Paint()..color = const Color(0xff140c1e);
    canvas.drawPath(frontMountain, frontPaint);

    final lakePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xffffd9a8).withValues(alpha: 0.22),
          const Color(0xff090914).withValues(alpha: 0.7),
        ],
      ).createShader(Rect.fromLTWH(0, 240 * sy, w, 60 * sy));
    canvas.drawRect(Rect.fromLTWH(0, 240 * sy, w, 60 * sy), lakePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GroupsView extends StatelessWidget {
  const _GroupsView({
    required this.model,
    required this.me,
    required this.onCreateGroup,
    required this.onJoinGroup,
    required this.onOpen,
  });

  final WorkspaceViewModel model;
  final Person me;
  final VoidCallback onCreateGroup;
  final VoidCallback onJoinGroup;
  final void Function(Conversation) onOpen;

  @override
  Widget build(BuildContext context) {
    final groups = model.conversations.where((c) => c.kind == 'group').toList();

    return ListView(
      padding: EdgeInsets.all(24),
      children: [
        Text(
          'BİRLİKTE DAHA GÜZEL',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.45),
          ),
        ),
        SizedBox(height: 6),
        Row(
          children: [
            Text(
              'Grupların',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            Spacer(),
            OutlinedButton(
              onPressed: onJoinGroup,
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onSurface,
                side: BorderSide(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.2),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text('Davetle katıl'),
            ),
            SizedBox(width: 10),
            FilledButton.icon(
              onPressed: onCreateGroup,
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.onSurface,
                foregroundColor: Theme.of(context).colorScheme.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: Icon(Icons.add, size: 16),
              label: Text(
                'Grup oluştur',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        SizedBox(height: 20),
        if (groups.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'Henüz bir grubun yok. Yeni bir grup oluşturabilirsin.',
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.45),
                ),
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = ((constraints.maxWidth - 16) / 2).clamp(
                180.0,
                320.0,
              );
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: groups.map((g) {
                  final initial = g.title(me.id).isEmpty
                      ? 'G'
                      : g
                            .title(me.id)
                            .substring(0, g.title(me.id).length.clamp(0, 2))
                            .toUpperCase();
                  return SizedBox(
                    width: cardWidth,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.08),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 70,
                            color: Theme.of(
                              context,
                            ).colorScheme.secondaryContainer,
                            alignment: Alignment.bottomLeft,
                            padding: EdgeInsets.all(12),
                            child: CircleAvatar(
                              radius: 18,
                              backgroundColor: Theme.of(
                                context,
                              ).colorScheme.secondaryContainer,
                              child: Text(
                                initial,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  g.title(me.id),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurface,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                SizedBox(height: 4),
                                Text(
                                  '${g.members.length} üye',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.45),
                                  ),
                                ),
                                SizedBox(height: 12),
                                InkWell(
                                  onTap: () => onOpen(g),
                                  child: Row(
                                    children: [
                                      Text(
                                        'Sohbete katıl',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface
                                              .withValues(alpha: 0.7),
                                        ),
                                      ),
                                      SizedBox(width: 4),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 14,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                            .withValues(alpha: 0.7),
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
