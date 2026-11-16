#include "voice_denoiser.h"
#include "capture_status.h"
#include "capture_telemetry.h"
#include "voice_capture_processor.h"
#include <array>
#include <cmath>
#include <fstream>
#include <iostream>
#include <limits>
#include <random>
#include <stdexcept>
#include <string>

void Require(bool condition, const char* message) {
  if (!condition) throw std::runtime_error(message);
}

void CheckStrongResidualSuppression() {
  for (const int rate : {16000, 32000, 48000}) {
    double balanced_energy = 0, strong_energy = 0;
    for (const bool strong : {false, true}) {
      berilyon::VoiceDenoiser filter;
      Require(filter.Initialize(rate), "Residual filter initialization failed");
      std::mt19937 random(123);
      std::uniform_real_distribution<float> noise(-700.f, 700.f);
      std::array<float, 480> samples{};
      double energy = 0;
      for (int frame = 0; frame < 400; ++frame) {
        for (int i = 0; i < rate / 100; ++i) {
          const double t = (frame * (rate / 100) + i) / double(rate);
          samples[i] = noise(random) + 300.f * std::sin(2 * 3.14159265358979323846 * 125 * t);
          if (frame % 25 == 0 && i < 12) samples[i] += 5000.f * (1.f - i / 12.f);
        }
        Require(filter.Process(samples.data(), rate / 100, strong), "Residual processing failed");
        for (int i = 0; i < rate / 100; ++i) {
          Require(std::isfinite(samples[i]) && std::abs(samples[i]) <= 32768,
                  "Strong mode produced invalid audio");
          if (frame > 100) energy += samples[i] * samples[i];
        }
      }
      (strong ? strong_energy : balanced_energy) = energy;
    }
    Require(strong_energy > 0, "Strong mode must not replace audio with silence");
    const double improvement = 10 * std::log10(balanced_energy / strong_energy);
    std::cout << rate << " Hz strong residual improvement: " << improvement << " dB\n";
    Require(improvement > 12, "Strong mode did not reduce residual noise sufficiently");
  }
}

