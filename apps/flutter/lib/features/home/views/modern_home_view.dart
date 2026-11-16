import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../data/models/conversation.dart';
import '../../../data/models/person.dart';
import '../../../data/models/user_presence.dart';
import '../../../data/services/window/window_service.dart';
import '../../../ui/core/avatar.dart';
import '../../../ui/core/group_avatar.dart';
import '../../../ui/core/window_caption.dart';
import '../../calls/view_models/call_view_model.dart';
import '../../chat/view_models/workspace_view_model.dart';
import 'home_cards.dart';
import 'home_navigation_icon.dart';
import 'home_profile_panel.dart';
import 'home_theme.dart';
import '../../../ui/core/theme/berilyon_style.dart';

/// Desktop home uses the available space instead of scaling a fixed scene.
/// Its cards are backed by the existing friends, conversations and call state.
class ModernHomeView extends StatefulWidget {
  const ModernHomeView({
    super.key,
    required this.vm,
    required this.me,
    required this.search,
    required this.onFriends,
    required this.onChats,
    required this.onGroups,
    required this.onInvite,
    required this.onSettings,
    required this.onVoiceSettings,
    required this.onProfile,
    required this.onNewConversation,
    required this.onOpen,
    required this.onPerson,
    required this.onMessage,
    this.call,
    this.content,
    this.detailPanel,
    this.destination = HomeDestination.home,
    this.onHome,
  });
  final WorkspaceViewModel vm;
  final Person me;
  final TextEditingController search;
  final void Function(String tab) onFriends;
  final VoidCallback onChats,
      onGroups,
      onInvite,
      onSettings,
      onVoiceSettings,
      onProfile,
      onNewConversation;
  final void Function(Conversation) onOpen;
  final void Function(Person) onPerson, onMessage;
  final CallViewModel? call;
  final Widget? content, detailPanel;
  final HomeDestination destination;
  final VoidCallback? onHome;

  @override
  State<ModernHomeView> createState() => _ModernHomeViewState();
}

class _ModernHomeViewState extends State<ModernHomeView> {
  final _window = WindowService();
  final _searchFocus = FocusNode();
  final _contentScroll = ScrollController();
  final _chatScroll = ScrollController();
  String get _query => widget.search.text.trim().toLowerCase();
  bool _matches(String text) =>
      _query.isEmpty || text.toLowerCase().contains(_query);

