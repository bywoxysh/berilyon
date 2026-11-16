import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:livekit_client/livekit_client.dart';

import '../../../core/config/service_config.dart';
import '../../models/media_participant.dart';
import '../../models/call.dart';
import '../../models/app_preferences.dart';
import '../../models/media_device.dart';
import '../../models/stream_quality.dart';
import 'media_service.dart';
import 'noise/voice_filter.dart';
import 'noise/voice_filter_diagnostics.dart';
import 'noise/audio_preference_controller.dart';
import 'noise/voice_capture_options.dart';
import 'noise/microphone_control.dart';
import 'livekit_devices_service.dart';
import 'participant_volume.dart';
import 'participant_identity.dart';

class LiveKitMediaService extends MediaService {
  LiveKitMediaService(
    this.config, {
    this.devices,
    this.audioPreferences = const AppPreferences(),
    this.initialParticipantVolumes = const {},
    this.prepareDevices,
    Room Function(RoomOptions)? roomFactory,
  }) : _roomFactory = roomFactory ?? ((options) => Room(roomOptions: options)) {
    _audioPolicy = AudioPreferenceController(
      audioPreferences,
      _applyAudioPreferences,
    );
    _audioPolicy.addListener(_audioPolicyChanged);
  }
  final Room Function(RoomOptions) _roomFactory;
  late final AudioPreferenceController _audioPolicy;
  AppPreferences? get appliedAudioPreferences => _audioPolicy.applied;
  int? get appliedAudioRevision =>
      _audioPolicy.applied == null ? null : _audioPolicy.appliedRevision;
  int get requestedAudioRevision => _audioPolicy.revision;
  Future<void> retryAudioPreferences() => _audioPolicy.retry();
  void _audioPolicyChanged() {
    if (_closed) return;
    if (_audioPolicy.error != null) {
      _microphoneError =
          'Ses ayarları uygulanamadı. Aynı ayarlarla yeniden deneyebilirsin.';
    }
    notifyListeners();
  }

  final Future<void> Function()? prepareDevices;
  final Map<String, double> initialParticipantVolumes;
  AppPreferences audioPreferences;

  /// Keep manual mic gain stable instead of lifting quiet background noise.
  static AudioCaptureOptions captureOptions(
    AppPreferences preferences, {
    int revision = 0,
  }) => VoiceCaptureOptions(
    AudioCaptureOptions(
      voiceIsolation: false,
      processor: preferences.noiseSuppression
          ? createVoiceFilter(
              autoGainControl: preferences.autoGainControl,
              strong: preferences.strongNoiseSuppression,
              revision: revision,
            )
          : null,
      echoCancellation: preferences.echoCancellation,
      noiseSuppression:
          preferences.noiseSuppression && !supportsNeuralVoiceFilter,
      autoGainControl: preferences.autoGainControl,
      highPassFilter:
          preferences.noiseSuppression && !supportsNeuralVoiceFilter,
      typingNoiseDetection:
          preferences.noiseSuppression && !supportsNeuralVoiceFilter,
    ),
  );
  final ServiceConfig config;
  final LiveKitDevicesService? devices;
  bool _everConnected = false;
  Room? _room;
  bool _closed = false;
  int _generation = 0;
  final _owned = <LocalTrack>{};
  bool _deafened = false, _microphoneRequested = false;
  AppPreferences? _capturePreferences;
  int _captureRevision = 0;
  VoiceFilterMonitor? _monitor;
  VoiceFilterSnapshot? _lastVoiceDiagnostics;
  VoiceFilterSnapshot? get voiceDiagnostics =>
      _monitor?.diagnostics.value ?? _lastVoiceDiagnostics;
  void _detachMonitor() {
    _lastVoiceDiagnostics =
        _monitor?.diagnostics.value ?? _lastVoiceDiagnostics;
    _monitor?.diagnostics.removeListener(_filterChanged);
    _monitor = null;
  }

