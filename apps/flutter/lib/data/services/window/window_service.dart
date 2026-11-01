import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Pencerenin kendisini ilgilendiren işler (şimdilik tam ekran). Yalnızca
/// Windows kabuğunda vardır; başka yerde hiçbir şey yapmaz.
class WindowService {
  WindowService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('qubecord/window');

  final MethodChannel _channel;

  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  Future<void> setFullScreen(bool enabled) async {
    if (!supported) return;
    try {
      await _channel.invokeMethod('setFullScreen', {'enabled': enabled});
    } catch (_) {
      // Kanal yoksa uygulama pencere içinde tam görünümle devam eder.
    }
  }
}
