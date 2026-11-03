import '../../core/network/api_problem.dart';
import '../../core/session/session_cookie.dart';
import '../models/person.dart';
import '../services/qubecord_api_service.dart';
import 'session_repository.dart';

class RemoteSessionRepository extends SessionRepository {
  RemoteSessionRepository(this._api, this._cookie);
  final QubeCordApiService _api;
  final SessionCookie _cookie;
  Person? _person;
  bool _restoring = true, _disposed = false;
  int _generation = 0;
  @override
  Person? get person => _person;
  @override
  bool get restoring => _restoring;
  @override
  Future<void> restore() async {
    final gen = ++_generation;
    _restoring = true;
    _notify();
    try {
      await _cookie.restore();
      final p = await _api.me();
      if (gen == _generation) _person = p;
    } on ApiProblem catch (e) {
      if (gen != _generation || _disposed) return;
      if (e.status == 401 && gen == _generation && !_disposed) {
        try {
          await _cookie.clear();
        } finally {
          if (gen == _generation) _person = null;
        }
      } else {
        rethrow;
      }
    } finally {
      if (gen == _generation) {
        _restoring = false;
        _notify();
      }
    }
  }

  @override
  Future<void> login(String handle, String password) async {
    final gen = ++_generation;
    final p = await _api.login(handle.trim(), password);
    if (gen == _generation && !_disposed) {
      _person = p;
      _restoring = false;
      _notify();
    }
  }

  @override
  Future<void> register(
    String handle,
    String password, {
    String name = '',
  }) async {
    final gen = ++_generation;
    final p = await _api.register(handle.trim(), password, name: name.trim());
    if (gen == _generation && !_disposed) {
      _person = p;
      _restoring = false;
      _notify();
    }
  }

  @override
  Future<void> logout() async {
    await _api.logout();
    await expire();
  }

  @override
  Future<void> expire() async {
    final gen = ++_generation;
    try {
      await _cookie.clear();
    } finally {
      if (gen == _generation && !_disposed) {
        _person = null;
        _restoring = false;
        _notify();
      }
    }
  }

  @override
  void mergePerson(Person p) {
    if (_person?.id == p.id) {
      _person = p;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