  void _watchMicrophone() {
    _detachMonitor();
    final processor = _room?.localParticipant
        ?.getTrackPublicationBySource(TrackSource.microphone)
        ?.track
        ?.processor;
    if (processor is VoiceFilterMonitor) {
      _lastVoiceDiagnostics = null;
      _monitor = processor as VoiceFilterMonitor;
      _monitor!.diagnostics.addListener(_filterChanged);
      _filterChanged();
    }
  }

  void _filterChanged() {
    final monitor = _monitor;
    if (_closed || monitor == null) return;
    final snapshot = monitor.diagnostics.value;
    if (snapshot.error == null) return;
    _detachMonitor();
    _audioPolicy.invalidate(StateError(snapshot.error!));
    _microphoneError =
        'Mikrofon filtresi durdu. Ses ayarlarını yeniden uygulayarak tekrar dene.';
    final room = _room, generation = _generation;
    if (room != null) {
      unawaited(
        serializeMicrophoneUpdate(room, () async {
          if (_closed || generation != _generation) return;
          final local = room.localParticipant;
          if (local != null) await setFilteredMicrophoneEnabled(local, false);
          _owned.removeWhere((t) => t.source == TrackSource.microphone);
          if (!_closed) notifyListeners();
        }).catchError((Object _) {
          if (!_closed) notifyListeners();
        }),
      );
    }
    notifyListeners();
  }

  late final _volumes = ParticipantVolumes(
    () {
      final result = <String, List<RemoteAudioTrack>>{};
      for (final person
          in _room?.remoteParticipants.values ?? <RemoteParticipant>[]) {
        final tracks = result.putIfAbsent(
          mediaPersonId(person.identity),
          () => [],
        );
        for (final pub in person.audioTrackPublications) {
          final track = pub.track;
          if (pub.source == TrackSource.microphone &&
              track is RemoteAudioTrack) {
            tracks.add(track);
          }
        }
      }
      return result;
    },
    maximumVolume: maximumRemoteVoiceVolume,
    initialValues: initialParticipantVolumes,
  );
  String? _playbackError;
  String? _microphoneError;
  @override
  String? get playbackError =>
      _playbackError ?? _microphoneError ?? devices?.error;
  @override
  double participantVolume(String id) => _volumes.volume(id);
  @override
  double get maximumParticipantVolume => maximumRemoteVoiceVolume;
  @override
  Future<void> setParticipantVolume(String id, double volume) async {
    final room = _room;
    if (_closed ||
        room == null ||
        !room.remoteParticipants.values.any(
          (p) => mediaPersonId(p.identity) == id,
        )) {
      return;
    }
    await _volumes.set(id, volume);
    if (_closed) return;
    _playbackError = null;
    notifyListeners();
  }

  @override
  bool get connected => _room?.connectionState == ConnectionState.connected;
  @override
  bool get disconnected =>
      _everConnected && _room?.connectionState == ConnectionState.disconnected;
  @override
  bool get microphone =>
      _room?.localParticipant?.isMicrophoneEnabled() ?? false;
  @override
  bool get camera => _room?.localParticipant?.isCameraEnabled() ?? false;
  @override
  bool get sharing => _room?.localParticipant?.isScreenShareEnabled() ?? false;
  @override
  List<MediaParticipant> get participants {
    final room = _room;
    if (room == null) return const [];
    return List.unmodifiable(
      <Participant>[
        if (room.localParticipant != null) room.localParticipant!,
        ...room.remoteParticipants.values,
      ].map(
        (p) => MediaParticipant(
          id: mediaPersonId(p.identity),
          local: p is LocalParticipant,
          speaking: p.isSpeaking,
          microphone: p.isMicrophoneEnabled(),
          camera: p.isCameraEnabled(),
          videoHandle: p.videoTrackPublications
              .where((t) => t.source == TrackSource.camera && !t.muted)
              .firstOrNull
              ?.track,
          screenHandle: p.videoTrackPublications
              .where(
                (t) => t.source == TrackSource.screenShareVideo && !t.muted,
              )
              .firstOrNull
              ?.track,
        ),
      ),
    );
  }

