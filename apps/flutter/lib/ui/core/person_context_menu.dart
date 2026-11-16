import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import '../../data/models/person.dart';
import 'theme/berilyon_style.dart';

enum PersonMenuAction { profile, message, call, volume, block, copyId }

/// Keeps person actions consistent across friends, messages and call tiles.
class PersonMenuScope extends InheritedWidget {
  const PersonMenuScope({
    super.key,
    required this.me,
    required this.canCall,
    required this.hasVolume,
    required this.onAction,
    this.developerMode = false,
    required super.child,
  });
  final String me;
  final bool canCall;
  final bool developerMode;
  final bool Function(String) hasVolume;
  final Future<void> Function(Person, PersonMenuAction) onAction;
  static PersonMenuScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PersonMenuScope>();
  @override
  bool updateShouldNotify(PersonMenuScope oldWidget) => true;
}

class PersonContextTarget extends StatefulWidget {
  const PersonContextTarget({
    super.key,
    required this.person,
    required this.child,
    this.scope,
  });
  final Person? person;
  final Widget child;
  final PersonMenuScope? scope;
  @override
  State<PersonContextTarget> createState() => _PersonContextTargetState();
}

class _PersonContextTargetState extends State<PersonContextTarget> {
  static final _targets = <_PersonContextTargetState>{};
  final _hitTarget = GlobalKey();
  ModalRoute<dynamic>? _menuRoute;
  ModalRoute<dynamic>? _hostRoute;
  bool _opening = false;
  bool _listening = false;

  void _stopListening() {
    if (!_listening) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_switchMenu);
    _listening = false;
  }

  @override
  void initState() {
    super.initState();
    _targets.add(this);
  }

  void _switchMenu(PointerEvent event) {
    if (event is! PointerDownEvent ||
        event.buttons != kSecondaryMouseButton ||
        _menuRoute?.isCurrent != true) {
      return;
    }
    final menu = _menuRoute?.subtreeContext?.findRenderObject();
    if (menu is RenderBox &&
        menu.attached &&
        menu.hitTest(
          BoxHitTestResult(),
          position: menu.globalToLocal(event.position),
        )) {
      return;
    }
    // The popup's modal barrier hides the workspace from normal hit testing.
    // Hit-test the original route so clipped/covered rows are never guessed
    // from their bounding rectangles, and nested avatars select one target.
    final root = _hostRoute?.subtreeContext?.findRenderObject();
    _PersonContextTargetState? next;
    if (root is RenderBox && root.attached) {
      final hits = BoxHitTestResult();
      root.hitTest(hits, position: root.globalToLocal(event.position));
      final targets = {
        for (final target in _targets)
          if (target.mounted &&
              target.widget.person != null &&
              ModalRoute.of(target.context) == _hostRoute)
            target._hitTarget.currentContext?.findRenderObject(): target,
      };
      for (final hit in hits.path) {
        next = targets[hit.target];
        if (next != null) break;
      }
    }
    final route = _menuRoute!;
    route.navigator?.removeRoute(route);
    // Remove the old barrier and let its future finish before opening another.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (next?.mounted == true) next!._open(event.position);
    });
  }

  @override
  void dispose() {
    _targets.remove(this);
    _stopListening();
    super.dispose();
  }

  Future<void> _open(Offset position) async {
    final person = widget.person,
        scope = widget.scope ?? PersonMenuScope.maybeOf(context);
    if (_opening || person == null || scope == null) return;
    _opening = true;
    _hostRoute = ModalRoute.of(context);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_switchMenu);
    _listening = true;
    try {
      final overlay =
          Navigator.of(
                context,
                rootNavigator: true,
              ).overlay!.context.findRenderObject()!
              as RenderBox;
      final anchor = overlay.globalToLocal(position);
      final style = BerilyonStyle.of(context);
      final own = person.id == scope.me;
      PopupMenuItem<PersonMenuAction> item(
        PersonMenuAction action,
        IconData icon,
        String label, {
        bool enabled = true,
      }) => PopupMenuItem(
        value: action,
        enabled: enabled,
        child: Row(
          children: [
            Icon(icon, size: 19),
            const SizedBox(width: 12),
            Expanded(child: Text(label)),
          ],
        ),
      );
      final action = await showMenu<PersonMenuAction>(
        context: context,
        useRootNavigator: true,
        position: RelativeRect.fromRect(
          Rect.fromLTWH(anchor.dx, anchor.dy, 0, 0),
          Offset.zero & overlay.size,
        ),
        constraints: const BoxConstraints(minWidth: 240, maxWidth: 280),
        color: style.panelAlt,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: style.text2.withValues(alpha: .2)),
        ),
        items: [
          PopupMenuItem(
            enabled: false,
            child: Builder(
              builder: (menuContext) {
                _menuRoute = ModalRoute.of(menuContext);
                return Text(
                  person.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: style.text2,
                  ),
                );
              },
            ),
          ),
          const PopupMenuDivider(),
          item(PersonMenuAction.profile, Icons.person_outline, 'Profil'),
          if (!own) ...[
            item(
              PersonMenuAction.message,
              Icons.chat_bubble_outline,
              'Mesaj Gönder',
            ),
            item(
              PersonMenuAction.call,
              Icons.call_outlined,
              'Arama Başlat',
              enabled: scope.canCall,
            ),
            if (scope.hasVolume(person.id))
              item(
                PersonMenuAction.volume,
                Icons.volume_up_outlined,
                'Ses Seviyesi',
              ),
            item(
              PersonMenuAction.block,
              Icons.block_outlined,
              'Kişiyi Engelle',
            ),
          ],
          if (scope.developerMode) ...[
            const PopupMenuDivider(),
            item(
              PersonMenuAction.copyId,
              Icons.copy_outlined,
              'Kullanıcı ID’sini Kopyala',
            ),
          ],
        ],
      );
      if (mounted && action != null) await scope.onAction(person, action);
    } finally {
      _stopListening();
      _menuRoute = null;
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.person == null ||
        (widget.scope ?? PersonMenuScope.maybeOf(context)) == null) {
      return widget.child;
    }
    return Listener(
      key: _hitTarget,
      behavior: HitTestBehavior.opaque,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapDown: (details) => _open(details.globalPosition),
        onLongPressStart: (details) => _open(details.globalPosition),
        child: widget.child,
      ),
    );
  }
}
