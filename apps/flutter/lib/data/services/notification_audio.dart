import 'package:audioplayers/audioplayers.dart';

import '../models/sound_preferences.dart';

abstract class NotificationAudio {
  Future<void> play(NotificationCue cue, NotificationTone tone, double volume);
  Future<void> ring(
    NotificationTone tone,
    double volume, {
    NotificationCue cue = NotificationCue.incomingCall,
  });
  Future<void> stop();
  Future<void> dispose();
}

class PlayerNotificationAudio implements NotificationAudio {
  AudioPlayer? _effects, _ringtone;
  Future<void> _effectQueue = Future.value(), _ringQueue = Future.value();
  bool _closed = false;

  String _asset(NotificationCue cue, NotificationTone tone) =>
      'audio/notifications/${tone.name}-${cue.name}.wav';

  @override
  Future<void> play(NotificationCue cue, NotificationTone tone, double volume) {
    final next = _effectQueue.then((_) async {
      if (_closed) return;
      final player = _effects ??= AudioPlayer();
      await player.play(AssetSource(_asset(cue, tone)), volume: volume);
    });
    _effectQueue = next.catchError((Object _) {});
    return next;
  }

  @override
  Future<void> ring(
    NotificationTone tone,
    double volume, {
    NotificationCue cue = NotificationCue.incomingCall,
  }) {
    final next = _ringQueue.then((_) async {
      if (_closed) return;
      final player = _ringtone ??= AudioPlayer();
      await player.setReleaseMode(ReleaseMode.loop);
      await player.play(AssetSource(_asset(cue, tone)), volume: volume);
    });
    _ringQueue = next.catchError((Object _) {});
    return next;
  }

  @override
  Future<void> stop() {
    final next = _ringQueue.then((_) async {
      await _ringtone?.stop();
    });
    _ringQueue = next.catchError((Object _) {});
    return next;
  }

  @override
  Future<void> dispose() async {
    _closed = true;
    await Future.wait([_ringQueue, _effectQueue]);
    await Future.wait([
      if (_effects != null) _effects!.dispose(),
      if (_ringtone != null) _ringtone!.dispose(),
    ]);
  }
}
