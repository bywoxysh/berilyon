import 'dart:math';
import 'package:flutter/material.dart';

import '../view_models/create_group_view_model.dart';
import '../../../data/models/conversation.dart';
import '../../../ui/core/avatar.dart';

class CreateGroupDialog extends StatefulWidget {
  const CreateGroupDialog({super.key, required this.model});
  final CreateGroupViewModel model;
  @override
  State<CreateGroupDialog> createState() => _CreateGroupDialogState();
}

class _CreateGroupDialogState extends State<CreateGroupDialog> {
  final _name = TextEditingController();
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) => AlertDialog(
      title: const Text('Grup oluştur'),
      scrollable: true,
      content: SizedBox(
        width: 400,
        height: min(
          360,
          max(
            180,
            MediaQuery.sizeOf(context).height -
                MediaQuery.viewInsetsOf(context).bottom -
                220,
          ),
        ),
        child: Column(
          children: [
            TextField(
              controller: _name,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Grup adı'),
            ),
            const SizedBox(height: 12),
            const Text('Arkadaşlarını seç veya daha sonra davet et.'),
            Expanded(
              child: ListView(
                children: widget.model.friends
                    .map(
                      (p) => CheckboxListTile(
                        secondary: Avatar(person: p),
                        title: Text(p.name),
                        subtitle: Text(p.tag),
                        value: widget.model.selected.contains(p.id),
                        onChanged: widget.model.busy
                            ? null
                            : (_) => widget.model.toggle(p.id),
                      ),
                    )
                    .toList(),
              ),
            ),
            if (widget.model.busy) const LinearProgressIndicator(),
            if (widget.model.error != null) Text(widget.model.error!),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: widget.model.busy ? null : () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: widget.model.busy
              ? null
              : () async {
                  final c = await widget.model.create(_name.text);
                  if (context.mounted && c != null) {
                    Navigator.pop<Conversation>(context, c);
                  }
                },
          child: const Text('Oluştur'),
        ),
      ],
    ),
  );
}
