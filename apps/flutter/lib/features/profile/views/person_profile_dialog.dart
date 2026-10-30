import 'package:flutter/material.dart';

import '../../../ui/core/accessible_selectable_text.dart';

import '../../../ui/core/avatar.dart';
import '../view_models/person_profile_view_model.dart';

class PersonProfileDialog extends StatelessWidget {
  const PersonProfileDialog({super.key, required this.model});
  final PersonProfileViewModel model;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) {
      final person = model.person;
      return AlertDialog(
        title: const Text('Kullanıcı profili'),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: Avatar(person: person, size: 88)),
                const SizedBox(height: 16),
                Text(
                  person.name,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                AccessibleSelectableText(
                  person.tag,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                const Text(
                  'Hakkında',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                AccessibleSelectableText(
                  person.bio.isEmpty
                      ? 'Henüz bir açıklama eklenmemiş.'
                      : person.bio,
                ),
                const SizedBox(height: 20),
                const Text(
                  'Kullanıcı ID’si',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                AccessibleSelectableText(person.id),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: model.copyTag,
                      icon: const Icon(Icons.copy_outlined),
                      label: const Text('Etiketi kopyala'),
                    ),
                    TextButton(
                      onPressed: model.copyId,
                      child: const Text('ID’yi kopyala'),
                    ),
                  ],
                ),
                if (model.busy) const LinearProgressIndicator(),
                if (model.error != null)
                  Text(
                    model.error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (model.notice != null) Text(model.notice!),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat'),
          ),
        ],
      );
    },
  );
}
