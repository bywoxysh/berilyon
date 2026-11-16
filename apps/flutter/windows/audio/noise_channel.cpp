#include "noise_channel.h"
#include "voice_denoiser.h"
#include "capture_status.h"
#include <atomic>
#include <string>
#include "flutter_webrtc/flutter_web_r_t_c_plugin.h"
#include "flutter_webrtc.h"

namespace {
class CaptureProcessor final : public libwebrtc::RTCAudioProcessing::CustomProcessing {
 public:
  std::atomic<bool> enabled{false};
  std::atomic<bool> strong{false};
  berilyon::CaptureStatus status;
  void Initialize(int rate, int channels) override {
    status.Set(rate, channels, false);
    channels_ = channels;
    ready_ = denoiser_.Initialize(rate);
    status.Set(rate, channels, ready_);
  }
  void Reset(int rate) override {
    status.Set(rate, channels_, false);
    ready_ = denoiser_.Initialize(rate);
    status.Set(rate, channels_, ready_);
  }
  void Process(int bands, int frames, int buffer_size, float* buffer) override {
    if (enabled.load(std::memory_order_relaxed) && ready_ && channels_ == 1 &&
        buffer && frames <= buffer_size) {
      denoiser_.Process(buffer, frames, strong.load(std::memory_order_relaxed));
    }
  }
  // The native adapter borrows this process-lifetime object; never delete it
  // while its audio thread may still hold it. Do not pass nullptr to the SDK.
  void Release() override {}
 private:
  berilyon::VoiceDenoiser denoiser_;
  int channels_ = 1;
  bool ready_ = false;
};
CaptureProcessor& Processor() {
  static auto* instance = new CaptureProcessor();
  return *instance;
}
std::string owner;
}

std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> CreateNoiseChannel(
    flutter::BinaryMessenger* messenger) {
  auto channel = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "berilyon/voice_filter", &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler([](const auto& call, auto result) {
    const auto* args = call.arguments();
    const std::string* id = args ? std::get_if<std::string>(args) : nullptr;
    bool strong = false;
    if (const auto* map = args ? std::get_if<flutter::EncodableMap>(args) : nullptr) {
      const auto track = map->find(flutter::EncodableValue("trackId"));
      if (track != map->end()) id = std::get_if<std::string>(&track->second);
      const auto strength = map->find(flutter::EncodableValue("strong"));
      if (strength != map->end()) {
        const auto* value = std::get_if<bool>(&strength->second);
        if (!value) {
          result->Error("invalid_strength", "A boolean filter strength is required.");
          return;
        }
        strong = *value;
      }
    }
    if (!id || id->empty()) {
      result->Error("invalid_track", "A microphone track is required.");
      return;
    }
    const auto status = [&]() {
      const bool attached = owner == *id && Processor().enabled.load();
      return flutter::EncodableValue(flutter::EncodableMap{
          {flutter::EncodableValue("attached"), flutter::EncodableValue(attached)},
          {flutter::EncodableValue("ready"), flutter::EncodableValue(attached && Processor().status.ready())},
          {flutter::EncodableValue("rate"), flutter::EncodableValue(Processor().status.rate())},
          {flutter::EncodableValue("channels"), flutter::EncodableValue(Processor().status.channels())}});
    };
    if (call.method_name() == "enable") {
      auto* plugin = FlutterWebRTCPluginSharedInstance();
      if (!plugin) { result->Error("unavailable", "Audio engine unavailable."); return; }
      auto processing = plugin->audio_processing();
      if (!processing.get()) { result->Error("unavailable", "Audio processing unavailable."); return; }
      Processor().enabled.store(false);
      Processor().strong.store(strong, std::memory_order_relaxed);
      Processor().status.Set(0, 0, false);
      processing->SetCapturePostProcessing(&Processor());
      owner = *id;
      Processor().enabled.store(true);
      result->Success(status());
    } else if (call.method_name() == "status") {
      result->Success(status());
    } else if (call.method_name() == "disable") {
      if (owner == *id) { Processor().enabled.store(false); owner.clear(); }
      result->Success();
    } else result->NotImplemented();
  });
  return channel;
}
