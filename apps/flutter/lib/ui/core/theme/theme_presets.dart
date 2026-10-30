import 'package:flutter/material.dart';

class ThemePreset {
  const ThemePreset(
    this.id,
    this.name,
    this.subtitle,
    this.isLight,
    this.appBg,
    this.panel,
    this.chatBg,
    this.text,
    this.text2,
    this.accent,
  );

  final String id, name, subtitle;
  final bool isLight;
  final Color appBg, panel, chatBg, text, text2, accent;
}

const List<ThemePreset> themePresets = [
  ThemePreset(
    'classic',
    'QubeCord Klasik',
    'Grafit ve yumuşak lavanta',
    false,
    Color(0xff18191d),
    Color(0xff232428),
    Color(0xff1e1f24),
    Color(0xfff2f3f5),
    Color(0xff949ba4),
    Color(0xff8e75ff),
  ),
  ThemePreset(
    'night',
    'Gece',
    'Derin lacivert, sakin mavi',
    false,
    Color(0xff0d131f),
    Color(0xff141c2e),
    Color(0xff101827),
    Color(0xffe6edf7),
    Color(0xff8a97ad),
    Color(0xff4f8eff),
  ),
  ThemePreset(
    'ocean',
    'Okyanus',
    'Koyu petrol ve deniz camı',
    false,
    Color(0xff081c1c),
    Color(0xff0e2727),
    Color(0xff0b2222),
    Color(0xffe0f5f2),
    Color(0xff83a8a4),
    Color(0xff2dd4bf),
  ),
  ThemePreset(
    'forest',
    'Orman',
    'Doğal tonlar, adaçayı vurgular',
    false,
    Color(0xff131c13),
    Color(0xff1b261b),
    Color(0xff162016),
    Color(0xffe6f0e0),
    Color(0xff91a38a),
    Color(0xffa3e635),
  ),
  ThemePreset(
    'sunset',
    'Gün batımı',
    'Sıcak taş ve şampanya',
    false,
    Color(0xff1f1a16),
    Color(0xff29231e),
    Color(0xff241e1a),
    Color(0xfff3ebe0),
    Color(0xffa69a8b),
    Color(0xfffbbf24),
  ),
  ThemePreset(
    'rose',
    'Gül',
    'Dumanlı mürdüm, pudra detaylar',
    false,
    Color(0xff21141b),
    Color(0xff2d1c25),
    Color(0xff27181f),
    Color(0xfff6e8ef),
    Color(0xffaa94a0),
    Color(0xfff472b6),
  ),
  ThemePreset(
    'amoled',
    'AMOLED',
    'Saf siyah, gümüş detaylar',
    false,
    Color(0xff000000),
    Color(0xff111111),
    Color(0xff000000),
    Color(0xfff1f5f9),
    Color(0xff94a3b8),
    Color(0xffcbd5e1),
  ),
  ThemePreset(
    'light',
    'Aydınlık',
    'Porselen ve yumuşak mürekkep',
    true,
    Color(0xfff8fafc),
    Color(0xffe2e8f0),
    Color(0xffffffff),
    Color(0xff0f172a),
    Color(0xff475569),
    Color(0xff818cf8),
  ),
  ThemePreset(
    'contrast',
    'Yüksek kontrast',
    'Belirgin çizgiler, net okunurluk',
    false,
    Color(0xff000000),
    Color(0xff181818),
    Color(0xff000000),
    Color(0xffffffff),
    Color(0xffe5e5e5),
    Color(0xfffacc15),
  ),
];

ThemePreset presetById(String id) => themePresets.firstWhere(
  (p) => p.id == id,
  orElse: () => themePresets.first,
);

/// The preset [id] when its light/dark kind matches [light]; otherwise the
/// default preset of the requested kind.
ThemePreset presetFor(String id, {required bool light}) {
  final preset = presetById(id);
  if (preset.isLight == light) return preset;
  return presetById(light ? 'light' : 'classic');
}
