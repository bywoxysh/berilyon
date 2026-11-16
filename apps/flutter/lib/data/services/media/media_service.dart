import 'package:flutter/foundation.dart';

import '../../models/media_participant.dart';
import '../../models/call.dart';
import '../../models/app_preferences.dart';
import '../../models/stream_quality.dart';

abstract class MediaService extends ChangeNotifier {
  bool get connected;
  bool get disconnected;
  bool get microphone;
  bool get camera;
  bool get sharing;
  List<MediaParticipant> get participants;
  double participantVolume(String id) => 1;
  double get maximumParticipantVolume => 1;
  String? get playbackError => null;
  Future<void> setParticipantVolume(String id, double volume) async {
    throw UnsupportedError('Participant volume is unavailable.');
  }

  Future<void> connect(MediaAccess access);
  Future<void> setMicrophone(bool enabled);
  Future<void> setCamera(bool enabled);
  Future<void> updateAudioPreferences(AppPreferences preferences) async {}
  Future<void> setSharing(
    bool enabled, {
    String? sourceId,
    StreamQualityPreset quality = StreamQualityPreset.fhd30,
  });

  /// Kulaklık kapalıyken karşıdakilerin sesi gelmez.
  bool get deafened => false;
  Future<void> setDeafened(bool enabled) async {}
  Future<void> close();
}
