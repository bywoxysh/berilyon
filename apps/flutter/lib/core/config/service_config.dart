class ServiceConfig {
  ServiceConfig(
    String raw, {
    bool allowLocal = false,
    bool approvedPreview = false,
  }) {
    final parsed = Uri.parse(raw);
    final local =
        ['localhost', '127.0.0.1', '::1'].contains(parsed.host) ||
        parsed.host.endsWith('.localhost');
    final owned =
        parsed.host == 'qubezone.com' ||
        parsed.host.endsWith('.qubezone.com') ||
        approvedPreview &&
            RegExp(r'^[a-z0-9-]+\.trycloudflare\.com$').hasMatch(parsed.host);
    if (parsed.userInfo.isNotEmpty ||
        parsed.hasQuery ||
        parsed.hasFragment ||
        (parsed.path.isNotEmpty && parsed.path != '/') ||
        !(parsed.scheme == 'https' && owned ||
            allowLocal && local && ['http', 'https'].contains(parsed.scheme))) {
      throw const FormatException(
        'Geçerli bir QubeCord servis adresi gerekiyor.',
      );
    }
    _allowMediaLocal = allowLocal;
    _allowMediaPreview =
        approvedPreview || parsed.host.endsWith('.trycloudflare.com');
    origin = Uri(
      scheme: parsed.scheme,
      host: parsed.host,
      port: parsed.hasPort ? parsed.port : null,
    );
  }
  late final Uri origin;
  bool get isLocal =>
      ['localhost', '127.0.0.1', '::1'].contains(origin.host) ||
      origin.host.endsWith('.localhost');
  late bool _allowMediaLocal;
  late bool _allowMediaPreview;
  void validateMediaEndpoint(String raw) {
    final url = Uri.parse(raw);
    final local =
        ['localhost', '127.0.0.1', '::1'].contains(url.host) ||
        url.host.endsWith('.localhost');
    final trusted =
        url.host == origin.host ||
        url.host == 'qubezone.com' ||
        url.host.endsWith('.qubezone.com') ||
        _allowMediaPreview &&
            RegExp(r'^[a-z0-9-]+\.trycloudflare\.com$').hasMatch(url.host);
    if (url.userInfo.isNotEmpty ||
        url.hasFragment ||
        url.hasQuery ||
        !(url.scheme == 'wss' && trusted ||
            _allowMediaLocal && local && ['ws', 'wss'].contains(url.scheme))) {
      throw const FormatException('Untrusted media endpoint');
    }
  }

  Uri endpoint(String path) {
    if (!path.startsWith('/v1/') || path.startsWith('//')) {
      throw const FormatException('Invalid service path');
    }
    final result = origin.resolve(path);
    if (result.origin != origin.origin || !result.path.startsWith('/v1/')) {
      throw const FormatException('External service URL');
    }
    return result;
  }
}
