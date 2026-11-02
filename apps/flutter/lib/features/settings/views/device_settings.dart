import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../data/models/media_device.dart';
import '../view_models/devices_view_model.dart';
import '../view_models/preferences_view_model.dart';

class DeviceSettings extends StatefulWidget {
  const DeviceSettings({super.key, required this.model, this.preferences});
  final DevicesViewModel model;
  final PreferencesViewModel? preferences;
  @override
  State<DeviceSettings> createState() => _DeviceSettingsState();
}

class _DeviceSettingsState extends State<DeviceSettings> {
  @override
  void initState() {
    super.initState();
    widget.model.refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) {
      final model = widget.model;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.preferences case final preferences?)
            ListenableBuilder(
              listenable: preferences,
              builder: (context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    title: const Text('Akıllı gürültü azaltma'),
                    subtitle: const Text(
                      'Windows ve webde RNNoise ile klavye, tıklama ve ortam seslerini cihazında azaltır. Diğer platformlarda standart filtre kullanılır.',
                    ),
                    value: preferences.value.noiseSuppression,
                    onChanged: (value) => preferences.update(
                      (p) => p.copyWith(noiseSuppression: value),
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Yankı engelleme'),
                    subtitle: const Text(
                      'Hoparlörden çıkan sesin mikrofona geri dönmesini azaltır. Karşı taraf kendi sesini geri duyuyorsa aç.',
                    ),
                    value: preferences.value.echoCancellation,
                    onChanged: (value) => preferences.update(
                      (p) => p.copyWith(echoCancellation: value),
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Otomatik mikrofon kazancı'),
                    subtitle: const Text(
                      'Kısık mikrofonu yükseltir; klavye ve fare seslerini de artırabilir.',
                    ),
                    value: preferences.value.autoGainControl,
                    onChanged: (value) => preferences.update(
                      (p) => p.copyWith(autoGainControl: value),
                    ),
                  ),
                  const Text(
                    'Değişiklikler görüşme sırasında da uygulanır; mikrofon kısa süreli yeniden başlatılır. Gürültü ve yankı azaltmanın etkisi aygıta ve platforma bağlıdır.',
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          if (kIsWeb) ...[
            const Text(
              'Gerçek aygıt listesi. Adlar gizliyse mikrofon izni ver. '
              'Kamera adları için ayrıca kamera izni gerekebilir. '
              'Seçimler bu uygulama oturumu boyunca korunur.',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: model.busy ? null : model.requestPermission,
                  icon: const Icon(Icons.mic),
                  label: const Text('Mikrofon izni ver'),
                ),
                OutlinedButton.icon(
                  onPressed: model.busy ? null : model.refresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Aygıtları yenile'),
                ),
              ],
            ),
          ],
          const Text(
            'Mikrofon ve hoparlör otomatik olarak sistem varsayılanını kullanır. '
            'Kamera açıldığında ilk kullanılabilir kamera seçilir. '
            'İstersen aşağıdan başka bir aygıt seçebilirsin.',
          ),
          if (model.busy) const LinearProgressIndicator(),
          if (model.error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                model.error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          for (final kind in MediaDeviceKind.values) ...[
            const SizedBox(height: 16),
            Text(switch (kind) {
              MediaDeviceKind.microphone => 'Mikrofon',
              MediaDeviceKind.speaker => 'Hoparlör / kulaklık',
              MediaDeviceKind.camera => 'Kamera',
            }),
            const SizedBox(height: 6),
            _deviceDropdown(kind),
          ],
        ],
      );
    },
  );

  Widget _deviceDropdown(MediaDeviceKind kind) {
    final model = widget.model;
    final devices = model.devices(kind);
    final supported = model.supportsSelection(kind);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButton<String>(
          key: ValueKey(kind),
          isExpanded: true,
          value: model.selected(kind),
          hint: Text(
            devices.isEmpty
                ? 'Aygıt bulunamadı / izin gerekli'
                : 'Sistem varsayılanı',
          ),
          items: [
            DropdownMenuItem(
              value: MediaDeviceInfo.automaticId,
              child: Text(
                kind == MediaDeviceKind.camera
                    ? 'Otomatik — kullanılabilir kamera'
                    : 'Otomatik — sistem varsayılanı',
              ),
            ),
            for (var i = 0; i < devices.length; i++)
              DropdownMenuItem(
                value: devices[i].id,
                child: Text(
                  devices[i].label.isEmpty
                      ? 'Aygıt ${i + 1} (izin gerekli)'
                      : devices[i].label,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: supported && !model.busy && devices.isNotEmpty
              ? (id) {
                  if (id != null) model.select(kind, id);
                }
              : null,
        ),
        if (!supported)
          const Text(
            'Bu platformda çıkış/giriş seçimi sistem veya tarayıcı ayarlarından yapılır.',
          ),
      ],
    );
  }
}
