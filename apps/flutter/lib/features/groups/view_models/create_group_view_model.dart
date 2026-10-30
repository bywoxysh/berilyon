import 'package:flutter/foundation.dart';

import '../../../core/network/api_problem.dart';
import '../../../data/models/person.dart';
import '../../../data/models/conversation.dart';
import '../../../data/repositories/workspace_repository.dart';

class CreateGroupViewModel extends ChangeNotifier {
  CreateGroupViewModel(this._repository, this.me);
  final WorkspaceRepository _repository;
  final String me;
  final _selected = <String>{};
  bool _busy = false, _alive = true;
  String? _error;
  bool get busy => _busy;
  String? get error => _error;
  Set<String> get selected => Set.unmodifiable(_selected);
  List<Person> get friends => List.unmodifiable(
    _repository.relationships
        .where((r) => r.state == 'accepted')
        .map((r) => r.from.id == me ? r.to : r.from),
  );
  void toggle(String id) {
    if (_busy) return;
    if (!_selected.remove(id)) _selected.add(id);
    notifyListeners();
  }

  Future<Conversation?> create(String name) async {
    if (_busy) return null;
    if (name.trim().isEmpty || name.trim().length > 80) {
      _error = 'Grup adını yaz (en fazla 80 karakter).';
      notifyListeners();
      return null;
    }
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final c = await _repository.create(
        'group',
        _selected.toList(),
        name: name.trim(),
      );
      return _alive ? c : null;
    } catch (e) {
      if (_alive) _error = readableProblem(e);
      return null;
    } finally {
      _busy = false;
      if (_alive) notifyListeners();
    }
  }

  @override
  void dispose() {
    _alive = false;
    super.dispose();
  }
}
