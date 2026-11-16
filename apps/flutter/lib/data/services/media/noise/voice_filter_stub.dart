import 'package:livekit_client/livekit_client.dart';

bool get supported => false;
TrackProcessor<AudioProcessorOptions>? create({
  bool autoGainControl = false,
  bool strong = false,
}) => null;

Future<void> verifyCapture(
  TrackProcessor<AudioProcessorOptions>? processor,
) async {}
