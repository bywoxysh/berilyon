import 'package:flutter/foundation.dart';

import '../../../core/network/api_problem.dart';
import '../../../data/models/person.dart';
import '../../../data/repositories/workspace_repository.dart';

class PersonProfileViewModel extends ChangeNotifier {
  PersonProfileViewModel(this._repository, this._person);
  final WorkspaceRepository _repository;
  Person _person;
  bool _alive = true, _busy = false;
  String? _error, _notice;
  Person get person => _person;
  bool get busy => _busy;
  String? get error => _error;
  String? get notice => _notice;

  Future<void> initialize() async {
    if (_busy) return;
    _busy = true;
    _error = null;
    _notify();
    try {
      final result = await _repository.findPeople(_person.id);
      if (!_alive) return;
      final updated = result.where((p) => p.id == _person.id).firstOrNull;
      if (updated == null) {
        _error = 'Profil şu anda bulunamıyor.';
      } else {
        _person = updated;
      }
    } catch (e) {
      if (_alive) _error = readableProblem(e);
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> copyTag() => _copy(_person.tag, 'Etiket kopyalandı.');
  Future<void> copyId() => _copy(_person.id, 'Kullanıcı ID’si kopyalandı.');

  Future<void> block() async {
    if (_busy) return;
    _busy = true;
    _error = null;
    _notify();
    try {
      await _repository.blockPerson(_person.id);
      if (_alive) _notice = '${_person.name} engellendi.';
    } catch (e) {
      if (_alive) _error = readableProblem(e);
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> _copy(String value, String notice) async {
    _notice = null;
    try {
      await _repository.copyIdentity(value);
      if (_alive) _notice = notice;
    } catch (_) {
      if (_alive) {
        _notice = 'Panoya kopyalanamadı. Metni seçerek kopyalayabilirsin.';
      }
    }
    _notify();
  }

  void _notify() {
    if (_alive) notifyListeners();
  }

  @override
  void dispose() {
    _alive = false;
    super.dispose();
  }
}
