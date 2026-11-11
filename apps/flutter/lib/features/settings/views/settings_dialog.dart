import '../../profile/views/image_editor_dialog.dart';
import '../../profile/views/profile_card.dart';
import '../../appearance/views/appearance_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../data/models/person.dart';
import '../../../ui/core/theme/berilyon_style.dart';
import '../../profile/view_models/profile_view_model.dart';
import '../view_models/preferences_view_model.dart';
import '../view_models/update_view_model.dart';
import 'update_settings.dart';
import 'device_settings.dart';
import 'sound_settings.dart';
import '../../../data/repositories/notification_sounds.dart';
import '../view_models/devices_view_model.dart';

class SettingsDialog extends StatefulWidget {
  const SettingsDialog({
    super.key,
    required this.model,
    this.devices,
    this.sounds,
    this.updates,
    this.profileModel,
    this.onLogout,
    this.initialTab,
  });

  final PreferencesViewModel model;
  final DevicesViewModel? devices;
  final NotificationSounds? sounds;
  final UpdateViewModel? updates;
  final ProfileViewModel? profileModel;
  final VoidCallback? onLogout;
  final int? initialTab;

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late int _activeTab;

  late final TextEditingController _nameController;
  late final TextEditingController _bioController;
  late final TextEditingController _usernameController;
  late final TextEditingController _discriminatorController;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab ?? (widget.profileModel != null ? 0 : 4);

    final person = widget.profileModel?.person;
    _nameController = TextEditingController(text: person?.name ?? '');
    _bioController = TextEditingController(text: person?.bio ?? '');
    _usernameController = TextEditingController(text: person?.username ?? '');
    _discriminatorController = TextEditingController(
      text: person?.discriminator ?? '0001',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _usernameController.dispose();
    _discriminatorController.dispose();
    super.dispose();
  }

