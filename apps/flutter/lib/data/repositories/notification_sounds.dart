import 'dart:async';

import '../models/sound_preferences.dart';
import '../services/notification_audio.dart';
import 'preferences_repository.dart';

/// Local notification audio, independent of microphone and voice playback.
class NotificationSounds {
  NotificationSounds(this._preferences, this._audio) {
    _preferences.addListener(_settingsChanged);
  }

  final PreferencesRepository _preferences;
  final NotificationAudio _audio;
  String? _incomingId, _outgoingId;
  bool _connected = false, _deafened = false, _closed = false;
  SoundPreferences? _ringSettings;
  NotificationCue? _ringCue;
  SoundPreferences get settings => _preferences.value.sounds;

  bool _doNotDisturb = false;
  void setDoNotDisturb(bool value) {
    if (_doNotDisturb == value) return;
    _doNotDisturb = value;
    _settingsChanged();
  }

  void message() => _play(NotificationCue.message);

  void updateCall({
    String? incomingId,
    String? outgoingId,
    required bool connected,
    required bool deafened,
  }) {
    if (_closed) return;
    final wasConnected = _connected;
    _incomingId = incomingId;
    _outgoingId = outgoingId;
    _connected = connected;
    _deafened = deafened;
    _settingsChanged();
    if (connected != wasConnected) {
      _play(connected ? NotificationCue.callJoined : NotificationCue.callLeft);
    }
  }

  void _play(NotificationCue cue) {
    if (_closed || _deafened || _doNotDisturb || !settings.allows(cue)) return;
    unawaited(
      _audio
          .play(cue, settings.tone, settings.volume)
          .catchError((Object _) {}),
    );
  }

  void _settingsChanged() {
    if (_closed) return;
    final cue = _incomingId != null
        ? NotificationCue.incomingCall
        : _outgoingId != null
        ? NotificationCue.outgoingCall
        : null;
    final next =
        !_deafened && !_doNotDisturb && cue != null && settings.allows(cue)
        ? settings
        : null;
    final nextCue = next == null ? null : cue;
    if (_ringSettings == next && _ringCue == nextCue) return;
    _ringSettings = next;
    _ringCue = nextCue;
    unawaited(
      (next == null
              ? _audio.stop()
              : _audio.ring(next.tone, next.volume, cue: nextCue!))
          .catchError((Object _) {}),
    );
  }

  Future<bool> preview(NotificationCue cue) async {
    if (_closed || !settings.allows(cue)) return false;
    try {
      await _audio.play(cue, settings.tone, settings.volume);
      return true;
    } catch (_) {
      return false;
    }
  }

  void reset() {
    _incomingId = null;
    _outgoingId = null;
    _doNotDisturb = false;
    _connected = false;
    _deafened = false;
    _settingsChanged();
  }

  void dispose() {
    if (_closed) return;
    _closed = true;
    _preferences.removeListener(_settingsChanged);
    unawaited(_audio.dispose().catchError((Object _) {}));
  }
}
