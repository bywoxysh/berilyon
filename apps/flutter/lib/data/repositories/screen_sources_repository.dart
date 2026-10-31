import 'package:flutter/foundation.dart';
import '../models/screen_source.dart';
import '../services/media/screen_sources_service.dart';

class ScreenSourcesRepository extends ChangeNotifier {
  ScreenSourcesRepository(this._service);
  final ScreenSourcesService _service;
  bool _alive = true;
  bool busy = false;
  String? error;
  List<ScreenSource> sources = const [];
  bool get supported => _service.supported;
  Future<void> refresh() async {
    if (!_alive || busy || !supported) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final found = await _service.enumerate();
      if (_alive) sources = List.unmodifiable(found);
    } catch (_) {
      if (_alive) {
        sources = const [];
        error = 'Ekran ve pencerelere erişilemedi. Yenileyerek tekrar dene.';
      }
    } finally {
      busy = false;
      if (_alive) notifyListeners();
    }
  }

  @override
  void dispose() {
    _alive = false;
    super.dispose();
  }
}
