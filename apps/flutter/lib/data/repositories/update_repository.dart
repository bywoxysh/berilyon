import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/update_release.dart';
import '../services/updates/update_service.dart';

class UpdateRepository extends ChangeNotifier {
  UpdateRepository(this._service) {
    phase = _service.enabled ? UpdatePhase.idle : UpdatePhase.unavailable;
  }
  final UpdateService _service;
  late UpdatePhase phase;
  UpdateRelease? release;
  double progress = 0;
  String? error;
  DateTime? checkedAt;
  final _blockers = <Object>{};
  Timer? _first, _periodic;
  bool _alive = true, _started = false;
  bool get blocked => _blockers.isNotEmpty;
  String get description => _service.description;
  String get currentVersion =>
      '${_service.currentVersion}+${_service.currentBuild}';
  String get channel => _service.channel;
  bool get enabled => _service.enabled;

  void start({
    Duration firstCheck = const Duration(seconds: 15),
    Duration interval = const Duration(minutes: 5),
  }) {
    if (_started || !_alive || !enabled) return;
    _started = true;
    _first = Timer(firstCheck, () => unawaited(check()));
    _periodic = Timer.periodic(interval, (_) => unawaited(check()));
  }

  void protect(Object owner, bool active) {
    if (!_alive) return;
    final changed = active ? _blockers.add(owner) : _blockers.remove(owner);
    if (changed) notifyListeners();
  }

  Future<void> check() async {
    if (!_alive ||
        !enabled ||
        [
          UpdatePhase.checking,
          UpdatePhase.downloading,
          UpdatePhase.installing,
          UpdatePhase.ready,
        ].contains(phase)) {
      return;
    }
    phase = UpdatePhase.checking;
    error = null;
    notifyListeners();
    try {
      final next = await _service.check();
      if (!_alive) return;
      checkedAt = DateTime.now();
      release = next;
      if (next == null) {
        phase = UpdatePhase.current;
      } else {
        phase = UpdatePhase.downloading;
        progress = 0;
        notifyListeners();
        await _service.download(next, (value) {
          if (!_alive) return;
          progress = value.clamp(0, 1);
          notifyListeners();
        });
        if (!_alive) return;
        phase = UpdatePhase.ready;
      }
    } catch (failure) {
      if (!_alive) return;
      phase = UpdatePhase.failed;
      error = failure is UpdateInstallationFailed
          ? 'Önceki güncelleme kurulamadı. Mevcut sürümle devam ediyorsun.'
          : 'Güncelleme doğrulanamadı veya indirilemedi. Yeniden deneyebilirsin.';
    }
    if (_alive) notifyListeners();
  }

  Future<void> install() async {
    if (!_alive || phase != UpdatePhase.ready || blocked) return;
    phase = UpdatePhase.installing;
    error = null;
    notifyListeners();
    try {
      // The adapter checks again immediately before it terminates this process.
      await _service.install(mayRestart: () => _alive && !blocked);
    } on UpdateDeferred {
      if (!_alive) return;
      phase = UpdatePhase.ready;
    } catch (failure) {
      if (!_alive) return;
      phase = UpdatePhase.failed;
      error = failure is UpdateLaunchFailed
          ? 'Windows kurulumu başlatamadı (hata ${failure.errorCode}). '
                'Güncellemeyi yeniden kontrol et.'
          : 'Kurulum başlatılamadı. Güncellemeyi yeniden kontrol et.';
    }
    if (_alive) notifyListeners();
  }

  @override
  void dispose() {
    _alive = false;
    _first?.cancel();
    _periodic?.cancel();
    _service.close();
    super.dispose();
  }
}
