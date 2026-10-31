import 'package:flutter/material.dart';

import '../../../ui/core/accessible_selectable_text.dart';
import '../../../ui/core/theme/qube_style.dart';
import '../view_models/person_profile_view_model.dart';
import 'user_banner_header.dart';

class PersonProfileDialog extends StatelessWidget {
  const PersonProfileDialog({super.key, required this.model});
  final PersonProfileViewModel model;

  @override
  Widget build(BuildContext context) {
    final style = QubeStyle.of(context);
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final person = model.person;
        return Dialog(
          backgroundColor: style.panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  UserBannerHeader(
                    person: person,
                    bannerHeight: 130,
                    avatarSize: 84,
                    topTrailing: IconButton(
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white70,
                        size: 20,
                      ),
                      onPressed: () => Navigator.pop(context),
                      tooltip: 'Kapat',
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: style.panelAlt,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: style.accent.withValues(alpha: 0.15),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Hakkında',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: style.text2,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              AccessibleSelectableText(
                                person.bio.isEmpty
                                    ? 'Henüz bir açıklama eklenmemiş.'
                                    : person.bio,
                                style: TextStyle(
                                  color: style.text,
                                  fontSize: 14,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: style.panelAlt,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Kullanıcı Kimliği',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: style.text2,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    AccessibleSelectableText(
                                      person.id,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: style.text,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.copy, size: 16),
                                color: style.text2,
                                tooltip: 'ID’yi kopyala',
                                onPressed: model.copyId,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: style.text,
                                  side: BorderSide(
                                    color: style.accent.withValues(alpha: 0.4),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                                onPressed: model.copyTag,
                                icon: const Icon(Icons.tag, size: 16),
                                label: const Text('Etiketi Kopyala'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: style.accent,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Tamam'),
                              ),
                            ),
                          ],
                        ),
                        if (model.busy) ...[
                          const SizedBox(height: 12),
                          const LinearProgressIndicator(),
                        ],
                        if (model.error != null) ...[
                          const SizedBox(height: 8),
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
                          const SizedBox(height: 8),
                          Text(
                            model.notice!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: style.accent,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ],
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
}
