import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../data/models/app_preferences.dart';
import '../../../ui/core/theme/app_theme.dart';
import '../../settings/view_models/preferences_view_model.dart';

class AppearanceSettings extends StatelessWidget {
  const AppearanceSettings({super.key, required this.model});
  final PreferencesViewModel model;

  Future<void> _edit(
    BuildContext context, {
    required String title,
    required String initial,
    required Future<void> Function(String) save,
  }) async {
    final controller = TextEditingController(text: initial);
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 420,
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 8,
              decoration: InputDecoration(errorText: error),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  await save(controller.text);
                  if (ctx.mounted) Navigator.pop(ctx);
                } catch (_) {
                  if (ctx.mounted) {
                    update(() => error = 'Geçerli bir değer gir.');
                  }
                }
              },
              child: const Text('Uygula'),
            ),
          ],
        ),
      ),
    );
    // Dialog closing animations may still reference the controller.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    controller.dispose();
  }

  Future<void> _color(BuildContext context, {bool background = false}) => _edit(
    context,
    title: background ? 'Panel rengi (#RRGGBB)' : 'Vurgu rengi (#RRGGBB)',
    initial:
        '#${(background ? Theme.of(context).colorScheme.surface : Theme.of(context).colorScheme.primary).toARGB32().toRadixString(16).substring(2)}',
    save: (text) async {
      final hex = text.trim().replaceFirst('#', '');
      if (!RegExp(r'^[a-fA-F0-9]{6}$').hasMatch(hex)) {
        throw const FormatException();
      }
      await model.setColor(
        int.parse('ff$hex', radix: 16),
        background: background,
      );
    },
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) {
      final value = model.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Görünüm bu cihazda saklanır. Değişiklikler web ve masaüstünde aynı Flutter ekranlarına uygulanır.',
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final palette in AppPalette.values)
                ChoiceChip(
                  label: Text(paletteLabels[palette]!),
                  avatar: CircleAvatar(
                    backgroundColor: paletteColors(palette).accent,
                    radius: 7,
                  ),
                  selected: value.palette == palette,
                  onSelected: (_) => model.setPalette(palette),
                ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButton<AppThemePreference>(
            isExpanded: true,
            value: value.theme,
            items: [
              for (final mode in AppThemePreference.values)
                DropdownMenuItem(
                  value: mode,
                  child: Text(switch (mode) {
                    AppThemePreference.system => 'Sistem görünümü',
                    AppThemePreference.light => 'Açık görünüm',
                    AppThemePreference.dark => 'Koyu görünüm',
                  }),
                ),
            ],
            onChanged: (mode) {
              if (mode != null) model.setTheme(mode);
            },
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => _color(context),
                child: const Text('Vurgu rengi'),
              ),
              OutlinedButton(
                onPressed: () => _color(context, background: true),
                child: const Text('Panel rengi'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Yazı ölçeği · %${(value.textScale * 100).round()}'),
          Slider(
            value: value.textScale,
            min: 0.8,
            max: 1.25,
            divisions: 9,
            label: '%${(value.textScale * 100).round()}',
            onChanged: model.setScale,
          ),
          SwitchListTile(
            title: const Text('Kompakt yerleşim'),
            value: value.compact,
            onChanged: model.setCompact,
          ),
          SwitchListTile(
            title: const Text('Sağ bilgi panelini göster'),
            value: value.showMembers,
            onChanged: model.setMembers,
          ),
          SwitchListTile(
            title: const Text('Hareketi azalt'),
            value: value.reduceMotion,
            onChanged: model.setReduceMotion,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: model.exportAppearance()),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Görünüm JSON’u kopyalandı.'),
                      ),
                    );
                  }
                },
                child: const Text('Görünümü kopyala'),
              ),
              OutlinedButton(
                onPressed: () => _edit(
                  context,
                  title: 'Görünüm JSON’unu yapıştır',
                  initial: '',
                  save: model.importAppearance,
                ),
                child: const Text('Görünümü içe aktar'),
              ),
              TextButton(
                onPressed: model.resetAppearance,
                child: const Text('Varsayılan görünüm'),
              ),
            ],
          ),
          if (model.error != null)
            Text(
              model.error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      );
    },
  );
}
