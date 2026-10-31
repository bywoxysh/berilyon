import 'package:flutter/foundation.dart';

import '../models/call.dart';
import '../models/conversation.dart';
import '../models/media_participant.dart';

abstract class CallsRepository extends ChangeNotifier {
  Call? get active;
  Call? get incoming;
  String get phase;
  String? get error;
  bool get microphone;
  bool get camera;
  bool get sharing;
  List<MediaParticipant> get participants;
  Future<void> start(Conversation conversation);
  Future<void> accept(Call call);
  Future<void> leave();
  Future<void> decline(Call call);
  Future<void> toggleMicrophone();
  Future<void> toggleCamera();
  Future<void> toggleSharing({String? sourceId});
  void receive(Map<String, dynamic> event);
  Future<void> recover();
}
