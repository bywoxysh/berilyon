enum MediaDeviceKind { microphone, speaker, camera }

class MediaDeviceInfo {
  static const automaticId = '__qubecord_system_default__';
  static MediaDeviceInfo automatic(MediaDeviceKind kind) =>
      MediaDeviceInfo(automaticId, 'Otomatik — sistem varsayılanı', kind);
  const MediaDeviceInfo(this.id, this.label, this.kind);
  final String id;
  final String label;
  final MediaDeviceKind kind;
}
