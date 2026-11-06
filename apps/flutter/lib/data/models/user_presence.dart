enum UserPresence {
  online('Çevrimiçi'),
  idle('Uyuyor'),
  dnd('Rahatsız Etmeyin'),
  invisible('Görünmez'),
  offline('Çevrimdışı');

  const UserPresence(this.label);
  final String label;
  static UserPresence parse(Object? value, {UserPresence fallback = offline}) =>
      values.where((s) => s.name == value).firstOrNull ?? fallback;
}

class PresenceSnapshot {
  PresenceSnapshot.fromJson(Map<String, dynamic> json)
    : online = Set.unmodifiable((json['online'] as List).cast<String>()),
      statuses = Map.unmodifiable({
        for (final id in (json['online'] as List).cast<String>())
          id: UserPresence.parse(
            (json['statuses'] as Map?)?[id],
            fallback: UserPresence.online,
          ),
      }),
      preferred = UserPresence.parse(
        json['ownStatus'],
        fallback: UserPresence.online,
      );
  final Set<String> online;
  final Map<String, UserPresence> statuses;
  final UserPresence preferred;
}
