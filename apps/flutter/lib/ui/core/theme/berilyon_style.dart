import 'package:flutter/material.dart';

import '../../../data/models/app_preferences.dart';
import 'theme_presets.dart';

/// Resolved colours and layout metrics every screen reads instead of
/// hard-coded values, so appearance settings apply everywhere at once.
class BerilyonStyle extends ThemeExtension<BerilyonStyle> {
  const BerilyonStyle({
    required this.appBg,
    required this.panel,
    required this.panelAlt,
    required this.chatBg,
    required this.text,
    required this.text2,
    required this.accent,
    required this.border,
    required this.menuWidth,
    required this.memberWidth,
    required this.panelGap,
    required this.radius,
    required this.menuRight,
    required this.memberPanel,
    required this.cardStyle,
    required this.density,
    required this.messageStyle,
    required this.messageFontSize,
    required this.messageLineHeight,
    required this.showAvatars,
    required this.showTimes,
    required this.avatarShape,
    required this.light,
  });

  final Color appBg, panel, panelAlt, chatBg, text, text2, accent, border;
  final double menuWidth, memberWidth, panelGap, radius;
  final bool menuRight, light;
  final MemberPanelMode memberPanel;
  final CardStyle cardStyle;
  final DensityChoice density;
  final MessageStyle messageStyle;
  final double messageFontSize, messageLineHeight;
  final bool showAvatars, showTimes;
  final AvatarShape avatarShape;

  factory BerilyonStyle.from(AppPreferences p, Brightness platformBrightness) {
    final light =
        p.theme == AppThemePreference.light ||
        (p.theme == AppThemePreference.system &&
            platformBrightness == Brightness.light);
    final preset = presetFor(p.presetId, light: light);
    Color pick(int? override, Color fallback) =>
        override == null ? fallback : Color(override);
    final panel = pick(p.panel, preset.panel);
    final text = pick(p.text, preset.text);
    return BerilyonStyle(
      appBg: pick(p.appBg, preset.appBg),
      panel: panel,
      panelAlt: Color.lerp(
        panel,
        light ? Colors.black : Colors.white,
        light ? 0.04 : 0.05,
      )!,
      chatBg: pick(p.chatBg, preset.chatBg),
      text: text,
      text2: pick(p.text2, preset.text2),
      accent: pick(p.accent, preset.accent),
      border: text.withValues(alpha: 0.12),
      menuWidth: p.menuWidth,
      memberWidth: p.memberWidth,
      panelGap: p.panelGap,
      radius: p.cornerRadius,
      menuRight: p.menuSide == MenuSide.right,
      memberPanel: p.memberPanel,
      cardStyle: p.cardStyle,
      density: p.density,
      messageStyle: p.messageStyle,
      messageFontSize: p.messageFontSize,
      messageLineHeight: p.messageLineHeight,
      showAvatars: p.showAvatars,
      showTimes: p.showTimes,
      avatarShape: p.avatarShape,
      light: light,
    );
  }

  static BerilyonStyle of(BuildContext context) =>
      Theme.of(context).extension<BerilyonStyle>() ??
      BerilyonStyle.from(const AppPreferences(), Theme.of(context).brightness);

  BorderRadius get borderRadius => BorderRadius.circular(radius);

  BoxDecoration cardDecoration({Color? color}) => BoxDecoration(
    color: color ?? panel,
    borderRadius: borderRadius,
    border: cardStyle == CardStyle.framed ? Border.all(color: border) : null,
    boxShadow: cardStyle == CardStyle.soft
        ? [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ]
        : null,
  );

  @override
  BerilyonStyle copyWith({
    Color? appBg,
    Color? panel,
    Color? panelAlt,
    Color? chatBg,
    Color? text,
    Color? text2,
    Color? accent,
    Color? border,
    double? menuWidth,
    double? memberWidth,
    double? panelGap,
    double? radius,
    bool? menuRight,
    MemberPanelMode? memberPanel,
    CardStyle? cardStyle,
    DensityChoice? density,
    MessageStyle? messageStyle,
    double? messageFontSize,
    double? messageLineHeight,
    bool? showAvatars,
    bool? showTimes,
    AvatarShape? avatarShape,
    bool? light,
  }) => BerilyonStyle(
    appBg: appBg ?? this.appBg,
    panel: panel ?? this.panel,
    panelAlt: panelAlt ?? this.panelAlt,
    chatBg: chatBg ?? this.chatBg,
    text: text ?? this.text,
    text2: text2 ?? this.text2,
    accent: accent ?? this.accent,
    border: border ?? this.border,
    menuWidth: menuWidth ?? this.menuWidth,
    memberWidth: memberWidth ?? this.memberWidth,
    panelGap: panelGap ?? this.panelGap,
    radius: radius ?? this.radius,
    menuRight: menuRight ?? this.menuRight,
    memberPanel: memberPanel ?? this.memberPanel,
    cardStyle: cardStyle ?? this.cardStyle,
    density: density ?? this.density,
    messageStyle: messageStyle ?? this.messageStyle,
    messageFontSize: messageFontSize ?? this.messageFontSize,
    messageLineHeight: messageLineHeight ?? this.messageLineHeight,
    showAvatars: showAvatars ?? this.showAvatars,
    showTimes: showTimes ?? this.showTimes,
    avatarShape: avatarShape ?? this.avatarShape,
    light: light ?? this.light,
  );

  @override
  BerilyonStyle lerp(ThemeExtension<BerilyonStyle>? other, double t) {
    if (other is! BerilyonStyle) return this;
    T pick<T>(T a, T b) => t < 0.5 ? a : b;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return BerilyonStyle(
      appBg: c(appBg, other.appBg),
      panel: c(panel, other.panel),
      panelAlt: c(panelAlt, other.panelAlt),
      chatBg: c(chatBg, other.chatBg),
      text: c(text, other.text),
      text2: c(text2, other.text2),
      accent: c(accent, other.accent),
      border: c(border, other.border),
      menuWidth: pick(menuWidth, other.menuWidth),
      memberWidth: pick(memberWidth, other.memberWidth),
      panelGap: pick(panelGap, other.panelGap),
      radius: pick(radius, other.radius),
      menuRight: pick(menuRight, other.menuRight),
      memberPanel: pick(memberPanel, other.memberPanel),
      cardStyle: pick(cardStyle, other.cardStyle),
      density: pick(density, other.density),
      messageStyle: pick(messageStyle, other.messageStyle),
      messageFontSize: pick(messageFontSize, other.messageFontSize),
      messageLineHeight: pick(messageLineHeight, other.messageLineHeight),
      showAvatars: pick(showAvatars, other.showAvatars),
      showTimes: pick(showTimes, other.showTimes),
      avatarShape: pick(avatarShape, other.avatarShape),
      light: pick(light, other.light),
    );
  }
}
