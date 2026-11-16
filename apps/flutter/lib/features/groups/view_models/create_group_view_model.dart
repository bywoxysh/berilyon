import 'package:flutter/foundation.dart';

import '../../../core/network/api_problem.dart';
import '../../../data/models/person.dart';
import '../../../data/models/conversation.dart';
import '../../../data/repositories/workspace_repository.dart';

class CreateGroupViewModel extends ChangeNotifier {
  CreateGroupViewModel(this._repository, this.me) {
    _repository.addListener(_relationshipsChanged);
  }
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
    if (!_alive || _busy || !friends.any((p) => p.id == id)) return;
    if (!_selected.contains(id) && _selected.length >= 99) {
      _error = 'Bir gruba en fazla 99 arkadaş ekleyebilirsin.';
      notifyListeners();
      return;
    }
    _error = null;
    if (!_selected.remove(id)) _selected.add(id);
    notifyListeners();
  }

  Future<Conversation?> create(String name) async {
    if (!_alive || _busy) return null;
    if (name.trim().isEmpty || name.trim().runes.length > 80) {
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

  void _relationshipsChanged() {
    if (!_alive || _busy) return;
    final ids = friends.map((p) => p.id).toSet();
    _selected.removeWhere((id) => !ids.contains(id));
    notifyListeners();
  }

  @override
  void dispose() {
    _alive = false;
    _repository.removeListener(_relationshipsChanged);
    super.dispose();
  }
}
