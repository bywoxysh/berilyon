import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Pencerenin kendisini ilgilendiren işler (tam ekran, özel başlık çubuğu,
/// küçült/büyüt/kapat, sürükleme). Yalnızca Windows kabuğunda vardır; başka
/// yerde hiçbir şey yapmaz.
class WindowService {
  WindowService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('qubecord/window');

  final MethodChannel _channel;

  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  Future<void> setFullScreen(bool enabled) =>
      _call('setFullScreen', {'enabled': enabled});

  /// Pencerenin kendi başlık şeridini kaldırır; yerine uygulama kendi
  /// çubuğunu çizer.
  Future<void> setCustomFrame(bool enabled) =>
      _call('setCustomFrame', {'enabled': enabled});

  Future<void> minimize() => _call('minimize');

  Future<void> toggleMaximize() => _call('toggleMaximize');

  /// Kapat düğmesi: normal pencere kapatma gibi, uygulamayı tepsiye indirir.
  Future<void> close() => _call('closeWindow');

  Future<void> startDrag() => _call('startDrag');

  Future<bool> isMaximized() async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('isMaximized') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _call(String method, [Object? args]) async {
    if (!supported) return;
    try {
      await _channel.invokeMethod(method, args);
    } catch (_) {
      // Kanal yoksa uygulama normal pencereyle devam eder.
    }
  }
}
