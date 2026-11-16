import 'package:flutter/material.dart';
import '../../../data/models/relationship.dart';

class FriendSearchAction extends StatefulWidget {
  const FriendSearchAction({
    super.key,
    required this.relationship,
    required this.me,
    required this.onRequest,
    required this.onAccept,
    required this.onError,
  });
  final Relationship? relationship;
  final String me;
  final Future<void> Function() onRequest, onAccept;
  final void Function(Object) onError;
  @override
  State<FriendSearchAction> createState() => _FriendSearchActionState();
}

class _FriendSearchActionState extends State<FriendSearchAction> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) {
    final relation = widget.relationship;
    final blocked = relation?.state == 'blocked';
    final accepted = relation?.state == 'accepted';
    final outgoing =
        relation?.state == 'pending' && relation?.from.id == widget.me;
    final incoming =
        relation?.state == 'pending' && relation?.to.id == widget.me;
    return FilledButton(
      onPressed: _busy || accepted || outgoing || blocked
          ? null
          : () async {
              setState(() => _busy = true);
              try {
                await (incoming ? widget.onAccept() : widget.onRequest());
              } catch (error) {
                widget.onError(error);
              } finally {
                if (mounted) setState(() => _busy = false);
              }
            },
      child: Text(
        _busy
            ? 'İşleniyor…'
            : blocked
            ? 'Engelli'
            : accepted
            ? 'Arkadaşsınız'
            : outgoing
            ? 'İstek gönderildi'
            : incoming
            ? 'Kabul et'
            : 'Ekle',
      ),
    );
  }
}
