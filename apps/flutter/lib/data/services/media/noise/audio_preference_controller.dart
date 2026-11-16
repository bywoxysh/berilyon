import 'package:flutter/foundation.dart';
import '../../../models/app_preferences.dart';

bool sameAudioPreferences(AppPreferences? a, AppPreferences b) =>
    a != null &&
    a.noiseSuppression == b.noiseSuppression &&
    a.strongNoiseSuppression == b.strongNoiseSuppression &&
    a.echoCancellation == b.echoCancellation &&
    a.autoGainControl == b.autoGainControl;

/// Desired configuration and acknowledged engine configuration have separate
/// revisions. Failed applications are retryable with the exact same settings.
class AudioPreferenceController extends ChangeNotifier {
  AudioPreferenceController(this.desired, this._apply);
  final Future<bool> Function(AppPreferences, int) _apply;
  AppPreferences desired;
  AppPreferences? applied;
  int revision = 0, appliedRevision = 0;
  Object? error;
  bool _alive = true;
  Future<void> _queue = Future<void>.value();
  Future<void>? _pending;

  Future<void> update(AppPreferences preferences, {bool force = false}) {
    if (!_alive) return Future<void>.value();
    if (!force && sameAudioPreferences(desired, preferences)) {
      if (_pending != null) return _pending!;
      if (sameAudioPreferences(applied, preferences) && error == null) {
        return Future<void>.value();
      }
    }
    desired = preferences;
    error = null;
    final current = ++revision;
    final operation = _queue.then((_) async {
      if (!_alive || current != revision) return;
      try {
        applied = null;
        final accepted = await _apply(preferences, current);
        if (!_alive) return;
        if (accepted) {
          applied = preferences;
          appliedRevision = current;
        }
      } catch (failure) {
        if (_alive && current == revision) {
          applied = null;
          error = failure;
        }
        rethrow;
      } finally {
        if (_alive && current == revision) {
          _pending = null;
          notifyListeners();
        }
      }
    });
    _pending = operation;
    _queue = operation.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    notifyListeners();
    return operation;
  }

  Future<void> retry() => update(desired, force: true);

  void confirm(AppPreferences preferences, int acknowledgedRevision) {
    if (_alive &&
        revision == acknowledgedRevision &&
        sameAudioPreferences(desired, preferences)) {
      applied = preferences;
      appliedRevision = acknowledgedRevision;
      error = null;
      notifyListeners();
    }
  }

  void invalidate(Object failure) {
    if (!_alive) return;
    applied = null;
    error = failure;
    notifyListeners();
  }

  @override
  void dispose() {
    _alive = false;
    revision++;
    super.dispose();
  }
}
