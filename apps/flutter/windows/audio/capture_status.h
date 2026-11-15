#pragma once
#include <atomic>

namespace berilyon {
// The UI reads only atomics; DSP buffers and format setup stay on the audio
// thread. Attachment and actual callback initialization are separate states.
class CaptureStatus {
 public:
  void Set(int rate, int channels, bool initialized) {
    ready_.store(false, std::memory_order_release);
    rate_.store(rate, std::memory_order_relaxed);
    channels_.store(channels, std::memory_order_relaxed);
    ready_.store(initialized && channels == 1, std::memory_order_release);
  }
  bool ready() const { return ready_.load(std::memory_order_acquire); }
  int rate() const { return rate_.load(std::memory_order_relaxed); }
  int channels() const { return channels_.load(std::memory_order_relaxed); }
 private:
  std::atomic<bool> ready_{false};
  std::atomic<int> rate_{0}, channels_{0};
};
}
