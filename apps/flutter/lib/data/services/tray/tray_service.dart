import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Windows sistem tepsisi menü eylemlerini dinleyen ve ses durumunu ileten servis.
class TrayService {
  TrayService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('berilyon/tray');

  final MethodChannel _channel;
  bool _initialized = false;

  VoidCallback? onToggleMute;
  VoidCallback? onToggleDeafen;
  VoidCallback? onOpenVoiceSettings;
  VoidCallback? onCheckUpdates;
  VoidCallback? onOpenThanks;

  void initialize() {
    if (_initialized || kIsWeb) return;
    _initialized = true;
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  Future<void> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'toggleMute':
        onToggleMute?.call();
        break;
      case 'toggleDeafen':
        onToggleDeafen?.call();
        break;
      case 'openVoiceSettings':
        onOpenVoiceSettings?.call();
        break;
      case 'checkUpdates':
        onCheckUpdates?.call();
        break;
      case 'openThanks':
        onOpenThanks?.call();
        break;
    }
  }

  Future<void> setAudioState({
    required bool muted,
    required bool deafened,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod('setAudioState', {
        'muted': muted,
        'deafened': deafened,
      });
    } catch (_) {
      // Platform kanalı desteklenmiyorsa sessizce yoksayılır.
    }
  }

  void dispose() {
    if (!_initialized || kIsWeb) return;
    _channel.setMethodCallHandler(null);
    _initialized = false;
  }
}

