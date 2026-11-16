import 'dart:async';

import '../../core/network/api_problem.dart';
import '../models/call.dart';
import '../models/app_preferences.dart';
import '../models/conversation.dart';
import '../models/media_participant.dart';
import '../models/stream_quality.dart';
import '../services/berilyon_api_service.dart';
import '../services/media/media_service.dart';
import 'calls_repository.dart';
import 'media_preferences_repository.dart';

class RemoteCallsRepository extends CallsRepository {
  RemoteCallsRepository(
    this._api,
    this._createMedia, {
    required this.me,
    required this.onUnauthorized,
    this.preferences,
  });
  final MediaPreferencesRepository? preferences;
  final BerilyonApiService _api;
  final MediaService Function() _createMedia;
  final String me;
  final void Function() onUnauthorized;
  MediaService? _media;
  Call? _active, _incoming;
  String _phase = 'idle';
  String? _error, _audioPreferencesError;
  int _audioPreferencesRevision = 0;
  bool _alive = true, _toggleBusy = false, _heartbeatBusy = false;
  int _generation = 0, _failures = 0;
  int? _joiningGeneration;
  Timer? _heartbeat, _ringDeadline, _incomingDeadline;
  final _latest = <String, Call>{};
  int _eventRevision = 0;
  int _closingMedia = 0;
  bool get mediaClosing => _closingMedia > 0;
  Future<void> updateAudioPreferences(AppPreferences preferences) async {
    final media = _media;
    if (!_alive || media == null) return;
    final revision = ++_audioPreferencesRevision;
    try {
      await media.updateAudioPreferences(preferences);
      if (_alive &&
          identical(_media, media) &&
          revision == _audioPreferencesRevision) {
        _audioPreferencesError = null;
        _notify();
      }
    } catch (_) {
      if (_alive &&
          identical(_media, media) &&
          revision == _audioPreferencesRevision) {
        _audioPreferencesError =
            'Ses ayarları uygulanamadı. Mikrofon aygıtını kontrol edip yeniden dene.';
        _notify();
      }
    }
  }

  @override
  Call? get active => _active;
  @override
  Call? get incoming => _incoming;
  @override
  String get phase => _phase;
  @override
  String? get error =>
      _error ??
      _audioPreferencesError ??
      _media?.playbackError ??
      preferences?.error;
  @override
  bool get microphone => _media?.microphone ?? false;
  @override
  bool get camera => _media?.camera ?? false;
  @override
  bool get sharing => _media?.sharing ?? false;
  @override
  bool get deafened => _media?.deafened ?? false;
  bool _micBeforeDeafen = true;
  @override
  List<MediaParticipant> get participants => _media?.participants ?? const [];
  @override
  double participantVolume(String id) => _media?.participantVolume(id) ?? 1;
  @override
  double get maximumParticipantVolume => _media?.maximumParticipantVolume ?? 1;
  @override
  Future<void> setParticipantVolume(String id, double volume) async {
    final media = _media, gen = _generation;
    if (!_alive ||
        media == null ||
        _phase == 'joining' ||
        !volume.isFinite ||
        volume < 0 ||
        volume > media.maximumParticipantVolume ||
        !participants.any((p) => p.id == id && !p.local)) {
      return;
    }
    _error = null;
    try {
      await media.setParticipantVolume(id, volume);
      if (_valid(gen) && identical(media, _media)) {
        try {
          await preferences?.saveVolume(me, id, volume);
        } catch (_) {
          if (_valid(gen) && identical(media, _media)) {
            _error =
                'Ses seviyesi uygulandı ancak cihazına kaydedilemedi. Yeniden dene.';
          }
        }
      }
    } catch (_) {
      if (_valid(gen) && identical(media, _media)) {
        _error = 'Katılımcının ses seviyesi uygulanamadı. Yeniden dene.';
      }
    } finally {
      if (_valid(gen) && identical(media, _media)) _notify();
    }
  }

  @override
  Future<void> start(Conversation conversation) async {
    if (_phase != 'idle') return;
    final gen = ++_generation;
    _phase = conversation.kind == 'group' ? 'joining' : 'calling';
    _incoming = null;
    _incomingDeadline?.cancel();
    _error = null;
    _notify();
    try {
      var call = await _api.startCall(conversation.id);
      if (!_valid(gen)) {
        await _safeLeave(call.id);
        return;
      }
      if (conversation.kind == 'group' || call.initiatorId != me) {
        call = await _api.acceptCall(call.id);
        if (!_valid(gen)) {
          await _safeLeave(call.id);
          return;
        }
      }
      await _join(call, gen);
    } catch (e) {
      if (_valid(gen)) {
        _error = readableProblem(e);
        if (e is ApiProblem && e.status == 401) onUnauthorized();
        await _clear();
      }
    }
  }

