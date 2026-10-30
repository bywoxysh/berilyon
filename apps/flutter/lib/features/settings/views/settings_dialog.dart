import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../ui/core/avatar.dart';
import '../../profile/view_models/profile_view_model.dart';
import '../view_models/preferences_view_model.dart';
import '../view_models/update_view_model.dart';
import 'update_settings.dart';
import 'device_settings.dart';
import '../../appearance/views/appearance_settings.dart';
import '../view_models/devices_view_model.dart';

class SettingsDialog extends StatefulWidget {
  const SettingsDialog({
    super.key,
    required this.model,
    this.devices,
    this.updates,
    this.profileModel,
    this.onLogout,
    this.initialTab,
  });

  final PreferencesViewModel model;
  final DevicesViewModel? devices;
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
        duration: Duration(seconds: 2),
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
          backgroundColor: Theme.of(context).colorScheme.surface,
          insetPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Container(
            width: isCompact ? double.infinity : 680,
            constraints: BoxConstraints(maxHeight: 740),
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context),
                SizedBox(height: 16),
                _buildTabs(),
                SizedBox(height: 16),
                Expanded(
                  child: SingleChildScrollView(child: _buildTabContent()),
                ),
                if (widget.model.error != null)
                  Padding(
                    padding: EdgeInsets.only(top: 8),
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
        Text(
          'Ayarlar',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        IconButton(
          icon: Icon(
            Icons.close,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            size: 20,
          ),
          splashRadius: 18,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _buildTabs() {
    final tabs = ['Profilim', 'Görünüm', 'Ses ve kamera', 'Sesler', 'Uygulama'];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < tabs.length; i++) ...[
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => setState(() => _activeTab = i),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: _activeTab == i
                      ? Theme.of(context).colorScheme.surfaceContainer
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _activeTab == i
                        ? Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: 0.5)
                        : Colors.transparent,
                  ),
                ),
                child: Text(
                  tabs[i],
                  style: TextStyle(
                    color: _activeTab == i
                        ? Theme.of(context).colorScheme.onSurface
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 14,
                    fontWeight: _activeTab == i
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ),
            ),
            if (i < tabs.length - 1) SizedBox(width: 8),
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
    final person = model?.preview;
    if (person == null) return Text('Profil bilgisi yüklenemedi.');

    final tagText =
        '${_nameController.text.isNotEmpty ? _nameController.text : person.name}#${_discriminatorController.text.isNotEmpty ? _discriminatorController.text : person.discriminator}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Avatar(person: person, size: 72),
            SizedBox(width: 16),
            ElevatedButton(
              onPressed: model?.busy == true ? null : model?.pickImage,
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                foregroundColor: Theme.of(context).colorScheme.onSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
              ),
              child: Text('Fotoğraf değiştir'),
            ),
            SizedBox(width: 12),
            TextButton(
              onPressed: model?.busy == true ? null : model?.removeImage,
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              child: Text('Kaldır'),
            ),
          ],
        ),
        SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Arkadaş etiketin',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    tagText,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: Icon(
                  Icons.copy_rounded,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  size: 20,
                ),
                onPressed: () =>
                    _copyToClipboard(tagText, 'Etiket panoya kopyalandı.'),
              ),
            ],
          ),
        ),
        SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildInputField(
                label: 'Etiket kullanıcı adı',
                controller: _usernameController,
                maxLength: 32,
              ),
            ),
            SizedBox(width: 12),
            SizedBox(
              width: 120,
              child: _buildInputField(
                label: 'Etiket numarası',
                controller: _discriminatorController,
                maxLength: 4,
                keyboardType: TextInputType.number,
              ),
            ),
          ],
        ),
        SizedBox(height: 4),
        Text(
          'Ad 3–32 harf, rakam veya alt çizgi içerebilir ve harfle başlamalıdır. Numara dört hanelidir. Aynı ad ve numara başka bir hesapta kullanılamaz.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kullanıcı ID',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      person.id,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 13,
                        fontFamily: 'QubeSans',
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.copy_rounded,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  size: 20,
                ),
                onPressed: () =>
                    _copyToClipboard(person.id, 'Kullanıcı ID kopyalandı.'),
              ),
            ],
          ),
        ),
        SizedBox(height: 4),
        Text(
          "ID'n değişmez. Etiketinle veya ID'nle arkadaş eklenebilirsin.",
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        SizedBox(height: 16),
        _buildReadOnlyField(
          label: 'Giriş kullanıcı adı',
          value: person.username,
        ),
        SizedBox(height: 16),
        _buildInputField(
          label: 'Görünen ad',
          controller: _nameController,
          maxLength: 60,
        ),
        SizedBox(height: 16),
        _buildInputField(
          label: 'Hakkımda',
          controller: _bioController,
          maxLength: 500,
          minLines: 3,
          maxLines: 5,
        ),
        SizedBox(height: 16),
        Text(
          'Profil rengi',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        SizedBox(height: 8),
        Container(
          width: 80,
          height: 32,
          decoration: BoxDecoration(
            color: Color(0xff2b18d9),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.24),
            ),
          ),
        ),
        SizedBox(height: 8),
        Text(
          'PNG, JPEG, WebP, GIF veya AVIF · En fazla 10 MB. Fotoğraf ortadan kare kırpılır; hareketli resmin ilk karesi kullanılır.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        if (model?.error != null)
          Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              model!.error!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 13,
              ),
            ),
          ),
        SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OutlinedButton(
              onPressed: model?.busy == true
                  ? null
                  : () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text('Vazgeç'),
            ),
            SizedBox(width: 12),
            FilledButton(
              onPressed: model?.busy == true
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
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Theme.of(context).colorScheme.onSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text('Kaydet'),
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
        : DeviceSettings(model: model);
  }

  Widget _buildSoundsTab() => const Text(
    'Bildirim sesi özelleştirmeleri bu Flutter sürümünde henüz bağlı değil. '
    'Mikrofon ve hoparlör seçimi için Ses ve kamera sekmesini kullan. '
    'Bu bölüm görüşme sesini açıp kapatmaz.',
  );

  Widget _buildAppTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'QubeCord Özel Beta',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: 8),
        Text(
          'Hesabınla giriş yap, arkadaşlarınla konuş ve gruplarına katıl.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Tarayıcı arayüzünün yeni sürümü sayfayı yeniden açtığında yüklenir.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
          ),
        ),
        SizedBox(height: 20),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeTrackColor: Theme.of(context).colorScheme.primary,
          title: Text(
            'Hareketi azalt',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
          subtitle: Text(
            'Arayüz geçişlerindeki animasyonları azaltır.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          value: widget.model.value.reduceMotion,
          onChanged: widget.model.setReduceMotion,
        ),
        if (widget.updates != null) ...[
          Divider(
            color: Theme.of(context).colorScheme.outlineVariant,
            height: 32,
          ),
          UpdateSettings(model: widget.updates!),
        ],
        SizedBox(height: 28),
        if (widget.onLogout != null)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onLogout?.call();
              },
              icon: Icon(Icons.logout, size: 18),
              label: Text('Oturumu kapat'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xffda373c),
                foregroundColor: Theme.of(context).colorScheme.onSurface,
                padding: EdgeInsets.symmetric(vertical: 14),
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

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    int maxLength = 60,
    int minLines = 1,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        SizedBox(height: 6),
        TextField(
          controller: controller,
          maxLength: maxLength,
          minLines: minLines,
          maxLines: maxLines,
          keyboardType: keyboardType,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 14,
          ),
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: Theme.of(context).colorScheme.surfaceContainer,
            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReadOnlyField({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Text(
            value,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }
}
