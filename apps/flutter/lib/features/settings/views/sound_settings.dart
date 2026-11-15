import 'package:flutter/material.dart';

import '../../../data/models/sound_preferences.dart';
import '../../../data/repositories/notification_sounds.dart';
import '../view_models/preferences_view_model.dart';

class SoundSettings extends StatelessWidget {
  const SoundSettings({super.key, required this.model, this.sounds});
  final PreferencesViewModel model;
  final NotificationSounds? sounds;

  void _update(SoundPreferences value) =>
      model.update((p) => p.copyWith(sounds: value));

  Future<void> _preview(BuildContext context, NotificationCue cue) async {
    final played = await sounds?.preview(cue) ?? false;
    if (!played && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Ses çalınamadı. Sistem ses çıkışını kontrol edip yeniden dene.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = model.value.sounds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Bildirim sesleri', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text(
          'Mesaj ve arama bildirimlerini özelleştir. Tercihlerin bu cihazda saklanır.',
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Bildirim seslerini aç'),
          value: value.enabled,
          onChanged: (enabled) => _update(value.copyWith(enabled: enabled)),
        ),
        const SizedBox(height: 12),
        Text('Ses seviyesi · %${(value.volume * 100).round()}'),
        Slider(
          semanticFormatterCallback: (v) => '%${(v * 100).round()}',
          value: value.volume,
          divisions: 20,
          label: '%${(value.volume * 100).round()}',
          onChanged: value.enabled
              ? (v) => _update(value.copyWith(volume: v))
              : null,
        ),
        DropdownButtonFormField<NotificationTone>(
          initialValue: value.tone,
          decoration: const InputDecoration(labelText: 'Bildirim tonu'),
          items: [
            for (final tone in NotificationTone.values)
              DropdownMenuItem(
                value: tone,
                child: Text(switch (tone) {
                  NotificationTone.classic => 'Klasik',
                  NotificationTone.soft => 'Yumuşak',
                  NotificationTone.bright => 'Parlak',
                }),
              ),
          ],
          onChanged: value.enabled
              ? (tone) {
                  if (tone != null) _update(value.copyWith(tone: tone));
                }
              : null,
        ),
        const SizedBox(height: 20),
        for (final item in [
          (
            cue: NotificationCue.message,
            label: 'Yeni mesaj',
            enabled: value.messages,
          ),
          (
            cue: NotificationCue.incomingCall,
            label: 'Gelen arama',
            enabled: value.incomingCalls,
          ),
          (
            cue: NotificationCue.outgoingCall,
            label: 'Giden arama',
            enabled: value.outgoingCalls,
          ),
          (
            cue: NotificationCue.callJoined,
            label: 'Görüşmeye bağlanma ve ayrılma',
            enabled: value.callEvents,
          ),
        ])
          Row(
            children: [
              Expanded(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.label),
                  value: item.enabled,
                  onChanged: !value.enabled
                      ? null
                      : (enabled) => _update(switch (item.cue) {
                          NotificationCue.message => value.copyWith(
                            messages: enabled,
                          ),
                          NotificationCue.incomingCall => value.copyWith(
                            incomingCalls: enabled,
                          ),
                          NotificationCue.outgoingCall => value.copyWith(
                            outgoingCalls: enabled,
                          ),
                          _ => value.copyWith(callEvents: enabled),
                        }),
                ),
              ),
              IconButton(
                tooltip: '${item.label} sesini dinle',
                icon: const Icon(Icons.play_circle_outline),
                onPressed: sounds != null && value.allows(item.cue)
                    ? () => _preview(context, item.cue)
                    : null,
              ),
            ],
          ),
        const SizedBox(height: 12),
        const Text(
          'Bildirimler sistemin varsayılan ses çıkışından çalınır. Mikrofon ve görüşme hoparlörü için Ses ve kamera sekmesini kullan.',
        ),
      ],
    );
  }
}
