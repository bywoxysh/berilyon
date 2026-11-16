import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:livekit_client/livekit_client.dart';

bool get supported => Platform.isWindows;
TrackProcessor<AudioProcessorOptions>? create({
  bool autoGainControl = false,
  bool strong = false,
}) => supported ? WindowsVoiceFilter(strong: strong) : null;

class WindowsVoiceFilter extends TrackProcessor<AudioProcessorOptions> {
  WindowsVoiceFilter({this.strong = false});
  final bool strong;
  static const _channel = MethodChannel('berilyon/voice_filter');
  String? _trackId;
  bool _ready = false;
  bool get ready => _ready;
  @override
  String get name => 'Berilyon RNNoise';
  @override
  MediaStreamTrack? get processedTrack => null; // In-place capture processing.
  @override
  Future<void> init(AudioProcessorOptions options) async {
    await destroy();
    final id = options.track.id;
    if (id == null) throw StateError('Microphone track has no identity.');
    final status = await _channel.invokeMapMethod<String, dynamic>('enable', {
      'trackId': id,
      'strong': strong,
    });
    if (status?['attached'] != true) {
      throw PlatformException(
        code: 'filter_unavailable',
        message: 'Native audio processor was not attached.',
      );
    }
    _trackId = id;
    _ready = status?['ready'] == true;
  }

  @override
  Future<void> restart(AudioProcessorOptions options) => init(options);
  @override
  Future<void> destroy() async {
    final id = _trackId;
    _trackId = null;
    _ready = false;
    if (id != null) await _channel.invokeMethod<void>('disable', id);
  }

  @override
  Future<void> onPublish(Room room) => waitUntilReady();

  Future<void> waitUntilReady() async {
    final id = _trackId;
    if (id == null) return;
    // Initialize can arrive after attachment. Verify the callback after capture
    // starts; do not report success for an unsupported/uninitialized format.
    for (var attempt = 0; attempt < 10; attempt++) {
      if (_trackId != id) return;
      final status = await _channel.invokeMapMethod<String, dynamic>(
        'status',
        id,
      );
      if (_trackId != id) return;
      _ready = status?['attached'] == true && status?['ready'] == true;
      if (_ready) return;
      if (attempt < 9) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    await destroy();
    throw PlatformException(
      code: 'filter_not_ready',
      message:
          'Native noise filter did not initialize for the microphone format.',
    );
  }

  @override
  Future<void> onUnpublish() async {}
}

Future<void> verifyCapture(
  TrackProcessor<AudioProcessorOptions>? processor,
) async {
  if (processor is WindowsVoiceFilter) await processor.waitUntilReady();
}