  @override
  void initState() {
    super.initState();
    if (_window.supported) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) pageOwnsCaption.value = true;
      });
    }
  }

  @override
  void dispose() {
    _searchFocus.dispose();
    _contentScroll.dispose();
    _chatScroll.dispose();
    if (_window.supported) {
      scheduleMicrotask(() => pageOwnsCaption.value = false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.vm, widget.search, ?widget.call]),
    builder: (context, _) => CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _searchFocus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
            _searchFocus.requestFocus,
      },
      child: Theme(
        data: berilyonWorkspaceTheme(context),
        child: Builder(
          builder: (themedContext) {
            final style = BerilyonStyle.of(themedContext);
            return Focus(
              autofocus: true,
              child: DefaultTextStyle.merge(
                style: TextStyle(color: style.text, fontSize: 13),
                child: Material(
                  color: style.appBg,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.topLeft,
                        radius: 1.5,
                        colors: [
                          style.panelAlt.withValues(
                            alpha: style.light ? 0.35 : 0.6,
                          ),
                          style.appBg,
                        ],
                        stops: const [0, .75],
                      ),
                    ),
                    child: Column(
                      children: [
                        _topBar(style),
                        Divider(height: 1, color: style.border),
                        if (widget.vm.loading)
                          LinearProgressIndicator(
                            minHeight: 2,
                            color: style.accent,
                          ),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, box) => Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _rail(style),
                                Expanded(
                                  child: widget.content == null
                                      ? _content(style)
                                      : Column(
                                          children: [
                                            Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    16,
                                                    16,
                                                    16,
                                                    0,
                                                  ),
                                              child: Align(
                                                alignment: Alignment.centerLeft,
                                                child: _search(style),
                                              ),
                                            ),
                                            if (widget.vm.error != null)
                                              MaterialBanner(
                                                content: Text(widget.vm.error!),
                                                actions: [
                                                  TextButton(
                                                    onPressed:
                                                        widget.vm.refresh,
                                                    child: const Text(
                                                      'Yeniden dene',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            Expanded(child: widget.content!),
                                          ],
                                        ),
                                ),
                                SizedBox(
                                  width: box.maxWidth >= 1300 ? 320 : 280,
                                  child: widget.detailPanel == null
                                      ? _conversations(style)
                                      : DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: style.panel,
                                            border: Border(
                                              left: BorderSide(
                                                color: style.border,
                                              ),
                                            ),
                                          ),
                                          child: Column(
                                            children: [
                                              Expanded(
                                                child: widget.detailPanel!,
                                              ),
                                              _joinGroupButton(style),
                                              Padding(
                                                padding: const EdgeInsets.all(
                                                  10,
                                                ),
                                                child: _account(style),
                                              ),
                                            ],
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );

  Widget _topBar(BerilyonStyle style) => Container(
    key: const Key('home-titlebar'),
    height: 56,
    color: style.panel,
    padding: const EdgeInsets.only(left: 14),
    child: Row(
      children: [
        Image.asset(
          'assets/branding/berilyon-fox-logo.png',
          width: 34,
          height: 34,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 10),
        Text(
          'Berilyon',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: style.text,
          ),
        ),
        Expanded(
          child: WindowDragArea(
            window: _window,
            child: const SizedBox.expand(),
          ),
        ),
        if (_window.supported)
          WindowControls(
            key: const Key('home-window-controls'),
            window: _window,
            height: 56,
            buttonWidth: 44,
          ),
      ],
    ),
  );

  Widget _search(BerilyonStyle style) => Container(
    constraints: const BoxConstraints(minWidth: 160, maxWidth: 400),
    decoration: BoxDecoration(
      color: style.panelAlt,
      border: Border.all(color: style.border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: TextField(
      key: const Key('home-search'),
      controller: widget.search,
      focusNode: _searchFocus,
      style: TextStyle(fontSize: 15, color: style.text),
      decoration: InputDecoration(
        hintText: 'Kişi, sohbet veya grup ara',
        hintStyle: TextStyle(color: style.text2, fontSize: 14),
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        prefixIcon: Icon(Icons.search_rounded, color: style.text2, size: 20),
        suffixIcon: _query.isEmpty
            ? Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    'Ctrl K',
                    style: TextStyle(fontSize: 12, color: style.text2),
                  ),
                ),
              )
            : IconButton(
                tooltip: 'Aramayı temizle',
                onPressed: widget.search.clear,
                icon: Icon(Icons.close, size: 16, color: style.text2),
              ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
      ),
    ),
  );

  Widget _rail(BerilyonStyle style) => Container(
    width: 72,
    decoration: BoxDecoration(
      color: style.panel,
      border: Border(right: BorderSide(color: style.border)),
    ),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(8, 16, 7, 8),
      child: Column(
        children: [
          _nav(
            style,
            HomeDestination.home,
            'Ana sayfa',
            widget.onHome ??
                () => _contentScroll.animateTo(
                  0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                ),
            selected: widget.destination == HomeDestination.home,
          ),
          _nav(
            style,
            HomeDestination.chats,
            'Sohbetler',
            widget.onChats,
            selected: widget.destination == HomeDestination.chats,
          ),
          _nav(
            style,
            HomeDestination.friends,
            'Arkadaşlar',
            () => widget.onFriends('all'),
            selected: widget.destination == HomeDestination.friends,
          ),
          _nav(
            style,
            HomeDestination.groups,
            'Gruplar',
            widget.onGroups,
            selected: widget.destination == HomeDestination.groups,
          ),
        ],
      ),
    ),
  );

  Widget _nav(
    BerilyonStyle style,
    HomeDestination destination,
    String label,
    VoidCallback onTap, {
    bool selected = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Tooltip(
      message: label,
      preferBelow: false,
      child: Semantics(
        label: label,
        button: true,
        selected: selected,
        child: SizedBox.square(
          dimension: 56,
          child: Material(
            color: selected
                ? style.accent.withValues(alpha: 0.22)
                : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: selected ? style.accent : Colors.transparent,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              hoverColor: style.panelAlt,
              child: Center(
                child: HomeNavigationIcon(destination, selected: selected),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _content(BerilyonStyle style) {
    final people = widget.vm
        .friends(widget.me.id)
        .where((p) => _matches('${p.name} ${p.tag}'))
        .toList();
    final active = widget.vm.conversations
        .where((c) => c.id == widget.call?.active?.conversationId)
        .firstOrNull;
    return Scrollbar(
      controller: _contentScroll,
      child: SingleChildScrollView(
        controller: _contentScroll,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.vm.error != null) ...[
              HomeEmptyState(
                icon: Icons.cloud_off_outlined,
                title: widget.vm.error!,
                message: 'Bağlantını kontrol edip yeniden deneyebilirsin.',
                action: 'Yeniden dene',
                onAction: widget.vm.refresh,
              ),
              const SizedBox(height: 16),
            ],
            HomeWelcomeCard(
              name: widget.me.name,
              onNewConversation: widget.onNewConversation,
              onAddFriend: () => widget.onFriends('add'),
            ),
            const SizedBox(height: 16),
            Align(alignment: Alignment.centerLeft, child: _search(style)),
            if (active != null) ...[
              const SizedBox(height: 14),
              HomePanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(Icons.graphic_eq_rounded, color: style.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Görüşmen devam ediyor',
                        style: TextStyle(color: style.text, fontSize: 14),
                      ),
                    ),
                    TextButton(
                      onPressed: () => widget.onOpen(active),
                      child: const Text('Görüşmeye dön'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            if (people.isEmpty)
              HomeEmptyState(
                icon: Icons.people_outline_rounded,
                title: _query.isEmpty
                    ? 'İlk arkadaşını ekle'
                    : 'Kişi bulunamadı',
                message: _query.isEmpty
                    ? 'Arkadaşların burada profil fotoğraflarıyla görünecek.'
                    : 'Başka bir ad veya etiketle aramayı dene.',
                action: _query.isEmpty ? 'Arkadaş ekle' : 'Aramayı temizle',
                onAction: _query.isEmpty
                    ? () => widget.onFriends('add')
                    : widget.search.clear,
              )
            else
              LayoutBuilder(
                builder: (context, box) {
                  final columns = ((box.maxWidth + 16) / 192).floor().clamp(
                    1,
                    12,
                  );
                  final width = (box.maxWidth - (columns - 1) * 16) / columns;
                  return Wrap(
                    key: const Key('home-people-grid'),
                    spacing: 16,
                    runSpacing: 22,
                    children: [
                      for (final person in people)
                        SizedBox(
                          width: width,
                          child: _personTile(style, person, width),
                        ),
                    ],
                  );
                },
              ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _personTile(BerilyonStyle style, Person person, double width) {
    final avatarSize = (width * .7).clamp(72.0, 128.0);
    return Column(
      key: ValueKey('home-person-${person.id}'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Tooltip(
          message: '${person.name} profilini aç',
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => widget.onPerson(person),
              customBorder: const CircleBorder(),
              child: ClipOval(
                child: Avatar(person: person, size: avatarSize),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Tooltip(
          message: '${person.name} kişisine mesaj gönder',
          child: TextButton(
            onPressed: () => widget.onMessage(person),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              minimumSize: const Size(0, 36),
              foregroundColor: style.text,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (person.verified) ...[
                  Tooltip(
                    message: 'Onaylı hesap',
                    child: SizedBox.square(
                      dimension: 18,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            size: 18,
                            color: style.accent,
                          ),
                          const Icon(
                            Icons.check_rounded,
                            size: 11,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                ],
                Flexible(
                  child: Text(
                    person.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: style.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _personAvatar(BerilyonStyle style, Person person, double size) =>
      Stack(
        clipBehavior: Clip.none,
        children: [
          Avatar(person: person, size: size),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: _presenceColor(widget.vm.presenceFor(person.id)),
                shape: BoxShape.circle,
                border: Border.all(color: style.panel, width: 1.5),
              ),
            ),
          ),
        ],
      );

  Widget _panelHeading(
    BerilyonStyle style,
    String title, {
    required VoidCallback onSearch,
    required VoidCallback onAdd,
    required String addTooltip,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: style.text,
            ),
          ),
        ),
        IconButton(
          tooltip: '$title içinde ara',
          onPressed: onSearch,
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.search_rounded, color: style.text2, size: 18),
        ),
        IconButton(
          tooltip: addTooltip,
          onPressed: onAdd,
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.add_rounded, color: style.accent, size: 21),
        ),
      ],
    ),
  );

  Widget _conversations(BerilyonStyle style) {
    final matches = widget.vm.conversations
        .where(
          (c) => _matches(
            '${c.title(widget.me.id)} ${c.members.map((p) => p.tag).join(' ')}',
          ),
        )
        .toList();
    final direct = matches.where((c) => c.kind == 'direct').toList();
    final groups = matches.where((c) => c.kind == 'group').toList();
    return Container(
      decoration: BoxDecoration(
        color: style.panel,
        border: Border(left: BorderSide(color: style.border)),
      ),
      child: Column(
        children: [
          _panelHeading(
            style,
            'Sohbetlerin',
            onSearch: _searchFocus.requestFocus,
            onAdd: widget.onNewConversation,
            addTooltip: 'Yeni sohbet oluştur',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Divider(height: 1, color: style.border),
          ),
          Expanded(
            flex: 4,
            child: Scrollbar(
              controller: _chatScroll,
              child: ListView(
                controller: _chatScroll,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                children: [
                  if (direct.isEmpty)
                    _sideEmpty(
                      style,
                      _query.isEmpty
                          ? 'Henüz sohbetin yok. Yeni bir sohbet başlat.'
                          : 'Aramanla eşleşen sohbet yok.',
                    ),
                  for (final c in direct) _conversation(style, c),
                ],
              ),
            ),
          ),
          _panelHeading(
            style,
            'Grupların',
            onSearch: _searchFocus.requestFocus,
            onAdd: widget.onGroups,
            addTooltip: 'Grupları aç',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Divider(height: 1, color: style.border),
          ),
          Expanded(
            flex: 3,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              children: [
                if (groups.isEmpty) ...[
                  _sideEmpty(
                    style,
                    _query.isEmpty
                        ? 'Birlikte konuşacak bir yer aç'
                        : 'Aramanla eşleşen grup yok.',
                  ),
                  if (_query.isEmpty)
                    TextButton(
                      onPressed: widget.onGroups,
                      child: const Text('Grupları aç'),
                    ),
                ],
                for (final c in groups) _conversation(style, c),
              ],
            ),
          ),
          _joinGroupButton(style),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: _account(style),
          ),
        ],
      ),
    );
  }

  Widget _joinGroupButton(BerilyonStyle style) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
    child: SizedBox(
      width: double.infinity,
      child: TextButton.icon(
        onPressed: widget.onInvite,
        icon: const Icon(Icons.link_rounded, size: 16),
        label: const Text(
          'Davet koduyla katıl',
          style: TextStyle(fontSize: 12),
        ),
        style: TextButton.styleFrom(
          backgroundColor: style.panelAlt,
          foregroundColor: style.accent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    ),
  );

  Widget _sideEmpty(BerilyonStyle style, String message) => Padding(
    padding: const EdgeInsets.all(12),
    child: Text(
      message,
      style: TextStyle(color: style.text2, fontSize: 12, height: 1.5),
    ),
  );

  Widget _conversation(BerilyonStyle style, Conversation conversation) {
    final person = conversation.members
        .where((p) => p.id != widget.me.id)
        .firstOrNull;
    return Material(
      color: Colors.transparent,
      child: ListTile(
        key: ValueKey('home-conversation-${conversation.id}'),
        dense: true,
        minLeadingWidth: 32,
        horizontalTitleGap: 9,
        contentPadding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        leading: conversation.kind == 'group'
            ? GroupAvatar(group: conversation, size: 32)
            : person == null
            ? Icon(Icons.chat_bubble_outline, color: style.text2)
            : _personAvatar(style, person, 32),
        title: Text(
          conversation.title(widget.me.id),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: style.text,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          conversation.kind == 'group'
              ? '${conversation.members.length} üye'
              : person == null
              ? 'Özel sohbet'
              : widget.vm.presenceFor(person.id).label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: style.text2, fontSize: 11),
        ),
        onTap: () => widget.onOpen(conversation),
      ),
    );
  }

  Widget _statusMenu(BerilyonStyle style) => PopupMenuButton<UserPresence>(
    tooltip: 'Durumunu değiştir',
    enabled: !widget.vm.statusBusy,
    onSelected: widget.vm.setStatus,
    itemBuilder: (_) => [
      for (final status in UserPresence.values.where(
        (s) => s != UserPresence.offline,
      ))
        CheckedPopupMenuItem(
          value: status,
          checked: widget.vm.preferredStatus == status,
          child: Text(status.label),
        ),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.circle,
            size: 7,
            color: _presenceColor(widget.vm.effectiveStatus),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              widget.vm.effectiveStatus.label,
              style: TextStyle(fontSize: 11, color: style.text2),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: style.text2),
        ],
      ),
    ),
  );

  Widget _account(BerilyonStyle style) {
    final call = widget.call;
    final canControl = call?.active != null && call?.phase == 'connected';
    final inCall = call?.active != null;
    return HomeProfilePanel(
      person: widget.me,
      onProfile: widget.onProfile,
      status: _statusMenu(style),
      showControlsAlways: inCall,
      settingsAction: Tooltip(
        message: 'Ayarlar',
        child: IconButton.filled(
          onPressed: widget.onSettings,
          icon: const Icon(Icons.settings_outlined, size: 19),
          style: IconButton.styleFrom(
            backgroundColor: style.panelAlt,
            foregroundColor: style.text,
            fixedSize: const Size(32, 32),
            minimumSize: const Size(32, 32),
            padding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      ),
      controls: [
        _accountButton(
          style,
          'Mikrofon',
          tooltip: canControl
              ? call!.microphone
                    ? 'Mikrofonu kapat'
                    : 'Mikrofonu aç'
              : 'Ses ayarları',
          icon: !canControl || call!.microphone
              ? Icons.mic_none_rounded
              : Icons.mic_off_outlined,
          onTap: canControl ? call!.toggleMicrophone : widget.onVoiceSettings,
        ),
        _accountButton(
          style,
          'Kulaklık',
          tooltip: canControl
              ? call!.deafened
                    ? 'Sesi aç'
                    : 'Sesi kapat'
              : 'Ayarları aç',
          icon: call?.deafened == true
              ? Icons.headset_off_outlined
              : Icons.headphones_outlined,
          onTap: canControl ? call!.toggleDeafened : widget.onVoiceSettings,
        ),
      ],
    );
  }

  Widget _accountButton(
    BerilyonStyle style,
    String label, {
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
    bool accent = false,
  }) => Tooltip(
    message: tooltip,
    child: Material(
      color: accent ? style.accent.withValues(alpha: 0.22) : style.panelAlt,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: accent ? style.accent : style.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 21, color: style.text),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: style.text2),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Color _presenceColor(UserPresence status) => switch (status) {
  UserPresence.online => const Color(0xff35d78e),
  UserPresence.idle => const Color(0xffe3b64e),
  UserPresence.dnd => const Color(0xffee617a),
  UserPresence.invisible || UserPresence.offline => const Color(0xff898296),
};
