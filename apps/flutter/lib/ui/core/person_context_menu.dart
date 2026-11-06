import 'package:flutter/material.dart';
import '../../data/models/person.dart';
import 'theme/qube_style.dart';

enum PersonMenuAction { profile, message, call, volume, copyId }

/// Keeps person actions consistent across friends, messages and call tiles.
class PersonMenuScope extends InheritedWidget {
  const PersonMenuScope({
    super.key,
    required this.me,
    required this.canCall,
    required this.hasVolume,
    required this.onAction,
    required super.child,
  });
  final String me;
  final bool canCall;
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
  bool _opening = false;
  Future<void> _open(Offset position) async {
    final person = widget.person,
        scope = widget.scope ?? PersonMenuScope.maybeOf(context);
    if (_opening || person == null || scope == null) return;
    _opening = true;
    try {
      final overlay =
          Navigator.of(
                context,
                rootNavigator: true,
              ).overlay!.context.findRenderObject()!
              as RenderBox;
      final anchor = overlay.globalToLocal(position);
      final style = QubeStyle.of(context);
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
            child: Text(
              person.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.bold, color: style.text2),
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
          ],
          const PopupMenuDivider(),
          item(
            PersonMenuAction.copyId,
            Icons.copy_outlined,
            'Kullanıcı ID’sini Kopyala',
          ),
        ],
      );
      if (mounted && action != null) await scope.onAction(person, action);
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.person == null ||
        (widget.scope ?? PersonMenuScope.maybeOf(context)) == null) {
      return widget.child;
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onSecondaryTapDown: (details) => _open(details.globalPosition),
      onLongPressStart: (details) => _open(details.globalPosition),
      child: widget.child,
    );
  }
}
