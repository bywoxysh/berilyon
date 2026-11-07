import '../../../data/models/user_presence.dart';
import 'dart:async';

import 'friend_search_action.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show BrowserContextMenu;
import '../../../ui/core/person_context_menu.dart';
import '../../calls/views/participant_volume_control.dart';
import '../../../core/network/api_problem.dart';

import '../../../ui/core/accessible_selectable_text.dart';
import 'package:go_router/go_router.dart';

import '../../../app/dependencies.dart';
import '../../../data/models/person.dart';
import '../../../data/models/conversation.dart';
import '../../../data/models/relationship.dart';
import '../../../ui/core/avatar.dart';
import '../../calls/views/call_view.dart';
import '../../home/views/modern_home_view.dart';
import '../view_models/workspace_view_model.dart';
import '../view_models/people_search_view_model.dart';
import 'chat_view.dart';
import '../../profile/view_models/profile_view_model.dart';
import '../../profile/views/person_profile_dialog.dart';
import '../../settings/views/settings_dialog.dart';
import 'message_search_dialog.dart';
import '../../groups/view_models/group_settings_view_model.dart';
import '../../groups/views/group_members_panel.dart';
import '../../groups/views/group_settings_dialog.dart';
import '../../../ui/core/bounded_memory_image.dart';
import '../../../ui/core/data_image.dart';
import '../../../ui/core/group_avatar.dart';
import '../../../data/models/app_preferences.dart';
import '../../../ui/core/theme/qube_style.dart';
import '../../groups/views/create_group_dialog.dart';

