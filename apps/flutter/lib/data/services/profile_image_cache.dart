import 'dart:typed_data';

import '../../core/network/api_transport.dart';

/// Account-scoped, bounded cache. Only authenticated same-origin image routes
/// produced by our API are downloadable; arbitrary profile URLs are rejected.
class ProfileImageCache {
  ProfileImageCache(this.transport, {this.maxBytes = 32 * 1024 * 1024});
  final ApiTransport transport;
  final int maxBytes;
  final _bytes = <String, Uint8List>{};
  final _pending = <String, Future<Uint8List?>>{};
  int _size = 0, _generation = 0;
  static final _path = RegExp(
    r'^/v1/(people|conversations)/[a-f0-9-]{36}/images/(avatar|banner|icon)\?revision=[0-9]+$',
  );
  static bool accepts(String? value) => value != null && _path.hasMatch(value);

  Future<Uint8List?> load(String path) {
    if (!accepts(path)) return Future.value(null);
    final cached = _bytes.remove(path);
    if (cached != null) {
      _bytes[path] = cached;
      return Future.value(cached);
    }
    return _pending[path] ??= _download(path, _generation);
  }

  Future<Uint8List?> _download(String path, int generation) async {
    try {
      final bytes = await transport.download(path);
      if (generation != _generation || bytes.length > 10485760) return null;
      if (bytes.length <= maxBytes) {
        while (_size + bytes.length > maxBytes && _bytes.isNotEmpty) {
          _size -= _bytes.remove(_bytes.keys.first)!.length;
        }
        _bytes[path] = bytes;
        _size += bytes.length;
      }
      return bytes;
    } catch (_) {
      return null; // Existing image fallbacks remain visible on failure.
    } finally {
      if (generation == _generation) _pending.remove(path);
    }
  }

  void clear() {
    _generation++;
    _pending.clear();
    _bytes.clear();
    _size = 0;
  }
}
