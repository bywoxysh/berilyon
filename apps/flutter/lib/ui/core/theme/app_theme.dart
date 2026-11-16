import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../data/models/app_preferences.dart';
import 'berilyon_style.dart';

ThemeData appTheme(
  Brightness brightness, [
  AppPreferences prefs = const AppPreferences(),
]) {
  // In system mode MaterialApp tells us which of theme/darkTheme is built.
  final effective = prefs.theme == AppThemePreference.system
      ? prefs.copyWith(
          theme: brightness == Brightness.light
              ? AppThemePreference.light
              : AppThemePreference.dark,
        )
      : prefs;
  final style = BerilyonStyle.from(effective, brightness);
  final dark = !style.light;

  final colors =
      ColorScheme.fromSeed(
        seedColor: style.accent,
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: style.accent,
        onPrimary:
            ThemeData.estimateBrightnessForColor(style.accent) ==
                Brightness.dark
            ? Colors.white
            : Colors.black,
        surface: style.panel,
        onSurface: style.text,
        onSurfaceVariant: style.text2,
        outline: style.border,
        surfaceContainerHighest: style.panelAlt,
        surfaceContainerHigh: style.panelAlt,
        surfaceContainer: style.panel,
        surfaceContainerLow: style.panel,
        surfaceContainerLowest: style.appBg,
      );

  final inputRadius = BorderRadius.circular(math.min(style.radius, 14));
  final inputBorder = OutlineInputBorder(
    borderRadius: inputRadius,
    borderSide: BorderSide.none,
  );
  final shape = RoundedRectangleBorder(borderRadius: style.borderRadius);

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'BerilyonSans',
    fontFamilyFallback: const ['BerilyonEmoji', 'Segoe UI Emoji'],
    colorScheme: colors,
    scaffoldBackgroundColor: style.appBg,
    canvasColor: style.panel,
    dividerColor: style.border,
    visualDensity: switch (prefs.density) {
      DensityChoice.compact => VisualDensity.compact,
      DensityChoice.normal => VisualDensity.standard,
      DensityChoice.comfortable => VisualDensity.comfortable,
    },
    extensions: [style],
    textTheme: _textTheme(prefs, style, dark),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      elevation: 0,
      backgroundColor: style.panel,
    ),
    dialogTheme: DialogThemeData(backgroundColor: style.panel, shape: shape),
    cardTheme: CardThemeData(elevation: 0, color: style.panel, shape: shape),
    popupMenuTheme: PopupMenuThemeData(color: style.panel, shape: shape),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(style.panel),
        shape: WidgetStatePropertyAll(shape),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: style.panelAlt,
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder,
    ),
  );
}

TextTheme _textTheme(AppPreferences prefs, BerilyonStyle style, bool dark) {
  final base = ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).textTheme;
  // Scale and colour first, then layer weight/spacing/glow on the scaled
  // styles so the font-size setting is not lost.
  final scaled = base.apply(
    fontSizeFactor: prefs.fontSize / 14,
    fontFamily: _family(prefs.fontFamily),
    fontFamilyFallback: const [
      'BerilyonSans',
      'BerilyonEmoji',
      'Segoe UI Emoji',
    ],
    bodyColor: style.text,
    displayColor: style.text,
  );
  final weight = switch (prefs.fontWeight) {
    FontWeightChoice.normal => null,
    FontWeightChoice.medium => FontWeight.w500,
    FontWeightChoice.bold => FontWeight.w600,
  };
  final glow = prefs.glowText
      ? [Shadow(color: style.accent.withValues(alpha: 0.55), blurRadius: 8)]
      : null;
  TextStyle? tune(TextStyle? s) => s?.copyWith(
    fontWeight: weight,
    letterSpacing: (s.letterSpacing ?? 0) + prefs.letterSpacing,
    shadows: glow,
  );
  return scaled.copyWith(
    displayLarge: tune(scaled.displayLarge),
    displayMedium: tune(scaled.displayMedium),
    displaySmall: tune(scaled.displaySmall),
    headlineLarge: tune(scaled.headlineLarge),
    headlineMedium: tune(scaled.headlineMedium),
    headlineSmall: tune(scaled.headlineSmall),
    titleLarge: tune(scaled.titleLarge),
    titleMedium: tune(scaled.titleMedium),
    titleSmall: tune(scaled.titleSmall),
    bodyLarge: tune(scaled.bodyLarge),
    bodyMedium: tune(scaled.bodyMedium),
    bodySmall: tune(scaled.bodySmall),
    labelLarge: tune(scaled.labelLarge),
    labelMedium: tune(scaled.labelMedium),
    labelSmall: tune(scaled.labelSmall),
  );
}

String? _family(FontChoice choice) => switch (choice) {
  FontChoice.system => 'BerilyonSans',
  FontChoice.segoe => 'Segoe UI',
  FontChoice.arial => 'Arial',
  FontChoice.verdana => 'Verdana',
  FontChoice.georgia => 'Georgia',
  FontChoice.consolas => 'Consolas',
};
