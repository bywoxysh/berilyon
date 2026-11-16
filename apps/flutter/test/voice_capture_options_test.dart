import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:berilyon_flutter/data/services/media/noise/voice_capture_options.dart';

void main() {
  test(
    'selected microphone retains gain and noise flags on subsequent copies',
    () {
      final options = VoiceCaptureOptions(
        const AudioCaptureOptions(
          noiseSuppression: false,
          autoGainControl: false,
          echoCancellation: true,
          voiceIsolation: false,
        ),
      ).copyWith(deviceId: 'usb-microphone');
      expect(options, isA<VoiceCaptureOptions>());
      final constraints = options.toMediaConstraintsMap();
      if (kIsWeb) {
        expect(constraints['deviceId'], {'exact': 'usb-microphone'});
        expect(constraints['echoCancellation'], isTrue);
        expect(constraints['noiseSuppression'], isFalse);
        expect(constraints['autoGainControl'], isFalse);
        expect(constraints['voiceIsolation'], isFalse);
        expect(constraints['channelCount'], 1);
        expect(constraints.containsKey('optional'), isFalse);
      } else {
        final optional = constraints['optional'] as List;
        expect(optional, contains(equals({'sourceId': 'usb-microphone'})));
        expect(optional, contains(equals({'autoGainControl': false})));
      }
      expect(options.copyWith(deviceId: 'second').autoGainControl, isFalse);
    },
  );
}
