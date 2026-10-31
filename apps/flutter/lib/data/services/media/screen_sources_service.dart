import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import '../../models/screen_source.dart';

abstract class ScreenSourcesService {
  bool get supported;
  Future<List<ScreenSource>> enumerate();
}

class DesktopScreenSourcesService implements ScreenSourcesService {
  @override
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
  @override
  Future<List<ScreenSource>> enumerate() async {
    if (!supported) throw UnsupportedError('Desktop capture is unavailable.');
    final sources = await rtc.desktopCapturer.getSources(
      types: [rtc.SourceType.Screen, rtc.SourceType.Window],
      thumbnailSize: rtc.ThumbnailSize(320, 180),
    );
    return sources
        .where((s) => s.id.isNotEmpty)
        .map(
          (s) => ScreenSource(
            id: s.id,
            name: s.name.isEmpty ? 'Adsız pencere' : s.name,
            isScreen: s.type == rtc.SourceType.Screen,
            thumbnail: s.thumbnail,
          ),
        )
        .toList()
      ..sort(
        (a, b) => a.isScreen == b.isScreen
            ? a.name.compareTo(b.name)
            : (a.isScreen ? -1 : 1),
      );
  }
}
