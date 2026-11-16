import 'package:livekit_client/livekit_client.dart';
import 'voice_filter_stub.dart'
    if (dart.library.io) 'voice_filter_native.dart'
    if (dart.library.js_interop) 'voice_filter_web.dart'
    as platform;

bool get supportsNeuralVoiceFilter => platform.supported;
TrackProcessor<AudioProcessorOptions>? createVoiceFilter({
  bool autoGainControl = false,
}) => platform.create(autoGainControl: autoGainControl);

Future<void> verifyVoiceCaptureReady(
  TrackProcessor<AudioProcessorOptions>? processor,
) => platform.verifyCapture(processor);
