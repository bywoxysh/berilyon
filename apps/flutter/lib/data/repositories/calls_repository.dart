import 'package:flutter/foundation.dart';

import '../models/call.dart';
import '../models/conversation.dart';
import '../models/media_participant.dart';
import '../models/stream_quality.dart';

abstract class CallsRepository extends ChangeNotifier {
  Call? get active;
  Call? get incoming;
  String get phase;
  String? get error;
  bool get microphone;
  bool get camera;
  bool get sharing;
  bool get deafened => false;
  List<MediaParticipant> get participants;
  double participantVolume(String id) => 1;
  double get maximumParticipantVolume => 1;
  Future<void> setParticipantVolume(String id, double volume) async {}
  Future<void> start(Conversation conversation);
  Future<void> accept(Call call);
  Future<void> leave();
  Future<void> decline(Call call);
  Future<void> toggleMicrophone();
  Future<void> toggleCamera();
  Future<void> toggleDeafened() async {}
  Future<void> toggleSharing({
    String? sourceId,
    StreamQualityPreset quality = StreamQualityPreset.fhd30,
  });
  void receive(Map<String, dynamic> event);
  Future<void> recover();
}