int _browserMenuOwners = 0;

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
  String _friendsTab = 'all';
  late final WorkspaceScope _scope;
  final _filter = TextEditingController();
  @override
  void initState() {
    super.initState();
    if (kIsWeb && _browserMenuOwners++ == 0) {
      unawaited(BrowserContextMenu.disableContextMenu());
    }
    _scope = widget.dependencies.createWorkspace(
      widget.dependencies.auth.person!,
    );
    _bindTray();
    unawaited(_scope.initialize().then((_) => _route()));
  }

  @override
  void didUpdateWidget(covariant WorkspaceHost old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) unawaited(_route());
  }

  void _bindTray() {
    final tray = widget.dependencies.tray;
    tray.onToggleMute = () => unawaited(_scope.call.toggleMicrophone());
    tray.onToggleDeafen = () => unawaited(_scope.call.toggleDeafened());
    tray.onOpenVoiceSettings = () => _settings(2);
    tray.onCheckUpdates = () {
      _settings(4);
      unawaited(widget.dependencies.updatesRepository.check());
    };
    tray.onOpenThanks = _thanks;
    _scope.calls.addListener(_syncTrayAudio);
  }

  void _syncTrayAudio() {
    final deafened = _scope.call.deafened;
    final muted = !_scope.call.microphone || deafened;
    widget.dependencies.tray.setAudioState(muted: muted, deafened: deafened);
  }

  void _unbindTray() {
    _scope.calls.removeListener(_syncTrayAudio);
    final tray = widget.dependencies.tray;
    tray.onToggleMute = null;
    tray.onToggleDeafen = null;
    tray.onOpenVoiceSettings = null;
    tray.onCheckUpdates = null;
    tray.onOpenThanks = null;
  }

  void _thanks() {
    unawaited(
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xff16171b),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xff27282e)),
          ),
          title: const Row(
            children: [
              Icon(Icons.favorite, color: Color(0xfff43f5e), size: 22),
              SizedBox(width: 8),
              Text(
                'Teşekkürler',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'QubeCord Topluluğu ve Geliştiricileri',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'QubeCord\'u kullandığınız ve geri bildirimlerinizle gelişimine katkıda bulunduğunuz için teşekkür ederiz.\n\nSürüm: ${widget.dependencies.updates.currentVersion}',
                style: const TextStyle(
                  color: Color(0xff949ba4),
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Kapat'),
            ),
          ],
        ),
      ),
    );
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
    if (kIsWeb && --_browserMenuOwners == 0) {
      unawaited(BrowserContextMenu.enableContextMenu());
    }
    _unbindTray();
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
          title: const Text('Yeni sohbet'),
          content: SizedBox(
            width: 400,
            height: 350,
            child: Column(
              children: [
                TextField(
                  controller: query,
                  decoration: const InputDecoration(
                    labelText: 'Arkadaş etiketi veya kullanıcı adı',
                  ),
                  onSubmitted: (_) => search.search(query.text),
                ),
                const SizedBox(height: 12),
                if (search.busy) const LinearProgressIndicator(),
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
              child: const Text('Kapat'),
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
          sounds: widget.dependencies.sounds,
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
        title: const Text('Gruba katıl'),
        content: TextField(
          controller: input,
          decoration: const InputDecoration(labelText: 'Davet kodu'),
          maxLength: 48,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, input.text),
            child: const Text('Katıl'),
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
          title: const Text('Gruba davet et'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Bu bağlantı 7 gün geçerlidir. Bağlantıyı verdiğin kişiler gruba katılabilir.',
              ),
              const SizedBox(height: 16),
              AccessibleSelectableText(link),
              const SizedBox(height: 12),
              const Text('Davet kodu'),
              AccessibleSelectableText(token),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Kapat'),
            ),
          ],
        ),
      );
    } catch (e) {
      _scope.workspace.showError(e);
    }
  }

  Future<void> _groupSettings(Conversation group) async {
    final model = GroupSettingsViewModel(_scope.repository, group);
    try {
      await showDialog<Conversation>(
        context: context,
        builder: (_) => GroupSettingsDialog(model: model),
      );
    } finally {
      model.dispose();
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
        builder: (_) => PersonProfileDialog(
          model: model,
          online: _scope.workspace.online.contains(person.id),
        ),
      );
    } finally {
      model.dispose();
    }
  }

  bool _hasPersonVolume(String id) =>
      _scope.call.active != null &&
      _scope.call.participants.any((p) => p.id == id && !p.local);

  Future<void> _personAction(Person person, PersonMenuAction action) async {
    if (!mounted || widget.dependencies.auth.person?.id != _scope.calls.me) {
      return;
    }
    try {
      switch (action) {
        case PersonMenuAction.profile:
          await _personProfile(person);
        case PersonMenuAction.copyId:
          if (!widget.dependencies.preferences.value.developerMode) return;
          await _scope.repository.copyIdentity(person.id);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Kullanıcı ID’si kopyalandı.')),
            );
          }
        case PersonMenuAction.volume:
          if (!_hasPersonVolume(person.id)) return;
          final callId = _scope.call.active!.id;
          await showDialog<void>(
            context: context,
            builder: (context) => ListenableBuilder(
              listenable: _scope.call,
              builder: (context, _) => AlertDialog(
                title: Text('${person.name} • Ses Seviyesi'),
                content: SizedBox(
                  width: 340,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_scope.call.active?.id == callId &&
                          _hasPersonVolume(person.id))
                        ParticipantVolumeControl(
                          volume: _scope.call.participantVolume(person.id),
                          maximumVolume: _scope.call.maximumParticipantVolume,
                          onChanged: (value) =>
                              _scope.call.setParticipantVolume(
                                person.id,
                                value,
                                expectedCallId: callId,
                              ),
                        )
                      else
                        const Text('Bu kişiyle aynı görüşmede değilsin.'),
                      if (_scope.call.error != null) Text(_scope.call.error!),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Kapat'),
                  ),
                ],
              ),
            ),
          );
        case PersonMenuAction.message:
        case PersonMenuAction.call:
          if (person.id == _scope.calls.me) return;
          if (action == PersonMenuAction.call &&
              (_scope.call.phase != 'idle' ||
                  _scope.call.active != null ||
                  _scope.call.incoming != null)) {
            return;
          }
          final existing = _scope.workspace.conversations
              .where(
                (c) =>
                    c.kind == 'direct' &&
                    c.members.any((p) => p.id == person.id),
              )
              .firstOrNull;
          final conversation =
              existing ?? await _scope.workspace.create('direct', [person.id]);
          if (!mounted ||
              widget.dependencies.auth.person?.id != _scope.calls.me) {
            return;
          }
          if (action == PersonMenuAction.call) {
            await _scope.call.start(conversation);
          }
          if (mounted) _open(conversation);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(readableProblem(error))));
      }
    }
  }

  Future<void> _features() => showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Özellikler'),
      content: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('• Arkadaşlarınla ve gruplarla sohbet'),
          SizedBox(height: 6),
          Text('• Sesli görüşme, kamera ve ekran paylaşımı'),
          SizedBox(height: 6),
          Text('• Profil kartı: banner, fotoğraf ve hakkımda'),
          SizedBox(height: 6),
          Text('• Hareketli GIF profil resimleri'),
          SizedBox(height: 6),
          Text('• Görünüm ve ses ayarlarını kendine göre değiştirme'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tamam'),
        ),
      ],
    ),
  );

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
      widget.dependencies.preferences,
    ]),
    builder: (context, _) {
      final me = widget.dependencies.auth.person;
      if (me == null) return const SizedBox.shrink();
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
        content = Column(
          children: [
            CallView(
              model: _scope.call,
              people: people,
              openConversationId: vm.selected!.id,
              stage: true,
            ),
            Expanded(
              child: ChatView(
                key: ValueKey(vm.selected!.id),
                model: vm,
                calls: _scope.call,
                me: me,
                onBack: () => context.go('/home'),
                onInvite: () => _invite(vm.selected!),
                onSettings:
                    vm.selected!.kind == 'group' &&
                        vm.selected!.ownerId == me.id
                    ? () => _groupSettings(vm.selected!)
                    : null,
                onSearch: _searchMessages,
                onProfile: _personProfile,
              ),
            ),
          ],
        );
      } else if (widget.path == '/friends') {
        content = _FriendsView(
          key: ValueKey('friends-$_friendsTab'),
          initialTab: _friendsTab,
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
      final modernHome =
          widget.dependencies.preferences.value.homeStyle == HomeStyle.modern &&
          widget.path == '/home' &&
          !mobile &&
          width >= 900;
      Widget? modernScaffold;
      if (modernHome) {
        modernScaffold = Scaffold(
          backgroundColor: const Color(0xff1f0c45),
          body: Column(
            children: [
              Expanded(
                child: ModernHomeView(
                  vm: vm,
                  me: me,
                  search: _filter,
                  onFriends: (tab) {
                    setState(() => _friendsTab = tab);
                    context.go('/friends');
                  },
                  onChats: () => vm.conversations.isEmpty
                      ? _newConversation()
                      : _open(vm.conversations.first),
                  onInvite: _joinGroup,
                  onSettings: _settings,
                  onProfile: _profile,
                  onNewConversation: _newConversation,
                  onOpen: _open,
                  onPerson: _personProfile,
                  onFeatures: _features,
                ),
              ),
              CallView(model: _scope.call, people: people),
            ],
          ),
        );
      }
      final scaffold = Scaffold(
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
                  errorBuilder: (_, _, _) => Icon(
                    Icons.flash_on,
                    color: QubeStyle.of(context).accent,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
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
                margin: const EdgeInsets.only(right: 12),
                decoration: BoxDecoration(
                  color: QubeStyle.of(context).panelAlt,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: TextField(
                  controller: _filter,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Ara...',
                    hintStyle: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                    prefixIcon: Icon(
                      Icons.search,
                      size: 16,
                      color: Colors.white.withValues(alpha: 0.4),
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                ),
              ),
            IconButton(
              tooltip: 'Yeni sohbet',
              onPressed: _newConversation,
              icon: const Icon(Icons.edit_note_outlined, size: 20),
            ),
            IconButton(
              tooltip: 'Bildirimler',
              onPressed: () {},
              icon: const Icon(Icons.notifications_none_outlined, size: 20),
            ),
            IconButton(
              tooltip: 'Ayarlar',
              onPressed: _settings,
              icon: const Icon(Icons.settings_outlined, size: 20),
            ),
            PopupMenuButton<UserPresence>(
              tooltip: 'Durumunu değiştir',
              enabled: !vm.statusBusy,
              onSelected: vm.setStatus,
              icon: Icon(
                Icons.circle,
                size: 16,
                color: _presenceColor(vm.effectiveStatus),
              ),
              itemBuilder: (_) => [
                for (final status in UserPresence.values.where(
                  (s) => s != UserPresence.offline,
                ))
                  CheckedPopupMenuItem(
                    value: status,
                    checked: vm.preferredStatus == status,
                    child: Text(status.label),
                  ),
              ],
            ),
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _profile,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Avatar(person: me, size: 30),
                    if (width >= 850) ...[
                      const SizedBox(width: 8),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            me.name,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            me.tag,
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.white.withValues(alpha: 0.45),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (vm.loading) const LinearProgressIndicator(),
              if (vm.error != null && !chat)
                MaterialBanner(
                  content: Text(vm.error!),
                  actions: [
                    TextButton(
                      onPressed: vm.refresh,
                      child: const Text('Yeniden dene'),
                    ),
                  ],
                ),
              Expanded(
                child: Builder(
                  builder: (context) {
                    final style = QubeStyle.of(context);
                    final showMembers = switch (style.memberPanel) {
                      MemberPanelMode.auto => width >= 1150,
                      MemberPanelMode.always => !mobile,
                      MemberPanelMode.hidden => false,
                    };
                    Widget panel(double panelWidth, Widget child) => SizedBox(
                      width: panelWidth,
                      child: DecoratedBox(
                        decoration: style.cardDecoration(),
                        child: ClipRRect(
                          borderRadius: style.borderRadius,
                          child: child,
                        ),
                      ),
                    );
                    final menu = !mobile
                        ? panel(style.menuWidth, _sidebar(vm, me))
                        : null;
                    final group = chat && vm.selected?.kind == 'group'
                        ? vm.selected
                        : null;
                    final members = showMembers
                        ? panel(
                            style.memberWidth,
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    style.panel,
                                    Color.alphaBlend(
                                      style.accent.withValues(alpha: 0.32),
                                      style.panel,
                                    ),
                                  ],
                                ),
                              ),
                              child: group != null
                                  ? GroupMembersPanel(
                                      group: group,
                                      online: vm.online,
                                      me: me,
                                      onInvite: () => _invite(group),
                                      onSettings: group.ownerId == me.id
                                          ? () => _groupSettings(group)
                                          : null,
                                      onProfile: _personProfile,
                                    )
                                  : _rightSidebar(vm, me),
                            ),
                          )
                        : null;
                    final gap = SizedBox(width: style.panelGap);
                    return Padding(
                      padding: EdgeInsets.all(mobile ? 0 : style.panelGap),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (menu != null && !style.menuRight) ...[menu, gap],
                          Expanded(
                            child: mobile
                                ? content
                                : DecoratedBox(
                                    decoration: style.cardDecoration(
                                      color: style.chatBg,
                                    ),
                                    child: ClipRRect(
                                      borderRadius: style.borderRadius,
                                      child: content,
                                    ),
                                  ),
                          ),
                          if (members != null) ...[gap, members],
                          if (menu != null && style.menuRight) ...[gap, menu],
                        ],
                      ),
                    );
                  },
                ),
              ),
              CallView(
                model: _scope.call,
                people: people,
                openConversationId: chat ? vm.selected?.id : null,
              ),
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
                destinations: const [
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
                child: const Icon(Icons.edit_outlined),
              )
            : null,
      );
      return PersonMenuScope(
        me: me.id,
        developerMode: widget.dependencies.preferences.value.developerMode,
        canCall:
            _scope.call.phase == 'idle' &&
            _scope.call.active == null &&
            _scope.call.incoming == null,
        hasVolume: _hasPersonVolume,
        onAction: _personAction,
        child: Listener(
          onPointerDown: (_) => vm.recordActivity(),
          onPointerHover: (_) => vm.recordActivity(),
          onPointerMove: (_) => vm.recordActivity(),
          onPointerSignal: (_) => vm.recordActivity(),
          child: Focus(
            onKeyEvent: (_, _) {
              vm.recordActivity();
              return KeyEventResult.ignored;
            },
            child: modernScaffold ?? scaffold,
          ),
        ),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: selected ? QubeStyle.of(context).panelAlt : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.55),
                ),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    color: selected
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.75),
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
    final friends = vm.friends(me.id);
    final online = friends
        .where((p) => vm.presenceFor(p.id) != UserPresence.offline)
        .length;
    return Material(
      color: QubeStyle.of(context).panel,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(
            'Arkadaşlar • $online çevrimiçi / ${friends.length}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          if (friends.isEmpty)
            const Text(
              'Henüz eklenmiş arkadaşın yok. Arkadaşlar bölümünden istek gönderebilirsin.',
            ),
          for (final person in friends)
            PersonContextTarget(
              person: person,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Avatar(person: person, size: 32),
                title: Text(
                  person.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(vm.presenceFor(person.id).label),
                trailing: Icon(
                  Icons.circle,
                  size: 10,
                  color: _presenceColor(vm.presenceFor(person.id)),
                ),
                onTap: () => _personAction(person, PersonMenuAction.message),
              ),
            ),
        ],
      ),
    );
  }

  Color _presenceColor(UserPresence status) => switch (status) {
    UserPresence.online => Colors.green,
    UserPresence.idle => Colors.amber,
    UserPresence.dnd => Colors.redAccent,
    _ => Colors.grey,
  };

  Widget _sidebar(WorkspaceViewModel vm, Person me) {
    final isHome = widget.path == '/home';
    final isGroups =
        widget.path == '/groups' || widget.path.startsWith('/group/');

    return Material(
      color: QubeStyle.of(context).panel,
      child: Column(
        children: [
          const SizedBox(height: 10),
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
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      isGroups ? 'KATILDIĞIN GRUPLAR' : 'MESAJLAR',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                        color: Colors.white.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: isGroups ? 'Yeni grup' : 'Yeni sohbet',
                    onPressed: isGroups ? _createGroup : _newConversation,
                    icon: const Icon(Icons.add, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
            Expanded(child: _conversationList(vm, me, groups: isGroups)),
          ] else
            const Expanded(child: SizedBox()),
          if (isHome)
            Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: QubeStyle.of(context).panelAlt,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.tag,
                        size: 14,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Grup sohbeti',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Arkadaşlarınla tek sohbette buluş.',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: _createGroup,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.15),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Grup oluştur',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: _appearance,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.palette_outlined,
                      size: 16,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Özelleştir',
                      style: TextStyle(fontSize: 13, color: Colors.white),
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
          padding: const EdgeInsets.all(16),
          child: Text(
            groups ? 'Henüz bir grubun yok.' : 'Henüz bir sohbetin yok.',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.4),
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
        return PersonContextTarget(
          person: otherPerson,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Material(
              color: isSelected
                  ? QubeStyle.of(context).panelAlt
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _open(c),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      c.kind == 'group'
                          ? GroupAvatar(group: c, size: 32)
                          : Avatar(
                              person: otherPerson,
                              label: c.title(me.id),
                              size: 32,
                            ),
                      const SizedBox(width: 10),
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
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.85),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              c.kind == 'group'
                                  ? '${c.members.length} üye'
                                  : 'Mesajlaş',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white.withValues(alpha: 0.45),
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
          ),
        );
      },
    );
  }
}

