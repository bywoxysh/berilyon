import 'package:berilyon_flutter/data/models/sound_preferences.dart';
import 'package:berilyon_flutter/data/services/notification_audio.dart';

class FakeAudio implements NotificationAudio {
  final played = <NotificationCue>[];
  final rings = <({NotificationTone tone, double volume})>[];
  int stops = 0;
  bool closed = false, fail = false;
  @override
  Future<void> play(
    NotificationCue cue,
    NotificationTone tone,
    double volume,
  ) async {
    if (fail) throw StateError('No output device');
    played.add(cue);
  }

  @override
  Future<void> ring(NotificationTone tone, double volume) async {
    rings.add((tone: tone, volume: volume));
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> dispose() async {
    closed = true;
  }
}
