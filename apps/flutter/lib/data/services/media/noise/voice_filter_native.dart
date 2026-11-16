import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:livekit_client/livekit_client.dart';
import 'voice_filter_diagnostics.dart';
import 'voice_filter_health.dart';

bool get supported => Platform.isWindows;
TrackProcessor<AudioProcessorOptions>? create({
  bool autoGainControl = false,
  bool strong = false,
  int revision = 0,
}) => supported ? WindowsVoiceFilter(strong: strong, revision: revision) : null;

class WindowsVoiceFilter extends TrackProcessor<AudioProcessorOptions>
    implements VoiceFilterMonitor {
  WindowsVoiceFilter({this.strong = false, this.revision = 0})
    : diagnostics = VoiceFilterHealth(revision, strong);
  final bool strong;
  final int revision;
  @override
  final VoiceFilterHealth diagnostics;
  static const _channel = MethodChannel('berilyon/voice_filter');
  String? _trackId;
  int _generation = 0;
  bool get ready => _trackId != null && diagnostics.value.running;
  @override
  String get name => 'Berilyon RNNoise';
  @override
  MediaStreamTrack? get processedTrack => null;
  @override
  Future<void> init(AudioProcessorOptions options) async {
    await destroy();
    final generation = _generation;
    final id = options.track.id;
    if (id == null) throw StateError('Microphone track has no identity.');
    final status = await _channel.invokeMapMethod<String, dynamic>('enable', {
      'trackId': id,
      'strong': strong,
      'revision': revision,
    });
    if (generation != _generation) {
      await _channel.invokeMethod<void>('disable', id);
      throw StateError('Voice capture cancelled.');
    }
    if (status?['attached'] != true) {
      throw PlatformException(
        code: 'filter_unavailable',
        message: 'Native audio processor was not attached.',
      );
    }
    _trackId = id;
    diagnostics.start(() async {
      final values = await _channel.invokeMapMethod<String, dynamic>(
        'status',
        id,
      );
      if (values?['attached'] != true) {
        throw StateError('Native processor detached.');
      }
      return values!;
    });
    diagnostics.accept(status!);
  }

  @override
  Future<void> restart(AudioProcessorOptions options) => init(options);
  @override
  Future<void> destroy() async {
    _generation++;
    diagnostics.stop();
    final id = _trackId;
    _trackId = null;
    if (id != null) await _channel.invokeMethod<void>('disable', id);
  }

  @override
  Future<void> onPublish(Room room) => waitUntilReady();
  Future<void> waitUntilReady() async {
    final generation = _generation;
    if (_trackId == null) throw StateError('Native processor is not attached.');
    try {
      await diagnostics.waitUntilRunning();
    } catch (failure) {
      // A cancelled publication must never destroy a newer capture session.
      final cancelled = generation != _generation;
      if (!cancelled) await destroy();
      throw PlatformException(
        code: cancelled ? 'filter_cancelled' : 'filter_not_ready',
        message: '$failure',
      );
    }
  }

  @override
  Future<void> onUnpublish() async {}
}

Future<void> verifyCapture(
  TrackProcessor<AudioProcessorOptions>? processor,
) async {
  if (processor is WindowsVoiceFilter) await processor.waitUntilReady();
}
