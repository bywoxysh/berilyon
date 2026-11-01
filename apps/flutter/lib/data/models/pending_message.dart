import 'chat_message.dart';

class PendingMessage {
  PendingMessage({
    required this.clientId,
    required this.conversationId,
    required this.text,
    required List<Attachment> attachments,
    this.failed = false,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       attachments = List.unmodifiable(attachments);
  final String clientId, conversationId, text;
  final List<Attachment> attachments;
  final bool failed;
  final DateTime createdAt;
  PendingMessage withFailure(bool value) => PendingMessage(
    clientId: clientId,
    conversationId: conversationId,
    text: text,
    attachments: attachments,
    failed: value,
    createdAt: createdAt,
  );
}