  @override
  Future<void> connect(MediaAccess access) async {
    config.validateMediaEndpoint(access.endpoint);
    final gen = ++_generation;
    _closed = false;
    _everConnected = false;
    _capturePreferences = audioPreferences;
    _captureRevision = _audioPolicy.revision;
    final room = _roomFactory(
      RoomOptions(
        adaptiveStream: true,
        dynacast: true,
        defaultAudioCaptureOptions: captureOptions(
          audioPreferences,
          revision: _captureRevision,
        ),
      ),
    );
    _room = room;
    room.addListener(_changed);
    try {
      var prepared = true;
      try {
        await prepareDevices?.call();
      } catch (_) {
        prepared = false;
        _microphoneError =
            'Aygıt tercihleri uygulanamadı. Ses ve kamera ayarlarını kontrol et.';
      }
      if (_closed || gen != _generation) return;
      // Configure capture/output defaults before SDK tracks are created.
      await devices?.attach(room);
      if (_closed || gen != _generation) return;
      await room.connect(access.endpoint, access.token);
      if (_closed || gen != _generation) {
        await room.disconnect();
        await room.dispose();
        return;
      }
      final ready = await devices?.attach(room);
      if (_closed || gen != _generation) return;
      // A failed audio endpoint must not tear down incoming audio/video or
      // prevent camera use. Never publish from an unconfirmed fallback input.
      if (prepared &&
          (ready == null || ready.contains(MediaDeviceKind.microphone))) {
        try {
          await setMicrophone(true);
        } catch (_) {
          _microphoneError =
              'Mikrofon açılamadı. Aygıt bağlantısını ve mikrofon iznini kontrol et.';
        }
      }
      if (_closed || gen != _generation) {
        await room.disconnect();
        return;
      }
      _changed();
    } catch (_) {
      await close();
      rethrow;
    }
  }

  @override
  Future<void> updateAudioPreferences(AppPreferences preferences) async {
    audioPreferences = preferences;
    await _audioPolicy.update(preferences);
  }

  Future<bool> _applyAudioPreferences(
    AppPreferences preferences,
    int revision,
  ) async {
    final room = _room, gen = _generation;
    if (room == null || _closed) return false;
    bool current() =>
        !_closed &&
        gen == _generation &&
        identical(room, _room) &&
        revision == _audioPolicy.revision;
    _detachMonitor();
    _owned.removeWhere((t) => t.source == TrackSource.microphone);
    try {
      final publication = await replaceMicrophoneCapture(
        room,
        captureOptions(preferences, revision: revision),
        isCurrent: current,
        shouldEnable: () => _microphoneRequested,
      );
      if (!current()) return false;
      _capturePreferences = preferences;
      _captureRevision = revision;
      if (publication?.track case final track?) _owned.add(track);
      // While muted only defaults are staged; no actual capture is acknowledged.
      if (publication == null) {
        _changed();
        return false;
      }
      _watchMicrophone();
      if (_monitor?.diagnostics.value.error != null) {
        throw StateError('Voice filter failed.');
      }
      _microphoneError = null;
      _changed();
      return true;
    } catch (_) {
      await serializeMicrophoneUpdate(room, () async {
        if (_closed || gen != _generation) return;
        final local = room.localParticipant;
        if (local != null) await setFilteredMicrophoneEnabled(local, false);
      });
      rethrow;
    }
  }

  @override
  Future<void> setMicrophone(bool enabled) async {
    _microphoneRequested = enabled;
    final room = _room, gen = _generation;
    if (room == null || _closed) return;
    _detachMonitor();
    try {
      await _change(
        (p) => serializeMicrophoneUpdate(room, () async {
          if (_closed || gen != _generation) return null;
          if (audioPreferences.noiseSuppression && supportsNeuralVoiceFilter) {
            if (!enabled) {
              _owned.removeWhere((t) => t.source == TrackSource.microphone);
            }
            return setFilteredMicrophoneEnabled(p, enabled);
          }
          return p.setMicrophoneEnabled(enabled);
        }),
      );
      if (_closed || gen != _generation) return;
      if (enabled) {
        _watchMicrophone();
        if (_monitor?.diagnostics.value.error != null) {
          throw StateError('Voice filter failed.');
        }
        if (_capturePreferences case final preferences?) {
          _audioPolicy.confirm(preferences, _captureRevision);
        }
      }
      _microphoneError = null;
      notifyListeners();
    } catch (failure) {
      _audioPolicy.invalidate(failure);
      await serializeMicrophoneUpdate(room, () async {
        if (_closed || gen != _generation) return;
        final local = room.localParticipant;
        if (local != null) await setFilteredMicrophoneEnabled(local, false);
      });
      rethrow;
    }
  }