  @override
  Future<void> accept(Call call) async {
    if (_phase != 'idle') return;
    final gen = ++_generation;
    _phase = 'joining';
    _incoming = null;
    _error = null;
    _notify();
    try {
      final accepted = await _api.acceptCall(call.id);
      if (!_valid(gen)) {
        await _safeLeave(call.id);
        return;
      }
      await _join(accepted, gen);
    } catch (e) {
      if (_valid(gen)) {
        _error = readableProblem(e);
        if (e is ApiProblem && e.status == 401) onUnauthorized();
        await _clear();
      }
    }
  }

  Future<void> _join(Call call, int gen) async {
    if (!_valid(gen)) return;
    final latest = _latest[call.id];
    if (latest?.state == 'ended') {
      await _clear();
      return;
    }
    _active = call.state == 'active' && latest?.state == 'ringing'
        ? call
        : latest ?? call;
    // A direct call is an invitation until the recipient accepts. Do not even
    // construct a media service or request microphone access while it rings.
    if (_active!.state == 'ringing') {
      _phase = 'ringing';
      _setDeadline(_active!, gen);
      _notify();
      return;
    }
    if (_joiningGeneration == gen || _media != null) return;
    _joiningGeneration = gen;
    _ringDeadline?.cancel();
    _phase = 'joining';
    _notify();
    try {
      await preferences?.initialize();
      if (!_valid(gen)) {
        await _safeLeave(call.id);
        return;
      }
      final media = _createMedia();
      _media = media;
      media.addListener(_mediaChanged);
      _notify();
      final access = await _api.media(call.id);
      if (!_valid(gen)) {
        await media.close();
        return;
      }
      await media.connect(access);
      if (!_valid(gen)) {
        await media.close();
        return;
      }
      _phase = 'connected';
      _failures = 0;
      _heartbeat = Timer.periodic(const Duration(seconds: 25), (_) {
        unawaited(_beat(call.id, gen));
      });
      _notify();
    } catch (e) {
      if (_valid(gen)) {
        _error = readableProblem(e);
        if (e is ApiProblem && e.status == 401) onUnauthorized();
        await _clear();
        await _safeLeave(call.id);
      }
    } finally {
      if (_joiningGeneration == gen) _joiningGeneration = null;
    }
  }

  void _setDeadline(Call call, int gen) {
    _ringDeadline?.cancel();
    final remaining = call.createdAt
        .add(const Duration(seconds: 60))
        .difference(DateTime.now());
    _ringDeadline = Timer(remaining.isNegative ? Duration.zero : remaining, () {
      if (_valid(gen) && _active?.state == 'ringing') unawaited(leave());
    });
  }

  Future<void> _beat(String id, int gen) async {
    if (!_valid(gen) || _heartbeatBusy) return;
    _heartbeatBusy = true;
    try {
      await _api.heartbeatCall(id);
      _failures = 0;
    } catch (e) {
      if (!_valid(gen)) return;
      if (e is ApiProblem && e.status == 401) {
        onUnauthorized();
        await _clear();
      } else if (e is ApiProblem && [403, 404, 409].contains(e.status) ||
          ++_failures >= 2) {
        _error = 'Görüşme bağlantısı sona erdi.';
        await _clear();
      }
    } finally {
      _heartbeatBusy = false;
    }
  }

  @override
  Future<void> leave() async {
    final id = _active?.id;
    _generation++;
    await _clear();
    if (id != null) await _safeLeave(id);
  }

  Future<void> _safeLeave(String id) async {
    try {
      await _api.leaveCall(id);
    } catch (_) {
      /* Server expiry cleans a disconnected participant. */
    }
  }

  @override
  Future<void> decline(Call call) async {
    try {
      await _api.endCall(call.id);
    } catch (e) {
      if (!_alive) return;
      if (e is ApiProblem && e.status == 401) onUnauthorized();
      _error = readableProblem(e);
    }
    _incoming = null;
    _notify();
  }

  Future<void> _clear() async {
    _generation++;
    _joiningGeneration = null;
    _toggleBusy = false;
    _heartbeat?.cancel();
    _ringDeadline?.cancel();
    _active = null;
    _phase = 'idle';
    final media = _media;
    _media = null;
    _audioPreferencesRevision++;
    _audioPreferencesError = null;
    media?.removeListener(_mediaChanged);
    if (media != null) _closingMedia++;
    try {
      await media?.close();
    } catch (_) {
      /* Local state is already cleared. */
    } finally {
      if (media != null) _closingMedia--;
    }
    _notify();
  }

