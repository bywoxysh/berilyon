import 'dart:async';
import 'package:flutter/foundation.dart';
import 'voice_filter_diagnostics.dart';

/// Low-frequency metadata polling, outside the audio callback. Startup is not
/// evidence of processing; a running snapshot must acknowledge real blocks.
class VoiceFilterHealth extends ValueNotifier<VoiceFilterSnapshot> {
  VoiceFilterHealth(this.revision, this.strong)
    : super(VoiceFilterSnapshot(revision: revision, strong: strong));
  final int revision;
  final bool strong;
  Timer? _timer;
  int _generation = 0, _lastBlocks = 0;
  final _progress = Stopwatch();
  bool _reading = false;

  void accept(Map<String, dynamic> values) {
    if (value.error != null) return; // Faults latch until an explicit restart.
    final next = VoiceFilterSnapshot.fromMap(values);
    if (next.revision != revision || next.strong != strong) {
      fail('Voice filter acknowledged a different profile/revision.');
      return;
    }
    value = next;
    if (next.failedBlocks > 0 && next.error == null) {
      fail('Voice filter reported a failed DSP block.');
    }
    if (next.successfulBlocks != _lastBlocks) {
      _lastBlocks = next.successfulBlocks;
      _progress
        ..reset()
        ..start();
    } else if (_progress.isRunning && _progress.elapsedMilliseconds > 3000) {
      fail('Voice filter stopped processing audio blocks.');
    }
  }

  void fail(String message) {
    if (value.error == null) value = value.fault(message);
  }

  void start(Future<Map<String, dynamic>> Function() read) {
    stop();
    value = VoiceFilterSnapshot(revision: revision, strong: strong);
    _lastBlocks = 0;
    _progress
      ..stop()
      ..reset();
    final generation = _generation;
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) async {
      if (_reading || generation != _generation || value.error != null) return;
      _reading = true;
      try {
        final values = await read().timeout(const Duration(seconds: 1));
        if (generation == _generation) accept(values);
      } catch (_) {
        if (generation == _generation) {
          fail('Voice filter diagnostics unavailable.');
        }
      } finally {
        _reading = false;
      }
    });
  }

  Future<void> waitUntilRunning() async {
    final generation = _generation;
    for (var i = 0; i < 12; i++) {
      if (generation != _generation) {
        throw StateError('Voice capture cancelled.');
      }
      if (value.error case final error?) throw StateError(error);
      if (value.running) return;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    fail('Voice filter did not process a microphone audio block.');
    throw StateError(value.error!);
  }

  void stop() {
    _generation++;
    _timer?.cancel();
    _timer = null;
    _progress.stop();
  }
}
