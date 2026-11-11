import 'package:flutter/material.dart';

import '../../../data/models/app_preferences.dart';
import '../../../ui/core/theme/berilyon_style.dart';
import '../../settings/view_models/preferences_view_model.dart';
import 'setting_controls.dart';

const _fontNames = {
  FontChoice.system: 'Sistem',
  FontChoice.segoe: 'Segoe UI',
  FontChoice.arial: 'Arial',
  FontChoice.verdana: 'Verdana',
  FontChoice.georgia: 'Georgia',
  FontChoice.consolas: 'Consolas',
};

class AppearanceTypeTab extends StatelessWidget {
  const AppearanceTypeTab({super.key, required this.model});

  final PreferencesViewModel model;

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    final p = model.value;
    return SettingSection(
      title: 'Yazı ve arayüz',
      children: [
        SettingSlider(
          label: 'Arayüz ölçeği',
          value: p.uiScale * 100,
          min: 80,
          max: 130,
          divisions: 10,
          unit: '%',
          onChanged: (v) => model.update((c) => c.copyWith(uiScale: v / 100)),
        ),
        SettingSlider(
          label: 'Yazı boyutu',
          value: p.fontSize,
          min: 12,
          max: 18,
          divisions: 6,
          unit: 'px',
          onChanged: (v) => model.update((c) => c.copyWith(fontSize: v)),
        ),
        SettingDropdown<FontChoice>(
          label: 'Yazı tipi',
          value: p.fontFamily,
          options: _fontNames,
          onChanged: (v) => model.update((c) => c.copyWith(fontFamily: v)),
        ),
        SettingDropdown<FontWeightChoice>(
          label: 'Yazı kalınlığı',
          value: p.fontWeight,
          options: const {
            FontWeightChoice.normal: 'Normal',
            FontWeightChoice.medium: 'Orta',
            FontWeightChoice.bold: 'Kalın',
          },
          onChanged: (v) => model.update((c) => c.copyWith(fontWeight: v)),
        ),
        SettingSlider(
          label: 'Harf aralığı',
          value: p.letterSpacing,
          min: 0,
          max: 2,
          divisions: 20,
          decimals: 1,
          unit: 'px',
          onChanged: (v) => model.update((c) => c.copyWith(letterSpacing: v)),
        ),
        SettingCheck(
          label: 'Parlak yazı',
          value: p.glowText,
          onChanged: (v) => model.update((c) => c.copyWith(glowText: v)),
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: style.panelAlt,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            'Pijamalı hasta yağız şoföre çabucak güvendi. 0123456789',
            style: TextStyle(
              fontSize: p.fontSize,
              fontFamily: p.fontFamily == FontChoice.system
                  ? null
                  : _fontNames[p.fontFamily],
              fontWeight: switch (p.fontWeight) {
                FontWeightChoice.normal => null,
                FontWeightChoice.medium => FontWeight.w500,
                FontWeightChoice.bold => FontWeight.w600,
              },
              letterSpacing: p.letterSpacing,
              color: style.text,
              shadows: p.glowText
                  ? [
                      Shadow(
                        color: style.accent.withValues(alpha: 0.55),
                        blurRadius: 8,
                      ),
                    ]
                  : null,
            ),
          ),
        ),
        SettingCheck(
          label: 'Animasyonları azalt',
          value: p.reduceMotion,
          onChanged: (v) => model.update((c) => c.copyWith(reduceMotion: v)),
        ),
      ],
    );
  }
}
