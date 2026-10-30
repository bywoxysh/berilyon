enum AppThemePreference { system, light, dark }

enum AppPalette {
  classic,
  midnight,
  ocean,
  forest,
  sunset,
  rose,
  amoled,
  light,
  contrast,
}

class AppPreferences {
  const AppPreferences({
    this.theme = AppThemePreference.system,
    this.reduceMotion = false,
    this.palette = AppPalette.classic,
    this.textScale = 1,
    this.compact = false,
    this.showMembers = true,
    this.accent,
    this.background,
  });
  final AppThemePreference theme;
  final bool reduceMotion;
  final AppPalette palette;
  final double textScale;
  final bool compact;
  final bool showMembers;
  final int? accent;
  final int? background;
  AppPreferences copyWith({
    AppThemePreference? theme,
    bool? reduceMotion,
    AppPalette? palette,
    double? textScale,
    bool? compact,
    bool? showMembers,
    int? accent,
    int? background,
    bool clearColors = false,
  }) => AppPreferences(
    theme: theme ?? this.theme,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    palette: palette ?? this.palette,
    textScale: textScale ?? this.textScale,
    compact: compact ?? this.compact,
    showMembers: showMembers ?? this.showMembers,
    accent: clearColors ? null : accent ?? this.accent,
    background: clearColors ? null : background ?? this.background,
  );
  Map<String, Object> toJson() => {
    'version': 1,
    'theme': theme.name,
    'reduceMotion': reduceMotion,
    'palette': palette.name,
    'textScale': textScale,
    'compact': compact,
    'showMembers': showMembers,
    'accent': ?accent,
    'background': ?background,
  };
  factory AppPreferences.fromJson(Map<String, dynamic> value) {
    if (value['version'] != 1) return const AppPreferences();
    return AppPreferences(
      theme:
          AppThemePreference.values
              .where((t) => t.name == value['theme'])
              .firstOrNull ??
          AppThemePreference.system,
      reduceMotion: value['reduceMotion'] == true,
      palette:
          AppPalette.values
              .where((p) => p.name == value['palette'])
              .firstOrNull ??
          AppPalette.classic,
      textScale:
          value['textScale'] is num && (value['textScale'] as num).isFinite
          ? (value['textScale'] as num).clamp(0.8, 1.25).toDouble()
          : 1,
      compact: value['compact'] == true,
      showMembers: value['showMembers'] != false,
      accent: _color(value['accent']),
      background: _color(value['background']),
    );
  }
  static int? _color(Object? value) =>
      value is int && value >= 0xff000000 && value <= 0xffffffff ? value : null;
}
