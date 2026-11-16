import 'package:flutter/foundation.dart';

import '../../../data/models/call.dart';
import '../../../data/models/screen_source.dart';
import '../../../data/repositories/screen_sources_repository.dart';
import '../../../data/models/conversation.dart';
import '../../../data/models/media_participant.dart';
import '../../../data/models/stream_quality.dart';
import '../../../data/repositories/calls_repository.dart';

class CallViewModel extends ChangeNotifier {
  CallViewModel(this._repository, {this.sourceRepository}) {
    sourceRepository?.addListener(_changed);
    _repository.addListener(_changed);
  }
  final CallsRepository _repository;
  final ScreenSourcesRepository? sourceRepository;
  bool get canShareScreen => kIsWeb || (sourceRepository?.supported ?? false);
  bool get screenSourcesBusy => sourceRepository?.busy ?? false;
  String? get screenSourcesError => sourceRepository?.error;
  List<ScreenSource> get screenSources => sourceRepository?.sources ?? const [];
  Future<void> refreshScreenSources() async => sourceRepository?.refresh();
  bool _alive = true;
  Call? get active => _repository.active;
  Call? get incoming => _repository.incoming;
  String get phase => _repository.phase;
  String? get error => _repository.error;
  bool get microphone => _repository.microphone;
  bool get camera => _repository.camera;
  bool get sharing => _repository.sharing;
  bool get deafened => _repository.deafened;
  List<MediaParticipant> get participants => _repository.participants;
  double participantVolume(String id) => _repository.participantVolume(id);
  double get maximumParticipantVolume => _repository.maximumParticipantVolume;
  Future<void> setParticipantVolume(
    String id,
    double volume, {
    String? expectedCallId,
  }) async {
    if (expectedCallId != null && active?.id != expectedCallId) return;
    await _repository.setParticipantVolume(id, volume);
  }

  Future<void> start(Conversation c) => _repository.start(c);
  Future<void> accept(Call c) => _repository.accept(c);
  Future<void> decline(Call c) => _repository.decline(c);
  Future<void> leave() => _repository.leave();
  Future<void> toggleMicrophone() => _repository.toggleMicrophone();
  Future<void> toggleCamera() => _repository.toggleCamera();
  Future<void> toggleDeafened() => _repository.toggleDeafened();
  StreamQualityPreset _quality = StreamQualityPreset.fhd30;
  StreamQualityPreset get quality => _quality;
  void setQuality(StreamQualityPreset q) {
    _quality = q;
    notifyListeners();
  }

  Future<void> toggleSharing({
    String? sourceId,
    String? expectedCallId,
    StreamQualityPreset? quality,
  }) async {
    if (expectedCallId != null && active?.id != expectedCallId) return;
    if (!sharing && !kIsWeb && !screenSources.any((s) => s.id == sourceId)) {
      return;
    }
    final q = quality ?? _quality;
    _quality = q;
    await _repository.toggleSharing(sourceId: sourceId, quality: q);
  }

  void _changed() {
    if (_alive) notifyListeners();
  }

  @override
  void dispose() {
    _alive = false;
    sourceRepository?.removeListener(_changed);
    _repository.removeListener(_changed);
    super.dispose();
  }
}