  void _copyToClipboard(String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.model,
        if (widget.profileModel != null) widget.profileModel!,
      ]),
      builder: (context, _) {
        final screenWidth = MediaQuery.sizeOf(context).width;
        final isCompact = screenWidth < 720;

        return Dialog(
          backgroundColor: BerilyonStyle.of(context).panel,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: BerilyonStyle.of(context).border),
          ),
          child: Container(
            width: isCompact ? double.infinity : 680,
            constraints: const BoxConstraints(maxHeight: 740),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context),
                const SizedBox(height: 16),
                _buildTabs(),
                const SizedBox(height: 16),
                Expanded(
                  child: SingleChildScrollView(child: _buildTabContent()),
                ),
                if (widget.model.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      widget.model.error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 13,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Ayarlar',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close, color: Color(0xff949ba4), size: 20),
          splashRadius: 18,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _buildTabs() {
    const tabs = ['Profilim', 'Görünüm', 'Ses ve kamera', 'Sesler', 'Uygulama'];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < tabs.length; i++) ...[
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => setState(() => _activeTab = i),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: _activeTab == i
                      ? BerilyonStyle.of(context).panelAlt
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _activeTab == i
                        ? BerilyonStyle.of(context).accent.withValues(alpha: 0.5)
                        : Colors.transparent,
                  ),
                ),
                child: Text(
                  tabs[i],
                  style: TextStyle(
                    color: _activeTab == i
                        ? Colors.white
                        : const Color(0xff949ba4),
                    fontSize: 14,
                    fontWeight: _activeTab == i
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ),
            ),
            if (i < tabs.length - 1) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildTabContent() {
    switch (_activeTab) {
      case 0:
        return _buildProfileTab();
      case 1:
        return _buildAppearanceTab();
      case 2:
        return _buildAudioVideoTab();
      case 3:
        return _buildSoundsTab();
      case 4:
      default:
        return _buildAppTab();
    }
  }

  Widget _buildProfileTab() {
    final model = widget.profileModel;
    final person =
        model?.preview ??
        Person(
          id: '9681a46e-c7a7-42ab-ac50-1a5c288a3028',
          handle: 'kehiron',
          username: 'kehiron',
          discriminator: '0001',
          tag: 'Kehiron#0001',
          name: 'Kehiron',
          bio: '',
          color: '#2b18d9',
        );
    final busy = model?.busy == true;
    final tagText =
        '${_usernameController.text.isNotEmpty ? _usernameController.text : person.username}#${_discriminatorController.text.isNotEmpty ? _discriminatorController.text : person.discriminator}';
    final joined = person.joinedAt;

    // Bütün sayfa tek profil kartıdır: banner kalemi, avatar menüsü, yazılabilir
    // isim hapı, Hakkımda, etiket ve kimlik kutuları, altta Vazgeç / Kaydet.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProfileCard(
          person: person,
          online: true,
          glow: false,
          nameController: _nameController,
          onEditBanner: busy
              ? null
              : () => model?.pickBanner(
                  edit: (bytes) => showImageEditor(
                    context,
                    bytes,
                    aspect: 3,
                    outputWidth: 1200,
                    title: 'Banner Düzenle',
                    subtitle: 'Profil banner’ını kırp, yakınlaştır ve ayarla.',
                  ),
                ),
          onRemoveBanner: model?.hasBanner == true && !busy
              ? model?.removeBanner
              : null,
          onEditAvatar: busy
              ? null
              : () => model?.pickImage(
                  edit: (bytes) => showImageEditor(
                    context,
                    bytes,
                    aspect: 1,
                    outputWidth: 512,
                    title: 'Profil Resmi Düzenle',
                  ),
                ),
          onRemoveAvatar: model?.hasImage == true && !busy
              ? model?.removeImage
              : null,
          children: [
            ProfileTextPanel(
              title: 'Hakkımda',
              icon: Icons.info_outline,
              controller: _bioController,
              hint: 'Kendinden bahset…',
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (joined != null) ...[
                  Expanded(
                    child: ProfileStatTile(
                      icon: Icons.calendar_today_outlined,
                      label: 'Katılım Tarihi',
                      value: formatProfileDate(joined),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: ProfileStatTile(
                    icon: Icons.tag,
                    label: 'Arkadaş etiketin',
                    value: tagText,
                    onTap: () =>
                        _copyToClipboard(tagText, 'Etiket panoya kopyalandı.'),
                    tapTooltip: 'Etiketi kopyala',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ProfileTagPanel(
              username: _usernameController,
              discriminator: _discriminatorController,
              hint:
                  'Ad 3–32 harf, rakam veya alt çizgi içerebilir ve harfle başlamalıdır. '
                  'Numara dört hanelidir. Aynı ad ve numara başka bir hesapta kullanılamaz.',
            ),
            const SizedBox(height: 12),
            const SizedBox(height: 10),
            Text(
              'PNG, JPEG, WebP veya GIF · En fazla 10 MB. Fotoğrafı kırpıp '
              'ayarlayabilirsin; GIF hareketli kalır (sunucu destekliyorsa).',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 12,
              ),
            ),
            if (model?.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  model!.error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 13,
                  ),
                ),
              ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: busy ? null : () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: const BorderSide(color: Color(0x55ffffff)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                  ),
                  child: const Text('Vazgeç'),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (model == null) {
                            Navigator.of(context).pop();
                            return;
                          }
                          final saved = await model.save(
                            name: _nameController.text,
                            bio: _bioController.text,
                            username: _usernameController.text,
                            discriminator: _discriminatorController.text,
                          );
                          if (mounted && saved) {
                            Navigator.of(context).pop();
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: BerilyonStyle.of(context).accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 14,
                    ),
                  ),
                  child: const Text('Kaydet'),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAppearanceTab() => AppearanceSettings(model: widget.model);

  Widget _buildAudioVideoTab() {
    final model = widget.devices;
    return model == null
        ? Text('Aygıt servisi bu ortamda kullanılamıyor.')
        : DeviceSettings(model: model, preferences: widget.model);
  }

  Widget _buildSoundsTab() => Theme(
    // The settings dialog uses a dark surface even with a light app theme.
    data: ThemeData(
      useMaterial3: true,
      fontFamily: 'BerilyonSans',
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff8e75ff),
        brightness: Brightness.dark,
      ),
    ),
    child: SoundSettings(model: widget.model, sounds: widget.sounds),
  );

  Widget _buildAppTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Berilyon Özel Beta',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Hesabınla giriş yap, arkadaşlarınla konuş ve gruplarına katıl.',
          style: TextStyle(color: Color(0xff949ba4), fontSize: 13),
        ),
        const SizedBox(height: 6),
        const Text(
          'Tarayıcı arayüzünün yeni sürümü sayfayı yeniden açtığında yüklenir.',
          style: TextStyle(color: Color(0xff949ba4), fontSize: 13),
        ),
        const SizedBox(height: 20),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeTrackColor: const Color(0xff8e75ff),
          title: const Text(
            'Hareketi azalt',
            style: TextStyle(color: Colors.white),
          ),
          subtitle: const Text(
            'Arayüz geçişlerindeki animasyonları azaltır.',
            style: TextStyle(color: Color(0xff949ba4)),
          ),
          value: widget.model.value.reduceMotion,
          onChanged: widget.model.setReduceMotion,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeTrackColor: const Color(0xff8e75ff),
          title: const Text(
            'Geliştirici modu',
            style: TextStyle(color: Colors.white),
          ),
          subtitle: const Text(
            'Kullanıcılara sağ tıklayarak kullanıcı ID’sini kopyalamanı sağlar.',
            style: TextStyle(color: Color(0xff949ba4)),
          ),
          value: widget.model.value.developerMode,
          onChanged: widget.model.setDeveloperMode,
        ),
        if (widget.updates != null) ...[
          const Divider(color: Color(0xff27282e), height: 32),
          UpdateSettings(model: widget.updates!),
        ],
        const SizedBox(height: 28),
        if (widget.onLogout != null)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onLogout?.call();
              },
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Oturumu kapat'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xffda373c),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
              ),
            ),
          ),
      ],
    );
  }
}
