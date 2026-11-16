import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../../data/models/app_preferences.dart';
import '../../../ui/core/theme/berilyon_style.dart';
import '../../../ui/core/theme/theme_presets.dart';
import '../../settings/view_models/preferences_view_model.dart';
import 'appearance_layout_tab.dart';
import 'appearance_type_tab.dart';
import 'setting_controls.dart';

/// Settings → Görünüm. Every control writes straight into the preferences,
/// which the whole app reads through [BerilyonStyle], so changes apply instantly.
class AppearanceSettings extends StatefulWidget {
  const AppearanceSettings({super.key, required this.model});

  final PreferencesViewModel model;

  @override
  State<AppearanceSettings> createState() => _AppearanceSettingsState();
}

class _AppearanceSettingsState extends State<AppearanceSettings> {
  int _tab = 0;

  static const _tabs = ['Tema', 'Yazı ve ölçek', 'Düzen', 'Yedek / paylaş'];

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    return ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Değişiklikler anında uygulanır ve bu cihazda saklanır.',
            style: TextStyle(fontSize: 13, color: style.text2),
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _tabs.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      onTap: () => setState(() => _tab = i),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _tab == i ? style.panelAlt : null,
                          border: Border.all(
                            color: _tab == i ? style.accent : style.border,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          _tabs[i],
                          style: TextStyle(
                            fontSize: 12,
                            color: _tab == i ? style.accent : style.text2,
                            fontWeight: _tab == i
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          switch (_tab) {
            0 => _ThemeTab(model: widget.model),
            1 => AppearanceTypeTab(model: widget.model),
            2 => AppearanceLayoutTab(model: widget.model),
            _ => _BackupTab(model: widget.model),
          },
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: widget.model.reset,
              child: Text(
                'Bütün görünüm ayarlarını sıfırla',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeTab extends StatelessWidget {
  const _ThemeTab({required this.model});

  final PreferencesViewModel model;

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    final prefs = model.value;
    // Resolved palette (preset + overrides) shown in the colour tiles.
    final shown = BerilyonStyle.from(prefs, Theme.of(context).brightness);
    final colors =
        <(String, Color, AppPreferences Function(AppPreferences, int))>[
          ('Vurgu rengi', shown.accent, (p, v) => p.copyWith(accent: v)),
          ('Uygulama arka planı', shown.appBg, (p, v) => p.copyWith(appBg: v)),
          ('Panel rengi', shown.panel, (p, v) => p.copyWith(panel: v)),
          ('Sohbet arka planı', shown.chatBg, (p, v) => p.copyWith(chatBg: v)),
          ('Yazı rengi', shown.text, (p, v) => p.copyWith(text: v)),
          ('İkincil yazı rengi', shown.text2, (p, v) => p.copyWith(text2: v)),
        ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingSection(
          title: 'Görünümünü seç',
          subtitle: 'Dengeli renkler. Küçük detaylar. Sana ait bir alan.',
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final columns = box.maxWidth >= 560 ? 3 : 2;
                final width = (box.maxWidth - (columns - 1) * 10) / columns;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final preset in themePresets)
                      SizedBox(
                        width: width,
                        height: width * 1.05,
                        child: _PresetCard(
                          preset: preset,
                          selected: prefs.presetId == preset.id,
                          style: style,
                          onTap: () => model.update(
                            (p) => p.clearColors().copyWith(
                              presetId: preset.id,
                              theme: preset.isLight
                                  ? AppThemePreference.light
                                  : AppThemePreference.dark,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 24),
        SettingSection(
          title: 'Kendi renklerin',
          subtitle: 'Son dokunuşlar senin.',
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => model.update(
                  (p) => p.clearColors().copyWith(presetId: 'classic'),
                ),
                child: Text(
                  'Varsayılan görünüm',
                  style: TextStyle(fontSize: 12, color: style.accent),
                ),
              ),
            ),
            LayoutBuilder(
              builder: (context, box) {
                final width = box.maxWidth >= 480
                    ? (box.maxWidth - 10) / 2
                    : box.maxWidth;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final (label, color, apply) in colors)
                      SizedBox(
                        width: width,
                        child: ColorSettingTile(
                          label: label,
                          color: color,
                          onChanged: (c) =>
                              model.update((p) => apply(p, c.toARGB32())),
                        ),
                      ),
                  ],
                );
              },
            ),
            SettingDropdown<AppThemePreference>(
              label: 'Renk modu',
              value: prefs.theme,
              options: const {
                AppThemePreference.system: 'Sistem',
                AppThemePreference.light: 'Açık',
                AppThemePreference.dark: 'Koyu',
              },
              onChanged: (v) => model.update((p) => p.copyWith(theme: v)),
            ),
          ],
        ),
      ],
    );
  }
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({
    required this.preset,
    required this.selected,
    required this.style,
    required this.onTap,
  });

  final ThemePreset preset;
  final bool selected;
  final BerilyonStyle style;
  final VoidCallback onTap;

  Widget _dot(Color color) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: style.border),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          border: Border.all(
            color: selected ? style.accent : style.border,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: _MiniPreview(preset: preset)),
                Expanded(
                  flex: 2,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    color: style.panelAlt,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                preset.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: style.text,
                                ),
                              ),
                              Text(
                                preset.subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: style.text2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _dot(preset.panel),
                        const SizedBox(width: 4),
                        _dot(preset.accent),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (selected)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: style.accent,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check, size: 13, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MiniPreview extends StatelessWidget {
  const _MiniPreview({required this.preset});

  final ThemePreset preset;

  @override
  Widget build(BuildContext context) {
    Widget line(double width, Color color, [double height = 2]) => Container(
      height: height,
      width: width,
      margin: const EdgeInsets.only(bottom: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
    return Container(
      color: preset.appBg,
      padding: const EdgeInsets.all(8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 22,
            decoration: BoxDecoration(
              color: preset.panel,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: preset.chatBg,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  line(36, preset.accent, 3),
                  const SizedBox(height: 2),
                  line(46, preset.text2),
                  line(46, preset.text2),
                  line(30, preset.text2),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BackupTab extends StatefulWidget {
  const _BackupTab({required this.model});

  final PreferencesViewModel model;

  @override
  State<_BackupTab> createState() => _BackupTabState();
}

class _BackupTabState extends State<_BackupTab> {
  static const _types = [
    XTypeGroup(label: 'Berilyon teması', extensions: ['json']),
  ];
  String? _status;
  bool _busy = false;

  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    String? result;
    try {
      result = await action();
    } catch (_) {
      result = 'İşlem tamamlanamadı.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = result;
    });
  }

  Future<String?> _export() async {
    try {
      final target = await getSaveLocation(
        suggestedName: 'berilyon-tema.json',
        acceptedTypeGroups: _types,
      );
      if (target == null) return null;
      await XFile.fromData(
        utf8.encode(widget.model.exportTheme()),
        mimeType: 'application/json',
        name: 'berilyon-tema.json',
      ).saveTo(target.path);
      return 'Tema dosyası kaydedildi.';
    } catch (_) {
      return 'Tema dosyası kaydedilemedi.';
    }
  }

  Future<String?> _import() async {
    try {
      final file = await openFile(acceptedTypeGroups: _types);
      if (file == null) return null;
      final ok = await widget.model.importTheme(await file.readAsString());
      return ok
          ? 'Tema uygulandı.'
          : 'Dosya geçerli bir Berilyon teması değil.';
    } catch (_) {
      return 'Dosya geçerli bir Berilyon teması değil.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    ButtonStyle button() => OutlinedButton.styleFrom(
      foregroundColor: style.text,
      side: BorderSide(color: style.border),
      padding: const EdgeInsets.symmetric(vertical: 14),
    );
    return SettingSection(
      title: 'Tasarımını sakla ve paylaş',
      subtitle: 'Tema dosyası renklerini ve görünüm ayarlarını içerir.',
      children: [
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _run(_export),
          icon: const Icon(Icons.download, size: 18),
          label: const Text('Tema dosyasını indir'),
          style: button(),
        ),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _run(_import),
          icon: const Icon(Icons.upload, size: 18),
          label: const Text('Tema dosyası yükle'),
          style: button(),
        ),
        if (_status != null)
          Text(_status!, style: TextStyle(fontSize: 12, color: style.text2)),
      ],
    );
  }
}
