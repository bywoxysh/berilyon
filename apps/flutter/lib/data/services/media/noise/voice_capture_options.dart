// Pinned SDK compatibility adapter; only forwarding its experimental fields.
// ignore_for_file: experimental_member_use
import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';

/// The SDK's legacy constraint mapper drops audio flags when a web deviceId
/// is present. Preserve modern constraints, including after device switches.
class VoiceCaptureOptions extends AudioCaptureOptions {
  VoiceCaptureOptions(AudioCaptureOptions options)
    : super(
        deviceId: options.deviceId,
        noiseSuppression: options.noiseSuppression,
        echoCancellation: options.echoCancellation,
        autoGainControl: options.autoGainControl,
        highPassFilter: options.highPassFilter,
        echoCancellationMode: options.echoCancellationMode,
        noiseSuppressionMode: options.noiseSuppressionMode,
        autoGainControlMode: options.autoGainControlMode,
        highPassFilterMode: options.highPassFilterMode,
        voiceIsolation: options.voiceIsolation,
        typingNoiseDetection: options.typingNoiseDetection,
        stopAudioCaptureOnMute: options.stopAudioCaptureOnMute,
        processor: options.processor,
      );

  @override
  Map<String, dynamic> toMediaConstraintsMap() {
    if (!kIsWeb) return super.toMediaConstraintsMap();
    return {
      if (deviceId != null && deviceId!.isNotEmpty)
        'deviceId': {'exact': deviceId},
      'echoCancellation': echoCancellation,
      'noiseSuppression': noiseSuppression,
      'autoGainControl': autoGainControl,
      'voiceIsolation': voiceIsolation,
      'channelCount': 1,
      'sampleRate': 48000,
    };
  }

  @override
  VoiceCaptureOptions copyWith({
    String? deviceId,
    bool? noiseSuppression,
    bool? echoCancellation,
    bool? autoGainControl,
    bool? highPassFilter,
    AudioProcessingMode? echoCancellationMode,
    AudioProcessingMode? noiseSuppressionMode,
    AudioProcessingMode? autoGainControlMode,
    AudioProcessingMode? highPassFilterMode,
    bool? voiceIsolation,
    bool? typingNoiseDetection,
    bool? stopAudioCaptureOnMute,
    TrackProcessor<AudioProcessorOptions>? processor,
    AudioProcessingOptions? processing,
  }) => VoiceCaptureOptions(
    super.copyWith(
      deviceId: deviceId,
      noiseSuppression: noiseSuppression,
      echoCancellation: echoCancellation,
      autoGainControl: autoGainControl,
      highPassFilter: highPassFilter,
      echoCancellationMode: echoCancellationMode,
      noiseSuppressionMode: noiseSuppressionMode,
      autoGainControlMode: autoGainControlMode,
      highPassFilterMode: highPassFilterMode,
      voiceIsolation: voiceIsolation,
      typingNoiseDetection: typingNoiseDetection,
      stopAudioCaptureOnMute: stopAudioCaptureOnMute,
      processor: processor,
      processing: processing,
    ),
  );
}