  @override
  bool get deafened => _deafened;
  @override
  Future<void> setDeafened(bool enabled) async {
    _deafened = enabled;
    await _applyDeafened();
    _changed();
  }

  // Kulaklık kapalıyken gelen ses akışlarını durdurur; sonradan katılanlar da
  // ilk değişiklik bildiriminde durdurulur.
  Future<void> _applyDeafened() async {
    final room = _room;
    if (room == null || _closed) return;
    for (final participant in room.remoteParticipants.values) {
      for (final publication in participant.audioTrackPublications) {
        if (_deafened == publication.enabled) {
          if (_deafened) {
            await publication.disable();
          } else {
            await publication.enable();
          }
        }
      }
    }
  }

  @override
  Future<void> setCamera(bool enabled) =>
      _change((p) => p.setCameraEnabled(enabled));
  @override
  Future<void> setSharing(
    bool enabled, {
    String? sourceId,
    StreamQualityPreset quality = StreamQualityPreset.fhd30,
  }) {
    if (!kIsWeb && enabled) {
      if (defaultTargetPlatform != TargetPlatform.windows) {
        throw UnsupportedError(
          'Screen capture is not configured on this platform.',
        );
      }
      if (sourceId == null || sourceId.isEmpty) {
        throw ArgumentError('Select a screen or window before sharing.');
      }
    }
    final params = VideoParameters(
      dimensions: VideoDimensions(quality.width, quality.height),
      encoding: VideoEncoding(
        maxBitrate: quality.bitrate,
        maxFramerate: quality.fps,
      ),
    );
    return _change(
      (p) => p.setScreenShareEnabled(
        enabled,
        captureScreenAudio: kIsWeb,
        screenShareCaptureOptions: ScreenShareCaptureOptions(
          sourceId: kIsWeb ? null : sourceId,
          captureScreenAudio: kIsWeb,
          params: params,
          maxFrameRate: quality.fps.toDouble(),
        ),
      ),
    );
  }

  Future<void> _change(
    Future<LocalTrackPublication?> Function(LocalParticipant) action,
  ) async {
    final room = _room, gen = _generation;
    final local = room?.localParticipant;
    if (local == null || _closed) return;
    final publication = await action(local);
    final track = publication?.track;
    if (_closed || gen != _generation) {
      if (track != null) {
        await track.stop();
        await track.dispose();
      }
      return;
    }
    if (track != null) {
      if (track.source == TrackSource.microphone ||
          track.source == TrackSource.screenShareVideo) {
        _owned.removeWhere((old) => old.source == track.source);
      }
      _owned.add(track);
    }
    _changed();
  }

  void _changed() {
    if (connected) _everConnected = true;
    if (_deafened && !_closed) unawaited(_applyDeafened());
    if (!_closed) {
      unawaited(
        _volumes.sync().catchError((Object _) {
          if (!_closed) {
            _playbackError =
                'Katılımcının ses seviyesi uygulanamadı. Yeniden dene.';
            notifyListeners();
          }
        }),
      );
    }
    if (!_closed) notifyListeners();
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _detachMonitor();
    _audioPolicy.removeListener(_audioPolicyChanged);
    _audioPolicy.dispose();
    _volumes.close();
    _generation++;
    final room = _room;
    _room = null;
    if (room != null) devices?.detach(room);
    room?.removeListener(_changed);
    for (final track in _owned) {
      try {
        await track.stop();
      } catch (_) {}
    }
    _owned.clear();
    try {
      await room?.disconnect();
    } finally {
      await room?.dispose();
    }
  }
}
