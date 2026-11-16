import 'package:flutter/foundation.dart' show listEquals;

import 'sound_preferences.dart';

enum AppThemePreference { system, light, dark }

enum FontChoice { system, segoe, arial, verdana, georgia, consolas }

enum FontWeightChoice { normal, medium, bold }

enum DensityChoice { compact, normal, comfortable }

enum MenuSide { left, right }

enum MemberPanelMode { auto, always, hidden }

/// Ana sayfanın görünümü: yeni tasarım ya da eski pano. Ayarlar → Görünüm'den
/// geri dönülebilir.
enum HomeStyle { modern, classic }

enum CardStyle { framed, flat, soft }

enum MessageStyle { classic, bubbles, compact }

enum AvatarShape { circle, rounded, square }

class AppPreferences {
  const AppPreferences({
    this.theme = AppThemePreference.system,
    this.reduceMotion = false,
    this.developerMode = false,
    this.presetId = 'classic',
    this.accent,
    this.appBg,
    this.panel,
    this.chatBg,
    this.text,
    this.text2,
    this.uiScale = 1.0,
    this.fontSize = 14,
    this.fontFamily = FontChoice.system,
    this.fontWeight = FontWeightChoice.normal,
    this.letterSpacing = 0,
    this.glowText = false,
    this.density = DensityChoice.normal,
    this.menuSide = MenuSide.left,
    this.memberPanel = MemberPanelMode.auto,
    this.homeStyle = HomeStyle.modern,
    this.cardStyle = CardStyle.framed,
    this.menuWidth = 232,
    this.memberWidth = 296,
    this.panelGap = 12,
    this.cornerRadius = 16,
    this.messageStyle = MessageStyle.classic,
    this.messageFontSize = 13,
    this.messageLineHeight = 1.65,
    this.showAvatars = true,
    this.showTimes = true,
    this.avatarShape = AvatarShape.circle,
    this.noiseSuppression = true,
    this.strongNoiseSuppression = false,
    this.echoCancellation = true,
    this.autoGainControl = false,
    this.sounds = const SoundPreferences(),
  });

  final AppThemePreference theme;
  final bool reduceMotion;
  final bool developerMode;
  final String presetId;
  final int? accent, appBg, panel, chatBg, text, text2;
  final double uiScale, fontSize, letterSpacing;
  final FontChoice fontFamily;
  final FontWeightChoice fontWeight;
  final bool glowText;
  final DensityChoice density;
  final MenuSide menuSide;
  final MemberPanelMode memberPanel;
  final HomeStyle homeStyle;
  final CardStyle cardStyle;
  final double menuWidth, memberWidth, panelGap, cornerRadius;
  final MessageStyle messageStyle;
  final double messageFontSize, messageLineHeight;
  final bool showAvatars, showTimes;
  final AvatarShape avatarShape;
  final bool noiseSuppression,
      strongNoiseSuppression,
      echoCancellation,
      autoGainControl;
  final SoundPreferences sounds;

  static const _d = AppPreferences();

  bool get isDefault => this == _d;

  AppPreferences copyWith({
    AppThemePreference? theme,
    bool? reduceMotion,
    bool? developerMode,
    String? presetId,
    int? accent,
    int? appBg,
    int? panel,
    int? chatBg,
    int? text,
    int? text2,
    double? uiScale,
    double? fontSize,
    FontChoice? fontFamily,
    FontWeightChoice? fontWeight,
    double? letterSpacing,
    bool? glowText,
    DensityChoice? density,
    MenuSide? menuSide,
    MemberPanelMode? memberPanel,
    HomeStyle? homeStyle,
    CardStyle? cardStyle,
    double? menuWidth,
    double? memberWidth,
    double? panelGap,
    double? cornerRadius,
    MessageStyle? messageStyle,
    double? messageFontSize,
    double? messageLineHeight,
    bool? showAvatars,
    bool? showTimes,
    AvatarShape? avatarShape,
    bool? noiseSuppression,
    bool? strongNoiseSuppression,
    bool? echoCancellation,
    bool? autoGainControl,
    SoundPreferences? sounds,
  }) => AppPreferences(
    theme: theme ?? this.theme,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    developerMode: developerMode ?? this.developerMode,
    presetId: presetId ?? this.presetId,
    accent: accent ?? this.accent,
    appBg: appBg ?? this.appBg,
    panel: panel ?? this.panel,
    chatBg: chatBg ?? this.chatBg,
    text: text ?? this.text,
    text2: text2 ?? this.text2,
    uiScale: uiScale ?? this.uiScale,
    fontSize: fontSize ?? this.fontSize,
    fontFamily: fontFamily ?? this.fontFamily,
    fontWeight: fontWeight ?? this.fontWeight,
    letterSpacing: letterSpacing ?? this.letterSpacing,
    glowText: glowText ?? this.glowText,
    density: density ?? this.density,
    menuSide: menuSide ?? this.menuSide,
    memberPanel: memberPanel ?? this.memberPanel,
    homeStyle: homeStyle ?? this.homeStyle,
    cardStyle: cardStyle ?? this.cardStyle,
    menuWidth: menuWidth ?? this.menuWidth,
    memberWidth: memberWidth ?? this.memberWidth,
    panelGap: panelGap ?? this.panelGap,
    cornerRadius: cornerRadius ?? this.cornerRadius,
    messageStyle: messageStyle ?? this.messageStyle,
    messageFontSize: messageFontSize ?? this.messageFontSize,
    messageLineHeight: messageLineHeight ?? this.messageLineHeight,
    showAvatars: showAvatars ?? this.showAvatars,
    showTimes: showTimes ?? this.showTimes,
    avatarShape: avatarShape ?? this.avatarShape,
    noiseSuppression: noiseSuppression ?? this.noiseSuppression,
    strongNoiseSuppression:
        strongNoiseSuppression ?? this.strongNoiseSuppression,
    echoCancellation: echoCancellation ?? this.echoCancellation,
    autoGainControl: autoGainControl ?? this.autoGainControl,
    sounds: sounds ?? this.sounds,
  );

