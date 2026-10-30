enum UpdatePhase {
  unavailable,
  idle,
  checking,
  current,
  downloading,
  ready,
  installing,
  failed,
}

class UpdateRelease {
  const UpdateRelease({
    required this.version,
    required this.build,
    required this.channel,
    required this.platform,
    required this.url,
    required this.sha256,
    required this.bytes,
    required this.expiresAt,
  });
  final String version, channel, platform, sha256;
  final int build, bytes;
  final Uri url;
  final DateTime expiresAt;
}
