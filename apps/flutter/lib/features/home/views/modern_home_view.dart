import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/models/conversation.dart';
import '../../../data/models/person.dart';
import '../../../data/services/window/window_service.dart';
import '../../../ui/core/avatar.dart';
import '../../../ui/core/window_caption.dart';
import '../../chat/view_models/workspace_view_model.dart';
import 'home_cards.dart';

// Tasarım 1600x900'lük bir sahne olarak çizilir; pencereye göre ölçeklenir.
const _stageW = 1600.0, _stageH = 900.0;
const _violet = Color(0xff8f5af7);
const _bar = Color(0xff110e24);
const _card = Color(0xff2b2933);

/// Yeni ana sayfa (tasarım): sol simge çubuğu, üst çubuk (arama, arkadaş
/// sekmeleri, kullanıcı), ortada hoş geldin kartı, sağda görsel ve iki bilgi
/// kartı, altta mesaj çubuğu.
class ModernHomeView extends StatefulWidget {
  const ModernHomeView({
    super.key,
    required this.vm,
    required this.me,
    required this.search,
    required this.onFriends,
    required this.onChats,
    required this.onInvite,
    required this.onSettings,
    required this.onProfile,
    required this.onNewConversation,
    required this.onOpen,
    required this.onPerson,
    required this.onFeatures,
  });

  final WorkspaceViewModel vm;
  final Person me;
  final TextEditingController search;

  /// 'all' | 'online' | 'pending' sekmesiyle arkadaşlar sayfasını açar.
  final void Function(String tab) onFriends;
  final VoidCallback onChats,
      onInvite,
      onSettings,
      onProfile,
      onNewConversation,
      onFeatures;
  final void Function(Conversation) onOpen;
  final void Function(Person) onPerson;

  @override
  State<ModernHomeView> createState() => _ModernHomeViewState();
}

class _ModernHomeViewState extends State<ModernHomeView> {
  final WindowService _window = WindowService();

  @override
  void initState() {
    super.initState();
    if (_window.supported) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => pageOwnsCaption.value = true,
      );
    }
  }

  @override
  void dispose() {
    if (_window.supported) {
      scheduleMicrotask(() => pageOwnsCaption.value = false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.vm, widget.search]),
    builder: (context, _) => _scaled(context),
  );

  Widget _scaled(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = (box.maxWidth / _stageW) < (box.maxHeight / _stageH)
          ? box.maxWidth / _stageW
          : box.maxHeight / _stageH;
      final s = scale.clamp(0.45, 1.6).toDouble();
      final w = box.maxWidth / s, h = box.maxHeight / s;
      return ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: w,
          maxWidth: w,
          minHeight: h,
          maxHeight: h,
          child: Transform.scale(
            scale: s,
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: w,
              height: h,
              child: _Stage(view: widget, window: _window, w: w, h: h),
            ),
          ),
        ),
      );
    },
  );
}

class _Stage extends StatelessWidget {
  const _Stage({
    required this.view,
    required this.window,
    required this.w,
    required this.h,
  });

  final ModernHomeView view;
  final WindowService window;
  final double w, h;

