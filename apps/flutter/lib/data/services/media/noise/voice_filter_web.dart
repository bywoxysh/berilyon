import 'dart:js_interop';
import 'package:dart_webrtc/dart_webrtc.dart' show MediaStreamTrackWeb;
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:web/web.dart' as web;
import 'voice_filter_diagnostics.dart';
import 'voice_filter_health.dart';

@JS('berilyonVoiceFilter.create')
external JSPromise<_FilterHandle> _create(
  web.MediaStreamTrack track,
  JSBoolean autoGainControl,
  JSBoolean strong,
  JSNumber revision,
  JSFunction onError,
);
extension type _FilterHandle(JSObject _) implements JSObject {
  external web.MediaStreamTrack get track;
  external JSPromise<JSObject> readDiagnostics();
  external JSPromise<JSAny?> destroy();
}
bool get supported => true;
TrackProcessor<AudioProcessorOptions> create({
  bool autoGainControl = false,
  bool strong = false,
  int revision = 0,
}) => _WebVoiceFilter(autoGainControl, strong, revision);

class _WebVoiceFilter extends TrackProcessor<AudioProcessorOptions>
    implements VoiceFilterMonitor {
  _WebVoiceFilter(this.autoGainControl, this.strong, this.revision)
    : diagnostics = VoiceFilterHealth(revision, strong);
  final bool strong, autoGainControl;
  final int revision;
  @override
  final VoiceFilterHealth diagnostics;
  _FilterHandle? _handle;
  MediaStreamTrack? _processed;
  int _generation = 0;
  @override
  String get name => 'Berilyon RNNoise';
  @override
  MediaStreamTrack? get processedTrack => _processed;
  @override
  Future<void> init(AudioProcessorOptions options) async {
    await destroy();
    final generation = _generation;
    final track = options.track as MediaStreamTrackWeb;
    final handle = await _create(
      track.jsTrack,
      autoGainControl.toJS,
      strong.toJS,
      revision.toJS,
      ((JSString error) {
        if (_generation == generation) diagnostics.fail(error.toDart);
      }).toJS,
    ).toDart;
    if (generation != _generation) {
      await handle.destroy().toDart;
      throw StateError('Voice capture cancelled.');
    }
    _handle = handle;
    _processed = MediaStreamTrackWeb(handle.track);
    diagnostics.start(
      () async => Map<String, dynamic>.from(
        (await handle.readDiagnostics().toDart).dartify() as Map,
      ),
    );
  }

  @override
  Future<void> restart(AudioProcessorOptions options) => init(options);
  @override
  Future<void> destroy() async {
    _generation++;
    diagnostics.stop();
    final handle = _handle;
    _handle = null;
    _processed = null;
    if (handle != null) await handle.destroy().toDart;
  }

  @override
  Future<void> onPublish(Room room) => diagnostics.waitUntilRunning();
  @override
  Future<void> onUnpublish() async {}
}

Future<void> verifyCapture(
  TrackProcessor<AudioProcessorOptions>? processor,
) async {
  if (processor is _WebVoiceFilter) {
    await processor.diagnostics.waitUntilRunning();
  }
}
