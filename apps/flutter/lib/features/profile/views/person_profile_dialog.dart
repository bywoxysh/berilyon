import 'package:flutter/material.dart';

import '../../../ui/core/accessible_selectable_text.dart';
import '../view_models/person_profile_view_model.dart';
import 'profile_card.dart';

const _months = [
  'Oca',
  'Şub',
  'Mar',
  'Nis',
  'May',
  'Haz',
  'Tem',
  'Ağu',
  'Eyl',
  'Eki',
  'Kas',
  'Ara',
];

String _date(DateTime d) {
  final local = d.toLocal();
  return '${local.day} ${_months[local.month - 1]} ${local.year}';
}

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
        label: 'Kullanıcı ID',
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
                          value: _date(joined),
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
              ],
            ),
          ),
        ),
      );
    },
  );
}
