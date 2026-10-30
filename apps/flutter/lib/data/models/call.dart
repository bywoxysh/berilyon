class Call {
  const Call({
    required this.id,
    required this.conversationId,
    required this.initiatorId,
    required this.state,
    required this.createdAt,
    this.reason,
  });
  final String id, conversationId, initiatorId, state;
  final String? reason;
  final DateTime createdAt;
  factory Call.fromJson(Map<String, dynamic> j) => Call(
    id: j['id'] as String,
    conversationId: j['conversationId'] as String,
    initiatorId: j['initiatorId'] as String,
    state: j['state'] as String,
    createdAt: DateTime.parse(j['createdAt'] as String),
    reason: j['reason'] as String?,
  );
}

class MediaAccess {
  const MediaAccess(this.endpoint, this.token, this.expiresIn);
  final String endpoint, token;
  final int expiresIn;
  factory MediaAccess.fromJson(Map<String, dynamic> j) => MediaAccess(
    j['endpoint'] as String,
    j['token'] as String,
    j['expiresIn'] as int,
  );
  @override
  String toString() => 'MediaAccess(<redacted>)';
}
