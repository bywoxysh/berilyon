import 'package:flutter/foundation.dart';

import '../models/person.dart';
import '../models/conversation.dart';
import '../models/chat_message.dart';
import '../models/pending_message.dart';
import '../models/relationship.dart';
import '../models/user_presence.dart';

abstract class WorkspaceRepository extends ChangeNotifier {
  List<Conversation> get conversations;
  List<Relationship> get relationships;
  Set<String> get online;
  Map<String, UserPresence> get statuses => const {};
  UserPresence get preferredStatus => UserPresence.online;
  UserPresence get effectiveStatus => preferredStatus;
  bool get statusBusy => false;
  Future<void> setStatus(UserPresence status) async {}
  void recordActivity() {}
  void checkActivity() {}
  String? get selectedId;
  bool get connected;
  bool get loading;
  bool get loadingHistory;
  String? get error;
  String? get before;
  List<ChatMessage> get messages;
  List<PendingMessage> get pending;
  Future<void> initialize();
  Future<void> refresh();
  Future<void> select(String id);
  Future<void> loadHistory();
  Future<bool> send(
    String text,
    List<Attachment> attachments, {
    MessageReply? reply,
  });
  Future<void> retry(String clientId);
  Future<Attachment?> pickAttachment();
  Future<void> saveFile(Attachment attachment);
  Future<Attachment> upload(String name, Uint8List bytes);
  Future<Uint8List> download(Attachment attachment, {bool preview = false});
  Future<List<Person>> findPeople(String query);
  Future<void> requestFriend(String id);
  Future<void> acceptFriend(String id);
  Future<void> blockPerson(String id);
  Future<void> blockRelationship(String id);
  Future<void> removeRelationship(String id);
  Future<Conversation> create(
    String kind,
    List<String> memberIds, {
    String? name,
  });
  Future<Conversation> joinInvite(String token);
  Future<String> createInvite(String conversationId);
  Future<Person> updateProfile(Map<String, dynamic> values);
  Future<Conversation> updateGroupProfile(
    String id,
    Map<String, dynamic> values,
  );
  Future<String?> pickGroupImage({
    required bool banner,
    Future<Uint8List?> Function(Uint8List bytes)? edit,
  });
  Future<String?> pickProfileImage({
    Future<Uint8List?> Function(Uint8List bytes)? edit,
  });
  Future<String?> pickProfileBanner({
    Future<Uint8List?> Function(Uint8List bytes)? edit,
  });
  Future<void> edit(ChatMessage message, String text);
  Future<void> delete(ChatMessage message);
  Future<List<ChatMessage>> search(String conversationId, String query);
  Future<void> copyIdentity(String value);
}
