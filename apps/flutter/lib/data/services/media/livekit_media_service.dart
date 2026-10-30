import 'package:flutter/foundation.dart';

import 'package:livekit_client/livekit_client.dart';

import '../../../core/config/service_config.dart';
import '../../models/media_participant.dart';
import '../../models/call.dart';
import 'media_service.dart';
import 'livekit_devices_service.dart';

class LiveKitMediaService extends MediaService {
  LiveKitMediaService(this.config, {this.devices});
  final ServiceConfig config;
  final LiveKitDevicesService? devices;
  bool _everConnected = false;
  Room? _room;
  bool _closed = false;
  int _generation = 0;
  final _owned = <LocalTrack>{};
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
          id: p.identity,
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
    final room = Room(
      roomOptions: const RoomOptions(
        adaptiveStream: true,
        dynacast: true,
        defaultAudioCaptureOptions: AudioCaptureOptions(
          echoCancellation: true,
          noiseSuppression: true,
          autoGainControl: true,
        ),
      ),
    );
    _room = room;
    room.addListener(_changed);
    try {
      await room.connect(access.endpoint, access.token);
      if (_closed || gen != _generation) {
        await room.disconnect();
        await room.dispose();
        return;
      }
      await devices?.attach(room);
      if (_closed || gen != _generation) return;
      await setMicrophone(true);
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
  Future<void> setMicrophone(bool enabled) =>
      _change((p) => p.setMicrophoneEnabled(enabled));
  @override
  Future<void> setCamera(bool enabled) =>
      _change((p) => p.setCameraEnabled(enabled));
  @override
  Future<void> setSharing(bool enabled) {
    if (!kIsWeb && enabled) {
      throw UnsupportedError(
        'Native screen capture requires the platform picker integration.',
      );
    }
    return _change(
      (p) => p.setScreenShareEnabled(enabled, captureScreenAudio: false),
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
    if (track != null) _owned.add(track);
    _changed();
  }

  void _changed() {
    if (connected) _everConnected = true;
    if (!_closed) notifyListeners();
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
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
