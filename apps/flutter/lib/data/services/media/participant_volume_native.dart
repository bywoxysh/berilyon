import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import 'package:livekit_client/livekit_client.dart';
import 'dart:io';

double get maximumVolume => Platform.isWindows ? 2 : 1;

Future<void> setRemoteVoiceVolume(RemoteAudioTrack track, double volume) =>
    rtc.Helper.setVolume(volume, track.mediaStreamTrack);
