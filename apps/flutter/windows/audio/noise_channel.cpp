#include "noise_channel.h"
#include "voice_capture_processor.h"
#include <atomic>
#include <string>
#include "flutter_webrtc/flutter_web_r_t_c_plugin.h"
#include "flutter_webrtc.h"

namespace {
class CaptureProcessor final : public libwebrtc::RTCAudioProcessing::CustomProcessing,
    public berilyon::VoiceCaptureProcessor {
 public:
  void Initialize(int rate, int channels) override { VoiceCaptureProcessor::Initialize(rate, channels); }
  void Reset(int rate) override { VoiceCaptureProcessor::Reset(rate); }
  void Process(int bands, int frames, int size, float* buffer) override {
    VoiceCaptureProcessor::Process(bands, frames, size, buffer);
  }
  // The SDK borrows a process-lifetime instance; it must never delete it.
  void Release() override {}
};
CaptureProcessor& Processor() {
  static auto* instance = new CaptureProcessor();
  return *instance;
}
std::string owner;
int64_t next_epoch = 0;
}

std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> CreateNoiseChannel(
    flutter::BinaryMessenger* messenger) {
  auto channel = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "berilyon/voice_filter", &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler([](const auto& call, auto result) {
    const auto* args = call.arguments();
    const std::string* id = args ? std::get_if<std::string>(args) : nullptr;
    bool strong = false;
    int64_t revision = 0;
    if (const auto* map = args ? std::get_if<flutter::EncodableMap>(args) : nullptr) {
      const auto track = map->find(flutter::EncodableValue("trackId"));
      if (track != map->end()) id = std::get_if<std::string>(&track->second);
      const auto rev = map->find(flutter::EncodableValue("revision"));
      if (rev != map->end()) {
        if (const auto* value64 = std::get_if<int64_t>(&rev->second)) revision = *value64;
        else if (const auto* value32 = std::get_if<int32_t>(&rev->second)) revision = *value32;
        else { result->Error("invalid_revision", "An integer revision is required."); return; }
      }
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
      auto& p = Processor(); auto& t = p.telemetry;
      const bool attached = owner == *id && p.enabled.load();
      const bool current = t.epoch.load() == p.epoch.load();
      const bool failed = current && t.failed.load() > 0;
      const bool ready = attached && current && t.ready() && p.status.ready();
      flutter::EncodableMap values;
      const auto put = [&](const char* key, auto value) {
        values.emplace(flutter::EncodableValue(key), flutter::EncodableValue(value));
      };
      put("attached", attached); put("ready", ready);
      put("state", std::string(!attached ? "stopped" : failed ? "fault" : ready ? "running" : "starting"));
      put("revision", p.revision.load()); put("strong", p.strong.load());
      put("rate", p.status.rate()); put("channels", p.status.channels());
      put("successfulBlocks", current ? t.successful.load() : int64_t{0});
      put("failedBlocks", current ? t.failed.load() : int64_t{0});
      put("unsupportedFormats", current ? t.unsupported.load() : int64_t{0});
      put("runtimeErrors", current ? t.errors.load() : int64_t{0});
      put("vad", double(t.vad.load())); put("inputRms", double(t.input_rms.load()));
      put("outputRms", double(t.output_rms.load())); put("gateGain", double(t.gain.load()));
      put("gateOpen", t.gate_open.load()); put("callbackMicros", t.callback_micros.load());
      if (failed) put("error", std::string(t.unsupported.load() > 0 ? "Unsupported microphone audio format/block." : "Native DSP block failed."));
      return flutter::EncodableValue(values);
    };
    if (call.method_name() == "enable") {
      auto* plugin = FlutterWebRTCPluginSharedInstance();
      if (!plugin) { result->Error("unavailable", "Audio engine unavailable."); return; }
      auto processing = plugin->audio_processing();
      if (!processing.get()) { result->Error("unavailable", "Audio processing unavailable."); return; }
      Processor().enabled.store(false);
      Processor().strong.store(strong, std::memory_order_relaxed);
      Processor().revision.store(revision);
      Processor().epoch.store(++next_epoch, std::memory_order_release);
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
