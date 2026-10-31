import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:livekit_client/livekit_client.dart';

bool get supported => Platform.isWindows;
TrackProcessor<AudioProcessorOptions>? create({bool autoGainControl = false}) =>
    supported ? WindowsVoiceFilter() : null;

class WindowsVoiceFilter extends TrackProcessor<AudioProcessorOptions> {
  static const _channel = MethodChannel('qubecord/voice_filter');
  String? _trackId;
  @override
  String get name => 'QubeCord RNNoise';
  @override
  MediaStreamTrack? get processedTrack => null; // In-place capture processing.
  @override
  Future<void> init(AudioProcessorOptions options) async {
    await destroy();
    final id = options.track.id;
    if (id == null) throw StateError('Microphone track has no identity.');
    await _channel.invokeMethod<void>('enable', id);
    _trackId = id;
  }

  @override
  Future<void> restart(AudioProcessorOptions options) => init(options);
  @override
  Future<void> destroy() async {
    final id = _trackId;
    _trackId = null;
    if (id != null) await _channel.invokeMethod<void>('disable', id);
  }

  @override
  Future<void> onPublish(Room room) async {}
  @override
  Future<void> onUnpublish() async {}
}
