import 'dart:math' as math;
import 'package:flutter/foundation.dart';

/// Metadata only; PCM never crosses the platform channel for diagnostics.
class VoiceFilterSnapshot {
  const VoiceFilterSnapshot({
    this.state = 'starting',
    this.revision = 0,
    this.strong = false,
    this.rate = 0,
    this.channels = 0,
    this.successfulBlocks = 0,
    this.failedBlocks = 0,
    this.unsupportedFormats = 0,
    this.runtimeErrors = 0,
    this.vad = 0,
    this.inputRms = 0,
    this.outputRms = 0,
    this.gateGain = 1,
    this.gateOpen = false,
    this.callbackMicros,
    this.error,
  });
  final String state;
  final int revision,
      rate,
      channels,
      successfulBlocks,
      failedBlocks,
      unsupportedFormats,
      runtimeErrors;
  final bool strong, gateOpen;
  final double vad, inputRms, outputRms, gateGain;
  final double? callbackMicros;
  final String? error;
  bool get running =>
      state == 'running' && successfulBlocks > 0 && error == null;
  double get inputDbfs => dbfs(inputRms);
  double get outputDbfs => dbfs(outputRms);
  static double dbfs(double rms) =>
      20 * math.log(math.max(rms, 0.000001)) / math.ln10;

  factory VoiceFilterSnapshot.fromMap(Map<String, dynamic> values) {
    double number(String key, [double fallback = 0]) {
      final value = values[key];
      return value is num && value.isFinite ? value.toDouble() : fallback;
    }

    int count(String key) => number(key).clamp(0, 1 << 53).toInt();
    return VoiceFilterSnapshot(
      state: values['state'] is String ? values['state'] as String : 'starting',
      revision: count('revision'),
      strong: values['strong'] == true,
      rate: count('rate'),
      channels: count('channels'),
      successfulBlocks: count('successfulBlocks'),
      failedBlocks: count('failedBlocks'),
      unsupportedFormats: count('unsupportedFormats'),
      runtimeErrors: count('runtimeErrors'),
      vad: number('vad').clamp(0, 1),
      inputRms: number('inputRms').clamp(0, 1),
      outputRms: number('outputRms').clamp(0, 1),
      gateGain: number('gateGain', 1).clamp(0, 1),
      gateOpen: values['gateOpen'] == true,
      callbackMicros: values['callbackMicros'] is num
          ? number('callbackMicros')
          : null,
      error: values['error'] is String ? values['error'] as String : null,
    );
  }

  VoiceFilterSnapshot fault(String message) => VoiceFilterSnapshot(
    state: 'fault',
    revision: revision,
    strong: strong,
    rate: rate,
    channels: channels,
    successfulBlocks: successfulBlocks,
    failedBlocks: failedBlocks,
    unsupportedFormats: unsupportedFormats,
    runtimeErrors: runtimeErrors + 1,
    vad: vad,
    inputRms: inputRms,
    outputRms: outputRms,
    gateGain: gateGain,
    gateOpen: gateOpen,
    callbackMicros: callbackMicros,
    error: message,
  );
}

abstract interface class VoiceFilterMonitor {
  ValueListenable<VoiceFilterSnapshot> get diagnostics;
}
