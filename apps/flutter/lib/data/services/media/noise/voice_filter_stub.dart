import 'package:livekit_client/livekit_client.dart';

bool get supported => false;
TrackProcessor<AudioProcessorOptions>? create({
  bool autoGainControl = false,
  bool strong = false,
  int revision = 0,
}) => null;

Future<void> verifyCapture(
  TrackProcessor<AudioProcessorOptions>? processor,
) async {}
