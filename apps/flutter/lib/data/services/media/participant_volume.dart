import 'package:livekit_client/livekit_client.dart';
import 'participant_volume_native.dart'
    if (dart.library.js_interop) 'participant_volume_web.dart'
    as platform;

Future<void> setRemoteVoiceVolume(RemoteAudioTrack track, double volume) =>
    platform.setRemoteVoiceVolume(track, volume);

double get maximumRemoteVoiceVolume => platform.maximumVolume;

/// Serializes local playback changes and reapplies them to replacement tracks.
class ParticipantVolumes {
  ParticipantVolumes(
    this.tracks, {
    this.apply = setRemoteVoiceVolume,
    this.maximumVolume = 1,
    Map<String, double> initialValues = const {},
  }) {
    for (final entry in initialValues.entries) {
      if (entry.value.isFinite && entry.value >= 0 && entry.value <= 2) {
        _values[entry.key] = entry.value.clamp(0, maximumVolume).toDouble();
      }
    }
  }
  final double maximumVolume;
  final Map<String, List<RemoteAudioTrack>> Function() tracks;
  final Future<void> Function(RemoteAudioTrack, double) apply;
  final _values = <String, double>{};
  final _applied = <RemoteAudioTrack, double>{};
  Future<void> _tail = Future.value();
  Future<void>? _sync;
  bool _closed = false;
  bool _resync = false;
  double volume(String id) => _values[id] ?? 1;

  Future<void> _enqueue(Future<void> Function() action) {
    final result = _tail.then((_) async {
      if (!_closed) await action();
    });
    _tail = result.catchError((Object _) {});
    return result;
  }

  Future<void> set(String id, double value) {
    if (!value.isFinite || value < 0 || value > maximumVolume) {
      return Future.error(ArgumentError.value(value, 'volume'));
    }
    return _enqueue(() async {
      final previous = volume(id);
      final current = tracks()[id] ?? const <RemoteAudioTrack>[];
      try {
        for (final track in current) {
          if (_closed) return;
          await apply(track, value);
          if (_closed) return;
          _applied[track] = value;
        }
        _values[id] = value;
      } catch (_) {
        // Do not leave half a participant's tracks at a failed new setting.
        for (final track in current) {
          if (_closed) break;
          try {
            await apply(track, previous);
            _applied[track] = previous;
          } catch (_) {
            _applied.remove(track);
          }
        }
        rethrow;
      }
    });
  }

  Future<void> sync() {
    if (_sync != null) {
      _resync = true;
      return _sync!;
    }
    final pending = _enqueue(() async {
      do {
        _resync = false;
        final current = tracks();
        final live = current.values.expand((t) => t).toSet();
        _applied.removeWhere((track, _) => !live.contains(track));
        for (final entry in current.entries) {
          for (final track in entry.value) {
            if (_closed) return;
            final value = volume(entry.key);
            if (_applied[track] == value) continue;
            await apply(track, value);
            if (_closed) return;
            _applied[track] = value;
          }
        }
      } while (_resync && !_closed);
    });
    _sync = pending;
    return pending.whenComplete(() => _sync = null);
  }

  void close() {
    _closed = true;
    _values.clear();
    _applied.clear();
  }
}