  /// Drops every colour override so the selected preset palette is used again.
  AppPreferences clearColors() => AppPreferences(
    theme: theme,
    reduceMotion: reduceMotion,
    developerMode: developerMode,
    presetId: presetId,
    uiScale: uiScale,
    fontSize: fontSize,
    fontFamily: fontFamily,
    fontWeight: fontWeight,
    letterSpacing: letterSpacing,
    glowText: glowText,
    density: density,
    menuSide: menuSide,
    memberPanel: memberPanel,
    homeStyle: homeStyle,
    cardStyle: cardStyle,
    menuWidth: menuWidth,
    memberWidth: memberWidth,
    panelGap: panelGap,
    cornerRadius: cornerRadius,
    messageStyle: messageStyle,
    messageFontSize: messageFontSize,
    messageLineHeight: messageLineHeight,
    showAvatars: showAvatars,
    showTimes: showTimes,
    avatarShape: avatarShape,
    noiseSuppression: noiseSuppression,
    strongNoiseSuppression: strongNoiseSuppression,
    echoCancellation: echoCancellation,
    autoGainControl: autoGainControl,
    sounds: sounds,
  );

  /// Sparse: only values that differ from the defaults are written.
  Map<String, Object> toJson() => {
    'version': 1,
    'theme': theme.name,
    'reduceMotion': reduceMotion,
    if (developerMode) 'developerMode': developerMode,
    if (sounds != _d.sounds) 'sounds': sounds.toJson(),
    if (presetId != _d.presetId) 'presetId': presetId,
    'accent': ?accent,
    'appBg': ?appBg,
    'panel': ?panel,
    'chatBg': ?chatBg,
    'text': ?text,
    'text2': ?text2,
    if (uiScale != _d.uiScale) 'uiScale': uiScale,
    if (fontSize != _d.fontSize) 'fontSize': fontSize,
    if (fontFamily != _d.fontFamily) 'fontFamily': fontFamily.name,
    if (fontWeight != _d.fontWeight) 'fontWeight': fontWeight.name,
    if (letterSpacing != _d.letterSpacing) 'letterSpacing': letterSpacing,
    if (glowText != _d.glowText) 'glowText': glowText,
    if (density != _d.density) 'density': density.name,
    if (menuSide != _d.menuSide) 'menuSide': menuSide.name,
    if (memberPanel != _d.memberPanel) 'memberPanel': memberPanel.name,
    if (homeStyle != _d.homeStyle) 'homeStyle': homeStyle.name,
    if (cardStyle != _d.cardStyle) 'cardStyle': cardStyle.name,
    if (menuWidth != _d.menuWidth) 'menuWidth': menuWidth,
    if (memberWidth != _d.memberWidth) 'memberWidth': memberWidth,
    if (panelGap != _d.panelGap) 'panelGap': panelGap,
    if (cornerRadius != _d.cornerRadius) 'cornerRadius': cornerRadius,
    if (messageStyle != _d.messageStyle) 'messageStyle': messageStyle.name,
    if (messageFontSize != _d.messageFontSize)
      'messageFontSize': messageFontSize,
    if (messageLineHeight != _d.messageLineHeight)
      'messageLineHeight': messageLineHeight,
    if (showAvatars != _d.showAvatars) 'showAvatars': showAvatars,
    if (showTimes != _d.showTimes) 'showTimes': showTimes,
    if (echoCancellation != _d.echoCancellation)
      'echoCancellation': echoCancellation,
    if (noiseSuppression != _d.noiseSuppression)
      'noiseSuppression': noiseSuppression,
    if (strongNoiseSuppression != _d.strongNoiseSuppression)
      'strongNoiseSuppression': strongNoiseSuppression,
    if (autoGainControl != _d.autoGainControl)
      'autoGainControl': autoGainControl,
    if (avatarShape != _d.avatarShape) 'avatarShape': avatarShape.name,
  };

