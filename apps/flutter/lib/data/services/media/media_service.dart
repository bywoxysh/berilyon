import 'package:flutter/foundation.dart';

import '../../models/media_participant.dart';
import '../../models/call.dart';

abstract class MediaService extends ChangeNotifier {
  bool get connected;
  bool get disconnected;
  bool get microphone;
  bool get camera;
  bool get sharing;
  List<MediaParticipant> get participants;
  Future<void> connect(MediaAccess access);
  Future<void> setMicrophone(bool enabled);
  Future<void> setCamera(bool enabled);
  Future<void> setSharing(bool enabled, {String? sourceId});
  Future<void> close();
}
