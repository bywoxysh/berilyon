import 'package:flutter/foundation.dart';

import '../../../data/models/call.dart';
import '../../../data/models/conversation.dart';
import '../../../data/models/media_participant.dart';
import '../../../data/repositories/calls_repository.dart';

class CallViewModel extends ChangeNotifier {
  CallViewModel(this._repository) {
    _repository.addListener(_changed);
  }
  final CallsRepository _repository;
  bool _alive = true;
  Call? get active => _repository.active;
  Call? get incoming => _repository.incoming;
  String get phase => _repository.phase;
  String? get error => _repository.error;
  bool get microphone => _repository.microphone;
  bool get camera => _repository.camera;
  bool get sharing => _repository.sharing;
  List<MediaParticipant> get participants => _repository.participants;
  Future<void> start(Conversation c) => _repository.start(c);
  Future<void> accept(Call c) => _repository.accept(c);
  Future<void> decline(Call c) => _repository.decline(c);
  Future<void> leave() => _repository.leave();
  Future<void> toggleMicrophone() => _repository.toggleMicrophone();
  Future<void> toggleCamera() => _repository.toggleCamera();
  Future<void> toggleSharing() => _repository.toggleSharing();
  void _changed() {
    if (_alive) notifyListeners();
  }

  @override
  void dispose() {
    _alive = false;
    _repository.removeListener(_changed);
    super.dispose();
  }
}
