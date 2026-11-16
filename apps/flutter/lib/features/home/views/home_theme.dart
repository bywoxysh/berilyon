import 'package:flutter/material.dart';

import '../../../ui/core/theme/berilyon_style.dart';

/// The desktop workspace keeps one palette across home, conversations and dialogs.
/// Typography, avatar shape, message layout and other appearance choices survive.
ThemeData berilyonWorkspaceTheme(BuildContext context) {
  final base = Theme.of(context);
  final style = BerilyonStyle.of(context);
  final isLight = base.brightness == Brightness.light || style.light;
  final activeAccent = style.accent;

  final colors = isLight
      ? base.colorScheme.copyWith(
          brightness: Brightness.light,
          primary: activeAccent,
          onPrimary: ThemeData.estimateBrightnessForColor(activeAccent) ==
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
          surfaceContainerLow: style.chatBg,
          surfaceContainerLowest: style.appBg,
        )
      : base.colorScheme.copyWith(
          brightness: Brightness.dark,
          primary: activeAccent,
          onPrimary: ThemeData.estimateBrightnessForColor(activeAccent) ==
                  Brightness.dark
              ? Colors.white
              : Colors.black,
          primaryContainer: style.accent.withValues(alpha: 0.25),
          onPrimaryContainer: style.text,
          surface: style.panel,
          onSurface: style.text,
          onSurfaceVariant: style.text2,
          surfaceContainerHighest: style.panelAlt,
          surfaceContainerHigh: style.panelAlt,
          surfaceContainer: style.panel,
          surfaceContainerLow: style.chatBg,
          surfaceContainerLowest: style.appBg,
          outline: style.border,
        );
  final shape =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(style.radius));
  return base.copyWith(
    colorScheme: colors,
    scaffoldBackgroundColor: style.appBg,
    canvasColor: style.panel,
    iconTheme: base.iconTheme.copyWith(color: style.text2),
    primaryIconTheme: base.primaryIconTheme.copyWith(color: colors.onPrimary),
    iconButtonTheme: IconButtonThemeData(
      style: base.iconButtonTheme.style?.copyWith(
            foregroundColor: WidgetStatePropertyAll(style.text2),
          ) ??
          IconButton.styleFrom(foregroundColor: style.text2),
    ),
    dividerColor: style.border,
    textTheme: base.textTheme.apply(
      bodyColor: style.text,
      displayColor: style.text,
    ),
    extensions: [
      ...base.extensions.values.where((extension) => extension is! BerilyonStyle),
      style,
    ],
    dialogTheme: DialogThemeData(backgroundColor: style.panel, shape: shape),
    popupMenuTheme: PopupMenuThemeData(color: style.panel, shape: shape),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(style.panel),
        shape: WidgetStatePropertyAll(shape),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: activeAccent,
        foregroundColor: colors.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      fillColor: style.panelAlt,
      hintStyle: TextStyle(color: style.text2),
    ),
  );
}
