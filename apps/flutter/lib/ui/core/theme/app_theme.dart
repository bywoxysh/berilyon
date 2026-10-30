import 'package:flutter/material.dart';
import '../../../data/models/app_preferences.dart';

const paletteLabels = <AppPalette, String>{
  AppPalette.classic: 'QubeCord Klasik',
  AppPalette.midnight: 'Gece',
  AppPalette.ocean: 'Okyanus',
  AppPalette.forest: 'Orman',
  AppPalette.sunset: 'Gün batımı',
  AppPalette.rose: 'Gül',
  AppPalette.amoled: 'AMOLED',
  AppPalette.light: 'Aydınlık',
  AppPalette.contrast: 'Yüksek kontrast',
};

({Color accent, Color background}) paletteColors(AppPalette palette) =>
    switch (palette) {
      AppPalette.classic => (
        accent: const Color(0xff8e75ff),
        background: const Color(0xff18191d),
      ),
      AppPalette.midnight => (
        accent: const Color(0xff4f8eff),
        background: const Color(0xff0d131f),
      ),
      AppPalette.ocean => (
        accent: const Color(0xff2dd4bf),
        background: const Color(0xff081c1c),
      ),
      AppPalette.forest => (
        accent: const Color(0xffa3e635),
        background: const Color(0xff131c13),
      ),
      AppPalette.sunset => (
        accent: const Color(0xfffbbf24),
        background: const Color(0xff1f1a16),
      ),
      AppPalette.rose => (
        accent: const Color(0xfff472b6),
        background: const Color(0xff21141b),
      ),
      AppPalette.amoled => (
        accent: const Color(0xffcbd5e1),
        background: Colors.black,
      ),
      AppPalette.light => (
        accent: const Color(0xff6353b6),
        background: const Color(0xfff8fafc),
      ),
      AppPalette.contrast => (
        accent: const Color(0xfffacc15),
        background: Colors.black,
      ),
    };

ThemeData appTheme(
  Brightness brightness, {
  AppPreferences preferences = const AppPreferences(),
}) {
  final preset = paletteColors(preferences.palette);
  final background = preferences.background == null
      ? brightness == Brightness.light
            ? const Color(0xfff8fafc)
            : preset.background
      : Color(preferences.background!);
  final effectiveBrightness = ThemeData.estimateBrightnessForColor(background);
  final colors = ColorScheme.fromSeed(
    seedColor: preferences.accent == null
        ? preset.accent
        : Color(preferences.accent!),
    brightness: effectiveBrightness,
  ).copyWith(surface: background);
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'QubeSans',
    colorScheme: colors,
    scaffoldBackgroundColor: background,
    appBarTheme: const AppBarTheme(centerTitle: false, elevation: 0),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    ),
    cardTheme: const CardThemeData(elevation: 0),
    visualDensity: preferences.compact
        ? VisualDensity.compact
        : VisualDensity.standard,
  );
}
