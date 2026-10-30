enum MediaDeviceKind { microphone, speaker, camera }

class MediaDeviceInfo {
  const MediaDeviceInfo(this.id, this.label, this.kind);
  final String id;
  final String label;
  final MediaDeviceKind kind;
}
