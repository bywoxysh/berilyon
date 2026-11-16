import 'dart:js_interop';
import 'package:dart_webrtc/dart_webrtc.dart' show MediaStreamTrackWeb;
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:web/web.dart' as web;

@JS('berilyonVoiceFilter.create')
external JSPromise<_FilterHandle> _create(
  web.MediaStreamTrack track,
  JSBoolean autoGainControl,
  JSBoolean strong,
);

extension type _FilterHandle(JSObject _) implements JSObject {
  external web.MediaStreamTrack get track;
  external JSPromise<JSAny?> destroy();
}

bool get supported => true;
TrackProcessor<AudioProcessorOptions> create({
  bool autoGainControl = false,
  bool strong = false,
}) => _WebVoiceFilter(autoGainControl, strong);

class _WebVoiceFilter extends TrackProcessor<AudioProcessorOptions> {
  _WebVoiceFilter(this.autoGainControl, this.strong);
  final bool strong;
  final bool autoGainControl;
  _FilterHandle? _handle;
  MediaStreamTrack? _processed;
  @override
  String get name => 'Berilyon RNNoise';
  @override
  MediaStreamTrack? get processedTrack => _processed;
  @override
  Future<void> init(AudioProcessorOptions options) async {
    await destroy();
    final track = options.track as MediaStreamTrackWeb;
    final handle = await _create(
      track.jsTrack,
      autoGainControl.toJS,
      strong.toJS,
    ).toDart;
    _handle = handle;
    _processed = MediaStreamTrackWeb(handle.track);
  }

  @override
  Future<void> restart(AudioProcessorOptions options) => init(options);
  @override
  Future<void> destroy() async {
    final handle = _handle;
    _handle = null;
    _processed = null;
    if (handle != null) await handle.destroy().toDart;
  }

  @override
  Future<void> onPublish(Room room) async {}
  @override
  Future<void> onUnpublish() async {}
}

Future<void> verifyCapture(
  TrackProcessor<AudioProcessorOptions>? processor,
) async {}
