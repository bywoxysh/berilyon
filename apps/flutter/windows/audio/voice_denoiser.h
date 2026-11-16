#pragma once

#include <array>
#include <cmath>
#include <algorithm>
#include "rnnoise.h"

namespace berilyon {

// Causal, windowed-sinc resampling. Fixed 10 ms blocks have no clock drift.
// Delay is 16 input samples; history is retained across block boundaries.
class VoiceResampler {
 public:
  void Configure(int input_count, int output_count) {
    input_count_ = input_count;
    output_count_ = output_count;
    history_.fill(0);
    const double cutoff = 0.94 * std::min(1.0, double(output_count) / input_count);
    for (int n = 0; n < output_count; ++n) {
      const double pos = double(n) * input_count / output_count;
      const double fraction = pos - std::floor(pos);
      double sum = 0;
      for (int j = 0; j < 32; ++j) {
        const double x = (j + fraction - 16) * cutoff;
        const double sinc = std::abs(x) < 1e-9 ? 1 : std::sin(kPi * x) / (kPi * x);
        const double window = 0.5 - 0.5 * std::cos(2 * kPi * j / 31);
        const double weight = cutoff * sinc * window;
        weights_[n][j] = static_cast<float>(weight);
        sum += weight;
      }
      for (auto& weight : weights_[n]) weight /= static_cast<float>(sum);
    }
  }
  void Process(const float* input, float* output) {
    for (int n = 0; n < output_count_; ++n) {
      const int index = n * input_count_ / output_count_;
      float sample = 0;
      for (int j = 0; j < 32; ++j) {
        const int offset = index - j;
        sample += (offset >= 0 ? input[offset] : history_[32 + offset]) * weights_[n][j];
      }
      output[n] = sample;
    }
    std::copy(input + input_count_ - 32, input + input_count_, history_.begin());
  }
 private:
  static constexpr double kPi = 3.14159265358979323846;
  int input_count_ = 480, output_count_ = 480;
  std::array<float, 32> history_{};
  std::array<std::array<float, 32>, 480> weights_{};
};

// One state per microphone. No allocation, I/O, locks or logging in Process.
class VoiceDenoiser {
 public:
  VoiceDenoiser() = default;
  ~VoiceDenoiser() { if (state_) rnnoise_destroy(state_); }
  VoiceDenoiser(const VoiceDenoiser&) = delete;
  VoiceDenoiser& operator=(const VoiceDenoiser&) = delete;
  bool Initialize(int sample_rate) {
    if (state_) rnnoise_destroy(state_);
    state_ = nullptr;
    rate_ = sample_rate;
    gain_ = 1;
    hold_ = 0;
    if (sample_rate != 16000 && sample_rate != 32000 && sample_rate != 48000) return false;
    state_ = rnnoise_create(nullptr);
    if (!state_) return false;
    if (rate_ != 48000) {
      up_.Configure(rate_ / 100, 480);
      down_.Configure(480, rate_ / 100);
    }
    return true;
  }
  struct Metrics { float vad = 0, input_rms = 0, output_rms = 0, gain = 1; bool gate_open = false; };
  const Metrics& metrics() const { return metrics_; }
  bool Process(float* samples, int count, bool strong = false) {
    if (!state_ || !samples || count != rate_ / 100) return false;
    if (rate_ == 48000) std::copy(samples, samples + count, input_.begin());
    else up_.Process(samples, input_.data());
    // WebRTC and RNNoise both use float samples in signed 16-bit PCM units.
    for (auto& sample : input_) sample = std::isfinite(sample) ? std::clamp(sample, -32768.f, 32767.f) : 0;
    double input_energy = 0;
    for (const auto sample : input_) input_energy += double(sample) * sample;
    const float probability = rnnoise_process_frame(state_, output_.data(), input_.data());
    if (!std::isfinite(probability)) return false;
    // Strong mode rejects more uncertain non-speech activity and lowers the
    // residual between utterances. Keep the existing balanced profile intact.
    const float threshold = strong ? (hold_ > 0 ? 0.35f : 0.65f) : 0.2f;
    if (probability >= threshold) hold_ = strong ? 12 : 20;
    else if (hold_ > 0) --hold_;
    const float target = hold_ > 0 ? 1.f : (strong ? 0.015f : 0.12f);
    // Gentle expander rather than a hard gate; preserve endings/quiet speech.
    double output_energy = 0;
    for (auto& sample : output_) {
      gain_ += (target - gain_) *
          (target > gain_ ? 0.015f : (strong ? 0.00025f : 0.00014f));
      sample = std::isfinite(sample) ? std::clamp(sample * gain_, -32768.f, 32767.f) : 0;
    }
    for (const auto sample : output_) output_energy += double(sample) * sample;
    metrics_ = {probability, static_cast<float>(std::sqrt(input_energy / 480) / 32768),
        static_cast<float>(std::sqrt(output_energy / 480) / 32768), gain_, hold_ > 0};
    if (rate_ == 48000) std::copy(output_.begin(), output_.end(), samples);
    else down_.Process(output_.data(), samples);
    return true;
  }
 private:
  Metrics metrics_;
  DenoiseState* state_ = nullptr;
  int rate_ = 0, hold_ = 0;
  float gain_ = 1;
  VoiceResampler up_, down_;
  std::array<float, 480> input_{}, output_{};
};
}  // namespace berilyon
