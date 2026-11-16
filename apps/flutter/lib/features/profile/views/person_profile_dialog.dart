import 'package:flutter/material.dart';

import '../../../ui/core/accessible_selectable_text.dart';
import '../view_models/person_profile_view_model.dart';
import 'profile_card.dart';

/// Başka bir kişinin profil kartı.
class PersonProfileDialog extends StatelessWidget {
  const PersonProfileDialog({
    super.key,
    required this.model,
    this.online = false,
  });
  final PersonProfileViewModel model;
  final bool online;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) {
      final person = model.person;
      final joined = person.joinedAt;
      final idTile = ProfileStatTile(
        icon: Icons.tag,
        label: 'Kullanıcı etiketi',
        value: person.tag,
        onTap: model.copyTag,
        tapTooltip: 'Etiketi kopyala',
      );
      return Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            clipBehavior: Clip.none,
            child: ProfileCard(
              person: person,
              online: online,
              onClose: () => Navigator.pop(context),
              children: [
                ProfileInfoPanel(
                  title: 'Hakkımda',
                  icon: Icons.info_outline,
                  child: AccessibleSelectableText(
                    person.bio.isEmpty
                        ? 'Henüz bir açıklama eklenmemiş.'
                        : person.bio,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (joined == null)
                  idTile
                else
                  Row(
                    children: [
                      Expanded(
                        child: ProfileStatTile(
                          icon: Icons.calendar_today_outlined,
                          label: 'Katılım Tarihi',
                          value: formatProfileDate(joined),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: idTile),
                    ],
                  ),
                if (model.busy) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(),
                ],
                if (model.error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    model.error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 13,
                    ),
                  ),
                ],
                if (model.notice != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    model.notice!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xffc4b5fd),
                      fontSize: 13,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Center(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xffef4444),
                      side: BorderSide(
                        color: const Color(0xffef4444).withValues(alpha: 0.5),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                    ),
                    onPressed: model.busy
                        ? null
                        : () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (dialogContext) => AlertDialog(
                                title: const Text('Kullanıcıyı Engelle'),
                                content: Text(
                                  '${person.name} adlı kullanıcıyı engellemek istediğinize emin misiniz?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(dialogContext).pop(false),
                                    child: const Text('İptal'),
                                  ),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xffef4444),
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () =>
                                        Navigator.of(dialogContext).pop(true),
                                    child: const Text('Engelle'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed == true && context.mounted) {
                              await model.block();
                              if (context.mounted && model.error == null) {
                                Navigator.pop(context);
                              }
                            }
                          },
                    icon: const Icon(Icons.block_outlined, size: 16),
                    label: const Text('Kişiyi Engelle'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
