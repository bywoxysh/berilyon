import 'package:flutter/material.dart';

import '../../../data/models/app_preferences.dart';
import '../../settings/view_models/preferences_view_model.dart';

class AppearanceDialog extends StatelessWidget {
  const AppearanceDialog({super.key, required this.model});
  final PreferencesViewModel model;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) => AlertDialog(
      title: const Text('Özelleştir'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Tema'),
              RadioGroup<AppThemePreference>(
                groupValue: model.value.theme,
                onChanged: (value) {
                  if (value != null) model.setTheme(value);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final theme in AppThemePreference.values)
                      RadioListTile<AppThemePreference>(
                        value: theme,
                        title: Text(switch (theme) {
                          AppThemePreference.system => 'Sistem',
                          AppThemePreference.light => 'Açık',
                          AppThemePreference.dark => 'Koyu',
                        }),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Bu cihazdaki görünüm tercihin yeniden açılışta korunur.',
              ),
              if (model.error != null)
                Text(
                  model.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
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
    ),
  );
}