  @override
  Future<void> toggleMicrophone() => _toggle((m) async {
    // Kulaklık kapalıyken mikrofonu açmak kulaklığı da açar.
    final wasDeafened = m.deafened;
    if (wasDeafened) await m.setDeafened(false);
    await m.setMicrophone(wasDeafened || !m.microphone);
  });
  @override
  Future<void> toggleDeafened() => _toggle((m) async {
    if (!m.deafened) {
      _micBeforeDeafen = m.microphone;
      await m.setDeafened(true);
      if (m.microphone) await m.setMicrophone(false);
    } else {
      await m.setDeafened(false);
      if (_micBeforeDeafen && !m.microphone) await m.setMicrophone(true);
    }
  });
  @override
  Future<void> toggleCamera() => _toggle((m) => m.setCamera(!m.camera));
  @override
  Future<void> toggleSharing({
    String? sourceId,
    StreamQualityPreset quality = StreamQualityPreset.fhd30,
  }) => _toggle(
    (m) => m.setSharing(!m.sharing, sourceId: sourceId, quality: quality),
  );
  Future<void> _toggle(Future<void> Function(MediaService) action) async {
    final media = _media;
    if (media == null || _toggleBusy || _phase == 'joining') return;
    final gen = _generation;
    _toggleBusy = true;
    _error = null;
    try {
      await action(media);
    } catch (e) {
      if (_valid(gen) && identical(_media, media)) {
        _error = readableProblem(e);
      }
    } finally {
      if (_valid(gen) && identical(_media, media)) {
        _toggleBusy = false;
        _notify();
      }
    }
  }

  void _mediaChanged() {
    if (_media == null) return;
    if (_media!.disconnected && _phase != 'idle') {
      _error = 'Ses bağlantısı kesildi. Yeniden katılabilirsin.';
      unawaited(leave());
      return;
    }
    _notify();
  }

  bool _valid(int gen) => _alive && gen == _generation;
  @override
  void receive(Map<String, dynamic> event) {
    if (!_alive) return;
    final data = event['data'] as Map<String, dynamic>;
    if (event['type'] == 'conversation.left' &&
        data['conversationId'] == _active?.conversationId) {
      unawaited(leave());
      return;
    }
    if (!['call.ringing', 'call.updated'].contains(event['type'])) return;
    final call = Call.fromJson(data['call'] as Map<String, dynamic>);
    if (_latest[call.id]?.state == 'ended' ||
        _latest[call.id]?.state == 'active' && call.state == 'ringing') {
      return;
    }
    if (_incoming?.id == call.id && call.state != 'ringing') _incoming = null;
    _eventRevision++;
    _latest[call.id] = call;
    while (_latest.length > 128) {
      _latest.remove(_latest.keys.first);
    }
    if (call.state == 'ended') {
      if (_incoming?.id == call.id) _incoming = null;
      if (_active?.id == call.id) unawaited(_clear());
    } else if (_active?.id == call.id) {
      _active = call;
      if (call.state == 'active') {
        _ringDeadline?.cancel();
        if (_media?.connected == true) {
          _phase = 'connected';
        } else if (_phase == 'ringing') {
          unawaited(_join(call, _generation));
        }
      }
    } else if (call.state == 'ringing' &&
        call.initiatorId != me &&
        _active == null &&
        _phase == 'idle') {
      _incoming = call;
      _incomingDeadline?.cancel();
      final remaining = call.createdAt
          .add(const Duration(seconds: 60))
          .difference(DateTime.now());
      _incomingDeadline = Timer(
        remaining.isNegative ? Duration.zero : remaining,
        () {
          if (_alive && _incoming?.id == call.id) {
            _incoming = null;
            _notify();
          }
        },
      );
    }
    _notify();
  }

  @override
  Future<void> recover() async {
    final revision = _eventRevision;
    try {
      final calls = await _api.calls();
      if (!_alive || revision != _eventRevision) return;
      _incoming = null;
      for (final call in calls) {
        receive({
          'type': 'call.updated',
          'data': {
            'call': {
              'id': call.id,
              'conversationId': call.conversationId,
              'initiatorId': call.initiatorId,
              'state': call.state,
              'createdAt': call.createdAt.toIso8601String(),
              'reason': call.reason,
            },
          },
        });
      }
      if (_active != null && !calls.any((c) => c.id == _active!.id)) {
        await _clear();
      }
      _notify();
    } catch (e) {
      if (e is ApiProblem && e.status == 401) onUnauthorized();
    }
  }

  void _notify() {
    if (_alive) notifyListeners();
  }

  @override
  void dispose() {
    _alive = false;
    _incomingDeadline?.cancel();
    unawaited(leave());
    super.dispose();
  }
}
