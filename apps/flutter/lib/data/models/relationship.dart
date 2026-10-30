import 'person.dart';

class Relationship {
  const Relationship(this.id, this.from, this.to, this.state);
  final String id, state;
  final Person from, to;
  factory Relationship.fromJson(Map<String, dynamic> j) => Relationship(
    j['id'] as String,
    Person.fromJson(j['from'] as Map<String, dynamic>),
    Person.fromJson(j['to'] as Map<String, dynamic>),
    j['state'] as String,
  );
}
