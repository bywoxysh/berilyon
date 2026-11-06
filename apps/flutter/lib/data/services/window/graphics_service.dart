import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class GraphicsState {
  const GraphicsState({
    required this.supported,
    required this.enabled,
    required this.active,
  });
  final bool supported, enabled, active;
  bool get restartRequired => supported && enabled != active;
  factory GraphicsState.fromMap(Map<Object?, Object?> value) {
    if (value['supported'] is! bool ||
        value['enabled'] is! bool ||
        value['active'] is! bool) {
      throw const FormatException('Invalid graphics settings');
    }
    return GraphicsState(
      supported: value['supported'] as bool,
      enabled: value['enabled'] as bool,
      active: value['active'] as bool,
    );
  }
}

/// Device-level graphics mode; independent of account/theme preferences.
class GraphicsService {
  const GraphicsService({
    this.channel = const MethodChannel('qubecord/window'),
  });
  final MethodChannel channel;
  bool get available =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  Future<GraphicsState> read() async {
    if (!available) {
      return const GraphicsState(supported: false, enabled: true, active: true);
    }
    try {
      final value = await channel.invokeMapMethod('getGraphicsSettings');
      if (value == null) {
        throw const FormatException('Missing graphics settings');
      }
      return GraphicsState.fromMap(value);
    } on MissingPluginException {
      return const GraphicsState(supported: false, enabled: true, active: true);
    }
  }

  Future<GraphicsState> setEnabled(bool enabled) async {
    if (!available) throw UnsupportedError('Graphics control unavailable');
    final value = await channel.invokeMapMethod('setHardwareAcceleration', {
      'enabled': enabled,
    });
    if (value == null) throw const FormatException('Missing graphics settings');
    final state = GraphicsState.fromMap(value);
    if (!state.supported || state.enabled != enabled) {
      throw StateError('Graphics preference was not saved');
    }
    return state;
  }
}