  @override
  Widget build(BuildContext context) {
    final dx = w - _stageW; // fazla genişlik
    final dy = h - _stageH; // fazla yükseklik
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/branding/home-bg.jpg',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                const ColoredBox(color: Color(0xff3b1470)),
          ),
        ),
        // Sol simge çubuğu
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 54,
          child: _Rail(view: view),
        ),
        // Üst çubuk
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 42,
          child: _TopBar(view: view, window: window, dx: dx),
        ),
        // Hoş geldin kartı
        Positioned(
          left: 322 + dx * 0.42,
          top: 56,
          width: 831,
          height: 330,
          child: _Welcome(view: view),
        ),
        // Sağ sütun
        Positioned(
          left: 1198 + dx,
          top: 65,
          width: 367,
          height: 285,
          child: const HomeFeatureImage(),
        ),
        Positioned(
          left: 1199 + dx,
          top: 386,
          width: 372,
          height: 128,
          child: HomeSideCard(
            edge: const [Color(0xff9be3f9), Color(0xff5ab6e8)],
            title: 'Çevrimiçi arkadaşlar',
            child: _OnlineList(view: view),
          ),
        ),
        Positioned(
          left: 1199 + dx,
          top: 531,
          width: 372,
          height: 128,
          child: HomeSideCard(
            edge: const [Color(0xfff2b8ee), Color(0xffc986d8)],
            title: 'Son sohbetler',
            child: _RecentList(view: view),
          ),
        ),
        // Alt mesaj çubuğu
        Positioned(
          left: 322 + dx * 0.42,
          top: 778 + dy,
          width: 831,
          height: 110,
          child: HomeMessageBar(onTap: view.onNewConversation),
        ),
      ],
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.view});

  final ModernHomeView view;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(color: _bar),
    child: Stack(
      children: [
        _railIcon(98, Icons.home_rounded, 'Ana sayfa', null, selected: true),
        _railIcon(
          155,
          Icons.person_rounded,
          'Arkadaşlar',
          () => view.onFriends('all'),
        ),
        _railIcon(211, Icons.chat_bubble_rounded, 'Sohbetler', view.onChats),
        _railIcon(
          269,
          Icons.mail_rounded,
          'Davet koduyla katıl',
          view.onInvite,
        ),
        _railIcon(
          329,
          Icons.notifications_rounded,
          'Bildirimler (yakında)',
          null,
        ),
        _railIcon(392, Icons.shopping_cart_rounded, 'Mağaza (yakında)', null),
        _railIcon(453, Icons.storefront_rounded, 'Market (yakında)', null),
        Positioned(
          left: 0,
          right: 0,
          bottom: 14,
          child: Center(
            child: IconButton(
              tooltip: 'Ayarlar',
              onPressed: view.onSettings,
              icon: Icon(
                Icons.settings_outlined,
                size: 22,
                color: Colors.white.withValues(alpha: 0.55),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _railIcon(
    double centerY,
    IconData icon,
    String tooltip,
    VoidCallback? onTap, {
    bool selected = false,
  }) {
    final enabled = onTap != null || selected;
    return Positioned(
      left: 0,
      right: 0,
      top: centerY - 24,
      height: 48,
      child: Tooltip(
        message: tooltip,
        child: InkResponse(
          onTap: onTap,
          radius: 26,
          child: Center(
            child: Icon(
              icon,
              size: 31,
              color: selected
                  ? _violet
                  : Colors.white.withValues(alpha: enabled ? 0.96 : 0.4),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.view, required this.window, required this.dx});

  final ModernHomeView view;
  final WindowService window;
  final double dx;

  int get _pending => view.vm.relationships
      .where((r) => r.state == 'pending' && r.to.id == view.me.id)
      .length;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(color: _bar),
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        // Boş yerlerden tutup sürükleyince pencere taşınır
        if (window.supported)
          Positioned.fill(
            child: WindowDragArea(
              window: window,
              child: const SizedBox.expand(),
            ),
          ),
        // Logo (sol üst köşe, simge çubuğunun üstünde)
        Positioned(
          left: 9,
          top: 3,
          width: 38,
          height: 38,
          child: ClipOval(
            child: Image.asset(
              'assets/branding/qubecord-fox-logo.png',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const ColoredBox(color: _violet),
            ),
          ),
        ),
        // Arama
        Positioned(
          left: 72,
          top: 7,
          width: 363,
          height: 28,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xff1d1938),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const SizedBox(width: 10),
                const Icon(Icons.search_rounded, size: 18, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: view.search,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    cursorColor: Colors.white,
                    decoration: const InputDecoration(
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
                      hintText: 'Sohbetlerde ara',
                      hintStyle: TextStyle(color: Colors.white38, fontSize: 13),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Arkadaş sekmeleri
        Positioned(
          left: 548 + dx * 0.42,
          top: 0,
          height: 42,
          child: Row(
            children: [
              _tab(
                Icons.people_alt_rounded,
                'Arkadaşlar',
                () => view.onFriends('all'),
                bright: true,
              ),
              const SizedBox(width: 22),
              _tab(
                null,
                'Çevrim içi',
                () => view.onFriends('online'),
                bright: true,
              ),
              const SizedBox(width: 22),
              _tab(null, 'Tümü', () => view.onFriends('all')),
              const SizedBox(width: 22),
              _tab(
                null,
                'Bekleyen',
                () => view.onFriends('pending'),
                badge: _pending,
              ),
              const SizedBox(width: 20),
              _addFriend(),
            ],
          ),
        ),
        // Market (yakında)
        Positioned(
          left: 1080 + dx,
          top: 0,
          height: 42,
          child: Tooltip(
            message: 'Market (yakında)',
            child: Opacity(
              opacity: 0.55,
              child: Row(
                children: const [
                  Icon(Icons.storefront_rounded, size: 24, color: Colors.white),
                  SizedBox(width: 6),
                  Text(
                    'MARKET',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Kullanıcı
        Positioned(
          left: 1226 + dx,
          top: 0,
          height: 42,
          child: InkWell(
            borderRadius: BorderRadius.circular(21),
            onTap: view.onProfile,
            child: Row(
              children: [
                Avatar(person: view.me, size: 32),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 90),
                  child: Text(
                    view.me.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Marka yazısı
        Positioned(
          left: 1378 + dx,
          top: 0,
          height: 42,
          child: const Center(
            child: Text(
              'berilyon',
              style: TextStyle(
                color: Color(0xffb69cff),
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ),
        // Küçült / büyüt / kapat
        if (window.supported)
          Positioned(
            right: 0,
            top: 0,
            height: 42,
            child: WindowControls(window: window, height: 42, buttonWidth: 36),
          ),
      ],
    ),
  );

  Widget _tab(
    IconData? icon,
    String label,
    VoidCallback onTap, {
    bool bright = false,
    int badge = 0,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: Colors.white70),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: bright ? 0.96 : 0.6),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (badge > 0) ...[
            const SizedBox(width: 6),
            Container(
              width: 16,
              height: 16,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Color(0xffe0314b),
                shape: BoxShape.circle,
              ),
              child: Text(
                '$badge',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _addFriend() => Material(
    color: const Color(0xff8a46e6),
    borderRadius: BorderRadius.circular(7),
    child: InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: () => view.onFriends('all'),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Text(
          'Arkadaş Ekle',
          style: TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ),
  );
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.view});

  final ModernHomeView view;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(64),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.35),
          blurRadius: 30,
          offset: const Offset(0, 12),
        ),
      ],
    ),
    child: Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 36,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text(
                'HOŞGELDİN',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 46,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(width: 26),
              Flexible(
                child: Text(
                  view.me.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xff7040dc),
                    fontSize: 50,
                    fontWeight: FontWeight.w800,
                    fontStyle: FontStyle.italic,
                    letterSpacing: -0.5,
                    shadows: [Shadow(color: Color(0x667040dc), blurRadius: 14)],
                  ),
                ),
              ),
            ],
          ),
        ),
        const Positioned(
          left: 0,
          right: 0,
          top: 106,
          height: 118,
          child: HomeHands(),
        ),
        Positioned(
          left: 235,
          top: 257,
          width: 182,
          height: 46,
          child: HomePillButton(label: 'ANA SAYFA', filled: true, onTap: () {}),
        ),
        Positioned(
          left: 460,
          top: 257,
          width: 182,
          height: 46,
          child: HomePillButton(
            label: 'ÖZELLİKLER',
            filled: false,
            onTap: view.onFeatures,
          ),
        ),
      ],
    ),
  );
}

class _OnlineList extends StatelessWidget {
  const _OnlineList({required this.view});

  final ModernHomeView view;

  @override
  Widget build(BuildContext context) {
    final friends = <Person>[
      for (final r in view.vm.relationships)
        if (r.state == 'accepted')
          if (view.vm.online.contains(
            r.from.id == view.me.id ? r.to.id : r.from.id,
          ))
            r.from.id == view.me.id ? r.to : r.from,
    ];
    if (friends.isEmpty) {
      return const HomeEmptyNote('Şu an çevrimiçi arkadaşın yok.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final p in friends.take(3))
          InkWell(
            onTap: () => view.onPerson(p),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Avatar(person: p, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ),
                  const Icon(Icons.circle, size: 9, color: Color(0xff22c55e)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _RecentList extends StatelessWidget {
  const _RecentList({required this.view});

  final ModernHomeView view;

  @override
  Widget build(BuildContext context) {
    final q = view.search.text.trim().toLowerCase();
    final list = view.vm.conversations
        .where(
          (c) => q.isEmpty || c.title(view.me.id).toLowerCase().contains(q),
        )
        .take(3)
        .toList();
    if (list.isEmpty) {
      return HomeEmptyNote(
        q.isEmpty ? 'Henüz sohbet yok.' : 'Sonuç bulunamadı.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final c in list)
          InkWell(
            onTap: () => view.onOpen(c),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    c.kind == 'group'
                        ? Icons.groups_rounded
                        : Icons.chat_bubble_outline_rounded,
                    size: 16,
                    color: Colors.white70,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      c.title(view.me.id),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
