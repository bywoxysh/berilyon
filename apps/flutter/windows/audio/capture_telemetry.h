#pragma once
#include <atomic>
#include <cstdint>
#include "voice_denoiser.h"

namespace berilyon {
// Single audio-thread writer; the UI only reads atomic scalar metadata. No
// callback allocations, locks, logging or PCM transfer to the platform channel.
class CaptureTelemetry {
 public:
  std::atomic<int64_t> epoch{0}, revision{0}, successful{0}, failed{0},
      unsupported{0}, errors{0};
  std::atomic<bool> strong{false}, processed{false}, gate_open{false};
  std::atomic<float> vad{0}, input_rms{0}, output_rms{0}, gain{1};
  std::atomic<double> callback_micros{0};
  void Begin(int64_t next_epoch, int64_t next_revision, bool next_strong) {
    processed.store(false);
    successful.store(0); failed.store(0); unsupported.store(0); errors.store(0);
    vad.store(0); input_rms.store(0); output_rms.store(0); gain.store(1);
    gate_open.store(false); callback_micros.store(0);
    revision.store(next_revision); strong.store(next_strong);
    epoch.store(next_epoch, std::memory_order_release);
  }
  void FormatChanged() { processed.store(false); }
  void Record(bool ok, bool bad_format, const VoiceDenoiser::Metrics& m, double micros) {
    callback_micros.store(micros, std::memory_order_relaxed);
    if (!ok) {
      processed.store(false); failed.fetch_add(1);
      if (bad_format) unsupported.fetch_add(1); else errors.fetch_add(1);
      return;
    }
    vad.store(m.vad); input_rms.store(m.input_rms); output_rms.store(m.output_rms);
    gain.store(m.gain); gate_open.store(m.gate_open);
    successful.fetch_add(1); processed.store(true, std::memory_order_release);
  }
  bool ready() const { return processed.load(std::memory_order_acquire) && failed.load() == 0; }
};
}
