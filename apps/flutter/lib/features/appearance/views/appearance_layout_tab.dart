import 'package:flutter/material.dart';

import '../../../data/models/app_preferences.dart';
import '../../settings/view_models/preferences_view_model.dart';
import 'setting_controls.dart';

class AppearanceLayoutTab extends StatelessWidget {
  const AppearanceLayoutTab({super.key, required this.model});

  final PreferencesViewModel model;

  @override
  Widget build(BuildContext context) {
    final p = model.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingSection(
          title: 'Panel düzeni',
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final width = box.maxWidth >= 480
                    ? (box.maxWidth - 10) / 2
                    : box.maxWidth;
                Widget cell(Widget child) =>
                    SizedBox(width: width, child: child);
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    cell(
                      SettingDropdown<DensityChoice>(
                        label: 'Görünüm sıklığı',
                        value: p.density,
                        options: const {
                          DensityChoice.compact: 'Sıkı',
                          DensityChoice.normal: 'Normal',
                          DensityChoice.comfortable: 'Rahat',
                        },
                        onChanged: (v) =>
                            model.update((c) => c.copyWith(density: v)),
                      ),
                    ),
                    cell(
                      SettingDropdown<MenuSide>(
                        label: 'Menü konumu',
                        value: p.menuSide,
                        options: const {
                          MenuSide.left: 'Sol',
                          MenuSide.right: 'Sağ',
                        },
                        onChanged: (v) =>
                            model.update((c) => c.copyWith(menuSide: v)),
                      ),
                    ),
                    cell(
                      SettingDropdown<MemberPanelMode>(
                        label: 'Üye paneli',
                        value: p.memberPanel,
                        options: const {
                          MemberPanelMode.auto: 'Ekrana göre göster',
                          MemberPanelMode.always: 'Her zaman göster',
                          MemberPanelMode.hidden: 'Gizle',
                        },
                        onChanged: (v) =>
                            model.update((c) => c.copyWith(memberPanel: v)),
                      ),
                    ),
                    cell(
                      SettingDropdown<HomeStyle>(
                        label: 'Ana sayfa',
                        value: p.homeStyle,
                        options: const {
                          HomeStyle.modern: 'Yeni ana sayfa',
                          HomeStyle.classic: 'Klasik ana sayfa',
                        },
                        onChanged: (v) =>
                            model.update((c) => c.copyWith(homeStyle: v)),
                      ),
                    ),
                    cell(
                      SettingDropdown<CardStyle>(
                        label: 'Kart stili',
                        value: p.cardStyle,
                        options: const {
                          CardStyle.framed: 'Çerçeveli',
                          CardStyle.flat: 'Düz',
                          CardStyle.soft: 'Yumuşak',
                        },
                        onChanged: (v) =>
                            model.update((c) => c.copyWith(cardStyle: v)),
                      ),
                    ),
                  ],
                );
              },
            ),
            SettingSlider(
              label: 'Menü genişliği',
              value: p.menuWidth,
              min: 180,
              max: 320,
              divisions: 14,
              unit: 'px',
              onChanged: (v) => model.update((c) => c.copyWith(menuWidth: v)),
            ),
            SettingSlider(
              label: 'Üye paneli genişliği',
              value: p.memberWidth,
              min: 200,
              max: 360,
              divisions: 16,
              unit: 'px',
              onChanged: (v) => model.update((c) => c.copyWith(memberWidth: v)),
            ),
            SettingSlider(
              label: 'Panel aralığı',
              value: p.panelGap,
              min: 0,
              max: 24,
              divisions: 24,
              unit: 'px',
              onChanged: (v) => model.update((c) => c.copyWith(panelGap: v)),
            ),
            SettingSlider(
              label: 'Köşe yuvarlaklığı',
              value: p.cornerRadius,
              min: 0,
              max: 28,
              divisions: 28,
              unit: 'px',
              onChanged: (v) =>
                  model.update((c) => c.copyWith(cornerRadius: v)),
            ),
          ],
        ),
        const SizedBox(height: 24),
        SettingSection(
          title: 'Sohbet görünümü',
          children: [
            SettingDropdown<MessageStyle>(
              label: 'Mesaj stili',
              value: p.messageStyle,
              options: const {
                MessageStyle.classic: 'Klasik satırlar',
                MessageStyle.bubbles: 'Balonlar',
                MessageStyle.compact: 'Sıkışık',
              },
              onChanged: (v) =>
                  model.update((c) => c.copyWith(messageStyle: v)),
            ),
            SettingSlider(
              label: 'Mesaj yazı boyutu',
              value: p.messageFontSize,
              min: 11,
              max: 18,
              divisions: 7,
              unit: 'px',
              onChanged: (v) =>
                  model.update((c) => c.copyWith(messageFontSize: v)),
            ),
            SettingSlider(
              label: 'Mesaj satır aralığı',
              value: p.messageLineHeight,
              min: 1.2,
              max: 2.0,
              divisions: 16,
              decimals: 2,
              onChanged: (v) =>
                  model.update((c) => c.copyWith(messageLineHeight: v)),
            ),
            SettingCheck(
              label: 'Mesaj avatarlarını göster',
              value: p.showAvatars,
              onChanged: (v) => model.update((c) => c.copyWith(showAvatars: v)),
            ),
            SettingCheck(
              label: 'Mesaj saatlerini göster',
              value: p.showTimes,
              onChanged: (v) => model.update((c) => c.copyWith(showTimes: v)),
            ),
            SettingDropdown<AvatarShape>(
              label: 'Avatar şekli',
              value: p.avatarShape,
              options: const {
                AvatarShape.circle: 'Yuvarlak',
                AvatarShape.rounded: 'Yuvarlatılmış kare',
                AvatarShape.square: 'Kare',
              },
              onChanged: (v) => model.update((c) => c.copyWith(avatarShape: v)),
            ),
          ],
        ),
      ],
    );
  }
}
