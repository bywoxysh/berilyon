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
      child: Focus(
        autofocus: true,
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white, fontSize: 13),
          child: Material(
            color: homeBackground,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.topLeft,
                  radius: 1.5,
                  colors: [Color(0xff2c103d), homeBackground],
                  stops: [0, .75],
                ),
              ),
              child: Column(
                children: [
                  _topBar(),
                  const Divider(height: 1, color: homeBorder),
                  if (widget.vm.loading)
                    const LinearProgressIndicator(
                      minHeight: 2,
                      color: homeAccent,
                    ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) => Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _rail(),
                          Expanded(child: _content()),
                          SizedBox(
                            width: box.maxWidth >= 1300 ? 308 : 260,
                            child: _conversations(),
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
      ),
    ),
  );

  Widget _topBar() => Container(
    color: const Color(0xaa120b20),
    padding: const EdgeInsets.only(left: 16),
    child: Row(
      children: [
        Image.asset(
          'assets/branding/qubecord-fox-logo.png',
          width: 32,
          height: 32,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 10),
        const Text(
          'Berliyon',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        Expanded(
          child: WindowDragArea(
            window: _window,
            child: const SizedBox(height: 58),
          ),
        ),
        Flexible(
          flex: 4,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: _search(),
          ),
        ),
        Expanded(
          child: WindowDragArea(
            window: _window,
            child: const SizedBox(height: 58),
          ),
        ),
        Tooltip(
          message: 'Profilini aç',
          child: TextButton(
            onPressed: widget.onProfile,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Avatar(person: widget.me, size: 28),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 100),
                  child: Text(
                    widget.me.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: homeMuted,
                ),
              ],
            ),
          ),
        ),
        if (_window.supported)
          WindowControls(window: _window, height: 58, buttonWidth: 40)
        else
          const SizedBox(width: 12),
      ],
    ),
  );

  Widget _search() => Container(
    constraints: const BoxConstraints(minWidth: 180, maxWidth: 550),
    decoration: BoxDecoration(
      color: const Color(0xff251731),
      border: Border.all(color: const Color(0xff553364)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: TextField(
      key: const Key('home-search'),
      controller: widget.search,
      focusNode: _searchFocus,
      style: const TextStyle(fontSize: 12, color: Colors.white),
      decoration: InputDecoration(
        hintText: 'Kişi veya sohbet ara',
        hintStyle: const TextStyle(color: homeMuted, fontSize: 12),
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: homeMuted,
          size: 20,
        ),
        suffixIcon: _query.isEmpty
            ? const Padding(
                padding: EdgeInsets.only(right: 12),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    'Ctrl K',
                    style: TextStyle(fontSize: 10, color: homeMuted),
                  ),
                ),
              )
            : IconButton(
                tooltip: 'Aramayı temizle',
                onPressed: widget.search.clear,
                icon: const Icon(Icons.close, size: 16, color: homeMuted),
              ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
      ),
    ),
  );

  Widget _rail() => Container(
    width: 96,
    decoration: const BoxDecoration(
      color: Color(0x99100919),
      border: Border(right: BorderSide(color: homeBorder)),
    ),
    child: Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
            child: Column(
              children: [
                _nav(
                  Icons.home_outlined,
                  'Ana sayfa',
                  () => _contentScroll.animateTo(
                    0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                  ),
                  selected: true,
                ),
                _nav(
                  Icons.chat_bubble_outline_rounded,
                  'Sohbetler',
                  widget.onChats,
                ),
                _nav(
                  Icons.people_outline_rounded,
                  'Arkadaşlar',
                  () => widget.onFriends('all'),
                ),
                _nav(Icons.layers_outlined, 'Gruplar', widget.onGroups),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: _nav(Icons.settings_outlined, 'Ayarlar', widget.onSettings),
        ),
      ],
    ),
  );

  Widget _nav(
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool selected = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: selected ? const Color(0xff4b1b73) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? const Color(0xff8c39c9) : Colors.transparent,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 2),
          child: Column(
            children: [
              Icon(
                icon,
                size: 27,
                color: selected ? Colors.white : const Color(0xffd6c7e5),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xffd6c7e5),
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _content() {
    final friends = widget.vm
        .friends(widget.me.id)
        .where(
          (p) =>
              ![
                UserPresence.offline,
                UserPresence.invisible,
              ].contains(widget.vm.presenceFor(p.id)) &&
              _matches('${p.name} ${p.tag}'),
        )
        .toList();
    final groups = widget.vm.conversations
        .where((c) => c.kind == 'group' && _matches(c.title(widget.me.id)))
        .toList();
    final current = widget.vm.conversations
        .where((c) => c.id == widget.call?.active?.conversationId)
        .firstOrNull;
    return Scrollbar(
      controller: _contentScroll,
      child: SingleChildScrollView(
        controller: _contentScroll,
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.vm.error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: HomeEmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: widget.vm.error!,
                  message: 'Bağlantını kontrol edip yeniden deneyebilirsin.',
                  action: 'Yeniden dene',
                  onAction: widget.vm.refresh,
                ),
              ),
            HomeWelcomeCard(
              name: widget.me.name,
              onNewConversation: widget.onNewConversation,
              onAddFriend: () => widget.onFriends('add'),
            ),
            const SizedBox(height: 24),
            HomeSectionTitle(
              'Arkadaşların burada',
              action: 'Tümünü gör',
              onAction: () => widget.onFriends('all'),
            ),
            if (friends.isEmpty)
              HomeEmptyState(
                icon: Icons.people_outline_rounded,
                title: _query.isEmpty
                    ? 'Bir merhaba ile başlar'
                    : 'Arkadaş bulunamadı',
                message: _query.isEmpty
                    ? 'Çevrimiçi arkadaşların burada görünecek. Bir arkadaş ekle ya da sohbetlerine göz at.'
                    : 'Aramanla eşleşen çevrimiçi arkadaşın yok.',
                action: _query.isEmpty ? 'Arkadaş ekle' : 'Aramayı temizle',
                onAction: _query.isEmpty
                    ? () => widget.onFriends('add')
                    : widget.search.clear,
              )
            else
              LayoutBuilder(
                builder: (context, box) {
                  final columns = box.maxWidth >= 720 ? 4 : 2;
                  final width = (box.maxWidth - (columns - 1) * 10) / columns;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final p in friends.take(4))
                        SizedBox(width: width, child: _friend(p)),
                    ],
                  );
                },
              ),
            const SizedBox(height: 24),
            HomeSectionTitle(
              current == null ? 'Birlikte konuşun' : 'Görüşmen devam ediyor',
            ),
            if (current != null) ...[
              _groupCard(current, active: true),
              const SizedBox(height: 12),
            ],
            if (groups.isEmpty && current == null)
              HomeEmptyState(
                icon: Icons.headset_mic_outlined,
                title: 'Sohbeti birlikte büyütün',
                message:
                    'Grup sohbetlerini buradan açabilir, arkadaşlarınla sesli görüşme başlatabilirsin.',
                action: 'Gruplara göz at',
                onAction: widget.onGroups,
              )
            else if (groups.where((c) => c.id != current?.id).isNotEmpty)
              LayoutBuilder(
                builder: (context, box) {
                  final columns = box.maxWidth >= 620 ? 2 : 1;
                  final width = (box.maxWidth - (columns - 1) * 12) / columns;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final c
                          in groups.where((c) => c.id != current?.id).take(2))
                        SizedBox(width: width, child: _groupCard(c)),
                    ],
                  );
                },
              ),
            const SizedBox(height: 24),
            HomeSectionTitle(
              'Grupların',
              action: 'Tüm gruplar',
              onAction: widget.onGroups,
            ),
            if (groups.isEmpty)
              HomePanel(
                onTap: widget.onGroups,
                child: const Row(
                  children: [
                    Icon(Icons.add_circle_outline, color: homeMuted),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Bir grup kur, arkadaşlarını davet et.',
                        style: TextStyle(color: homeMuted, height: 1.6),
                      ),
                    ),
                    Icon(Icons.chevron_right, color: homeMuted),
                  ],
                ),
              )
            else
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  for (final group in groups.take(4)) _groupLink(group),
                ],
              ),
            const SizedBox(height: 24),
            HomePanel(
              onTap: _searchFocus.requestFocus,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
              child: const Row(
                children: [
                  Icon(Icons.search_rounded, color: homeMuted, size: 22),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Kiminle konuşmak istersin?',
                      style: TextStyle(color: homeMuted),
                    ),
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Ctrl K',
                    style: TextStyle(color: homeMuted, fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _friend(Person person) => HomePanel(
    padding: const EdgeInsets.all(12),
    onTap: () => widget.onPerson(person),
    child: Row(
      children: [
        _personAvatar(person, 34),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            person.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        IconButton(
          tooltip: '${person.name} kişisine mesaj gönder',
          visualDensity: VisualDensity.compact,
          onPressed: () => widget.onMessage(person),
          icon: const Icon(
            Icons.chat_bubble_outline_rounded,
            size: 17,
            color: Color(0xffdec0f5),
          ),
        ),
      ],
    ),
  );

  Widget _personAvatar(Person person, double size) {
    final presence = widget.vm.presenceFor(person.id);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Avatar(person: person, size: size),
        Positioned(
          right: -1,
          bottom: -1,
          child: Tooltip(
            message: presence.label,
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: _presenceColor(presence),
                shape: BoxShape.circle,
                border: Border.all(color: homePanel, width: 2),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _groupCard(Conversation group, {bool active = false}) {
    final online = group.members
        .where((p) => widget.vm.online.contains(p.id))
        .length;
    return HomePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GroupAvatar(group: group, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.title(widget.me.id),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      active
                          ? '${widget.call!.participants.length} katılımcı · Sesli görüşme'
                          : '${group.members.length} üye · $online çevrimiçi',
                      style: const TextStyle(color: homeMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 16,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final p in group.members.take(3))
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Avatar(person: p, size: 28),
                    ),
                ],
              ),
              HomeAction(
                label: active ? 'Görüşmeye dön' : 'Sohbeti aç',
                primary: true,
                onPressed: () => widget.onOpen(group),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _groupLink(Conversation group) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 340),
    child: HomePanel(
      onTap: () => widget.onOpen(group),
      padding: const EdgeInsets.all(14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GroupAvatar(group: group, size: 32),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              group.title(widget.me.id),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Icon(Icons.chevron_right, color: homeMuted, size: 18),
        ],
      ),
    ),
  );

  Widget _conversations() {
    final conversations = widget.vm.conversations
        .where(
          (c) => _matches(
            '${c.title(widget.me.id)} ${c.members.map((p) => p.tag).join(' ')}',
          ),
        )
        .toList();
    return Container(
      decoration: const BoxDecoration(
        color: Color(0x99160c23),
        border: Border(left: BorderSide(color: homeBorder)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 10, 12),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Sohbetlerin',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Sohbet ara',
                  onPressed: _searchFocus.requestFocus,
                  icon: const Icon(Icons.search, color: homeMuted, size: 20),
                ),
                IconButton(
                  tooltip: 'Yeni sohbet oluştur',
                  onPressed: widget.onNewConversation,
                  icon: const Icon(
                    Icons.add_rounded,
                    color: Color(0xffe3c2ff),
                    size: 23,
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 18),
            child: Divider(height: 1, color: homeBorder),
          ),
          Expanded(
            child: Scrollbar(
              controller: _chatScroll,
              child: ListView(
                controller: _chatScroll,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 12,
                ),
                children: [
                  if (conversations.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        _query.isEmpty
                            ? 'Henüz sohbetin yok. Yeni bir sohbetle başlayabilirsin.'
                            : 'Aramanla eşleşen sohbet yok.',
                        style: const TextStyle(
                          color: homeMuted,
                          height: 1.6,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  for (final conversation in conversations)
                    _conversation(conversation),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 16),
                    child: Divider(height: 1, color: homeBorder),
                  ),
                  TextButton.icon(
                    onPressed: widget.onInvite,
                    icon: const Icon(Icons.link_rounded, size: 18),
                    label: const Text('Davet koduyla katıl'),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xffd6b0ff),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _account(),
        ],
      ),
    );
  }

  Widget _conversation(Conversation conversation) {
    final person = conversation.members
        .where((p) => p.id != widget.me.id)
        .firstOrNull;
    return Material(
      color: Colors.transparent,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: conversation.kind == 'group'
            ? GroupAvatar(group: conversation, size: 38)
            : person == null
            ? const Icon(Icons.chat_bubble_outline, color: homeMuted)
            : _personAvatar(person, 38),
        title: Text(
          conversation.title(widget.me.id),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            conversation.kind == 'group'
                ? '${conversation.members.length} üyeli grup'
                : person == null
                ? 'Özel sohbet'
                : widget.vm.presenceFor(person.id).label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: homeMuted, fontSize: 11),
          ),
        ),
        onTap: () => widget.onOpen(conversation),
      ),
    );
  }

  Widget _account() {
    final call = widget.call;
    final canControl = call?.active != null && call?.phase == 'connected';
    return Padding(
      padding: const EdgeInsets.all(12),
      child: HomePanel(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                InkWell(
                  onTap: widget.onProfile,
                  child: Avatar(person: widget.me, size: 34),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: widget.onProfile,
                    child: Text(
                      widget.me.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Ayarlar',
                  onPressed: widget.onSettings,
                  icon: const Icon(
                    Icons.settings_outlined,
                    color: homeMuted,
                    size: 19,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: PopupMenuButton<UserPresence>(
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
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Icon(
                            Icons.circle,
                            size: 7,
                            color: _presenceColor(widget.vm.effectiveStatus),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              widget.vm.effectiveStatus.label,
                              style: const TextStyle(
                                fontSize: 10,
                                color: homeMuted,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(
                            Icons.keyboard_arrow_down,
                            size: 14,
                            color: homeMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: canControl
                      ? call!.microphone
                            ? 'Mikrofonu kapat'
                            : 'Mikrofonu aç'
                      : 'Ses ayarları',
                  onPressed: canControl
                      ? call!.toggleMicrophone
                      : widget.onSettings,
                  icon: Icon(
                    call?.microphone == true
                        ? Icons.mic_none
                        : Icons.mic_off_outlined,
                    color: homeMuted,
                    size: 18,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  tooltip: canControl
                      ? call!.deafened
                            ? 'Sesi aç'
                            : 'Sesi kapat'
                      : 'Ayarları aç',
                  onPressed: canControl
                      ? call!.toggleDeafened
                      : widget.onSettings,
                  icon: Icon(
                    call?.deafened == true
                        ? Icons.headset_off_outlined
                        : Icons.headphones_outlined,
                    color: homeMuted,
                    size: 18,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Color _presenceColor(UserPresence status) => switch (status) {
  UserPresence.online => const Color(0xff35d78e),
  UserPresence.idle => const Color(0xffe3b64e),
  UserPresence.dnd => const Color(0xffee617a),
  UserPresence.invisible || UserPresence.offline => const Color(0xff898296),
};
