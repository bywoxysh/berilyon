import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show setEquals, mapEquals;

import '../../core/network/api_problem.dart';
import '../../core/platform/user_files_service.dart';
import '../../core/platform/user_clipboard_service.dart';
import '../../core/network/client_id.dart';
import '../../core/realtime/events_client.dart';
import '../models/person.dart';
import '../models/conversation.dart';
import '../models/chat_message.dart';
import '../models/pending_message.dart';
import '../models/relationship.dart';
import '../models/user_presence.dart';
import '../services/berilyon_api_service.dart';
import 'workspace_repository.dart';

class RemoteWorkspaceRepository extends WorkspaceRepository {
  RemoteWorkspaceRepository(
    this._api,
    this._events, {
    required this.onUnauthorized,
    required this.files,
    required this.normalizeProfileImage,
    this.normalizeBannerImage,
    required this.onPerson,
    this.onServiceEvent,
    this.onMessageCreated,
    this.onRecovered,
    this.clipboard = const SystemClipboardService(),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       _lastActivity = (now ?? DateTime.now)();

  final BerilyonApiService _api;
  final UserFilesService files;
  final UserClipboardService clipboard;
  final Future<String> Function(Uint8List) normalizeProfileImage;
  final Future<String> Function(Uint8List)? normalizeBannerImage;
  final EventsClient _events;
  final void Function() onUnauthorized;
  final void Function(Person) onPerson;
  final void Function(Map<String, dynamic>)? onServiceEvent;
  final void Function(ChatMessage)? onMessageCreated;
  final Future<void> Function()? onRecovered;
  List<Conversation> _conversations = [];
  List<Relationship> _relationships = [];
  Set<String> _online = {};
  Map<String, UserPresence> _statuses = {};
  UserPresence _preferredStatus = UserPresence.online;
  bool _statusBusy = false, _idle = false, _activityBusy = false;
  int _statusRevision = 0;
  final DateTime Function() _now;
  DateTime _lastActivity;
  @override
  Map<String, UserPresence> get statuses => Map.unmodifiable(_statuses);
  @override
  UserPresence get preferredStatus => _preferredStatus;
  @override
  UserPresence get effectiveStatus =>
      _preferredStatus == UserPresence.online && _idle
      ? UserPresence.idle
      : _preferredStatus;
  @override
  bool get statusBusy => _statusBusy;
  @override
  Future<void> setStatus(UserPresence status) async {
    if (!_alive || _statusBusy || status == UserPresence.offline) return;
    _statusBusy = true;
    _statusRevision++;
    _error = null;
    _notify();
    try {
      await _api.setPresence(status);
      if (_alive) _preferredStatus = status;
    } catch (e) {
      _handle(e);
    } finally {
      _statusRevision++;
      _statusBusy = false;
      _notify();
    }
  }

  @override
  void recordActivity() {
    if (!_alive) return;
    _lastActivity = _now();
    if (_idle) {
      _idle = false;
      _notify();
      unawaited(_reportActivity());
    }
  }

  @override
  void checkActivity() {
    if (!_alive) return;
    final idle = _now().difference(_lastActivity) >= const Duration(minutes: 5);
    if (_idle != idle) {
      _idle = idle;
      _notify();
      unawaited(_reportActivity());
    }
  }

  Future<void> _reportActivity() async {
    if (!_alive || _activityBusy) return;
    _activityBusy = true;
    try {
      await _api.activity(
        DateTime.now()
            .difference(_lastActivity)
            .inMilliseconds
            .clamp(0, 300000),
      );
    } catch (e) {
      if (e is ApiProblem && e.status == 401) _handle(e);
    } finally {
      _activityBusy = false;
    }
  }

  void _presenceSnapshot(PresenceSnapshot value, int revision) {
    _online = value.online;
    _statuses = value.statuses;
    if (!_statusBusy && revision == _statusRevision) {
      _preferredStatus = value.preferred;
    }
  }

  String? _selectedId, _error;
  bool _connected = false, _loading = true, _historyBusy = false, _alive = true;
  int _generation = 0, _refreshId = 0, _mutation = 0, _structureMutation = 0;
  final _messages = <String, Map<String, ChatMessage>>{};
  final _cursors = <String, String?>{};
  final _pending = <String, PendingMessage>{};
  final _sending = <String>{};
  final _changes = <String, int>{};
  final _deleted = <String, int>{};
  Timer? _poll, _snapshotRetry;
  int _snapshotConflicts = 0;
  bool _presenceBusy = false;
  static const maxMessages = 1000, maxConversations = 20, maxPending = 50;
  @override
  List<Conversation> get conversations => List.unmodifiable(_conversations);
  @override
  List<Relationship> get relationships => List.unmodifiable(_relationships);
  @override
  Set<String> get online => Set.unmodifiable(_online);
  @override
  String? get selectedId => _selectedId;
  @override
  bool get connected => _connected;
  @override
  bool get loading => _loading;
  @override
  bool get loadingHistory => _historyBusy;
  @override
  String? get error => _error;
  @override
  String? get before => _cursors[_selectedId];
  @override
  List<ChatMessage> get messages {
    final items = (_messages[_selectedId]?.values ?? <ChatMessage>[]).toList();
    items.sort(
      (a, b) => BigInt.parse(a.position).compareTo(BigInt.parse(b.position)),
    );
    return List.unmodifiable(items);
  }

  @override
  List<PendingMessage> get pending => List.unmodifiable(
    _pending.values.where((p) => p.conversationId == _selectedId),
  );
  @override
  Future<void> initialize() async {
    _events.onConnection = (v) {
      _connected = v;
      _notify();
    };
    _events.onRecover = () {
      unawaited(refresh());
      unawaited(onRecovered?.call());
    };
    _events.onSessionEnded = onUnauthorized;
    _events.onEvent = _event;
    await refresh();
    if (!_alive) return;
    _events.start();
    _poll = Timer.periodic(const Duration(seconds: 30), (_) {
      unawaited(_refreshPresence());
    });
  }

  Future<void> _refreshPresence() async {
    if (!_alive || _presenceBusy) return;
    _presenceBusy = true;
    final revision = _statusRevision;
    try {
      checkActivity();
      await _reportActivity();
      final value = await _api.presenceSnapshot();
      if (_alive &&
          (!setEquals(_online, value.online) ||
              !mapEquals(_statuses, value.statuses) ||
              (!_statusBusy &&
                  revision == _statusRevision &&
                  value.preferred != _preferredStatus))) {
        _presenceSnapshot(value, revision);
        _notify();
      }
    } catch (e) {
      _handle(e);
    } finally {
      _presenceBusy = false;
    }
  }

  @override
  Future<void> refresh() async {
    final request = ++_refreshId, gen = _generation, start = _structureMutation;
    final revision = _statusRevision;
    try {
      final results = await Future.wait<Object>([
        _api.conversations(),
        _api.relationships(),
        _api.presenceSnapshot(),
      ]);
      if (!_alive || gen != _generation || request != _refreshId) return;
      // Preserve changes received after the snapshot request began. Message
      // traffic does not invalidate the conversation/relationship snapshot.
      if (start == _structureMutation) {
        _conversations = results[0] as List<Conversation>;
        _relationships = results[1] as List<Relationship>;
        _snapshotConflicts = 0;
      } else if (++_snapshotConflicts <= 3) {
        _snapshotRetry?.cancel();
        _snapshotRetry = Timer(const Duration(seconds: 1), () {
          if (_alive) unawaited(refresh());
        });
      }
      _presenceSnapshot(results[2] as PresenceSnapshot, revision);
      if (_selectedId != null &&
          !_conversations.any((c) => c.id == _selectedId)) {
        _selectedId = null;
      }
      _error = null;
      if (_selectedId case final String id) await _loadMessages(id);
    } catch (e) {
      _handle(e);
    } finally {
      if (_alive && gen == _generation && request == _refreshId) {
        _loading = false;
        _notify();
      }
    }
  }

  @override
  Future<void> select(String id) async {
    if (!_conversations.any((c) => c.id == id)) return;
    _selectedId = id;
    _error = null;
    _notify();
    await _loadMessages(id);
  }

  Future<void> _loadMessages(String id, {String? cursor}) async {
    final gen = _generation, start = _mutation;
    if (cursor != null) {
      if (_historyBusy) return;
      _historyBusy = true;
      _notify();
    }
    try {
      final page = await _api.messages(id, before: cursor);
      if (!_alive ||
          gen != _generation ||
          !_conversations.any((c) => c.id == id)) {
        return;
      }
      // Tombstones are bounded; discard a snapshot older than that guard window.
      if (_mutation - start > 5000) return;
      final target = _messages.putIfAbsent(id, () => {});
      // A page is authoritative only for the interval it covers. The latest
      // page covers [oldest, infinity); an exhausted page also covers all older
      // positions. Preserve events received while this request was in flight.
      final snapshotIds = {for (final m in page.items) m.id};
      final lower = page.before == null || page.items.isEmpty
          ? null
          : page.items
                .map((m) => BigInt.parse(m.position))
                .reduce((a, b) => a < b ? a : b);
      final upper = cursor == null ? null : BigInt.parse(cursor);
      final removed = target.values
          .where((m) {
            final position = BigInt.parse(m.position);
            return !snapshotIds.contains(m.id) &&
                (_changes[m.id] ?? 0) <= start &&
                (lower == null || position >= lower) &&
                (upper == null || position < upper);
          })
          .map((m) => m.id)
          .toList();
      for (final messageId in removed) {
        _deleteMessage(id, messageId);
      }
      for (final message in page.items) {
        if ((_changes[message.id] ?? 0) > start) {
          final local = target[message.id];
          // A newer server revision can supersede an event received during
          // the request; unversioned snapshots still obey the mutation guard.
          if (local?.revision == null ||
              message.revision == null ||
              message.revision! <= local!.revision!) {
            continue;
          }
        }
        _putMessage(message, authoritative: true);
      }
      final hasOlderCache =
          page.before != null &&
          target.values.any(
            (m) => BigInt.parse(m.position) < BigInt.parse(page.before!),
          );
      if (cursor != null || !hasOlderCache || !_cursors.containsKey(id)) {
        _cursors[id] = page.before;
      }
      _trim(id);
      // This preview keeps a bounded history window instead of repeatedly
      // requesting pages that would immediately be evicted.
      if (target.length >= maxMessages) _cursors[id] = null;
    } catch (e) {
      _handle(e);
    } finally {
      _historyBusy = false;
      _notify();
    }
  }

  @override
  Future<void> loadHistory() async {
    if (_selectedId case final String id) {
      if (before case final String cursor) {
        await _loadMessages(id, cursor: cursor);
      }
    }
  }

  @override
  Future<bool> send(
    String text,
    List<Attachment> attachments, {
    MessageReply? reply,
  }) async {
    final id = _selectedId;
    if (id == null || text.trim().isEmpty && attachments.isEmpty) return false;
    if (_pending.length >= maxPending) {
      _error =
          'Gönderilmeyi bekleyen mesajlar var. Önce bağlantını kontrol et.';
      _notify();
      return false;
    }
    if (text.trim().runes.length > 4000 || attachments.length > 5) {
      _error = 'Mesaj veya dosya sınırı aşıldı.';
      _notify();
      return false;
    }
    final item = PendingMessage(
      clientId: newClientId(),
      conversationId: id,
      text: text.trim(),
      attachments: attachments,
      reply: reply,
    );
    _pending[item.clientId] = item;
    _notify();
    unawaited(retry(item.clientId));
    return true;
  }

  @override
  Future<void> retry(String clientId) async {
    final p = _pending[clientId];
    if (p == null || !_sending.add(clientId)) return;
    final gen = _generation;
    final startMutation = _mutation;
    _pending[clientId] = p.withFailure(false);
    _notify();
    try {
      final message = await _api.send(
        p.conversationId,
        p.text,
        p.clientId,
        p.attachments.map((a) => a.id).toList(),
        replyToId: p.reply?.id,
      );
      if (_alive && gen == _generation) {
        // A request older than the bounded tombstone window cannot safely
        // repopulate the cache. Recovery will fetch the authoritative state.
        if (_mutation - startMutation <= 5000) _putMessage(message);
        _pending.remove(clientId);
        _error = null;
      }
    } catch (e) {
      if (_alive && gen == _generation && _pending.containsKey(clientId)) {
        if (e is ApiProblem && e.status == 410 && e.code == 'message_deleted') {
          _pending.remove(clientId);
        } else {
          _pending[clientId] = p.withFailure(true);
        }
        _handle(e);
      }
    } finally {
      _sending.remove(clientId);
      _notify();
    }
  }

  bool _putMessage(ChatMessage m, {bool authoritative = false}) {
    if (_deleted.containsKey(m.id)) return false;
    if (_deleted.containsKey(m.replyToId)) m = m.withoutReplyPreview();
    final target = _messages.putIfAbsent(m.conversationId, () => {});
    final quoted = target[m.replyToId];
    if (quoted != null && !_deleted.containsKey(quoted.id)) {
      m = m.withReplyPreview(
        MessageReply(
          id: quoted.id,
          authorId: quoted.authorId,
          text: String.fromCharCodes(quoted.text.runes.take(240)),
        ),
      );
    }
    final current = target[m.id];
    if (current != null && !_isNewerEdit(m, current)) {
      // The reply's own revision does not change when its target is deleted.
      // Only an authoritative snapshot may refresh that dependent projection.
      if (authoritative &&
          current.revision == m.revision &&
          current.replyToId == m.replyToId &&
          current.text == m.text) {
        target[m.id] = current.withReplyPreview(m.reply);
      }
      _pending.remove(m.clientId);
      return false;
    }
    target[m.id] = m;
    for (final reply in target.values.toList()) {
      if (reply.replyToId == m.id) {
        target[reply.id] = reply.withReplyPreview(
          MessageReply(
            id: m.id,
            authorId: m.authorId,
            text: String.fromCharCodes(m.text.runes.take(240)),
          ),
        );
      }
    }
    _changes[m.id] = ++_mutation;
    _pending.remove(m.clientId);
    _trim(m.conversationId);
    return true;
  }

  bool _isNewerEdit(ChatMessage incoming, ChatMessage existing) {
    if (incoming.revision != null && existing.revision != null) {
      return incoming.revision! > existing.revision!;
    }
    if (existing.revision != null) return false;
    if (incoming.revision != null) return true;
    if (existing.editedAt != null) {
      return incoming.editedAt != null &&
          incoming.editedAt!.isAfter(existing.editedAt!);
    }
    return true;
  }

  void _deleteMessage(String conversation, String id) {
    final cached = _messages[conversation];
    cached?.remove(id);
    if (cached != null) {
      for (final m in cached.values.toList()) {
        if (m.replyToId == id) cached[m.id] = m.withoutReplyPreview();
      }
    }
    _deleted[id] = _changes[id] = ++_mutation;
    _trim(conversation);
  }

  void _trim(String id) {
    final target = _messages[id];
    if (target != null && target.length > maxMessages) {
      final sorted = target.values.toList()
        ..sort(
          (a, b) =>
              BigInt.parse(a.position).compareTo(BigInt.parse(b.position)),
        );
      for (final m in sorted.take(target.length - maxMessages)) {
        target.remove(m.id);
      }
      _cursors[id] = null;
    }
    while (_messages.length > maxConversations) {
      final evict = _messages.keys.firstWhere(
        (k) => k != _selectedId && k != id,
      );
      _messages.remove(evict);
      _cursors.remove(evict);
    }
    // Covers late snapshots without retaining every event for the session.
    while (_changes.length > 5000) {
      final expired = _changes.keys.first;
      _changes.remove(expired);
      _deleted.remove(expired);
    }
  }

  @override
  Future<Attachment?> pickAttachment() async {
    final id = _selectedId;
    final file = await files.pick();
    if (file == null || id == null || id != _selectedId || !_alive) return null;
    return upload(file.name, file.bytes);
  }

  @override
  Future<void> saveFile(Attachment attachment) async {
    final bytes = await download(attachment);
    if (_alive) await files.save(attachment.name, bytes, attachment.mime);
  }

  @override
  Future<Attachment> upload(String name, Uint8List bytes) async {
    if (bytes.isEmpty) throw const ApiProblem(400, 'empty_file');
    if (bytes.length > 10485760) throw const ApiProblem(413, 'file_too_large');
    final id = _selectedId;
    if (id == null) throw const ApiProblem(404, 'conversation_unavailable');
    return _authorized(() => _api.upload(id, name, bytes));
  }

  @override
  Future<Uint8List> download(
    Attachment attachment, {
    bool preview = false,
  }) => _authorized(
    () => _api.transport.download(
      '/v1/files/${Uri.encodeComponent(attachment.id)}${preview ? '/preview' : ''}',
    ),
  );
  @override
  Future<List<Person>> findPeople(String query) =>
      _authorized(() => _api.people(query));
  void _mergeRelationship(Relationship relationship) {
    if (!_alive) return;
    _relationships = [
      relationship,
      ..._relationships.where((r) => r.id != relationship.id),
    ];
    _structureMutation++;
    _notify();
  }

  @override
  Future<void> requestFriend(String id) async {
    final relationship = await _authorized(() => _api.requestFriend(id));
    _mergeRelationship(relationship);
    await refresh();
  }

  @override
  Future<void> acceptFriend(String id) async {
    final relationship = await _authorized(() => _api.acceptFriend(id));
    _mergeRelationship(relationship);
    await refresh();
  }

  @override
  Future<void> blockPerson(String id) async {
    final relationship = await _authorized(() => _api.blockPerson(id));
    _mergeRelationship(relationship);
    await refresh();
  }

  @override
  Future<void> blockRelationship(String id) async {
    final relationship = await _authorized(() => _api.blockRelationship(id));
    _mergeRelationship(relationship);
    await refresh();
  }

  @override
  Future<void> removeRelationship(String id) async {
    await _authorized(() => _api.removeRelationship(id));
    if (!_alive) return;
    _relationships = _relationships.where((r) => r.id != id).toList();
    _structureMutation++;
    _notify();
    await refresh();
  }

  @override
  Future<Conversation> create(
    String kind,
    List<String> memberIds, {
    String? name,
  }) async {
    final c = await _authorized(
      () => _api.createConversation(kind, memberIds, name: name),
    );
    if (_alive) {
      _conversations = [c, ..._conversations.where((v) => v.id != c.id)];
      _structureMutation++;
      _notify();
      await select(c.id);
    }
    return c;
  }

  @override
  Future<Conversation> joinInvite(String token) async {
    final c = await _authorized(() => _api.join(token));
    if (_alive) {
      _conversations = [c, ..._conversations.where((v) => v.id != c.id)];
      _structureMutation++;
      _notify();
      await select(c.id);
    }
    return c;
  }

  @override
  Future<String> createInvite(String conversationId) =>
      _authorized(() => _api.invite(conversationId));
  @override
  Future<Person> updateProfile(Map<String, dynamic> values) async {
    final person = await _authorized(() => _api.profile(values));
    if (_alive) {
      onPerson(person);
      unawaited(refresh());
    }
    return person;
  }

  @override
  Future<Conversation> updateGroupProfile(
    String id,
    Map<String, dynamic> values,
  ) async {
    final group = await _authorized(() => _api.groupProfile(id, values));
    if (_alive) {
      _conversations = [
        for (final c in _conversations) c.id == group.id ? group : c,
      ];
      _structureMutation++;
      _notify();
    }
    return group;
  }

  @override
  Future<String?> pickGroupImage({
    required bool banner,
    Future<Uint8List?> Function(Uint8List bytes)? edit,
  }) async {
    final file = await files.pick();
    if (file == null || !_alive) return null;
    var bytes = file.bytes;
    if (edit != null) {
      final edited = await edit(bytes);
      if (edited == null || !_alive) return null;
      bytes = edited;
    }
    return (banner
        ? (normalizeBannerImage ?? normalizeProfileImage)
        : normalizeProfileImage)(bytes);
  }

  @override
  Future<String?> pickProfileImage({
    Future<Uint8List?> Function(Uint8List bytes)? edit,
  }) async {
    final file = await files.pick();
    if (file == null || !_alive) return null;
    var bytes = file.bytes;
    if (edit != null) {
      final edited = await edit(bytes);
      if (edited == null || !_alive) return null;
      bytes = edited;
    }
    return normalizeProfileImage(bytes);
  }

  @override
  Future<String?> pickProfileBanner({
    Future<Uint8List?> Function(Uint8List bytes)? edit,
  }) async {
    final file = await files.pick();
    if (file == null || !_alive) return null;
    var bytes = file.bytes;
    if (edit != null) {
      final edited = await edit(bytes);
      if (edited == null || !_alive) return null;
      bytes = edited;
    }
    return (normalizeBannerImage ?? normalizeProfileImage)(bytes);
  }

  @override
  Future<void> edit(ChatMessage message, String text) async {
    final value = await _authorized(() => _api.editMessage(message.id, text));
    if (_alive) {
      _putMessage(value);
      _notify();
    }
  }

  @override
  Future<void> delete(ChatMessage message) async {
    await _authorized(() => _api.deleteMessage(message.id));
    if (_alive) {
      _deleteMessage(message.conversationId, message.id);
      _notify();
    }
  }

  @override
  Future<List<ChatMessage>> search(String conversationId, String query) =>
      _authorized(() => _api.search(conversationId, query));

  @override
  Future<void> copyIdentity(String value) => clipboard.copy(value);

  void _event(Map<String, dynamic> event) {
    if (!_alive) return;
    final data = event['data'] as Map<String, dynamic>;
    try {
      switch (event['type']) {
        case 'message.created':
          final message = ChatMessage.fromJson(
            data['message'] as Map<String, dynamic>,
          );
          final known =
              _messages[message.conversationId]?.containsKey(message.id) ??
              false;
          final accepted = _putMessage(message);
          if (accepted && !known) onMessageCreated?.call(message);
        case 'message.updated':
          final incoming = ChatMessage.fromJson(
            data['message'] as Map<String, dynamic>,
          );
          _putMessage(incoming);
        case 'message.deleted':
          _deleteMessage(
            data['conversationId'] as String,
            data['messageId'] as String,
          );
        case 'conversation.created':
        case 'conversation.updated':
          final c = Conversation.fromJson(
            data['conversation'] as Map<String, dynamic>,
          );
          _conversations = [c, ..._conversations.where((v) => v.id != c.id)];
          _structureMutation++;
        case 'conversation.left':
          final id = data['conversationId'] as String;
          _conversations = _conversations.where((c) => c.id != id).toList();
          _messages.remove(id);
          _pending.removeWhere((_, p) => p.conversationId == id);
          if (_selectedId == id) _selectedId = null;
          _structureMutation++;
        case 'person.updated':
          onPerson(Person.fromJson(data['person'] as Map<String, dynamic>));
          unawaited(refresh());
        case 'relationship.updated':
          final r = Relationship.fromJson(
            data['relationship'] as Map<String, dynamic>,
          );
          _relationships = [r, ..._relationships.where((v) => v.id != r.id)];
          _structureMutation++;
        case 'relationship.deleted':
          final id = data['id'] as String?;
          if (id != null) {
            _relationships = _relationships.where((v) => v.id != id).toList();
            _structureMutation++;
          }
      }
      onServiceEvent?.call(event);
      _notify();
    } on FormatException {
      /* Ignore malformed events; snapshots are authoritative. */
    } on TypeError {
      /* Ignore malformed events. */
    }
  }

  Future<T> _authorized<T>(Future<T> Function() operation) async {
    final gen = _generation;
    try {
      return await operation();
    } catch (e) {
      if (_alive && gen == _generation && e is ApiProblem && e.status == 401) {
        onUnauthorized();
      }
      rethrow;
    }
  }

  void _handle(Object e) {
    if (!_alive) return;
    if (e is ApiProblem && e.status == 401) {
      onUnauthorized();
      return;
    }
    _error = readableProblem(e);
    _notify();
  }

  void _notify() {
    if (_alive) notifyListeners();
  }

  @override
  void dispose() {
    _alive = false;
    _generation++;
    _poll?.cancel();
    _snapshotRetry?.cancel();
    _events.stop();
    _messages.clear();
    _pending.clear();
    _changes.clear();
    _deleted.clear();
    super.dispose();
  }
}
