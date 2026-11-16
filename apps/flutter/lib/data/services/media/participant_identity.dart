/// New servers can isolate media cleanup per accepted participation. UI and
/// device preferences remain keyed by the stable account ID; legacy IDs pass
/// through unchanged.
String mediaPersonId(String identity) {
  final parts = identity.split(':');
  final uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );
  return parts.length == 2 && parts.every(uuid.hasMatch)
      ? parts.first
      : identity;
}
