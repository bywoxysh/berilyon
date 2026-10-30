import '../../profile/views/image_editor_dialog.dart';
import '../../appearance/views/appearance_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../data/models/person.dart';
import '../../../ui/core/avatar.dart';
import '../../profile/view_models/profile_view_model.dart';
import '../view_models/preferences_view_model.dart';
import '../view_models/update_view_model.dart';
import 'update_settings.dart';

class SettingsDialog extends StatefulWidget {
  const SettingsDialog({
    super.key,
    required this.model,
    this.updates,
    this.profileModel,
    this.onLogout,
    this.initialTab,
  });

  final PreferencesViewModel model;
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

  bool _appSounds = true;
  bool _callSounds = true;
  bool _messageSounds = true;
  bool _roomSounds = true;
  double _volume = 1.0;

  String _selectedMic = 'Sistem varsayılanı';
  String _selectedSpeaker = 'Sistem varsayılanı';
  String _selectedCamera = 'Sistem varsayılanı';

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
          backgroundColor: const Color(0xff16171b),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xff27282e)),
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
                      ? const Color(0xff252732)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _activeTab == i
                        ? const Color(0xff8e75ff).withValues(alpha: 0.5)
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

    final tagText =
        '${_nameController.text.isNotEmpty ? _nameController.text : person.name}#${_discriminatorController.text.isNotEmpty ? _discriminatorController.text : person.discriminator}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Avatar(person: person, size: 72),
            const SizedBox(width: 16),
            ElevatedButton(
              onPressed: model?.busy == true
                  ? null
                  : () => model?.pickImage(
                      edit: (bytes) => showImageEditor(context, bytes),
                    ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff252731),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
              ),
              child: const Text('Fotoğraf değiştir'),
            ),
            const SizedBox(width: 12),
            TextButton(
              onPressed: model?.busy == true ? null : model?.removeImage,
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xff949ba4),
              ),
              child: const Text('Kaldır'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xff1e1f26),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xff27282e)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Arkadaş etiketin',
                    style: TextStyle(color: Color(0xff949ba4), fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tagText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(
                  Icons.copy_rounded,
                  color: Color(0xff949ba4),
                  size: 20,
                ),
                onPressed: () =>
                    _copyToClipboard(tagText, 'Etiket panoya kopyalandı.'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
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
            const SizedBox(width: 12),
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
        const SizedBox(height: 4),
        const Text(
          'Ad 3–32 harf, rakam veya alt çizgi içerebilir ve harfle başlamalıdır. Numara dört hanelidir. Aynı ad ve numara başka bir hesapta kullanılamaz.',
          style: TextStyle(color: Color(0xff949ba4), fontSize: 12),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xff1e1f26),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xff27282e)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Kullanıcı ID',
                      style: TextStyle(color: Color(0xff949ba4), fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      person.id,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontFamily: 'monospace',
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.copy_rounded,
                  color: Color(0xff949ba4),
                  size: 20,
                ),
                onPressed: () =>
                    _copyToClipboard(person.id, 'Kullanıcı ID kopyalandı.'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          "ID'n değişmez. Etiketinle veya ID'nle arkadaş eklenebilirsin.",
          style: TextStyle(color: Color(0xff949ba4), fontSize: 12),
        ),
        const SizedBox(height: 16),
        _buildReadOnlyField(
          label: 'Giriş kullanıcı adı',
          value: person.username,
        ),
        const SizedBox(height: 16),
        _buildInputField(
          label: 'Görünen ad',
          controller: _nameController,
          maxLength: 60,
        ),
        const SizedBox(height: 16),
        _buildInputField(
          label: 'Hakkımda',
          controller: _bioController,
          maxLength: 500,
          minLines: 3,
          maxLines: 5,
        ),
        const SizedBox(height: 16),
        const Text(
          'Profil rengi',
          style: TextStyle(color: Color(0xff949ba4), fontSize: 12),
        ),
        const SizedBox(height: 8),
        Container(
          width: 80,
          height: 32,
          decoration: BoxDecoration(
            color: const Color(0xff2b18d9),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.white24),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'PNG, JPEG, WebP veya GIF · En fazla 10 MB. Fotoğrafı kırpıp ayarlayabilirsin; GIF hareketli kalır (sunucu destekliyorsa).',
          style: TextStyle(color: Color(0xff949ba4), fontSize: 12),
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
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OutlinedButton(
              onPressed: model?.busy == true
                  ? null
                  : () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xff949ba4),
                side: const BorderSide(color: Color(0xff27282e)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Vazgeç'),
            ),
            const SizedBox(width: 12),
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
                backgroundColor: const Color(0xff8e75ff),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAppearanceTab() => AppearanceSettings(model: widget.model);

  Widget _buildAudioVideoTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Aygıt isimleri görünmüyorsa mikrofon izni ver. Görüşme sırasında seçim hemen uygulanır.',
          style: TextStyle(color: Color(0xff949ba4), fontSize: 13),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () {},
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff21232b),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: 0,
            ),
            child: const Text('Mikrofon iznini kontrol et'),
          ),
        ),
        const SizedBox(height: 20),
        _buildDropdownSetting(
          label: 'Mikrofon',
          value: _selectedMic,
          items: const [
            'Sistem varsayılanı',
            'Dahili Mikrofon',
            'Harici Kulaklık',
          ],
          onChanged: (v) => setState(() => _selectedMic = v ?? _selectedMic),
        ),
        const SizedBox(height: 16),
        _buildDropdownSetting(
          label: 'Hoparlör',
          value: _selectedSpeaker,
          items: const [
            'Sistem varsayılanı',
            'Hoparlör',
            'Kulaklık (Audio Out)',
          ],
          onChanged: (v) =>
              setState(() => _selectedSpeaker = v ?? _selectedSpeaker),
        ),
        const SizedBox(height: 16),
        _buildDropdownSetting(
          label: 'Kamera',
          value: _selectedCamera,
          items: const ['Sistem varsayılanı', 'Webcam HD', 'Sanal Kamera'],
          onChanged: (v) =>
              setState(() => _selectedCamera = v ?? _selectedCamera),
        ),
      ],
    );
  }

  Widget _buildDropdownSetting({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xff949ba4), fontSize: 13),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: const Color(0xff1e1f26),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xff27282e)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              dropdownColor: const Color(0xff1e1f26),
              isExpanded: true,
              icon: const Icon(
                Icons.keyboard_arrow_down,
                color: Color(0xff949ba4),
              ),
              style: const TextStyle(color: Colors.white, fontSize: 14),
              items: items
                  .map((i) => DropdownMenuItem(value: i, child: Text(i)))
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSoundsTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Arama, mesaj ve görüşme seslerini kendine göre ayarla. Bu tercihler bu cihazda saklanır.',
          style: TextStyle(color: Color(0xff949ba4), fontSize: 13),
        ),
        const SizedBox(height: 20),
        _buildCheckboxTile(
          title: 'Uygulama sesleri',
          value: _appSounds,
          onChanged: (v) => setState(() => _appSounds = v),
        ),
        _buildCheckboxTile(
          title: 'Gelen ve giden arama sesi',
          value: _callSounds,
          onChanged: (v) => setState(() => _callSounds = v),
        ),
        _buildCheckboxTile(
          title: 'Yeni mesaj sesi',
          value: _messageSounds,
          onChanged: (v) => setState(() => _messageSounds = v),
        ),
        _buildCheckboxTile(
          title:
              'Görüşmeye katılma, ayrılma, mikrofon, kamera ve yayın sesleri',
          value: _roomSounds,
          onChanged: (v) => setState(() => _roomSounds = v),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Bildirim ses seviyesi · %${(_volume * 100).round()}',
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: const Color(0xff8e75ff),
            inactiveTrackColor: const Color(0xff27282e),
            thumbColor: const Color(0xff8e75ff),
            overlayColor: const Color(0xff8e75ff).withValues(alpha: 0.2),
            trackHeight: 4,
          ),
          child: Slider(
            value: _volume,
            min: 0.0,
            max: 1.0,
            onChanged: (v) => setState(() => _volume = v),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            ElevatedButton(
              onPressed: () {},
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff21232b),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
              ),
              child: const Text('Arama sesini dene'),
            ),
            const SizedBox(width: 12),
            ElevatedButton(
              onPressed: () {},
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff21232b),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
              ),
              child: const Text('Mesaj sesini dene'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCheckboxTile({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => onChanged(!value),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: value ? const Color(0xff8e75ff) : Colors.transparent,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: value
                      ? const Color(0xff8e75ff)
                      : const Color(0xff4a4d5a),
                  width: 1.5,
                ),
              ),
              child: value
                  ? const Icon(Icons.check, size: 16, color: Colors.white)
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'QubeCord Özel Beta',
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
          style: const TextStyle(color: Color(0xff949ba4), fontSize: 12),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          maxLength: maxLength,
          minLines: minLines,
          maxLines: maxLines,
          keyboardType: keyboardType,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: const Color(0xff1e1f26),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xff27282e)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xff8e75ff)),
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
          style: const TextStyle(color: Color(0xff949ba4), fontSize: 12),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xff18191f),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xff27282e)),
          ),
          child: Text(
            value,
            style: const TextStyle(color: Color(0xff949ba4), fontSize: 14),
          ),
        ),
      ],
    );
  }
}
