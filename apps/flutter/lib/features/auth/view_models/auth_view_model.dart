import 'package:flutter/foundation.dart';

import '../../../core/network/api_problem.dart';
import '../../../data/models/person.dart';
import '../../../data/repositories/session_repository.dart';

/// Kayıt isteğinin sunucudan aldığı hata; kullanıcıya anlaşılır metne çevrilir.
class RegistrationProblem implements Exception {
  const RegistrationProblem(this.cause);
  final ApiProblem cause;

  String get message {
    final status = cause.status;
    if (status == 404 ||
        status == 405 ||
        (status == 401 && cause.code == 'authentication_required')) {
      return 'Bu sunucuda kayıt henüz açık değil. Hesabını yönetici oluşturur.';
    }
    if (status == 409 || cause.code.contains('taken')) {
      return 'Bu kullanıcı adı kullanılıyor.';
    }
    if (status == 400) {
      return 'Bilgilerini kontrol et: kullanıcı adı veya şifre kabul edilmedi.';
    }
    return readableProblem(cause);
  }
}

class AuthViewModel extends ChangeNotifier {
  AuthViewModel(this._session) {
    _session.addListener(_changed);
  }
  final SessionRepository _session;
  bool _busy = false, _alive = true;
  String? _error;
  Person? get person => _session.person;
  bool get restoring => _session.restoring;
  bool get busy => _busy;
  String? get error => _error;
  Future<void> initialize() => _run(_session.restore);
  Future<void> login(String handle, String password) =>
      _run(() => _session.login(handle, password));
  Future<void> register(String handle, String password, {String name = ''}) =>
      _run(() async {
        try {
          await _session.register(handle, password, name: name);
        } on ApiProblem catch (e) {
          throw RegistrationProblem(e);
        }
      });
  Future<void> logout() => _run(_session.logout);
  void clearError() {
    if (_error == null) return;
    _error = null;
    _changed();
  }

  Future<void> _run(Future<void> Function() operation) async {
    if (_busy) return;
    _busy = true;
    _error = null;
    _changed();
    try {
      await operation();
    } catch (e) {
      _error = e is RegistrationProblem ? e.message : readableProblem(e);
    } finally {
      _busy = false;
      _changed();
    }
  }

  void _changed() {
    if (_alive) notifyListeners();
  }

  @override
  void dispose() {
    _alive = false;
    _session.removeListener(_changed);
    super.dispose();
  }
}
