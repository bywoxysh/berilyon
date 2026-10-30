import 'package:flutter/foundation.dart';

import '../../../data/models/update_release.dart';
import '../../../data/repositories/update_repository.dart';

class UpdateViewModel extends ChangeNotifier {
  UpdateViewModel(this._repository) {
    _repository.addListener(notifyListeners);
  }
  final UpdateRepository _repository;
  UpdatePhase get phase => _repository.phase;
  bool get blocked => _repository.blocked;
  bool get enabled => _repository.enabled;
  double get progress => _repository.progress;
  String get currentVersion => _repository.currentVersion;
  String get channel => _repository.channel;
  String? get error => _repository.error;
  String get status => switch (phase) {
    UpdatePhase.unavailable => _repository.description,
    UpdatePhase.idle =>
      'Güncellemeler arka planda kontrol edilir ve indirilir.',
    UpdatePhase.checking => 'Güncellemeler kontrol ediliyor…',
    UpdatePhase.current => 'Bu kanaldaki güncel sürümdesin.',
    UpdatePhase.downloading => 'Güncelleme indiriliyor…',
    UpdatePhase.ready =>
      blocked
          ? 'Güncelleme hazır. Kurulum için görüşmenin bitmesini bekliyoruz.'
          : 'Güncelleme hazır · ${_repository.release?.version}',
    UpdatePhase.installing => 'Güncelleme kurulumu başlatılıyor…',
    UpdatePhase.failed => error ?? 'Güncelleme tamamlanamadı.',
  };
  Future<void> check() => _repository.check();
  Future<void> install() => _repository.install();
  @override
  void dispose() {
    _repository.removeListener(notifyListeners);
    super.dispose();
  }
}
