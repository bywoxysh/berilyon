import 'package:flutter/foundation.dart';

import '../../../core/network/api_problem.dart';
import '../../../data/models/person.dart';
import '../../../data/repositories/workspace_repository.dart';

/// A screen-owned search state; late responses cannot replace a newer query.
class PeopleSearchViewModel extends ChangeNotifier {
  PeopleSearchViewModel(this._repository);
  final WorkspaceRepository _repository;
  List<Person> _results = const [];
  String? _error;
  bool _busy = false, _alive = true;
  int _generation = 0;
  List<Person> get results => _results;
  String? get error => _error;
  bool get busy => _busy;

  Future<void> search(String raw) async {
    final generation = ++_generation;
    final query = raw.trim();
    _error = null;
    _results = const [];
    if (query.runes.length < 2) {
      _results = const [];
      _busy = false;
      _notify();
      return;
    }
    if (query.runes.length > 37) {
      _error = 'Arama en fazla 37 karakter olabilir.';
      _busy = false;
      _notify();
      return;
    }
    _busy = true;
    _notify();
    try {
      final value = await _repository.findPeople(query);
      if (_alive && generation == _generation) {
        _results = List.unmodifiable(value);
      }
    } catch (e) {
      if (_alive && generation == _generation) _error = readableProblem(e);
    } finally {
      if (_alive && generation == _generation) {
        _busy = false;
        _notify();
      }
    }
  }

  void _notify() {
    if (_alive) notifyListeners();
  }

  @override
  void dispose() {
    _alive = false;
    _generation++;
    super.dispose();
  }
}
