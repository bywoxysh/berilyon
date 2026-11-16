enum StreamQualityPreset {
  hd30('720p 30 FPS', 1280, 720, 30, 2000000),
  hd60('720p 60 FPS', 1280, 720, 60, 3200000),
  fhd30('1080p 30 FPS', 1920, 1080, 30, 4000000),
  fhd60('1080p 60 FPS (Akıcı)', 1920, 1080, 60, 6000000);

  const StreamQualityPreset(
    this.label,
    this.width,
    this.height,
    this.fps,
    this.bitrate,
  );
  final String label;
  final int width;
  final int height;
  final int fps;
  final int bitrate;
}
