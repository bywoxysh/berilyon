#pragma once
#include "voice_denoiser.h"
#include "capture_status.h"
#include "capture_telemetry.h"
#include <atomic>
#include <chrono>

namespace berilyon {
// Portable production callback core, shared with sanitizer/regression tests.
class VoiceCaptureProcessor {
 public:
  std::atomic<bool> enabled{false};
  std::atomic<bool> strong{false};
  berilyon::CaptureStatus status;
  berilyon::CaptureTelemetry telemetry;
  std::atomic<int64_t> epoch{0}, revision{0};
  void Initialize(int rate, int channels) {
    telemetry.FormatChanged();
    status.Set(rate, channels, false);
    channels_ = channels;
    ready_ = denoiser_.Initialize(rate);
    status.Set(rate, channels, ready_);
  }
  void Reset(int rate) {
    telemetry.FormatChanged();
    status.Set(rate, channels_, false);
    ready_ = denoiser_.Initialize(rate);
    status.Set(rate, channels_, ready_);
  }
  void Process(int bands, int frames, int buffer_size, float* buffer) {
    if (!enabled.load(std::memory_order_acquire)) return;
    const auto started = std::chrono::steady_clock::now();
    const auto current = epoch.load(std::memory_order_acquire);
    const bool use_strong = strong.load(std::memory_order_relaxed);
    if (telemetry.epoch.load() != current) telemetry.Begin(current, revision.load(), use_strong);
    const int rate = status.rate();
    const bool bad_format = (rate != 16000 && rate != 32000 && rate != 48000) ||
        channels_ != 1 || !buffer ||
        frames <= 0 || frames > buffer_size || frames != status.rate() / 100;
    const bool ok = ready_ && !bad_format && denoiser_.Process(buffer, frames, use_strong);
    // Never silently pass raw audio after a DSP failure. The Dart monitor also
    // releases the microphone. SDK only gives us the first channel's buffer.
    if (!ok && buffer && frames > 0 && buffer_size > 0) {
      std::fill_n(buffer, std::min(frames, buffer_size), 0.f);
    }
    const double micros = std::chrono::duration<double, std::micro>(
        std::chrono::steady_clock::now() - started).count();
    telemetry.Record(ok, bad_format, denoiser_.metrics(), micros);
  }
 private:
  berilyon::VoiceDenoiser denoiser_;
  int channels_ = 1;
  bool ready_ = false;
};
}