class _FriendsView extends StatefulWidget {
  const _FriendsView({
    super.key,
    this.initialTab = 'all',
    required this.model,
    required this.searchFactory,
    required this.me,
    required this.onMessage,
    required this.onProfile,
  });
  final String initialTab;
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
  late String _selectedTab = widget.initialTab;

  @override
  void dispose() {
    _search.dispose();
    _query.dispose();
    super.dispose();
  }

  Widget _tabButton(String key, String label, {int? count}) {
    final active = _selectedTab == key;
    return Material(
      color: active ? QubeStyle.of(context).panelAlt : Colors.transparent,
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
              color: active
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.6),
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
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SOHBETİN DİĞER TARAFI',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
                color: Colors.white.withValues(alpha: 0.45),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Text(
                  'Arkadaşlar',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: () => setState(() => _selectedTab = 'add'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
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
            const SizedBox(height: 16),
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
            const SizedBox(height: 16),
            Divider(color: Colors.white.withValues(alpha: 0.08), height: 1),
            const SizedBox(height: 16),
            if (_selectedTab == 'add') ...[
              Container(
                decoration: BoxDecoration(
                  color: QubeStyle.of(context).panelAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                child: TextField(
                  controller: _query,
                  onSubmitted: (_) => _search.search(_query.text),
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Ad#0001 veya kullanıcı ID’si',
                    hintStyle: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                    border: InputBorder.none,
                    suffixIcon: IconButton(
                      tooltip: 'Arkadaş ara',
                      onPressed: () => _search.search(_query.text),
                      icon: const Icon(
                        Icons.search,
                        size: 20,
                        color: Colors.white70,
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
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              ..._search.results.map(
                (p) => PersonContextTarget(
                  person: p,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: QubeStyle.of(context).panelAlt,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.06),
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
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                p.tag,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white.withValues(alpha: 0.45),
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
            ] else if (_selectedTab == 'pending') ...[
              if (activeList.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      'Bekleyen arkadaşlık isteği yok.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.4),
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
                        color: QubeStyle.of(context).panelAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.06),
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
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  isIncoming
                                      ? 'Gelen arkadaşlık isteği'
                                      : 'İstek gönderildi',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.white.withValues(alpha: 0.45),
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
                                backgroundColor: Colors.white,
                                foregroundColor: Colors.black,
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
                                color: Colors.white.withValues(alpha: 0.4),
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
                        color: Colors.white.withValues(alpha: 0.4),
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
                        color: QubeStyle.of(context).panelAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.06),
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
                              onTap: () => widget.onProfile(p),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${p.tag} · ${widget.model.presenceFor(p.id).label}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.white.withValues(
                                        alpha: 0.45,
                                      ),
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
                            color: Colors.white.withValues(alpha: 0.65),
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
                color: QubeStyle.of(context).panelAlt,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: item.onTap,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.07),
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
                            color: Colors.white.withValues(alpha: 0.07),
                          ),
                          child: Icon(item.icon, size: 20, color: Colors.white),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          item.title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.desc,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withValues(alpha: 0.45),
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
        color: QubeStyle.of(context).panelAlt,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Son Konuşmalar',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          if (conversations.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Henüz bir konuşman yok. Yeni mesaj ile başlayabilirsin.',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.4),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: conversations.length.clamp(0, 8),
              separatorBuilder: (_, _) => const SizedBox(height: 4),
              itemBuilder: (context, i) {
                final c = conversations[i];
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onOpen(c),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          c.kind == 'group'
                              ? GroupAvatar(group: c, size: 40)
                              : Avatar(
                                  person: c.members
                                      .where((p) => p.id != me.id)
                                      .firstOrNull,
                                  label: c.title(me.id),
                                  size: 40,
                                ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.title(me.id),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Sohbete devam et',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.white.withValues(alpha: 0.45),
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
                              color: Colors.white.withValues(alpha: 0.5),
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
      padding: const EdgeInsets.all(24),
      children: [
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
              final cardWidth = ((constraints.maxWidth - 16) / 2).clamp(
                180.0,
                320.0,
              );
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: groups.map((g) {
                  return SizedBox(
                    width: cardWidth,
                    child: Container(
                      decoration: BoxDecoration(
                        color: QubeStyle.of(context).panelAlt,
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
                                  color: QubeStyle.of(context).panelAlt,
                                ),
                                if (decodeDataImage(g.banner)
                                    case final banner?)
                                  BoundedMemoryImage(
                                    bytes: banner,
                                    fit: BoxFit.cover,
                                    width: double.infinity,
                                    height: double.infinity,
                                    fallback: const SizedBox.shrink(),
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
                                        'Sohbete katıl',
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