int main(int argc, char** argv) {
  berilyon::CaptureStatus status;
  Require(!status.ready(), "Attachment must not imply DSP readiness");
  status.Set(48000, 2, true);
  Require(!status.ready(), "Stereo callbacks must not claim mono filtering");
  status.Set(44100, 1, false);
  Require(!status.ready(), "Unsupported callback format must not claim readiness");
  status.Set(16000, 1, true);
  Require(status.ready() && status.rate() == 16000 && status.channels() == 1,
          "Initialized mono callback must report its actual format");
  berilyon::CaptureTelemetry telemetry;
  telemetry.Begin(1, 4, true);
  Require(!telemetry.ready(), "New processor cannot claim real blocks");
  berilyon::VoiceDenoiser filter;
  Require(filter.Initialize(48000), "Telemetry initialization failed");
  std::array<float, 480> test_samples{};
  test_samples.fill(3276.8f);
  Require(filter.Process(test_samples.data(), 480, true), "Telemetry frame failed");
  const auto& metrics = filter.metrics();
  Require(std::abs(metrics.input_rms - 0.1f) < 0.0001f, "RMS must use normalized PCM amplitude");
  Require(std::isfinite(metrics.vad) && metrics.vad >= 0 && metrics.vad <= 1, "Invalid VAD telemetry");
  Require(metrics.gain > 0 && metrics.gain <= 1, "Invalid soft gate gain");
  telemetry.Record(true, false, metrics, 123.0);
  Require(telemetry.ready() && telemetry.successful.load() == 1, "Real block not acknowledged");
  Require(telemetry.callback_micros.load() == 123.0, "Callback duration lost");
  telemetry.FormatChanged();
  Require(!telemetry.ready(), "Format reset must invalidate readiness");
  telemetry.Record(false, true, metrics, 1.0);
  Require(!telemetry.ready() && telemetry.failed.load() == 1 && telemetry.unsupported.load() == 1,
      "Unsupported format was not counted");
  telemetry.Record(false, false, metrics, 1.0);
  Require(telemetry.errors.load() == 1 && telemetry.failed.load() == 2, "DSP failure was not counted");
  telemetry.Begin(2, 5, false);
  Require(!telemetry.ready() && telemetry.successful.load() == 0 && telemetry.failed.load() == 0,
      "New capture retained stale readiness/counters");
  // Exercise the exact production callback, including format rejection and
  // failure silencing, rather than testing counters in isolation only.
  berilyon::VoiceCaptureProcessor capture;
  capture.Initialize(48000, 1);
  capture.epoch.store(1); capture.revision.store(6); capture.strong.store(true);
  capture.enabled.store(true);
  Require(!capture.telemetry.ready(), "Initialization claimed processed audio");
  test_samples.fill(200.f);
  capture.Process(1, 480, 480, test_samples.data());
  Require(capture.telemetry.ready() && capture.telemetry.successful.load() == 1,
      "Production callback did not acknowledge successful block");
  Require(capture.telemetry.revision.load() == 6 && capture.telemetry.strong.load(), "Wrong profile acknowledged");
  Require(capture.telemetry.callback_micros.load() >= 0, "Invalid callback timing");
  test_samples.fill(200.f);
  capture.Process(1, 12, 480, test_samples.data());
  Require(capture.telemetry.failed.load() == 1 && !capture.telemetry.ready(), "Wrong block size silently bypassed DSP");
  for (int i = 0; i < 12; ++i) Require(test_samples[i] == 0, "Unprocessed samples escaped on failure");
  capture.epoch.store(2); capture.revision.store(7); capture.strong.store(false);
  capture.Initialize(32000, 1);
  capture.Process(1, 320, 480, test_samples.data());
  Require(capture.telemetry.ready() && capture.telemetry.failed.load() == 0 && capture.telemetry.revision.load() == 7,
      "New revision did not recover from failed capture");
  capture.Initialize(44100, 1);
  capture.Process(1, 441, 480, test_samples.data());
  Require(capture.telemetry.unsupported.load() == 1 && !capture.telemetry.ready(), "Unsupported format claimed filtering");
  if (argc == 4) {
    const int rate = std::stoi(argv[3]);
    Require(filter.Initialize(rate), "Unsupported sample rate");
    std::ifstream input(argv[1], std::ios::binary);
    std::ofstream output(argv[2], std::ios::binary);
    Require(input.good() && output.good(), "Cannot open PCM files");
    std::array<float, 480> frame{};
    const int bytes = rate / 100 * sizeof(float);
    while (input.read(reinterpret_cast<char*>(frame.data()), bytes)) {
      Require(filter.Process(frame.data(), rate / 100), "Invalid frame");
      output.write(reinterpret_cast<const char*>(frame.data()), bytes);
    }
    return 0;
  }
  for (int rate : {16000, 32000, 48000}) {
    Require(filter.Initialize(rate), "Filter initialization failed");
    std::mt19937 random(123);
    std::uniform_real_distribution<float> noise(-700.f, 700.f);
    double input_energy = 0, output_energy = 0;
    std::array<float, 480> samples{};
    for (int frame = 0; frame < 300; ++frame) {
      const int count = rate / 100;
      for (int i = 0; i < count; ++i) {
        samples[i] = noise(random);
        // Short click bursts, representative of transient keyboard energy.
        if (frame % 25 == 0 && i < 12) samples[i] += 5000.f * (1.f - i / 12.f);
        if (frame > 50) input_energy += samples[i] * samples[i];
      }
      Require(filter.Process(samples.data(), count), "Frame was not processed");
      for (int i = 0; i < count; ++i) {
        Require(std::isfinite(samples[i]), "Non-finite audio");
        Require(std::abs(samples[i]) <= 32768, "Clipped audio");
        if (frame > 50) output_energy += samples[i] * samples[i];
      }
    }
    const double attenuation = 10 * std::log10(input_energy / output_energy);
    std::cout << rate << " Hz synthetic noise attenuation: " << attenuation << " dB" << std::endl;
    Require(attenuation > 20, "Noise attenuation below regression threshold");
    samples.fill(std::numeric_limits<float>::quiet_NaN());
    Require(filter.Process(samples.data(), rate / 100), "NaN input failed");
    for (int i = 0; i < rate / 100; ++i) Require(std::isfinite(samples[i]), "NaN escaped");
    Require(!filter.Process(samples.data(), 12), "Invalid block accepted");
  }
  // Resampling must preserve pitch and streaming continuity, not reinterpret
  // a 16/32 kHz microphone as 48 kHz (which changes perceived pitch).
  for (int count : {160, 320}) {
    berilyon::VoiceResampler up, down;
    up.Configure(count, 480); down.Configure(480, count);
    std::array<float, 480> input{}, intermediate{}, output{};
    int crossings = 0;
    float last = 0;
    double energy = 0;
    const int rate = count * 100;
    for (int frame = 0; frame < 200; ++frame) {
      for (int i = 0; i < count; ++i) input[i] = std::sin(2 * 3.14159265358979323846 * 220 * (frame * count + i) / rate);
      up.Process(input.data(), intermediate.data());
      down.Process(intermediate.data(), output.data());
      if (frame >= 100) for (int i = 0; i < count; ++i) {
        if (last <= 0 && output[i] > 0) ++crossings;
        last = output[i]; energy += output[i] * output[i];
      }
    }
    Require(std::abs(crossings - 220) <= 1, "Resampler shifted pitch");
    Require(energy / rate > 0.45, "Resampler damaged speech band");
  }
  Require(!filter.Initialize(44100), "Unframed sample rate accepted");
  CheckStrongResidualSuppression();
  std::cout << "Voice DSP regression checks passed.\n";
}
