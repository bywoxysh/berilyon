import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';

// This presentation adapter renders an SDK handle; it owns no room or capture.
class VideoSurface extends StatelessWidget {
  const VideoSurface({super.key, required this.handle});
  final Object handle;
  @override
  Widget build(BuildContext context) => handle is VideoTrack
      ? VideoTrackRenderer(handle as VideoTrack)
      : const SizedBox.shrink();
}
