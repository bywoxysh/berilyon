enum AppThemePreference { system, light, dark }

class AppPreferences {
  const AppPreferences({
    this.theme = AppThemePreference.system,
    this.reduceMotion = false,
  });
  final AppThemePreference theme;
  final bool reduceMotion;
  AppPreferences copyWith({AppThemePreference? theme, bool? reduceMotion}) =>
      AppPreferences(
        theme: theme ?? this.theme,
        reduceMotion: reduceMotion ?? this.reduceMotion,
      );
  Map<String, Object> toJson() => {
    'version': 1,
    'theme': theme.name,
    'reduceMotion': reduceMotion,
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
    );
  }
}