  factory AppPreferences.fromJson(Map<String, dynamic> v) {
    if (v['version'] != 1) return const AppPreferences();
    final oldPalette = v['palette'];
    final id =
        v['presetId'] ?? (oldPalette == 'midnight' ? 'night' : oldPalette);
    return AppPreferences(
      theme: _pick(v['theme'], AppThemePreference.values, _d.theme),
      reduceMotion: v['reduceMotion'] == true,
      developerMode: v['developerMode'] == true,
      sounds: SoundPreferences.fromJson(v['sounds']),
      presetId: id is String && id.isNotEmpty && id.length <= 32
          ? id
          : _d.presetId,
      accent: _color(v['accent']),
      appBg: _color(v['appBg'] ?? v['background']),
      panel: _color(v['panel']),
      chatBg: _color(v['chatBg']),
      text: _color(v['text']),
      text2: _color(v['text2']),
      uiScale: _num(v['uiScale'] ?? v['textScale'], 0.8, 1.3, _d.uiScale),
      fontSize: _num(v['fontSize'], 12, 18, _d.fontSize),
      fontFamily: _pick(v['fontFamily'], FontChoice.values, _d.fontFamily),
      fontWeight: _pick(
        v['fontWeight'],
        FontWeightChoice.values,
        _d.fontWeight,
      ),
      letterSpacing: _num(v['letterSpacing'], 0, 2, _d.letterSpacing),
      glowText: v['glowText'] == true,
      density: _pick(
        v['density'] ?? (v['compact'] == true ? 'compact' : null),
        DensityChoice.values,
        _d.density,
      ),
      menuSide: _pick(v['menuSide'], MenuSide.values, _d.menuSide),
      memberPanel: _pick(
        v['memberPanel'] ?? (v['showMembers'] == false ? 'hidden' : null),
        MemberPanelMode.values,
        _d.memberPanel,
      ),
      homeStyle: _pick(v['homeStyle'], HomeStyle.values, _d.homeStyle),
      cardStyle: _pick(v['cardStyle'], CardStyle.values, _d.cardStyle),
      menuWidth: _num(v['menuWidth'], 180, 320, _d.menuWidth),
      memberWidth: _num(v['memberWidth'], 200, 360, _d.memberWidth),
      panelGap: _num(v['panelGap'], 0, 24, _d.panelGap),
      cornerRadius: _num(v['cornerRadius'], 0, 28, _d.cornerRadius),
      messageStyle: _pick(
        v['messageStyle'],
        MessageStyle.values,
        _d.messageStyle,
      ),
      messageFontSize: _num(v['messageFontSize'], 11, 18, _d.messageFontSize),
      messageLineHeight: _num(
        v['messageLineHeight'],
        1.2,
        2.0,
        _d.messageLineHeight,
      ),
      showAvatars: v['showAvatars'] != false,
      showTimes: v['showTimes'] != false,
      avatarShape: _pick(v['avatarShape'], AvatarShape.values, _d.avatarShape),
      echoCancellation: v['echoCancellation'] is bool
          ? v['echoCancellation'] as bool
          : _d.echoCancellation,
      noiseSuppression: v['noiseSuppression'] is bool
          ? v['noiseSuppression'] as bool
          : _d.noiseSuppression,
      strongNoiseSuppression: v['strongNoiseSuppression'] is bool
          ? v['strongNoiseSuppression'] as bool
          : _d.strongNoiseSuppression,
      autoGainControl: v['autoGainControl'] is bool
          ? v['autoGainControl'] as bool
          : _d.autoGainControl,
    );
  }

  static double _num(Object? value, double min, double max, double fallback) {
    if (value is num) {
      final n = value.toDouble();
      if (n.isFinite) return n.clamp(min, max).toDouble();
    }
    return fallback;
  }

  static T _pick<T extends Enum>(Object? value, List<T> values, T fallback) {
    if (value is String) {
      for (final item in values) {
        if (item.name == value) return item;
      }
    }
    return fallback;
  }

  static int? _color(Object? value) =>
      value is int && value >= 0 && value <= 0xFFFFFFFF ? value : null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppPreferences && listEquals(_fields, other._fields);

  @override
  int get hashCode => Object.hashAll(_fields);

  List<Object?> get _fields => [
    theme,
    reduceMotion,
    developerMode,
    presetId,
    accent,
    appBg,
    panel,
    chatBg,
    text,
    text2,
    uiScale,
    fontSize,
    fontFamily,
    fontWeight,
    letterSpacing,
    glowText,
    density,
    menuSide,
    memberPanel,
    homeStyle,
    cardStyle,
    menuWidth,
    memberWidth,
    panelGap,
    cornerRadius,
    messageStyle,
    messageFontSize,
    messageLineHeight,
    showAvatars,
    showTimes,
    avatarShape,
    noiseSuppression,
    strongNoiseSuppression,
    echoCancellation,
    autoGainControl,
    sounds,
  ];
}
