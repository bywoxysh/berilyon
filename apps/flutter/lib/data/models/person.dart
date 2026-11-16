class Person {
  const Person({
    required this.id,
    required this.handle,
    required this.username,
    required this.discriminator,
    required this.tag,
    required this.name,
    this.bio = '',
    this.avatar,
    this.banner,
    this.color = '#8b7cf8',
    this.joinedAt,
    this.verified = false,
  });
  final String id, handle, username, discriminator, tag, name, bio, color;
  final String? avatar, banner;
  final bool verified;

  /// Katılım tarihi. Sunucu `createdAt` (veya `joinedAt`) gönderirse dolar;
  /// göndermezse profil kartı bu bilgiyi göstermez.
  final DateTime? joinedAt;
  factory Person.fromJson(Map<String, dynamic> j) => Person(
    id: j['id'] as String,
    handle: j['handle'] as String,
    username: j['username'] as String,
    discriminator: j['discriminator'] as String,
    tag: j['tag'] as String,
    name: j['name'] as String,
    bio: j['bio'] as String? ?? '',
    avatar: j['avatar'] as String?,
    banner: j['banner'] as String?,
    color: j['color'] as String? ?? '#8b7cf8',
    verified: j['verified'] == true,
    joinedAt: DateTime.tryParse(
      (j['createdAt'] ?? j['joinedAt'])?.toString() ?? '',
    ),
  );
}
