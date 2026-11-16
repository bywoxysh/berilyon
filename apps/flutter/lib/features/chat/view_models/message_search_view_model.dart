import 'package:flutter/foundation.dart';

import '../../../core/network/api_problem.dart';
import '../../../data/models/chat_message.dart';
import '../../../data/repositories/workspace_repository.dart';

class MessageSearchViewModel extends ChangeNotifier {
  MessageSearchViewModel(this._repository, this.conversationId) {
    _repository.addListener(_workspaceChanged);
  }
  final WorkspaceRepository _repository;
  final String conversationId;
  List<ChatMessage> _results = const [];
  String? _error;
  bool _busy = false, _searched = false, _alive = true;
  int _generation = 0;
  List<ChatMessage> get results => _results;
  String? get error => _error;
  bool get busy => _busy;
  bool get searched => _searched;

  Future<void> search(String raw) async {
    final generation = ++_generation;
    final query = raw.trim();
    _results = const [];
    _error = null;
    _searched = false;
    if (query.runes.length < 2 || query.runes.length > 100) {
      _error = 'Aramak için 2–100 karakter yaz.';
      _busy = false;
      _notify();
      return;
    }
    _busy = true;
    _notify();
    try {
      final value = await _repository.search(conversationId, query);
      if (_alive && generation == _generation) {
        _results = List.unmodifiable(
          value.where((m) => m.conversationId == conversationId),
        );
        _searched = true;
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

  void _workspaceChanged() {
    if (!_repository.conversations.any((c) => c.id == conversationId)) {
      _generation++;
      _results = const [];
      _busy = false;
      _error = 'Bu sohbete artık erişilemiyor.';
      _notify();
    }
  }

  void _notify() {
    if (_alive) notifyListeners();
  }

  @override
  void dispose() {
    _alive = false;
    _generation++;
    _repository.removeListener(_workspaceChanged);
    super.dispose();
  }
}
