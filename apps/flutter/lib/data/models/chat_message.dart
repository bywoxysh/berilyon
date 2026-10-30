class Attachment {
  const Attachment({
    required this.id,
    required this.name,
    required this.size,
    required this.mime,
    required this.url,
  });
  final String id, name, mime, url;
  final int size;
  factory Attachment.fromJson(Map<String, dynamic> j) => Attachment(
    id: j['id'] as String,
    name: j['name'] as String,
    size: j['size'] as int,
    mime: j['mime'] as String,
    url: j['url'] as String,
  );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.authorId,
    required this.clientId,
    required this.text,
    required this.position,
    required this.createdAt,
    this.editedAt,
    this.attachments = const [],
  });
  final String id, conversationId, authorId, clientId, text, position;
  final DateTime createdAt;
  final DateTime? editedAt;
  final List<Attachment> attachments;
  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
    id: j['id'] as String,
    conversationId: j['conversationId'] as String,
    authorId: j['authorId'] as String,
    clientId: j['clientId'] as String,
    text: j['text'] as String,
    position: j['position'] as String,
    createdAt: DateTime.parse(j['createdAt'] as String),
    editedAt: j['editedAt'] == null
        ? null
        : DateTime.parse(j['editedAt'] as String),
    attachments: List.unmodifiable(
      (j['attachments'] as List? ?? []).map(
        (a) => Attachment.fromJson(a as Map<String, dynamic>),
      ),
    ),
  );
}

class MessagePage {
  const MessagePage(this.items, this.before);
  final List<ChatMessage> items;
  final String? before;
  factory MessagePage.fromJson(Map<String, dynamic> j) => MessagePage(
    List.unmodifiable(
      (j['items'] as List).map(
        (m) => ChatMessage.fromJson(m as Map<String, dynamic>),
      ),
    ),
    j['before'] as String?,
  );
}
