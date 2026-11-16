import 'package:flutter/foundation.dart';

import '../../../core/network/api_problem.dart';
import '../../../data/models/person.dart';
import '../../../data/models/conversation.dart';
import '../../../data/models/chat_message.dart';
import '../../../data/models/pending_message.dart';
import '../../../data/models/relationship.dart';
import '../../../data/repositories/workspace_repository.dart';
import '../../../data/models/user_presence.dart';

class WorkspaceViewModel extends ChangeNotifier {
  WorkspaceViewModel(this._repository) {
    _repository.addListener(_changed);
  }
  final WorkspaceRepository _repository;
  bool _alive = true;
  String? _actionError;
  String? _draftConversation;
  int _draftRevision = 0;
  bool _uploading = false, _sending = false;
  final _draftAttachments = <Attachment>[];
  List<Attachment> get draftAttachments => List.unmodifiable(_draftAttachments);
  bool get uploading => _uploading;
  bool get sending => _sending;

  Future<void> pickDraftAttachment() async {
    if (_uploading || _draftAttachments.length >= 5) return;
    final revision = ++_draftRevision;
    final id = _repository.selectedId;
    _uploading = true;
    _changed();
    try {
      final attachment = await _repository.pickAttachment();
      if (_alive &&
          revision == _draftRevision &&
          id == _repository.selectedId &&
          attachment != null) {
        _draftAttachments.add(attachment);
      }
    } catch (e) {
      showError(e);
    } finally {
      if (_alive && revision == _draftRevision) {
        _uploading = false;
        _changed();
      }
    }
  }

  void removeDraftAttachment(String id) {
    _draftAttachments.removeWhere((a) => a.id == id);
    _changed();
  }

  Future<bool> sendDraft(String text, {MessageReply? reply}) async {
    if (_sending || _uploading) return false;
    _sending = true;
    final attachments = List<Attachment>.of(_draftAttachments);
    try {
      final accepted = await _repository.send(text, attachments, reply: reply);
      if (_alive && accepted) {
        _draftAttachments.removeWhere(
          (a) => attachments.any((b) => a.id == b.id),
        );
      }
      return accepted;
    } catch (e) {
      showError(e);
      return false;
    } finally {
      _sending = false;
      _changed();
    }
  }

  List<Conversation> get conversations => _repository.conversations;
  List<Relationship> get relationships => _repository.relationships;
  Relationship? relationshipWith(String me, String other) => relationships
      .where(
        (r) =>
            (r.from.id == me && r.to.id == other) ||
            (r.to.id == me && r.from.id == other),
      )
      .firstOrNull;
  Set<String> get online => _repository.online;
  UserPresence presenceFor(String id) =>
      _repository.statuses[id] ??
      (online.contains(id) ? UserPresence.online : UserPresence.offline);
  UserPresence get preferredStatus => _repository.preferredStatus;
  UserPresence get effectiveStatus => _repository.effectiveStatus;
  bool get statusBusy => _repository.statusBusy;
  Future<void> setStatus(UserPresence status) => _repository.setStatus(status);
  void recordActivity() => _repository.recordActivity();
  void checkActivity() => _repository.checkActivity();
  List<Person> friends(String me) {
    final people = <String, Person>{};
    for (final r in relationships) {
      if (r.state != 'accepted') continue;
      if (r.from.id == me && r.to.id != me) people[r.to.id] = r.to;
      if (r.to.id == me && r.from.id != me) people[r.from.id] = r.from;
    }
    return people.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  Conversation? get selected =>
      conversations.where((c) => c.id == _repository.selectedId).firstOrNull;
  List<ChatMessage> get messages => _repository.messages;
  List<PendingMessage> get pending => _repository.pending;
  bool get loading => _repository.loading;
  bool get loadingHistory => _repository.loadingHistory;
  bool get hasHistory => _repository.before != null;
  bool get connected => _repository.connected;
  String? get error => _actionError ?? _repository.error;
  Future<void> initialize() => _repository.initialize();
  Future<void> refresh() => _repository.refresh();
  Future<void> select(String id) {
    _actionError = null;
    return _repository.select(id);
  }

  Future<void> loadHistory() => _repository.loadHistory();
  Future<bool> send(String text, List<Attachment> files) =>
      _repository.send(text, files);
  Future<void> retry(String id) => _repository.retry(id);
  Future<Attachment?> pickAttachment() => _repository.pickAttachment();
  Future<void> saveFile(Attachment a) => _repository.saveFile(a);
  Future<Attachment> upload(String name, Uint8List bytes) =>
      _repository.upload(name, bytes);
  Future<Uint8List> download(Attachment a, {bool preview = false}) =>
      _repository.download(a, preview: preview);
  Future<List<Person>> findPeople(String query) =>
      _repository.findPeople(query);
  Future<void> requestFriend(String id) => _repository.requestFriend(id);
  Future<void> acceptFriend(String id) => _repository.acceptFriend(id);
  Future<void> blockPerson(String id) => _repository.blockPerson(id);
  Future<void> blockRelationship(String id) =>
      _repository.blockRelationship(id);
  Future<void> removeRelationship(String id) =>
      _repository.removeRelationship(id);
  bool isBlocked(String me, String other) {
    final rel = relationshipWith(me, other);
    return rel != null && rel.state == 'blocked' && rel.from.id == me;
  }

  Future<Conversation> create(String kind, List<String> ids, {String? name}) =>
      _repository.create(kind, ids, name: name);
  Future<Conversation> joinInvite(String raw) {
    final token = raw.trim();
    if (!RegExp(r'^[a-f0-9]{48}$').hasMatch(token)) {
      throw const ApiProblem(400, 'invite_unavailable');
    }
    return _repository.joinInvite(token);
  }

  Future<String> createInvite(String conversationId) =>
      _repository.createInvite(conversationId);
  Future<void> edit(ChatMessage m, String text) => _repository.edit(m, text);
  Future<void> delete(ChatMessage m) => _repository.delete(m);
  void showError(Object e) {
    _actionError = readableProblem(e);
    _changed();
  }

  void _changed() {
    if (!_alive) return;
    if (_draftConversation != _repository.selectedId) {
      _draftConversation = _repository.selectedId;
      _draftRevision++;
      _draftAttachments.clear();
      _uploading = false;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _alive = false;
    _draftRevision++;
    _repository.removeListener(_changed);
    super.dispose();
  }
}
