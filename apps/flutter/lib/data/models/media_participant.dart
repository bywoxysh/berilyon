class MediaParticipant {
  const MediaParticipant({
    required this.id,
    required this.local,
    required this.speaking,
    required this.microphone,
    required this.camera,
    this.videoHandle,
    this.screenHandle,
  });
  final String id;
  final bool local, speaking, microphone, camera;
  // Opaque handles are rendered only by the presentation adapter.
  final Object? videoHandle, screenHandle;
}
