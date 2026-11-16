import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../data/models/media_device.dart';
import '../../../data/services/media/noise/voice_filter.dart';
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
  void dispose() {
    widget.model.stopMicTest();
    super.dispose();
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
                    onChanged: (value) {
                      preferences.update(
                        (p) => p.copyWith(noiseSuppression: value),
                      );
                      if (model.isTestingMic) {
                        model.restartMicTest(
                          strongNoiseSuppression:
                              preferences.value.strongNoiseSuppression,
                          noiseSuppression: value,
                          echoCancellation: preferences.value.echoCancellation,
                          autoGainControl: preferences.value.autoGainControl,
                        );
                      }
                    },
                  ),
                  ListTile(
                    title: const Text('Filtre gücü'),
                    subtitle: const Text(
                      'Güçlü mod konuşma aralarındaki fan, dip ses ve tıklama kalıntılarını daha fazla kısar. Kısık kelimeler kaybolursa Dengeli seç.',
                    ),
                    trailing: DropdownButton<bool>(
                      value: preferences.value.strongNoiseSuppression,
                      items: const [
                        DropdownMenuItem(value: false, child: Text('Dengeli')),
                        DropdownMenuItem(value: true, child: Text('Güçlü')),
                      ],
                      onChanged:
                          preferences.value.noiseSuppression &&
                              supportsNeuralVoiceFilter
                          ? (strong) async {
                              if (strong == null) return;
                              await preferences.update(
                                (p) =>
                                    p.copyWith(strongNoiseSuppression: strong),
                              );
                              if (model.isTestingMic) {
                                await model.restartMicTest(
                                  strongNoiseSuppression:
                                      preferences.value.strongNoiseSuppression,
                                  noiseSuppression:
                                      preferences.value.noiseSuppression,
                                  echoCancellation:
                                      preferences.value.echoCancellation,
                                  autoGainControl:
                                      preferences.value.autoGainControl,
                                );
                              }
                            }
                          : null,
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Yankı engelleme'),
                    subtitle: const Text(
                      'Hoparlörden çıkan sesin mikrofona geri dönmesini azaltır. Karşı taraf kendi sesini geri duyuyorsa aç.',
                    ),
                    value: preferences.value.echoCancellation,
                    onChanged: (value) {
                      preferences.update(
                        (p) => p.copyWith(echoCancellation: value),
                      );
                      if (model.isTestingMic) {
                        model.restartMicTest(
                          strongNoiseSuppression:
                              preferences.value.strongNoiseSuppression,
                          echoCancellation: value,
                          noiseSuppression: preferences.value.noiseSuppression,
                          autoGainControl: preferences.value.autoGainControl,
                        );
                      }
                    },
                  ),
                  SwitchListTile(
                    title: const Text('Otomatik mikrofon kazancı'),
                    subtitle: const Text(
                      'Kısık mikrofonu yükseltir; klavye ve fare seslerini de artırabilir.',
                    ),
                    value: preferences.value.autoGainControl,
                    onChanged: (value) {
                      preferences.update(
                        (p) => p.copyWith(autoGainControl: value),
                      );
                      if (model.isTestingMic) {
                        model.restartMicTest(
                          strongNoiseSuppression:
                              preferences.value.strongNoiseSuppression,
                          autoGainControl: value,
                          echoCancellation: preferences.value.echoCancellation,
                          noiseSuppression: preferences.value.noiseSuppression,
                        );
                      }
                    },
                  ),
                  const Text(
                    'Değişiklikler görüşme sırasında da uygulanır; mikrofon kısa süreli yeniden başlatılır. Gürültü ve yankı azaltmanın etkisi aygıta ve platforma bağlıdır.',
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.refresh),
                      label: const Text('Ses ayarlarını yeniden uygula'),
                      onPressed: () async {
                        await preferences.update((p) => p);
                        if (model.isTestingMic) {
                          await model.restartMicTest(
                            strongNoiseSuppression:
                                preferences.value.strongNoiseSuppression,
                            noiseSuppression:
                                preferences.value.noiseSuppression,
                            echoCancellation:
                                preferences.value.echoCancellation,
                            autoGainControl: preferences.value.autoGainControl,
                          );
                        }
                      },
                    ),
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
              ? (id) async {
                  if (id != null) {
                    await model.select(kind, id);
                    if (model.isTestingMic) {
                      await model.restartMicTest(
                        strongNoiseSuppression:
                            widget.preferences?.value.strongNoiseSuppression,
                        echoCancellation:
                            widget.preferences?.value.echoCancellation,
                        noiseSuppression:
                            widget.preferences?.value.noiseSuppression,
                        autoGainControl:
                            widget.preferences?.value.autoGainControl,
                      );
                    }
                  }
                }
              : null,
        ),
        if (!supported)
          const Text(
            'Bu platformda çıkış/giriş seçimi sistem veya tarayıcı ayarlarından yapılır.',
          ),
        if (kind == MediaDeviceKind.microphone) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.mic_external_on, size: 18),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Mikrofon Testi',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed:
                          model.devices(MediaDeviceKind.microphone).isEmpty
                          ? null
                          : () => model.toggleMicTest(
                              strongNoiseSuppression: widget
                                  .preferences
                                  ?.value
                                  .strongNoiseSuppression,
                              echoCancellation:
                                  widget.preferences?.value.echoCancellation ??
                                  true,
                              noiseSuppression:
                                  widget.preferences?.value.noiseSuppression ??
                                  true,
                              autoGainControl:
                                  widget.preferences?.value.autoGainControl ??
                                  false,
                            ),
                      icon: Icon(
                        model.isTestingMic ? Icons.stop : Icons.play_arrow,
                        size: 16,
                      ),
                      label: Text(
                        model.isTestingMic
                            ? 'Testi Durdur'
                            : 'Mikrofonu Test Et',
                      ),
                    ),
                  ],
                ),
                if (model.micTestError case final error?)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (model.voiceDiagnostics case final d?)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text('Ses işleme tanılaması'),
                    children: [
                      SelectableText(
                        '${d.strong ? 'Güçlü' : 'Dengeli'} · rev ${d.revision} · ${d.state}\n'
                        'Giriş ${d.inputDbfs.toStringAsFixed(1)} dBFS · çıkış ${d.outputDbfs.toStringAsFixed(1)} dBFS\n'
                        'VAD ${d.vad.toStringAsFixed(3)} · gate ${d.gateGain.toStringAsFixed(3)} (${d.gateOpen ? 'açık' : 'kısık'})\n'
                        'DSP ${d.successfulBlocks} başarılı / ${d.failedBlocks} başarısız\n'
                        'Desteklenmeyen format ${d.unsupportedFormats} · çalışma hatası ${d.runtimeErrors}\n'
                        'Callback ${d.callbackMicros?.toStringAsFixed(0) ?? 'ölçülemiyor'} µs · ${d.rate} Hz / ${d.channels} kanal'
                        '${d.error == null ? '' : '\n${d.error}'}',
                      ),
                    ],
                  ),
                if (model.isTestingMic) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Text(
                        'Giriş seviyesi:',
                        style: TextStyle(fontSize: 12),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: model.micLevel,
                            minHeight: 8,
                            backgroundColor: Colors.white12,
                            color: model.micLevel > 0.8
                                ? Colors.redAccent
                                : Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${(model.micLevel * 100).toInt()}%',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Kendi sesimi kulaklığa ver (Loopback)',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: model.playbackLoopback,
                    onChanged: model.setPlaybackLoopback,
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
