import 'package:flutter/material.dart';

import '../../../ui/core/theme/berilyon_style.dart';
import 'home_cards.dart';

/// The desktop workspace keeps one palette across home, conversations and dialogs.
/// Typography, avatar shape, message layout and other appearance choices survive.
ThemeData berilyonWorkspaceTheme(BuildContext context) {
  final base = Theme.of(context);
  final style = BerilyonStyle.of(context).copyWith(
    appBg: homeBackground,
    panel: const Color(0xff20152f),
    panelAlt: const Color(0xff2e1d3d),
    chatBg: const Color(0xff181023),
    text: Colors.white,
    text2: homeMuted,
    accent: homeAccent,
    border: homeBorder,
    light: false,
  );
  final colors = base.colorScheme.copyWith(
    brightness: Brightness.dark,
    primary: homeAccent,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xff4b1b73),
    onPrimaryContainer: Colors.white,
    surface: style.panel,
    onSurface: Colors.white,
    onSurfaceVariant: homeMuted,
    surfaceContainerHighest: style.panelAlt,
    surfaceContainerHigh: style.panelAlt,
    surfaceContainer: style.panel,
    surfaceContainerLow: style.chatBg,
    surfaceContainerLowest: homeBackground,
    outline: homeBorder,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  return base.copyWith(
    colorScheme: colors,
    scaffoldBackgroundColor: homeBackground,
    canvasColor: style.panel,
    iconTheme: base.iconTheme.copyWith(color: homeMuted),
    primaryIconTheme: base.primaryIconTheme.copyWith(color: Colors.white),
    iconButtonTheme: IconButtonThemeData(
      style:
          base.iconButtonTheme.style?.copyWith(
            foregroundColor: const WidgetStatePropertyAll(homeMuted),
          ) ??
          IconButton.styleFrom(foregroundColor: homeMuted),
    ),
    dividerColor: homeBorder,
    textTheme: base.textTheme.apply(
      bodyColor: Colors.white,
      displayColor: Colors.white,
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
        backgroundColor: homeAccent,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      fillColor: style.panelAlt,
      hintStyle: const TextStyle(color: homeMuted),
    ),
  );
}
