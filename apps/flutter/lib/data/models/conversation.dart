import 'person.dart';

class Conversation {
  Conversation({
    required this.id,
    required this.kind,
    required this.members,
    required this.createdAt,
    this.name,
    this.ownerId,
    this.description = '',
    this.icon,
    this.banner,
  }) : assert(kind == 'direct' || kind == 'group');
  final String id, kind, description;
  final String? name, ownerId, icon, banner;
  final List<Person> members;
  final DateTime createdAt;
  factory Conversation.fromJson(Map<String, dynamic> j) => Conversation(
    id: j['id'] as String,
    kind: j['kind'] as String,
    name: j['name'] as String?,
    members: List.unmodifiable(
      (j['members'] as List).map(
        (p) => Person.fromJson(p as Map<String, dynamic>),
      ),
    ),
    createdAt: DateTime.parse(j['createdAt'] as String),
    ownerId: j['ownerId'] as String?,
    description: j['description'] as String? ?? '',
    icon: j['icon'] as String?,
    banner: j['banner'] as String?,
  );
  String title(String me) => kind == 'group'
      ? name ?? 'Grup'
      : members.where((p) => p.id != me).firstOrNull?.name ?? 'Sohbet';
}
