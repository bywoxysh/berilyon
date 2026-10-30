import 'package:flutter/foundation.dart';

import '../../../core/network/api_problem.dart';
import '../../../data/models/person.dart';
import '../../../data/repositories/session_repository.dart';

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
  Future<void> logout() => _run(_session.logout);
  Future<void> _run(Future<void> Function() operation) async {
    if (_busy) return;
    _busy = true;
    _error = null;
    _changed();
    try {
      await operation();
    } catch (e) {
      _error = readableProblem(e);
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
